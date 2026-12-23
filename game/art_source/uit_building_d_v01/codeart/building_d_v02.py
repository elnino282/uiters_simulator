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


def _remaster_d_shade(zb, out):
    """Phase 1C remaster for Tòa D:
    1) True 3D directional lighting on hip roof slopes + calm excessive dark stripes + crisp ridge/hip caps;
    2) Add crisp eave overhang shadows onto blue walls, clean signboard & red porch banner, refine window glass."""
    z, gx, gy = zb.wz, zb.wx, zb.wy
    nx, ny = zb.field("nx", 0.0), zb.field("ny", 0.0)
    tone = V1.tones(nx, ny)
    u = gx * EU[0] + gy * EU[1]
    w = gx * NV[0] + gy * NV[1]
    front = (nx * NV[0] + ny * NV[1]) > 0.9

    # ---- 1. Re-shade hip roof with distinct slope separation & simplified teal-blue tile courses ----
    roof = zb.kind_mask("d_roof_slope")
    if roof.any():
        face_arr = np.array([s.data.get("face", "") for s in zb.surfaces] + [""], object)
        sid = np.clip(zb.sid, 0, len(zb.surfaces))
        face_at = face_arr[sid]
        nw_lit = (face_at == "back") | (face_at == "end_b")     # NW sunlit main slope & west hip
        fr_mid = (face_at == "front")                            # South camera-facing slope (dark blue-teal, NOT black)
        se_shd = (face_at == "end_a")                            # East shaded hip (deep slate-blue)

        # Clear value hierarchy: sunlit cool2, front camera slope cool1, shaded east hip ink2
        base_c = np.where(nw_lit, P["cool2"], np.where(fr_mid, P["cool1"], P["ink2"]))
        course_dark = np.where(nw_lit, P["cool1"], np.where(fr_mid, P["ink2"], P["ink"]))
        out[roof] = base_c[roof]

        # Simplified low-frequency horizontal courses (1 line every 4 px of rise -> half the previous stripe density)
        # Keep 2-tone material discipline per slope (cool3 reserved cleanly for ridge & lit hip bevels)
        hz = z * 2.0
        c_mod = np.mod(np.floor(hz), 8)
        in_courses = roof & (c_mod == 0) & (z > V1.EAVE + 1.5) & (z < V1.RIDGE - 1.5)
        out[in_courses] = course_dark[in_courses]

        # Clean ridge + 4 hip seams + bright eave rim bevel
        ridge = roof & (z >= V1.RIDGE - 1.2)
        d_end = np.minimum(np.abs(u - V1.U0 + V1.OVERHANG), np.abs(V1.U1 + V1.OVERHANG - u))
        d_side = np.minimum(np.abs(w - V1.W0 + V1.OVERHANG), np.abs(V1.W1 + V1.OVERHANG - w))
        hips = roof & (np.abs(d_end - d_side) < 0.85)
        out[(ridge | hips) & nw_lit] = P["cool3"]
        out[(ridge | hips) & ~nw_lit] = P["cool2"]
        out[ridge & (z >= V1.RIDGE - 0.6)] = P["cool3"]
        out[roof & (z < V1.EAVE + 1.1) & ~se_shd] = P["cool2"]

    # ---- 2. Eave & porch overhang shadow onto walls + window glass/sign/banner polish ----
    wall = zb.kind_mask("wall")
    # 1.5 px cast shadow right below white fascia (WALL = 26)
    under_eave = wall & (z >= V1.WALL - 1.8)
    out[under_eave & (tone != "S")] = P["cool1"]
    out[under_eave & (tone == "S")] = P["ink2"]
    # Subtle porch cast overhang shadow on door wall beneath porch slab
    porch_sh = wall & front & (np.abs(u - V1.DOOR_U) < V1.PORCH_HALF + 2) & (z >= V1.PORCH_Z0 - 4) & (z < V1.PORCH_Z0)
    out[porch_sh] = P["cool1"]

    # Clean diagonal window glass reflections & upper frame shadow
    for win in V1.WINDOWS:
        u0, u1 = win["u"]
        z0, z1 = int(round(win["z"][0])), int(round(win["z"][1]))
        win_m = wall & front & (u >= u0 + 1.0) & (u < u1 - 1.0) & (z >= z0 + 1.0) & (z < z1 - 1.0)
        mul = np.abs(u - (u0 + u1) / 2.0) < 0.6
        glint = win_m & ~mul & (np.mod(np.floor((u - u0) + (z - z0)), 6) == 0)
        out[win_m & ~mul] = P["ink2"]
        out[glint] = P["cool2"]
        out[win_m & ~mul & (np.floor(z) >= z1 - 2)] = P["ink"]

    # Clean signboard ('SAY HI UIT') — crisp beveled cream card + continuous readable dark ink lines
    sign = wall & front & (u >= V1.SIGN_U[0]) & (u < V1.SIGN_U[1]) & (z >= V1.SIGN_Z[0]) & (z < V1.SIGN_Z[1])
    out[sign] = P["n4"]
    srel = u - V1.SIGN_U[0]
    sw = V1.SIGN_U[1] - V1.SIGN_U[0]
    out[sign & ((srel < 0.7) | (srel >= sw - 0.7) | (np.floor(z) == V1.SIGN_Z[0]))] = P["n2"]
    out[sign & (srel >= 2.2) & (srel < sw - 2.2) & (np.floor(z) == V1.SIGN_Z[0] + 5) & (np.mod(np.floor(srel), 5) != 0)] = P["cool1"]
    out[sign & (srel >= 2.2) & (srel < sw - 2.2) & (np.floor(z) == V1.SIGN_Z[0] + 2) & (np.mod(np.floor(srel), 4) != 0)] = P["ink2"]

    # Clean red porch banner: solid rich red + gold-cream trim & center emblem (replacing 0.35 random speckle noise)
    pe = zb.kind_mask("porch_edge")
    banner = pe & front & (np.abs(u - V1.DOOR_U) < V1.PORCH_HALF - 3)
    out[banner] = P["warm1"]
    out[banner & ((np.floor(z) == math.floor(V1.PORCH_Z0) + 1) & (np.abs(u - V1.DOOR_U) < V1.PORCH_HALF - 5))] = P["warm3"]


def render():
    zb, full, base, upper, (cx0, cy0) = V1.render(post_shade=_remaster_d_shade)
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
    approved = json.loads((OUT / "uit_building_d_v02.atlas.json").read_text(encoding="utf-8"))
    old_regions = {n: r["region"] for n, r in approved["regions"].items()}
    atlas = np.zeros((approved["size"][1], approved["size"][0]), np.uint8)
    rects = {}
    for n, patch in regions.items():
        rx, ry, rw, rh = old_regions[n]
        assert patch.shape[1] <= rw and patch.shape[0] <= rh, f"D region {n} grew {patch.shape[::-1]} > {(rw, rh)}"
        atlas[ry:ry + patch.shape[0], rx:rx + patch.shape[1]] = patch
        rects[n] = [rx, ry, patch.shape[1], patch.shape[0]]
    size = save(atlas, OUT / "uit_building_d_v02.png")
    save(atlas, HERE.parents[2] / "assets/campus/buildings/uit_building_d_v02.png")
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
