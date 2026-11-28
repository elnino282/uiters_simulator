"""Writes the PixelSpec sources of the wardrobe icons v03 (code-drawn, no image model).

Each icon is a hand-drawn part map (24x24). Cloth pixels ("B") are shaded by their place in the row: the first two
are light, the last three are shade, the rest mid. The colours come from the matching char_paperdoll_v03 sheet, so
an icon matches the shirt the doll wears. The renderer (codeart2d render_pixelspec.py) adds the #222034 outline.

    .venv/bin/python game/art_source/ui_wardrobe_icons_v03/make_icons_v03.py
"""
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUTLINE = "#222034"

# Part map characters: B cloth (shaded), H hem or cuff (dark), K inside (darkest), C collar or hood rim (light),
# P seam or placket (shade), O button or snap, T trim (accent), G gold, W pocket edge (shade), anything in a
# palette ("l", "m", "s", "d", "k", "t", "g", "w"...) is literal.
ICONS = {
	"icon_top_tee_v03": {
		"palette": {"l": "#ec8a6e", "m": "#cf5f50", "s": "#a24343", "d": "#73304a"},
		"parts": {"H": "d", "K": "d", "C": "s"},
		"map": [
			"........................",
			"........................",
			"........................",
			".......BBB....BBB.......",
			".....BBBBBCKKCBBBBB.....",
			"...BBBBBBBCCCCBBBBBBB...",
			"..BBBBBBBBBBBBBBBBBBBB..",
			".BBBBBBBBBBBBBBBBBBBBBB.",
			".HHHHBBBBBBBBBBBBBBHHHH.",
			".....BBBBBBBBBBBBBB.....",
			".....BBBBBBBBBBBBBB.....",
			".....BBBBBBBBBBBBBB.....",
			".....BBBBBBBBBBBBBB.....",
			".....BBBBBBBBBBBBBB.....",
			".....BBBBBBBBBBBBBB.....",
			".....BBBBBBBBBBBBBB.....",
			".....BBBBBBBBBBBBBB.....",
			".....BBBBBBBBBBBBBB.....",
			".....BBBBBBBBBBBBBB.....",
			".....HHHHHHHHHHHHHH.....",
			"........................",
			"........................",
			"........................",
			"........................",
		],
	},
	"icon_top_shirt_v03": {
		"palette": {"l": "#f6f3ea", "m": "#dcd6c8", "s": "#b0aa9d", "d": "#7e7a7c"},
		"parts": {"H": "d", "K": "d", "C": "l", "P": "s", "O": "d"},
		"map": [
			"........................",
			"........................",
			"......CCC......CCC......",
			".....BBCCC....CCCBB.....",
			"....BBBBBCCKKCCBBBBB....",
			"...BBBBBBBCCCCBBBBBBB...",
			"...BBBBBBBBBPOBBBBBBB...",
			"..BBBBPBBBBBPBBBBBPBBB..",
			"..BBBBPBBBBBPBBBBBPBBB..",
			"..BBBBPBBBBBPOBBBBPBBB..",
			"..BBBBPBBBBBPBBBBBPBBB..",
			"..BBBBPBBBBBPBBBBBPBBB..",
			"..BBBBPBBBBBPOBBBBPBBB..",
			"..BBBBPBBBBBPBBBBBPBBB..",
			"..BBBBPBBBBBPBBBBBPBBB..",
			"..BBBBPBBBBBPOBBBBPBBB..",
			"..HHHHPBBBBBPBBBBBPHHHH.",
			"..HHHHPBBBBBPBBBBBPHHHH.",
			"......BBBBBBPBBBBBB.....",
			"......HHHHHHHHHHHHH.....",
			"........................",
			"........................",
			"........................",
			"........................",
		],
	},
	"icon_top_hoodie_v03": {
		"palette": {"l": "#86b46f", "m": "#5e8d55", "s": "#426844", "d": "#2d4838", "t": "#eee5cf"},
		"parts": {"H": "d", "K": "d", "C": "l", "P": "s", "T": "t", "W": "s"},
		"map": [
			"........................",
			"........CCCCCCCC........",
			".......CBBBBBBBBC.......",
			"......CBBKKKKKKBBC......",
			".....BCBKKKKKKKKBCB.....",
			"...BBBBCKKKKKKKKCBBBB...",
			"..BBBBBBCCCCCCCCBBBBBB..",
			"..BBBBPBBBTBBTBBBBPBBB..",
			"..BBBBPBBBTBBTBBBBPBBB..",
			"..BBBBPBBBBBBBBBBBPBBB..",
			"..BBBBPBBBBBBBBBBBPBBB..",
			"..BBBBPBBBWWWWBBBBPBBB..",
			"..BBBBPBBWBBBBWBBBPBBB..",
			"..BBBBPBWBBBBBBWBBPBBB..",
			"..BBBBPBWBBBBBBWBBPBBB..",
			"..BBBBPBWWWWWWWWBBPBBB..",
			"..HHHHPBBBBBBBBBBBPHHHH.",
			"..HHHHPBBBBBBBBBBBPHHHH.",
			"......HHHHHHHHHHHHH.....",
			"......HHHHHHHHHHHHH.....",
			"........................",
			"........................",
			"........................",
			"........................",
		],
	},
	"icon_top_raincoat_v03": {
		"palette": {"l": "#ffe98a", "m": "#f2c53d", "s": "#c99a24", "d": "#8f6a1c"},
		"parts": {"H": "d", "K": "d", "C": "l", "P": "s", "O": "d"},
		"map": [
			"........................",
			"........CCCCCCCC........",
			".......CBBBBBBBBC.......",
			"......CBBKKKKKKBBC......",
			"......CBKKKKKKKKBC......",
			".....BCBKKKKKKKKBCB.....",
			"....BBBCCCCCCCCCCBBB....",
			"...BBBBBBBBBPBBBBBBBB...",
			"..BBBBBBBBBBPOBBBBBBBB..",
			"..BBBBBBBBBBPBBBBBBBBB..",
			".BBBBBBBBBBBPBBBBBBBBBB.",
			".BBBBBBBBBBBPOBBBBBBBBB.",
			".BBBBBBBBBBBPBBBBBBBBBB.",
			".BBBBBBBBBBBPBBBBBBBBBB.",
			".BBBBBBBBBBBPOBBBBBBBBB.",
			".BBBBBBBBBBBPBBBBBBBBBB.",
			".BBBBBBBBBBBPBBBBBBBBBB.",
			".BBBBBBBBBBBPOBBBBBBBBB.",
			".BBBBBBBBBBBPBBBBBBBBBB.",
			".BBBBBBBBBBBPBBBBBBBBBB.",
			".BBBBBBBBBBBPBBBBBBBBBB.",
			".HHHHHHHHHHHHHHHHHHHHHH.",
			"........................",
			"........................",
		],
	},
	"icon_top_grad_gown_v03": {
		"palette": {"l": "#5d5e74", "m": "#3e3e54", "s": "#2c2b40", "d": "#1c1a2b", "t": "#0954d3", "g": "#f7d44c"},
		"parts": {"H": "d", "K": "d", "T": "t", "G": "g", "P": "s"},
		"map": [
			"........................",
			"........................",
			"........TTTKKTTT........",
			"......BBTTTKKTTTBB......",
			".....BBBBTTTTTTBBBB.....",
			"....BBBBBBTGGTBBBBBB....",
			"...BBBBBBBTGGTBBBBBBB...",
			"..BBBBBBBBTGGTBBBBBBBB..",
			".BBBBBBBBBTBBTBBBBBBBBB.",
			".BBBBHBBBBTBBTBBBBHBBBB.",
			".BBBHHBBBBTBBTBBBBHHBBB.",
			".HHH..BBBBTBBTBBBB..HHH.",
			"......BBBBTBBTBBBB......",
			"......BBBBTBBTBBBB......",
			"......BBBBTBBTBBBB......",
			"......BBBBTBBTBBBB......",
			"......BBBBTBBTBBBB......",
			"......BBBBTBBTBBBB......",
			".....BBBBBTBBTBBBBB.....",
			".....BBBBBTBBTBBBBB.....",
			".....HHHHHHHHHHHHHH.....",
			"........................",
			"........................",
			"........................",
		],
	},
	"icon_tab_hair_colour_v03": {
		# A painter's palette with four of the hair colours (AvatarCatalog hair_colour ramps, second step).
		"palette": {"l": "#fbfcff", "m": "#eee5cf", "s": "#dfbf8a", "d": "#987051",
				"a": "#2b1d2a", "b": "#9b6440", "c": "#c99a5b", "e": "#b5524a", "w": "#fbfcff"},
		"parts": {},
		"map": [
			"........................",
			"........................",
			"........................",
			"........................",
			"........llllllll........",
			"......llmmmmmmmmll......",
			".....lmmaammmbbmmmd.....",
			"....lmmaaaammbbbbmmd....",
			"...lmmmaaaammbbbbmmmd...",
			"...lmmmmaammmmbbmmmmd...",
			"..lmmdddmmmmmmmmmccmmd..",
			"..lmmd..dmmmmmmmccccmd..",
			"..lmmd..dmmmmmmmccccmd..",
			"..lmmmddmmmmmmmmmccmmd..",
			"...lmmmmmmmmmeemmmmmd...",
			"...lmmmmmmmmeeeemmmd....",
			"....smmmmmmmeeeemmsd....",
			".....ssmmmmmmeemssd.....",
			"......dssssssssssd......",
			"........dddddddd........",
			"........................",
			"........................",
			"........................",
			"........................",
		],
	},
}


def shade(name: str, icon: dict) -> list[str]:
	"""Turns the part map into palette rows."""
	rows = icon["map"]
	assert len(rows) == 24, name
	out = []
	for y, row in enumerate(rows):
		assert len(row) == 24, f"{name} row {y} is {len(row)} wide"
		filled = [x for x, ch in enumerate(row) if ch != "."]
		out_row = ""
		for x, ch in enumerate(row):
			if ch == "B":
				run_start = x
				while run_start > 0 and row[run_start - 1] != ".":
					run_start -= 1
				run_end = x
				while run_end < 23 and row[run_end + 1] != ".":
					run_end += 1
				out_row += "l" if x - run_start < 2 else ("s" if run_end - x < 3 else "m")
			elif ch in icon["parts"]:
				out_row += icon["parts"][ch]
			else:
				out_row += ch
		assert not filled or (filled[0] >= 1 and filled[-1] <= 22 and 1 <= y <= 22), f"{name} row {y} needs a 1 px outline margin"
		out.append(out_row)
	return out


def main() -> None:
	specs = HERE / "specs"
	specs.mkdir(exist_ok=True)
	for name, icon in ICONS.items():
		spec = {
			"schema": "codeart2d.pixelspec.v1",
			"name": name,
			"canvas": [24, 24],
			"palette": {**icon["palette"], "k": OUTLINE},
			"outline": {"mode": "solid", "color": "k"},
			"layers": [{"name": "icon", "origin": [0, 0], "rows": shade(name, icon)}],
		}
		(specs / f"{name}.pixelspec.json").write_text(json.dumps(spec, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
		print(specs / f"{name}.pixelspec.json")


if __name__ == "__main__":
	main()
