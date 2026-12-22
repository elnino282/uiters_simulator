"""Draws char_paperdoll_v04 (PD-078's 24x32 paperdoll in the art direction the owner chose on 2026-12-22) and writes:

- 53 layer sheets of 288x128 px in game/assets/characters/char_paperdoll_v04/,
- the six hair icons of the wardrobe, 24x24 px, in game/assets/ui/wardrobe/icons_v04/,
- game/data/avatar/avatar_catalog.tres and the two manifests.

Code-drawn: no image model, no paid API. The parts: forms.py (masks and light), rig.py (poses), body.py, hair.py,
clothes.py, gear.py, doll.py (layer order), catalog.py, checks.py (every combination in every cell). Nothing is written
when a check fails. Run from the repository root:
	python game/art_source/char_paperdoll_v04/make_paperdoll_v04.py [--check]
`--check` writes nothing and fails when a file in the game differs from what the script draws.
"""
from __future__ import annotations

import argparse
import io
import json
import sys
from pathlib import Path

from PIL import Image

import catalog
import checks
import doll
from body import head_layer
from forms import CW
from hair import hair_layer
from rig import rig

ROOT = Path(__file__).resolve().parents[3]
SHEETS = "game/assets/characters/char_paperdoll_v04"
ICONS = "game/assets/ui/wardrobe/icons_v04"
CATALOG = "game/data/avatar/avatar_catalog.tres"
MANIFESTS = "docs/art/manifests"
PLAYER_HAIR = ("short", "side_part", "curly", "ponytail", "long", "bun")
ICON = 24
PROVENANCE = ("Code-drawn, no image model, no paid API: game/art_source/char_paperdoll_v04/make_paperdoll_v04.py (Python + Pillow) "
	"draws every cell from hand-made masks lit from the upper left, in upl_core_v1 and upl_avatar_v1, "
	"with binary alpha, and checks every combination of layers. UIT gear follows the owner's reference images in "
	"game/references/uit_gear/. Generated 2026-12-22.")
RIGHTS = "Project-owned original pixel art made for this game; no third-party art and no character of another game copied."
REVIEWER = ("Direction B chosen in chat by the project owner (elnino282, 2026-12-22) from three samples; the full set "
	"approved in chat by the project owner on 2026-12-22, after the side view was redrawn at their request.")


def hair_icon(style: str) -> Image.Image:
	"""The head seen from the front in this hair style, without the shoulders."""
	r = rig("down", "idle0")
	head = head_layer(r)
	icon = Image.new("RGBA", (ICON, ICON), (0, 0, 0, 0))
	for layer in (head, hair_layer(r, style, head)):
		icon.alpha_composite(layer.image().crop((0, 0, CW, ICON - 3)), (0, 3))
	return icon


def images(drawn: list[doll.Cell]) -> dict[str, Image.Image]:
	out = {f"{SHEETS}/char_paperdoll_v04_{name}.png": sheet for name, sheet in doll.sheets(drawn).items()}
	out.update({f"{ICONS}/icon_hair_{style}_v04.png": hair_icon(style) for style in PLAYER_HAIR})
	return out


def manifest(asset_id: str, kind: str, description: str, size: tuple[int, int], frame: tuple[int, int], paths: list[str],
		depends_on: list[str], integration: list[str]) -> str:
	dimensions = {"width": size[0], "height": size[1], "frame_width": frame[0], "frame_height": frame[1]}
	return json.dumps({
		"schema_version": 1, "asset_id": asset_id, "kind": kind, "status": "approved", "description": description,
		"palette": "upl_core_v1", "tile_size": 16, "target": dimensions, "campus_verified": False,
		"provenance": PROVENANCE, "rights": RIGHTS, "reviewer": REVIEWER,
		"files": [{"path": p, "role": "production", "dimensions": dimensions, "transparency": True} for p in sorted(paths)],
		"depends_on": depends_on, "integration": integration,
	}, indent=2, ensure_ascii=False) + "\n"


def texts(paths: list[str]) -> dict[str, str]:
	return {
		CATALOG: catalog.catalog_text(),
		f"{MANIFESTS}/char_paperdoll_v04.json": manifest(
			"char_paperdoll_v04", "character",
			"The 24x32 paperdoll of players and campus NPCs, one 288x128 sheet per layer: 12 columns (idle0, idle1, blink, walk0..5, "
			"sit, raise_hand, item_overhead) x 4 rows (down, left, right, up), feet at the bottom centre. About 2.5 heads tall, tall "
			"dark eyes, light worked out from the form (a head is a ball, a torso and a limb are cylinders) with hand-placed folds. The "
			"left row is lit again, not mirrored. A walk of contact, weight and passing on each leg. Each hair style has a `_capped` "
			"sheet for the hats that cover the hair. Same sheet layout, layer names and key ramps as char_paperdoll_v03, which it replaces.",
			(288, 128), (24, 32), [p for p in paths if p.startswith(SHEETS)], [], [CATALOG]),
		f"{MANIFESTS}/ui_wardrobe_icons_v04.json": manifest(
			"ui_wardrobe_icons_v04", "ui",
			"Six 24x24 wardrobe icons of the hair styles: the head of char_paperdoll_v04 seen from the front. They replace the icon_hair_*_v02 "
			"icons, which show the head of char_paperdoll_v03.",
			(ICON, ICON), (ICON, ICON), [p for p in paths if p.startswith(ICONS)], ["char_paperdoll_v04", "ui_g12_wardrobe_icons_v02"],
			[CATALOG, "game/scenes/ui/wardrobe_screen.tscn"]),
	}


def main() -> int:
	parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	parser.add_argument("--check", action="store_true", help="write nothing; fail when a file in the game is out of date")
	only_check = parser.parse_args().check
	drawn = doll.draw_all()
	problems = checks.run(drawn)
	if problems:
		print(*problems[:40], f"{len(problems)} problems in the drawn cells", sep="\n")
		return 1
	pictures = images(drawn)
	stale = []
	for path, picture in pictures.items():
		file = ROOT / path
		if file.exists() and Image.open(file).convert("RGBA").tobytes() == picture.tobytes():
			continue
		stale.append(path)
		if not only_check:
			file.parent.mkdir(parents=True, exist_ok=True)
			buffer = io.BytesIO()
			picture.save(buffer, "PNG", optimize=True)
			file.write_bytes(buffer.getvalue())
	for path, text in texts(list(pictures)).items():
		file = ROOT / path
		if file.exists() and file.read_text(encoding="utf-8") == text:
			continue
		stale.append(path)
		if not only_check:
			file.write_text(text, encoding="utf-8")
	if only_check and stale:
		print("out of date (run make_paperdoll_v04.py):", *stale, sep="\n")
		return 1
	print(f"char_paperdoll_v04: {len(pictures)} pictures, {len(drawn)} cells checked, {len(stale)} files written")
	return 0


if __name__ == "__main__":
	sys.exit(main())
