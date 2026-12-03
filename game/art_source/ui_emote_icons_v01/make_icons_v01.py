"""Writes the PixelSpec sources of the emote icons v01 (code-drawn, no image model).

Six 16x16 icons for the emote bar (UI_STYLE.md "HUD trong phòng"; owner, 2026-12-02): a waving hand (Xin chào!), a
basketball with a question mark (Đấu không?), a laughing face (Haha), a star (Hay quá!), an hourglass (Chờ chút) and an
open door with an arrow going out (Tạm biệt). Every pixel is hand-placed, the #222034 outline included (the renderer
adds none), so the small marks around the hand and the star stay 1 px. Colours: upl_core_v1 only, none of the skin,
cold, UIT blue, #365b3d or #71936b colours UI_STYLE §2 keeps out of the UI; at most four besides the outline; light
from the top left. Each layer is a part placed at `origin` on the 16x16 canvas.

    .venv/bin/python game/art_source/ui_emote_icons_v01/make_icons_v01.py          writes specs/
    (render each spec with codeart2d render_pixelspec.py --strict-qc into render/<name>/)
    .venv/bin/python game/art_source/ui_emote_icons_v01/make_icons_v01.py --pack   packs render/ into the strip

The strip (game/assets/ui/emotes/ui_emote_icons_v01.png) is 96x16: the icons in EmoteBar.LINES order, 16 px apart.
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
STRIP = HERE.parents[1] / "assets/ui/emotes/ui_emote_icons_v01.png"
SIZE = 16
PALETTE = {
	"k": "#222034",  # outline
	"w": "#eee5cf",  # cream
	"g": "#c7c7b3",  # cream shade
	"a": "#e5ac69",  # warm highlight
	"c": "#c49a6c",  # tan shade
	"r": "#c46c56",  # accent
	"R": "#914b4b",  # accent shadow
	"b": "#987051",  # wood
	"B": "#674c3b",  # dark wood
	"G": "#527a49",  # green
	"L": "#a4bb72",  # light green
}
BANNED = {"#35566b", "#558999", "#8bbbc1", "#70483f", "#ad7560", "#d7a17d", "#f1c9a0", "#0f2c96", "#0954d3",
		"#7fa0e6", "#365b3d", "#71936b"}

# Name, line it stands for, parts as (origin, rows).
ICONS = [
	("emote_hello", "Xin chào!", [((0, 0), [
		"................",
		".......kk.......",
		"..R.kkkwwkkk.R..",
		".R.kwgkwgkwgk.R.",
		".R.kwgkwgkwgk.R.",
		"..RkwgkwgkwgkR..",
		".kkkwwwwwwwgk...",
		"kwwkwwwwwwwgk...",
		"kwwkwwwwwwwgk...",
		".kwwwwwwwwwgk...",
		"..kwwwwwwwggk...",
		"...kwwwwwwggk...",
		"....krrrrrrk....",
		"....krrrrrRk....",
		"....kkkkkkkk....",
		"................",
	])]),
	("emote_versus", "Đấu không?", [((1, 3), [
		"....kkkk....",
		"..kkaaRrkk..",
		".kaarrRrrrk.",
		".karrrRrrrk.",
		"karrrrRrrrrk",
		"krrrrrRrrrrk",
		"kRRRRRRRRRRk",
		"krrrrrRrrrrk",
		".krrrrRrrrk.",
		".krrrrRrrrk.",
		"..kkrrRrkk..",
		"....kkkk....",
	]), ((12, 0), [
		"kkk",
		"..k",
		".kk",
		".k.",
		"...",
		".k.",
	])]),
	("emote_laugh", "Haha", [((1, 1), [
		".....kkkk.....",
		"...kkaaaakk...",
		"..kaaaaaaaak..",
		".kaaaaaaaaaak.",
		".kaakaaaakaak.",
		"kaakakaakakack",
		"kaaaaaaaaaaack",
		"kaakkkkkkkkack",
		"kaakRRRRRRkack",
		".kaakRrrRkcck.",
		".kaaakkkkacck.",
		"..kaaaaaacck..",
		"...kkcccckk...",
		".....kkkk.....",
	])]),
	("emote_great", "Hay quá!", [((1, 2), [
		"......k......",
		".....kwk.....",
		".....kwk.....",
		"....kwaak....",
		"kkkkkwaakkkkk",
		".kwwaaaaaack.",
		"..kwaaaaack..",
		"...kaaaack...",
		"..kaaaaacck..",
		"..kaaakccck..",
		".kaak...kcck.",
		".kkkk...kkkk.",
	]), ((12, 0), [
		".R.",
		"RRR",
		".R.",
	])]),
	("emote_wait", "Chờ chút", [((2, 1), [
		"kkkkkkkkkkkk",
		"kbbbbbbbbbbk",
		"kkkkkkkkkkkk",
		".kwgggggggk.",
		".kwaaaaaagk.",
		"..kwaaaagk..",
		"...kwaagk...",
		"....kaak....",
		"...kgaagk...",
		"..kwgaaggk..",
		".kwgaaaaggk.",
		".kwaaaaaaak.",
		"kkkkkkkkkkkk",
		"kbbbbbbbbbbk",
		"kkkkkkkkkkkk",
	])]),
	("emote_bye", "Tạm biệt", [((1, 1), [
		"kkkkkkkk",
		"kcckBBBk",
		"kcckBBBk",
		"kcckBBBk",
		"kcckBBBk",
		"kcckBBBk",
		"kcckBBBk",
		"kckkBBBk",
		"kcckBBBk",
		"kcckBBBk",
		"kcckBBBk",
		"kcckBBBk",
		"kcckBBBk",
		"kkkkkkkk",
	]), ((5, 4), [
		"......k...",
		"......kk..",
		"kkkkkkkLk.",
		"kLLLLLLLLk",
		"kGGGGGGGGk",
		"kkkkkkkGk.",
		"......kk..",
		"......k...",
	])]),
]


def check(name: str, parts: list) -> None:
	"""Parts fit the canvas, rows are even and only palette colours are used, four at most besides the outline."""
	used = set()
	for (x, y), rows in parts:
		width = len(rows[0])
		assert all(len(row) == width for row in rows), f"{name}: uneven rows"
		assert x >= 0 and y >= 0 and x + width <= SIZE and y + len(rows) <= SIZE, f"{name}: part off the canvas"
		used |= {ch for row in rows for ch in row if ch != "."}
	assert used <= PALETTE.keys(), f"{name}: unknown colours {used - PALETTE.keys()}"
	assert len(used - {"k"}) <= 4, f"{name}: {len(used) - 1} colours besides the outline"
	assert not {PALETTE[ch] for ch in used} & BANNED, f"{name}: a colour the UI must not use"


def pack() -> None:
	"""Packs the rendered frames into the runtime strip."""
	from PIL import Image
	strip = Image.new("RGBA", (SIZE * len(ICONS), SIZE), (0, 0, 0, 0))
	for index, (name, _line, _parts) in enumerate(ICONS):
		frame = Image.open(HERE / "render" / f"{name}_v01" / "base" / "frames" / f"{name}_v01.png").convert("RGBA")
		assert frame.size == (SIZE, SIZE), name
		strip.paste(frame, (index * SIZE, 0))
	STRIP.parent.mkdir(parents=True, exist_ok=True)
	strip.save(STRIP)
	print(STRIP)


def main() -> None:
	if "--pack" in sys.argv:
		pack()
		return
	specs = HERE / "specs"
	specs.mkdir(exist_ok=True)
	for name, line, parts in ICONS:
		check(name, parts)
		used = sorted({ch for _, rows in parts for row in rows for ch in row if ch != "."})
		spec = {
			"schema": "codeart2d.pixelspec.v1",
			"name": f"{name}_v01",
			"canvas": [SIZE, SIZE],
			"palette": {ch: PALETTE[ch] for ch in used},
			"outline": {"mode": "none"},
			"layers": [{"name": f"part{index}", "origin": list(origin), "rows": rows}
					for index, (origin, rows) in enumerate(parts)],
		}
		path = specs / f"{name}_v01.pixelspec.json"
		path.write_text(json.dumps(spec, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
		print(path, line)


if __name__ == "__main__":
	main()
