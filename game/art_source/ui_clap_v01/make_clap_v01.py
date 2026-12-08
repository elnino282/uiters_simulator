"""Writes the PixelSpec sources of the clap v01 (code-drawn, no image model).

Two 16x16 frames shown over someone who claps after a song at the piano (PD-094, UI_STYLE.md): the hands apart, then
together with small marks around them. Every pixel is hand-placed, the #222034 outline included (the renderer adds none).
Colours: upl_core_v1 only, the cream hands and accent cuffs of ui_emote_icons_v01's waving hand; light from the left.

    .venv/bin/python game/art_source/ui_clap_v01/make_clap_v01.py          writes specs/
    (render each spec with codeart2d render_pixelspec.py --strict-qc into render/<name>/)
    .venv/bin/python game/art_source/ui_clap_v01/make_clap_v01.py --pack   packs render/ into the strip

The strip (game/assets/ui/emotes/ui_clap_v01.png) is 32x16: apart, together.
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
STRIP = HERE.parents[1] / "assets/ui/emotes/ui_clap_v01.png"
SIZE = 16
PALETTE = {
	"k": "#222034",  # outline
	"w": "#eee5cf",  # cream
	"g": "#c7c7b3",  # cream shade
	"r": "#c46c56",  # accent
	"R": "#914b4b",  # accent shadow
}

FRAMES = [
	("clap_apart", [
		"................",
		"................",
		"................",
		"..kkkk....kkkk..",
		"kkkwkwk..kwkwkkk",
		"kwkwkwk..kwkwkwk",
		"kwkwkwk..kwkwkwk",
		"kwkwkwk..kwkwkwk",
		"kwwwwwk..kwwwwwk",
		"kwwwwwk..kwwwwwk",
		"kwwwwgk..kgwwwwk",
		".kwwwgk..kgwwwk.",
		"..krrRk..kRRrk..",
		"..krrRk..kRRrk..",
		"..kkkkk..kkkkk..",
		"................",
	]),
	("clap_together", [
		".......rr.......",
		"..r....rr....r..",
		"...r........r...",
		"......kkkk......",
		"...kkkwkwgkk....",
		"rr.kwkwkwgkgk.rr",
		"...kwkwkwgkgk...",
		"...kwkwkwgkgk...",
		"...kwwwwwgkgk...",
		"...kwwwwwgggk...",
		"...kwwwwwgggk...",
		"....kwwwgggk....",
		"....krrRRRRk....",
		"....krrRRRRk....",
		"....kkkkkkkk....",
		"................",
	]),
]


def pack() -> None:
	"""Packs the rendered frames into the runtime strip."""
	from PIL import Image
	strip = Image.new("RGBA", (SIZE * len(FRAMES), SIZE), (0, 0, 0, 0))
	for index, (name, _rows) in enumerate(FRAMES):
		frame = Image.open(HERE / "render" / f"{name}_v01" / "base" / "frames" / f"{name}_v01.png").convert("RGBA")
		assert frame.size == (SIZE, SIZE), name
		strip.paste(frame, (index * SIZE, 0))
	strip.save(STRIP)
	print(STRIP)


def main() -> None:
	if "--pack" in sys.argv:
		pack()
		return
	specs = HERE / "specs"
	specs.mkdir(exist_ok=True)
	for name, rows in FRAMES:
		assert len(rows) == SIZE and all(len(row) == SIZE for row in rows), name
		used = sorted({ch for row in rows for ch in row if ch != "."})
		spec = {
			"schema": "codeart2d.pixelspec.v1",
			"name": f"{name}_v01",
			"canvas": [SIZE, SIZE],
			"palette": {ch: PALETTE[ch] for ch in used},
			"outline": {"mode": "none"},
			"layers": [{"name": "part0", "origin": [0, 0], "rows": rows}],
		}
		path = specs / f"{name}_v01.pixelspec.json"
		path.write_text(json.dumps(spec, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
		print(path)


if __name__ == "__main__":
	main()
