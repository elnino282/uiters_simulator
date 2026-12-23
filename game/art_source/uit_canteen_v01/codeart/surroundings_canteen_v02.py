"""Nhà ăn v02 surroundings: one props atlas and the placement layout used by main.tscn, the review and the test.

- uit_canteen_props_v02.png (+ .atlas.json): the v01 apron decal (region `apron`, z -3 under the building base at -2),
  the walkway roof (region `walkway_roof`, z 1 under a CanopyFade, PD-027), the arch legs, the easel and the two step
  cheeks (Y-sorted props at their ground points, each a StaticBody2D with a small footprint).
  The apron's coloured patches south-west of the small drum (model marking court_marking_164e8dea, purpose unknown)
  and the paver strips between them are erased here: they read as a second court beside the basketball court (owner,
  2026-12-09). surroundings_canteen_v01.py still draws them; it needs the Blender context to run.
- uit_canteen_surroundings_v02.json: the decal, the roof and its fade area, the props with collision polygons, the
  railing collision runs (thin bands along the drawn railing, so the player cannot walk through it), the reused trees,
  the location anchor loc_nha_an_door and the Interactable door_nha_an.
Run from this folder after building_canteen_v01.py and surroundings_canteen_v01.py:  python surroundings_canteen_v02.py
"""
import json, math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

import building_canteen_v01 as V1
from building_kit.upl_pixel import save, from_rgba                     # noqa: E402
from building_kit.helpers import pack, rdp                             # noqa: E402

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "export_draft"
LEG_FOOT = [(-1.5, -2.5), (1.5, -2.5), (1.5, 0.5), (-1.5, 0.5)]
EASEL_FOOT = [(-4.0, -3.0), (4.0, -3.0), (4.0, 1.0), (-4.0, 1.0)]
# Ground v02 marking court_marking_164e8dea (game px; hidden in main.tscn) with its north-west end 4 px further out,
# where the patch outline runs past it. The apron is cleared PATCH_GROW px round it: more would cut the lily bed's edge.
PATCH = [(-1752.9, -2177.7), (-1701.9, -2231.7), (-1562.0, -2098.0), (-1613.0, -2044.5)]
PATCH_GROW = 3


def load(name):
    return from_rgba(Image.open(OUT / name))


def without_patch(apron, origin):
    """The apron with the pixels in and PATCH_GROW px round PATCH made transparent; `origin` is its top-left (game px)."""
    mask = Image.new("L", apron.shape[::-1], 0)
    ring = [(x - origin[0], y - origin[1]) for x, y in PATCH]
    ImageDraw.Draw(mask).polygon(ring, fill=255)
    ImageDraw.Draw(mask).line(ring + ring[:1], fill=255, width=2 * PATCH_GROW + 1, joint="curve")
    out = apron.copy()
    out[np.asarray(mask) > 0] = 0
    return out


def without_stray_fence_noise(apron):
    """Trim the 34 broken 1-4 px curb-sliver clusters, their floating ends, and two exterior gravel sprays."""
    out = apron.copy()
    # 1. Remove the two noisy turf/gravel spray strips outside the curved fence ends (preserving solid tile walkways).
    out[320:375, 50:82] = 0
    for y in range(430, 500):
        x_end = min(232, int(185 + (y - 430) * 0.72))
        if y >= 480:
            x_end = min(x_end, 229 if y < 487 else 227)
        out[y, 150:x_end] = 0
    # 2. Remove the broken 1-4 px curb-sliver line along (88..185, 328..423).
    out[328:423, 88:185] = 0
    return out


def ipt(p):
    return [int(round(float(p[0]))), int(round(float(p[1])))]


def railing_runs():
    """Runs of the drawn railing (same rule as building_canteen_v01.railing), as game px polylines."""
    walk = V1.offset_polygon(V1.WALKWAY, 6)
    from building_kit.solids import inside
    front_y = min(c[1] for c, _ in V1.DRUMS.values()) - 10
    runs, cur = [], []
    m = len(V1.RING)
    for i in range(m):
        p, q = np.array(V1.RING[i]), np.array(V1.RING[(i + 1) % m])
        L = float(np.hypot(*(q - p)))
        n = np.array([-(q - p)[1], (q - p)[0]]) / max(L, 1e-9)
        ok = n[1] >= 0.15 and min(p[1], q[1]) >= front_y
        mid = (p + q) / 2
        ok = ok and not bool(inside(np.array([mid[0]]), np.array([mid[1]]), walk)[0])
        if ok:
            if not cur:
                cur = [tuple(p)]
            cur.append(tuple(q))
        elif cur:
            runs.append(cur); cur = []
    if cur:
        runs.append(cur)
    return [rdp(r, 0.5) for r in runs if len(r) >= 2]


def band(poly, half=1.0):
    """Closed thin polygon around an open polyline."""
    pts = np.array(poly, float)
    left, right = [], []
    for i, p in enumerate(pts):
        a = pts[max(i - 1, 0)]; b = pts[min(i + 1, len(pts) - 1)]
        d = b - a; d /= max(np.linalg.norm(d), 1e-9)
        n = np.array([-d[1], d[0]])
        left.append(p + n * half); right.append(p - n * half)
    return left + right[::-1]


def with_plinth_contact_shadow(apron: np.ndarray, origin) -> np.ndarray:
    """Add a subtle 1-2 px baked ambient occlusion rim where Nhà Ăn's front plinth meets the light apron tiles."""
    from building_kit.upl_pixel import P
    from building_kit.solids import edge_distance
    out = apron.copy()
    h, w = out.shape
    xs = origin[0] + np.arange(w)[None, :] + 0.5
    ys = origin[1] + np.arange(h)[:, None] + 0.5
    d = edge_distance(xs, ys, V1.WALLS)
    # Apply subtle grounding shadow only on existing light paver tiles (n4/n3) within 2.0 px outside plinth foot
    near = (d >= 0.0) & (d < 2.2)
    out[near & (out == P["n4"])] = P["n3"]
    out[near & (out == P["n3"]) & (d < 1.3)] = P["n2"]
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
    baseline_props_path = OUT / "uit_canteen_props_v02.atlas.json"
    baseline_props = json.loads(baseline_props_path.read_text(encoding="utf-8")) if baseline_props_path.exists() else None
    s1 = json.loads((OUT / "uit_canteen_surroundings_v01.json").read_text(encoding="utf-8"))
    wk = json.loads((OUT / "uit_canteen_walkway_v01.json").read_text(encoding="utf-8"))
    patlas = load(wk["props_atlas"])
    apron = with_plinth_contact_shadow(
        without_stray_fence_noise(
            without_patch(load(s1["decals"][0]["texture"]), s1["decals"][0]["node_pos_game_px"])
        ),
        s1["decals"][0]["node_pos_game_px"],
    )
    regions = {"apron": apron, "walkway_roof": load(wk["roof"]["texture"])}
    for n, r in wk["props"].items():
        if "region" in r:
            x, y, w, h = r["region"]
            regions[n] = patlas[y:y + h, x:x + w]
    atlas, rects = _pack_props_preserving_slots(regions, baseline_props)
    size = save(atlas, OUT / "uit_canteen_props_v02.png")
    assets_dst = V1.ROOT / "game/assets/campus/nha_an/uit_canteen_props_v02.png"
    if assets_dst.parent.exists():
        save(atlas, assets_dst)
    meta = {"asset": "uit_canteen_props_v02", "texture": "uit_canteen_props_v02.png", "size": list(size),
            "regions": {n: {"region": r} for n, r in rects.items()}}

    cheeks = {"cheek_ne": V1.CHEEKS[0], "cheek_sw": V1.CHEEKS[1]}
    props = []
    for n in sorted(k for k in wk["props"] if "region" in wk["props"][k]):
        r = wk["props"][n]
        node = r["node_pos_game_px"]
        if n.startswith("leg"):
            foot = LEG_FOOT
        elif n == "easel":
            foot = EASEL_FOOT
        else:
            foot = [(round(x - node[0], 1), round(y - node[1], 1)) for x, y in cheeks[n]]
        props.append({"name": n, "region": n, "node_pos_game_px": node, "offset": r["offset"], "z_index": 0,
                      "collision_polygon_local": [list(p) for p in foot]})
    rails = []
    for k, run in enumerate(railing_runs()):
        origin = ipt(run[0])
        rails.append({"name": f"rail_{k}", "node_pos_game_px": origin,
                      "collision_polygon_local": [[round(x - origin[0], 1), round(y - origin[1], 1)] for x, y in band(run)]})
    door = s1["locations"]["loc_nha_an_door"]
    place = {"asset": "uit_canteen_surroundings_v02", "pivot_game_px": V1.PIVOT,
             "props_atlas": "uit_canteen_props_v02.atlas.json",
             "decals": [{"name": "Apron", "region": "apron", "node_pos_game_px": s1["decals"][0]["node_pos_game_px"],
                         "offset": [0, 0], "z_index": -3}],
             "walkway_roof": {"region": "walkway_roof", "node_pos_game_px": wk["roof"]["node_pos_game_px"], "z_index": 1,
                              "fade_area_game_px": wk["roof"]["fade_area_game_px"], "faded_alpha": 0.35,
                              "fade_seconds": 0.2},
             "props": props, "railing": rails,
             "reused": s1["reused"], "locations": s1["locations"],
             "interactables": {"door_nha_an": dict(s1["interactables"]["door_nha_an"], prompt="Vào Nhà ăn",
                                                   dialogue_id="nha_an_preparing")},
             "not_placed": s1["not_placed"]}
    # nothing may block the way from the pavement to the entrance and on into the walkway
    d = np.array(door, float)
    for p in props:
        g = np.array(p["node_pos_game_px"], float)
        ds, dt = float((g - V1.A) @ V1.AX), float((g - V1.A) @ V1.NV) / (V1.WID / 2)
        assert not (ds > V1.LEN - 30 and abs(dt) < 0.4), f"prop blocks the middle of the walkway mouth: {p['name']}"
    assert float(np.hypot(*(d - np.array(V1.wk(V1.LEN + V1.STEP_RUN + 10, 0))))) < 1.0
    (OUT / "uit_canteen_props_v02.atlas.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")
    (OUT / "uit_canteen_surroundings_v02.json").write_text(json.dumps(place, indent=2, ensure_ascii=False), encoding="utf-8")
    print("props atlas", size, "props", len(props), "railing runs", len(rails),
          [len(r["collision_polygon_local"]) for r in rails], "door", door)


if __name__ == "__main__":
    main()
