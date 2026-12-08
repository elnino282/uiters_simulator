"""Tòa E v02: v01 geometry and shading with two generator changes, the Pixelorama touch-up overlay, and the upper layer
split for Y-sort as PD-025 decides, packed in one atlas.

Generator changes against v01 (owner's touch-up list, 2026-11-08):
- roof sign: the same 4x7 letters along the canopy edges, but each letter stays upright and sits on its own
  baseline, which steps down with the edge (fully sheared letters did not read at 1x); since 2026-12-08 light letters
  on a dark stepped plate, and the back row reads left to right like the front one (owner);
- spiral stair: the open part between the balustrade bands shows tread nosings and the centre post.
Then touchup/building_e_touchup_v02.png (hand edits in touchup/building_e_touchup_v02.pxo, same canvas; transparent =
keep the generated pixel) is laid on top, so re-running keeps the hand edits.

Regions (PD-025): `base` (podium storey, z -2 so the stair decal at -1 draws over it, at the building pivot), `upper_sNN` (16 px strips across the long axis,
each at the front-most point of the tower footprint in the strip), `upper_eNN` (the south-east face in 16 px rows,
each at its front-most point), `upper_spiral`, `upper_col1`..`upper_col6` (front-most points).
Outputs: ../export_draft/uit_building_e_v02.png + .atlas.json, touchup/building_e_generated_v02.png,
         ../review/building_e_v02_full_1x.png
Run from this folder: python building_e_v02.py
"""
import json, math, sys
from pathlib import Path
import numpy as np
from PIL import Image

import building_e_v01 as V1
from building_kit.upl_pixel import P, save, from_rgba, to_rgba        # noqa: E402 (path set by building_e_v01)
from building_kit.ramps import paint                                  # noqa: E402
from building_kit.helpers import tones, pack, fill_labels             # noqa: E402
from building_kit import sign_font                                    # noqa: E402

HERE = Path(__file__).resolve().parent
OUT, REV, TOUCH = HERE.parent / "export_draft", HERE.parent / "review", HERE / "touchup"
STEP = 16                                                             # strip / row width (plan px)
FONT = dict(space=2, slim_i=True)                                     # 2 px word gaps; room made by a 1 px I
EU, NV = V1.EU, V1.NV


# ---- generator changes ------------------------------------------------------------------------------------------
def _row(lay, ox, oy, side, key):
    """One sign row with upright letters on stepped baselines along a canopy edge: light letters on a dark plate that
    steps down with them (owner, chat 2026-12-08: the 1 px blue letters did not read on the ribbed canopy, and the
    145 px line leaves no room for 2 px strokes). Both rows read left to right: the back row is no longer mirrored."""
    a, b = V1._canopy_edge(side)
    slope = (b[1] - a[1]) / (b[0] - a[0])
    txt = V1.SIGN_TEXT
    width = sign_font.line_width(txt, **FONT)
    assert width <= b[0] - a[0] + 2, width
    span = V1.G["roof_signs"][key]
    mid = (span["from_game_px"][0] + span["to_game_px"][0]) / 2
    # keep 2 px clear of the canopy's first corner (the outline there merged with the T); may end 1 px past the edge
    x0 = math.floor(min(max(mid - width / 2, a[0] + 2), b[0] + 1 - width))
    z_base = V1.SIGN["z_px"][0]
    placed = []
    for lx, pts, w in sign_font.glyphs(txt, **FONT):
        X = x0 + lx - math.floor(ox)
        yb = a[1] + (x0 + lx + w / 2 - a[0]) * slope     # edge under the letter's centre
        top = math.floor(yb - (z_base + 6) - oy)
        placed.append((X, top, pts, w))
        lay[top - 4:top + 10, X - 1:X + w + 1] = P["cool1"]          # plate: marks reach y -3, the dot below y 8
    for X, top, pts, w in placed:
        for dx, dy in pts:
            lay[top + dy, X + dx] = P["n4"]


def sign_stepped(ox, oy, W, H):
    lay = np.zeros((H, W), np.uint8)
    _row(lay, ox, oy, -1, "back")
    _row(lay, ox, oy, +1, "front")
    return lay


def spiral_detail(zb, img):
    """Open part of the spiral stair: tread nosings every 4 px of the helix and the centre post seen through it."""
    m = zb.kind_mask("spiral")
    z = zb.wz
    nx, ny = zb.field("nx", 0.0), zb.field("ny", 0.0)
    tone = tones(nx, ny)
    hel = np.mod(z + np.degrees(np.arctan2(ny, nx)) / 360.0 * V1.PER, V1.PER)
    gap = m & (hel >= 13.5) & (z >= 2)
    paint(img, gap, "e_recess", tone)
    paint(img, gap & (np.mod(np.floor(hel), 4) == 0), "e_mullion", tone)              # tread nosings
    paint(img, gap & (np.mod(np.floor(hel), 4) == 1), "e_stone_dark", tone)
    post = gap & (np.abs(nx * EU[0] + ny * EU[1] - 0.0) < 0.12) & (np.abs(nx * NV[0] + ny * NV[1]) > 0.5)
    img[post] = P["n2"]                                                                 # centre post


# ---- PD-025 regions ---------------------------------------------------------------------------------------------
def _front_most(poly, lo, hi, axis, extra=None):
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
    if extra is not None:
        pts = [p for p in pts if extra(p)]
    best = max(pts, key=lambda p: p[1])
    return [int(round(best[0])), int(round(best[1]))]


def render():
    zb, full, base, upper, (cx0, cy0) = V1.render(sign_fn=sign_stepped, post_shade=spiral_detail)
    H, W = full.shape
    cr = lambda a: a[cy0:cy0 + H, cx0:cx0 + W]
    info = {"sid": cr(zb.sid), "wx": cr(zb.wx), "wy": cr(zb.wy), "nx": cr(zb.field("nx", 0.0)),
            "ny": cr(zb.field("ny", 0.0)), "part": cr(zb.field("part", -1)).astype(int)}
    for k in ("tower", "spiral", "spiral_top", "column", "column_top"):
        info[k] = cr(zb.kind_mask(k))
    layer = np.where(base > 0, 1, np.where(upper > 0, 2, 0))
    return full, layer, info, (float(zb.x0 + cx0), float(zb.y0 + cy0))


def regions_for(full, layer, info):
    """Label every upper pixel with a region name; returns (label array of indices, names, pivots)."""
    tw = V1.poly("tower")
    twa = np.array(tw)
    u_min, u_max = float((twa @ EU).min()), float((twa @ EU).max())
    v_min, v_max = float((twa @ NV).min()), float((twa @ NV).max())
    names, pivots = [], []

    def idx(name, pivot):
        if name not in names:
            names.append(name); pivots.append(pivot)
        return names.index(name)

    lab = np.full(full.shape, -1, int)
    has = info["sid"] >= 0
    u = info["wx"] * EU[0] + info["wy"] * EU[1]
    v = info["wx"] * NV[0] + info["wy"] * NV[1]
    up = layer == 2
    sp = V1.SP
    spiral = up & (info["spiral"] | info["spiral_top"])
    lab[spiral] = idx("upper_spiral", [int(round(sp["center_game_px"][0])),
                                       int(round(sp["center_game_px"][1] + sp["radius_px"]))])
    cols = V1.SEC["pilotis"]["columns"]
    for k, c in enumerate(cols):
        m = up & (info["column"] | info["column_top"]) & (info["part"] == 10 + k)
        if m.any():
            lab[m] = idx(f"upper_col{k + 1}", [int(round(c["center_game_px"][0])),
                                               int(round(c["center_game_px"][1] + c["radius_px"]))])
    se = up & has & info["tower"] & ((info["nx"] * EU[0] + info["ny"] * EU[1]) > 0.9) & (u > u_max - 6) & (lab < 0)
    for j in range(int(math.ceil((v_max - v_min) / STEP))):
        lo, hi = v_min + j * STEP, v_min + (j + 1) * STEP
        m = se & (v >= lo) & (v < hi)
        if m.any():
            lab[m] = idx(f"upper_e{j:02d}", _front_most(tw, lo, hi, NV, extra=lambda p: p @ EU > u_max - 30))
    rest = up & has & (lab < 0)
    for i in range(int(math.ceil((u_max - u_min) / STEP)) + 1):
        lo, hi = u_min + i * STEP, u_min + (i + 1) * STEP
        m = rest & (u >= lo) & (u < hi)
        if m.any():
            lab[m] = idx(f"upper_s{i:02d}", _front_most(tw, max(lo, u_min), min(hi, u_max), EU))
    # pixels without a surface (outline, sign letters, rim) or out of range: the region of a labelled neighbour
    lab = fill_labels(lab, up, rounds=16)
    stray = up & (lab < 0)
    assert not stray.any(), f"{int(stray.sum())} upper pixels without a region"
    return lab, names, pivots


def main():
    full, layer, info, (ox, oy) = render()
    TOUCH.mkdir(exist_ok=True)
    save(full, TOUCH / "building_e_generated_v02.png")
    n_touch = 0
    tp = TOUCH / "building_e_touchup_v02.png"
    if tp.exists():
        t = from_rgba(Image.open(tp))
        assert t.shape == full.shape, f"touch-up canvas {t.shape} != {full.shape}"
        tm = t > 0
        new = tm & (layer == 0)
        full = full.copy(); full[tm] = t[tm]
        layer = layer.copy(); layer[new] = 2                         # hand pixels on empty canvas belong to upper
        n_touch = int(tm.sum())
    lab, names, pivots = regions_for(full, layer, info)

    regions, nodes = {}, {}
    regions["base"] = np.where(layer == 1, full, 0).astype(np.uint8)
    nodes["base"] = (V1.PIVOT, (0, 0))
    for k, name in enumerate(names):
        a = np.where(lab == k, full, 0).astype(np.uint8)
        ys, xs = np.nonzero(a)
        rx0, ry0 = xs.min(), ys.min()
        regions[name] = a[ry0:ys.max() + 1, rx0:xs.max() + 1]
        nodes[name] = (pivots[k], (int(rx0), int(ry0)))
    atlas, rects = pack(regions)
    size = save(atlas, OUT / "uit_building_e_v02.png")
    meta = {"asset": "uit_building_e_v02", "texture": "uit_building_e_v02.png", "size": list(size),
            "decision": "PD-025: base under the player (z_index -2, under the stair decal at -1); the upper layer in 16 px strips along the long axis, "
                        "16 px rows on the south-east face, the spiral stair and each column, each at its front-most "
                        "ground point",
            "sprite_top_left_game_px": [ox, oy], "touchup_pixels": n_touch, "regions": {}}
    for n in ["base"] + sorted(names):
        pivot, (sx, sy) = nodes[n]
        gx, gy = ox + sx, oy + sy
        meta["regions"][n] = {"region": rects[n], "node_pos_game_px": pivot,
                              "offset": [int(gx - pivot[0]), int(gy - pivot[1])], "z_index": -2 if n == "base" else 0}
    (OUT / "uit_building_e_v02.atlas.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")

    # check: every region at its node position rebuilds the touched-up sprite exactly
    re = np.zeros_like(full)
    for n, r in meta["regions"].items():
        x, y, w, h = r["region"]
        px0 = int(r["node_pos_game_px"][0] + r["offset"][0] - ox)
        py0 = int(r["node_pos_game_px"][1] + r["offset"][1] - oy)
        src = atlas[y:y + h, x:x + w]
        dst = re[py0:py0 + h, px0:px0 + w]
        dst[src > 0] = src[src > 0]
    assert np.array_equal(re, full), "atlas regions do not rebuild the sprite"
    to_rgba(np.where(full > 0, full, P["n1"]).astype(np.uint8)).save(REV / "building_e_v02_full_1x.png")
    print("atlas", size, "regions", len(meta["regions"]), "touch-up pixels", n_touch, "sprite", full.shape[::-1],
          "top-left", (ox, oy))


if __name__ == "__main__":
    main()
