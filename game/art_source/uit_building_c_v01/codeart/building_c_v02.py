"""Tòa C v02: v01 geometry and shading with the generator changes below, the Pixelorama touch-up overlay, and the upper
layer split for Y-sort as PD-026 decides (same method as Tòa E's PD-025), packed in one atlas.

Generator changes against v01 (owner's touch-up list, 2026-11-08):
- lobby loggias (floors 2-3, north face): a low railing with clear balusters, the inner wall with doors behind it and a
  shadow under the slab above;
- open lobby: a light tiled floor, light from the open south side between the far pillars, a shadow beside each pillar;
- galleries round the courtyards: a lighter corridor (n2), doors with blue frames, a white railing with wider balusters;
- red-orange roofs: even tile courses along the long axis with staggered joints instead of speckle;
- a few air-conditioner units on the sun hoods of floors 1-2 (360 'Sân trước tòa C'), picked by a fixed hash;
- no hood on a partial bay narrower than half a bay at a block end (its fins stuck out past the gable).
Then touchup/building_c_touchup_v02.png (hand edits in touchup/building_c_touchup_v02.pxo, same canvas; transparent =
keep the generated pixel) is laid on top, so re-running keeps the hand edits.

Regions (PD-026): `base` (ground-floor storey, z -2 so the apron decal at -3 stays under it, at the building pivot),
`upper_sNN` (16 px strips across the long axis, each at the front-most point of the building in the strip) and
`upper_wNN` (the west end of the west block in 16 px rows, each at its front-most point).
Outputs: ../export_draft/uit_building_c_v02.png + .atlas.json, touchup/building_c_generated_v02.png,
         ../review/building_c_v02_full_1x.png
Run from this folder: python building_c_v02.py
"""
import json, math
from pathlib import Path
import numpy as np
from PIL import Image

import building_c_v01 as V1
from building_kit.upl_pixel import P, save, from_rgba, to_rgba, hash01   # noqa: E402 (path set by building_c_v01)
from building_kit.ramps import paint                                      # noqa: E402
from building_kit.helpers import tones, pack, fill_labels                 # noqa: E402

HERE = Path(__file__).resolve().parent
OUT, REV, TOUCH = HERE.parent / "export_draft", HERE.parent / "review", HERE / "touchup"
STEP = 16                                                                 # strip / row width (plan px)
EU, NV = V1.EU, V1.NV
BLOCKS = V1.WINGS + [V1.LOBBY, V1.WEST] + V1.TOWERS                       # solids that stand on the ground


# ---- generator changes ------------------------------------------------------------------------------------------
def v02_shade(zb, img):
    from building_kit.solids import edge_distance
    z, gx, gy = zb.wz, zb.wx, zb.wy
    nx, ny = zb.field("nx", 0.0), zb.field("ny", 0.0)
    tone = tones(nx, ny)
    u = gx * EU[0] + gy * EU[1]
    v = gx * NV[0] + gy * NV[1]
    facing_n = (nx * NV[0] + ny * NV[1]) > 0.9
    facing_w = (nx * EU[0] + ny * EU[1]) < -0.9
    s = np.where(facing_n, u, v)
    touched = np.zeros(img.shape, bool)

    # lobby loggias: railing rows 3-10 of each storey, inner wall with doors above, shadow under the next slab
    m = zb.kind_mask("lobby")
    cols = sorted({round(p["center_uv"][0]) for p in V1.PILOTIS})
    near_col = np.zeros(m.shape, bool)
    for cu in cols + list(V1.LOBBY["u"]):
        near_col |= np.abs(u - cu) < 3.5
    rz = np.mod(z - V1.GF, V1.PER)
    open_ = m & facing_n & ~near_col & (z >= V1.GF + 3) & (z < V1.SLABS[-1]) & (rz >= 3)
    paint(img, open_, "c_white_dark", tone)                                   # inner wall
    door = open_ & (rz >= 11) & (rz < 27) & (np.mod(np.floor(u), 19) >= 6) & (np.mod(np.floor(u), 19) < 13)
    paint(img, door, "c_hood", tone)
    paint(img, door & ((np.mod(np.floor(u), 19) == 6) | (np.mod(np.floor(u), 19) == 12)), "c_wall_dark", tone)
    paint(img, open_ & (rz >= 27), "c_void", tone)                            # shadow under the slab above
    rail = open_ & (rz < 11)
    paint(img, rail, "c_void", tone)
    paint(img, rail & ((np.floor(rz) == 10) | (np.floor(rz) == 3)), "c_white", tone)
    paint(img, rail & (np.mod(np.floor(u), 4) == 0), "c_white", tone)          # balusters
    touched |= open_

    # open lobby: light tiled floor, light from the open south side between the far pillars, pillar shadows
    lin = zb.kind_mask("lobby_in")
    paint(img, lin, "c_void", tone)
    far_light = lin & (z >= 3) & (z < V1.GF - 4) & (np.mod(u - cols[0], 38.5) >= 6) & (np.mod(u - cols[0], 38.5) < 33)
    paint(img, far_light, "c_stone_dark", tone)
    paint(img, far_light & (z >= 3) & (z < 6), "c_stone", tone)
    floor = lin & (z < 3)
    img[floor] = P["n3"]
    img[floor & (np.mod(np.floor(u), 8) == 0)] = P["n2"]
    shadow = np.zeros(lin.shape, bool)
    for cu in cols:
        shadow |= (u >= cu + 2.5) & (u < cu + 5)
    paint(img, lin & shadow, "c_void", tone)
    img[zb.kind_mask("lobby_in_top")] = P["n1"]
    touched |= lin

    # galleries: lighter corridor, blue-framed doors, white railing with wider balusters, slab edges
    m = zb.kind_mask("gallery")
    for k, base in enumerate([0] + V1.SLABS[:-1]):
        top = V1.SLABS[k]
        band = m & (z >= base) & (z < top)
        rel = np.floor(z - base)
        h = top - base
        # rel = height above this storey's floor: slab edge at the bottom, railing on it, doors behind, ceiling shadow
        img[band] = P["n2"]
        dp = np.mod(s, V1.PITCH / 2)
        door = band & (dp >= 3) & (dp < 11) & (rel >= 3) & (rel < 25)
        paint(img, door, "c_hood", tone)
        paint(img, door & ((dp < 4) | (dp >= 10) | (rel == 24)), "c_wall_dark", tone)
        paint(img, band & (rel >= h - 2), "c_void", tone)
        railing = band & (rel >= 3) & (rel <= 11)
        paint(img, railing & (rel == 11), "c_white", tone)
        paint(img, railing & (rel < 11) & (np.mod(np.floor(s), 4) == 0), "c_white", tone)
        paint(img, band & (rel < 3), "c_slab", tone)
        paint(img, band & (rel == 2), "c_white_dark", tone)
        touched |= band
    paint(img, m & (z < 1.5), "c_wall_dark", tone)

    # red-orange terracotta roofs: clean sculpted courses, sunlit tile glints & NW parapet shadow
    for kind, poly in (("lobby_roof", V1.rect(V1.LOBBY)), ("west_roof", V1.rect(V1.WEST))):
        mk = zb.kind_mask(kind)
        from building_kit.solids import edge_distance
        dist = edge_distance(gx, gy, poly)
        lit = np.zeros(mk.shape, bool)
        best = np.full(mk.shape, np.inf)
        for (ax, ay), (bx, by) in zip(poly, poly[1:] + poly[:1]):
            L = math.hypot(bx - ax, by - ay) or 1e-9
            enx, eny = -(by - ay) / L, (bx - ax) / L
            d = edge_distance(gx, gy, [(ax, ay), (bx, by)])
            closer = d < best
            best = np.where(closer, d, best)
            lit = np.where(closer, (enx * V1.LIGHT[0] + eny * V1.LIGHT[1]) > 0, lit)
        body = mk & (dist >= 2.0)
        img[body] = P["warm2"]
        v_mod = np.mod(np.floor(v), 5)
        img[body & (v_mod == 0)] = P["warm1"]
        # Crisp warm3 sunlit terracotta glint only along exposed NW tile edge (no mid-roof diagonal cut!)
        if body.any():
            img[body & (v_mod == 1) & (dist < 10.0) & lit] = P["warm3"]
        # Staggered vertical terracotta joints every 10 px cleanly (2 px tall segments)
        course = np.floor(v / 5)
        joint = np.mod(np.floor(u) + 5 * np.mod(course, 2), 10) == 0
        img[body & joint & ((v_mod == 2) | (v_mod == 3))] = P["warm1"]
        # Crisp NW inner parapet cast shadow + subtle dark rim
        img[body & (dist < 4.2) & lit] = P["earth1"]
        img[body & (dist < 2.8) & ~lit] = P["warm1"]
        # Clean coping on red-orange blocks
        cap = mk & (dist < 2.0)
        img[cap] = np.where(lit[cap], P["n4"], P["n3"])
        touched |= mk

    # flat concrete wing roofs & tower roofs: remove random 1 px speckles, add crisp expansion seams & NW parapet shadow
    from building_kit.solids import edge_distance
    for kind, poly_list in (("roof", [V1.rect(r) for r in V1.WINGS]),
                            ("tower_roof", [V1.rect(r) for r in V1.TOWERS])):
        mk = zb.kind_mask(kind)
        if not mk.any():
            continue
        dist = np.full(mk.shape, np.inf)
        lit = np.zeros(mk.shape, bool)
        for pl in poly_list:
            for (ax, ay), (bx, by) in zip(pl, pl[1:] + pl[:1]):
                L = math.hypot(bx - ax, by - ay) or 1e-9
                enx, eny = -(by - ay) / L, (bx - ax) / L
                d = edge_distance(gx, gy, [(ax, ay), (bx, by)])
                closer = d < dist
                dist = np.where(closer, d, dist)
                lit = np.where(closer, (enx * V1.LIGHT[0] + eny * V1.LIGHT[1]) > 0, lit)
        img[mk] = P["n3"]
        well = mk & (dist >= 4.5)
        seam_u = (np.mod(np.floor(u), 44) == 0) & (np.mod(np.floor(v), 2) == 0)
        seam_v = (np.mod(np.floor(v), 36) == 0) & (np.mod(np.floor(u), 2) == 0)
        img[well & (seam_u | seam_v)] = P["n2"]
        img[mk & (dist >= 2.0) & (dist < 4.5) & lit] = P["n2"]
        img[mk & (dist >= 2.0) & (dist < 2.9) & lit] = P["n1"]
        cap = mk & (dist < 2.0)
        img[cap] = np.where(lit[cap], P["n4"], P["n3"])
        touched |= mk

    # calm courtyard grass noise (clustered soft tufts instead of random static)
    ym = zb.kind_mask("yard")
    if ym.any():
        img[ym] = P["veg2"]
        tuft = (hash01(np.floor(u / 3), np.floor(v / 3), 4) < 0.09) & (np.mod(np.floor(u + v), 3) != 0)
        img[ym & tuft] = P["veg3"]
        rim = np.zeros(ym.shape, bool)
        for c in V1.COURTS:
            (u0, u1), (v0, v1) = c["u"], c["v"]
            inside_c = (u >= u0) & (u <= u1) & (v >= v0) & (v <= v1)
            rim |= inside_c & ((u - u0 < 4) | (u1 - u < 4) | (v - v0 < 4) | (v1 - v < 4))
        img[ym & rim] = P["n3"]
        img[ym & rim & (np.mod(np.floor(u + v), 8) == 0)] = P["n2"]
        touched |= ym

    # air-conditioner units on some hood tops (one per chosen bay and storey)
    ht = zb.kind_mask("hood_top")
    bay = V1.bay_u(u)
    k_bay = np.floor(bay / V1.PITCH)
    rel = np.mod(bay, V1.PITCH)
    k_floor = np.floor(z / V1.PER)
    pick = hash01(k_bay.astype(np.int64) + 1000, k_floor.astype(np.int64), 21) < 0.28
    ac = ht & pick & (rel >= 12) & (rel < 17) & (z < V1.SLABS[-1] - 10)      # not on the top hoods (parapet)
    img[ac] = P["n4"]
    img[ac & ((rel >= 16) | (np.mod(np.floor(v), 5) == 0))] = P["n2"]
    touched |= ac

    # cast 1 px cool1/ink2 shadow directly below sun hoods & top white coping onto wing/west/tower walls
    hood_slab = zb.kind_mask("hood") | zb.kind_mask("hood_fin")
    sh_hood = np.roll(hood_slab, 1, 0) & ~hood_slab
    wing_wall = (zb.kind_mask("wing") | zb.kind_mask("west")) & facing_n
    img[wing_wall & sh_hood & (tone != "S")] = P["cool1"]
    img[wing_wall & sh_hood & (tone == "S")] = P["ink2"]
    under_wing_cap = zb.kind_mask("wing") & (z < V1.WING_TOP - 2) & (z >= V1.WING_TOP - 3.2)
    img[under_wing_cap & (tone != "S")] = P["cool1"]
    img[under_wing_cap & (tone == "S")] = P["ink2"]
    under_west_cap = zb.kind_mask("west") & (z < V1.WEST["roof_z"] - 2) & (z >= V1.WEST["roof_z"] - 3.2)
    img[under_west_cap & (tone != "S")] = P["cool1"]
    img[under_west_cap & (tone == "S")] = P["ink2"]
    touched |= wing_wall | zb.kind_mask("west")

    # re-draw the silhouette edges that the repaint covered
    part = zb.field("part", -1).astype(int)
    e = zb.depth_edges(4.0, group=part)
    thin = zb.kind_mask("hood_fin") | zb.kind_mask("hood_fin_top") | zb.kind_mask("pier_top")
    img[e & ~thin & touched] = P["ink2"]


# ---- PD-026 regions ---------------------------------------------------------------------------------------------
def _front_most_uv(lo, hi):
    """Front-most (largest game y) ground point of the building's blocks with lo <= u <= hi. Blocks are (u, v)
    rectangles, so the candidate per block is its north edge at the smallest u inside the strip."""
    best = None
    for r in BLOCKS:
        a, b = max(lo, r["u"][0]), min(hi, r["u"][1])
        if a > b:
            continue
        p = EU * a + NV * r["v"][1]
        if best is None or p[1] > best[1]:
            best = p
    return [int(round(float(best[0]))), int(round(float(best[1])))]


def render():
    zb, full, base, upper, (cx0, cy0) = V1.render(post_shade=v02_shade, min_hood=V1.PITCH / 2)
    H, W = full.shape
    cr = lambda a: a[cy0:cy0 + H, cx0:cx0 + W]
    info = {"sid": cr(zb.sid), "wx": cr(zb.wx), "wy": cr(zb.wy), "nx": cr(zb.field("nx", 0.0)),
            "ny": cr(zb.field("ny", 0.0))}
    layer = np.where(base > 0, 1, np.where(upper > 0, 2, 0))
    return full, layer, info, (float(zb.x0 + cx0), float(zb.y0 + cy0))


def regions_for(full, layer, info):
    """Label every upper pixel with a region name; returns (label array of indices, names, pivots)."""
    u_min = min(r["u"][0] for r in BLOCKS)
    u_max = max(r["u"][1] for r in BLOCKS)
    (wu0, _), (wv0, wv1) = V1.WEST["u"], V1.WEST["v"]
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
    # west end of the west block (walls, its hoods and the roof edge above it): rows across the face
    west = up & has & (u < wu0 + 6)
    for j in range(int(math.ceil((wv1 - wv0) / STEP))):
        lo, hi = wv0 + j * STEP, wv0 + (j + 1) * STEP
        m = west & (v >= lo) & (v < hi if j < int(math.ceil((wv1 - wv0) / STEP)) - 1 else v < wv1 + 8)
        if m.any():
            g = EU * wu0 + NV * min(hi, wv1)
            lab[m] = idx(f"upper_w{j:02d}", [int(round(float(g[0]))), int(round(float(g[1])))])
    rest = up & has & (lab < 0)
    for i in range(int(math.ceil((u_max - u_min) / STEP)) + 1):
        lo, hi = u_min + i * STEP, u_min + (i + 1) * STEP
        m = rest & (u >= lo) & (u < hi)
        if m.any():
            lab[m] = idx(f"upper_s{i:02d}", _front_most_uv(max(lo, u_min), min(hi, u_max)))
    lab = fill_labels(lab, up, rounds=16)
    stray = up & (lab < 0)
    assert not stray.any(), f"{int(stray.sum())} upper pixels without a region"
    return lab, names, pivots


def main():
    full, layer, info, (ox, oy) = render()
    TOUCH.mkdir(exist_ok=True)
    save(full, TOUCH / "building_c_generated_v02.png")
    n_touch = 0
    tp = TOUCH / "building_c_touchup_v02.png"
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
    approved = json.loads((OUT / "uit_building_c_v02.atlas.json").read_text(encoding="utf-8"))
    old_regions = {n: r["region"] for n, r in approved["regions"].items()}
    atlas = np.zeros((approved["size"][1], approved["size"][0]), np.uint8)
    rects = {}
    for n, patch in regions.items():
        rx, ry, rw, rh = old_regions[n]
        assert patch.shape[1] <= rw and patch.shape[0] <= rh, f"C region {n} grew {patch.shape[::-1]} > {(rw, rh)}"
        atlas[ry:ry + patch.shape[0], rx:rx + patch.shape[1]] = patch
        rects[n] = [rx, ry, patch.shape[1], patch.shape[0]]
    size = save(atlas, OUT / "uit_building_c_v02.png")
    publish = HERE.parents[2] / "assets/campus/buildings/uit_building_c_v02.png"
    save(atlas, publish)
    meta = {"asset": "uit_building_c_v02", "texture": "uit_building_c_v02.png", "size": list(size),
            "decision": "PD-026: base under the player (z_index -2, over the apron decal at -3); the upper layer in 16 px "
                        "strips along the long axis, each at the front-most ground point of the building in the strip, "
                        "and 16 px rows on the west end of the west block, each at its front-most point",
            "sprite_top_left_game_px": [ox, oy], "touchup_pixels": n_touch, "regions": {}}
    for n in ["base"] + sorted(names):
        pivot, (sx, sy) = nodes[n]
        gx, gy = ox + sx, oy + sy
        meta["regions"][n] = {"region": rects[n], "node_pos_game_px": pivot,
                              "offset": [int(gx - pivot[0]), int(gy - pivot[1])], "z_index": -2 if n == "base" else 0}
    (OUT / "uit_building_c_v02.atlas.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")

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
    to_rgba(np.where(full > 0, full, P["n1"]).astype(np.uint8)).save(REV / "building_c_v02_full_1x.png")
    print("atlas", size, "regions", len(meta["regions"]), "touch-up pixels", n_touch, "sprite", full.shape[::-1],
          "top-left", (ox, oy))


if __name__ == "__main__":
    main()
