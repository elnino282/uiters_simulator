"""Build the Cloudflare Worker or embed its outage screen in the Web Hosted export (PD-117)."""
from __future__ import annotations

import argparse
import base64
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WEB = ROOT / "game/web"


def outage_page() -> str:
    page = (WEB / "outage.html").read_text(encoding="utf-8")
    for asset in ("title/ui_title_flag_yard_v01.png", "login/ui_portrait_dau_dau_v01.png"):
        path = f"../assets/ui/{asset}"
        image = base64.b64encode((WEB / path).read_bytes()).decode("ascii")
        page = page.replace(path, f"data:image/png;base64,{image}")
    return page


def build_worker(output: Path) -> None:
    script = (ROOT / "deploy/outage_worker.mjs").read_text(encoding="utf-8")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(script + f"\nconst OUTAGE_HTML = {json.dumps(outage_page())};\n", encoding="utf-8")


def embed_screen(index: Path) -> None:
    html = index.read_text(encoding="utf-8")
    marker = "<!-- UITERS_OUTAGE -->"
    if html.count(marker) != 1:
        raise ValueError("Expected one outage placeholder in the Web Hosted shell")
    page = outage_page()
    # Only the stylesheet and dialogue go into the inert template. Keep the game's head.
    screen = page[page.index("<style>"):page.index("</main>") + len("</main>")]
    index.write_text(html.replace(marker, screen), encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--embed", type=Path, metavar="INDEX_HTML")
    args = parser.parse_args()
    if args.embed:
        embed_screen(args.embed)
    else:
        build_worker(ROOT / "builds/outage/worker.mjs")
