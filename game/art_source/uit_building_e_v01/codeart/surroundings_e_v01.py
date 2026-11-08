"""Surroundings of Tòa E (v01): the entrance stair with blue side walls, clipped round topiaries, palms, the UIT letter
sculpture, a paved path and apron, plus a layout of reused campus props.

What the owner asked for (2026-11-08), all seen in the local UIT 360 views 'Lối vào tòa E' / 'Sân giữa tòa nhà A - E':
stair + blue rails, round topiaries either side of the stair, palms in front of the glass, the big UIT letters on the
lawn. The flagpole comes from the real photo on the UIT site. Stair size and position come from the model; every
other position is an estimate (verified = false).
Run after building_e_v01.py:  python surroundings_e_v01.py
"""
import json, math, sys
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parent
SRC = HERE.parent
sys.path.insert(0, str(SRC.parent / "_building_kit" / "codeart"))
from building_kit.upl_pixel import P, ROOT, canvas, outline, save, hash01, from_rgba   # noqa: E402
from building_kit.projection import ZBuffer                                            # noqa: E402
from building_kit.ramps import paint                                                   # noqa: E402
from building_kit.helpers import tones                                                 # noqa: E402
from building_kit.stairs import flight                                                 # noqa: E402
from building_kit.facade import LIGHT                                                  # noqa: E402
from PIL import Image                                                                  # noqa: E402
import building_e_v01 as E                                                             # noqa: E402

OUT = SRC / "export_draft"
PIV = E.PIVOT
EU, NV = E.EU, E.NV
STAIR_W = 24.0
STAIR_N = 10


def stair():
    """Straight stair (10 steps, 32 px rise) with blue side walls: own z-buffer, cropped. Returns (arr, top-left)."""
    top, foot = E.STAIR_TOP, E.STAIR_FOOT
    pts = np.array([top + EU * 20, top - EU * 20, foot + EU * 20, foot - EU * 20])
    x0, y0 = math.floor(pts[:, 0].min()) - 4, math.floor(pts[:, 1].min()) - 50
    zb = ZBuffer(math.ceil(pts[:, 0].max()) - x0 + 4, math.ceil(pts[:, 1].max()) - y0 + 4, x0, y0)
    flight(zb, tuple(foot), tuple(top), STAIR_W, E.PODIUM, STAIR_N, {}, rail_h=8.0, wall_w=2.0)
    out = np.zeros(zb.sid.shape, np.uint8)
    z = zb.wz
    tone = tones(zb.field("nx", 0.0), zb.field("ny", 0.0))
    tr = zb.kind_mask("tread")
    out[tr] = P["n2"]
    # nosing: the front-most pixel row of each tread (pixel below belongs to a riser)
    ris = zb.kind_mask("riser")
    nose = tr & np.roll(ris, -1, axis=0)
    out[nose] = P["n3"]
    paint(out, ris, "e_stone_dark", tone)
    paint(out, ris & np.roll(tr, 1, axis=0), "e_stone", tone)          # lit top row of each riser
    w = zb.kind_mask("stair_wall")
    paint(out, w, "e_rail", tone)
    paint(out, w & (z < 2), "e_glass_lo", tone)
    rail = zb.kind_mask("stair_rail")
    out[rail] = P["cool3"]
    part = zb.field("side", 0).astype(int)
    e = zb.depth_edges(3.0, group=part)
    out[e & w] = P["cool1"]
    full = outline(out)
    ys, xs = np.nonzero(full)
    a = full[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    return a, (zb.x0 + xs.min(), zb.y0 + ys.min())


def topiary(w=22, h=27, seed=21):
    """Bell-shaped clipped bush, light from the upper left, leafy speckle."""
    a = canvas(w, h)
    cx, ry = (w - 1) / 2, h - 3
    for y in range(1, h - 1):
        t = y / (h - 2)
        half = (w / 2 - 1) * (math.sqrt(max(0.0, 1 - (1 - t) ** 2)) * 0.88 + 0.12 * t)
        for x in range(w):
            dx = (x - cx) / max(half, 1e-6)
            if abs(dx) > 1:
                continue
            ny_ = (t - 0.62) * 1.6
            lit = (dx * LIGHT[0] + ny_ * LIGHT[1]) / 1.2       # LIGHT points towards the light
            n = hash01(x, y, seed)
            v = lit + (n - 0.5) * 0.5
            c = "veg4" if v > 0.45 else "veg3" if v > 0.0 else "veg2" if v > -0.45 else "veg1"
            a[y, x] = P[c]
    a[h - 2, :] = np.where(a[h - 2, :] > 0, P["veg1"], 0)
    return outline(a)


def palm(w=32, h=64, seed=31, lean=0.0):
    """Slim palm: ringed trunk, drooping fronds (veg ramp), dark under-fronds."""
    a = canvas(w, h)
    cx, top = w // 2, 20
    for y in range(top, h - 1):
        t = (y - top) / (h - 1 - top)
        x = int(round(cx + lean * 2.0 * (1 - t) ** 2))
        a[y, x] = P["earth2"]; a[y, x - 1] = P["earth3"]
        if y % 3 == 0:
            a[y, x] = P["earth1"]
    fronds = [(-165, 15), (-135, 15), (-105, 13), (-75, 13), (-45, 15), (-15, 15), (15, 13), (165, 13), (50, 10),
              (130, 10), (-90, 10)]
    for i, (ang, L) in enumerate(fronds):
        ca, sa = math.cos(math.radians(ang)), math.sin(math.radians(ang))
        for k in range(L * 3):
            t = k / (L * 3)
            x = cx + lean * 2 + ca * L * t
            y = top + sa * L * t * 0.6 + 9 * t * t
            for side in (-1, 0, 1):
                xx, yy = int(round(x + side * -sa * (1 - t) * 1.6)), int(round(y + side * ca * (1 - t) * 1.6))
                if 0 <= xx < w and 0 <= yy < h:
                    lower = sa > 0.2 or side == 1
                    c = "veg1" if lower and hash01(xx, yy, seed) < 0.5 else "veg2" if lower else \
                        ("veg4" if hash01(xx, yy, seed + 1) < 0.3 and sa < -0.3 else "veg3")
                    a[yy, xx] = P[c]
    a[top - 1:top + 2, cx + 1:cx + 4] = P["earth1"]
    return outline(a)


def flagpole(h=62):
    """Flagpole with the national flag (real photo: in front of the Tòa E lobby among the palms): thin silver pole
    with a ball cap, red flag with a yellow star flying to the right, small concrete base."""
    w = 13
    a = canvas(w, h)
    px_ = 2
    a[2:h - 3, px_] = P["n3"]
    a[2:h - 3, px_ + 1] = P["n2"]
    a[1, px_:px_ + 2] = P["n4"]
    a[h - 3:h - 1, px_ - 1:px_ + 3] = P["n2"]
    a[h - 2, px_ - 1:px_ + 3] = P["n1"]
    fx0, fy0, fw, fh = px_ + 2, 3, 9, 6                              # flag 9 x 6
    for x in range(fw):
        sag = 1 if x >= fw - 3 else 0                                # a little droop at the fly end
        a[fy0 + sag:fy0 + fh + sag, fx0 + x] = P["warm2"]
        a[fy0 + fh - 1 + sag, fx0 + x] = P["warm1"]
    cx, cy = fx0 + 4, fy0 + 2                                       # 5-px star
    for dx, dy in ((0, 0), (-1, 0), (1, 0), (0, -1), (0, 1)):
        a[cy + dy, cx + dx] = P["warm3"]
    a[cy + 1, cx - 1] = a[cy + 1, cx + 1] = P["warm3"]
    a[cy + 1, cx] = P["warm2"]
    return outline(a)


GLYPH = {  # 10 x 20 bold letters for the sculpture
    "U": ["###....###"] * 15 + ["###....###", ".###..###.", ".########.", "..######..", "...####..."],
    "I": ["...####..."] * 20,
    "T": ["##########"] * 4 + ["...####..."] * 16,
}


def letters_uit(depth=3):
    """Free-standing UIT letters (dark blue steel, 360 'Lối vào tòa E' right view), extruded backwards in 3/4."""
    gw, gh, sp = 10, 20, 3
    W = 3 * gw + 2 * sp + 2
    a = canvas(W + 2, gh + depth + 5)
    for i, ch in enumerate("UIT"):
        x0 = 1 + i * (gw + sp)
        m = np.array([[c == "#" for c in row] for row in GLYPH[ch]])
        for d in range(depth, 0, -1):                     # top faces (plan depth seen from above)
            ys, xs = np.nonzero(m)
            a[1 + ys + depth - d, x0 + xs] = P["cool2"] if d < depth else P["cool3"]
        ys, xs = np.nonzero(m)
        a[1 + ys + depth, x0 + xs] = P["cool1"]
        edge = m & ~np.roll(m, 1, axis=1)                 # lit left edges of the front face
        ys, xs = np.nonzero(edge)
        a[1 + ys + depth, x0 + xs] = P["cool2"]
    base_y = 1 + gh + depth
    a[base_y:base_y + 2, 1:W + 1] = P["n2"]
    a[base_y + 2, 1:W + 1] = P["n1"]
    return outline(a)


def apron():
    """Ground decal in game px (z = 0, so screen = plan): granite path from the stair foot towards the A-E courtyard,
    a paved strip along the front of the podium, dark stone curbs (360 'Lối vào tòa E')."""
    foot = E.STAIR_FOOT
    tw = np.array(E.poly("podium"))
    vf = E._VFRONT + 2                          # slab front plane (the core stands proud of it)
    u_lo, u_hi = float((tw @ EU).min()), float((tw @ EU).max())
    corners = np.array([foot + EU * 30, foot - EU * 30, foot + NV * 95 + EU * 30, foot + NV * 95 - EU * 30,
                        tw[np.argmax(tw @ EU)] + NV * 16, tw[np.argmin(tw @ EU)] + NV * 16])
    x0, y0 = math.floor(corners[:, 0].min()) - 2, math.floor(corners[:, 1].min()) - 2
    W, H = math.ceil(corners[:, 0].max()) - x0 + 3, math.ceil(corners[:, 1].max()) - y0 + 3
    yy, xx = np.mgrid[0:H, 0:W]
    gx, gy = xx + x0 + 0.5, yy + y0 + 0.5
    u, v = gx * EU[0] + gy * EU[1], gx * NV[0] + gy * NV[1]
    uf, vfoot = float(foot @ EU), float(foot @ NV)
    path = (np.abs(u - uf) <= 16) & (v >= vfoot - 1) & (v <= vfoot + 95)
    strip = (v >= vf - 2) & (v <= vf + 12) & (u >= u_lo + 30) & (u <= u_hi - 4)
    a = np.zeros((H, W), np.uint8)
    pav = path | strip
    a[pav] = P["n3"]
    a[pav & ((np.mod(np.floor(u - uf), 8) == 0) | (np.mod(np.floor(v), 8) == 0))] = P["n2"]
    a[pav & (hash01(np.floor(gx), np.floor(gy), 5) < 0.02)] = P["n4"]
    curb = pav & ~((np.abs(u - uf) <= 14) & (v >= vfoot) & (v <= vfoot + 93) |
                   (v >= vf - 1) & (v <= vf + 10) & (u >= u_lo + 32) & (u <= u_hi - 6))
    a[curb] = P["n1"]
    return a, (x0, y0)


def main():
    sizes, layout = {}, []

    def put(name, top_left_game, ground_game, reuse=None, note="", z=0.0):
        layout.append({
            "sprite": name, "reuse": reuse,
            "top_left_pivot_px": [round(float(top_left_game[0]) - PIV[0], 1), round(float(top_left_game[1]) - PIV[1], 1)],
            "ground_pivot_px": [round(float(ground_game[0]) - PIV[0], 1), round(float(ground_game[1]) - PIV[1], 1)],
            "ground_height_px": z, "verified": False, "note": note})

    arr, tl = apron()
    sizes["uit_building_e_apron_v01"] = save(arr, OUT / "uit_building_e_apron_v01.png")
    put("uit_building_e_apron_v01", tl, tl, note="Ground decal (draw under everything). Granite path and paved strip "
        "after the 360 view; widths are game choices.")

    arr, tl = stair()
    sizes["uit_steps_e_v01"] = save(arr, OUT / "uit_steps_e_v01.png")
    put("uit_steps_e_v01", tl, tuple(E.STAIR_FOOT), note=f"Entrance stair, {STAIR_N} steps up to the lobby deck (32 px). "
        "Position/size from NewMap.glb, look (dark grey treads, blue side walls) from the 360 view. Y-sort at the foot.")

    t = topiary()
    sizes["uit_topiary_round_v01"] = save(t, OUT / "uit_topiary_round_v01.png")
    p = palm()
    sizes["uit_palm_v01"] = save(p, OUT / "uit_palm_v01.png")
    fp = flagpole()
    sizes["uit_flagpole_v01"] = save(fp, OUT / "uit_flagpole_v01.png")
    l = letters_uit()
    sizes["uit_letters_uit_v01"] = save(l, OUT / "uit_letters_uit_v01.png")

    def place(name, arr_shape, ground, note, reuse=None):
        h, w = arr_shape
        put(name, (ground[0] - w // 2, ground[1] - h + 1), ground, reuse=reuse, note=note)

    foot, top = E.STAIR_FOOT, E.STAIR_TOP
    for side in (1, -1):
        g = foot + EU * side * 28 - NV * 2
        place("uit_topiary_round_v01", t.shape, (round(g[0], 1), round(g[1], 1)),
              "Clipped round bush beside the stair foot (360: one on each side).")
    for side, d in ((1, 46), (-1, 46), (1, 76)):
        g = top + NV * 10 + EU * side * d
        place("uit_palm_v01", p.shape, (round(g[0], 1), round(g[1], 1)),
              "Palm in front of the glass (360: palms flank the entrance); count and spacing are estimates.")
    g = foot + NV * 36 + EU * 58
    place("uit_flagpole_v01", fp.shape, (round(g[0], 1), round(g[1], 1)),
          "Flagpole with the national flag in front of the lobby, among the palms (real photo on the UIT site, "
          "images/locations/toae/1.webp). Exact position is an estimate.")
    g = foot + NV * 64 + EU * 96
    place("uit_letters_uit_v01", l.shape, (round(g[0], 1), round(g[1], 1)),
          "UIT letter sculpture on the lawn (360 right view from the entrance). Distance and facing are estimates; the "
          "sprite faces the camera.")

    REUSE = {"tree_round": "game/assets/campus/gate_demo/uit_tree_round_v01.png",
             "tree_tall": "game/assets/campus/gate_demo/uit_tree_tall_v01.png",
             "lamp": "game/assets/campus/gate_demo/uit_street_lamp_v01.png",
             "bench": "game/assets/campus/street/uit_bench_v01.png",
             "bin": "game/assets/campus/gate_demo/uit_bin_v01.png",
             "board": "game/assets/campus/street/uit_notice_board_v01.png",
             "shrub_bed": "game/assets/campus/gate_demo/uit_shrub_bed_v01.png"}
    shapes = {k: from_rgba(Image.open(ROOT / v)).shape for k, v in REUSE.items()}

    def reuse(key, g, note):
        place(Path(REUSE[key]).stem, shapes[key], (round(g[0], 1), round(g[1], 1)), note, reuse=REUSE[key])

    for side in (1, -1):
        reuse("shrub_bed", foot + EU * side * 70 + NV * 4, "Low shrub bed along the podium (360: dark green beds).")
    for i, d in enumerate((135, 175, 215)):
        reuse("tree_round" if i % 2 else "tree_tall", foot + NV * 40 + EU * d, "Shade tree on the lawn; species unknown.")
    reuse("tree_tall", foot + NV * 60 - EU * 70, "Shade tree towards Tòa A (360 left view); species unknown.")
    for d in (40, 90):
        reuse("lamp", foot + NV * d + EU * 20, "Lamp beside the path; positions unverified.")
    reuse("bench", foot + NV * 70 - EU * 28, "Bench beside the path.")
    reuse("bin", foot + NV * 70 + EU * 22, "Bin beside the path.")
    info = next(x for x in json.loads((OUT / "uit_building_e_landmarks_v01.json").read_text(encoding="utf-8"))["landmarks"]
                if x["id"] == "info_board")
    reuse("board", info["game_px"], "Info board marker from the landmarks JSON.")

    (OUT / "uit_building_e_surroundings_v01.json").write_text(json.dumps({
        "asset": "uit_building_e_surroundings_v01", "origin": "Tòa E pivot (game px)", "pivot_game_px": PIV,
        "draw_order": "apron, building base, stair, props/players sorted by ground y (all props stand in front of the "
                      "long face), building upper drawn before the props in front of it",
        "placements": layout}, indent=2, ensure_ascii=False), encoding="utf-8")
    print("sizes", sizes)


if __name__ == "__main__":
    main()
