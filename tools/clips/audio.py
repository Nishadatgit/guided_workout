"""Turns raw provider audio into app-ready clips, using ffmpeg."""

import re
import subprocess
import tempfile
from pathlib import Path

from providers import ClipError

# Ogg Vorbis: small, plays in flutter_soloud, and unlike MP3 it adds no
# encoder padding, so a count starts exactly when it is triggered.
EXTENSION = "ogg"
RATE = 24000
TARGET_LUFS = -16.0
# Lossy encoding can push peaks up a little; this keeps them under -1 dBTP.
LIMIT_DBTP = -2.0
# Bump when a change here should remake every clip.
VERSION = 1


def _run(program, *args):
    try:
        done = subprocess.run(
            [program, "-hide_banner", *map(str, args)],
            stdin=subprocess.DEVNULL, capture_output=True,
            encoding="utf-8", errors="replace",
        )
    except FileNotFoundError:
        raise SystemExit(f"{program} was not found. Install ffmpeg first.")
    if done.returncode:
        lines = done.stderr.strip().splitlines() or ["unknown error"]
        raise ClipError(f"{program}: {lines[-1]}")
    return done.stdout + done.stderr


def _measure(path, filters, pattern):
    log = _run("ffmpeg", "-i", path, "-af", filters, "-f", "null", "-")
    values = re.findall(pattern, log)
    if not values:
        raise ClipError("the audio is silent or unreadable")
    return float(values[-1])


def duration(path):
    text = _run("ffprobe", "-v", "error", "-show_entries", "format=duration",
                "-of", "csv=p=0", path)
    try:
        return float(text)
    except ValueError:
        raise ClipError(f"{Path(path).name} is not readable audio")


def loudness(path):
    """Integrated loudness in LUFS, valid for clips of any length.

    EBU R128 averages 400 ms blocks and drops the quiet ones, so a half-second
    word yields one or two blocks and a near-random figure. Repeating the clip
    to ten seconds gives the meter enough blocks to measure the word itself.
    """
    return _measure(
        path,
        "aloop=loop=-1:size=2e9,atrim=duration=10,ebur128=framelog=quiet",
        r"I:\s+(-?[\d.]+) LUFS",
    )


def process(raw, destination, tempo=1.0):
    """Trim, level, limit and encode [raw], returning the length in seconds.

    [tempo] above 1 speaks faster at the same pitch.
    """
    with tempfile.TemporaryDirectory() as folder:
        source = Path(folder, "raw")
        trimmed = Path(folder, "trimmed.wav")
        source.write_bytes(raw)

        # Peak goes to 0 dB first so the threshold means "45 dB below the
        # voice", however quiet the provider's output is.
        peak = _measure(source, "volumedetect", r"max_volume: (-?[\d.]+) dB")
        if peak < -60:
            raise ClipError("the audio is silent")
        # The margin kept must exceed start_duration, which is taken out of it,
        # or soft first consonants are cut.
        trim = ("silenceremove=start_periods=1:start_duration=0.02:"
                "start_threshold=-45dB:start_silence={}")
        _run("ffmpeg", "-i", source, "-ac", 1, "-af", ",".join((
            f"aresample={RATE}", f"volume={-peak}dB",
            trim.format(0.04), "areverse", trim.format(0.06), "areverse",
            f"atempo={tempo:.3f}",
        )), "-c:a", "pcm_f32le", trimmed)
        if duration(trimmed) < 0.1:
            raise ClipError("nothing was left after trimming silence")

        gain = TARGET_LUFS - loudness(trimmed)
        # Limiting at 8x the sample rate catches peaks between samples.
        # `latency` removes the delay of the limiter's look-ahead.
        _run("ffmpeg", "-y", "-i", trimmed, "-af", ",".join((
            f"volume={gain}dB", f"aresample={RATE * 8}",
            f"alimiter=limit={LIMIT_DBTP}dB:level=false:latency=true",
            f"aresample={RATE}",
        )), "-ac", 1, "-c:a", "libvorbis", "-q:a", 4, "-map_metadata", -1,
            destination)
    return duration(destination)
