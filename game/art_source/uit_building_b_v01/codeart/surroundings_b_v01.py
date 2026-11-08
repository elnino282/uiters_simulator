"""Surroundings of Tòa B (v01): new code-drawn props plus a layout of where they and reused sprites go.

New sprites (../export_draft/): entrance steps, two curved planters along the convex facade, the paved apron ring
(ground decal), and a parked motorbike (side red/blue, front). Reused sprites are only referenced in the layout
(read-only): trees, lamps, bench, bin and the notice board from game/assets/campus/.
Every position is a game choice (verified=false); no 360 view covers the convex side.
Run from this folder after building_b_v01.py:  python surroundings_b_v01.py
"""
import json, math
from pathlib import Path
import numpy as np

from modules.upl_pixel import P, canvas, outline, save, draw_rows, hash01, crop
from modules.projection import ZBuffer
from modules.facade import arc_prism
from modules.ramps import paint
from modules.steps import entrance_steps
import building_b_v01 as B

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "export_draft"
CX, CY, R = B.CX, B.CY, B.R
PIV = B.PIVOT
DOOR = B.DOOR_CONVEX_A
APRON_W = 24                         # paved apron width outside the wall (≈2.2 m)
PLANTER_R0, PLANTER_R1, PLANTER_H = R + 6, R + 13, 6


def polar(a, r):
    return CX + r * math.cos(math.radians(a)), CY + r * math.sin(math.radians(a))


def planter(a0, a1):
    """Curved planter box (white curb, shrubs on top) between angles a0..a1, rendered in 3/4 with the z-buffer."""
    x0 = math.floor(min(polar(a, r)[0] for a in (a0, a1, (a0 + a1) / 2) for r in (PLANTER_R0, PLANTER_R1))) - 30
    y0 = math.floor(min(polar(a, r)[1] for a in np.linspace(a0, a1, 20) for r in (PLANTER_R0, PLANTER_R1))) - 40
    w = math.ceil(max(polar(a, r)[0] for a in np.linspace(a0, a1, 20) for r in (PLANTER_R0, PLANTER_R1))) + 30 - x0
    h = math.ceil(max(polar(a, r)[1] for a in np.linspace(a0, a1, 20) for r in (PLANTER_R0, PLANTER_R1))) + 10 - y0
    zb = ZBuffer(w, h, x0, y0)
    arc_prism(zb, (CX, CY), PLANTER_R0, PLANTER_R1, a0, a1, PLANTER_H, {"block": 0}, step=1.0, top_kind="soil")
    out = np.zeros(zb.sid.shape, np.uint8)
    tone = np.where(zb.field("nx", 0.0) * -0.62 - zb.field("ny", 0.0) * 0.2 >= 0.2, "L", "M")
    for k in ("outer", "inner", "side"):
        m = zb.kind_mask(k)
        paint(out, m, "wall", tone)
        paint(out, m & (zb.wz < 1), "wall_dark", tone)
        paint(out, m & (zb.wz >= PLANTER_H - 1), "rail", tone)
    soil = zb.kind_mask("soil")
    n = hash01(np.floor(zb.wx), np.floor(zb.wy), 11)
    out[soil] = P["veg2"]
    out[soil & (n < 0.30)] = P["veg3"]
    out[soil & (n > 0.82)] = P["veg1"]
    out[soil & (n > 0.97)] = P["warm3"]                 # a few flowers
    full, (cx0, cy0) = crop(outline(out), 0)
    return full, (x0 + cx0, y0 + cy0)


def apron(a0, a1):
    """Paved ring outside the wall (ground plane, no height): square pavers with joints, curb on the outside."""
    x0 = math.floor(CX - R - APRON_W) - 2
    y0 = math.floor(min(polar(a, R + APRON_W)[1] for a in np.linspace(a0, a1, 50))) - 2
    x1 = math.ceil(max(polar(a, R + APRON_W)[0] for a in np.linspace(a0, a1, 50))) + 2
    y1 = math.ceil(CY + R + APRON_W) + 2
    a = canvas(x1 - x0, y1 - y0)
    jj, ii = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    gx, gy = x0 + ii + 0.5, y0 + jj + 0.5
    rr = np.hypot(gx - CX, gy - CY)
    ang = np.degrees(np.arctan2(gy - CY, gx - CX)) % 360
    ring = (rr >= R - 1) & (rr < R + APRON_W) & (ang >= a0) & (ang <= a1)
    s = np.radians(ang) * (R + APRON_W / 2)
    a[ring] = P["n3"]
    a[ring & ((np.mod(s, 8) < 1) | (np.mod(rr - R, 8) < 1))] = P["n2"]
    a[ring & (hash01(np.floor(gx), np.floor(gy), 5) < 0.02)] = P["n4"]
    a[ring & (rr >= R + APRON_W - 2)] = P["n4"]                 # curb top
    a[ring & (rr >= R + APRON_W - 1)] = P["n2"]                 # curb face
    full, (cx0, cy0) = crop(a, 0)
    return full, (x0 + cx0, y0 + cy0)


BIKE_SIDE = [
    "....o...............",
    "...ono..............",
    "....oo.......oooo...",
    "....obo....ooddddo..",
    "...obbbo..obbbbbbbo.",
    "..owbbbo.obbbbbbbbbo",
    "..obbbbbobBBbbbbbbBo",
    "..oBbbbBBBBBBBBBBBBo",
    ".oobbo.onnnnnnooBBo.",
    ".ooooo.oooooooooooo.",
    "oohhoo.......oohhooo",
    "ohnnho.......ohnnho.",
    "oohhoo.......oohhoo.",
    ".oooo.........oooo..",
]
BIKE_FRONT = [
    "o.......o",
    "oonnnnnoo",
    "..obbbo..",
    "..owwwo..",
    "..obbbo..",
    ".obbbbbo.",
    ".obBbBbo.",
    ".oobbboo.",
    "..obbbo..",
    "...oho...",
    "...oho...",
    "...oho...",
    "...ooo...",
]


def bike(rows, body, dark):
    a = canvas(len(rows[0]), len(rows))
    draw_rows(a, 0, 0, rows, {"o": "ink", "b": body, "B": dark, "d": "ink2", "n": "n3", "w": "n4", "h": "n2"})
    return a


def main():
    sizes, layout = {}, []

    def put(name, arr, top_left_game, ground_game, reuse=None, note=""):
        """Record a placement; top-left and ground pivot are given in game px, stored relative to the B pivot."""
        layout.append({
            "sprite": name, "reuse": reuse,
            "top_left_pivot_px": [round(top_left_game[0] - PIV[0], 1), round(top_left_game[1] - PIV[1], 1)],
            "ground_pivot_px": [round(ground_game[0] - PIV[0], 1), round(ground_game[1] - PIV[1], 1)],
            "verified": False, "note": note})

    st = entrance_steps(20, n=2, tread=3, riser=2)
    sizes["steps"] = save(st, OUT / "uit_steps_b_v01.png")
    dx, dy = polar(DOOR, R)
    put("uit_steps_b_v01", st, (dx - st.shape[1] / 2, dy - 1), (dx, dy + st.shape[0] - 1),
        note="In front of the convex door (game choice).")

    gap = 4.5                                                    # degrees left open for the door and steps
    for side, (a0, a1) in (("right", (B.BLOCKS[0]["a0"] + 2, DOOR - gap)), ("left", (DOOR + gap, 168.0))):
        arr, tl = planter(a0, a1)
        name = f"uit_planter_arc_b_{side}_v01"
        sizes[name] = save(arr, OUT / f"{name}.png")
        put(name, arr, tl, polar((a0 + a1) / 2, PLANTER_R1), note="Curved planter along the convex facade; game choice.")

    arr, tl = apron(B.BLOCKS[0]["a0"] - 2, 200.0)
    sizes["apron"] = save(arr, OUT / "uit_building_b_apron_v01.png")
    put("uit_building_b_apron_v01", arr, tl, tl, note="Ground decal (draw under everything). Paving pattern is a game choice.")

    for name, rows, body, dark in (("uit_motorbike_side_red_v01", BIKE_SIDE, "warm2", "warm1"),
                                   ("uit_motorbike_side_blue_v01", BIKE_SIDE, "cool2", "cool1"),
                                   ("uit_motorbike_front_v01", BIKE_FRONT, "n4", "n2")):
        sizes[name] = save(bike(rows, body, dark), OUT / f"{name}.png")

    # parked motorbikes on the apron in front of block 1 (game choice; no parking is verified here)
    for i, a in enumerate((64.0, 67.5, 71.0, 74.5)):
        gx, gy = polar(a, R + 16)
        name = "uit_motorbike_side_red_v01" if i % 2 == 0 else "uit_motorbike_side_blue_v01"
        put(name, None, (gx - 10, gy - 13), (gx, gy), note="Parked motorbike, game choice.")

    # reused sprites (read-only), ground pivot = bottom centre
    REUSE = {"tree_round": ("game/assets/campus/gate_demo/uit_tree_round_v01.png", 32, 48),
             "tree_tall": ("game/assets/campus/gate_demo/uit_tree_tall_v01.png", 32, 48),
             "lamp": ("game/assets/campus/gate_demo/uit_street_lamp_v01.png", 16, 64),
             "bench": ("game/assets/campus/street/uit_bench_v01.png", 26, 15),
             "bin": ("game/assets/campus/gate_demo/uit_bin_v01.png", 12, 16),
             "board": ("game/assets/campus/street/uit_notice_board_v01.png", 36, 34)}

    def reuse(key, a, r, note):
        path, w, h = REUSE[key]
        gx, gy = polar(a, r)
        put(Path(path).stem, None, (gx - w // 2, gy - h + 1), (gx, gy), reuse=path, note=note)

    for i, a in enumerate((80.0, 118.0, 131.0, 144.0, 157.0)):
        reuse("tree_round" if i % 2 else "tree_tall", a, R + 44, "Tree on the grass beyond the apron; species unknown.")
    for a in (90.0, 125.0, 152.0):
        reuse("lamp", a, R + 30, "Lamp at the apron edge; positions unverified.")
    reuse("bench", DOOR + 9.0, R + 19, "Bench on the apron.")
    reuse("bin", DOOR - 5.5, R + 19, "Bin next to the steps.")
    info = next(l for l in json.loads((OUT / "uit_building_b_landmarks_v01.json").read_text(encoding="utf-8"))["landmarks"]
                if l["id"] == "info_board")
    reuse("board", math.degrees(math.atan2(info["game_px"][1] - CY, info["game_px"][0] - CX)) % 360,
          math.hypot(info["game_px"][0] - CX, info["game_px"][1] - CY), "Info board marker from the landmarks JSON.")

    (OUT / "uit_building_b_surroundings_v01.json").write_text(json.dumps({
        "asset": "uit_building_b_surroundings_v01", "origin": "Tòa B pivot (game px)", "pivot_game_px": PIV,
        "draw_order": "apron, building base, props/players sorted by ground y, building upper; props in front of the "
                      "convex wall (ground y beyond the wall) draw after the upper layer",
        "placements": layout}, indent=2, ensure_ascii=False), encoding="utf-8")
    print("sizes", sizes)


if __name__ == "__main__":
    main()
