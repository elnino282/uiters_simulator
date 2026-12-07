"""Builds the chat's emoji font: a small colour subset of Twemoji for game/assets/ui/ui_theme.tres.

    .venv/bin/python -m pip install fonttools
    curl -LO https://github.com/mozilla/twemoji-colr/releases/download/v0.7.0/Twemoji.Mozilla.ttf
    .venv/bin/python game/art_source/ui_font_emoji_v01/make_emoji_font.py Twemoji.Mozilla.ttf

Keeps the emoji of EMOJI (the first PICKER_COUNT are the chat box's picker, ChatEmoji.PICKER), the sequences of SEQUENCES
and the flag letters. Every other emoji of the source shares one neutral glyph, so a phone's newest emoji shows as a
symbol instead of a hole. Skin tones, the joiner and the variation selector take no width: a thumbs-up with a skin tone
is the plain one. Digits and ASCII are left out, so they always come from Be Vietnam Pro.
The source is not kept in the repository; its SHA-256 is checked.
"""
import hashlib
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "game/assets/ui/font/twemoji_upl.ttf"
SOURCE_SHA256 = "6d90152ee0d29e82fe2a87793af5aa4b7ad13e6538360889e141e81ed299ee8e"

EMOJI = (
	# the picker: 24 for the chat box
	"😀😂😊😍😎🤔😅😭😱🥳👍👏🙏👋💪👀❤🔥✨🎉💯🎹🎵☕"
	# also drawn when typed
	"🤣😘😢😡😴🥺🙄😏🤩😇😋🤯😜🙃😬👎👌✌🤝🙌💔⭐✅❌❓❗🎶⚽🏀🏸🏆📚🎓💻🍜🧋🌸🐱🐶☀👩👨🧑"
)
SEQUENCES = ["👩‍🎓", "👨‍🎓", "🧑‍🎓", "🇻🇳"]
FLAG_LETTERS = range(0x1F1E6, 0x1F200)
TONES = range(0x1F3FB, 0x1F400)
ZERO_WIDTH = [0x200D, 0xFE0F]
# The keycap (1 and U+20E3) is not in the source's plain glyphs: it takes no width either.
BLANK = [0x20E3]
# What any emoji outside the list shows as: a plain white square.
GENERIC = 0x2B1C
# Slightly larger than the em, so that an emoji reads next to 10 px text; the line stays Be Vietnam Pro's height.
UNITS_PER_EM = 448
ASCENT, DESCENT = 440, -110


def main() -> None:
	source = Path(sys.argv[1])
	if hashlib.sha256(source.read_bytes()).hexdigest() != SOURCE_SHA256:
		sys.exit("make_emoji_font: not the Twemoji.Mozilla.ttf v0.7.0 this was written for")
	font = TTFont(source, recalcTimestamp=False)
	cmap = font.getBestCmap()
	wanted = {ord(c) for c in EMOJI + "".join(SEQUENCES)} | set(FLAG_LETTERS) | set(ZERO_WIDTH) | {GENERIC}
	missing = [hex(code) for code in sorted(wanted) if code not in cmap]
	if missing:
		sys.exit("make_emoji_font: the source has no " + ", ".join(missing))
	keep_sequences(font, SEQUENCES)
	others = [code for code in cmap if code >= 0x2600 and code not in wanted and code not in TONES]

	options = subset.Options()
	options.layout_features = ["*"]
	options.hinting = False
	options.glyph_names = False
	options.notdef_outline = True
	options.drop_tables += ["FFTM", "gasp", "cvt "]
	options.name_IDs = [0, 1, 2, 3, 4, 5, 6, 13, 14]
	cutter = subset.Subsetter(options)
	cutter.populate(unicodes=wanted)
	cutter.subset(font)

	cmap = font.getBestCmap()
	for code in ZERO_WIDTH:
		font["hmtx"][cmap[code]] = (0, 0)
	blank, generic = cmap[0xFE0F], cmap[GENERIC]
	for table in font["cmap"].tables:
		if table.format == 12:
			table.cmap.update({code: generic for code in others})
			table.cmap.update({code: blank for code in [*TONES, *BLANK]})
	font["cmap"].tables = [table for table in font["cmap"].tables if table.format == 12]
	font["head"].unitsPerEm = UNITS_PER_EM
	font["hhea"].ascent, font["hhea"].descent, font["hhea"].lineGap = ASCENT, DESCENT, 0
	font["OS/2"].sTypoAscender, font["OS/2"].sTypoDescender, font["OS/2"].sTypoLineGap = ASCENT, DESCENT, 0
	font["OS/2"].usWinAscent, font["OS/2"].usWinDescent = ASCENT, -DESCENT
	for name in font["name"].names:
		if name.nameID in (1, 3, 4, 6):
			name.string = "TwemojiUPL"
	font.save(OUT, reorderTables=True)
	print(f"{OUT.relative_to(ROOT)}: {OUT.stat().st_size} bytes, {len(font.getGlyphOrder())} glyphs, "
			f"{len(wanted)} emoji, {len(others)} more as the neutral glyph, "
			f"sha256 {hashlib.sha256(OUT.read_bytes()).hexdigest()}")


def keep_sequences(font: TTFont, sequences: list[str]) -> None:
	"""Drops every ligature but the ones of `sequences`."""
	cmap = font.getBestCmap()
	kept = [[cmap[ord(c)] for c in text] for text in sequences]
	for lookup in font["GSUB"].table.LookupList.Lookup:
		for table in lookup.SubTable:
			for first in list(table.ligatures):
				rest = [lig for lig in table.ligatures[first] if [first, *lig.Component] in kept]
				if rest:
					table.ligatures[first] = rest
				else:
					del table.ligatures[first]


if __name__ == "__main__":
	main()
