"""Deterministic generator for University Pixel Life Character & Item Overhaul (v03):
  1. char_paperdoll_v03 (288x128 sheets = 12 cols x 4 dirs of 24x32 padded semi-chibi cells)
  2. ui_g12_wardrobe_icons_v02 (dedicated 24x24 3/4 pixel-art item & wardrobe icons — zero cut_icon crops)
  3. npc_portraits_v01 (9 native 48x48 bust-up dialogue portraits: Gate Guard, Guide An, Lecturer Bien x 3 expressions)
  4. minigame_headgear_v01 (8 chibi 40x36 side-view headgear & glasses overlays anchored to `head` of 64x96 athlete_v02)
  5. minigame_headgear_v02 (8 side-view 52x42 overlays drawn on the athlete_v02 head; `--only headgear` writes just these)

Option B (100% Public-Repo-Safe, deterministic Python pixel-cluster art, no image model, no paid API).
Strictly adheres to upl_core_v1, upl_avatar_v1, upl_flag_v1, and upl_gold_v1 with 100% binary alpha (0 or 255).
"""
from __future__ import annotations
from pathlib import Path
from PIL import Image
import argparse
import json

ROOT = Path(__file__).resolve().parents[3]
CW, CH = 24, 32
COLS = [
	"idle0", "idle1", "blink",
	"walk0", "walk1", "walk2", "walk3", "walk4", "walk5",
	"sit", "raise_hand", "item_overhead",
]
DIRS = ["down", "left", "right", "up"]


def hx(c: str) -> tuple[int, int, int, int]:
	c = c.lstrip("#")
	return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), 255)


OUTLINE = hx("#222034")
SKIN_TONES = {
	"skin_light": [hx("#ffe3c2"), hx("#f6cfa6"), hx("#dba07c"), hx("#a8685a")],
	"skin_medium": [hx("#f2bf93"), hx("#e3a77d"), hx("#c27f5f"), hx("#8c5249")],
	"skin_tan": [hx("#d39a72"), hx("#b9775a"), hx("#925540"), hx("#653733")],
}
HAIR_COLOURS = {
	"hair_black": [hx("#4b3a4c"), hx("#2b1d2a"), hx("#1d1320"), hx("#140c18")],
	"hair_dark_brown": [hx("#94603d"), hx("#6e432b"), hx("#523023"), hx("#3a201d")],
	"hair_brown": [hx("#c38558"), hx("#9b6440"), hx("#774631"), hx("#552f27")],
	"hair_blonde": [hx("#e8c27d"), hx("#c99a5b"), hx("#a2733f"), hx("#795030")],
	"hair_grey": [hx("#b7bcc6"), hx("#8a8f99"), hx("#686b7a"), hx("#4a4b5b")],
	"hair_red": [hx("#d97a5c"), hx("#b5524a"), hx("#8b3a3e"), hx("#652a3b")],
}
SKIN_KEY = SKIN_TONES["skin_light"]
HAIR_KEY = HAIR_COLOURS["hair_brown"]

RAMPS = {
	"shoe": [hx("#6a5a70"), hx("#463a4e"), hx("#33293a"), hx("#261e2c")],
	"shoe_black": [hx("#696a6a"), hx("#3f3f55"), hx("#261e2c"), hx("#222034")],
	"jeans": [hx("#6a80a8"), hx("#45577d"), hx("#323f5e"), hx("#232c45")],
	"kaki": [hx("#d6bd8a"), hx("#b2966a"), hx("#8b724e"), hx("#634f39")],
	"slacks_navy": [hx("#3d4c9c"), hx("#283884"), hx("#1d2966"), hx("#141c4a")],
	"skirt_navy": [hx("#5a6fb8"), hx("#3d4f96"), hx("#2c3a75"), hx("#1f2a57")],
	"tee": [hx("#ec8a6e"), hx("#cf5f50"), hx("#a24343"), hx("#73304a")],
	"shirt": [hx("#f6f3ea"), hx("#dcd6c8"), hx("#b0aa9d"), hx("#7e7a7c")],
	"hoodie": [hx("#86b46f"), hx("#5e8d55"), hx("#426844"), hx("#2d4838")],
	"polo": [hx("#fbfcff"), hx("#e2e7f1"), hx("#b6bfd6"), hx("#828cab")],
	"uit_blue": [hx("#3a7fe8"), hx("#0954d3"), hx("#0b3fa6"), hx("#0f2c96")],
	"faculty": [hx("#5a6fb8"), hx("#3d4f96"), hx("#2c3a75"), hx("#1f2a57")],
	"club": [hx("#a99ad6"), hx("#7d6bb5"), hx("#5a4a8f"), hx("#3d3166")],
	"youth_union": [hx("#4a68d8"), hx("#2c47b4"), hx("#1f3593"), hx("#152570")],
	"raincoat": [hx("#ffe98a"), hx("#f2c53d"), hx("#c99a24"), hx("#8f6a1c")],
	"mhx": [hx("#a3dd7f"), hx("#5fae47"), hx("#3f8638"), hx("#2d5e30")],
	"xyt": [hx("#f27a6e"), hx("#d63a3a"), hx("#a3262f"), hx("#6e1a2a")],
	"gown": [hx("#5d5e74"), hx("#3e3e54"), hx("#2c2b40"), hx("#1c1a2b")],
	"guard_shirt": [hx("#8bbbc1"), hx("#558999"), hx("#35566b"), hx("#263e4d")],
	"lecturer_vest": [hx("#5d5e74"), hx("#3e3e54"), hx("#2c2b40"), hx("#1c1a2b")],
	"bag_navy": [hx("#3d4c9c"), hx("#283884"), hx("#1d2966"), hx("#141c4a")],
	"bag_red": [hx("#e0525a"), hx("#c0303c"), hx("#8f2232"), hx("#651a2c")],
	"bag_yellow": [hx("#fbe08a"), hx("#f2b632"), hx("#c48a22"), hx("#8a5e1a")],
	"intern": [hx("#ffb066"), hx("#f08a2e"), hx("#c4641e"), hx("#8a4416")],
	"gold": [hx("#fff1a6"), hx("#f7d44c"), hx("#e5ac47"), hx("#a8742c")],
	"red": [hx("#f07a6e"), hx("#d8343a"), hx("#a3222f"), hx("#6e1a2a")],
	"cream": [hx("#fbfcff"), hx("#eee5cf"), hx("#c7c7b3"), hx("#9b9c91")],
	"dark": [hx("#9b9c91"), hx("#696a6a"), hx("#3f3f55"), hx("#222034")],
	"cool": [hx("#fbfcff"), hx("#8bbbc1"), hx("#558999"), hx("#35566b")],
	"headband": [hx("#e5ac69"), hx("#c46c56"), hx("#914b4b"), hx("#674c3b")],
}


def clean_alpha(img: Image.Image) -> Image.Image:
	"""Enforces strict binary alpha (0/255) and zeroes RGB under alpha 0."""
	px = img.load()
	w, h = img.size
	for y in range(h):
		for x in range(w):
			r, g, b, a = px[x, y]
			if a < 128:
				px[x, y] = (0, 0, 0, 0)
			else:
				px[x, y] = (r, g, b, 255)
	return img


def pose_params(col: str) -> dict:
	table = {
		"idle0":         {"bob": 0, "head_bob": 0, "swing": 0,  "stride": 0,  "blink": False, "mode": "stand"},
		"idle1":         {"bob": 1, "head_bob": 1, "swing": 0,  "stride": 0,  "blink": False, "mode": "stand"},
		"blink":         {"bob": 0, "head_bob": 0, "swing": 0,  "stride": 0,  "blink": True,  "mode": "stand"},
		"walk0":         {"bob": 1, "head_bob": 1, "swing": -2, "stride": -2, "blink": False, "mode": "walk"},
		"walk1":         {"bob": 0, "head_bob": 0, "swing": -1, "stride": -1, "blink": False, "mode": "walk"},
		"walk2":         {"bob": 0, "head_bob": 0, "swing": 0,  "stride": 0,  "blink": False, "mode": "walk_pass"},
		"walk3":         {"bob": 1, "head_bob": 1, "swing": 2,  "stride": 2,  "blink": False, "mode": "walk"},
		"walk4":         {"bob": 0, "head_bob": 0, "swing": 1,  "stride": 1,  "blink": False, "mode": "walk"},
		"walk5":         {"bob": 0, "head_bob": 0, "swing": 0,  "stride": 0,  "blink": False, "mode": "walk_pass"},
		"sit":           {"bob": 2, "head_bob": 2, "swing": 0,  "stride": 0,  "blink": False, "mode": "sit"},
		"raise_hand":    {"bob": 0, "head_bob": 0, "swing": 0,  "stride": 0,  "blink": False, "mode": "raise"},
		"item_overhead": {"bob": 0, "head_bob": 0, "swing": 0,  "stride": 0,  "blink": False, "mode": "overhead"},
	}
	return table[col]


def add_outer_outline(
	img: Image.Image,
	selective_top_col: tuple | None = None,
	interior_mask: Image.Image | None = None,
	interior_shade: tuple | None = None,
) -> Image.Image:
	out = img.copy()
	src = img.load()
	dst = out.load()
	mpx = interior_mask.load() if interior_mask is not None else None
	w, h = img.size
	for y in range(h):
		for x in range(w):
			if src[x, y][3] == 0:
				has_nb = False
				top_nb = False
				for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
					nx, ny = x + dx, y + dy
					if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 0:
						has_nb = True
						if dy == 1 and y < 8:
							top_nb = True
				if has_nb:
					if mpx is not None and mpx[x, y][3] > 0:
						if interior_shade is not None and y > 0 and src[x, y - 1][3] > 0:
							dst[x, y] = interior_shade
					else:
						dst[x, y] = selective_top_col if (selective_top_col and top_nb and x < 13) else OUTLINE
	return out


def shade4(ramp: list[tuple], x: int, y: int, cx: float, cy: float, rx: float, ry: float) -> tuple:
	nx = (x - cx) / max(rx, 1.0)
	ny = (y - cy) / max(ry, 1.0)
	dot = -0.62 * nx - 0.78 * ny
	if dot > 0.36:
		return ramp[0]
	elif dot > -0.15:
		return ramp[1]
	elif dot > -0.58:
		return ramp[2]
	return ramp[3]


# ==============================================================================
# PART 1: 24x32 PAPERDOLL v03 SHEETS (ALL G4/G12 + GLASSES + 3 NPC ARCHETYPES)
# ==============================================================================

TOP_SPECS = [
	("tee", RAMPS["tee"], False, "standard"),
	("shirt", RAMPS["shirt"], True, "standard"),
	("hoodie", RAMPS["hoodie"], True, "standard"),
	("uit_polo", RAMPS["polo"], False, "standard"),
	("faculty_shirt", RAMPS["faculty"], False, "standard"),
	("club_shirt", RAMPS["club"], False, "standard"),
	("youth_union", RAMPS["youth_union"], False, "standard"),
	("raincoat", RAMPS["raincoat"], True, "standard"),
	("mhx", RAMPS["mhx"], False, "standard"),
	("xyt", RAMPS["xyt"], False, "standard"),
	("grad_gown", RAMPS["gown"], True, "standard"),
	("guard_uniform", RAMPS["guard_shirt"], False, "broad"),
	("lecturer_vest", RAMPS["lecturer_vest"], True, "broad"),
]


def draw_body_and_clothes_frame(direction: str, col: str) -> dict[str, Image.Image]:
	p = pose_params(col)
	bob, hb, swing, stride, mode = p["bob"], p["head_bob"], p["swing"], p["stride"], p["mode"]
	hy0 = 4 + hb
	ty0 = 16 + bob
	ty1 = 24 + bob if mode != "sit" else 25

	out: dict[str, Image.Image] = {}

	for build in ("standard", "broad"):
		body_fill = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
		face_det = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
		bpx = body_fill.load()
		fpx = face_det.load()
		torso_hw = 4 if build == "standard" else 5

		# Head & neck. The face stays light (owner, 2026-11-28: the diagonal shade4 bands made it look dark): the
		# lightest skin tone, the next one on the side away from the light and along the jaw, and the shade tone only
		# at the chin's corners.
		widths = (6, 8, 10, 10, 10, 10, 10, 10, 10, 8, 6)
		for dy, w in enumerate(widths):
			y = hy0 + dy
			left, right = 12 - w // 2, 12 + w // 2 - 1
			for x in range(left, right + 1):
				shaded_side = x == right if direction != "right" else x == left
				if dy == len(widths) - 1 and x in (left, right):
					bpx[x, y] = SKIN_KEY[2]
				elif dy >= len(widths) - 2 or shaded_side:
					bpx[x, y] = SKIN_KEY[1]
				else:
					bpx[x, y] = SKIN_KEY[0]
		if direction == "right":
			bpx[6, hy0 + 6] = SKIN_KEY[2]; bpx[6, hy0 + 7] = SKIN_KEY[3]
		for y in (hy0 + 11, hy0 + 12):
			for x in range(10, 14):
				bpx[x, y] = SKIN_KEY[2] if y == hy0 + 11 else SKIN_KEY[1]

		# Expressive vertical eyes + eyebrows
		ey = hy0 + 7
		if direction == "down":
			fpx[8, ey - 2] = HAIR_KEY[2]; fpx[9, ey - 2] = HAIR_KEY[2]
			fpx[14, ey - 2] = HAIR_KEY[2]; fpx[15, ey - 2] = HAIR_KEY[2]
			if p["blink"] or mode == "overhead":
				if mode == "overhead":
					fpx[8, ey + 1] = OUTLINE; fpx[9, ey] = OUTLINE
					fpx[14, ey] = OUTLINE; fpx[15, ey + 1] = OUTLINE
				else:
					fpx[8, ey + 1] = OUTLINE; fpx[9, ey + 1] = OUTLINE
					fpx[14, ey + 1] = OUTLINE; fpx[15, ey + 1] = OUTLINE
			else:
				for ex in (9, 14):
					fpx[ex, ey] = OUTLINE
					fpx[ex, ey + 1] = hx("#674c3b")
					fpx[ex, ey - 1] = SKIN_KEY[0]
				fpx[8, ey + 1] = SKIN_KEY[2]; fpx[15, ey + 1] = SKIN_KEY[2]
		elif direction == "right":
			fpx[14, ey - 2] = HAIR_KEY[2]; fpx[15, ey - 2] = HAIR_KEY[2]
			if p["blink"]:
				fpx[14, ey + 1] = OUTLINE; fpx[15, ey + 1] = OUTLINE
			else:
				fpx[15, ey] = OUTLINE; fpx[15, ey + 1] = hx("#674c3b")
				fpx[14, ey] = SKIN_KEY[0]; fpx[14, ey + 1] = SKIN_KEY[2]

		# Legs & shoes
		leg_cells: list[tuple[int, int, str, bool]] = []
		if mode == "sit":
			if direction in ("down", "up"):
				for y in range(25, 28):
					for x in range(8, 16):
						leg_cells.append((x, y, "pant", x in (11, 12)))
				for x in (8, 9, 10, 13, 14, 15):
					leg_cells.append((x, 28, "shoe", False))
					leg_cells.append((x, 29, "shoe", True))
			else:
				for y in (25, 26):
					for x in range(9, 17):
						leg_cells.append((x, y, "pant", y == 26 and x < 14))
				for y in (27, 28):
					for x in range(14, 17):
						leg_cells.append((x, y, "pant", x == 14))
				for x in range(14, 18):
					leg_cells.append((x, 29, "shoe", False))
		else:
			if direction in ("down", "up"):
				l_dy = -1 if stride < 0 else (1 if stride > 0 else 0)
				r_dy = 1 if stride < 0 else (-1 if stride > 0 else 0)
				for side_idx, (xs, dy_leg) in enumerate(((range(9, 12), l_dy), (range(12, 15), r_dy))):
					far = (dy_leg < 0)
					top_y = 24 + bob
					bot_y = 29 + min(dy_leg, 0)
					for y in range(top_y, bot_y):
						for x in xs:
							leg_cells.append((x, y, "pant", far or (side_idx == 0 and x == 11)))
					for x in xs:
						leg_cells.append((x, bot_y, "shoe", far))
						if bot_y + 1 <= 30:
							leg_cells.append((x, bot_y + 1, "shoe", True))
			else:
				if stride == 0:
					for y in range(24 + bob, 29):
						for x in range(10, 14):
							leg_cells.append((x, y, "pant", x == 10))
					for x in range(10, 15):
						leg_cells.append((x, 29, "shoe", False))
						leg_cells.append((x, 30, "shoe", True))
				else:
					lead_x = 13 + abs(stride)
					trail_x = 10 - abs(stride)
					legs_order = [(trail_x, True), (lead_x, False)] if stride > 0 else [(lead_x, True), (trail_x, False)]
					for lx, is_far in legs_order:
						for i, y in enumerate(range(24 + bob, 29)):
							cx_leg = int(round(11.5 + (lx - 11.5) * ((i + 1) / 5.0)))
							for x in range(cx_leg - 1, cx_leg + 2):
								leg_cells.append((x, y, "pant", is_far))
						for x in range(lx - 1, lx + 3):
							leg_cells.append((x, 29, "shoe", is_far))

		for (x, y, part, is_far) in leg_cells:
			bpx[x, y] = RAMPS["shoe"][3 if is_far else 1] if part == "shoe" else SKIN_KEY[2 if is_far else 1]

		# Torso & arms
		torso_cells: list[tuple[int, int]] = []
		arm_cells: list[tuple[int, int, str, bool]] = []
		far_hand_cells: list[tuple[int, int]] = []

		if direction in ("down", "up"):
			for y in range(ty0, ty1):
				hw = torso_hw if y > ty0 else torso_hw - 1
				for x in range(12 - hw, 12 + hw):
					torso_cells.append((x, y))
			lx_arm = 12 - torso_hw - 2
			rx_arm = 12 + torso_hw
			for side_name, ax0 in (("left_arm", lx_arm), ("right_arm", rx_arm)):
				is_raise = (mode == "raise" and ((direction == "down" and side_name == "right_arm") or (direction == "up" and side_name == "left_arm")))
				is_over = (mode == "overhead")
				if is_raise or is_over:
					out_x = (5 if side_name == "left_arm" else 17)
					ay_top = hy0 + 2 if is_raise else hy0
					for y in range(ay_top, ty0 + 3):
						sh_x = ax0 if y >= ty0 else out_x
						for x in range(sh_x, sh_x + 2):
							kind = "hand" if y <= ay_top + 1 else ("lower" if y <= ay_top + 4 else "upper")
							arm_cells.append((x, y, kind, False))
				else:
					arm_shift = (swing // 2) if side_name == "left_arm" else (-swing // 2)
					if direction == "up":
						arm_shift = -arm_shift
					ay0 = ty0 + 1
					ay1 = ty1 - (1 if arm_shift < 0 else 0) + (1 if arm_shift > 0 else 0)
					for y in range(ay0, ay1 + 1):
						for x in range(ax0, ax0 + 2):
							seam = (side_name == "left_arm" and x == ax0 + 1) or (side_name == "right_arm" and x == ax0)
							kind = "hand" if y >= ay1 - 1 else ("lower" if y >= ay0 + 3 else "upper")
							arm_cells.append((x, y, kind, seam))
		else:
			sw_torso = 3 if build == "standard" else 4
			for y in range(ty0, ty1):
				for x in range(12 - sw_torso, 12 + sw_torso):
					torso_cells.append((x, y))
			if mode in ("raise", "overhead"):
				for y in range(hy0 + 1, ty0 + 3):
					ax = 16 if y < ty0 else 14
					for x in (ax, ax + 1):
						kind = "hand" if y <= hy0 + 2 else ("lower" if y <= hy0 + 5 else "upper")
						arm_cells.append((x, y, kind, False))
			else:
				for i, y in enumerate(range(ty0 + 1, ty1 + 1)):
					ax = int(round(11.5 + (-swing * 1.6) * (i / 6.0)))
					for x in (ax, ax + 1):
						kind = "hand" if i >= 5 else ("lower" if i >= 3 else "upper")
						arm_cells.append((x, y, kind, x == ax and swing == 0))
				if abs(swing) >= 2:
					fx = 12 + (3 if swing > 0 else -4)
					far_hand_cells.extend([(fx, ty1 - 1), (fx, ty1)])

		for (x, y) in far_hand_cells:
			bpx[x, y] = SKIN_KEY[3]
		for (x, y) in torso_cells:
			bpx[x, y] = shade4(SKIN_KEY, x, y, 11.5, ty0 + 4.0, 5.0, 5.0)
		for (x, y, kind, seam) in arm_cells:
			bpx[x, y] = SKIN_KEY[2 if seam else (0 if x < 12 else 1)]

		if build == "standard":
			body_out = add_outer_outline(body_fill)
			body_out.alpha_composite(face_det)
			out["body"] = body_out
			# Masks for build_paperdoll_v03_sheets (never saved): the head, where hair keeps no side outline, and a
			# raised arm with its outline, which no hair, glasses or hat may cover.
			head_mask = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
			hmpx = head_mask.load()
			for dy, w in enumerate(widths):
				for x in range(12 - w // 2, 12 + w // 2):
					hmpx[x, hy0 + dy] = (255, 255, 255, 255)
			out["_head"] = head_mask
			if mode in ("raise", "overhead"):
				arm_mask = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
				ampx = arm_mask.load()
				for (x, y, _kind, _seam) in arm_cells:
					if y <= ty0:
						for dx in (-1, 0, 1):
							for dy in (-1, 0, 1):
								if 0 <= x + dx < CW and 0 <= y + dy < CH:
									ampx[x + dx, y + dy] = (255, 255, 255, 255)
				out["_arm"] = arm_mask

			# Bottoms
			for bname, bramp in (("bottom_jeans", RAMPS["jeans"]), ("bottom_kaki", RAMPS["kaki"]), ("bottom_slacks_navy", RAMPS["slacks_navy"])):
				bim = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
				bp = bim.load()
				for (x, y, part, is_far) in leg_cells:
					if part == "pant":
						bp[x, y] = bramp[3 if is_far else (1 if x < 12 else 2)]
				out[bname] = add_outer_outline(bim, interior_mask=body_fill, interior_shade=bramp[3])

			# Pleated navy skirt (for Chị An & female students)
			skim = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
			skp = skim.load()
			for (x, y, part, is_far) in leg_cells:
				if part == "pant" and y <= 26:
					skp[x, y] = RAMPS["skirt_navy"][3 if is_far else (1 if x < 12 else 2)]
			if mode != "sit":
				for y in (24 + bob, 25 + bob, 26 + bob):
					w_sk = 8 if y < 26 + bob else 10
					for x in range(12 - w_sk // 2, 12 + w_sk // 2):
						skp[x, y] = RAMPS["skirt_navy"][0 if x < 11 else (1 if x < 14 else 2)]
			out["bottom_skirt_navy"] = add_outer_outline(skim, interior_mask=body_fill, interior_shade=RAMPS["skirt_navy"][3])

			# Lanyard (student blue & intern orange)
			for lkey, lramp in (("lanyard", RAMPS["uit_blue"]), ("lanyard_intern", RAMPS["intern"])):
				lim = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
				lpx = lim.load()
				if direction == "down":
					lpx[10, ty0] = lramp[1]; lpx[13, ty0] = lramp[1]
					lpx[10, ty0 + 1] = lramp[1]; lpx[13, ty0 + 1] = lramp[1]
					lpx[11, ty0 + 2] = lramp[1]; lpx[12, ty0 + 2] = lramp[1]
					for y in range(ty0 + 3, ty0 + 6):
						lpx[11, y] = lramp[1] if y == ty0 + 3 else RAMPS["cream"][0]
						lpx[12, y] = lramp[1] if y == ty0 + 3 else RAMPS["cream"][1]
				elif direction == "right":
					lpx[12, ty0] = lramp[1]
					lpx[13, ty0 + 1] = lramp[1]; lpx[13, ty0 + 2] = lramp[1]
					lpx[13, ty0 + 3] = RAMPS["cream"][0]; lpx[13, ty0 + 4] = RAMPS["cream"][1]
				out[lkey] = lim

		# Tops matching this build
		for tname, tramp, long_slv, tbuild in TOP_SPECS:
			if tbuild != build:
				continue
			tim = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
			tpx = tim.load()
			for (x, y) in torso_cells:
				tpx[x, y] = shade4(tramp, x, y, 11.5, ty0 + 3.5, 5.0, 5.5)
			for (x, y, kind, seam) in arm_cells:
				if kind == "upper" or (long_slv and kind == "lower"):
					tpx[x, y] = tramp[3] if seam else shade4(tramp, x, y, 11.5, ty0 + 3.5, 6.0, 5.5)

			# Full-body graduation gown covers legs down to ankles + UIT blue/gold stole!
			if tname == "grad_gown":
				for (x, y, part, is_far) in leg_cells:
					if part == "pant" and y <= 28:
						tpx[x, y] = tramp[3 if is_far else (1 if x < 12 else 2)]
				if mode != "sit":
					for y in range(24 + bob, 28):
						for x in range(8, 16):
							tpx[x, y] = shade4(tramp, x, y, 11.5, 25.0, 5.0, 4.0)
				if direction == "down":
					for dy in range(6):
						tpx[10, ty0 + dy] = RAMPS["uit_blue"][1] if dy < 4 else RAMPS["gold"][1]
						tpx[13, ty0 + dy] = RAMPS["uit_blue"][1] if dy < 4 else RAMPS["gold"][1]
			elif tname == "uit_polo":
				ub = RAMPS["uit_blue"]
				for (x, y, kind, seam) in arm_cells:
					if kind == "upper" and y == ty0 + 3:
						tpx[x, y] = ub[1]
				if direction == "down":
					for x in (9, 10, 13, 14):
						tpx[x, ty0] = ub[1]
					tpx[10, ty0 + 1] = ub[1]; tpx[13, ty0 + 1] = ub[2]
					tpx[11, ty0 + 1] = tramp[0]; tpx[12, ty0 + 1] = ub[1]
					tpx[11, ty0 + 2] = tramp[0]; tpx[12, ty0 + 2] = ub[1]
					tpx[13, ty0 + 2] = ub[0]; tpx[14, ty0 + 2] = ub[1]
				elif direction == "up":
					for x in range(9, 15):
						tpx[x, ty0] = ub[1]
				else:
					for x in range(10, 14):
						tpx[x, ty0] = ub[1]
			elif tname == "shirt":
				if direction == "down":
					for y in range(ty0 + 1, ty1):
						tpx[12, y] = tramp[2]
					tpx[10, ty0] = tramp[0]; tpx[13, ty0] = tramp[0]
			elif tname == "hoodie":
				if direction == "down":
					tpx[10, ty0 + 1] = RAMPS["cream"][1]; tpx[10, ty0 + 2] = RAMPS["cream"][1]
					tpx[13, ty0 + 1] = RAMPS["cream"][1]; tpx[13, ty0 + 2] = RAMPS["cream"][1]
					for x in range(9, 15):
						tpx[x, ty1 - 2] = tramp[2]
				elif direction == "up":
					for x in range(9, 15):
						tpx[x, ty0] = tramp[0]; tpx[x, ty0 + 1] = tramp[2]
			elif tname == "youth_union":
				if direction == "down":
					tpx[9, ty0] = tramp[0]; tpx[10, ty0 + 1] = tramp[0]
					tpx[14, ty0] = tramp[2]; tpx[13, ty0 + 1] = tramp[2]
					for y in range(ty0 + 2, ty1):
						tpx[12, y] = tramp[0] if y % 2 == 0 else tramp[2]
					tpx[13, ty0 + 2] = RAMPS["cream"][0]; tpx[14, ty0 + 2] = RAMPS["cream"][0]
					tpx[13, ty0 + 3] = RAMPS["red"][1];   tpx[14, ty0 + 3] = RAMPS["gold"][1]
			elif tname in ("faculty_shirt", "club_shirt", "mhx", "xyt"):
				if direction == "down":
					tpx[13, ty0 + 2] = RAMPS["cream"][0]
					tpx[14, ty0 + 2] = RAMPS["gold"][1] if tname in ("mhx", "xyt") else RAMPS["uit_blue"][0]
			elif tname == "raincoat":
				# Poncho hem drape
				if mode != "sit":
					for x in range(8, 16):
						tpx[x, ty1] = tramp[2]
			elif tname == "guard_uniform":
				nv = RAMPS["slacks_navy"]
				for (x, y) in torso_cells:
					if y == ty1 - 1:
						tpx[x, y] = nv[3]
				if direction in ("down", "up"):
					tpx[7, ty0] = nv[1]; tpx[8, ty0] = nv[1]; tpx[9, ty0] = RAMPS["gold"][1]
					tpx[14, ty0] = RAMPS["gold"][2]; tpx[15, ty0] = nv[2]; tpx[16, ty0] = nv[2]
					if direction == "down":
						tpx[11, ty1 - 1] = RAMPS["gold"][1]; tpx[12, ty1 - 1] = RAMPS["gold"][2]
						for y in range(ty0 + 1, ty1 - 1):
							tpx[12, y] = nv[2]
						tpx[14, ty0 + 2] = RAMPS["gold"][1]
				else:
					tpx[11, ty0] = nv[1]; tpx[12, ty0] = RAMPS["gold"][1]
					tpx[14, ty1 - 1] = RAMPS["gold"][1]
			elif tname == "lecturer_vest":
				cr = RAMPS["cream"]
				if direction == "down":
					for y in range(ty0, ty0 + 5):
						tpx[11, y] = cr[0]; tpx[12, y] = cr[1]
					for y in range(ty0 + 1, ty0 + 6):
						tpx[12, y] = RAMPS["red"][1 if y < ty0 + 4 else 2]
				elif direction == "right":
					for y in range(ty0, ty0 + 4):
						tpx[14, y] = cr[1]
					tpx[14, ty0 + 2] = RAMPS["red"][1]

			# Broad-build NPC tops outline cleanly on outer silhouette too
			mask_use = body_fill if (build == "standard" and tname not in ("grad_gown", "raincoat")) else None
			out[f"top_{tname}"] = add_outer_outline(tim, interior_mask=mask_use, interior_shade=tramp[3])

	return out


def draw_hair_glasses_gear_frame(direction: str, col: str) -> dict[str, Image.Image]:
	p = pose_params(col)
	hb, bob, swing, mode = p["head_bob"], p["bob"], p["swing"], p["mode"]
	hy0 = 4 + hb
	ty0 = 16 + bob
	sec_lag = -1 if abs(p["stride"]) == 2 else 0
	res: dict[str, Image.Image] = {}

	# 1. Hairstyles (6 player + 1 lecturer silver-streaked)
	for style in ("short", "side_part", "curly", "ponytail", "long", "bun", "lecturer_silver"):
		front = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
		back = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
		fpx = front.load()
		bpx = back.load()
		hk = HAIR_KEY

		crown_rows = [(hy0 - 1, 6), (hy0, 10), (hy0 + 1, 12), (hy0 + 2, 12), (hy0 + 3, 10 if direction != "up" else 12)]
		if style == "curly":
			crown_rows = [(hy0 - 2, 8), (hy0 - 1, 12), (hy0, 14), (hy0 + 1, 14), (hy0 + 2, 14), (hy0 + 3, 12)]

		for y, w in crown_rows:
			for x in range(12 - w // 2, 12 + w // 2):
				if direction == "down" and y == hy0 + 3:
					if style in ("side_part", "lecturer_silver") and x in (9, 10):
						continue
					if style == "bun" and x in (11, 12):
						continue
					if style == "ponytail" and 9 <= x <= 14:
						fpx[x, y] = SKIN_KEY[2]
						continue
				c = shade4(hk, x, y, 11.0, hy0 + 1.5, 6.5, 4.5)
				if style == "curly" and (x + y) % 3 == 0:
					c = hk[0] if x < 12 else hk[3]
				fpx[x, y] = c

		if direction == "up":
			for y in range(hy0 + 4, hy0 + 10):
				w = 12 if y < hy0 + 8 else 10
				for x in range(12 - w // 2, 12 + w // 2):
					fpx[x, y] = shade4(hk, x, y, 11.5, hy0 + 3.0, 6.0, 6.0)
		elif direction == "right":
			for y in range(hy0 + 3, hy0 + 10):
				for x in range(6, 10 if y < hy0 + 7 else 9):
					fpx[x, y] = shade4(hk, x, y, 10.5, hy0 + 3.0, 5.5, 5.5)
		elif direction == "down":
			for y in range(hy0 + 2, hy0 + 8):
				fpx[6, y] = hk[1]; fpx[17, y] = hk[2]
				if y <= hy0 + 4:
					fpx[7, y] = hk[1]; fpx[16, y] = hk[2]

		if style == "bun":
			by0 = hy0 - 4 + sec_lag
			for dy, w in enumerate((4, 6, 6, 4)):
				bx = 12 if direction != "right" else 8
				for x in range(bx - w // 2, bx + w // 2):
					fpx[x, by0 + dy] = hk[0] if dy <= 1 and x < bx else hk[2]
		elif style == "ponytail":
			py0 = hy0 + 3 + sec_lag
			if direction == "up":
				for dy in range(6):
					for x in range(10, 14):
						bpx[x, py0 + 3 + dy] = hk[1 if dy < 3 else 2]
			elif direction == "right":
				for dy, xs in enumerate(((4, 5), (3, 4, 5), (3, 4), (3, 4), (4,))):
					for x in xs:
						bpx[x, py0 + dy] = hk[1 if dy < 2 else 2]
		elif style == "long":
			for y in range(hy0 + 4, hy0 + 15 + sec_lag):
				if direction == "down":
					fpx[6, y] = hk[1]; fpx[7, y] = hk[2]
					fpx[16, y] = hk[2]; fpx[17, y] = hk[3]
				elif direction == "up":
					for x in range(6, 18):
						bpx[x, y] = shade4(hk, x, y, 11.5, hy0 + 6.0, 6.5, 8.0)
				elif direction == "right":
					for x in range(5, 10):
						bpx[x, y] = shade4(hk, x, y, 8.0, hy0 + 6.0, 4.0, 8.0)
		elif style == "lecturer_silver":
			sv = HAIR_COLOURS["hair_grey"]
			if direction == "down":
				for y in range(hy0 + 3, hy0 + 8):
					fpx[6, y] = sv[0]; fpx[7, y] = sv[1]
					fpx[16, y] = sv[1]; fpx[17, y] = sv[2]
			elif direction == "right":
				for y in range(hy0 + 3, hy0 + 8):
					fpx[8, y] = sv[0]; fpx[9, y] = sv[1]

		merged = add_outer_outline(back) if style in ("ponytail", "long") else back
		merged.alpha_composite(add_outer_outline(front, selective_top_col=hk[3]))
		res[f"hair_{style}"] = merged
		# Worn under a hat that covers the hair (AvatarOption.covers_hair): every hat covers the head from row hy0 + 1
		# up, so the hair above it goes (the curly crown, the bun) and nothing pokes through or above the hat.
		capped = merged.copy()
		cppx = capped.load()
		for y in range(0, hy0 + 2):
			for x in range(CW):
				cppx[x, y] = (0, 0, 0, 0)
		res[f"hair_{style}_capped"] = capped

	# 2. HIGH-CLARITY GLASSES v03c (Owner feedback #1: unmistakable rims + white/sky glass reflection!)
	ey = hy0 + 7
	slate = hx("#3f3f55")
	gold_hi, gold_mid, gold_dk = hx("#fff1a6"), hx("#f7d44c"), hx("#a8742c")
	wh, sky = hx("#fbfcff"), hx("#8bbbc1")

	for gstyle in ("glasses_square", "glasses_round"):
		gimg = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
		gpx = gimg.load()
		if gstyle == "glasses_square":
			if direction == "down":
				gpx[6, ey] = OUTLINE; gpx[17, ey] = OUTLINE
				for x in (7, 8, 9, 10, 13, 14, 15, 16):
					gpx[x, ey - 1] = OUTLINE
					gpx[x, ey + 2] = slate if x in (8, 9, 14, 15) else OUTLINE
				gpx[11, ey] = OUTLINE; gpx[12, ey] = OUTLINE
				for y in (ey, ey + 1):
					gpx[7, y] = OUTLINE; gpx[10, y] = slate
					gpx[13, y] = slate;  gpx[16, y] = OUTLINE
				gpx[8, ey] = wh;  gpx[8, ey + 1] = sky
				gpx[15, ey] = wh; gpx[15, ey + 1] = sky
			elif direction == "right":
				for x in range(8, 14):
					gpx[x, ey] = OUTLINE
				for x in range(13, 17):
					gpx[x, ey - 1] = OUTLINE; gpx[x, ey + 2] = OUTLINE
				gpx[13, ey] = OUTLINE; gpx[13, ey + 1] = slate
				gpx[16, ey] = OUTLINE; gpx[16, ey + 1] = OUTLINE
				gpx[14, ey] = wh;      gpx[14, ey + 1] = sky
		else:
			if direction == "down":
				gpx[6, ey] = gold_mid; gpx[17, ey] = gold_mid
				for x in (8, 9, 14, 15):
					gpx[x, ey - 1] = OUTLINE; gpx[x, ey + 2] = OUTLINE
				gpx[11, ey] = gold_hi; gpx[12, ey] = gold_mid
				for y in (ey, ey + 1):
					gpx[7, y] = OUTLINE;  gpx[10, y] = gold_dk
					gpx[13, y] = gold_dk; gpx[16, y] = OUTLINE
				gpx[8, ey] = wh;  gpx[8, ey + 1] = sky
				gpx[15, ey] = wh; gpx[15, ey + 1] = sky
			elif direction == "right":
				for x in range(8, 13):
					gpx[x, ey] = gold_mid if x % 2 == 0 else gold_dk
				gpx[14, ey - 1] = OUTLINE; gpx[15, ey - 1] = OUTLINE
				gpx[14, ey + 2] = OUTLINE; gpx[15, ey + 2] = OUTLINE
				gpx[13, ey] = gold_dk;     gpx[13, ey + 1] = gold_dk
				gpx[16, ey] = OUTLINE;     gpx[16, ey + 1] = OUTLINE
				gpx[14, ey] = wh;          gpx[14, ey + 1] = sky
		res[gstyle] = gimg

	# 3. ACCESSORIES (`Mũ`: headphones, headband, freshman_cap, helmet_uit, grad_cap, santa_hat, guard_cap)
	ub = RAMPS["uit_blue"]
	dk = RAMPS["dark"]

	# Headphones
	hp = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
	hppx = hp.load()
	if direction in ("down", "up"):
		for x in range(7, 17):
			hppx[x, hy0 - 2] = dk[1]
		for y in range(hy0 - 1, hy0 + 5):
			hppx[6, y] = dk[2]; hppx[17, y] = dk[2]
		for y in range(hy0 + 4, hy0 + 8):
			hppx[5, y] = RAMPS["cool"][2]; hppx[6, y] = dk[2]
			hppx[17, y] = dk[2]; hppx[18, y] = RAMPS["cool"][2]
	elif direction == "right":
		for y in range(hy0 - 2, hy0 + 4):
			hppx[10, y] = dk[1]
		for y in range(hy0 + 4, hy0 + 8):
			for x in range(9, 12):
				hppx[x, y] = RAMPS["cool"][1] if x == 10 and y in (hy0 + 5, hy0 + 6) else dk[2]
	res["accessory_headphones"] = add_outer_outline(hp)

	# Headband (red-orange basketball sweatband + white stripe)
	hb_im = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
	hbpx = hb_im.load()
	for y in (hy0 + 2, hy0 + 3):
		for x in range(6, 18):
			hbpx[x, y] = RAMPS["cream"][1] if (y == hy0 + 2 and 9 <= x <= 14) else RAMPS["headband"][1 if x < 14 else 2]
	res["accessory_headband"] = add_outer_outline(hb_im)

	# Freshman Cap
	cap = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
	cpx = cap.load()
	for dy, w in enumerate((6, 10, 12, 12)):
		for x in range(12 - w // 2, 12 + w // 2):
			cpx[x, hy0 - 1 + dy] = shade4(ub, x, hy0 - 1 + dy, 11.0, hy0 + 1.0, 6.0, 4.0)
	if direction == "down":
		cpx[11, hy0 + 1] = wh; cpx[12, hy0 + 1] = wh
		for x in range(7, 17):
			cpx[x, hy0 + 3] = ub[3]
	elif direction == "right":
		cpx[15, hy0 + 1] = wh
		for x in range(12, 19):
			cpx[x, hy0 + 2] = ub[2]; cpx[x, hy0 + 3] = ub[3]
	res["accessory_freshman_cap"] = add_outer_outline(cap)

	# UIT Helmet
	hel = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
	hpx = hel.load()
	for dy, w in enumerate((6, 10, 12, 14, 14)):
		for x in range(12 - w // 2, 12 + w // 2):
			y = hy0 - 2 + dy
			hpx[x, y] = RAMPS["cream"][0 if x < 14 else 1] if dy == 4 else (hx("#7fa0e6") if (dy == 1 and x in (9, 10)) else shade4(ub, x, y, 10.5, hy0, 7.0, 4.5))
	if direction == "down":
		for x in range(8, 16):
			hpx[x, hy0 + 3] = slate if x < 12 else OUTLINE
		hpx[11, hy0 + 2] = ub[1]; hpx[12, hy0 + 2] = ub[1]
	elif direction == "right":
		for x in range(14, 19):
			hpx[x, hy0 + 2] = OUTLINE; hpx[x, hy0 + 3] = OUTLINE
		for y in range(hy0 + 3, hy0 + 7):
			hpx[6, y] = ub[1]; hpx[7, y] = ub[2]
	elif direction == "up":
		hpx[11, hy0 + 2] = ub[1]; hpx[12, hy0 + 2] = ub[1]
	res["accessory_helmet_uit"] = add_outer_outline(hel)

	# Graduation Mortarboard Cap (`grad_cap`)
	gc = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
	gc_p = gc.load()
	gw = RAMPS["gown"]
	for dy, w in enumerate((6, 12, 16, 12, 10)):
		for x in range(12 - w // 2, 12 + w // 2):
			gc_p[x, max(0, hy0 - 2 + dy)] = gw[0 if dy <= 1 and x < 13 else 2]
	# Gold tassel hanging on the right (on the left seen from the back).
	tassel_x = 6 if direction == "up" else 17
	for ty_t in range(hy0, hy0 + 5):
		gc_p[tassel_x, ty_t] = gold_mid
	res["accessory_grad_cap"] = add_outer_outline(gc)

	# Santa Hat (`santa_hat`)
	shat = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
	spx = shat.load()
	rd = RAMPS["red"]
	for dy, (x0, x1) in enumerate(((11, 15), (9, 16), (8, 16), (7, 17), (6, 18))):
		y = max(0, hy0 - 2 + dy)
		for x in range(x0, x1):
			spx[x, y] = RAMPS["cream"][0 if x < 13 else 1] if dy == 4 else rd[0 if x < 12 else 1]
	# White pom-pom on the right droop (on the left seen from the back).
	for x in ((6, 7) if direction == "up" else (16, 17)):
		for y in (hy0, hy0 + 1):
			spx[x, y] = wh
	res["accessory_santa_hat"] = add_outer_outline(shat)

	# Guard Peaked Cap (`guard_cap`)
	gcap = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
	gcpx = gcap.load()
	nv = RAMPS["slacks_navy"]
	for dy, w in enumerate((8, 12, 14, 12, 12)):
		for x in range(12 - w // 2, 12 + w // 2):
			y = hy0 - 2 + dy
			gcpx[x, y] = gold_mid if dy == 4 else shade4(nv, x, y, 11.0, hy0, 7.0, 4.0)
	if direction == "down":
		gcpx[11, hy0] = gold_hi; gcpx[12, hy0] = gold_mid
		for x in range(8, 16):
			gcpx[x, hy0 + 3] = OUTLINE
	elif direction == "right":
		gcpx[15, hy0] = gold_mid
		for x in range(12, 19):
			gcpx[x, hy0 + 3] = OUTLINE
	res["accessory_guard_cap"] = add_outer_outline(gcap)

	# 4. UIT BACKPACKS (`bag_uit_red`, `bag_uit_yellow`)
	bn = RAMPS["bag_navy"]
	by_bag = ty0 + sec_lag
	for trim_id, br in (("uit_red", RAMPS["bag_red"]), ("uit_yellow", RAMPS["bag_yellow"])):
		bag = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
		bgpx = bag.load()
		if direction == "down":
			for y in range(ty0, ty0 + 6):
				bgpx[8, y] = bn[1] if y < ty0 + 4 else br[1]
				bgpx[15, y] = bn[2] if y < ty0 + 4 else br[2]
		elif direction == "up":
			for y in range(by_bag, by_bag + 9):
				for x in range(7, 17):
					c = shade4(bn, x, y, 11.0, by_bag + 4.0, 5.5, 5.0)
					if (x == 8 and by_bag + 1 <= y <= by_bag + 7) or (y == by_bag + 3 and 9 <= x <= 15):
						c = br[1]
					bgpx[x, y] = c
			bgpx[11, by_bag + 5] = wh; bgpx[12, by_bag + 5] = wh
			bgpx[11, by_bag + 6] = ub[0]; bgpx[12, by_bag + 6] = wh
		elif direction == "right":
			for y in range(by_bag, by_bag + 8):
				for x in range(5, 10):
					bgpx[x, y] = br[1] if x == 6 and by_bag + 1 <= y <= by_bag + 6 else shade4(bn, x, y, 7.0, by_bag + 3.0, 3.0, 4.5)
			for y in range(ty0 + 1, ty0 + 6):
				bgpx[11, y] = bn[1]
		res[f"bag_{trim_id}"] = add_outer_outline(bag) if direction in ("up", "right") else bag

	# 5. HELD ITEMS (`power_strip`, `thesis`, `diploma`, `uit_folder`, `lecture_notes`)
	for hname in ("held_power_strip", "held_thesis", "held_diploma", "held_uit_folder", "held_lecture_notes"):
		himg = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
		if mode != "overhead" and direction in ("down", "right"):
			hpx_i = himg.load()
			hx_hand, hy_hand = (4, ty0 + 5) if (mode == "raise" and direction == "down") else (
				(16 if direction == "down" else int(round(12.5 + (-swing * 1.6) * (5 / 6.0)))), ty0 + 5
			)
			if hname == "held_power_strip":
				for dy in range(-2, 5):
					for dx in range(0, 4):
						x, y = hx_hand + dx, hy_hand + dy
						if 0 <= x < CW and 0 <= y < CH:
							hpx_i[x, y] = RAMPS["cream"][0 if dx < 2 else 2]
				hpx_i[hx_hand + 1, hy_hand - 1] = RAMPS["red"][1]
				for sy in (hy_hand + 1, hy_hand + 3):
					hpx_i[hx_hand + 1, sy] = OUTLINE; hpx_i[hx_hand + 2, sy] = OUTLINE
			elif hname == "held_thesis":
				for dy in range(-3, 4):
					for dx in range(0, 5):
						x, y = hx_hand + dx, hy_hand + dy
						if 0 <= x < CW and 0 <= y < CH:
							hpx_i[x, y] = gold_mid if (dx == 0 and dy in (-2, 2)) else (RAMPS["cream"][1] if dx == 4 else RAMPS["red"][1 if dx < 3 else 2])
				hpx_i[hx_hand + 2, hy_hand - 1] = gold_mid
			elif hname == "held_diploma":
				# Rolled white graduation scroll with red-gold ribbon!
				for dy in range(-3, 4):
					for dx in range(0, 3):
						x, y = hx_hand + dx, hy_hand + dy
						if 0 <= x < CW and 0 <= y < CH:
							hpx_i[x, y] = RAMPS["red"][1] if dy == 0 else (gold_mid if dy == 1 and dx == 1 else RAMPS["cream"][0 if dx < 2 else 2])
			elif hname == "held_uit_folder":
				for dy in range(-3, 4):
					for dx in range(-1, 4):
						x, y = hx_hand + dx, hy_hand + dy
						if 0 <= x < CW and 0 <= y < CH:
							hpx_i[x, y] = wh if (dy == -3 and 0 <= dx <= 2) else ub[1 if dx < 2 else 2]
			elif hname == "held_lecture_notes":
				for dy in range(-3, 3):
					for dx in range(0, 4):
						x, y = hx_hand + dx, hy_hand + dy
						if 0 <= x < CW and 0 <= y < CH:
							hpx_i[x, y] = RAMPS["cream"][0 if dx < 2 else 2]
				hpx_i[hx_hand + 1, hy_hand - 1] = ub[1]
			himg = add_outer_outline(himg)
		res[hname] = himg

	return res


def build_paperdoll_v03_sheets() -> dict[str, Image.Image]:
	sheets: dict[str, Image.Image] = {}

	def ensure(name: str) -> Image.Image:
		if name not in sheets:
			sheets[name] = Image.new("RGBA", (CW * len(COLS), CH * len(DIRS)), (0, 0, 0, 0))
		return sheets[name]

	for ci, col in enumerate(COLS):
		right_bc = draw_body_and_clothes_frame("right", col)
		right_hg = draw_hair_glasses_gear_frame("right", col)
		for ri, d in enumerate(DIRS):
			if d == "left":
				bc = {k: v.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for k, v in right_bc.items()}
				hg = {k: v.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for k, v in right_hg.items()}
			elif d == "right":
				bc, hg = right_bc, right_hg
			else:
				bc = draw_body_and_clothes_frame(d, col)
				hg = draw_hair_glasses_gear_frame(d, col)
			hg = {k: _fit_to_body(k, v, bc) for k, v in hg.items()}
			for k, fimg in list(bc.items()) + list(hg.items()):
				if not k.startswith("_"):
					ensure(k).paste(fimg, (ci * CW, ri * CH))
	return {k: clean_alpha(v) for k, v in sorted(sheets.items())}


def _fit_to_body(key: str, layer: Image.Image, bc: dict[str, Image.Image]) -> Image.Image:
	"""Fits a hair, glasses or hat cell to its body cell (v03d): a raised arm (with its outline) is never covered, and
	hair keeps no outline on its sides inside the face (it crowded the eyes: long hair, sideburns)."""
	out = layer.copy()
	px = out.load()
	covers_arm = key.startswith(("hair_", "glasses_", "accessory_"))
	arm = bc["_arm"].load() if "_arm" in bc and covers_arm else None
	head = bc["_head"].load()
	src = layer.load()
	for y in range(CH):
		for x in range(CW):
			if src[x, y][3] == 0:
				continue
			if arm is not None and arm[x, y][3] > 0:
				px[x, y] = (0, 0, 0, 0)
				continue
			if key.startswith("hair_") and head[x, y][3] > 0 and src[x, y][:3] == OUTLINE[:3]:
				above = src[x, y - 1] if y > 0 else (0, 0, 0, 0)
				side = any(0 <= x + dx < CW and src[x + dx, y][3] > 0 and src[x + dx, y][:3] != OUTLINE[:3] for dx in (-1, 1))
				if side and not (above[3] > 0 and above[:3] != OUTLINE[:3]):
					px[x, y] = (0, 0, 0, 0)
	return out


# ==============================================================================
# PART 2: ALL DEDICATED 24x24 ICONS (ui_g12_wardrobe_icons_v02)
# ==============================================================================

ICON_PAL = {
	".": (0, 0, 0, 0),
	"O": hx("#222034"), "D": hx("#3f3f55"), "N": hx("#696a6a"), "M": hx("#9b9c91"),
	"L": hx("#c7c7b3"), "W": hx("#eee5cf"), "F": hx("#fbfcff"), "P": hx("#e2e7f1"), "S": hx("#b6bfd6"),
	"u": hx("#7fa0e6"), "U": hx("#3a7fe8"), "B": hx("#0954d3"), "b": hx("#0f2c96"),
	"y": hx("#4a68d8"), "Y": hx("#2c47b4"), "n": hx("#1f3593"), "k": hx("#141c4a"),
	"r": hx("#f07a6e"), "R": hx("#d8343a"), "a": hx("#a3222f"), "q": hx("#6e1a2a"),
	"g": hx("#fff1a6"), "G": hx("#f7d44c"), "z": hx("#e5ac47"), "Z": hx("#a8742c"),
	"c": hx("#8bbbc1"), "C": hx("#558999"), "t": hx("#35566b"),
	"e": hx("#dfbf8a"), "E": hx("#c49a6c"), "w": hx("#987051"), "x": hx("#674c3b"),
	"v": hx("#a3dd7f"), "V": hx("#5fae47"), "h": hx("#3f8638"),
	"p": hx("#a99ad6"), "Q": hx("#7d6bb5"), "j": hx("#5a4a8f"),
	"o": hx("#ffb066"), "i": hx("#f08a2e"), "I": hx("#c4641e"),
}


def render_grid(rows: list[str], pal: dict, size: tuple[int, int] = (24, 24)) -> Image.Image:
	w, h = size
	img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
	px = img.load()
	for y, row in enumerate(rows):
		for x, ch in enumerate(row):
			px[x, y] = pal[ch]
	return clean_alpha(img)


def make_shirt_icon(body_ramp: list[tuple], collar_ramp: list[tuple], badge_cols: tuple | None = None, long_slv: bool = False) -> Image.Image:
	"""High-craft 24x24 3/4 shirt icon modeled after shirt_polo_uit_v01.png."""
	base = [
		"........................",
		".......OOOOOOOOOO.......",
		"......OCCcMMMMcCCO......",
		".....OCCCCCMMCCCCCO.....",
		"....OOCCCCO00OCCCCOO....",
		"...O00OCCO0CC0OCCO11O...",
		"..O0000OO000C00OO1111O..",
		".O0000000O10001OXZ1111O.",
		".O0000000O10C011XX1111O.",
		"OO0000100O100011111111OO",
		"OCC000110OOOOOO111111CCO",
		".OCC0011000000111111CCO.",
		"..OO0010000000111112OO..",
		"....O010000000111122O...",
		"....O010000000111122O...",
		"....O010000000111222O...",
		"....O010000000111222O...",
		"....O011000001112223O...",
		"....O111111111122233O...",
		"....O222222222222333O...",
		".....OOOOOOOOOOOOOOO....",
		"........................",
		"........................",
		"........................",
	]
	if long_slv:
		base[11] = "O001001100000011111122OO"
		base[12] = "O001OO10000000111112OO2O"
		base[13] = ".OOO..O0000000111122O.OO"
	mp = {
		".": (0, 0, 0, 0), "O": OUTLINE,
		"0": body_ramp[0], "1": body_ramp[1], "2": body_ramp[2], "3": body_ramp[3],
		"c": collar_ramp[0], "C": collar_ramp[1], "M": collar_ramp[2],
		"X": badge_cols[0] if badge_cols else body_ramp[1],
		"Z": badge_cols[1] if badge_cols else body_ramp[0],
	}
	return render_grid(base, mp)


def make_pants_icon(ramp: list[tuple]) -> Image.Image:
	rows = [
		"........................",
		"........................",
		".....OOOOOOOOOOOOOO.....",
		"....O333333GG333333O....",
		"....O00011111111222O....",
		"....O02001111112202O....",
		"....O00001133112222O....",
		"....O00011O..O11222O....",
		"....O00011O..O11222O....",
		"...OO00011O..O11222OO...",
		"...O000112O..O112223O...",
		"...O000112O..O112223O...",
		"...O000112O..O112223O...",
		"...O000112O..O112223O...",
		"...O000112O..O112223O...",
		"...O001122O..O122233O...",
		"...O111223O..O222333O...",
		"...O222223O..O223333O...",
		"...OOOOOOOO..OOOOOOOO...",
		"........................",
		"........................",
		"........................",
		"........................",
		"........................",
	]
	mp = {".": (0, 0, 0, 0), "O": OUTLINE, "G": RAMPS["gold"][1], "0": ramp[0], "1": ramp[1], "2": ramp[2], "3": ramp[3]}
	return render_grid(rows, mp)


def build_all_icons_v02(sheets: dict[str, Image.Image] | None = None) -> dict[str, Image.Image]:
	icons: dict[str, Image.Image] = {}

	# Core 12 handcrafted Vertical Slice icons
	grids = {
		"icon_admission_letter_v02": [
			"........................", "......OOOOOOOOOOOOO.....", ".....OFFFFFFFFFFFFFO....", ".....OFBBBBBBBBBBBFO....",
			".....OFBuuBBBBBBuBFO....", ".....OFFFFFFFFFFFFFO....", ".....OFFNNNNNNFFFFFO....", ".....OFFFFFFFFFFFFFO....",
			"....OOFFNNNNFFFFrrFOO...", "...OeeOFFFNNNFFrRRrFOe..", "..OeeeOOFFFFFFFFrrFOeeO.", "..OeeeeeOOFFFFFFFFOOeeO.",
			"..OeeeeeeeOOFFFFOOeeeeO.", "..OeeeeeeeeeOOOOeeeeeeO.", "..OeeeeeEEEEEEEEeeeeeeO.", "..OeeeEEeeeeeeeeEEeeeeO.",
			"..OeeEeeeeeeeeeeeeEeeeO.", "..OeEeeeeeeeeeeeeeeEeeO.", "..OEEeeeeeeeeeeeeeeEEwO.", "..OwwwwwwwwwwwwwwwwwwwO.",
			"...OOOOOOOOOOOOOOOOOOO..", "........................", "........................", "........................",
		],
		"icon_card_student_v02": [
			"........................", ".........OOOOOO.........", "........OBBuuBBO........", ".......OBBO..OBBO.......",
			".......OBO....OBO.......", "........OBOOOOuO........", ".........OzzzzO.........", "...OOOOOOOOOOOOOOOOOO...",
			"..OFFFFFFFFFFFFFFFFFFO..", "..OFBBBBBBBBBBBBBBBBFO..", "..OFBuuBBBBBBBBBBBBbFO..", "..OFFFFFFFFFFFFFFFFFFO..",
			"..OFFOOOOFFFFNNNNNNFFO..", "..OFFOeeOFFFFFFFFFFFFO..", "..OFFOeeOFFFFNNNNFFFFO..", "..OFFOUUOFFFFNNNFFFFFO..",
			"..OFFOOOOFFFFNNFFBBFFO..", "..OPPPPPPPPPPPPPPbbPPO..", "..OSSSSSSSSSSSSSSSSSSO..", "...OOOOOOOOOOOOOOOOOO...",
			"........................", "........................", "........................", "........................",
		],
		"icon_card_intern_v02": [
			"........................", ".........OOOOOO.........", "........OiiOOiiO........", ".......OiiO..OiiO.......",
			".......OiO....OiO.......", "........OiOOOOoO........", ".........OzzzzO.........", "...OOOOOOOOOOOOOOOOOO...",
			"..OFFFFFFFFFFFFFFFFFFO..", "..OFiiiiiiiiiiiiiiiiFO..", "..OFiooiiiiiiiiiiiiIFO..", "..OFFFFFFFFFFFFFFFFFFO..",
			"..OFFOOOOFFFFNNNNNNFFO..", "..OFFOeeOFFFFFFFFFFFFO..", "..OFFOeeOFFFFNNNNFFFFO..", "..OFFOiiOFFFFNNNFFFFFO..",
			"..OFFOOOOFFFFNNFFiiFFO..", "..OPPPPPPPPPPPPPPIIPPO..", "..OSSSSSSSSSSSSSSSSSSO..", "...OOOOOOOOOOOOOOOOOO...",
			"........................", "........................", "........................", "........................",
		],
		"icon_hat_freshman_cap_v02": [
			"........................", "........................", "........................", ".........OOOOOO.........",
			"......OOOBBuuBBOOO......", ".....OBuuBBBBBBBBbO.....", "....OBuBBBBBBBBBBbbO....", "...OBuBBBBFFBBBBBBbbO...",
			"...OBBBBBFFFFBBBBBBbO...", "..OBBBBBBBFFBBBBBBBBbO..", "..OBBBBBBBBBBBBBBBBBbO..", "..OBbbbbbbbbbbbbbbbbbO..",
			"..OOOOOOOOOOOObbbbbbbO..", ".OBuuuuuuuuuuOObbbbbbO..", "OBuBBBBBBBBBBBbOOOOOOO..", "OBBBBBBBBBBBBBbbO.......",
			".ObbbbbbbbbbbbbO........", "..OOOOOOOOOOOOO.........", "........................", "........................",
			"........................", "........................", "........................", "........................",
		],
		"icon_bag_uit_red_v02": [
			"........................", "........OOOOOOOO........", ".......OnnYYYYnnO.......", "......OnnO....OnnO......",
			".....OOOOOOOOOOOOOO.....", "....OrrYYYYYYYYYYnnO....", "...OrRYYYYYYYYYYYYnnO...", "...OrRYnnnnnnnnnnYnnO...",
			"...OrRYrrrrrrrrrrYnnO...", "...OrRYFLYYYYYYYYYnnO...", "...OrRYYYYYYYYYYYYnnO...", "...OrRYYYYFFFFYYYYnnO...",
			"..ODrRYYYFFBBFFYYYnnDO..", "..ODrRYYYFBFFBFYYYnnDO..", "..ODrRYYYYFFFFYYYYnnDO..", "..ODrRYYYYYYYYYYYYnnDO..",
			"..ODrRYYYYFUFUYYYYnnDO..", "..ODaRnnnnnnnnnnnnnnDO..", "...OankkkkkkkkkkkkknO...", "....OOOOOOOOOOOOOOOO....",
			"........................", "........................", "........................", "........................",
		],
		"icon_bag_uit_yellow_v02": [
			"........................", "........OOOOOOOO........", ".......OnnYYYYnnO.......", "......OnnO....OnnO......",
			".....OOOOOOOOOOOOOO.....", "....OggYYYYYYYYYYnnO....", "...OgGYYYYYYYYYYYYnnO...", "...OgGYnnnnnnnnnnYnnO...",
			"...OgGYGGGGGGGGGGYnnO...", "...OgGYFLYYYYYYYYYnnO...", "...OgGYYYYYYYYYYYYnnO...", "...OgGYYYYFFFFYYYYnnO...",
			"..ODgGYYYFFBBFFYYYnnDO..", "..ODgGYYYFBFFBFYYYnnDO..", "..ODgGYYYYFFFFYYYYnnDO..", "..ODgGYYYYYYYYYYYYnnDO..",
			"..ODgGYYYYFUFUYYYYnnDO..", "..ODzGnnnnnnnnnnnnnnDO..", "...OznkkkkkkkkkkkkknO...", "....OOOOOOOOOOOOOOOO....",
			"........................", "........................", "........................", "........................",
		],
		"icon_hat_helmet_uit_v02": [
			"........................", "........................", ".......OOOOOOOOOO.......", ".....OOFFuuuuuuBBOO.....",
			"....OFuuUUUUUUUUBBbO....", "...OFuUUUUUUUUUUUBBbO...", "..OBuUUUUUUUUUUUUUBBbO..", "..OBUUUUUUUUUUUUUUBBbO..",
			"..OBBBBBBBBBBBBBBBBBbO..", "..OFFFFFFFFFFFFFDDDDDO..", "..OFFFFBBBFFFFFFDOOODOO.", "..OPPPPPPPPPPPPPDOOOOOOO",
			"...OOOOOOOBBBBBbOOOOOOOO", "........OBBBDPBbO.......", "........OBBBbPBbO.......", ".........OBBbbOO........",
			"..........OOOO..........", "........................", "........................", "........................",
			"........................", "........................", "........................", "........................",
		],
		"icon_held_power_strip_v02": [
			"........................", ".............OOOO.......", "............ODDDDO......", "...........ODDOODO......",
			"..........ODDO..ODO.....", "........OOOOO...ODO.....", ".......OFFFFFO..ODO.....", "......OFFFFFFFO.ODO.....",
			".....OFFrrFFFFFOODO.....", "....OFFrRRrFFFFFOO......", "...OFFFFrrFFODOFFO......", "..OFFFFFFFFODOFFPO......",
			"..OFFODOFFFFFFFPSSO.....", "..OFODOFFODOFFPSSSO.....", "..OFFFFFFFFFPPSSSSO.....", "..OPPODOFFPPSSSSSO......",
			"...OPPPPFFPSSSSSO.......", "....OPPFFPSSSSSO........", ".....OPPPSSSSSO.........", "......OPSSSSSO..........",
			".......OOOOOO...........", "........................", "........................", "........................",
		],
		"icon_held_thesis_v02": [
			"........................", "......OOOOOOOOOOOOO.....", ".....OaaRRRRRRRRRaaO....", "....OaGGaRRRRRRRRRqaO...",
			"...OaaZZaRRRRGGGRRRqaO..", "...OaRRRRRRRGGGGGRRqaO..", "...OaRRRRRRRGZZZGRRqaO..", "...OaGGaRRRRGGGGGRRqaO..",
			"...OaZZaRRRRRGGGRRRqaO..", "...OaRRRRRRRRRRRRRRqaO..", "...OaRRRRRGGGGGRRRRqaO..", "...OaRRRRRRRRRRRRRRqaO..",
			"...OaGGaRRRRRRRRRRRqaO..", "...OaZZaRRRRRRRRRRRqaO..", "...OaaRRRRRRRRRRRRqqaO..", "...OqaaaaaaaaaaaaqqqWO..",
			"....OWWWWWWWWWWWWWWLLO..", "....OLLLLLLLLrRLLLLLO...", ".....OOOOOOOOrROOOOO....", ".............OrO........",
			"........................", "........................", "........................", "........................",
		],
		"icon_held_diploma_v02": [
			"........................", "..............OOOO......", ".............OFFFFO.....", "............OFFWWFFO....",
			"...........OFFWWWWFFO...", "..........OFFWWWWWWLO...", ".........OFFWWrrWWWLO...", "........OFFWWrRRrWLLO...",
			".......OFFWWrrGGrWLLO...", "......OFFWWWWGGrrLLO....", ".....OFFWWWWWWWWLLO.....", "....OFFWWWWWWWWLLO......",
			"...OFFFFWWWWWWLLO.......", "...OWWWFFWWWWLLO........", "...OLLLLWWWWLLO.........", "....OLLLWWWLLO..........",
			".....OOOOOOOrRO.........", "............OrRO........", ".............OO.........", "........................",
			"........................", "........................", "........................", "........................",
		],
		"icon_hat_headphones_v02": [
			"........................", "........................", ".......OOOOOOOOOO.......", ".....OODDNNNNNNDDOO.....",
			"....ODNNMMMMMMMMNNDO....", "...ODNMMOOOOOOOOOMNDO...", "..ODNMO..........OMNDO..", "..ODNO............ONDO..",
			"..ODO..............ODO..", "..OLOO............OOLO..", ".OODcDO..........ODcDOO.", ".ODccCDO........ODCccDO.",
			".ODcCCDO........ODCCcDO.", ".ODcCCDO........ODCCcDO.", ".ODcCCDO........ODCCcDO.", ".OODCDO..........ODCDOO.",
			"..OOOO............OOOO..", "........................", "........................", "........................",
			"........................", "........................", "........................", "........................",
		],
		"icon_hat_headband_v02": [
			"........................", "........................", "........................", "........................",
			"........................", "........................", ".....OOOOOOOOOOOOOO.....", "...OOrrrrrrrrrrrrrrOO...",
			"..OrRRRRRRRRRRRRRRRRaO..", "..OFFFFFFFFFFFFFFFFFFO..", "..ORRRRRRRRRRRRRRRRRaO..", "..OaaaaaaaaaaaaaaaaqqO..",
			"...OOqqqqqqqqqqqqqqOO...", ".....OOOOOOOOOOOOOO.....", "........................", "........................",
			"........................", "........................", "........................", "........................",
			"........................", "........................", "........................", "........................",
		],
		"icon_hat_grad_cap_v02": [
			"........................", "........................", "........................", "..........OOOO..........",
			".......OOODDDDOOO.......", "....OOODNNNNNNNNDOOO....", "..OODNNNNNNGGNNNNNNDOO..", ".ODNNNNNNNNZZNNNNNNNNDO.",
			"..OODDDDDDDDDDDDDDGGOO..", "....OOODDDDDDDDDDGZOO...", "......ODNNNNNNNNDGZO....", "......ODNNNNNNNNDOZO....",
			"......ODDDDDDDDDDOGO....", ".......OOOOOOOOOOOgG....", ".................OGG....", "..................OO....",
			"........................", "........................", "........................", "........................",
			"........................", "........................", "........................", "........................",
		],
		"icon_hat_santa_hat_v02": [
			"........................", "........................", "........................", ".........OOOOOO.........",
			".......OOrrRRRRoo.......", "......OrRRRRRRRRROO.....", ".....OrRRRRRRRRRRRaO....", "....OrRRRRRRRRRRRRaaO...",
			"....OrRRRRRRRRRaaOOFFO..", "...OrRRRRRRRRaaOOFFFFFO.", "...ORRRRRRRRRaOFFFFFFFO.", "..OOOOOOOOOOOOOOFFFFFOO.",
			".OFFFFFFFFFFFFFFOOOOOO..", ".OFFFFFFFFFFFFFFPO......", ".OPPPPPPPPPPPPPPSSO.....", "..OOOOOOOOOOOOOOOO......",
			"........................", "........................", "........................", "........................",
			"........................", "........................", "........................", "........................",
		],
		"icon_glasses_square_v02": [
			"........................", "........................", "........................", "........................",
			"...........OOOOOO.......", ".........OODD..DDOO.....", ".......OODD......DDO....", ".....OODD......OODDO....",
			"...OOOOOOOOOOOOOO.OO....", "..ODDDDDDOODDDDDDO......", "..ODFccCDOODFccCDO......", "..ODcCCCDOODcCCCDO......",
			"..ODCCCCDOODCCCCDO......", "..ODDDDDDOODDDDDDO......", "...OOOOOO..OOOOOO.......", "........................",
			"........................", "........................", "........................", "........................",
			"........................", "........................", "........................", "........................",
		],
		"icon_glasses_round_v02": [
			"........................", "........................", "........................", "........................",
			"...........OOOOOO.......", ".........OOzz..zzOO.....", ".......OOzz......zzO....", ".....OOzz......OOzzO....",
			"....OOOOOO....OOOOOO....", "...OzFFFFzOOOOzFFFFzO...", "..OzFcccCzOOOOzFcccCzO..", "..OzccccczO..OzccccczO..",
			"..OzCCCCCzO..OzCCCCCzO..", "...OzCCCzO....OzCCCzO...", "....OOOOO......OOOOO....", "........................",
			"........................", "........................", "........................", "........................",
			"........................", "........................", "........................", "........................",
		],
		"icon_portrait_frame_v02": [
			"........................", "........................", "....OOOOOOOOOOOOOOOO....", "...OGGGGGGGGGGGGGGGZO...",
			"..OGgOOOOOOOOOOOOOOZZO..", "..OGgOccccccccccccOZZO..", "..OGgOcFFcccccccccOZZO..", "..OGgOccccccccccccOZZO..",
			"..OGgOccccOOOOccccOZZO..", "..OGgOcccOeeeeOcccOZZO..", "..OGgOcccOeeeeOcccOZZO..", "..OGgOccccOOOOccccOZZO..",
			"..OGgOccccBBBBccccOZZO..", "..OGgOcccBBBBBBcccOZZO..", "..OGgOcccBBBBBBcccOZZO..", "..OGgOOOOOOOOOOOOOOZZO..",
			"...OZZZZZZZZZZZZZZZZO...", "....OOOOOOOOOOOOOOOO....", "........................", "........................",
			"........................", "........................", "........................", "........................",
		],
		"icon_title_v02": [
			"........................", "........................", ".......OOOOOOOOOO.......", "......OBBBOOOOBBBO......",
			"......OBBBOGGOBBBO......", ".......OBBOGGOBBO.......", "........OOGGGGOO........", "......OOOGgGGGzOOO......",
			".....OGgGGGGGGGGZzO.....", "....OGgGGGGffGGGGZzO....", "....OGGGGGffffGGGGzO....", "....OGGGGGGffGGGGGzO....",
			"....OGGGGGGGGGGGGGzO....", ".....OGzGGGGGGGGZzO.....", "......OOZZZZZZZZOO......", "........OOOOOOOO........",
			"........................", "........................", "........................", "........................",
			"........................", "........................", "........................", "........................",
		],
	}
	# Map `f` to white in icon_title_v02
	pal_ext = dict(ICON_PAL, f=hx("#fbfcff"))
	for k, g in grids.items():
		icons[k] = render_grid(g, pal_ext)

	# 11 Tops + 2 Bottoms using the crisp 3/4 cloth templates
	icons["icon_top_uit_polo_v02"] = make_shirt_icon(RAMPS["polo"], RAMPS["uit_blue"], (RAMPS["uit_blue"][1], RAMPS["uit_blue"][0]))
	icons["icon_top_youth_union_v02"] = make_shirt_icon(RAMPS["youth_union"], RAMPS["youth_union"], (RAMPS["red"][1], RAMPS["gold"][1]))
	icons["icon_top_tee_v02"] = make_shirt_icon(RAMPS["tee"], RAMPS["tee"])
	icons["icon_top_shirt_v02"] = make_shirt_icon(RAMPS["shirt"], RAMPS["cream"], long_slv=True)
	icons["icon_top_hoodie_v02"] = make_shirt_icon(RAMPS["hoodie"], RAMPS["hoodie"], (RAMPS["cream"][1], RAMPS["cream"][0]), long_slv=True)
	icons["icon_top_faculty_shirt_v02"] = make_shirt_icon(RAMPS["faculty"], RAMPS["cream"], (RAMPS["cream"][0], RAMPS["uit_blue"][0]))
	icons["icon_top_club_shirt_v02"] = make_shirt_icon(RAMPS["club"], RAMPS["club"], (RAMPS["gold"][1], RAMPS["cream"][0]))
	icons["icon_top_raincoat_v02"] = make_shirt_icon(RAMPS["raincoat"], RAMPS["raincoat"], long_slv=True)
	icons["icon_top_mhx_v02"] = make_shirt_icon(RAMPS["mhx"], RAMPS["mhx"], (RAMPS["gold"][1], RAMPS["cream"][0]))
	icons["icon_top_xyt_v02"] = make_shirt_icon(RAMPS["xyt"], RAMPS["xyt"], (RAMPS["gold"][1], RAMPS["cream"][0]))
	icons["icon_top_grad_gown_v02"] = make_shirt_icon(RAMPS["gown"], RAMPS["uit_blue"], (RAMPS["gold"][1], RAMPS["uit_blue"][1]), long_slv=True)
	icons["icon_bottom_jeans_v02"] = make_pants_icon(RAMPS["jeans"])
	icons["icon_bottom_kaki_v02"] = make_pants_icon(RAMPS["kaki"])
	if sheets:
		for hst in ("short", "side_part", "curly", "ponytail", "long", "bun"):
			him = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
			# Crop front head+hair (rows 0..17 of 24x32 idle0 down) centered into 24x24!
			head_crop = Image.new("RGBA", (24, 20), (0, 0, 0, 0))
			head_crop.alpha_composite(sheets["body"].crop((0, 0, 24, 17)), (0, 2))
			head_crop.alpha_composite(sheets[f"hair_{hst}"].crop((0, 0, 24, 19)), (0, 2))
			him.alpha_composite(head_crop, (0, 2))
			icons[f"icon_hair_{hst}_v02"] = clean_alpha(him)
	return dict(sorted(icons.items()))


# ==============================================================================
# PART 3: 48x48 NATIVE BUST-UP NPC DIALOGUE PORTRAITS (3 NPCs x 3 Expressions)
# ==============================================================================

def make_portrait_canvas(bg_top: tuple, bg_bot: tuple) -> Image.Image:
	img = Image.new("RGBA", (48, 48), (0, 0, 0, 255))
	px = img.load()
	border = hx("#3f3f55")
	hi_corner = hx("#eee5cf")
	for y in range(48):
		bg = bg_top if y < 28 else bg_bot
		for x in range(48):
			if x in (0, 47) or y in (0, 47):
				px[x, y] = OUTLINE
			elif x in (1, 46) or y in (1, 46):
				px[x, y] = border
			else:
				px[x, y] = bg
	for cx, cy in ((2, 2), (45, 2), (2, 45), (45, 45)):
		px[cx, cy] = hi_corner
	return img


def outline_mask_in_card(img: Image.Image, mask: set[tuple[int, int]]):
	px = img.load()
	for (x, y) in list(mask):
		for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
			if 2 <= nx <= 45 and 2 <= ny <= 45 and (nx, ny) not in mask:
				px[nx, ny] = OUTLINE


def build_portraits_48() -> dict[str, Image.Image]:
	portraits: dict[str, Image.Image] = {}
	wh = hx("#fbfcff")

	# 1. Gate Guard
	for expr in ("default", "happy", "thinking"):
		img = make_portrait_canvas(hx("#c7c7b3"), hx("#9b9c91"))
		px = img.load()
		skin, shirt, navy, gold = SKIN_TONES["skin_tan"], RAMPS["guard_shirt"], RAMPS["slacks_navy"], RAMPS["gold"]
		hair = [hx("#8a8f99"), hx("#4b3a4c"), hx("#2b1d2a"), hx("#140c18")]
		mask: set[tuple[int, int]] = set()

		def put_g(x: int, y: int, c: tuple):
			if 2 <= x <= 45 and 2 <= y <= 45:
				px[x, y] = c; mask.add((x, y))

		for y in range(34, 46):
			half = min(19, 12 + (y - 34) * 2)
			for x in range(24 - half, 24 + half + 1):
				put_g(x, y, shirt[0] if x < 21 and y < 40 else (shirt[1] if x < 30 else shirt[2]))
		for y in range(34, 37):
			for x in range(9, 17):
				put_g(x, y, navy[1] if y == 34 else navy[2])
			for x in range(32, 40):
				put_g(x, y, navy[2] if y == 34 else navy[3])
		put_g(15, 35, gold[1]); put_g(33, 35, gold[2])
		for y in range(36, 46):
			for x in range(23, 26):
				put_g(x, y, navy[2] if x == 23 else navy[3])
		for x in range(30, 37):
			put_g(x, 41, gold[1] if x < 35 else gold[2]); put_g(x, 42, gold[3])
		for y in range(30, 36):
			for x in range(20, 29):
				put_g(x, y, skin[2] if y < 33 else skin[1])
		for y in range(14, 33):
			half = 10 if y < 27 else (9 if y < 30 else (7 if y < 32 else 5))
			for x in range(24 - half, 24 + half + 1):
				put_g(x, y, skin[0] if (x < 22 and y < 23) else (skin[1] if x < 29 and y < 30 else skin[2]))
		for y in range(21, 27):
			put_g(13, y, skin[1]); put_g(12, y, skin[2]); put_g(35, y, skin[2]); put_g(36, y, skin[3])
		for y in range(17, 23):
			put_g(14, y, hair[0] if y > 19 else hair[2]); put_g(34, y, hair[0] if y > 19 else hair[2])
		for y in range(6, 16):
			half = [6, 10, 12, 13, 13, 12, 12, 11, 11, 11][y - 6]
			for x in range(24 - half, 24 + half + 1):
				put_g(x, y, navy[0] if (y < 9 and x < 26) else (navy[1] if x < 29 else navy[2]))
		for x in range(13, 36):
			put_g(x, 14, navy[3]); put_g(x, 15, gold[1] if x % 2 == 0 else gold[2]); put_g(x, 16, OUTLINE)
			if 15 <= x <= 33:
				put_g(x, 17, OUTLINE if 16 <= x <= 32 else skin[2])
		for dx, dy in ((0, -1), (-1, 0), (0, 0), (1, 0), (0, 1)):
			put_g(24 + dx, 11 + dy, gold[0] if dy <= 0 and dx <= 0 else gold[1])
		outline_mask_in_card(img, mask)
		by_l = 18 if expr == "thinking" else 19
		for x in range(17, 22):
			px[x, by_l] = hair[2]; px[x, by_l + 1] = OUTLINE
		for x in range(27, 32):
			px[x, 19] = hair[2]; px[x, 20] = OUTLINE
		if expr == "happy":
			for cx in (19, 29):
				px[cx - 1, 23] = OUTLINE; px[cx, 22] = OUTLINE; px[cx + 1, 22] = OUTLINE; px[cx + 2, 23] = OUTLINE
			for x in range(21, 28):
				px[x, 28] = OUTLINE
			for x in range(22, 27):
				px[x, 29] = wh; px[x, 30] = skin[3]
		else:
			for cx in (19, 29):
				for y in range(22, 25):
					px[cx, y] = OUTLINE; px[cx + 1, y] = OUTLINE
				px[cx, 22] = wh
			for x in range(22, 27):
				px[x, 29] = skin[3]
			if expr == "thinking":
				px[19, 24] = skin[2]; px[20, 24] = skin[2]; px[27, 28] = OUTLINE
			else:
				px[21, 28] = skin[2]; px[27, 28] = OUTLINE
		px[24, 25] = skin[2]; px[24, 26] = skin[3]
		portraits[f"npc_gate_guard_{expr}_v01"] = clean_alpha(img)

	# 2. Guide An
	for expr in ("default", "happy", "thinking"):
		img = make_portrait_canvas(hx("#e2e7f1"), hx("#b6bfd6"))
		px = img.load()
		skin, hair, polo, uit = SKIN_TONES["skin_light"], HAIR_COLOURS["hair_dark_brown"], RAMPS["polo"], RAMPS["uit_blue"]
		mask = set()

		def put_a(x: int, y: int, c: tuple):
			if 2 <= x <= 45 and 2 <= y <= 45:
				px[x, y] = c; mask.add((x, y))

		for y in range(4, 11):
			half = [3, 5, 6, 6, 5, 5, 4][y - 4]
			for x in range(24 - half, 24 + half + 1):
				put_a(x, y, hair[0] if (x < 24 and y < 7) else (hair[1] if x < 27 else hair[2]))
		for x in range(19, 30):
			put_a(x, 10, uit[0] if x < 24 else uit[1])
		for y in range(35, 46):
			half = min(15, 9 + (y - 35) * 2)
			for x in range(24 - half, 24 + half + 1):
				put_a(x, y, polo[0] if x < 23 else (polo[1] if x < 29 else polo[2]))
		for y in range(34, 40):
			off = (y - 34) // 2
			put_a(20 - off, y, uit[1]); put_a(21 - off, y, uit[0]); put_a(27 + off, y, uit[1]); put_a(28 + off, y, uit[2])
		for y in range(38, 46):
			put_a(22 + (y - 38) // 3, y, uit[1]); put_a(26 - (y - 38) // 3, y, uit[1])
		for y in range(30, 36):
			for x in range(21, 28):
				put_a(x, y, skin[2] if y < 33 else skin[1])
		for y in range(16, 33):
			put_a(13, y, hair[2]); put_a(14, y, hair[1]); put_a(34, y, hair[2]); put_a(35, y, hair[3])
		for y in range(13, 32):
			half = 9 if y < 25 else (8 if y < 28 else (6 if y < 30 else 4))
			for x in range(24 - half, 24 + half + 1):
				put_a(x, y, skin[0] if (x < 24 and y < 25) else (skin[1] if x < 29 and y < 29 else skin[2]))
		for y in range(10, 18):
			half = [8, 10, 11, 11, 11, 11, 10, 10][y - 10]
			for x in range(24 - half, 24 + half + 1):
				if y >= 15 and 21 <= x <= 25:
					continue
				put_a(x, y, hair[0] if (y in (12, 13) and 17 <= x <= 23) else (hair[1] if x < 28 else hair[2]))
		for y in range(18, 26):
			put_a(14, y, hair[1]); put_a(15, y, hair[2] if y > 22 else hair[1]); put_a(33, y, hair[2]); put_a(34, y, hair[3])
		for y in range(38, 46):
			for x in range(31, 43):
				put_a(x, y, uit[0] if y == 38 or x == 31 else (uit[1] if x < 40 else uit[2]))
		for x in range(33, 41):
			put_a(x, 37, polo[0])
		outline_mask_in_card(img, mask)
		by = 17 if expr == "thinking" else 18
		for x in range(17, 21):
			px[x, by] = hair[2]
		for x in range(28, 32):
			px[x, by] = hair[2]
		if expr == "happy":
			for cx in (19, 29):
				px[cx - 1, 23] = OUTLINE; px[cx, 22] = OUTLINE; px[cx + 1, 22] = OUTLINE; px[cx + 2, 23] = OUTLINE
			for x in range(22, 27):
				px[x, 28] = hx("#c46c56")
			px[21, 27] = OUTLINE; px[27, 27] = OUTLINE
		elif expr == "thinking":
			for cx in (19, 29):
				for y in range(21, 25):
					px[cx, y] = OUTLINE; px[cx + 1, y] = OUTLINE
				px[cx, 21] = wh
			px[24, 28] = OUTLINE; px[25, 28] = OUTLINE; px[24, 29] = hx("#914b4b"); px[25, 29] = OUTLINE
		else:
			for cx in (19, 29):
				for y in range(21, 25):
					px[cx, y] = OUTLINE; px[cx + 1, y] = OUTLINE
				px[cx, 21] = wh; px[cx + 1, 24] = hx("#674c3b")
			px[22, 28] = skin[3]; px[23, 29] = hx("#914b4b"); px[24, 29] = hx("#914b4b"); px[25, 29] = hx("#914b4b"); px[26, 28] = skin[3]
		frame_c = hx("#a8742c")
		for lx in (17, 27):
			for x in range(lx, lx + 5):
				px[x, 20] = frame_c; px[x, 25] = frame_c
			for y in range(21, 25):
				px[lx - 1, y] = OUTLINE; px[lx + 5, y] = OUTLINE
			px[lx, 21] = hx("#8bbbc1")
		px[23, 22] = RAMPS["gold"][1]; px[24, 22] = RAMPS["gold"][0]; px[25, 22] = RAMPS["gold"][1]
		portraits[f"npc_guide_an_{expr}_v01"] = clean_alpha(img)

	# 3. Lecturer Bien
	for expr in ("default", "happy", "thinking"):
		img = make_portrait_canvas(hx("#dfbf8a"), hx("#c49a6c"))
		px = img.load()
		skin, hair, silver = SKIN_TONES["skin_medium"], HAIR_COLOURS["hair_black"], HAIR_COLOURS["hair_grey"]
		vest, shirt, tie = RAMPS["lecturer_vest"], RAMPS["cream"], RAMPS["red"]
		mask = set()

		def put_b(x: int, y: int, c: tuple):
			if 2 <= x <= 45 and 2 <= y <= 45:
				px[x, y] = c; mask.add((x, y))

		for y in range(34, 46):
			half = min(18, 11 + (y - 34) * 2)
			for x in range(24 - half, 24 + half + 1):
				put_b(x, y, vest[0] if x < 20 else (vest[1] if x < 31 else vest[2]))
		for y in range(34, 46):
			vw = max(2, 6 - (y - 34) // 2)
			for x in range(24 - vw, 24 + vw + 1):
				put_b(x, y, shirt[0] if x < 24 else shirt[1])
		for y in range(36, 46):
			put_b(24, y, tie[1] if y < 40 else tie[2]); put_b(25, y, tie[2])
			if y in (36, 37):
				put_b(23, y, tie[1])
		for y in range(30, 36):
			for x in range(20, 29):
				put_b(x, y, skin[2] if y < 33 else skin[1])
		for y in range(13, 33):
			half = 9 if y < 26 else (8 if y < 29 else (6 if y < 31 else 4))
			for x in range(24 - half, 24 + half + 1):
				put_b(x, y, skin[0] if (x < 23 and y < 24) else (skin[1] if x < 29 and y < 30 else skin[2]))
		for y in range(21, 27):
			put_b(14, y, skin[1]); put_b(13, y, skin[2]); put_b(34, y, skin[2]); put_b(35, y, skin[3])
		for y in range(7, 18):
			half = [6, 9, 10, 11, 11, 11, 11, 10, 10, 10, 9][y - 7]
			for x in range(24 - half, 24 + half + 1):
				if y >= 14 and 18 <= x <= 21:
					continue
				put_b(x, y, hair[0] if (y < 11 and 18 <= x <= 25) else (hair[1] if x < 28 else hair[2]))
		for y in range(16, 23):
			put_b(14, y, silver[0] if y < 19 else silver[1]); put_b(15, y, silver[1] if y < 20 else hair[1])
			put_b(33, y, silver[1] if y < 20 else hair[2]); put_b(34, y, silver[2])
		if expr == "thinking":
			for y in range(36, 46):
				for x in range(8, 15):
					put_b(x, y, skin[0] if x < 12 else skin[1])
			for y in range(31, 36):
				put_b(11, y, wh); put_b(12, y, shirt[2])
		outline_mask_in_card(img, mask)
		by_l, by_r = (17, 19) if expr == "thinking" else (18, 18)
		for x in range(17, 22):
			px[x, by_l] = hair[1]
		for x in range(27, 32):
			px[x, by_r] = hair[1]
		if expr == "happy":
			for cx in (19, 29):
				px[cx - 1, 23] = OUTLINE; px[cx, 22] = OUTLINE; px[cx + 1, 22] = OUTLINE; px[cx + 2, 23] = OUTLINE
			for x in range(21, 28):
				px[x, 28] = OUTLINE
			for x in range(22, 27):
				px[x, 29] = wh
		else:
			for cx in (19, 29):
				for y in range(22, 25):
					px[cx, y] = OUTLINE; px[cx + 1, y] = OUTLINE
				px[cx, 22] = wh
			if expr == "thinking":
				px[22, 29] = skin[3]; px[23, 29] = OUTLINE; px[24, 29] = OUTLINE; px[25, 28] = OUTLINE; px[26, 28] = OUTLINE
			else:
				for x in range(22, 27):
					px[x, 29] = skin[3]
		for lx in (16, 27):
			for x in range(lx, lx + 6):
				px[x, 20] = OUTLINE; px[x, 25] = OUTLINE
			for y in range(20, 26):
				px[lx, y] = OUTLINE; px[lx + 5, y] = OUTLINE
			px[lx + 1, 21] = hx("#8bbbc1")
		for x in range(22, 27):
			px[x, 22] = OUTLINE
		portraits[f"npc_lecturer_bien_{expr}_v01"] = clean_alpha(img)

	return dict(sorted(portraits.items()))


# ==============================================================================
# PART 4: MINIGAME HEADGEAR & GLASSES OVERLAYS (40x36 for 64x96 Athlete Rig)
# ==============================================================================

def build_minigame_headgear_v01() -> dict[str, Image.Image]:
	overlays: dict[str, Image.Image] = {}
	W, H = 40, 36
	ub, dk, wh, sky = RAMPS["uit_blue"], RAMPS["dark"], hx("#fbfcff"), hx("#8bbbc1")

	# 1. Freshman Cap
	cap = Image.new("RGBA", (W, H), (0, 0, 0, 0))
	cpx = cap.load()
	for dy, (x0, x1) in enumerate([(10, 28), (7, 30), (5, 31), (4, 32), (4, 32), (4, 32), (4, 32), (5, 32), (6, 36), (12, 38), (18, 38)]):
		y = 4 + dy
		for x in range(x0, x1):
			cpx[x, y] = ub[2 if dy == 8 else 3] if dy >= 8 else shade4(ub, x, y, 16.0, 7.0, 14.0, 6.0)
	for y in range(8, 11):
		for x in range(24, 28):
			cpx[x, y] = wh
	overlays["mg_headgear_freshman_cap_v01"] = clean_alpha(add_outer_outline(cap))

	# 2. UIT Helmet
	hel = Image.new("RGBA", (W, H), (0, 0, 0, 0))
	hpx = hel.load()
	for dy in range(13):
		y = 2 + dy
		hw = [8, 11, 13, 14, 15, 15, 15, 15, 15, 15, 14, 7, 5][dy]
		cx = 18 if dy < 11 else 10
		for x in range(cx - hw, cx + (hw if dy < 11 else 4)):
			if 0 <= x < W:
				hpx[x, y] = RAMPS["cream"][0 if x < 24 else 1] if dy in (8, 9) else shade4(ub, x, y, 16.0, 6.0, 15.0, 8.0)
	for y in (11, 12, 13):
		for x in range(28, 38):
			hpx[x, y] = OUTLINE
	overlays["mg_headgear_helmet_uit_v01"] = clean_alpha(add_outer_outline(hel))

	# 3. Headphones
	hp = Image.new("RGBA", (W, H), (0, 0, 0, 0))
	hppx = hp.load()
	for y in range(3, 18):
		for x in range(14, 18):
			if y < 6 or x in (15, 16):
				hppx[x, y] = dk[1 if x == 15 else 2]
	for y in range(16, 26):
		for x in range(12, 19):
			hppx[x, y] = RAMPS["cool"][1] if (14 <= x <= 16 and 18 <= y <= 23) else dk[2]
	overlays["mg_headgear_headphones_v01"] = clean_alpha(add_outer_outline(hp))

	# 4. Headband
	hbd = Image.new("RGBA", (W, H), (0, 0, 0, 0))
	hbpx = hbd.load()
	for y in range(10, 15):
		for x in range(5, 33):
			hbpx[x, y] = RAMPS["cream"][1] if y == 12 else RAMPS["headband"][1 if x < 22 else 2]
	overlays["mg_headgear_headband_v01"] = clean_alpha(add_outer_outline(hbd))

	# 5. Grad Cap
	gc = Image.new("RGBA", (W, H), (0, 0, 0, 0))
	gcpx = gc.load()
	for dy, (x0, x1) in enumerate([(12, 26), (6, 32), (2, 36), (6, 32), (8, 30), (8, 30), (8, 30)]):
		for x in range(x0, x1):
			gcpx[x, 3 + dy] = RAMPS["gown"][0 if dy <= 2 and x < 22 else 2]
	for y in range(6, 15):
		gcpx[34, y] = RAMPS["gold"][1]
	overlays["mg_headgear_grad_cap_v01"] = clean_alpha(add_outer_outline(gc))

	# 6. Santa Hat
	sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
	shpx = sh.load()
	for dy, (x0, x1) in enumerate([(14, 24), (10, 26), (8, 28), (6, 30), (5, 31), (5, 32), (4, 33), (4, 33)]):
		for x in range(x0, x1):
			shpx[x, 3 + dy] = RAMPS["cream"][0 if x < 22 else 1] if dy >= 6 else RAMPS["red"][0 if x < 20 else 1]
	for x in range(5, 10):
		for y in range(7, 12):
			shpx[x, y] = wh
	overlays["mg_headgear_santa_hat_v01"] = clean_alpha(add_outer_outline(sh))

	# 7. Glasses Square (high contrast)
	gl_sq = Image.new("RGBA", (W, H), (0, 0, 0, 0))
	gpx = gl_sq.load()
	for x in range(9, 18):
		gpx[x, 19] = OUTLINE
	for (lx0, lx1) in ((18, 26), (28, 34)):
		for x in range(lx0, lx1):
			gpx[x, 17] = OUTLINE; gpx[x, 24] = OUTLINE
		for y in range(17, 25):
			gpx[lx0, y] = OUTLINE; gpx[lx1 - 1, y] = OUTLINE
		gpx[lx0 + 1, 18] = wh; gpx[lx0 + 2, 18] = sky
	gpx[26, 19] = OUTLINE; gpx[27, 19] = OUTLINE
	overlays["mg_headgear_glasses_square_v01"] = clean_alpha(gl_sq)

	# 8. Glasses Round (gold & ink)
	gl_rd = Image.new("RGBA", (W, H), (0, 0, 0, 0))
	grpx = gl_rd.load()
	for x in range(9, 18):
		grpx[x, 19] = RAMPS["gold"][1]
	for (lx0, lx1) in ((18, 26), (28, 34)):
		for x in range(lx0 + 1, lx1 - 1):
			grpx[x, 17] = OUTLINE; grpx[x, 24] = OUTLINE
		for y in range(18, 24):
			grpx[lx0, y] = OUTLINE; grpx[lx1 - 1, y] = RAMPS["gold"][3]
		grpx[lx0 + 1, 18] = wh; grpx[lx0 + 2, 18] = sky
	grpx[26, 19] = RAMPS["gold"][0]; grpx[27, 19] = RAMPS["gold"][1]
	overlays["mg_headgear_glasses_round_v01"] = clean_alpha(gl_rd)

	return dict(sorted(overlays.items()))


# ==============================================================================
# PART 4b: MINIGAME HEADGEAR v02 (52x40, drawn on the athlete_v02 head)
# ==============================================================================
# Every v02 overlay shares one canvas: the athlete's `head` anchor sits at HG2_ANCHOR, so the game places each one at
# `head - HG2_ANCHOR` (two rows of headroom above the tallest hat's outline). Coordinates below are relative to that anchor (x right, y down, facing right), measured on the
# athlete_v02 sheets (bb_side_v02/athlete/athlete_parts.py): near eye x -3..+1 y +1..+6, far eye x +7..+9, face edge
# +14, skull top -16, hair top -21, short hair -19..+16 at the temples, curly -22..+19, bun knot to -25.
# Glasses go UNDER the hair (the arm tucks into it, the lenses stay clear: no hair style covers the eyes); hats go over.

HG2_W, HG2_H = 52, 42
HG2_ANCHOR = (28, 26)


def _hg2_canvas() -> tuple[Image.Image, object, callable]:
	img = Image.new("RGBA", (HG2_W, HG2_H), (0, 0, 0, 0))
	px = img.load()

	def put(x: int, y: int, c: tuple) -> None:
		ax, ay = x + HG2_ANCHOR[0], y + HG2_ANCHOR[1]
		if 0 <= ax < HG2_W and 0 <= ay < HG2_H:
			px[ax, ay] = c

	return img, px, put


def _hg2_dome(put: callable, ramp: list[tuple], x0: float, x1: float, top: int, bottom: int, fullness: float = 3.0) -> None:
	"""A side-view crown: the upper half of a superellipse (`fullness` 2 is an ellipse; 3 fills the shoulders so even
	curly hair stays under it) from `top` to `bottom` (inclusive) across x0..x1, lit from the front-top like the hair."""
	cx, rx = (x0 + x1) / 2.0, (x1 - x0) / 2.0
	ry = float(bottom - top) + 0.5
	for y in range(top, bottom + 1):
		t = (bottom + 0.5 - y) / ry
		half = rx * max(0.0, 1.0 - t ** fullness) ** (1.0 / fullness)
		for x in range(int(round(cx - half)), int(round(cx + half)) + 1):
			put(x, y, shade4(ramp, x, y, cx + 4.0, top + 2.0, rx, ry))


def _hg2_finish(img: Image.Image) -> Image.Image:
	return clean_alpha(add_outer_outline(img))


def _hg2_glasses(frame: tuple, shade: tuple, rounded: bool) -> Image.Image:
	img, _px, put = _hg2_canvas()
	wh, sky = hx("#fbfcff"), hx("#8bbbc1")
	# Near lens x -6..+3, far lens (seen at three quarters) x +5..+11, both y -1..+7: the eyes (near -4..+1, far
	# +6..+9, y +1..+6, one px further back on odd forward tilts, which the game follows) sit inside the rims with room.
	for (x0, x1) in ((-6, 3), (5, 11)):
		for x in range(x0, x1 + 1):
			if not (rounded and x in (x0, x1)):
				put(x, -1, frame)
				put(x, 7, shade)
		for y in range(0, 7):
			put(x0, y, frame)
			put(x1, y, shade if x1 == 11 else frame)
		if rounded:
			put(x0 + 1, 0, frame); put(x1 - 1, 0, frame)
			put(x0 + 1, 6, shade); put(x1 - 1, 6, shade)
		# A glint in the lens' top corner away from the nose, clear of the eye.
		gx = x0 + (2 if rounded else 1) if x0 < 0 else x1 - (2 if rounded else 1)
		put(gx, 0, wh)
	put(4, 1, frame); put(4, 2, frame)
	# The arm runs back to the ear; the game draws it under the hair, which hides its end.
	for x in range(-13, -6):
		put(x, 2, shade if x < -9 else frame)
	return clean_alpha(img)


def build_minigame_headgear_v02() -> dict[str, Image.Image]:
	overlays: dict[str, Image.Image] = {}
	ub, dk, cream, red, gown, gold = RAMPS["uit_blue"], RAMPS["dark"], RAMPS["cream"], RAMPS["red"], RAMPS["gown"], RAMPS["gold"]
	wh = hx("#fbfcff")

	# Glasses: coloured frames (never the #222034 outline colour, which is also the eyes and the hair line).
	overlays["mg_headgear_glasses_square_v02"] = _hg2_glasses(hx("#3f3f55"), hx("#3f3f55"), False)
	overlays["mg_headgear_glasses_round_v02"] = _hg2_glasses(gold[2], gold[3], True)

	# Freshman cap: a crown over the whole hair line, the peak forward, the white UIT patch on the side.
	img, _px, put = _hg2_canvas()
	_hg2_dome(put, ub, -19, 17, -23, -11)
	for x in range(-19, 18):
		put(x, -10, ub[2])
	for y, (x0, x1) in ((-10, (12, 22)), (-9, (13, 23))):
		for x in range(x0, x1 + 1):
			put(x, y, ub[3] if y == -9 else ub[1])
	for y in range(-18, -15):
		for x in range(3, 7):
			put(x, y, wh)
	overlays["mg_headgear_freshman_cap_v02"] = _hg2_finish(img)

	# UIT helmet: a deeper shell, the cream stripe, the strap in front of the ear down to the jaw.
	img, _px, put = _hg2_canvas()
	_hg2_dome(put, ub, -20, 18, -23, -8)
	for y in (-13, -12):
		for x in range(-20, 19):
			put(x, y, cream[1] if x < 6 else cream[2])
	for y in range(-7, 11):
		put(-9 + (y + 7) // 9, y, dk[2])
	for x in range(-7, -2):
		put(x, 11, dk[2])
	overlays["mg_headgear_helmet_uit_v02"] = _hg2_finish(img)

	# Santa hat: a red crown, the tip falling back to the pompom, the fur band over the hair line.
	img, _px, put = _hg2_canvas()
	_hg2_dome(put, red, -18, 16, -22, -13)
	for y, (x0, x1) in ((-23, (-12, -2)), (-22, (-17, -4)), (-21, (-21, -10)), (-20, (-23, -15)), (-19, (-24, -18))):
		for x in range(x0, x1 + 1):
			put(x, y, red[1] if y < -21 else red[2])
	for (x, y) in ((-26, -19), (-25, -20), (-24, -21), (-27, -18), (-26, -18), (-25, -18), (-26, -17), (-25, -17), (-27, -17), (-26, -16), (-25, -16), (-24, -17), (-24, -18), (-25, -19), (-24, -19), (-26, -20)):
		put(x, y, cream[0] if y < -17 else cream[1])
	for y in range(-12, -8):
		for x in range(-20, 19):
			put(x, y, cream[0] if y == -12 else (cream[1] if y < -9 else cream[2]))
	overlays["mg_headgear_santa_hat_v02"] = _hg2_finish(img)

	# Graduation cap: a skull cap under the board, the board seen edge-on, the gold tassel falling back.
	img, _px, put = _hg2_canvas()
	_hg2_dome(put, gown, -20, 18, -21, -10)
	for y, (x0, x1) in ((-23, (-16, 18)), (-22, (-22, 20)), (-21, (-20, 14))):
		for x in range(x0, x1 + 1):
			put(x, y, gown[0] if y == -23 else (gown[1] if y == -22 else gown[3]))
	# The tassel: the button on top, the cord back along the board, over its back edge and down.
	for x in range(-22, 1):
		put(x, -24, gold[1] if x > -2 else gold[2])
	for y in range(-23, -15):
		put(-23, y, gold[2])
	for y in (-15, -14, -13):
		for x in (-24, -23, -22):
			put(x, y, gold[1] if y < -13 else gold[2])
	overlays["mg_headgear_grad_cap_v02"] = _hg2_finish(img)

	# Headband: round the head just above the fringe, the knot ends at the back.
	img, _px, put = _hg2_canvas()
	hb = RAMPS["headband"]
	for y in range(-14, -9):
		for x in range(-19, 17):
			put(x, y, cream[1] if y == -12 else hb[1 if x < 6 else 2])
	for (x, y) in ((-21, -11), (-22, -10), (-22, -9), (-23, -8), (-20, -10), (-21, -9)):
		put(x, y, hb[2])
	overlays["mg_headgear_headband_v02"] = _hg2_finish(img)

	# Headphones: the cup on the ear (under the side hair line), the band over the crown.
	img, _px, put = _hg2_canvas()
	band = [(-12, -2), (-12, -4), (-12, -6), (-12, -8), (-11, -10), (-11, -12), (-10, -14), (-9, -16), (-8, -18), (-6, -20),
		(-4, -21), (-2, -22), (0, -22), (2, -22)]
	for (x, y) in band:
		put(x, y, dk[2]); put(x + 1, y, dk[1]); put(x, y + 1, dk[2]); put(x + 1, y + 1, dk[1])
	for y in range(-1, 8):
		for x in range(-16, -7):
			if (x in (-16, -8)) and y in (-1, 7):
				continue
			put(x, y, RAMPS["cool"][1] if (-14 <= x <= -10 and 1 <= y <= 5) else dk[2])
	put(-13, 1, RAMPS["cool"][0])
	overlays["mg_headgear_headphones_v02"] = _hg2_finish(img)

	return dict(sorted(overlays.items()))


# ==============================================================================
# PART 5: WRITE AVATAR_CATALOG.TRES & ART MANIFESTS
# ==============================================================================

CATALOG_SPEC = {
	"skin": [("skin_light", "Sáng"), ("skin_medium", "Trung bình"), ("skin_tan", "Ngăm")],
	"hair_style": [
		("short", "Ngắn gọn", False, "", "icon_hair_short_v02"),
		("side_part", "Rẽ ngôi", False, "", "icon_hair_side_part_v02"),
		("curly", "Uốn nhẹ", False, "", "icon_hair_curly_v02"),
		("ponytail", "Buộc đuôi ngựa", False, "", "icon_hair_ponytail_v02"),
		("long", "Dài thẳng", False, "", "icon_hair_long_v02"),
		("bun", "Búi tóc", False, "", "icon_hair_bun_v02"),
		("lecturer_silver", "Rẽ ngôi điểm bạc", True, "NPC", ""),
	],
	"hair_colour": [
		("hair_black", "Đen"), ("hair_dark_brown", "Nâu đậm"), ("hair_brown", "Nâu"),
		("hair_blonde", "Vàng"), ("hair_grey", "Bạc"), ("hair_red", "Đỏ"),
	],
	"glasses": [
		("glasses_square", "Kính vuông IT", False, "", "icon_glasses_square_v02"),
		("glasses_round", "Kính gọng tròn", False, "", "icon_glasses_round_v02"),
	],
	"top": [
		("tee", "Áo thun", False, "", "icon_top_tee_v03"),
		("shirt", "Sơ mi", False, "", "icon_top_shirt_v03"),
		("hoodie", "Hoodie", False, "", "icon_top_hoodie_v03"),
		("uit_polo", "Polo UIT", True, "Nhận ở tòa A", "icon_top_uit_polo_v02"),
		("faculty_shirt", "Áo khoa", True, "Năm 1", "icon_top_faculty_shirt_v02"),
		("club_shirt", "Áo CLB", True, "Năm 2", "icon_top_club_shirt_v02"),
		("youth_union", "Áo thanh niên Đoàn", True, "Năm 2", "icon_top_youth_union_v02"),
		("raincoat", "Áo mưa", True, "Mốc 300 ĐRL", "icon_top_raincoat_v03"),
		("mhx", "Áo Mùa hè xanh", True, "Năm 3", "icon_top_mhx_v02"),
		("xyt", "Áo Xuân yêu thương", True, "Năm 3", "icon_top_xyt_v02"),
		("grad_gown", "Áo cử nhân", True, "Tốt nghiệp", "icon_top_grad_gown_v03"),
		("guard_uniform", "Đồng phục bảo vệ", True, "NPC", ""),
		("lecturer_vest", "Áo giảng viên", True, "NPC", ""),
	],
	"bottom": [
		("jeans", "Jeans", False, "", "icon_bottom_jeans_v02"),
		("kaki", "Kaki", False, "", "icon_bottom_kaki_v02"),
		("slacks_navy", "Quần tây xanh đen", True, "NPC", ""),
		("skirt_navy", "Chân váy xanh", True, "NPC", ""),
	],
	"accessory": [
		("headphones", "Tai nghe", True, "Khóa · Piano hạng A", "icon_hat_headphones_v02"),
		("headband", "Băng đô", True, "Khóa · 20 quả bóng rổ", "icon_hat_headband_v02"),
		("freshman_cap", "Mũ tân SV", True, "Khóa · Nhận ở tòa A", "icon_hat_freshman_cap_v02"),
		("helmet_uit", "Mũ bảo hiểm UIT", True, "Khóa · Năm 1", "icon_hat_helmet_uit_v02"),
		("grad_cap", "Mũ cử nhân", True, "Khóa · Tốt nghiệp", "icon_hat_grad_cap_v02"),
		("santa_hat", "Mũ Noel", True, "Khóa · Sự kiện", "icon_hat_santa_hat_v02"),
		("guard_cap", "Mũ bảo vệ", True, "NPC", ""),
	],
	"bag": [
		("uit_red", "Balo UIT viền đỏ", True, "Khóa · Năm 1", "icon_bag_uit_red_v02"),
		("uit_yellow", "Balo UIT viền vàng", True, "Khóa · Năm 1", "icon_bag_uit_yellow_v02"),
	],
	"held": [
		("power_strip", "Ổ cắm điện", True, "Khóa · Mốc 300 ĐRL", "icon_held_power_strip_v02"),
		("thesis", "Quyển khóa luận", True, "Khóa · Mốc 700 ĐRL", "icon_held_thesis_v02"),
		("diploma", "Bằng tốt nghiệp", True, "Khóa · Tốt nghiệp", "icon_held_diploma_v02"),
		("uit_folder", "Bìa hồ sơ UIT", True, "NPC", ""),
		("lecture_notes", "Giáo trình", True, "NPC", ""),
	],
	"card": [
		("student", "Thẻ SV", False, "", "icon_card_student_v02"),
		("intern", "Thẻ thực tập", True, "Khóa · Năm 4", "icon_card_intern_v02"),
	],
}


## Hats that cover the hair: the paperdoll wears the hair's `_capped` sheet under them (v03d).
COVERING_HATS = ("freshman_cap", "helmet_uit", "santa_hat", "grad_cap", "guard_cap")


def write_avatar_catalog(path: Path) -> None:
	sh_dir = "res://assets/characters/char_paperdoll_v03/char_paperdoll_v03_%s.png"
	ic_dir = "res://assets/ui/wardrobe/icons_%s/%s.png"  # the version is the icon id suffix (v03: ui_wardrobe_icons_v03)
	ext = [
		'[ext_resource type="Script" path="res://scripts/avatar/avatar_catalog.gd" id="1_catalog"]',
		'[ext_resource type="Script" path="res://scripts/avatar/avatar_option.gd" id="2_option"]',
	]
	tex_ids: dict[str, str] = {}

	def ext_tex(res_path: str, key: str) -> str:
		if key not in tex_ids:
			tex_ids[key] = key
			ext.append(f'[ext_resource type="Texture2D" path="{res_path}" id="{key}"]')
		return f'ExtResource("{tex_ids[key]}")'

	def colours(ramp: list[tuple]) -> str:
		parts = []
		for r, g, b, _ in ramp:
			parts += [f"{r / 255:.6g}", f"{g / 255:.6g}", f"{b / 255:.6g}", "1"]
		return "PackedColorArray(" + ", ".join(parts) + ")"

	subs: list[str] = []
	lists: dict[str, list[str]] = {}
	for kind, entries in CATALOG_SPEC.items():
		refs: list[str] = []
		for entry in entries:
			oid, dname = entry[0], entry[1]
			locked = bool(entry[2]) if len(entry) > 2 else False
			hint = str(entry[3]) if len(entry) > 3 else ""
			icon_id = str(entry[4]) if len(entry) > 4 else ""
			npc_only = (hint == "NPC")

			sid = f"{kind}_{oid}"
			lines = [
				f'[sub_resource type="Resource" id="{sid}"]',
				'script = ExtResource("2_option")',
				f'id = &"{oid}"',
				f'display_name = "{dname}"',
			]
			if kind == "skin":
				lines.append(f"ramp = {colours(SKIN_TONES[oid])}")
			elif kind == "hair_colour":
				lines.append(f"ramp = {colours(HAIR_COLOURS[oid])}")
			else:
				sh_name = {
					"hair_style": f"hair_{oid}",
					"glasses": oid,
					"top": f"top_{oid}",
					"bottom": f"bottom_{oid}",
					"accessory": f"accessory_{oid}",
					"bag": f"bag_{oid}",
					"held": f"held_{oid}",
					"card": "lanyard" if oid == "student" else f"lanyard_{oid}",
				}[kind]
				lines.append(f'texture = {ext_tex(sh_dir % sh_name, "sh_" + sh_name)}')
				if kind == "hair_style":
					lines.append(f'capped = {ext_tex(sh_dir % (sh_name + "_capped"), "sh_" + sh_name + "_capped")}')
				if kind == "accessory" and oid in COVERING_HATS:
					lines.append("covers_hair = true")
			if icon_id:
				lines.append(f'icon = {ext_tex(ic_dir % (icon_id[-3:], icon_id), "ic_" + icon_id)}')
			if oid == "grad_gown":
				lines.append("full_body = true")
			if locked:
				lines.append("locked = true")
			if hint and not npc_only:
				lines.append(f'unlock_hint = "{hint}"')
			if npc_only:
				lines.append("npc_only = true")
			subs.append("\n".join(lines))
			refs.append(f'SubResource("{sid}")')
		lists[kind] = refs

	body_ref = ext_tex(sh_dir % "body", "sh_body")
	lan_ref = ext_tex(sh_dir % "lanyard", "sh_lanyard")
	typed = lambda refs: 'Array[ExtResource("2_option")]([' + ", ".join(refs) + "])"

	out = ['[gd_resource type="Resource" script_class="AvatarCatalog" format=3]', ""] + ext + [""]
	out += [s + "\n" for s in subs]
	out += [
		"[resource]",
		'script = ExtResource("1_catalog")',
		f"body = {body_ref}",
		f"lanyard = {lan_ref}",
		f"skin_key = {colours(SKIN_KEY)}",
		f"hair_key = {colours(HAIR_KEY)}",
		f"skin_tones = {typed(lists['skin'])}",
		f"hair_styles = {typed(lists['hair_style'])}",
		f"hair_colours = {typed(lists['hair_colour'])}",
		f"glasses = {typed(lists['glasses'])}",
		f"tops = {typed(lists['top'])}",
		f"bottoms = {typed(lists['bottom'])}",
		f"accessories = {typed(lists['accessory'])}",
		f"bags = {typed(lists['bag'])}",
		f"helds = {typed(lists['held'])}",
		f"cards = {typed(lists['card'])}",
		"",
	]
	path.write_text("\n".join(out), encoding="utf-8")


def write_manifest(manifest_dir: Path, asset_id: str, kind: str, desc: str, w: int, h: int, fw: int, fh: int,
		transparency: bool, rel_paths: list[str], integration: list[str],
		reviewer: str = "Reviewed in chat by project owner (elnino282, 2026-11-28, glasses upgraded in v03c); playtest on dev branch.",
		status: str = "review") -> None:
	data = {
		"schema_version": 1,
		"asset_id": asset_id,
		"kind": kind,
		"status": status,
		"description": desc,
		"palette": "upl_core_v1",
		"tile_size": 16,
		"target": {"width": w, "height": h, "frame_width": fw, "frame_height": fh},
		"campus_verified": False,
		"provenance": "Code-drawn, no image model, no paid API (Option B approved by owner 2026-11-28): deterministic Python pixel-cluster generator game/art_source/char_paperdoll_v03/make_paperdoll_v03.py using upl_core_v1, upl_avatar_v1, upl_flag_v1 and upl_gold_v1 with binary alpha (0/255). UIT gear follows the owner's reference images in game/references/uit_gear/.",
		"rights": "Project-owned original pixel art created specifically for University Pixel Life; 0 third-party image files redistributed.",
		"reviewer": reviewer,
		"files": [
			{
				"path": p,
				"role": "production",
				"dimensions": {"width": w, "height": h, "frame_width": fw, "frame_height": fh},
				"transparency": transparency,
			}
			for p in sorted(rel_paths)
		],
		"depends_on": [],
		"integration": integration,
	}
	(manifest_dir / f"{asset_id}.json").write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def write_headgear_v02(check: bool) -> list[str]:
	"""Writes the v02 athlete headgear and its manifest (status review: a new art version waits for the owner)."""
	out = ROOT / "game/assets/minigames/shared/headgear_v02"
	out.mkdir(parents=True, exist_ok=True)
	paths = []
	for name, im in build_minigame_headgear_v02().items():
		fp = out / f"{name}.png"
		if not check:
			im.save(fp)
		paths.append(fp.relative_to(ROOT).as_posix())
	if not check:
		write_manifest(
			ROOT / "docs/art/manifests", "minigame_headgear_v02", "character",
			"Side-view 52x42 headgear & glasses overlays v02 for the 64x96 athlete_v02 rig (Basketball Versus, Head Football, Badminton): drawn on the athlete's own head (lenses round the eyes, hats covering every hair style), the `head` anchor at (28,26). Glasses are drawn under the hair, hats over it; hats follow `head_tilt`. Replaces v01 (frames in the outline colour, lenses 2 px high, hats narrower than the hair).",
			52, 42, 52, 42, True, paths, ["game/scenes/minigames/basketball/versus.tscn",
				"game/scenes/minigames/head_football/football_versus.tscn", "game/scenes/minigames/badminton/badminton_versus.tscn"],
			"Approved in chat by project owner (elnino282, 2026-11-29) after the review sheets (game/art_source/char_paperdoll_v03/review/headgear_v02/, made by game/tests/tools/capture_character_review.gd), the in-game captures and the Figma S1–S8 frames.",
			"approved",
		)
	return paths


PAPERDOLL_DESC = "Modular 24x32 semi-chibi paperdoll v03d (12 columns idle0, idle1, blink, walk0..5, sit, raise_hand, item_overhead x 4 directions = 288x128 px): expressive vertical eyes with catchlight & blink, outer-only #222034 outline, high-clarity glasses slot, G4/G12 outfits, and 3 distinct NPC role silhouettes. v03d: a raised arm is never covered by hair, glasses or a hat; hair keeps no side outline inside the face; each hair style has a `_capped` sheet worn under the hats that cover the hair; the santa pompom and the graduation tassel hang on the other side seen from the back."
PAPERDOLL_REVIEW = "v03c approved in chat by project owner (elnino282, 2026-11-29); v03d fixes (raised arm, hair outline, hair under hats, back-view hat details) approved in chat by project owner (elnino282, 2026-11-29)."


def write_paperdoll_only(check: bool) -> int:
	"""Writes the paperdoll sheets, the catalog and their manifest; the v02 icons only when the sheets change them."""
	sh_out = ROOT / "game/assets/characters/char_paperdoll_v03"
	ic_out = ROOT / "game/assets/ui/wardrobe/icons_v02"
	sheets = build_paperdoll_v03_sheets()
	icons = build_all_icons_v02(sheets)
	sh_paths, changed_icons = [], []
	for name, im in sheets.items():
		fp = sh_out / f"char_paperdoll_v03_{name}.png"
		if not check:
			im.save(fp)
		sh_paths.append(fp.relative_to(ROOT).as_posix())
	for name, im in icons.items():
		fp = ic_out / f"{name}.png"
		if not fp.exists() or Image.open(fp).convert("RGBA").tobytes() != im.convert("RGBA").tobytes():
			changed_icons.append(name)
			if not check:
				im.save(fp)
	if not check:
		write_avatar_catalog(ROOT / "game/data/avatar/avatar_catalog.tres")
		write_manifest(
			ROOT / "docs/art/manifests", "char_paperdoll_v03", "character", PAPERDOLL_DESC,
			288, 128, 24, 32, True, sh_paths, ["game/data/avatar/avatar_catalog.tres"], PAPERDOLL_REVIEW, "approved",
		)
	print(json.dumps({"ok": True, "sheets_288x128": len(sh_paths), "icons_changed": changed_icons}))
	return 0


def main() -> int:
	ap = argparse.ArgumentParser()
	ap.add_argument("--check", action="store_true")
	ap.add_argument("--only", choices=["all", "headgear", "paperdoll"], default="all",
			help="headgear: write only the v02 athlete headgear and its manifest; paperdoll: only the paperdoll sheets, the "
			"icons drawn from them, the catalog and those manifests (portraits and headgear are left alone)")
	args = ap.parse_args()
	if args.only == "headgear":
		paths = write_headgear_v02(args.check)
		print(json.dumps({"ok": True, "minigame_headgear_v02_52x42": len(paths)}))
		return 0
	if args.only == "paperdoll":
		return write_paperdoll_only(args.check)

	sh_out = ROOT / "game/assets/characters/char_paperdoll_v03"
	ic_out = ROOT / "game/assets/ui/wardrobe/icons_v02"
	pt_out = ROOT / "game/assets/npc/portraits"
	mg_out = ROOT / "game/assets/minigames/shared/headgear_v01"
	for d in (sh_out, ic_out, pt_out, mg_out):
		d.mkdir(parents=True, exist_ok=True)

	sheets = build_paperdoll_v03_sheets()
	icons = build_all_icons_v02(sheets)
	portraits = build_portraits_48()
	mg_head = build_minigame_headgear_v01()
	mg2_paths = write_headgear_v02(args.check)

	sh_paths, ic_paths, pt_paths, mg_paths = [], [], [], []
	for name, im in sheets.items():
		fp = sh_out / f"char_paperdoll_v03_{name}.png"
		if not args.check:
			im.save(fp)
		sh_paths.append(fp.relative_to(ROOT).as_posix())
	for name, im in icons.items():
		fp = ic_out / f"{name}.png"
		if not args.check:
			im.save(fp)
		ic_paths.append(fp.relative_to(ROOT).as_posix())
	for name, im in portraits.items():
		fp = pt_out / f"{name}.png"
		if not args.check:
			im.save(fp)
		pt_paths.append(fp.relative_to(ROOT).as_posix())
	for name, im in mg_head.items():
		fp = mg_out / f"{name}.png"
		if not args.check:
			im.save(fp)
		mg_paths.append(fp.relative_to(ROOT).as_posix())

	if not args.check:
		write_avatar_catalog(ROOT / "game/data/avatar/avatar_catalog.tres")
		mdir = ROOT / "docs/art/manifests"
		write_manifest(
			mdir, "char_paperdoll_v03", "character",
			"Modular 24x32 semi-chibi paperdoll v03 (12 columns idle0, idle1, blink, walk0..5, sit, raise_hand, item_overhead x 4 directions = 288x128 px): expressive vertical eyes with catchlight & blink, outer-only #222034 outline, high-clarity glasses slot, G4/G12 outfits, and 3 distinct NPC role silhouettes.",
			288, 128, 24, 32, True, sh_paths, ["game/data/avatar/avatar_catalog.tres"],
		)
		write_manifest(
			mdir, "ui_g12_wardrobe_icons_v02", "ui",
			"Dedicated 24x24 3/4-angled pixel-art icons for all 26 items, wardrobe categories, titles, and the new glasses slot (replaces cut_icon auto-crops).",
			24, 24, 24, 24, True, ic_paths, ["game/scenes/ui/wardrobe_screen.tscn"],
		)
		write_manifest(
			mdir, "npc_portraits_v01", "ui",
			"Native 48x48 bust-up dialogue portraits (3 expressions: default, happy, thinking) for Gate Guard, Guide An, and Lecturer Bien, matching DialogueBox %Portrait (48x48).",
			48, 48, 48, 48, False, pt_paths, ["game/scenes/ui/dialogue_box.tscn"],
		)
		write_manifest(
			mdir, "minigame_headgear_v01", "character",
			"Side-view 40x36 chibi headgear & glasses overlays anchored to the `head` point of the 64x96 athlete_v02 rig across Basketball Versus, Head Football, and Badminton.",
			40, 36, 40, 36, True, mg_paths, ["game/data/avatar/avatar_catalog.tres"],
		)

	print(json.dumps({
		"ok": True,
		"sheets_288x128": len(sh_paths),
		"icons_24x24": len(ic_paths),
		"portraits_48x48": len(pt_paths),
		"minigame_headgear_40x36": len(mg_paths),
		"minigame_headgear_v02_52x42": len(mg2_paths),
	}))
	return 0


if __name__ == "__main__":
	raise SystemExit(main())
