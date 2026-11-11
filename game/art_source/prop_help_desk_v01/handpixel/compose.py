"""Chapter 1 card desk: hand-finished pixel composite over the Agent Sprite Forge reduction.

Input: ../work/pal48/desk_box_48.png (approved master take 1, majority palette snap to upl_core_v1 + the proposed
uit_blue ramp). The table and chairs come from it; the banner, its poles, the lettering ("CHÀO MỪNG / TÂN SINH
VIÊN", hand-set in a 3x5 pixel font) and the UIT mark on the cloth are drawn here; then a 1 px #222034 outline.
Output: the full desk plus two runtime sprites split at the back edge of the table top:
- prop_help_desk_v01.png: the table (sorts at the desk's ground line, in front of the staff);
- prop_desk_banner_v01.png: banner, poles and chairs (sorts behind the staff).
Usage: compose.py <out-dir>
"""
import sys
from pathlib import Path
from PIL import Image

HERE = Path(__file__).parent
## The banner rides TOP_PAD px above the chairs so the staff's heads (24 px sprites, 22 px behind the table front)
## stay below its lettering.
TOP_PAD = 12
W, H = 62, 47 + TOP_PAD
INK, WHITE, BLUE, DARK, LIGHT, POLE = "222034", "eee5cf", "0954d3", "0f2c96", "7fa0e6", "9b9c91"
TABLE_TOP_ROW = 25 + TOP_PAD  # back edge of the table top: rows from here (inside TABLE_X) are the front sprite
TABLE_X = (6, 55)

GLYPHS = {
    "A": [".#.", "#.#", "###", "#.#", "#.#"], "C": ["###", "#..", "#..", "#..", "###"],
    "E": ["###", "#..", "##.", "#..", "###"], "G": ["###", "#..", "#.#", "#.#", "###"],
    "H": ["#.#", "#.#", "###", "#.#", "#.#"], "I": ["###", ".#.", ".#.", ".#.", "###"],
    "M": ["#...#", "##.##", "#.#.#", "#...#", "#...#"], "N": ["##.", "#.#", "#.#", "#.#", "#.#"],
    "O": ["###", "#.#", "#.#", "#.#", "###"], "S": ["###", "#..", "###", "..#", "###"],
    "T": ["###", ".#.", ".#.", ".#.", ".#."], "U": ["#.#", "#.#", "#.#", "#.#", "###"],
    "V": ["#.#", "#.#", "#.#", "#.#", ".#."],
}
# Marks above the capitals, as (dx, dy) pixels relative to the glyph's top-left (dy < 0 is above the cap line).
GRAVE = [(0, -2), (1, -1)]
CIRCUMFLEX = [(1, -2), (0, -1), (2, -1)]
LETTERS = {"À": ("A", GRAVE), "Â": ("A", CIRCUMFLEX), "Ê": ("E", CIRCUMFLEX), "Ừ": ("U", GRAVE + [(3, -1), (3, 0)])}


def rgb(h: str) -> tuple:
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def advance(ch: str) -> int:
    if ch == " ":
        return 2
    base = LETTERS.get(ch, (ch, []))[0]
    return len(GLYPHS[base][0]) + 1 + (1 if ch == "Ừ" else 0)


def text_width(text: str) -> int:
    return sum(advance(ch) for ch in text) - 1


def draw_text(im: Image.Image, text: str, x: int, y: int, color: str) -> None:
    for ch in text:
        if ch == " ":
            x += advance(ch)
            continue
        base, marks = LETTERS.get(ch, (ch, []))
        for gy, row in enumerate(GLYPHS[base]):
            for gx, c in enumerate(row):
                if c == "#":
                    im.putpixel((x + gx, y + gy), rgb(color))
        for dx, dy in marks:
            im.putpixel((x + dx, y + dy), rgb(color))
        x += advance(ch)


def compose() -> Image.Image:
    src = Image.open(HERE / "../work/pal48/desk_box_48.png").convert("RGBA")
    im = Image.new("RGBA", (W, H))
    body = src.crop((0, 9, 48, 37))
    px = body.load()
    for y in range(0, 8):  # the reduction's own poles beside the chairs
        for x in (4, 5, 42, 43):
            px[x, y] = (0, 0, 0, 0)
    im.paste(body, (7, 18 + TOP_PAD), body)
    # Poles, then the banner between them.
    for y in range(1, 31 + TOP_PAD):
        im.putpixel((3, y), rgb(POLE))
        im.putpixel((58, y), rgb(POLE))
    for x in range(4, 58):
        im.putpixel((x, 1), rgb(DARK))
        im.putpixel((x, 18), rgb(LIGHT))
        im.putpixel((x, 19), rgb(DARK))
        for y in range(2, 18):
            im.putpixel((x, y), rgb(BLUE if x in (4, 57) else WHITE))
    for line, y in (("CHÀO MỪNG", 5), ("TÂN SINH VIÊN", 12)):
        draw_text(im, line, 5 + (52 - text_width(line)) // 2, y, DARK)
    # UIT mark on the cloth: clear the blurred logo, then letters and the dashed rule of the shirt logo.
    for y in range(35 + TOP_PAD, 44 + TOP_PAD):
        for x in range(25, 37):
            if im.getpixel((x, y))[3]:
                im.putpixel((x, y), rgb(BLUE))
    draw_text(im, "UIT", 26, 36 + TOP_PAD, WHITE)
    for x in range(26, 37, 2):
        im.putpixel((x, 42 + TOP_PAD), rgb(LIGHT))
    # 1 px ink outline round the whole silhouette.
    out = im.copy()
    src_px, dst_px = im.load(), out.load()
    for y in range(H):
        for x in range(W):
            if src_px[x, y][3]:
                continue
            if any(0 <= x + dx < W and 0 <= y + dy < H and src_px[x + dx, y + dy][3]
                   for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                dst_px[x, y] = rgb(INK)
    return out


def split(full: Image.Image) -> tuple:
    front, back = Image.new("RGBA", full.size), Image.new("RGBA", full.size)
    for y in range(full.height):
        for x in range(full.width):
            p = full.getpixel((x, y))
            if p[3]:
                in_table = y >= TABLE_TOP_ROW and TABLE_X[0] <= x <= TABLE_X[1]
                (front if in_table else back).putpixel((x, y), p)
    return front, back


if __name__ == "__main__":
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    full = compose()
    full.save(out / "prop_help_desk_full_v01.png")
    front, back = split(full)
    front.save(out / "prop_help_desk_v01.png")
    back.save(out / "prop_desk_banner_v01.png")
