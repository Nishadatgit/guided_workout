"""Embeds the font into preview.src.html so preview.html opens offline."""
import base64
import pathlib

here = pathlib.Path(__file__).parent
font = base64.b64encode((here / "archivo-subset.woff2").read_bytes()).decode()
html = (here / "preview.src.html").read_text("utf-8").replace("__FONT__", font)
(here / "preview.html").write_text(html, "utf-8", newline="\n")
