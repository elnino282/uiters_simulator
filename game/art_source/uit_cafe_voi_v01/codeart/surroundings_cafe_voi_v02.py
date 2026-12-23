"""Café Vối v02 surroundings: one props atlas and the placement layout used by main.tscn, the review and the test.

- uit_cafe_voi_props_v02.png (+ .atlas.json): re-rendered with the v02 table change (below) - the v01 apron decal (region `apron`, z -3 under the building base at -2),
  the three umbrella canopies and the tarp (z 1, each under its own CanopyFade, PD-027) and the outdoor props (tables,
  chairs, umbrella poles, planters, counter, board, pots, tarp posts: Y-sorted StaticBody2D props with small footprints).
- uit_cafe_voi_surroundings_v02.json: the decal, the canopies and their fade areas, the props with collision polygons,
  loc_cafe_voi and the two Interactables (counter_cafe_voi, board_cafe_voi) with their lines.
Run from this folder after building_cafe_voi_v01.py and surroundings_cafe_voi_v01.py:  python surroundings_cafe_voi_v02.py
"""
import json
from pathlib import Path
import numpy as np
from PIL import Image

import building_cafe_voi_v01 as V1
from building_kit.upl_pixel import save, from_rgba                     # noqa: E402

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "export_draft"
POST_FOOT = [[-1.0, -2.0], [1.0, -2.0], [1.0, 0.0], [-1.0, 0.0]]


def load(name):
    return from_rgba(Image.open(OUT / name))


def _with_wall_contact_ao(apron: np.ndarray, origin) -> np.ndarray:
    """Add crisp 1-2 px baked ambient occlusion along Café Vối's wall base and brick planters on the light apron."""
    from building_kit.upl_pixel import P
    from building_kit.solids import edge_distance
    out = apron.copy()
    h, w = out.shape
    xs = origin[0] + np.arange(w)[None, :] + 0.5
    ys = origin[1] + np.arange(h)[:, None] + 0.5
    d_hall = edge_distance(xs, ys, V1.HALL)
    d_west = edge_distance(xs, ys, V1.WEST)
    near_wall = ((d_hall >= 0.0) & (d_hall < 1.8)) | ((d_west >= 0.0) & (d_west < 1.8))
    for poly in V1.PLANTERS:
        dp = edge_distance(xs, ys, poly)
        near_wall |= (dp >= 0.0) & (dp < 1.3)
    out[near_wall & (out == P["n4"])] = P["n3"]
    return out


def _pack_props_preserving_slots(regions: dict, baseline_atlas: dict):
    if not baseline_atlas:
        return pack(regions, min_width=512)
    bw, bh = baseline_atlas["size"]
    atlas = np.zeros((bh, bw), np.uint8)
    rects = {}
    for n, arr in regions.items():
        rx, ry, rw, rh = baseline_atlas["regions"][n]["region"]
        h, w = arr.shape
        assert h <= rh and w <= rw, f"Prop region {n} grew from {(rw, rh)} to {(w, h)}"
        atlas[ry:ry + h, rx:rx + w] = arr
        rects[n] = [rx, ry, rw, rh]
    return atlas, rects


def main():
    baseline_props_path = OUT / "uit_cafe_voi_props_v02.atlas.json"
    baseline_props = json.loads(baseline_props_path.read_text(encoding="utf-8")) if baseline_props_path.exists() else None
    s1 = json.loads((OUT / "uit_cafe_voi_surroundings_v01.json").read_text(encoding="utf-8"))
    # v02 change: the third table and the middle umbrella move from u 1338 to u 1346, so its chair no longer stands in
    # front of the counter (u 1322-1336); everything else as the approved v01.
    V1.TABLES_U = [1224.0, 1282.0, 1346.0, 1404.0, 1428.0]
    V1.UMBRELLAS_U = [1224.0, 1346.0, 1416.0]
    apron_img = _with_wall_contact_ao(load(s1["decals"][0]["texture"]), s1["decals"][0]["node_pos_game_px"])
    _, parts, canopy_meta, _, _ = V1.outdoor(extra={"apron": apron_img}, min_width=512)
    od = {"parts": parts, "canopies": canopy_meta}
    # Reconstruct exact region arrays cleanly and place into fixed baseline atlas slots
    from building_cafe_voi_v01 import render_props, render_canopies, crop_regions, UMBRELLAS_U
    pzb, pimg, plab, names = render_props()
    regs, _ = crop_regions(pzb, pimg, plab, names)
    czb, cimg, clab = render_canopies()
    cnames = {200 + k: f"umbrella_{k}" for k in range(len(UMBRELLAS_U))}
    cnames[300] = "tarp"
    cregs, _ = crop_regions(czb, cimg, clab, cnames)
    all_regs = {"apron": apron_img, **regs, **cregs}
    atlas, rects = _pack_props_preserving_slots(all_regs, baseline_props)
    size = save(atlas, OUT / "uit_cafe_voi_props_v02.png")
    assets_dst = V1.ROOT / "game/assets/campus/cafe_voi/uit_cafe_voi_props_v02.png"
    if assets_dst.parent.exists():
        save(atlas, assets_dst)
    meta = {"asset": "uit_cafe_voi_props_v02", "texture": "uit_cafe_voi_props_v02.png", "size": list(size),
            "regions": {n: {"region": r} for n, r in rects.items()}}
    props = []
    for n in sorted(od["parts"]):
        r = od["parts"][n]
        if "region" not in r:
            continue
        foot = r["collision_polygon_local"] or POST_FOOT
        if r["kind"] == "pot":
            foot = None                                     # decoration against the wall: no collision (v02)
        elif r["kind"] == "planter":                        # 1.5 px shorter at both ends, so the 19 px door gap passes
            node = np.array(r["node_pos_game_px"], float)
            g = [node + np.array(q) for q in foot]
            us = [float(p @ V1.EU) for p in g]
            lo, hi = min(us), max(us)
            foot = [[round(float(c), 1) for c in (p + V1.EU * (1.5 if float(p @ V1.EU) < (lo + hi) / 2 else -1.5) - node)]
                    for p in g]
        props.append({"name": n, "kind": r["kind"], "region": n, "node_pos_game_px": r["node_pos_game_px"],
                      "offset": r["offset"], "z_index": 0, "collision_polygon_local": foot})
    canopies = [{"name": n, "region": n, "node_pos_game_px": r["node_pos_game_px"], "z_index": 1,
                 "fade_area_game_px": r["fade_area_game_px"], "faded_alpha": 0.35, "fade_seconds": 0.2}
                for n, r in sorted(od["canopies"].items())]
    place = {"asset": "uit_cafe_voi_surroundings_v02", "pivot_game_px": V1.PIVOT,
             "props_atlas": "uit_cafe_voi_props_v02.atlas.json",
             "decals": [{"name": "Apron", "region": "apron", "node_pos_game_px": s1["decals"][0]["node_pos_game_px"],
                         "offset": [0, 0], "z_index": -3}],
             "canopies": canopies, "props": props, "locations": s1["locations"],
             "interactables": s1["interactables"], "trees": s1["trees"]}
    # v02 change: the front strip is 23 px deep, so nobody can stand right in front of the counter or the board; their
    # Interactables move to the edges of the door corridor, within reach (14 px) of a player in the corridor / the gap.
    ip = lambda p_: [int(round(p_[0])), int(round(p_[1]))]
    place["interactables"]["counter_cafe_voi"]["game_px"] = ip(V1.uw(V1.COUNTER_U[0] - 3.0, V1.W1 + 11.5))
    place["interactables"]["board_cafe_voi"]["game_px"] = ip(V1.uw(V1.DOOR_U[0] + 0.5, V1.PL["w"][0] + 1.0))
    # the way from the planter gap to the door stays free: no footprint in the door's corridor (19 px wide)
    lo, hi = V1.DOOR_U[0] + 0.5, V1.DOOR_U[1] - 0.5
    for p in props:
        if p["kind"] == "counter" or p["collision_polygon_local"] is None:
            continue
        node = np.array(p["node_pos_game_px"], float)
        for q in p["collision_polygon_local"]:
            g = node + np.array(q)
            u, w = float(g @ V1.EU), float(g @ V1.NV)
            assert not (lo < u < hi and V1.W1 < w < V1.PL["w"][1] + 2), f"{p['name']} blocks the door"
    (OUT / "uit_cafe_voi_props_v02.atlas.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")
    (OUT / "uit_cafe_voi_surroundings_v02.json").write_text(json.dumps(place, indent=2, ensure_ascii=False), encoding="utf-8")
    print("props atlas", size, "props", len(props), "canopies", len(canopies), "location", place["locations"])


if __name__ == "__main__":
    main()
