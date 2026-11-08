"""Surroundings of Tòa C (v01): a paved apron (walkway along the north face, the lobby forecourt, a strip round the
west block) and a layout of reused campus props. No new prop sprites (owner, 2026-11-08: reuse existing sprites).

Seen in the local UIT 360 view 'Sân trước tòa C': a concrete walkway along the blue north face, the raised stone
terrace (shared with Tòa E, not drawn) with long stone benches along its wall, a yellow bin, trees. Trees round Tòa C
already come from the generated campus layer (World/Trees, from the model's tree records), so none are added here.
The blue canopy walkway to Tòa E and the raised terrace are shared parts: they are left out (see the landmarks JSON).
Every position is an estimate (verified = false).
Run after building_c_v01.py:  python surroundings_c_v01.py
"""
import json, math, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
SRC = HERE.parent
sys.path.insert(0, str(SRC.parent / "_building_kit" / "codeart"))
from building_kit.upl_pixel import P, ROOT, save, hash01, from_rgba     # noqa: E402
import building_c_v01 as C                                             # noqa: E402

OUT = SRC / "export_draft"
PIV = C.PIVOT
EU, NV = C.EU, C.NV
WN = max(C.WINGS, key=lambda r: r["v"][1])           # north wings share the face v
V_FACE = WN["v"][1]
TERRACE_U = (988.0, 1475.0)                          # raised terrace (campus_layout structure_unidentified_682910eb)
TERRACE_V = -1183.0                                  # its south edge (v), ~41 px in front of the wing face


def apron():
    """Ground decal in game px (z = 0): pavers with an 8 px grid along the facade axes and dark curbs."""
    L, W_ = C.LOBBY, C.WEST
    zones = [  # (u0, u1, v0, v1) in facade axes
        (C.WINGS[0]["u"][0], max(r["u"][1] for r in C.WINGS), V_FACE, V_FACE + 16),       # walkway along the face
        (L["u"][0], L["u"][1], L["v"][1], TERRACE_V - 2),                                 # lobby forecourt
        (W_["u"][0], W_["u"][1], W_["v"][1], W_["v"][1] + 14),                            # west block, north
        (W_["u"][0] - 14, W_["u"][0], W_["v"][0], W_["v"][1] + 14),                       # west block, west end
    ]
    corners = np.array([C.uv(u, v) for u0, u1, v0, v1 in zones for u in (u0, u1) for v in (v0, v1)])
    x0, y0 = math.floor(corners[:, 0].min()) - 2, math.floor(corners[:, 1].min()) - 2
    W, H = math.ceil(corners[:, 0].max()) - x0 + 3, math.ceil(corners[:, 1].max()) - y0 + 3
    yy, xx = np.mgrid[0:H, 0:W]
    gx, gy = xx + x0 + 0.5, yy + y0 + 0.5
    u, v = gx * EU[0] + gy * EU[1], gx * NV[0] + gy * NV[1]
    pav = np.zeros((H, W), bool)
    inner = np.zeros((H, W), bool)
    for u0, u1, v0, v1 in zones:
        pav |= (u >= u0) & (u <= u1) & (v >= v0) & (v <= v1)
        inner |= (u >= u0 + 1.5) & (u <= u1 - 1.5) & (v >= v0) & (v <= v1 - 1.5)
    forecourt = (u >= L["u"][0]) & (u <= L["u"][1]) & (v >= L["v"][1]) & (v <= TERRACE_V - 2)
    a = np.zeros((H, W), np.uint8)
    a[pav] = P["n3"]
    a[pav & ((np.mod(np.floor(u), 8) == 0) | (np.mod(np.floor(v), 8) == 0))] = P["n2"]
    tile = forecourt & ((np.mod(np.floor(u), 12) == 0) | (np.mod(np.floor(v), 12) == 0))      # granite (360 lobby)
    a[forecourt] = P["n4"]
    a[tile] = P["n3"]
    a[pav & (hash01(np.floor(gx), np.floor(gy), 5) < 0.02)] = P["n4"]
    a[pav & ~inner] = P["n1"]
    return a, (x0, y0)


def main():
    sizes, layout = {}, []

    def put(name, top_left_game, ground_game, reuse=None, note=""):
        layout.append({
            "sprite": name, "reuse": reuse,
            "top_left_pivot_px": [round(float(top_left_game[0]) - PIV[0], 1), round(float(top_left_game[1]) - PIV[1], 1)],
            "ground_pivot_px": [round(float(ground_game[0]) - PIV[0], 1), round(float(ground_game[1]) - PIV[1], 1)],
            "ground_height_px": 0.0, "verified": False, "note": note})

    arr, tl = apron()
    sizes["uit_building_c_apron_v01"] = save(arr, OUT / "uit_building_c_apron_v01.png")
    put("uit_building_c_apron_v01", tl, tl, note="Ground decal (draw under everything): walkway along the north face, "
        "granite forecourt in front of the open lobby, paving round the west block. Widths are game choices.")

    REUSE = {"lamp": "game/assets/campus/gate_demo/uit_street_lamp_v01.png",
             "bench": "game/assets/campus/street/uit_bench_v01.png",
             "bin": "game/assets/campus/gate_demo/uit_bin_v01.png",
             "board": "game/assets/campus/street/uit_notice_board_v01.png",
             "shrub_bed": "game/assets/campus/gate_demo/uit_shrub_bed_v01.png"}
    shapes = {k: from_rgba(Image.open(ROOT / v)).shape for k, v in REUSE.items()}

    def reuse(key, u, v, note):
        g = C.uv(u, v)
        h, w = shapes[key]
        ground = (round(g[0], 1), round(g[1], 1))
        put(Path(REUSE[key]).stem, (ground[0] - w // 2, ground[1] - h + 1), ground, reuse=REUSE[key], note=note)

    lm = json.loads((OUT / "uit_building_c_landmarks_v01.json").read_text(encoding="utf-8"))
    land = {x["id"]: x for x in lm["landmarks"]}
    can_u = next(r for r in C.G["links"]["canopies"] if r["touches_north_face"])["south_end_u"]     # canopy at the face
    # benches along the terrace wall, facing the building (360: long stone benches); keep clear of the canopy posts
    for u in (1130, 1190, 1250, 1330, 1390):
        reuse("bench", u, TERRACE_V - 6, "Bench along the terrace wall (360 'Sân trước tòa C': stone benches).")
    reuse("bin", 1420, TERRACE_V - 8, "Yellow bin at the corner of the terrace (360 'Sân trước tòa C').")
    reuse("bin", 1600, V_FACE + 20, "Bin beside the lobby forecourt; position unverified.")
    for u in (900, 960):
        reuse("shrub_bed", u, V_FACE + 22, "Low shrub bed in front of the west part of the wing; estimate.")
    for u in (1010, 1600):
        reuse("lamp", u, V_FACE + 24, "Lamp on the walkway; positions unverified.")
    info = land["info_board"]
    iu = float(np.array(info["game_px"]) @ EU); iv = float(np.array(info["game_px"]) @ NV)
    reuse("board", iu, iv, "Info board marker from the landmarks JSON.")
    for p in layout:
        g = np.array(p["ground_pivot_px"]) + np.array(PIV)
        pu = float(g @ EU)
        assert not (can_u[0] - 4 <= pu <= can_u[1] + 4 and float(g @ NV) < -1100), f"prop under the canopy: {p}"

    (OUT / "uit_building_c_surroundings_v01.json").write_text(json.dumps({
        "asset": "uit_building_c_surroundings_v01", "origin": "Tòa C pivot (game px)", "pivot_game_px": PIV,
        "draw_order": "apron, building base, props/players sorted by ground y (all props stand in front of the north "
                      "face), building upper drawn before the props in front of it",
        "not_drawn": ["blue canopy walkway to Tòa E (shared, see landmarks link_canopy_to_toa_e)",
                      "raised stone terrace between Tòa C and Tòa E (shared)",
                      "trees: generated campus layer World/Trees"],
        "placements": layout}, indent=2, ensure_ascii=False), encoding="utf-8")
    print("sizes", sizes, "placements", len(layout))


if __name__ == "__main__":
    main()
