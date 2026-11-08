"""Tòa B v02: v01 render + Pixelorama touch-up overlay, split into base + one upper per block (PD-024), packed in one atlas.

Inputs:  building_b_v01.py (geometry, shading), touchup/building_b_touchup_v02.png (hand edits, same 575x814 canvas;
         transparent = keep the generated pixel). Re-running keeps the hand edits, as in uit_gate_v04/sign_v04.py.
Outputs: ../export_draft/uit_building_b_v02.png + uit_building_b_v02.atlas.json
         touchup/building_b_generated_v02.png (the untouched render, the `base_generated` layer in Pixelorama)
Atlas regions: `base` (drawn under the player, z -1) and `upper_b1`..`upper_b6`. Each region has the game position of
its node (the ground pivot: the building pivot for base, the block's front-most footprint point for an upper) and the
Sprite2D offset (`centered = false`) that puts the pixels where the v01 sprite had them.
Run from this folder: python building_b_v02.py
"""
import json, math
from pathlib import Path
import numpy as np

from modules.upl_pixel import P, save, from_rgba, to_rgba
import building_b_v01 as V1
from PIL import Image

HERE = Path(__file__).resolve().parent
OUT, REV, TOUCH = HERE.parent / "export_draft", HERE.parent / "review", HERE / "touchup"
GAP = 2                                                            # transparent gutter between atlas regions


def block_pivot(b):
    """Front-most (largest y) ground point of the block's annular sector, rounded to whole pixels."""
    best = None
    for i in range(0, 201):
        a = math.radians(b["a0"] + (b["a1"] - b["a0"]) * i / 200)
        for r in (V1.RI, V1.R):
            p = (V1.CX + r * math.cos(a), V1.CY + r * math.sin(a))
            if best is None or p[1] > best[1]:
                best = p
    return [round(best[0]), round(best[1])]


def render():
    """Generated full image, layer (1 base / 2 upper) and block index per pixel, cropped like v01."""
    zb = V1.build()
    img = V1.shade(zb)
    full, base, upper = V1.split(zb, img)
    layer = np.where(base > 0, 1, np.where(upper > 0, 2, 0))
    blk = np.where(zb.sid >= 0, zb.field("block", -1), -1).astype(int)
    ring = (full > 0) & (blk < 0)                                   # outline pixels: take a neighbour's block
    for dx, dy in ((-1, 0), (1, 0), (0, 1), (0, -1), (-1, -1), (1, 1), (1, -1), (-1, 1)):
        nb = np.roll(np.roll(blk, dy, 0), dx, 1)
        take = ring & (blk < 0) & (nb >= 0)
        blk[take] = nb[take]
    ys, xs = np.nonzero(full)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    c = lambda a: a[y0:y1, x0:x1].copy()
    return c(full), c(layer), c(blk), (float(zb.x0 + x0), float(zb.y0 + y0))


def apply_touchup(full, layer, blk):
    path = TOUCH / "building_b_touchup_v02.png"
    if not path.exists():
        return full, 0
    t = from_rgba(Image.open(path))
    assert t.shape == full.shape, f"touch-up canvas {t.shape} != {full.shape}"
    m = t > 0
    out = full.copy()
    out[m] = t[m]
    # new pixels on empty canvas take the layer and block of the nearest painted neighbour
    new = m & (layer == 0)
    for _ in range(3):
        for dx, dy in ((-1, 0), (1, 0), (0, 1), (0, -1)):
            nl, nb = np.roll(np.roll(layer, dy, 0), dx, 1), np.roll(np.roll(blk, dy, 0), dx, 1)
            take = new & (layer == 0) & (nl > 0)
            layer[take], blk[take] = nl[take], nb[take]
    return out, int(m.sum())


def pack(regions):
    """Shelf packing, widest-first. regions: name -> array. Returns atlas, name -> [x, y, w, h]."""
    order = sorted(regions, key=lambda n: (-regions[n].shape[0], n))
    max_w = max(1600, max(a.shape[1] for a in regions.values()))
    x = y = shelf_h = 0
    rects = {}
    for n in order:
        h, w = regions[n].shape
        if x + w > max_w:
            x, y, shelf_h = 0, y + shelf_h + GAP, 0
        rects[n] = [x, y, w, h]
        x += w + GAP
        shelf_h = max(shelf_h, h)
    W = max(r[0] + r[2] for r in rects.values())
    H = max(r[1] + r[3] for r in rects.values())
    atlas = np.zeros((H, W), np.uint8)
    for n, (rx, ry, w, h) in rects.items():
        atlas[ry:ry + h, rx:rx + w] = regions[n]
    return atlas, rects


def main():
    full, layer, blk, (ox, oy) = render()
    TOUCH.mkdir(exist_ok=True)
    save(full, TOUCH / "building_b_generated_v02.png")
    full, n_touch = apply_touchup(full, layer, blk)
    regions, nodes = {}, {}
    base = np.where(layer == 1, full, 0).astype(np.uint8)
    regions["base"], nodes["base"] = base, (V1.PIVOT, (0, 0))
    for k, b in enumerate(V1.BLOCKS):
        a = np.where((layer == 2) & (blk == k), full, 0).astype(np.uint8)
        ys, xs = np.nonzero(a)
        rx0, ry0 = xs.min(), ys.min()
        regions[f"upper_b{k + 1}"] = a[ry0:ys.max() + 1, rx0:xs.max() + 1]
        nodes[f"upper_b{k + 1}"] = (block_pivot(b), (int(rx0), int(ry0)))
    stray = (layer == 2) & (blk < 0) & (full > 0)
    assert not stray.any(), f"{int(stray.sum())} upper pixels without a block"
    atlas, rects = pack(regions)
    size = save(atlas, OUT / "uit_building_b_v02.png")
    meta = {"asset": "uit_building_b_v02", "texture": "uit_building_b_v02.png", "size": list(size),
            "decision": "PD-024: base under the player (z_index -1); one Y-sorted upper per block, each at its own ground pivot",
            "sprite_top_left_game_px": [ox, oy], "touchup_pixels": n_touch, "regions": {}}
    for n, (pivot, (sx, sy)) in nodes.items():
        gx, gy = ox + sx, oy + sy                                  # game px of the region's top-left
        meta["regions"][n] = {"region": rects[n], "node_pos_game_px": pivot,
                              "offset": [int(gx - pivot[0]), int(gy - pivot[1])],
                              "z_index": -1 if n == "base" else 0}
        if n != "base":
            k = int(n[-1]) - 1
            meta["regions"][n].update(block=k + 1, angle_deg=[V1.BLOCKS[k]["a0"], V1.BLOCKS[k]["a1"]])
    (OUT / "uit_building_b_v02.atlas.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")

    # check: re-assemble every region at its node position; must equal the touched-up full image
    re = np.zeros_like(full)
    for n, r in meta["regions"].items():
        x, y, w, h = r["region"]
        px0 = int(r["node_pos_game_px"][0] + r["offset"][0] - ox)
        py0 = int(r["node_pos_game_px"][1] + r["offset"][1] - oy)
        src = atlas[y:y + h, x:x + w]
        dst = re[py0:py0 + h, px0:px0 + w]
        dst[src > 0] = src[src > 0]
    assert np.array_equal(re, full), "atlas regions do not rebuild the sprite"
    to_rgba(np.where(full > 0, full, P["n1"]).astype(np.uint8)).save(REV / "building_b_v02_full_1x.png")
    print("atlas", size, "touch-up pixels", n_touch)
    for n, r in meta["regions"].items():
        print(n, r["region"], "node", r["node_pos_game_px"], "offset", r["offset"])


if __name__ == "__main__":
    main()
