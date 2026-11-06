"""UIT gate A stone sign, v04.

Outputs (per variant 'current' / 'classic'):
  export_draft/uit_gate_stone_sign_<variant>_v04.png         world sprite 77x37 (11 px/m, 3/4 view)
  export_draft/uit_gate_stone_sign_<variant>_closeup_v04.png 384x148 inspect art, all five lines legible
Text lives in sign_text_v04.json (data-driven). Lines 2-3 use DejaVu Serif (art_source/fonts, free licence),
rendered without anti-aliasing; lines 1/4/5 use the hand-drawn 5x7 font in sign_font_v04.py so that every
Vietnamese mark survives. Hand edits made in Pixelorama live in touchup/*.png (exported from touchup/*.pxo)
and are composited last, so re-running this script keeps them. Palette: upl_core_v1 only.
"""
import json, random
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import retractable_gate_v04 as rg
import sign_font_v04 as sf
from gate_a_props_v04 import FONT, MARK, text as tiny_text, text_w as tiny_w, rect

HERE = Path(__file__).resolve().parent
FONTS = HERE.parents[1] / "fonts"
OUT, REV, TOUCH = HERE.parent / "export_draft", HERE.parent / "review", HERE / "touchup"
PAL = {h for h in "222034 3f3f55 696a6a 9b9c91 c7c7b3 eee5cf 365b3d 527a49 71936b a4bb72 674c3b 987051 c49a6c dfbf8a 35566b 558999 8bbbc1 914b4b c46c56 e5ac69 70483f ad7560 d7a17d f1c9a0".split()}
def rgb(h): assert h in PAL, h; return (int(h[:2], 16), int(h[2:4], 16), int(h[4:], 16), 255)
INK, INK2 = rgb("222034"), rgb("3f3f55")

def mask(txt, font_file, size, max_w, tracking=0):
    """1-bit text mask, no anti-aliasing; shrinks the font until it fits max_w."""
    while True:
        f = ImageFont.truetype(str(FONTS / font_file), size)
        if tracking is None:
            w = int(f.getlength(txt)) + 2
        else:
            ws = [int(f.getlength(ch)) for ch in txt]
            w = sum(ws) + tracking * (len(txt) - 1) + 2
        if w <= max_w or size <= 6: break
        size -= 1
    asc, desc = f.getmetrics()
    m = Image.new("1", (w + 4, asc + desc + 6), 0); d = ImageDraw.Draw(m); d.fontmode = "1"
    if tracking is None:
        d.text((1, 3), txt, font=f, fill=1)
    else:
        x = 1
        for ch, cw in zip(txt, ws):
            d.text((x, 3), ch, font=f, fill=1); x += cw + tracking
    return m.crop(m.getbbox()), size

def stamp(im, m, x, y, face, shade, edge, flat=False, drop=(1, 1)):
    """Raised letters: 1 px drop shade; big lines get a darker lower half for metal depth.
    Plain 5x7 text uses drop=(1, 0): a downward shade would fill the 2 px counters of 8, 3, 6."""
    pts = [(i, j) for j in range(m.height) for i in range(m.width) if m.getpixel((i, j))]
    top, bottom = min(j for _, j in pts), max(j for _, j in pts)
    for i, j in pts: im.putpixel((x + i + drop[0], y + j + drop[1]), edge)
    for i, j in pts:
        im.putpixel((x + i, y + j), face if flat or (j - top) < (bottom - top) * 0.55 else shade)

def clear_halo(im, m, x, y, base):
    """Remove stone speckle within 1 px of a letter so small text keeps a clean silhouette."""
    for j in range(m.height):
        for i in range(m.width):
            if m.getpixel((i, j)):
                for dy in (-1, 0, 1, 2):
                    for dx in (-1, 0, 1, 2): im.putpixel((x + i + dx, y + j + dy), base)

def stone(im, x0, y0, x1, y1, base, dark, light, seed, density=0.02):
    """Sparse 1 px marks: density 0.02 is about 5 marks per 16 px tile (STYLE_GUIDE allows 2-6)."""
    r = random.Random(seed)
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            im.putpixel((x, y), base)
            v = r.random()
            if v < density * 0.65: im.putpixel((x, y), dark)
            elif v < density: im.putpixel((x, y), light)

def small_line(txt, max_w):
    """Widest setting of the 5x7 font that fits max_w: bold and airy first, plain and tight last."""
    for bold, tracking, space in ((True, 2, 6), (True, 1, 5), (False, 2, 5), (False, 1, 4), (False, 1, 3)):
        m = sf.text_mask(txt, bold, tracking, space)
        if m.width <= max_w: return m, (bold, tracking, space)
    raise ValueError(f"line does not fit {max_w} px: {txt}")

def touchup(im, name):
    """Composite the Pixelorama overlay if there is one: opaque pixels replace, alpha 0 keeps."""
    path = TOUCH / f"{name}_touchup_v04.png"
    if path.exists():
        over = Image.open(path).convert("RGBA")
        assert over.size == im.size, (path, over.size, im.size)
        im.alpha_composite(over)
    return im

def closeup(var, cfg):
    """384x148, proportions measured from the reference sign: inner frame at 9 px, slab joints at 56 and 94."""
    W, H, F = 384, 148, 9
    base, dark, light = (rgb(h) for h in cfg["stone"])
    face, shade, edge = (rgb(h) for h in cfg["letter"])
    uface, ushade, uedge = (rgb(h) for h in cfg["url"])
    L, TOP = cfg["lines"], sf.PAD_TOP
    serif = "DejaVuSerifCondensed-Bold.ttf"
    m1, _ = small_line(L[0], 340)
    m2, _ = mask(L[1], serif, 21, 240, None)
    m3, _ = mask(L[2], serif, 31, 348, None)
    m4, _ = small_line(L[3], 340)
    items = [  # mask, x, y, colours, flat, drop
        (m1, (W - m1.width) // 2, 20 - TOP, (face, shade, edge), True, (1, 1)),
        (m2, (W - m2.width) // 2, 33, (face, shade, edge), False, (1, 1)),
        (m3, (W - m3.width) // 2, 61, (face, shade, edge), False, (1, 1)),
        (m4, (W - m4.width) // 2, 103 - TOP, (face, shade, edge), True, (1, 1)),
    ]
    if "www." in L[4]:     # website keeps its own colour
        head, url = L[4].split("www.", 1)
        _, (bold, tr, sp) = small_line(L[4], 356)
        mh, mu = sf.text_mask(head.rstrip(), bold, tr, sp), sf.text_mask("www." + url, bold, tr, sp)
        x = (W - (mh.width + sp + mu.width)) // 2
        items += [(mh, x, 120 - TOP, (face, shade, edge), True, (1, 0)),
                  (mu, x + mh.width + sp, 120 - TOP, (uface, ushade, uedge), True, (1, 0))]
    else:
        m5, _ = small_line(L[4], 356)
        items.append((m5, (W - m5.width) // 2, 120 - TOP, (face, shade, edge), True, (1, 0)))

    im = Image.new("RGBA", (W, H), INK)
    stone(im, 1, 1, W - 2, H - 2, base, dark, light, 7)
    for m, x, y, *_ in items: clear_halo(im, m, x, y, base)
    # bevelled edge, inner panel line, slab joints (behind the letters, as on the real sign)
    for x in range(1, W - 1): im.putpixel((x, 1), light); im.putpixel((x, H - 2), dark)
    for y in range(1, H - 1): im.putpixel((1, y), light); im.putpixel((W - 2, y), dark)
    for x in range(F, W - F): im.putpixel((x, F), dark); im.putpixel((x, H - F - 1), light)
    for y in range(F, H - F): im.putpixel((F, y), dark); im.putpixel((W - F - 1, y), light)
    if var == "current":
        for x in range(F + 1, W - F - 1): im.putpixel((x, 56), dark); im.putpixel((x, 94), dark)
        for y in range(F + 1, 56):
            im.putpixel((98, y), dark); im.putpixel((188, y), dark)
    for m, x, y, (f, s, e), flat, drop in items: stamp(im, m, x, y, f, s, e, flat, drop)
    return touchup(im, f"sign_{var}_closeup")

def micro(im, txt, y, col, W, space=1):
    """Line too small to read at 11 px/m: a 1 px stroke per letter with real word gaps. This is texture,
    not text (STYLE_GUIDE: no text under 5 px); the readable copy of these lines is the close-up."""
    w = sum(space if ch == " " else 1 for ch in txt)
    x = (W - w) // 2
    for ch in txt:
        if ch == " ": x += space; continue
        im.putpixel((x, y), col); x += 1

def world(var, cfg):
    """77x37 sprite: lines 2-3 readable in the 3x5 font, lines 1/4/5 as word-rhythm strokes."""
    W, H = 77, 37
    base, dark, light = (rgb(h) for h in cfg["stone"])
    face, shade, edge = (rgb(h) for h in cfg["letter"])
    uface = rgb(cfg["url"][0])
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    stone(im, 1, 4, W - 2, 27, base, dark, light, 3, density=0.012)
    for x in range(1, W - 1):
        im.putpixel((x, 1), light); im.putpixel((x, 2), light); im.putpixel((x, 3), base)
        im.putpixel((x, 0), INK)
    for y in range(0, 28): im.putpixel((0, y), INK); im.putpixel((W - 1, y), INK); im.putpixel((W - 2, y), dark)
    L = cfg["lines"]
    def tiny(s, y, col):
        tmp = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        tiny_text(tmp, s, (W - tiny_w(s)) // 2, y, "ink")
        pts = [(i, j) for j in range(H) for i in range(W) if tmp.getpixel((i, j))[3]]
        ps = set(pts)
        for i, j in pts:   # shade only directly below a stroke end, never diagonal (keeps 3x5 glyphs crisp)
            if (i, j + 1) not in ps and j + 1 < H and var == "classic": im.putpixel((i, j + 1), edge)
        for i, j in pts: im.putpixel((i, j), col)
    micro(im, L[0], 6, face, W, space=2)
    tiny(L[1], 9, face)
    tiny(L[2], 16, face)
    micro(im, L[3], 23, face, W, space=2)
    if "www." in L[4]:
        head, url = L[4].split("www.", 1)
        url = "www." + url
        x0 = (W - len(head) - len(url)) // 2
        micro(im, head, 25, face, len(head) + 2 * x0)
        micro(im, url, 25, uface, 2 * (x0 + len(head)) + len(url))
    else:
        micro(im, L[4], 25, face, W)
    for x in range(1, W - 1): im.putpixel((x, 28), INK2); im.putpixel((x, 29), INK2); im.putpixel((x, 30), INK)
    stone(im, 1, 31, W - 2, 35, rgb("9b9c91"), rgb("696a6a"), rgb("c7c7b3"), 11, density=0.075)
    for x in range(W): im.putpixel((x, 36), INK)
    for y in range(31, 36): im.putpixel((0, y), INK); im.putpixel((W - 1, y), INK)
    return touchup(im, f"sign_{var}_world")

def check_palette(im, name):
    """Fail the build on any colour outside upl_core_v1 or any semi-transparent pixel."""
    bad = {c for c in im.get_flattened_data() if c[3] not in (0, 255) or (c[3] and "%02x%02x%02x" % c[:3] not in PAL)}
    assert not bad, (name, sorted(bad)[:8])

def main():
    cfg = json.loads((HERE / "sign_text_v04.json").read_text(encoding="utf-8"))["variants"]
    OUT.mkdir(exist_ok=True); REV.mkdir(exist_ok=True)
    sheet = Image.new("RGBA", (384 + 8 + 77, 148 * 2 + 8), (0, 0, 0, 0))
    for k, (var, c) in enumerate(cfg.items()):
        cu, wd = closeup(var, c), world(var, c)
        check_palette(cu, f"{var} closeup"); check_palette(wd, f"{var} world")
        cu.save(OUT / f"uit_gate_stone_sign_{var}_closeup_v04.png")
        wd.save(OUT / f"uit_gate_stone_sign_{var}_v04.png")
        sheet.alpha_composite(cu, (0, k * 156)); sheet.alpha_composite(wd, (392, k * 156 + 55))
    sheet.save(REV / "sign_v04_sheet_1x.png")
    sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save(REV / "sign_v04_sheet_3x.png")
    print("ok", sheet.size)

if __name__ == "__main__":
    main()
