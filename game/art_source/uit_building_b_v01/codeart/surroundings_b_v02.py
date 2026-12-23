"""Tòa B v02 surroundings: props atlas, motorbike sheet and the placement layout used by main.tscn and the review.

- uit_building_b_props_v02.png (+ .atlas.json): apron decal, steps v02 (drawn in Pixelorama, touchup/uit_steps_b_v02.pxo),
  right and left curved planters (from surroundings_b_v01.py).
- uit_motorbike_v01.png: three 20x14 frames: side red, side blue, front (centred).
- uit_building_b_surroundings_v02.json: every placement in game px (node position = ground pivot, plus the
  Sprite2D offset for atlas regions), z_index, collision hints. Reused prop scenes are listed with their res:// path.
Run from this folder after building_b_v02.py:  python surroundings_b_v02.py
"""
import json, math
from pathlib import Path
import numpy as np
from PIL import Image

from modules.upl_pixel import save, from_rgba, canvas
import surroundings_b_v01 as S1
import building_b_v02 as B2

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "export_draft"
V1 = S1.B
CX, CY, R = V1.CX, V1.CY, V1.R
DOOR = V1.DOOR_CONVEX_A
FRAME = (20, 14)


def polar(a, r):
    return CX + r * math.cos(math.radians(a)), CY + r * math.sin(math.radians(a))


def ipt(p):
    return [int(round(p[0])), int(round(p[1]))]


def _with_b_apron_contact_ao(apron: np.ndarray, tl) -> np.ndarray:
    """Add crisp 1-2 px baked ambient occlusion where Tòa B's base plinth meets the curved apron tiles."""
    from modules.upl_pixel import P
    out = apron.copy()
    h, w = out.shape
    xs = tl[0] + np.arange(w)[None, :] + 0.5
    ys = tl[1] + np.arange(h)[:, None] + 0.5
    rr = np.hypot(xs - CX, ys - CY)
    ang = np.degrees(np.arctan2(ys - CY, xs - CX)) % 360
    in_arc = (ang >= V1.BLOCKS[0]["a0"] - 1.0) & (ang <= 170.0)
    near_plinth = in_arc & (rr >= R) & (rr < R + 2.0)
    out[near_plinth & (out == P["n4"])] = P["n3"]
    return out


def main():
    regions, tl = {}, {}
    arr, pos = S1.apron(V1.BLOCKS[0]["a0"] - 2, 200.0)
    regions["apron"], tl["apron"] = _with_b_apron_contact_ao(arr, pos), pos
    steps = from_rgba(Image.open(HERE / "touchup/uit_steps_b_v02.png"))
    dx, dy = polar(DOOR, R)
    regions["steps"], tl["steps"] = steps, (round(dx) - steps.shape[1] // 2, round(dy) - 1)
    gap = 4.5
    arcs = {"planter_right": (V1.BLOCKS[0]["a0"] + 2, DOOR - gap), "planter_left": (DOOR + gap, 168.0)}
    for name, (a0, a1) in arcs.items():
        arr, pos = S1.planter(a0, a1)
        regions[name], tl[name] = arr, pos
    atlas, rects = B2.pack(regions)
    size = save(atlas, OUT / "uit_building_b_props_v02.png")
    save(atlas, V1.ROOT / "game/assets/campus/toa_b/uit_building_b_props_v02.png")

    # node position (ground pivot) per region; decals sort under everything (z -2 apron, -1 steps)
    nodes = {
        "apron": (ipt(tl["apron"]), -2),
        "steps": (ipt((dx, dy + steps.shape[0] - 2)), -1),
        "planter_right": (ipt(polar(sum(arcs["planter_right"]) / 2, S1.PLANTER_R1)), 0),
        "planter_left": (ipt(polar(sum(arcs["planter_left"]) / 2, S1.PLANTER_R1)), 0),
    }
    meta = {"asset": "uit_building_b_props_v02", "texture": "uit_building_b_props_v02.png", "size": list(size), "regions": {}}
    for n, (node, z) in nodes.items():
        x0, y0 = ipt(tl[n])
        meta["regions"][n] = {"region": rects[n], "node_pos_game_px": node, "offset": [x0 - node[0], y0 - node[1]], "z_index": z}
    for n, (a0, a1) in arcs.items():   # collision: thin arc polygon along the planter, in node-local px
        node = nodes[n][0]
        pts = [polar(a0 + (a1 - a0) * i / 24, S1.PLANTER_R1) for i in range(25)] + \
              [polar(a1 - (a1 - a0) * i / 24, S1.PLANTER_R0) for i in range(25)]
        meta["regions"][n]["collision_polygon_local"] = [[round(x - node[0], 1), round(y - node[1], 1)] for x, y in pts]
    (OUT / "uit_building_b_props_v02.atlas.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")

    # motorbike sheet: side red, side blue, front (centred in its 20x14 frame)
    sheet = canvas(FRAME[0] * 3, FRAME[1])
    frames = [S1.bike(S1.BIKE_SIDE, "warm2", "warm1"), S1.bike(S1.BIKE_SIDE, "cool2", "cool1"),
              S1.bike(S1.BIKE_FRONT, "n4", "n2")]
    for i, f in enumerate(frames):
        h, w = f.shape
        x0, y0 = i * FRAME[0] + (FRAME[0] - w) // 2, FRAME[1] - h
        sheet[y0:y0 + h, x0:x0 + w] = f
    msize = save(sheet, OUT / "uit_motorbike_v01.png")

    # placements (game px). Bikes: frame 0/1 alternate, ground pivot = bottom centre of the frame.
    place = {"pivot_game_px": V1.PIVOT, "props_atlas": meta["regions"], "bikes": [], "reused": []}
    for i, a in enumerate((64.0, 67.5, 71.0, 74.5)):
        place["bikes"].append({"frame": i % 2, "node_pos_game_px": ipt(polar(a, R + 16)),
                               "offset": [-FRAME[0] // 2, -FRAME[1] + 1], "footprint": [16, 4]})
    lm = {l["id"]: l for l in json.loads((OUT / "uit_building_b_landmarks_v01.json").read_text(encoding="utf-8"))["landmarks"]}
    scenes = {"tree_round": "res://scenes/campus/gate_demo/props/uit_tree_round.tscn",
              "tree_tall": "res://scenes/campus/gate_demo/props/uit_tree_tall.tscn",
              "lamp": "res://scenes/campus/gate_demo/props/uit_street_lamp.tscn",
              "bin": "res://scenes/campus/gate_demo/props/uit_bin.tscn",
              "bench": "res://scenes/campus/gate_demo/props/uit_bench.tscn",
              "board": "res://scenes/campus/gate_demo/props/uit_notice_board.tscn"}
    for i, a in enumerate((80.0, 118.0, 131.0, 144.0, 157.0)):
        place["reused"].append({"scene": scenes["tree_round" if i % 2 else "tree_tall"], "node_pos_game_px": ipt(polar(a, R + 44))})
    for a in (125.0, 152.0):          # 90° dropped: the generated Lamp_street_lamp_03 stands there
        place["reused"].append({"scene": scenes["lamp"], "node_pos_game_px": ipt(polar(a, R + 30))})
    place["reused"].append({"scene": scenes["bin"], "node_pos_game_px": ipt(polar(DOOR - 5.5, R + 19))})
    place["reused"].append({"scene": scenes["bench"], "node_pos_game_px": ipt(polar(DOOR + 9.0, R + 19))})
    place["reused"].append({"scene": scenes["board"], "node_pos_game_px": ipt(lm["info_board"]["game_px"])})
    place["locations"] = {
        "loc_toa_b_door": ipt(polar(DOOR, R + 24)),
        "loc_toa_b_lobby": ipt(polar(V1.LOBBY_A, V1.RI - 16)),
    }
    (OUT / "uit_building_b_surroundings_v02.json").write_text(json.dumps(place, indent=2, ensure_ascii=False), encoding="utf-8")
    print("props atlas", size, "motorbike sheet", msize)
    for n, r in meta["regions"].items():
        print(n, r["region"], "node", r["node_pos_game_px"], "offset", r["offset"])


if __name__ == "__main__":
    main()
