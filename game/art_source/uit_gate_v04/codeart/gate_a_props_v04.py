"""Code-drawn pixel drafts for UIT gate A (v04): pillar, picket fence, guard booth, stone sign.

Dimensions come from the 1x Blender render of uit_gate_v04.blend (11 px/m, 3/4 view):
booth 31x57, sign 77x34, pillar 7x22, fence 14 px tall, post spacing 53 px.
Run: python gate_a_props_v04.py  -> ../export_draft/*.png and ../review/gate_a_full_v04_{1x,4x}.png
"""
from pathlib import Path
from PIL import Image
import retractable_gate_v04 as rg

C, px = rg.C, rg.px
HERE = Path(__file__).resolve().parent
OUT, REV = HERE.parent / "export_draft", HERE.parent / "review"
C.update({k: (int(v[0:2], 16), int(v[2:4], 16), int(v[4:6], 16), 255) for k, v in dict(
    sand="dfbf8a", sand_d="c49a6c", brown="987051", navy="35566b", blue_l="558999").items()})

def rect(im, x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1): px(im, x, y, c)

def fence(width: int) -> Image.Image:
    """White picket fence on a stone base, 14 px tall, tileable every 2 px."""
    im = Image.new("RGBA", (width, 14), (0, 0, 0, 0))
    for x in range(width):
        if x % 2 == 0:
            px(im, x, 0, "g3"); rect(im, x, 1, x, 7, "g4")      # picket with soft tip
        px(im, x, 2, "g4"); px(im, x, 6, "g4")                  # rails
        px(im, x, 8, "g3"); px(im, x, 9, "g3")                  # base top face
        rect(im, x, 10, x, 12, "g2"); px(im, x, 13, "ink2")     # base front
        if (x * 3) % 7 == 0: px(im, x, 11, "g1")                # stone joints
        if (x * 5) % 9 == 0: px(im, x, 12 if x % 2 else 10, "g1")
        if x % 2 == 1: px(im, x, 7, "g1")                       # shade between pickets
    return im

def booth() -> Image.Image:
    """Guard booth 31x56: hip roof seen from above, blue glazed cabin, plinth."""
    W, im = 31, Image.new("RGBA", (31, 56), (0, 0, 0, 0))
    # hip roof seen from above: each pixel takes the slope whose edge it is closest to
    ax, ay, RB = 15, 11, 26
    for y in range(0, RB + 1):
        for x in range(W):
            u = (x - ax) / ax
            v = (y - ay) / (ay if y < ay else RB - ay)
            if abs(v) >= abs(u):
                c = "g4" if v < 0 else "g3"          # back lit, front mid
            else:
                c = "g3" if u < 0 else "g2"          # left mid, right shaded
            px(im, x, y, c)
    for t in range(0, 16):                            # crisp hip ridge ribs
        f = t / 15
        for (cx, cy), c in (((0, 0), "g4"), ((W - 1, 0), "g2"), ((0, RB), "g2"), ((W - 1, RB), "g1")):
            px(im, round(ax + (cx - ax) * f), round(ay + (cy - ay) * f), c)
    for x in range(W): px(im, x, 0, "ink"); px(im, x, 26, "ink"); px(im, x, 27, "g2"); px(im, x, 28, "ink")
    for y in range(0, 29): px(im, 0, y, "ink"); px(im, W - 1, y, "ink")
    px(im, ax, ay, "g4")
    # cabin 23 px wide, 23 px tall
    x0, x1, y0, y1 = 4, 26, 29, 51
    rect(im, x0, y0, x1, y1, "navy")
    rect(im, x0, y0, x1, y0 + 1, "ink2")                         # under-eave cast shadow across cabin top
    rect(im, x0 + 2, y0 + 2, x1 - 2, y0 + 10, "glass")           # big front window (under overhang shadow)
    rect(im, x0 + 2, y0 + 2, x1 - 2, y0 + 2, "blue_l")           # window header tint
    rect(im, x0 + 2, y0 + 7, x1 - 2, y0 + 10, "blue_l")
    px(im, x0 + 4, y0 + 4, "g4"); px(im, x0 + 5, y0 + 5, "g4"); px(im, x0 + 11, y0 + 4, "g4")
    for x in (x0 + 8, x0 + 14): rect(im, x, y0 + 2, x, y0 + 10, "g4")   # mullions
    rect(im, x0 + 2, y0 + 11, x1 - 2, y0 + 11, "g4")             # sill
    rect(im, x0 + 2, y0 + 12, x1 - 2, y0 + 12, "ink2")           # sill cast shadow
    rect(im, x0 + 3, y0 + 14, x0 + 9, y0 + 17, "g4")             # notice board
    rect(im, x0 + 4, y0 + 15, x0 + 8, y0 + 15, "navy")
    for y in range(y0, y1 + 1): px(im, x0 - 1, y, "ink"); px(im, x1 + 1, y, "ink"); px(im, x1, y, "ink2")
    rect(im, 2, 52, 28, 53, "g3"); rect(im, 2, 54, 28, 54, "g1"); rect(im, 2, 55, 28, 55, "ink")
    return im

FONT = {  # 3x5 caps
    "C": "111100100100111", "O": "111101101101111", "N": "101111111111101", "G": "111100101101111",
    "H": "101101111101101", "E": "111100110100111", "T": "111010010010010", "I": "111010010010111",
    "R": "110101110101101", "U": "101101101101111", "D": "110101101101110", "A": "010101111101101",
}
MARK = {"Ô": ("O", [(1, -1)]), "Ờ": ("O", [(0, -1), (3, 0)]), "Ư": ("U", [(3, 0)]), "Đ": ("D", []),
        "Ạ": ("A", [(1, 5)]), "Ọ": ("O", [(1, 5)]), "Ệ": ("E", [(1, -1), (1, 5)])}

def text(im, s, x, y, c):
    for ch in s:
        if ch == " ": x += 2; continue
        base, marks = MARK.get(ch, (ch, []))
        g = FONT[base]
        for i, b in enumerate(g):
            if b == "1": px(im, x + i % 3, y + i // 3, c)
        for mx, my in marks: px(im, x + mx, y + my, c)
        if ch == "Đ": px(im, x - 1, y + 2, c)
        x += 4
    return x

def text_w(s): return sum(2 if ch == " " else 4 for ch in s) - 1

def sign() -> Image.Image:
    """Stone sign 77x34: lit top face, sand plate with blue lettering, stone plinth."""
    W, im = 77, Image.new("RGBA", (77, 34), (0, 0, 0, 0))
    rect(im, 1, 0, W - 2, 3, "g4"); rect(im, 1, 3, W - 2, 3, "sand")      # top face
    rect(im, 1, 4, W - 2, 24, "sand")
    for y in range(0, 25): px(im, 0, y, "ink"); px(im, W - 1, y, "ink"); px(im, W - 2, y, "sand_d")
    for x in range(W): px(im, x, 0, "ink")
    for x in range(4, W - 4, 2): px(im, x, 6, "navy")                        # tiny line 1 (illegible on purpose)
    l2, l3 = "TRƯỜNG ĐẠI HỌC", "CÔNG NGHỆ THÔNG TIN"
    text(im, l2, (W - text_w(l2)) // 2, 9, "navy")
    text(im, l3, (W - text_w(l3)) // 2, 16, "navy")
    for x in range(8, W - 8, 3): px(im, x, 22, "brown")                      # address line texture
    rect(im, 0, 25, W - 1, 26, "ink2"); rect(im, 0, 27, W - 1, 27, "ink")     # granite cap
    rect(im, 1, 28, W - 2, 32, "g2"); rect(im, 0, 33, W - 1, 33, "ink")
    for x in range(1, W - 1):                                                # rubble stone
        if (x * 7) % 11 < 2: px(im, x, 29 + (x % 3), "g1")
        if x % 6 == 0: px(im, x, 30, "g3")
    px(im, 0, 28, "ink"); px(im, W - 1, 28, "ink")
    for y in range(28, 33): px(im, 0, y, "ink"); px(im, W - 1, y, "ink")
    return im

def main():
    OUT.mkdir(exist_ok=True); REV.mkdir(exist_ok=True)
    import json, sign_v04                     # default sign = 'current' variant (silver letters, Linh Xuân)
    cfg = json.loads((HERE / "sign_text_v04.json").read_text(encoding="utf-8"))["variants"]
    P, F, BO, S = rg.pillar(), fence(53 - 7), booth(), sign_v04.world("current", cfg["current"])
    for name, im in (("pillar", P), ("fence_panel", fence(16)), ("guard_booth", BO), ("stone_sign", S)):
        im.save(OUT / f"uit_gate_{name}_v04.png")
    BO.save(HERE.parents[2] / "assets/campus/uit_gate/uit_gate_guard_booth_v04.png")
    L, R = rg.gate_leaf(11, "left"), rg.gate_leaf(11, "right")
    # layout (px from gate centre, 11 px/m) taken from the Blender layout
    m = lambda metres: round(metres * 11)
    W, Hh, B = 460, 90, 64            # canvas, ground line of gate/fence
    Xc = 210
    pv = Image.new("RGBA", (W, Hh), C["grass"])
    rect(pv, 0, B + 1, W - 1, B + 3, "g3"); rect(pv, 0, B + 4, W - 1, Hh - 1, "g1")
    rect(pv, 0, B + 4, W - 1, B + 4, "g2")
    def put(im, cx_or_left, bottom, left=False):
        x = cx_or_left if left else cx_or_left - im.width // 2
        pv.alpha_composite(im, (x, bottom - im.height + 1))
    pil = [-16.5, -11.7, -6.9, 6.9, 21.7]
    for a, b in ((-16.5, -11.7), (-11.7, -6.9), (17.2, 21.7)):
        put(fence(m(b) - m(a) - 7 + 1), Xc + m(a) + 4, B, left=True)
    put(L, Xc - L.width, B, left=True); put(R, Xc, B, left=True)
    put(BO, Xc + m(8.55), B - 5)
    put(S, Xc + m(10.1), B + 1, left=True)
    for p in pil: put(P, Xc + m(p), B + 1)
    put(rg.mannequin(), Xc + m(-3), B + 14)
    # review sheet: the scene as approved, then the sign close-up at 1x so all five lines can be read
    CU = sign_v04.closeup("current", cfg["current"])
    gap = 8
    sheet = Image.new("RGBA", (W, Hh + CU.height + gap * 2), C["ink"])
    sheet.alpha_composite(pv, (0, 0))
    sheet.alpha_composite(CU, ((W - CU.width) // 2, Hh + gap))
    sheet.save(REV / "gate_a_full_v04_1x.png")
    sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST).save(REV / "gate_a_full_v04_4x.png")
    print("sizes", {"pillar": P.size, "booth": BO.size, "sign": S.size, "leaf": L.size, "closeup": CU.size})

if __name__ == "__main__":
    main()
