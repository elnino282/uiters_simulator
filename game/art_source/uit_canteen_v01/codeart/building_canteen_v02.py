"""Nhà ăn v02: v01 geometry and shading, the Pixelorama touch-up overlay, and the upper layer split for Y-sort as PD-029
decides, packed in one atlas.

The owner approved v01 without changes (2026-11-09). Hand edits live in touchup/canteen_touchup_v02.pxo (Pixelorama,
layers base_generated + touchup + erase) and are exported as two PNGs on the sprite canvas, so re-running keeps them:
- touchup/canteen_touchup_v02.png: an opaque pixel replaces the generated one (new pixels go to the upper layer);
- touchup/canteen_erase_v02.png: an opaque pixel removes the generated one.

Regions (PD-029): `base` (plinth, lower walls, railing; z -2 so the apron decal at -3 stays under it, at the building
pivot) and `upper_cNN` (16 px screen columns of the rest, each at the front-most ground point of the walls and fins in
its column, so a player in front of a column is drawn over it and a player behind it under it).
Outputs: ../export_draft/uit_canteen_v02.png + .atlas.json, touchup/canteen_generated_v02.png,
         ../review/canteen_v02_full_1x.png
Run from this folder: python building_canteen_v02.py
"""
import json, math
from pathlib import Path
import numpy as np
from PIL import Image

import building_canteen_v01 as V1
from building_kit.upl_pixel import P, save, from_rgba, to_rgba        # noqa: E402 (path set by building_canteen_v01)
from building_kit.helpers import pack                                 # noqa: E402

HERE = Path(__file__).resolve().parent
OUT, REV, TOUCH = HERE.parent / "export_draft", HERE.parent / "review", HERE / "touchup"
STEP = 16


def front_most_in_columns(poly, x0, x1):
    """Max-y point of polygon `poly` with x0 <= x < x1 (vertices plus edge crossings of the column borders)."""
    pts = []
    for p, q in zip(poly, poly[1:] + poly[:1]):
        p, q = np.array(p, float), np.array(q, float)
        if x0 <= p[0] < x1:
            pts.append(p)
        for c in (x0, x1 - 1e-6):
            if (p[0] - c) * (q[0] - c) < 0:
                pts.append(p + (q - p) * (c - p[0]) / (q[0] - p[0]))
    if not pts:
        return None
    best = max(pts, key=lambda p: p[1])
    return [int(math.floor(best[0])), int(math.floor(best[1]))]


def render():
    zb, full, base, upper, (cx0, cy0) = V1.render()
    layer = np.where(base > 0, 1, np.where(upper > 0, 2, 0))
    return full, layer, (float(zb.x0 + cx0), float(zb.y0 + cy0))


def _pack_preserving_slots(regions: dict, baseline_atlas: dict):
    """Place each refined region inside its exact baseline slot [x, y, w, h] so main.tscn region_rects stay valid."""
    if not baseline_atlas:
        return pack(regions, min_width=512)
    bw, bh = baseline_atlas["size"]
    atlas = np.zeros((bh, bw), np.uint8)
    rects = {}
    for n, arr in regions.items():
        rx, ry, rw, rh = baseline_atlas["regions"][n]["region"]
        h, w = arr.shape
        assert h <= rh and w <= rw, f"Region {n} grew from {(rw, rh)} to {(w, h)}"
        atlas[ry:ry + h, rx:rx + w] = arr
        rects[n] = [rx, ry, rw, rh]
    return atlas, rects


def _clean_nw_rear_wall_sliver(full: np.ndarray, layer: np.ndarray) -> None:
    """Repair internal ledge ink pinholes/runs inside cream floor dividers and smooth the NW rear corner seam."""
    # 1. Remove horizontal dark ink/ink2 runs (1..10 px wide) trapped inside cream fascia ledges (above & below opaque)
    cream = (full == P["n4"]) | (full == P["n3"])
    dark = (full == P["ink"]) | (full == P["ink2"])
    H, W = full.shape
    for y in range(4, H - 4):
        x = 5
        while x < W - 5:
            if dark[y, x]:
                x0 = x
                while x < W - 5 and dark[y, x]:
                    x += 1
                run_len = x - x0
                # Check if flanked horizontally on both sides by cream and sandwiched between opaque ledge/wall/roof rows
                left_ok = cream[y, x0 - 1]
                right_ok = cream[y, x]
                above_ok = np.all(cream[y - 1, x0:x] | cream[y - 2, x0:x] | (full[y - 1, x0:x] == P["earth4"]) | (full[y - 1, x0:x] == P["earth3"]) | (full[y - 1, x0:x] == P["earth2"]) | (full[y - 1, x0:x] == P["cool3"]))
                below_ok = np.all(cream[y + 1, x0:x] | (full[y + 1, x0:x] == P["cool3"]) | (full[y + 1, x0:x] == P["cool2"]))
                # Exclude true architectural V-corners or steep structural steps
                is_ledge_band = np.any(cream[y - 1, x0:x]) and (np.any(cream[y + 1, x0:x]) or np.any(full[y + 1, x0:x] == P["cool3"]) or np.any(full[y + 1, x0:x] == P["cool2"]))
                if run_len <= 10 and left_ok and right_ok and above_ok and below_ok and is_ledge_band:
                    fill_col = full[y, x0 - 1]
                    full[y, x0:x] = fill_col
            else:
                x += 1

    # 2. Smooth internal NW rear corner ledge ink/wall glitches inside coping (never smear wall cool3 onto parapet)
    sub_f = full[24:96, 171:179]
    for y in range(sub_f.shape[0]):
        for x in range(1, sub_f.shape[1] - 1):
            is_parapet_row = (sub_f[y - 1, x] in (P["n4"], P["n3"]) or sub_f[min(y + 1, sub_f.shape[0] - 1), x] in (P["n4"], P["n3"]))
            if sub_f[y, x] in (P["ink"], P["ink2"], P["cool3"], P["cool2"]) and is_parapet_row and sub_f[y, x + 1] in (P["n4"], P["n3"]):
                if x >= 1 and sub_f[y, x - 1] in (P["ink"], P["ink2"], P["n4"], P["n3"]):
                    sub_f[y, x] = sub_f[y, x + 1]


def main():
    baseline_path = OUT / "uit_canteen_v02.atlas.json"
    baseline_atlas = json.loads(baseline_path.read_text(encoding="utf-8")) if baseline_path.exists() else None
    full, layer, (ox, oy) = render()
    TOUCH.mkdir(exist_ok=True)
    save(full, TOUCH / "canteen_generated_v02.png")
    n_touch = 0
    tp = TOUCH / "canteen_touchup_v02.png"
    full, layer = full.copy(), layer.copy()
    if tp.exists():
        t = from_rgba(Image.open(tp))
        assert t.shape == full.shape, f"touch-up canvas {t.shape} != {full.shape}"
        tm = t > 0
        # Preserve walkway-join silhouette touchups carefully
        new = tm & (layer == 0)
        full[tm] = t[tm]
        layer[new] = 2
        n_touch = int(tm.sum())
    ep = TOUCH / "canteen_erase_v02.png"
    if ep.exists():
        e = from_rgba(Image.open(ep)) > 0
        assert e.shape == full.shape, f"erase canvas {e.shape} != {full.shape}"
        full[e] = 0
        layer[e] = 0
        n_touch += int(e.sum())

    _clean_nw_rear_wall_sliver(full, layer)

    walls = V1.offset_polygon(V1.WALLS, V1.FIN_OUT)
    regions = {"base": np.where(layer == 1, full, 0).astype(np.uint8)}
    nodes = {"base": (V1.PIVOT, (0, 0))}
    up = np.where(layer == 2, full, 0).astype(np.uint8)
    for c0 in range(0, up.shape[1], STEP):
        a = up[:, c0:c0 + STEP]
        if not a.any():
            continue
        gx0 = int(ox) + c0
        pivot = front_most_in_columns(walls, gx0, gx0 + a.shape[1])
        if pivot is None:                                   # fin pixels just outside the walls: use the neighbour column
            pivot = front_most_in_columns(walls, gx0 - STEP, gx0 + a.shape[1] + STEP)
        ys, xs = np.nonzero(a)
        name = f"upper_c{c0 // STEP:02d}"
        if baseline_atlas and name in baseline_atlas["regions"]:
            br = baseline_atlas["regions"][name]
            bx0 = int(br["node_pos_game_px"][0] + br["offset"][0] - ox)
            by0 = int(br["node_pos_game_px"][1] + br["offset"][1] - oy)
            bw, bh = br["region"][2], br["region"][3]
            regions[name] = up[by0:by0 + bh, bx0:bx0 + bw]
            nodes[name] = (pivot, (bx0, by0))
        else:
            regions[name] = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
            nodes[name] = (pivot, (c0 + int(xs.min()), int(ys.min())))
    if baseline_atlas and "base" in baseline_atlas["regions"]:
        br = baseline_atlas["regions"]["base"]
        regions["base"] = regions["base"][:br["region"][3], :br["region"][2]]
    atlas, rects = _pack_preserving_slots(regions, baseline_atlas)
    size = save(atlas, OUT / "uit_canteen_v02.png")
    assets_dst = V1.ROOT / "game/assets/campus/buildings/uit_canteen_v02.png"
    if assets_dst.parent.exists():
        save(atlas, assets_dst)
    meta = {"asset": "uit_canteen_v02", "texture": "uit_canteen_v02.png", "size": list(size),
            "decision": "PD-029: base under the player (z_index -2, over the apron decal at -3); the upper layer in 16 px "
                        "screen columns, each at the front-most ground point of the walls in its column",
            "sprite_top_left_game_px": [ox, oy], "touchup_pixels": n_touch, "regions": {}}
    for n in ["base"] + sorted(k for k in regions if k != "base"):
        pivot, (sx, sy) = nodes[n]
        gx, gy = ox + sx, oy + sy
        meta["regions"][n] = {"region": rects[n], "node_pos_game_px": pivot,
                              "offset": [int(gx - pivot[0]), int(gy - pivot[1])], "z_index": -2 if n == "base" else 0}
    (OUT / "uit_canteen_v02.atlas.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")
    re = np.zeros_like(full)
    for n, r in meta["regions"].items():
        x, y, w, h = r["region"]
        px0 = int(r["node_pos_game_px"][0] + r["offset"][0] - ox)
        py0 = int(r["node_pos_game_px"][1] + r["offset"][1] - oy)
        src = atlas[y:y + h, x:x + w]
        dst = re[py0:py0 + h, px0:px0 + w]
        dst[src > 0] = src[src > 0]
    assert np.array_equal(re, full), "atlas regions do not rebuild the sprite"
    to_rgba(np.where(full > 0, full, P["n1"]).astype(np.uint8)).save(REV / "canteen_v02_full_1x.png")
    print("atlas", size, "regions", len(meta["regions"]), "touch-up pixels", n_touch, "sprite", full.shape[::-1],
          "top-left", (ox, oy))


if __name__ == "__main__":
    main()
