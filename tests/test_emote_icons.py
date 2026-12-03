"""Emote icons v01: the strip matches its code-drawn sources and stays inside the UI's part of upl_core_v1."""
import importlib.util
import re
import unittest
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('make_icons_v01', ROOT / 'game/art_source/ui_emote_icons_v01/make_icons_v01.py')
icons = importlib.util.module_from_spec(spec)
spec.loader.exec_module(icons)

STRIP = ROOT / 'game/assets/ui/emotes/ui_emote_icons_v01.png'
GPL = ROOT / 'game/art_source/palettes/upl_core_v1.gpl'


def upl_core_v1() -> set:
    rows = re.findall(r'^\s*(\d+)\s+(\d+)\s+(\d+)\t', GPL.read_text(encoding='utf-8'), re.M)
    return {'#%02x%02x%02x' % tuple(int(v) for v in row) for row in rows}


class EmoteIconTests(unittest.TestCase):
    def test_strip_is_the_sources(self):
        with Image.open(STRIP) as image:
            strip = image.convert('RGBA')
        self.assertEqual(strip.size, (icons.SIZE * len(icons.ICONS), icons.SIZE))
        for index, (name, _line, parts) in enumerate(icons.ICONS):
            expected = {}
            for (x, y), rows in parts:
                for dy, row in enumerate(rows):
                    for dx, ch in enumerate(row):
                        if ch != '.':
                            expected[(x + dx, y + dy)] = icons.PALETTE[ch]
            for py in range(icons.SIZE):
                for px in range(icons.SIZE):
                    r, g, b, a = strip.getpixel((index * icons.SIZE + px, py))
                    got = '#%02x%02x%02x' % (r, g, b) if a == 255 else None
                    self.assertIn(a, (0, 255), f'{name} ({px}, {py}) alpha {a}')
                    self.assertEqual(got, expected.get((px, py)), f'{name} ({px}, {py}): rerun make_icons_v01.py and --pack')

    def test_colours_are_ui_colours_of_the_palette(self):
        palette = upl_core_v1()
        self.assertLessEqual(set(icons.PALETTE.values()), palette)
        self.assertLessEqual(icons.BANNED, palette)
        self.assertFalse(set(icons.PALETTE.values()) & icons.BANNED)


if __name__ == '__main__':
    unittest.main()
