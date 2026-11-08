"""Tòa D v02: v01 geometry and shading, the Pixelorama touch-up overlay, and the upper layer split for Y-sort as PD-028
decides (same method as Tòa C's PD-026), packed in one atlas.

The owner approved v01 without changes (2026-11-08). touchup/building_d_touchup_v02.png (hand edits in
touchup/building_d_touchup_v02.pxo, layers base_generated + touchup; transparent = keep the generated pixel) is laid on
top, so re-running keeps the hand edits.

Regions (PD-028): `base` (the lower walls, z -2 so the apron decal at -3 stays under it, at the building pivot),
`upper_porch` (porch roof and posts, at the porch's front edge, so a player under the porch draws in front of the door
wall but behind the porch roof and posts), `upper_eNN` (the visible short end in 16 px rows, each at its front-most
point) and `upper_sNN` (16 px strips along D's long axis, each at the front-most point of the walls in the strip).
Outputs: ../export_draft/uit_building_d_v02.png + .atlas.json, touchup/building_d_generated_v02.png,
         ../review/building_d_v02_full_1x.png
Run from this folder: python building_d_v02.py
"""
import json, math
from pathlib import Path
import numpy as np
from PIL import Image

import building_d_v01 as V1
from building_kit.upl_pixel import P, save, from_rgba, to_rgba        # noqa: E402 (path set by building_d_v01)
from building_kit.helpers import pack, fill_labels                    # noqa: E402

HERE = Path(__file__).resolve().parent
OUT, REV, TOUCH = HERE.parent / "export_draft", HERE.parent / "review", HERE / "touchup"
STEP = 16
EU, NV = V1.EU, V1.NV
PORCH_KINDS = ("porch_top", "porch_edge", "post", "post_top")


def _front_most(poly, lo, hi, axis):
    """Max-y point of polygon `poly` restricted to lo <= p.axis <= hi (vertices plus edge crossings)."""
    pts = []
    for p, q in zip(poly, poly[1:] + poly[:1]):
        p, q = np.array(p, float), np.array(q, float)
        sp, sq = p @ axis, q @ axis
        if lo <= sp <= hi:
            pts.append(p)
        for c in (lo, hi):
            if (sp - c) * (sq - c) < 0:
                pts.append(p + (q - p) * (c - sp) / (sq - sp))
    best = max(pts, key=lambda p: p[1])
    return [int(round(best[0])), int(round(best[1]))]


def render():
    zb, full, base, upper, (cx0, cy0) = V1.render()
    H, W = full.shape
    cr = lambda a: a[cy0:cy0 + H, cx0:cx0 + W]
    info = {"sid": cr(zb.sid), "wx": cr(zb.wx), "wy": cr(zb.wy)}
    info["porch"] = np.zeros((H, W), bool)
    for k in PORCH_KINDS:
        info["porch"] |= cr(zb.kind_mask(k))
    layer = np.where(base > 0, 1, np.where(upper > 0, 2, 0))
    return full, layer, info, (float(zb.x0 + cx0), float(zb.y0 + cy0))


def regions_for(full, layer, info):
    names, pivots = [], []

    def idx(name, pivot):
        if name not in names:
            names.append(name); pivots.append(pivot)
        return names.index(name)

    lab = np.full(full.shape, -1, int)
    has = info["sid"] >= 0
    u = info["wx"] * EU[0] + info["wy"] * EU[1]
    w = info["wx"] * NV[0] + info["wy"] * NV[1]
    up = layer == 2
    porch = up & info["porch"]
    lab[porch] = idx("upper_porch", _front_most(V1.PORCH, -1e9, 1e9, EU))
    end = up & has & (lab < 0) & (u < V1.U0 + 6)
    for j in range(int(math.ceil((V1.W1 - V1.W0 + 2 * V1.OVERHANG) / STEP))):
        lo, hi = V1.W0 - V1.OVERHANG + j * STEP, V1.W0 - V1.OVERHANG + (j + 1) * STEP
        m = end & (w >= lo) & (w < hi)
        if m.any():
            g = EU * V1.U0 + NV * min(hi, V1.W1)
            lab[m] = idx(f"upper_e{j:02d}", [int(round(float(g[0]))), int(round(float(g[1])))])
    rest = up & has & (lab < 0)
    u_lo, u_hi = V1.U0 - V1.OVERHANG, V1.U1 + V1.OVERHANG
    for i in range(int(math.ceil((u_hi - u_lo) / STEP)) + 1):
        lo, hi = u_lo + i * STEP, u_lo + (i + 1) * STEP
        m = rest & (u >= lo) & (u < hi)
        if m.any():
            lab[m] = idx(f"upper_s{i:02d}", _front_most(V1.WALLS, max(lo, V1.U0), min(hi, V1.U1), EU))
    lab = fill_labels(lab, up, rounds=16)
    stray = up & (lab < 0)
    assert not stray.any(), f"{int(stray.sum())} upper pixels without a region"
    return lab, names, pivots


def main():
    full, layer, info, (ox, oy) = render()
    TOUCH.mkdir(exist_ok=True)
    save(full, TOUCH / "building_d_generated_v02.png")
    n_touch = 0
    tp = TOUCH / "building_d_touchup_v02.png"
    if tp.exists():
        t = from_rgba(Image.open(tp))
        assert t.shape == full.shape, f"touch-up canvas {t.shape} != {full.shape}"
        tm = t > 0
        new = tm & (layer == 0)
        full = full.copy(); full[tm] = t[tm]
        layer = layer.copy(); layer[new] = 2
        n_touch = int(tm.sum())
    lab, names, pivots = regions_for(full, layer, info)
    regions, nodes = {"base": np.where(layer == 1, full, 0).astype(np.uint8)}, {"base": (V1.PIVOT, (0, 0))}
    for k, name in enumerate(names):
        a = np.where(lab == k, full, 0).astype(np.uint8)
        ys, xs = np.nonzero(a)
        rx0, ry0 = xs.min(), ys.min()
        regions[name] = a[ry0:ys.max() + 1, rx0:xs.max() + 1]
        nodes[name] = (pivots[k], (int(rx0), int(ry0)))
    atlas, rects = pack(regions, min_width=512)
    size = save(atlas, OUT / "uit_building_d_v02.png")
    meta = {"asset": "uit_building_d_v02", "texture": "uit_building_d_v02.png", "size": list(size),
            "decision": "PD-028: base under the player (z_index -2, over the apron decal at -3); the porch as its own "
                        "region at its front edge; 16 px rows on the visible short end and 16 px strips along the long "
                        "axis, each at its front-most ground point",
            "sprite_top_left_game_px": [ox, oy], "touchup_pixels": n_touch, "regions": {}}
    for n in ["base"] + sorted(names):
        pivot, (sx, sy) = nodes[n]
        gx, gy = ox + sx, oy + sy
        meta["regions"][n] = {"region": rects[n], "node_pos_game_px": pivot,
                              "offset": [int(gx - pivot[0]), int(gy - pivot[1])], "z_index": -2 if n == "base" else 0}
    (OUT / "uit_building_d_v02.atlas.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")
    re = np.zeros_like(full)
    for n, r in meta["regions"].items():
        x, y, w, h = r["region"]
        px0 = int(r["node_pos_game_px"][0] + r["offset"][0] - ox)
        py0 = int(r["node_pos_game_px"][1] + r["offset"][1] - oy)
        src = atlas[y:y + h, x:x + w]
        dst = re[py0:py0 + h, px0:px0 + w]
        dst[src > 0] = src[src > 0]
    assert np.array_equal(re, full), "atlas regions do not rebuild the sprite"
    to_rgba(np.where(full > 0, full, P["n1"]).astype(np.uint8)).save(REV / "building_d_v02_full_1x.png")
    print("atlas", size, "regions", len(meta["regions"]), "touch-up pixels", n_touch, "sprite", full.shape[::-1],
          "top-left", (ox, oy))


if __name__ == "__main__":
    main()
