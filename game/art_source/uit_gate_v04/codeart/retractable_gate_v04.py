"""Code-drawn pixel draft for the UIT gate A retractable gate (v04).

Run: python retractable_gate_v04.py   (writes ../export_draft/ and ../review/)
Scale: plan 11 px/m (0.55 m upright pitch -> 6 px), uprights 1.5 m -> 17 px.
Palette: upl_core_v1 only. Front-facing 3/4 art, light from upper-left.
"""
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "export_draft"; REV = HERE.parent / "review"
C = {k: (int(v[0:2], 16), int(v[2:4], 16), int(v[4:6], 16), 255) for k, v in dict(
    ink="222034", ink2="3f3f55", g1="696a6a", g2="9b9c91", g3="c7c7b3", g4="eee5cf",
    grass="527a49", grass_d="365b3d", y="e5ac69", y_d="c49a6c", red="c46c56", red_d="914b4b",
    teal="558999", glass="8bbbc1", skin="d7a17d", shirt="35566b").items()}

PITCH, H = 6, 20          # bay width, canvas height (cap row 0, wheels row 19)

def px(im, x, y, c):
    if 0 <= x < im.width and 0 <= y < im.height: im.putpixel((x, y), C[c])

def leaf(bays: int) -> Image.Image:
    """Lattice only, fixed end on the left. Width = bays*PITCH + 1."""
    w = bays * PITCH + 1
    im = Image.new("RGBA", (w, H), (0, 0, 0, 0))
    # bottom rail + mid rail
    for x in range(w):
        px(im, x, 17, "g3"); px(im, x, 9, "g2")
    # scissor lattice: continuous 45-degree bars (period 2 bays) with 1 px drop shade
    for y in range(2, 17):
        for x in range(w):
            if (x + y) % (2 * PITCH) == 0 or (x - y) % (2 * PITCH) == 0:
                px(im, x, y, "g3")
                if y + 1 < 17 and im.getpixel((x, y + 1))[3] == 0: px(im, x, y + 1, "g1")
    # uprights with cap, reflector, wheel
    for b in range(bays + 1):
        x = b * PITCH
        for y in range(1, 18): px(im, x, y, "g4")
        px(im, x - 1, 1, "g3"); px(im, x + 1, 1, "g2")          # cap bar
        px(im, x, 0, "g4")
        px(im, x, 3, "y")                                        # amber reflector
        px(im, x, 18, "ink2"); px(im, x, 19, "ink")              # wheel
    return im

def head(flip=False) -> Image.Image:
    """Motor head unit 6x21 (one row taller than the lattice)."""
    im = Image.new("RGBA", (6, 21), (0, 0, 0, 0))
    for y in range(1, 19):
        for x in range(6):
            edge = x in (0, 5) or y in (1, 18)
            px(im, x, y, "ink" if edge else ("g3" if x == 4 else "g4"))
    for x in range(6): px(im, x, 0, "ink"); px(im, x, 1, "g2")
    px(im, 0, 0, "ink")
    for y in range(3, 7):                       # display
        for x in range(1, 5): px(im, x, y, "ink")
    px(im, 2, 4, "teal"); px(im, 3, 4, "glass"); px(im, 2, 5, "teal")
    for y in range(10, 13):                     # red brand band
        for x in range(1, 5): px(im, x, y, "red" if y < 12 else "red_d")
    px(im, 1, 19, "ink2"); px(im, 2, 19, "ink2"); px(im, 3, 19, "ink2"); px(im, 4, 19, "ink2")
    px(im, 1, 20, "ink"); px(im, 4, 20, "ink")
    return im.transpose(Image.FLIP_LEFT_RIGHT) if flip else im

def gate_leaf(bays: int, side: str) -> Image.Image:
    """side='left': fixed end left, head unit right (meets centre)."""
    lat, hd = leaf(bays), head()
    im = Image.new("RGBA", (lat.width + hd.width - 1, 21), (0, 0, 0, 0))
    im.alpha_composite(lat, (0, 1)); im.alpha_composite(hd, (lat.width - 1, 0))
    return im if side == "left" else im.transpose(Image.FLIP_LEFT_RIGHT)

def pillar() -> Image.Image:
    im = Image.new("RGBA", (7, 24), (0, 0, 0, 0))
    for y in range(7, 24):
        for x in range(7):
            px(im, x, y, "ink" if x in (0, 6) or y == 23 else ("y_d" if x >= 4 else "y"))
    for x in range(7): px(im, x, 7, "ink"); px(im, x, 6, "g4"); px(im, x, 5, "ink")
    for y, (a, b) in enumerate(((3, 3), (2, 4), (1, 5)), start=2):
        for x in range(a, b + 1): px(im, x, y, "y" if x <= 3 else "y_d")
        px(im, a - 1, y, "ink"); px(im, b + 1, y, "ink")
    px(im, 3, 1, "ink")
    return im

def mannequin() -> Image.Image:
    im = Image.new("RGBA", (16, 24), (0, 0, 0, 0))
    for y in range(2, 10):
        for x in range(4, 12): px(im, x, y, "ink" if x in (4, 11) or y in (2, 9) else "skin")
    for y in range(10, 18):
        for x in range(4, 12): px(im, x, y, "ink" if x in (4, 11) else "shirt")
    for y in range(18, 24):
        for x in (5, 6, 9, 10): px(im, x, y, "ink2")
    return im

def main():
    OUT.mkdir(exist_ok=True); REV.mkdir(exist_ok=True)
    bays = 11                                    # ~6.6 m leaf: 11 bays x 6 px + head = 72 px
    L, R = gate_leaf(bays, "left"), gate_leaf(bays, "right")
    L.save(OUT / "uit_gate_retractable_leaf_left_v04.png")
    R.save(OUT / "uit_gate_retractable_leaf_right_v04.png")
    # the game opening is 184 px between pillars, wider than the 11 px/m scene: 15 bays -> 96 px per closed leaf
    for side in ("left", "right"):
        gate_leaf(15, side).save(OUT / f"uit_gate_retractable_leaf_{side}_closed_v04.png")
    head().save(OUT / "uit_gate_retractable_head_v04.png")
    leaf(1).save(OUT / "uit_gate_retractable_bay_v04.png")
    # preview: grass, curb, road + pillars + leaves + mannequin
    W = 7 + L.width + R.width + 7 + 40
    pv = Image.new("RGBA", (W, 48), C["grass"])
    for x in range(W):
        for y in range(30, 33): px(pv, x, y, "g3" if y == 30 else "g2")
        for y in range(33, 48): px(pv, x, y, "g1")
    base = 31
    pv.alpha_composite(pillar(), (0, base - 23))
    pv.alpha_composite(L, (7, base - 20))
    pv.alpha_composite(R, (7 + L.width, base - 20))
    pv.alpha_composite(pillar(), (7 + L.width + R.width, base - 23))
    pv.alpha_composite(mannequin(), (7 + L.width + R.width + 14, base + 6 - 24))
    pv.save(REV / "gate_a_retractable_v04_1x.png")
    pv.resize((pv.width * 6, pv.height * 6), Image.NEAREST).save(REV / "gate_a_retractable_v04_6x.png")
    print("leaf", L.size, "preview", pv.size)

if __name__ == "__main__":
    main()
