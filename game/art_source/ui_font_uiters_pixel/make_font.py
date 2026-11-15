"""Uiters Pixel – font bitmap tieng Viet (ban thuong + dam).
O 16px: hang 0..3 cho dau tren chu hoa, chu hoa hang 4..11 (8px), x-height hang 6..11,
duong co so (baseline) o y=12, phan duoi hang 12..15.
Xuat: TTF (moi pixel = 64 don vi, em 1024) + BMFont (.fnt + .png) + anh preview.
"""
import os, sys, unicodedata
from PIL import Image, ImageDraw

OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
CELL_H, BASE = 16, 12

# ---------- Glyph goc: (rows, top_row) ----------
G = {}
def cap(ch, rows): G[ch] = (rows, 4)
def low(ch, asc, x, desc=()):
    rows = list(asc) + list(x) + list(desc)
    G[ch] = (rows, 6 - len(asc))

cap("A", [".###.","#...#","#...#","#...#","#####","#...#","#...#","#...#"])
cap("B", ["####.","#...#","#...#","####.","#...#","#...#","#...#","####."])
cap("C", [".###.","#...#","#....","#....","#....","#....","#...#",".###."])
cap("D", ["####.","#...#","#...#","#...#","#...#","#...#","#...#","####."])
cap("E", ["#####","#....","#....","####.","#....","#....","#....","#####"])
cap("F", ["#####","#....","#....","####.","#....","#....","#....","#...."])
cap("G", [".###.","#...#","#....","#....","#.###","#...#","#...#",".####"])
cap("H", ["#...#","#...#","#...#","#####","#...#","#...#","#...#","#...#"])
cap("I", ["###",".#.",".#.",".#.",".#.",".#.",".#.","###"])
cap("J", ["..###","...#.","...#.","...#.","...#.","#..#.","#..#.",".##.."])
cap("K", ["#...#","#..#.","#.#..","##...","#.#..","#..#.","#...#","#...#"])
cap("L", ["#....","#....","#....","#....","#....","#....","#....","#####"])
cap("M", ["#.....#","##...##","#.#.#.#","#..#..#","#.....#","#.....#","#.....#","#.....#"])
cap("N", ["#...#","##..#","##..#","#.#.#","#.#.#","#..##","#..##","#...#"])
cap("O", [".###.","#...#","#...#","#...#","#...#","#...#","#...#",".###."])
cap("P", ["####.","#...#","#...#","#...#","####.","#....","#....","#...."])
cap("Q", [".###.","#...#","#...#","#...#","#...#","#.#.#","#..#.",".##.#"])
cap("R", ["####.","#...#","#...#","#...#","####.","#.#..","#..#.","#...#"])
cap("S", [".###.","#...#","#....",".###.","....#","....#","#...#",".###."])
cap("T", ["#####"] + ["..#.."] * 7)
cap("U", ["#...#"] * 7 + [".###."])
cap("V", ["#...#","#...#","#...#","#...#","#...#",".#.#.",".#.#.","..#.."])
cap("W", ["#.....#","#.....#","#.....#","#..#..#","#..#..#","#.#.#.#","##...##","#.....#"])
cap("X", ["#...#","#...#",".#.#.","..#..","..#..",".#.#.","#...#","#...#"])
cap("Y", ["#...#","#...#",".#.#.","..#..","..#..","..#..","..#..","..#.."])
cap("Z", ["#####","....#","...#.","..#..",".#...","#....","#....","#####"])

A2 = 2  # 2 hang ascender
low("a", [], [".###.","....#",".####","#...#","#...#",".####"])
low("b", ["#....","#...."], ["####.","#...#","#...#","#...#","#...#","####."])
low("c", [], [".###.","#...#","#....","#....","#...#",".###."])
low("d", ["....#","....#"], [".####","#...#","#...#","#...#","#...#",".####"])
low("e", [], [".###.","#...#","#####","#....","#...#",".###."])
low("f", ["..##",".#.."], ["####",".#..",".#..",".#..",".#..",".#.."])
low("g", [], [".####","#...#","#...#","#...#","#...#",".####"], ["....#","#...#",".###."])
low("h", ["#....","#...."], ["####.","#...#","#...#","#...#","#...#","#...#"])
low("i", [".#.","..."], ["##.",".#.",".#.",".#.",".#.","###"])
low("ı", [], ["##.",".#.",".#.",".#.",".#.","###"])
low("j", ["..#","..."], [".##","..#","..#","..#","..#","..#"], ["..#","#.#",".#."])
low("k", ["#...","#..."], ["#..#","#.#.","##..","#.#.","#..#","#..#"])
low("l", ["##.",".#."], [".#.",".#.",".#.",".#.",".#.","###"])
low("m", [], ["###.##.","#..#..#","#..#..#","#..#..#","#..#..#","#..#..#"])
low("n", [], ["####.","#...#","#...#","#...#","#...#","#...#"])
low("o", [], [".###.","#...#","#...#","#...#","#...#",".###."])
low("p", [], ["####.","#...#","#...#","#...#","#...#","####."], ["#....","#....","#...."])
low("q", [], [".####","#...#","#...#","#...#","#...#",".####"], ["....#","....#","....#"])
low("r", [], ["#.##","##..","#...","#...","#...","#..."])
low("s", [], [".####","#....",".###.","....#","....#","####."])
low("t", [".#..",".#.."], ["####",".#..",".#..",".#..",".#..","..##"])
low("u", [], ["#...#"] * 5 + [".####"])
low("v", [], ["#...#","#...#","#...#",".#.#.",".#.#.","..#.."])
low("w", [], ["#.....#","#.....#","#..#..#","#..#..#","#.#.#.#",".#...#."])
low("x", [], ["#...#",".#.#.","..#..","..#..",".#.#.","#...#"])
low("y", [], ["#...#"] * 5 + [".####"], ["....#","#...#",".###."])
low("z", [], ["#####","...#.","..#..",".#...","#....","#####"])

D = {"0": [".###.","#...#","#..##","#.#.#","#.#.#","##..#","#...#",".###."],
     "1": [".#.","##.",".#.",".#.",".#.",".#.",".#.","###"],
     "2": [".###.","#...#","....#","...#.","..#..",".#...","#....","#####"],
     "3": [".###.","#...#","....#","..##.","....#","....#","#...#",".###."],
     "4": ["...#.","..##.",".#.#.","#..#.","#####","...#.","...#.","...#."],
     "5": ["#####","#....","#....","####.","....#","....#","#...#",".###."],
     "6": [".###.","#....","#....","####.","#...#","#...#","#...#",".###."],
     "7": ["#####","....#","...#.","..#..","..#..",".#...",".#...",".#..."],
     "8": [".###.","#...#","#...#",".###.","#...#","#...#","#...#",".###."],
     "9": [".###.","#...#","#...#","#...#",".####","....#","....#",".###."]}
for k, v in D.items(): cap(k, v)

def p(ch, top, rows): G[ch] = (rows, top)
p(".", 11, ["#"]); p(",", 11, [".#", "#."]); p(":", 6, ["#", ".", ".", ".", ".", "#"])
p(";", 6, [".#", "..", "..", "..", "..", ".#", "#."]); p("!", 4, ["#"] * 6 + [".", "#"])
p("?", 4, [".###.","#...#","....#","...#.","..#..","..#..",".....","..#.."])
p("-", 8, ["####"]); p("–", 8, ["#####"]); p("—", 8, ["########"]); p("_", 13, ["#####"])
p("+", 6, ["..#..","..#..","#####","..#..","..#.."]); p("=", 7, ["#####", ".....", "#####"])
p("/", 4, ["...#","...#","..#.","..#.",".#..",".#..","#...","#..."])
p("\\", 4, ["#...","#...",".#..",".#..","..#.","..#.","...#","...#"])
p("(", 4, ["..#",".#.","#..","#..","#..","#..",".#.","..#"]); p(")", 4, ["#..",".#.","..#","..#","..#","..#",".#.","#.."])
p("[", 4, ["##","#.","#.","#.","#.","#.","#.","##"]); p("]", 4, ["##",".#",".#",".#",".#",".#",".#","##"])
p("{", 4, ["..##",".#..",".#..","#...",".#..",".#..",".#..","..##"]); p("}", 4, ["##..","..#.","..#.","...#","..#.","..#.","..#.","##.."])
p('"', 4, ["#.#", "#.#"]); p("'", 4, ["#", "#"]); p("`", 4, ["#.", ".#"])
p("#", 5, [".#.#.","#####",".#.#.",".#.#.","#####",".#.#."])
p("%", 4, ["##..#","##..#","...#.","..#..",".#...","#..##","#..##"])
p("&", 4, [".##..","#..#.","#..#.",".##..","#.#.#","#..#.","#..#.",".##.#"])
p("*", 5, ["#.#.#",".###.","#####",".###.","#.#.#"])
p("<", 5, ["...#","..#.",".#..","#...",".#..","..#.","...#"]); p(">", 5, ["#...",".#..","..#.","...#","..#.",".#..","#..."])
p("@", 4, [".#####.","#.....#","#..##.#","#.#.#.#","#.#.#.#","#..###.","#......",".#####."])
p("·", 8, ["#"]); p("…", 11, ["#.#.#"]); p("^", 4, ["..#..", ".#.#."]); p("~", 7, [".#..#", "#.##.", ]);
G["~"] = ([".##.#", "#..#."], 7)
p("|", 4, ["#"] * 10); p("$", 3, ["..#..",".####","#.#..",".###.","..#.#","..#.#","####.","..#.."])
p("°", 4, [".#.", "#.#", ".#."]); p("×", 6, ["#...#",".#.#.","..#..",".#.#.","#...#"])
p("“", 4, ["#.#", "#.#"]); p("”", 4, ["#.#", "#.#"]); p("‘", 4, ["#", "#"]); p("’", 4, ["#", "#"])
p("•", 7, [".##.", "####", "####", ".##."]); p("€", 4, ["..###",".#...","####.",".#...","####.",".#...",".#...","..###"])

# ---------- Dau tieng Viet ----------
M = {"acute": [".#", "#."], "grave": ["#.", ".#"], "hook3": ["##.", "..#", ".#."], "hook2": ["##", ".#"],
     "tilde": [".#..#", "#.##."], "circ": [".#.", "#.#"], "breve": ["#.#", ".#."], "dot": ["#"]}
TONES = {"́": "acute", "̀": "grave", "̉": "hook", "̃": "tilde", "̣": "dot"}

def grid_of(ch):
    rows, top = G[ch]; w = max(len(r) for r in rows)
    px = set()
    for i, r in enumerate(rows):
        for x, c in enumerate(r):
            if c == "#": px.add((x, top + i))
    return px, w

MARKS = {}
def stamp(px, mark, x0, y0, key=None):
    for i, r in enumerate(M[mark]):
        for x, c in enumerate(r):
            if c == "#":
                px.add((x0 + x, y0 + i))
                if key is not None: MARKS.setdefault(key, set()).add((x0 + x, y0 + i))

def center_x(body_w, mark):
    mw = len(M[mark][0]); return (body_w - mw + 1) // 2

def build_vn(ch):
    dec = unicodedata.normalize("NFD", ch)
    base, marks = dec[0], dec[1:]
    upper = base.isupper()
    tone = next((TONES[m] for m in marks if m in TONES), None)
    shape = None
    if "̂" in marks: shape = "circ"
    if "̆" in marks: shape = "breve"
    horn = "̛" in marks
    bkey = "ı" if base == "i" and (tone and tone != "dot") else base
    px, w = grid_of(bkey); body_w = w
    if horn:
        top = 4 if upper else 6
        px |= {(w, top - 1), (w, top)}; w += 1
    if base in "dD" and "̵" in dec or ch in "Đđ":
        pass
    top_body = 4 if upper else 6
    if shape:
        sy = top_body - 2 if upper else top_body - 3
        stamp(px, shape, center_x(body_w, shape), sy, ch)
    if tone and tone != "dot":
        if shape:
            m = "hook2" if tone == "hook" else tone
            ty = (sy - 2)
        else:
            m = "hook3" if tone == "hook" else tone
            ty = (top_body - 3 if upper else top_body - 3) if m != "hook3" else (top_body - 4 if upper else top_body - 4)
            if upper and m != "hook3": ty = 1
            if upper and m == "hook3": ty = 0
            if not upper and m != "hook3": ty = 3
            if not upper and m == "hook3": ty = 2
        stamp(px, m, center_x(body_w, m), ty, ch)
    if tone == "dot":
        lowest = max(y for _, y in px if True)
        stamp(px, "dot", (body_w - 1) // 2, max(13, lowest + 2) if base in "yY" else 13, ch)
    return px, w

VN_BASE = "aăâeêioôơuưyAĂÂEÊIOÔƠUƯY"
vn_chars = []
for b in VN_BASE:
    for t in ["", "́", "̀", "̉", "̃", "̣"]:
        vn_chars.append(unicodedata.normalize("NFC", b + t))
vn_chars += ["đ", "Đ"]

GLYPH = {}
for ch in G:
    if ch == "ı": continue
    GLYPH[ch] = grid_of(ch)
for ch in vn_chars:
    if ch in GLYPH: continue
    if ch == "Đ":
        px, w = grid_of("D"); px = {(x + 1, y) for x, y in px}; px |= {(0, 7), (1, 7), (2, 7)}; GLYPH[ch] = (px, w + 1)
    elif ch == "đ":
        px, w = grid_of("d"); px |= {(3, 5), (5, 5)}; GLYPH[ch] = (px, w + 1)
    else:
        GLYPH[ch] = build_vn(ch)
GLYPH[" "] = (set(), 3)

def bold(px, w, ch=None):
    mk = MARKS.get(ch, set()); body = px - mk
    return body | {(x + 1, y) for x, y in body} | {(x + (1 if len(mk) > 1 else 0), y) for x, y in mk}, w + 1

def save_variant(name, glyphs):
    # ---- BMFont ----
    chars = sorted(glyphs, key=ord)
    cols = 32; cw = 10
    rows_n = (len(chars) + cols - 1) // cols
    atlas = Image.new("RGBA", (cols * cw, rows_n * CELL_H), (0, 0, 0, 0))
    lines = []
    for i, ch in enumerate(chars):
        px, w = glyphs[ch]; ox, oy = (i % cols) * cw, (i // cols) * CELL_H
        for x, y in px:
            if 0 <= y < CELL_H: atlas.putpixel((ox + x, oy + y), (255, 255, 255, 255))
        lines.append(f"char id={ord(ch)} x={ox} y={oy} width={cw if w>cw else w} height={CELL_H} xoffset=0 yoffset=0 xadvance={w + 1} page=0 chnl=15")
    atlas.save(f"{OUT}/{name}.png")
    with open(f"{OUT}/{name}.fnt", "w", encoding="utf-8") as fh:
        fh.write(f'info face="{name}" size=16 bold={1 if "Bold" in name else 0} italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=0,0\n')
        fh.write(f"common lineHeight=16 base={BASE} scaleW={atlas.width} scaleH={atlas.height} pages=1 packed=0\n")
        fh.write(f'page id=0 file="{name}.png"\nchars count={len(chars)}\n' + "\n".join(lines) + "\n")
    # ---- TTF ----
    from fontTools.fontBuilder import FontBuilder
    from fontTools.pens.ttGlyphPen import TTGlyphPen
    U = 64
    order = [".notdef"] + [f"uni{ord(c):04X}" for c in chars]
    fb = FontBuilder(1024, isTTF=True); fb.setupGlyphOrder(order)
    fb.setupCharacterMap({ord(c): f"uni{ord(c):04X}" for c in chars})
    glyf, metrics = {}, {}
    pen = TTGlyphPen(None); glyf[".notdef"] = pen.glyph(); metrics[".notdef"] = (6 * U, 0)
    for c in chars:
        px, w = glyphs[c]; pen = TTGlyphPen(None)
        for y in sorted({y for _, y in px}):
            xs = sorted(x for x, yy in px if yy == y); i = 0
            while i < len(xs):
                j = i
                while j + 1 < len(xs) and xs[j + 1] == xs[j] + 1: j += 1
                x0, x1 = xs[i] * U, (xs[j] + 1) * U; y1, y0 = (BASE - y) * U, (BASE - y - 1) * U
                pen.moveTo((x0, y0)); pen.lineTo((x0, y1)); pen.lineTo((x1, y1)); pen.lineTo((x1, y0)); pen.closePath()
                i = j + 1
        glyf[f"uni{ord(c):04X}"] = pen.glyph(); metrics[f"uni{ord(c):04X}"] = ((w + 1) * U, min([x for x, _ in px], default=0) * U)
    fb.setupGlyf(glyf); fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=BASE * U, descent=-(CELL_H - BASE) * U)
    fam = "Uiters Pixel"; style = "Bold" if "Bold" in name else "Regular"
    fb.setupNameTable({"familyName": fam, "styleName": style, "copyright": "Uiters project"})
    fb.setupOS2(sTypoAscender=BASE * U, sTypoDescender=-(CELL_H - BASE) * U, sTypoLineGap=0,
                usWinAscent=BASE * U, usWinDescent=(CELL_H - BASE) * U, usWeightClass=700 if style == "Bold" else 400,
                fsSelection=0x20 if style == "Bold" else 0x40)
    fb.setupPost(); fb.save(f"{OUT}/{name}.ttf")

reg = dict(GLYPH)
bld = {c: bold(*v, ch=c) if c != " " else (set(), 4) for c, v in GLYPH.items()}
save_variant("UitersPixel-Regular", reg)
save_variant("UitersPixel-Bold", bld)
missing = [c for c in vn_chars if c not in GLYPH]
print("glyphs", len(GLYPH), "vn", len(vn_chars), "missing", missing)
