"""Makes and checks the voice clips. See README.md.

    python tools/clips/clips.py manifest en
    python tools/clips/clips.py generate en --dry-run
    python tools/clips/clips.py check en
"""

import argparse
import csv
import hashlib
import json
import re
import sys
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from fnmatch import fnmatch
from pathlib import Path
from typing import NamedTuple

import audio
from providers import PROVIDERS, ClipError, ProviderUnavailable

SCRIPTS = Path(__file__).resolve().parent
PROJECT = SCRIPTS.parents[1]
FEATURES = PROJECT / "lib" / "features"

COUNT_LIMIT = 0.8
# Silence left between a line and whatever follows it.
BREATHING_ROOM = 0.1
# Beyond this, a sped-up line sounds hurried. Better to see the warning.
FASTEST = 1.35


class Clip(NamedTuple):
    id: str
    text: str
    note: str

    @property
    def line(self):
        return re.sub(r"_v\d+$", "", self.id)

    @property
    def file(self):
        return f"{self.id}.{audio.EXTENSION}"


# --- Reading the script -----------------------------------------------------


def read_header(lang, scripts=SCRIPTS):
    path = scripts / f"{lang}.pack.json"
    if not path.exists():
        raise SystemExit(f"{path} does not exist.")
    return json.loads(path.read_text(encoding="utf-8-sig"))


def with_base(header, scripts=SCRIPTS):
    """The header with its rules filled in from the pack it extends."""
    if "extends" not in header:
        return header
    base = with_base(read_header(header["extends"], scripts), scripts)
    return {**header, **{
        key: {**base.get(key, {}), **header.get(key, {})}
        for key in ("holdCounting", "timingsMs")
    }}


def read_clips(lang, scripts=SCRIPTS):
    # Two voices for one language can read the same script.
    script = read_header(lang, scripts).get("script", lang)
    path = scripts / f"{script}.csv"
    if not path.exists():
        raise SystemExit(f"{path} does not exist.")
    # utf-8-sig: spreadsheets like to add a byte order mark.
    with path.open(encoding="utf-8-sig", newline="") as file:
        clips = [
            Clip(*((row[key] or "").strip()
                   for key in ("clip_id", "text", "delivery_note")))
            for row in csv.DictReader(file)
        ]
    problems = [f"{c.id or '(no id)'} has no id or text"
                for c in clips if not (c.id and c.text)]
    problems += [f"{id} appears {n} times"
                 for id, n in Counter(c.id for c in clips).items() if n > 1]
    if problems:
        raise SystemExit(f"{path.name}: " + "; ".join(problems))
    return clips


# --- What the app can ask for -----------------------------------------------


def workout_limits():
    """Read from the app, so raising a limit there is noticed here."""
    source = (FEATURES / "workout/domain/engine/workout_plan.dart").read_text(
        encoding="utf-8")
    return {name: int(value) for name, value in
            re.findall(r"static const (max\w+) = (\d+);", source)}


def spoken_counts(limits, policy):
    """Every count the engine can emit. Mirrors HoldCountPolicy.spokenAt."""
    everything_to = policy["countAllUpTo"]
    counts = set(range(1, limits["maxReps"] + 1))  # tempo reps
    for length in range(1, limits["maxHoldSeconds"] + 1):
        if length <= everything_to:
            counts.update(range(1, length + 1))
            continue
        for second in range(1, length):
            left = length - second
            if left <= policy["countdownLast"]:
                counts.add(left)
            elif second <= everything_to or second % policy["thenEvery"] == 0:
                counts.add(second)
    return counts


def expected_lines(header):
    limits = workout_limits()
    numbers = {
        "countdown": range(1, 4),
        "set": range(1, limits["maxSets"] + 1),
        "rep": range(1, limits["maxReps"] + 1),
        "count": sorted(spoken_counts(limits, header["holdCounting"])),
    }
    source = (FEATURES / "voice/domain/cue_line_id.dart").read_text(
        encoding="utf-8")
    lines = []
    for name, numbered in re.findall(r"=> '([a-z_]+?)(_\$number)?'", source):
        lines += ([f"{name}_{n}" for n in numbers[name]] if numbered
                  else [name])
    return lines


def time_limit(line, timings):
    """Seconds [line] may last before the next line is due, or None."""
    def slot(key):
        return round(timings[key] / 1000 - BREATHING_ROOM, 3)

    kind = re.sub(r"_\d+$", "", line)
    return {
        "count": COUNT_LIMIT,
        "countdown": 1 - BREATHING_ROOM,
        "hold": 1 - BREATHING_ROOM,  # the first count comes a second later
        "get_ready": slot("getReady"),
        "set": slot("setIntro"),
        "rep": slot("repIntro"),
        "relax": slot("relax"),
        "resumed": slot("resumeLead"),
        "rest": 2.5 - BREATHING_ROOM,  # encouragement starts at 2.5 s
        "encourage": 3.0,
    }.get(kind)


# --- Commands ---------------------------------------------------------------


def build_manifest(header, clips):
    lines = {}
    for clip in clips:
        lines.setdefault(clip.line, []).append(
            {"file": clip.file, "text": clip.text})
    ours = ("tts", "script")
    return {**{k: v for k, v in header.items() if k not in ours},
            "lines": lines}


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n",
                    encoding="utf-8", newline="\n")


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}


def manifest(lang, out, scripts=SCRIPTS):
    clips = read_clips(lang, scripts)
    write_json(out / "manifest.json",
               build_manifest(read_header(lang, scripts), clips))
    print(f"Wrote {out / 'manifest.json'} ({len(clips)} clips listed)")
    return 0


def fingerprint(clip, provider):
    parts = (provider.identity, clip.text, clip.note, audio.VERSION)
    return hashlib.sha256(json.dumps(parts).encode()).hexdigest()[:16]


def choose(clips, only):
    if not only:
        return clips
    chosen = [c for c in clips
              if any(fnmatch(c.id, p) or fnmatch(c.line, p) for p in only)]
    if not chosen:
        raise SystemExit("--only matched no clips.")
    return chosen


def generate(lang, out, provider, record, scripts=SCRIPTS, only=(),
             force=False, limit=None, dry_run=False):
    """[record] remembers what each clip was made from. It stays out of the
    asset folder so that it is not shipped with the app."""
    timings = with_base(read_header(lang, scripts), scripts)["timingsMs"]
    made = read_json(record)

    def is_current(clip):
        # A file with no record was put there by hand, such as a real
        # recording. Never replace it unasked.
        return (out / clip.file).exists() and made.get(
            clip.id, fingerprint(clip, provider)) == fingerprint(clip, provider)

    chosen = choose(read_clips(lang, scripts), only)
    todo = [c for c in chosen if force or not is_current(c)]
    print(f"{len(chosen) - len(todo)} clips up to date, {len(todo)} to make")
    todo = todo[:limit]
    if dry_run:
        for clip in todo:
            print(f"  {clip.id}: {clip.text}  [{clip.note}]")
        print(f"Would send {len(todo)} requests: "
              f"{sum(len(c.text) for c in todo)} characters of speech, "
              f"{sum(len(c.note) for c in todo)} of delivery notes")
        return 0

    out.mkdir(parents=True, exist_ok=True)
    failed = []
    for index, clip in enumerate(todo, 1):
        part = out / f"{clip.id}.part.{audio.EXTENSION}"
        try:
            seconds = make(clip, provider, part, timings)
            part.replace(out / clip.file)
        except ClipError as error:
            failed.append(clip.id)
            print(f"[{index}/{len(todo)}] {clip.id} FAILED: {error}")
            continue
        except ProviderUnavailable as error:
            failed += [c.id for c in todo[index - 1:]]
            print(f"Stopped at {clip.id}: {error}\n"
                  "Finished clips are kept. Run again to continue.")
            break
        finally:
            part.unlink(missing_ok=True)
        # Saved per clip, so an interrupted run never pays twice.
        made[clip.id] = fingerprint(clip, provider)
        write_json(record, made)
        print(f"[{index}/{len(todo)}] {clip.id} {seconds:.2f} s")
        if warning := too_long(clip, seconds, timings):
            print(f"  WARNING {warning}")

    manifest(lang, out, scripts)
    if failed:
        print(f"{len(failed)} not made: {', '.join(failed)}")
    return 1 if failed else 0


def make(clip, provider, path, timings):
    """Write the clip, speaking faster only if it would run over its time."""
    for speed in getattr(provider, "speeds", (None,)):
        options = {} if speed is None else {"speed": speed}
        raw = provider.synthesise(clip.text, clip.note, **options)
        seconds = audio.process(raw, path)
        if not too_long(clip, seconds, timings):
            return seconds
    # The provider cannot go faster, or would charge for trying again. The
    # extra 3% leaves room for the encoder.
    tempo = 1.03 * seconds / time_limit(clip.line, timings)
    return audio.process(raw, path, tempo=min(tempo, FASTEST))


def too_long(clip, seconds, timings):
    limit = time_limit(clip.line, timings)
    if limit is None or seconds <= limit:
        return None
    return f"{clip.id} lasts {seconds:.2f} s, over its {limit:.2f} s"


def check(lang, out, scripts=SCRIPTS):
    header = with_base(read_header(lang, scripts), scripts)
    clips = read_clips(lang, scripts)

    covered = {c.line for c in clips}
    base = header
    while "extends" in base:
        covered |= {c.line for c in read_clips(base["extends"], scripts)}
        base = read_header(base["extends"], scripts)
    expected = expected_lines(header)

    present = [c for c in clips if (out / c.file).exists()]

    def length_problem(clip):
        try:
            return too_long(clip, audio.duration(out / clip.file),
                            header["timingsMs"])
        except ClipError as error:
            return str(error)

    with ThreadPoolExecutor() as pool:
        lengths = [p for p in pool.map(length_problem, present) if p]

    known = {c.file for c in clips} | {"manifest.json", "generated.json"}
    files = [f.name for f in out.iterdir()] if out.exists() else []
    up_to_date = read_json(out / "manifest.json") == build_manifest(
        read_header(lang, scripts), clips)
    findings = {
        "Lines missing from the script":
            [line for line in expected if line not in covered],
        "Script lines the app never asks for":
            sorted({c.line for c in clips} - set(expected)),
        "Clips not made yet (the phone's voice is used)":
            [c.id for c in clips if c not in present],
        "Files not in the script": sorted(set(files) - known),
        "Too long": lengths,
        "Manifest": [] if up_to_date
            else [f"out of date, run: clips.py manifest {lang}"],
    }
    for title, items in findings.items():
        if items:
            print(f"{title} ({len(items)}):")
            print("".join(f"  {item}\n" for item in items), end="")
    print(f"{len(present)} of {len(clips)} clips present")
    return 1 if any(findings.values()) else 0


def main(argv=None):
    # A Windows console may not be able to print other scripts.
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(errors="replace", line_buffering=True)

    parser = argparse.ArgumentParser(
        description="Make and check voice clips.")
    commands = parser.add_subparsers(dest="command", required=True)
    for name, summary in (
        ("manifest", "write the pack's manifest.json (offline)"),
        ("generate", "make missing or changed clips (may cost money)"),
        ("check", "report missing, stray and overlong clips (offline)"),
    ):
        command = commands.add_parser(name, help=summary, description=summary)
        command.add_argument("lang", help="pack id, such as en")
        command.add_argument("--out", type=Path,
                             help="folder to use instead of assets/voice/<lang>")
        if name == "generate":
            command.add_argument("--provider", choices=PROVIDERS)
            command.add_argument("--voice")
            command.add_argument("--model")
            command.add_argument(
                "--only", nargs="+", default=(), metavar="ID",
                help="clip ids, line ids or patterns such as 'count_*'")
            command.add_argument("--limit", type=int, metavar="N",
                                 help="make at most N clips")
            command.add_argument("--force", action="store_true",
                                 help="remake clips that are up to date")
            command.add_argument("--dry-run", action="store_true",
                                 help="list what would be made, and stop")
    args = parser.parse_args(argv)
    out = args.out or PROJECT / "assets" / "voice" / args.lang

    if args.command == "manifest":
        return manifest(args.lang, out)
    if args.command == "check":
        return check(args.lang, out)

    settings = read_header(args.lang).get("tts", {})
    name = args.provider or settings.get("provider", "gemini")
    if name == "tone" and not args.out:
        parser.error("tone clips are only for testing: give --out a folder")
    if name != settings.get("provider"):
        settings = {}  # another provider's voice and model mean nothing here
    record = (args.out / "generated.json" if args.out
              else SCRIPTS / f"{args.lang}.generated.json")
    provider = PROVIDERS[name](
        voice=args.voice or settings.get("voice"),
        model=args.model or settings.get("model"),
    )
    return generate(args.lang, out, provider, record, only=args.only,
                    force=args.force, limit=args.limit, dry_run=args.dry_run)


if __name__ == "__main__":
    sys.exit(main())
