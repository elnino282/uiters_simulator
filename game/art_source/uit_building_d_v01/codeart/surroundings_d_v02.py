"""Tòa D v02 surroundings: props atlas and the placement layout used by main.tscn and the review.

- uit_building_d_props_v02.png (+ .atlas.json): the v01 apron decal (paved strip, porch forecourt with its step edge) as
  region `apron`, z -3 under the building base (z -2).
- uit_building_d_surroundings_v02.json: the decal in game px, the reused prop scenes at the v01 ground points and the
  location anchor loc_toa_d_door (in front of the porch, the v01 main_entrance landmark).
Run from this folder after building_d_v02.py:  python surroundings_d_v02.py
"""
import json
from pathlib import Path
import numpy as np

import building_d_v01 as V1
import surroundings_d_v01 as S1
from building_kit.upl_pixel import save                                 # noqa: E402
from building_kit.helpers import pack                                   # noqa: E402

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "export_draft"
EU, NV = V1.EU, V1.NV
SCENES = {"uit_street_lamp_v01": "res://scenes/campus/gate_demo/props/uit_street_lamp.tscn",
          "uit_bin_v01": "res://scenes/campus/gate_demo/props/uit_bin.tscn",
          "uit_bench_v01": "res://scenes/campus/gate_demo/props/uit_bench.tscn",
          "uit_notice_board_v01": "res://scenes/campus/gate_demo/props/uit_notice_board.tscn",
          "uit_shrub_bed_v01": "res://scenes/campus/gate_demo/props/uit_shrub_bed.tscn"}


def ipt(p):
    return [int(round(float(p[0]))), int(round(float(p[1])))]


def main():
    arr, tl = S1.apron()
    atlas, rects = pack({"apron": arr}, min_width=256)
    size = save(atlas, OUT / "uit_building_d_props_v02.png")
    meta = {"asset": "uit_building_d_props_v02", "texture": "uit_building_d_props_v02.png", "size": list(size),
            "regions": {n: {"region": r} for n, r in rects.items()}}
    place = {"pivot_game_px": V1.PIVOT, "props_atlas": "uit_building_d_props_v02.atlas.json",
             "decals": [{"name": "Apron", "region": "apron", "node_pos_game_px": ipt(tl), "offset": [0, 0], "z_index": -3}],
             "props": [], "reused": []}
    v1 = json.loads((OUT / "uit_building_d_surroundings_v01.json").read_text(encoding="utf-8"))
    piv = np.array(V1.PIVOT, float)
    for p in v1["placements"]:
        if p["reuse"]:
            g = np.array(p["ground_pivot_px"]) + piv
            place["reused"].append({"scene": SCENES[p["sprite"]], "node_pos_game_px": ipt(g), "note": p["note"]})
    lm = {x["id"]: x for x in json.loads((OUT / "uit_building_d_landmarks_v01.json").read_text(encoding="utf-8"))["landmarks"]}
    door = np.array(lm["main_entrance"]["game_px"], float)
    place["locations"] = {"loc_toa_d_door": ipt(door)}
    place["not_placed"] = v1["not_drawn"]
    du = float(door @ EU)
    for r in place["reused"]:
        g = np.array(r["node_pos_game_px"], float)
        assert not (abs(float(g @ EU) - du) < 18 and float(g @ NV) > V1.W1 - 2), f"prop blocks the door: {r}"
    (OUT / "uit_building_d_props_v02.atlas.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")
    (OUT / "uit_building_d_surroundings_v02.json").write_text(json.dumps(place, indent=2, ensure_ascii=False), encoding="utf-8")
    print("props atlas", size, "reused", len(place["reused"]), "door", place["locations"])


if __name__ == "__main__":
    main()
