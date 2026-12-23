"""Tòa C v02 surroundings: props atlas and the placement layout used by main.tscn and the review.

- uit_building_c_props_v02.png (+ .atlas.json): the apron decal of v01 (walkway along the north face, granite lobby
  forecourt, paving round the west block) as region `apron`, drawn at z -3 under the building base (z -2).
- uit_building_c_surroundings_v02.json: the decal in game px, the reused prop scenes at the v01 ground points
  (benches along the terrace wall, bins, lamps, shrub beds, the notice board at the info_board landmark) and the
  location anchor loc_toa_c_door: 14 px out of the lobby's west opening on the north face.
- Not placed (PD-026, owner 2026-11-08): the blue canopy walkway and the raised terrace shared with Tòa E. The campus
  already has generated trees round Tòa C (World/Trees), so no trees are added.
Run from this folder after building_c_v02.py:  python surroundings_c_v02.py
"""
import json
from pathlib import Path
import numpy as np

import building_c_v01 as V1
import surroundings_c_v01 as S1
from building_kit.upl_pixel import save                                    # noqa: E402
from building_kit.helpers import pack                                      # noqa: E402

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "export_draft"
EU, NV = V1.EU, V1.NV
SCENES = {"uit_street_lamp_v01": "res://scenes/campus/gate_demo/props/uit_street_lamp.tscn",
          "uit_bin_v01": "res://scenes/campus/gate_demo/props/uit_bin.tscn",
          "uit_bench_v01": "res://scenes/campus/gate_demo/props/uit_bench.tscn",
          "uit_notice_board_v01": "res://scenes/campus/gate_demo/props/uit_notice_board.tscn",
          "uit_shrub_bed_v01": "res://scenes/campus/gate_demo/props/uit_shrub_bed.tscn"}
DOOR_OUT = 14                                         # anchor distance out of the lobby face (as Tòa E's stair foot)


def ipt(p):
    return [int(round(float(p[0]))), int(round(float(p[1])))]


def _with_c_apron_contact_ao(arr):
    """Calm 2% random paver sparkle noise and add 1 px building contact AO along top building edges on apron."""
    out = arr.copy()
    # Keep paver colors clean (replace isolated single-pixel n4 bright dots on n3 walkway)
    from building_kit.upl_pixel import P
    n4, n3, n2 = P["n4"], P["n3"], P["n2"]
    pav = out > 0
    # 1 px top-edge contact AO under adjacent opaque building bases (where paver top meets transparent edge or building)
    top_edge = pav & (np.roll(out, 1, 0) == 0)
    top_edge[0, :] = False
    out[top_edge & (out == n3)] = n2
    return out


def main():
    arr, tl = S1.apron()
    arr = _with_c_apron_contact_ao(arr)
    approved = json.loads((OUT / "uit_building_c_props_v02.atlas.json").read_text(encoding="utf-8"))
    rx, ry, rw, rh = approved["regions"]["apron"]["region"]
    assert arr.shape[1] == rw and arr.shape[0] == rh
    atlas = np.zeros((approved["size"][1], approved["size"][0]), np.uint8)
    atlas[ry:ry + rh, rx:rx + rw] = arr
    size = save(atlas, OUT / "uit_building_c_props_v02.png")
    save(atlas, HERE.parents[2] / "assets/campus/toa_c/uit_building_c_props_v02.png")
    rects = {"apron": [rx, ry, rw, rh]}
    meta = {"asset": "uit_building_c_props_v02", "texture": "uit_building_c_props_v02.png", "size": list(size),
            "regions": {n: {"region": r} for n, r in rects.items()}}
    place = {"pivot_game_px": V1.PIVOT, "props_atlas": "uit_building_c_props_v02.atlas.json",
             "decals": [{"name": "Apron", "region": "apron", "node_pos_game_px": ipt(tl), "offset": [0, 0],
                         "z_index": -3}],
             "props": [], "reused": []}
    v1 = json.loads((OUT / "uit_building_c_surroundings_v01.json").read_text(encoding="utf-8"))
    piv = np.array(V1.PIVOT, float)
    tower = next(r for r in V1.TOWERS if V1.LOBBY["u"][0] < (r["u"][0] + r["u"][1]) / 2 < V1.LOBBY["u"][1])
    for p in v1["placements"]:
        if not p["reuse"]:
            continue
        g = np.array(p["ground_pivot_px"]) + piv
        note = p["note"]
        if p["sprite"] == "uit_notice_board_v01":
            # v01 put it on the walkway in front of the north wing, where it blocks the way to the door; v02 stands it
            # in front of the lobby's stair tower, between the two openings
            g = EU * (V1.LOBBY["u"][1] - 6) + NV * (tower["v"][1] + 22)
            note = ("Info board at the east corner of the lobby forecourt, clear of the way to both openings (moved in "
                    "v02; game choice).")
        elif p["sprite"] == "uit_street_lamp_v01" and float(g @ EU) > V1.LOBBY["u"][1]:
            g = g + EU * 40                       # v01 stood it on the bin east of the forecourt
            note += " Moved 40 px east in v02 (it overlapped the bin)."
        elif p["sprite"] == "uit_street_lamp_v01":
            g = g + NV * 12                       # v01 stood it in the middle of the walkway
            note += " Moved 12 px out of the walkway in v02."
        elif float(g @ NV) > S1.TERRACE_V - 12 and S1.TERRACE_U[0] <= float(g @ EU) <= S1.TERRACE_U[1]:
            # benches and the bin by the terrace wall: 3 px closer to the wall, so the walkway between them and the
            # building's footprint collision stays wide enough for the player
            g = g + NV * 3
            note += " Moved 3 px towards the terrace wall in v02 to keep the walkway clear."
        place["reused"].append({"scene": SCENES[p["sprite"]], "node_pos_game_px": ipt(g), "note": note})

    lm = {x["id"]: x for x in json.loads((OUT / "uit_building_c_landmarks_v01.json").read_text(encoding="utf-8"))["landmarks"]}
    ent = np.array(lm["main_entrance"]["game_px"], float)
    door = EU * float(ent @ EU) + NV * (V1.LOBBY["v"][1] + DOOR_OUT)
    place["locations"] = {"loc_toa_c_door": ipt(door)}
    place["not_placed"] = v1["not_drawn"]

    # nothing stands on the way from the walkway to the door: 20 px either side of the door axis, out to 60 px
    du = float(door @ EU)
    for r in place["reused"]:
        g = np.array(r["node_pos_game_px"], float)
        assert not (abs(float(g @ EU) - du) < 20 and float(g @ NV) > V1.LOBBY["v"][1] - 2), f"prop blocks the door: {r}"

    (OUT / "uit_building_c_props_v02.atlas.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False),
                                                             encoding="utf-8")
    (OUT / "uit_building_c_surroundings_v02.json").write_text(json.dumps(place, indent=2, ensure_ascii=False),
                                                              encoding="utf-8")
    print("props atlas", size, "reused", len(place["reused"]), "door", place["locations"])


if __name__ == "__main__":
    main()
