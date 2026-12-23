"""Draws the nine role icons of the community Discord server (code-drawn, no image model).

Role icons (Discord: 64x64 PNG, at most 256 KB, server boost level 2) and server emoji (any level). Each icon is one
bold object on a 32x32 grid (the UIT backpack: 64x64, with the real logo), exported at 64 px and 128 px, because Discord
shows it about 20 px tall beside a name, on a dark or a light theme. The main colour is the role's `color` in
tools/discord/config.json where it has one.

    .venv/bin/python game/art_source/discord_role_icons_v01/make_role_icons.py           writes specs/
    (render each spec with codeart2d render_pixelspec.py --strict-qc into render/<name>/)
    .venv/bin/python game/art_source/discord_role_icons_v01/make_role_icons.py --export  writes export/ and the board
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
SIZE = 32
# The UIT mark on the student's backpack is the university's own logo, never redrawn: it is cut out of the owner's file
# and laid on the finished bag at export, white as on the real one. Left, top and side of its square, as parts of the icon.
LOGO = HERE.parents[1] / "references/opening/logo-uit-logo-truong-dai-hoc-cong-nghe-thong-tin-2.webp"
LOGO_BOX = (15 / 64, 18.5 / 64, 40 / 64)
C = 15.5  # the middle of the canvas
PALETTE = {
	"k": "#222034", "w": "#ffffff", "c": "#eee5cf", "n": "#c7c7b3",  # outline, white, cream, cream shade
	"A": "#ffd67a", "a": "#f2a83b", "o": "#bf7422",  # amber
	"L": "#b5e550", "l": "#6fae35",  # Đậu Đậu's sprout
	"B": "#7fb0ff", "b": "#2f74ea", "d": "#0f3fae",  # blue
	"F": "#3f7df0", "U": "#0c43b8", "D": "#0f2c96", "M": "#5b6080", "N": "#343750",  # UIT brand blues with a light, mesh pocket
	"G": "#6fd08c", "g": "#2f9e5b", "e": "#1f6f46",  # green
	"V": "#cf9bf5", "v": "#9b59d0", "u": "#6b35a0",  # violet
	"S": "#e3e9ef", "s": "#aab5c1", "t": "#6d7a88",  # silver
	"P": "#f4d9a2", "p": "#d9a35c", "q": "#a3692f",  # parchment, bronze
	"R": "#ff8d80", "r": "#dd4b47", "m": "#972f3a",  # red
	"H": "#ffb38c", "h": "#ee7a52", "i": "#b04a34",  # coral
}


class Icon:
	def __init__(self, size: int = SIZE) -> None:
		self.size = size
		self.g = [["."] * size for _ in range(size)]

	def paint(self, ch: str, inside, only: str = "") -> None:
		"""Fills the pixels `inside(x, y)` holds for; with `only`, just those that have one of these colours now."""
		for y in range(self.size):
			for x in range(self.size):
				if inside(x, y) and (not only or self.g[y][x] in only):
					self.g[y][x] = ch

	def rect(self, ch: str, x0: int, y0: int, x1: int, y1: int, cut: int = 0, only: str = "") -> None:
		"""Inclusive corners; `cut` takes that many steps off each corner."""
		self.paint(ch, lambda x, y: x0 <= x <= x1 and y0 <= y <= y1
				and min(x - x0, x1 - x) + min(y - y0, y1 - y) >= cut, only)

	def oval(self, ch: str, cx: float, cy: float, rx: float, ry: float, only: str = "") -> None:
		self.paint(ch, lambda x, y: ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1, only)

	def poly(self, ch: str, points: list, only: str = "") -> None:
		def inside(x: float, y: float) -> bool:
			hit = False
			for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
				if abs((bx - ax) * (y - ay) - (by - ay) * (x - ax)) < 1e-9 \
						and min(ax, bx) <= x <= max(ax, bx) and min(ay, by) <= y <= max(ay, by):
					return True
				if (ay > y) != (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax:
					hit = not hit
			return hit
		self.paint(ch, inside, only)

	def line(self, ch: str, points: list, width: int = 2, only: str = "") -> None:
		"""A stroke of `width`-pixel squares through whole-pixel points (their top left corner)."""
		for (ax, ay), (bx, by) in zip(points, points[1:]):
			steps = max(abs(bx - ax), abs(by - ay), 1)
			for i in range(steps + 1):
				x, y = round(ax + (bx - ax) * i / steps), round(ay + (by - ay) * i / steps)
				self.rect(ch, x, y, x + width - 1, y + width - 1, only=only)

	def outlined(self) -> list:
		"""The rows with a one-pixel outline of the 32x32 grid around the shape."""
		g, size = [row[:] for row in self.g], self.size
		for step in range(size // SIZE):
			solid = [[ch not in ("." if step else ".k") for ch in row] for row in g]
			for y in range(size):
				for x in range(size):
					if not solid[y][x] and any(0 <= x + i < size and 0 <= y + j < size and solid[y + j][x + i]
							for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))):
						g[y][x] = "k"
		return ["".join(row) for row in g]


def founder() -> Icon:
	i = Icon()
	i.poly("a", [(3, 12), (9.5, 18), (C, 11), (21.5, 18), (28, 12), (26, 28), (5, 28)])
	body = [row[:] for row in i.g]
	i.paint("A", lambda x, y: x < 24 and "." in (body[y][x - 2], body[y - 2][x - 1]), "a")
	i.poly("o", [(28, 12), (26, 28), (23, 28), (24, 16)], "a")
	i.oval("A", 3, 11, 2, 2)
	i.oval("a", 28, 11, 2, 2)
	i.rect("o", 5, 22, 26, 22, only="aA")
	i.rect("r", 14, 24, 17, 26)
	i.rect("w", 9, 25, 10, 26)
	i.rect("w", 21, 25, 22, 26)
	i.rect("l", 15, 6, 16, 12)
	i.poly("L", [(14, 7), (8, 5), (7, 1), (11, 1), (14, 4)])
	i.poly("l", [(17, 7), (23, 5), (24, 1), (20, 1), (17, 4)])
	i.poly("L", [(18, 4), (20, 1), (24, 1), (22, 3)], "l")
	return i


def developer() -> Icon:
	i = Icon()
	i.rect("d", 12, 23, 19, 26)
	i.rect("b", 8, 27, 23, 29, 1)
	i.rect("B", 9, 27, 22, 27)
	i.rect("b", 1, 3, 30, 23, 1)
	i.rect("B", 2, 3, 29, 4)
	i.rect("B", 1, 4, 2, 22, only="b")
	i.rect("d", 29, 6, 30, 22, only="b")
	i.rect("k", 4, 6, 27, 20)
	i.line("w", [(7, 8), (12, 13), (7, 18)], 2)
	i.line("w", [(8, 8), (13, 13), (8, 18)], 2)
	i.rect("L", 16, 17, 23, 19)
	return i


def moderator() -> Icon:
	i = Icon()
	shape = [(C, 1), (20, 4), (28, 5), (28, 15), (25, 22), (20, 27), (C, 30), (11, 27), (6, 22), (3, 15), (3, 5), (11, 4)]
	i.poly("e", shape)
	inner = [(C, 4), (20, 7), (25, 8), (25, 15), (22.5, 20.5), (18.5, 24.5), (C, 26.5), (12.5, 24.5), (8.5, 20.5), (6, 15), (6, 8), (11, 7)]
	i.poly("g", inner)
	i.paint("G", lambda x, y: x < C, "g")
	i.line("w", [(9, 14), (13, 18), (21, 10)], 3)
	return i


def tester() -> Icon:
	i = Icon()
	i.oval("S", C, 20, 10.6, 9.8)
	i.rect("S", 12, 5, 19, 13)
	i.paint("v", lambda x, y: y >= 18, "S")
	i.paint("V", lambda x, y: 18 <= y <= 19, "v")
	i.paint("u", lambda x, y: (x - 13) ** 2 + (y - 17.5) ** 2 > 110 and y > 19, "v")
	i.rect("s", 18, 7, 19, 12)
	i.rect("S", 10, 5, 21, 7, 1)
	i.rect("p", 12, 1, 19, 4)
	i.rect("P", 12, 1, 14, 4)
	i.oval("w", 12, 23.5, 2.3, 2.3)
	i.oval("V", 19.5, 25, 1.6, 1.6)
	i.rect("w", 18, 20, 20, 21)
	i.rect("w", 8, 14, 9, 16, only="S")
	return i


def student() -> Icon:
	"""The university's own backpack (owner's photos, 2026-12-22) on a 64x64 grid: red zips down the left and across, mesh
	side pockets and the UIT logo (LOGO). Its slogan and address are left out: they cannot be read at 20 px."""
	i = Icon(64)
	i.rect("D", 12, 2, 20, 11, 1)
	i.rect("D", 43, 2, 51, 11, 1)
	i.rect("M", 12, 2, 13, 11, only="D")
	i.rect("M", 50, 2, 51, 11, only="D")
	i.rect("U", 23, 2, 40, 10, 3)
	i.rect("F", 25, 2, 38, 2, only="U")
	i.paint(".", lambda x, y: 27 <= x <= 36 and 6 <= y <= 7)
	i.rect("M", 2, 36, 61, 57, 2)
	i.paint("N", lambda x, y: x + y & 1, "M")
	i.rect("M", 2, 36, 61, 37, 1, only="NM")
	i.rect("U", 6, 8, 57, 61, 6)
	i.rect("F", 12, 8, 51, 9, only="U")
	i.rect("F", 6, 14, 7, 55, only="U")
	i.rect("D", 56, 13, 57, 56, only="U")
	i.rect("D", 11, 60, 52, 61, only="U")
	i.rect("r", 10, 14, 12, 56)
	i.rect("m", 12, 17, 12, 56)
	i.rect("r", 13, 14, 54, 16)
	i.rect("m", 13, 16, 54, 16)
	i.rect("S", 10, 13, 12, 19)
	i.rect("s", 12, 14, 12, 19)
	i.rect("S", 17, 14, 19, 20)
	i.rect("s", 19, 15, 19, 20)
	return i


def logo(side: int):
	"""The UIT logo in white, `side` pixels wide and high. The key is the one of ui_logo_uit_pixel_v01/make_logo.py."""
	import numpy as np
	from PIL import Image
	rgb = np.array(Image.open(LOGO).convert("RGB")).astype(np.int32)
	alpha = np.clip((rgb[:, :, 2] - np.maximum(rgb[:, :, 0], rgb[:, :, 1])) * 4, 0, 255).astype(np.uint8)
	rows, columns = np.nonzero(alpha.max(axis=1) > 127)[0], np.nonzero(alpha.max(axis=0) > 127)[0]
	cut = Image.fromarray(alpha[rows[0]:rows[-1] + 1, columns[0]:columns[-1] + 1], "L")
	size = tuple(round(length * side / max(cut.size)) for length in cut.size)
	mask = Image.new("L", (side, side))
	mask.paste(cut.resize(size, Image.LANCZOS), ((side - size[0]) // 2, (side - size[1]) // 2))
	picture = Image.new("RGBA", (side, side), (255, 255, 255, 0))
	picture.putalpha(mask)
	return picture


def picture(name: str, side: int):
	"""The finished icon at `side` pixels: the rendered PixelSpec, with the logo on the student's backpack."""
	from PIL import Image
	icon = Image.open(HERE / "render" / f"role_{name}_v01" / "base" / "frames" / f"role_{name}_v01.png").convert("RGBA")
	assert side % icon.width == 0, name
	icon = icon.resize((side, side), Image.NEAREST)
	if name == "uit_student":
		left, top, width = (round(part * side) for part in LOGO_BOX)
		icon.alpha_composite(logo(width), (left, top))
	return icon


def guest() -> Icon:
	i = Icon()
	i.line("t", [(7, 1), (14, 8)], 3)
	i.line("t", [(22, 1), (15, 8)], 3)
	i.rect("s", 4, 11, 27, 30, 1)
	i.rect("S", 4, 11, 25, 28, 1)
	i.rect("t", 12, 8, 19, 13, 1)
	i.rect("S", 14, 10, 17, 11)
	i.oval("k", C, 19, 3.6, 3.6)
	i.paint("k", lambda x, y: ((x - C) / 7.6) ** 2 + ((y - 29) / 6) ** 2 <= 1 and y <= 28)
	return i


def alumni() -> Icon:
	i = Icon()
	i.poly("q", [(7, 14), (24, 14), (24, 24), (20, 27), (C, 28), (11, 27), (7, 24)])
	i.poly("p", [(7, 14), (13, 14), (13, 27.5), (11, 27), (7, 24)], "q")
	i.poly("k", [(1, 12), (C, 5), (30, 12), (C, 21)])
	i.poly("p", [(1, 11), (C, 3.5), (30, 11), (C, 18.5)])
	i.poly("P", [(1, 11), (C, 3.5), (18, 5), (5, 11.5), (4, 12.5)], "p")
	i.oval("q", C, 11, 2.2, 1.3)
	i.line("A", [(17, 11), (26, 13)], 2)
	i.rect("A", 26, 13, 27, 21)
	i.rect("a", 25, 21, 28, 23)
	i.rect("A", 25, 24, 28, 28)
	i.rect("a", 27, 24, 28, 28)
	return i


def updates() -> Icon:
	i = Icon()
	i.poly("i", [(8, 20), (15, 20), (15, 29), (10, 29)])
	i.poly("h", [(3, 12), (8, 11), (21, 3), (21, 27), (8, 20), (3, 19)])
	i.poly("H", [(3, 12), (8, 11), (21, 3), (21, 9), (8, 14), (3, 14)], "h")
	i.poly("i", [(8, 20), (21, 27), (21, 23), (8, 18), (3, 18), (3, 19)], "h")
	i.rect("k", 8, 11, 8, 20)
	i.oval("c", 21.5, 15, 3, 13)
	i.oval("n", 22.5, 15, 1.2, 9)
	i.rect("A", 27, 14, 30, 16)
	i.line("A", [(26, 8), (29, 5)], 2)
	i.line("A", [(26, 21), (29, 24)], 2)
	return i


def tournament() -> Icon:
	i = Icon()
	for cx, ch in ((7, "A"), (24, "a")):
		i.oval(ch, cx, 9, 5.6, 5.6)
		i.paint(".", lambda x, y, cx=cx: ((x - cx) / 2.8) ** 2 + ((y - 9) / 2.8) ** 2 <= 1)
	i.rect("a", 13, 19, 18, 25)
	i.poly("r", [(7, 3), (24, 3), (23, 13), (19, 19), (12, 19), (8, 13)])
	i.poly("R", [(7, 3), (11, 3), (12, 13), (14, 19), (12, 19), (8, 13)], "r")
	i.poly("m", [(24, 3), (21, 3), (20, 13), (17, 19), (19, 19), (23, 13)], "r")
	i.rect("A", 6, 1, 25, 3)
	i.rect("a", 16, 1, 25, 3)
	for y, x0, x1 in ((5, 15, 16), (6, 15, 16), (7, 14, 17), (8, 11, 20), (9, 12, 19), (10, 13, 18), (11, 13, 18)):
		i.rect("A", x0, y, x1, y)
	for y, x0, x1 in ((12, 12, 14), (13, 12, 13)):
		i.rect("A", x0, y, x1, y)
		i.rect("A", 31 - x1, y, 31 - x0, y)
	i.rect("A", 13, 21, 14, 25)
	i.rect("m", 8, 25, 23, 29, 1)
	i.rect("r", 9, 25, 22, 26)
	return i


ICONS = [("founder", "Founder", founder), ("developer", "Developer", developer), ("moderator", "Moderator", moderator),
		("beta_tester", "Beta Tester", tester), ("uit_student", "UIT Student", student), ("guest", "Guest", guest),
		("alumni", "Alumni", alumni), ("game_updates", "Game Updates", updates),
		("tournament_ping", "Tournament Ping", tournament)]


def export() -> None:
	"""The 64 px files for Discord, the 128 px ones, and a board in Discord's dark and light theme."""
	from PIL import Image, ImageDraw, ImageFont
	config = json.loads((HERE.parents[2] / "tools/discord/config.json").read_text(encoding="utf-8"))
	colours = {role["name"]: role.get("color") for role in config["roles"]}
	fonts = HERE.parents[1] / "assets/ui/font"
	font = lambda size: ImageFont.truetype(str(fonts / "be_vietnam_pro_medium.ttf"), size)
	board = Image.new("RGB", (1500, 1180), "#1e1f22")
	pen = ImageDraw.Draw(board)
	for index, (name, role, _draw) in enumerate(ICONS):
		for scale in (2, 4):
			path = HERE / "export" / str(SIZE * scale) / f"role_{name}.png"
			path.parent.mkdir(parents=True, exist_ok=True)
			picture(name, SIZE * scale).save(path, optimize=True)
		x, y = 20 + index % 3 * 250, 20 + index // 3 * 285
		pen.rounded_rectangle((x, y, x + 235, y + 270), 16, fill="#313338")
		big = picture(name, 192)
		board.paste(big, (x + 21, y + 16), big)
		pen.text((x + 117, y + 238), role, font=font(22), fill="#f2f3f5", anchor="mm")
		# As Discord shows it on a 2x screen: a 20 px icon beside a 16 px name.
		small = picture(name, 128).resize((40, 40), Image.LANCZOS)
		for left, back, text in ((790, "#313338", "#dbdee1"), (1145, "#ffffff", "#313338")):
			row = 20 + index * 95
			pen.rectangle((left, row, left + 335, row + 95), fill=back)
			pen.text((left + 24, row + 47), role, font=font(29), fill=colours.get(role) or text, anchor="lm")
			end = left + 24 + pen.textlength(role, font=font(29))
			board.paste(small, (int(end) + 12, row + 28), small)
		pen.rectangle((20 + index * 162, 900, 20 + index * 162 + 150, 1000), fill="#2b2d31")
		pen.rectangle((20 + index * 162, 1010, 20 + index * 162 + 150, 1110), fill="#f2f3f5")
		for top in (900, 1010):
			for size, dx in ((48, 14), (32, 72), (20, 114)):
				tiny = picture(name, 128).resize((size, size), Image.LANCZOS)
				board.paste(tiny, (20 + index * 162 + dx, top + 50 - size // 2), tiny)
	pen.text((20, 1145), "48, 32 và 20 px. Vẽ bằng mã, không dùng mô hình ảnh.", font=font(20), fill="#949ba4", anchor="lm")
	board.save(HERE / "review_board.png", optimize=True)
	print(HERE / "review_board.png")


def main() -> None:
	if "--export" in sys.argv:
		export()
		return
	specs = HERE / "specs"
	specs.mkdir(exist_ok=True)
	for name, _role, draw in ICONS:
		icon = draw()
		rows = icon.outlined()
		used = sorted({ch for row in rows for ch in row if ch != "."})
		spec = {"schema": "codeart2d.pixelspec.v1", "name": f"role_{name}_v01", "canvas": [icon.size, icon.size],
				"palette": {ch: PALETTE[ch] for ch in used}, "outline": {"mode": "none"},
				"layers": [{"name": "icon", "origin": [0, 0], "rows": rows}]}
		(specs / f"role_{name}_v01.pixelspec.json").write_text(json.dumps(spec, indent=1) + "\n", encoding="utf-8")
	print(f"{len(ICONS)} specs written")


if __name__ == "__main__":
	main()
