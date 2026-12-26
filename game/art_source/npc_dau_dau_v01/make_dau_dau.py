"""Draws the 24x32 4-direction idle/blink pixel-art sprite sheet for mascot NPC Đậu Đậu.

Layout: 72x128 PNG (3 columns x 4 rows of 24x32 cells), matching char_paperdoll_v04 scale:
- Rows: 0=down, 1=left, 2=right, 3=up
- Cols: 0=idle0, 1=idle1 (subtle breathing), 2=blink
Run from repository root:
    python game/art_source/npc_dau_dau_v01/make_dau_dau.py [--check]
"""
from __future__ import annotations

import argparse
import io
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "game/assets/npc/npc_dau_dau_v01.png"

CELL_W, CELL_H = 24, 32
COLS, ROWS = 3, 4

# Palette (upl_core_v1 ink + mascot colours lit from upper-left)
T = (0, 0, 0, 0)
INK = (34, 32, 52, 255)          # #222034
FUR_HI = (252, 252, 255, 255)    # bright white fur
FUR = (236, 238, 246, 255)       # base white fur
FUR_SH = (196, 203, 221, 255)    # shaded white fur
BLK_HI = (56, 62, 82, 255)       # lit black fur (ears, arms, mask)
BLK = (38, 42, 58, 255)          # base black fur
BLK_SH = (24, 26, 38, 255)       # deep shadow black
EYE = (245, 248, 255, 255)       # eye glint
EYE_RING = (94, 108, 134, 255)   # iris/ring
TEE_HI = (54, 132, 240, 255)     # UIT blue highlight
TEE = (28, 96, 214, 255)         # UIT royal blue
TEE_SH = (18, 66, 158, 255)      # UIT blue shadow
TRIM = (246, 248, 255, 255)      # white sleeve trim / UIT mark


def _oval(img: Image.Image, cx: float, cy: float, rx: float, ry: float, hi: tuple, mid: tuple, sh: tuple) -> None:
	px = img.load()
	x0, x1 = max(0, int(cx - rx - 1)), min(CELL_W - 1, int(cx + rx + 1))
	y0, y1 = max(0, int(cy - ry - 1)), min(CELL_H - 1, int(cy + ry + 1))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			nx = (x - cx) / rx
			ny = (y - cy) / ry
			d = nx * nx + ny * ny
			if d <= 1.0:
				# Upper-left light bias
				light = -nx * 0.55 - ny * 0.65
				if light > 0.25:
					px[x, y] = hi
				elif light < -0.22:
					px[x, y] = sh
				else:
					px[x, y] = mid


def _outline(img: Image.Image) -> None:
	src = img.copy()
	spx = src.load()
	px = img.load()
	for y in range(CELL_H):
		for x in range(CELL_W):
			if spx[x, y][3] != 0:
				continue
			for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
				nx, ny = x + dx, y + dy
				if 0 <= nx < CELL_W and 0 <= ny < CELL_H and spx[nx, ny][3] > 0:
					px[x, y] = INK
					break


def draw_cell(direction: str, frame: int) -> Image.Image:
	cell = Image.new("RGBA", (CELL_W, CELL_H), T)
	px = cell.load()
	bob = 1 if frame == 1 else 0
	blink = frame == 2

	# Feet & legs (anchored near y=29, inside 24x32 cell)
	if direction in ("down", "up"):
		for lx in (8.5, 14.5):
			_oval(cell, lx, 26.5, 2.6, 2.4, FUR_HI, FUR, FUR_SH)
			# Black sole
			for x in range(int(lx - 2), int(lx + 3)):
				px[x, 28] = BLK_SH
				px[x, 29] = BLK
		# Pants
		_oval(cell, 9.0, 22.8, 2.5, 2.5, FUR_HI, FUR, FUR_SH)
		_oval(cell, 14.0, 22.8, 2.5, 2.5, FUR_HI, FUR, FUR_SH)
	else:
		_oval(cell, 11.5, 26.8, 3.2, 2.2, FUR_HI, FUR, FUR_SH)
		for x in range(9, 15):
			px[x, 28] = BLK_SH
			px[x, 29] = BLK
		_oval(cell, 11.5, 22.8, 2.8, 2.5, FUR_HI, FUR, FUR_SH)

	# Torso: UIT blue T-shirt + white sleeve trim + black panda arms
	ty = 17.5 + bob
	if direction in ("down", "up"):
		# Arms behind/beside shirt
		_oval(cell, 5.8, ty + 1.2, 1.8, 3.2, BLK_HI, BLK, BLK_SH)
		_oval(cell, 17.2, ty + 1.2, 1.8, 3.2, BLK_HI, BLK, BLK_SH)
		_oval(cell, 11.5, ty, 5.2, 4.2, TEE_HI, TEE, TEE_SH)
		# White sleeve cuffs
		for x in (5, 6, 17, 18):
			px[x, int(ty)] = TRIM
		if direction == "down":
			# Subtle UIT chest mark
			for x in range(10, 14):
				px[x, int(ty)] = TRIM
	else:
		_oval(cell, 11.5, ty, 4.2, 4.2, TEE_HI, TEE, TEE_SH)
		arm_x = 12.2 if direction == "right" else 10.8
		_oval(cell, arm_x, ty + 1.5, 1.9, 3.2, BLK_HI, BLK, BLK_SH)
		px[int(arm_x), int(ty - 1)] = TRIM
		px[int(arm_x + 1), int(ty - 1)] = TRIM

	# Ears
	hy = 8.5 + bob
	if direction in ("down", "up"):
		_oval(cell, 5.8, hy - 4.5, 2.4, 2.4, BLK_HI, BLK, BLK_SH)
		_oval(cell, 17.2, hy - 4.5, 2.4, 2.4, BLK_HI, BLK, BLK_SH)
	elif direction == "left":
		_oval(cell, 10.0, hy - 4.8, 2.3, 2.3, BLK_HI, BLK, BLK_SH)
		_oval(cell, 14.5, hy - 4.3, 2.0, 2.0, BLK_HI, BLK, BLK_SH)
	else:
		_oval(cell, 13.0, hy - 4.8, 2.3, 2.3, BLK_HI, BLK, BLK_SH)
		_oval(cell, 8.5, hy - 4.3, 2.0, 2.0, BLK_HI, BLK, BLK_SH)

	# Round panda head
	_oval(cell, 11.5, hy, 6.4, 5.6, FUR_HI, FUR, FUR_SH)

	# Facial features (dark mask + bright eyes + snout + heart nose)
	if direction == "down":
		# Dark mask band
		_oval(cell, 11.5, hy + 0.2, 4.8, 2.3, BLK_HI, BLK, BLK_SH)
		# Snout
		_oval(cell, 11.5, hy + 2.7, 2.2, 1.4, FUR_HI, FUR, FUR_SH)
		px[11, int(hy + 2)] = BLK_SH
		px[12, int(hy + 2)] = BLK_SH
		# Eyes
		if not blink:
			for ex in (9, 14):
				px[ex, int(hy)] = EYE
				px[ex, int(hy + 1)] = EYE_RING
		else:
			for ex in (9, 14):
				px[ex, int(hy + 1)] = EYE_RING
	elif direction == "left":
		_oval(cell, 8.2, hy + 0.2, 2.6, 2.2, BLK_HI, BLK, BLK_SH)
		_oval(cell, 6.2, hy + 2.5, 1.6, 1.2, FUR_HI, FUR, FUR_SH)
		px[5, int(hy + 2)] = BLK_SH
		if not blink:
			px[7, int(hy)] = EYE
			px[7, int(hy + 1)] = EYE_RING
		else:
			px[7, int(hy + 1)] = EYE_RING
	elif direction == "right":
		_oval(cell, 14.8, hy + 0.2, 2.6, 2.2, BLK_HI, BLK, BLK_SH)
		_oval(cell, 16.8, hy + 2.5, 1.6, 1.2, FUR_HI, FUR, FUR_SH)
		px[18, int(hy + 2)] = BLK_SH
		if not blink:
			px[16, int(hy)] = EYE
			px[16, int(hy + 1)] = EYE_RING
		else:
			px[16, int(hy + 1)] = EYE_RING

	_outline(cell)
	return cell


def build_sheet() -> Image.Image:
	sheet = Image.new("RGBA", (CELL_W * COLS, CELL_H * ROWS), T)
	for r, direction in enumerate(("down", "left", "right", "up")):
		for c in range(COLS):
			sheet.alpha_composite(draw_cell(direction, c), (c * CELL_W, r * CELL_H))
	return sheet


def main() -> int:
	parser = argparse.ArgumentParser(description=__doc__)
	parser.add_argument("--check", action="store_true", help="verify disk PNG matches generated output without writing")
	args = parser.parse_args()
	sheet = build_sheet()
	if args.check:
		if not OUT.exists() or Image.open(OUT).convert("RGBA").tobytes() != sheet.tobytes():
			print(f"STALE: {OUT.relative_to(ROOT)}", file=sys.stderr)
			return 1
		print(f"{OUT.relative_to(ROOT)} up to date")
		return 0
	OUT.parent.mkdir(parents=True, exist_ok=True)
	buf = io.BytesIO()
	sheet.save(buf, "PNG", optimize=True)
	OUT.write_bytes(buf.getvalue())
	print(f"Wrote {OUT.relative_to(ROOT)}")
	return 0


if __name__ == "__main__":
	raise SystemExit(main())
