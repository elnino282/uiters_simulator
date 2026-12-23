"""Tòa B v03: the v02 geometry/atlas with 2026 light-blue walls and Phase 1C + Revision architectural polish.

    cd game/art_source/uit_building_b_v01/codeart && python building_b_v03.py

Keeps exact v02 atlas coordinates, pivots, and offsets while adding calm concrete roof decks with NW parapet shadows,
expansion seams, pergola shadows, floor-band overhang shadows, deterministic varied window glazing, and Phase 1B's
UpperB1 parapet seam fix.
"""
import json
import math
import shutil
import sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from modules import ramps, roof as b_roof, window_bay as b_win  # noqa: E402
from modules.upl_pixel import P, hash01  # noqa: E402

RAMPS_V03 = {
    "wall": {"L": "cool3", "M": "cool3", "S": "cool2"},
    "wall_line": {"L": "cool2", "M": "cool2", "S": "cool1"},
    "glass": {"L": "cool1", "M": "cool1", "S": "ink2"},
    "glass_hi": {"L": "cool2", "M": "cool2", "S": "cool1"},
    "frame": {"L": "ink2", "M": "ink2", "S": "ink"},
}
for _name, _ramp in RAMPS_V03.items():
    ramps.RAMPS[_name] = dict(_ramp)

import building_b_v02 as V2  # noqa: E402  (imported after the ramps are set)

OUT = HERE.parent / "export_draft"
REV = HERE.parent / "review"
PUBLISH = HERE.parents[2] / "assets/campus/buildings/uit_building_b_v03.png"
TMP = HERE / ".tmp_v03"


def _remaster_b_shade(zb):
    """Phase 1C remaster hook over V1.shade(zb):
    1) Calm flat roof dot noise + bake NW parapet interior shadows + expansion joints + cast pergola shadows;
    2) Replace repetitive pitch-black windows with recessed glass depth, diagonal reflections, bright sills & bay variety;
    3) Strengthen curved horizontal floor bands with 1 px cast overhang shadows."""
    from building_kit.ramps import paint
    out = _ORIG_SHADE(zb)
    z, gx, gy = zb.wz, zb.wx, zb.wy
    zf = np.floor(z)
    blk = zb.field("block", -1).astype(int)
    ang = np.degrees(np.arctan2(gy - V2.V1.CY, gx - V2.V1.CX)) % 360
    rr = np.hypot(gx - V2.V1.CX, gy - V2.V1.CY)
    nx, ny = zb.field("nx", 0.0), zb.field("ny", 0.0)
    tone = V2.V1.tones(nx, ny)
    top = zb.field("top", 0.0)

    # ---- 1. Roof cleanup: remove 1.2% random speckle noise, add NW inner parapet shadows, expansion seams & pergola cast shadows ----
    roof_m = zb.kind_mask("roof")
    a0 = np.array([b["a0"] for b in V2.V1.BLOCKS] + [0])[blk]
    a1 = np.array([b["a1"] for b in V2.V1.BLOCKS] + [0])[blk]
    d_out, d_in = V2.V1.R - rr, rr - V2.V1.RI
    d_a0, d_a1 = np.radians(ang - a0) * rr, np.radians(a1 - ang) * rr
    dist = np.minimum.reduce([d_out, d_in, d_a0, d_a1])
    rad = np.radians(ang)
    n_x = np.select([dist == d_out, dist == d_in, dist == d_a0], [np.cos(rad), -np.cos(rad), np.sin(np.radians(a0))],
                    -np.sin(np.radians(a1)))
    n_y = np.select([dist == d_out, dist == d_in, dist == d_a0], [np.sin(rad), -np.sin(rad), -np.cos(np.radians(a0))],
                    np.cos(np.radians(a1)))
    lit_side = (n_x * V2.V1.LIGHT[0] + n_y * V2.V1.LIGHT[1]) > 0
    # Restore clean roof deck without random 1 px noise dots
    out[roof_m] = P["n3"]
    # Crisp 1 px structural expansion seams across deck every ~44 px radially and ~10 deg angularly
    well = roof_m & (dist >= 5.5)
    seam_rad = (np.mod(np.floor(rr), 44) == 0) & (np.mod(np.floor(ang * 2), 2) == 0)
    step_deg = 10.0
    a_off = np.mod(ang - a0, step_deg)
    pix_ang = 0.7 * 180.0 / (math.pi * np.maximum(rr, 80.0))
    seam_ang = (a_off < pix_ang) & (np.mod(np.floor(rr), 3) != 0)
    out[well & (seam_rad | seam_ang)] = P["n2"]
    # Upper-left inner parapet shadow (2.5 px n2 + 1 px n1 crevice against coping)
    out[roof_m & (dist >= 3.0) & (dist < 5.5) & lit_side] = P["n2"]
    out[roof_m & (dist >= 3.0) & (dist < 3.8) & lit_side] = P["n1"]
    # Crisp parapet coping + subtle stone coping joints every 16 px
    cap = roof_m & (dist < 3.0)
    out[cap] = P["n4"]
    out[cap & (np.mod(np.floor(gx + gy), 16) == 0) & ~lit_side] = P["n3"]
    # Re-apply roof hatches cleanly
    for k, b in enumerate(V2.V1.BLOCKS):
        mid = (b["a0"] + b["a1"]) / 2 + (6 if b.get("pergola_top_px") else 0)
        hb = roof_m & (blk == k) & (np.abs(ang - (mid + 9)) < 1.6) & (np.abs(rr - 226) < 7)
        out[hb] = P["n2"]
        out[hb & (np.abs(rr - 226) < 6) & (np.abs(ang - (mid + 9)) < 1.3)] = P["n4"]

    # Bake crisp cast pergola shadows onto flat roofs (+5 px X, +6 px Y offset along sun ray)
    beam_or_post = zb.kind_mask("beam") | zb.kind_mask("post")
    sh = np.roll(np.roll(beam_or_post, 6, 0), 5, 1)
    sh[0:7, :] = False; sh[:, 0:6] = False
    out[roof_m & ~cap & sh] = P["n2"]

    # ---- 2. Remaster outer facade floor bands + windows (break flat black stamp repetition!) ----
    m = zb.kind_mask("outer")
    v = z - V2.V1.GF
    storey = np.floor(v / V2.V1.PER)
    vv = v - storey * V2.V1.PER
    upper_band = m & (v >= 0) & (z < top - V2.V1.PARA)
    # 1 px cast overhang shadow right below horizontal floor band on lit/mid blocks
    under_band = upper_band & (vv >= V2.V1.PER - 1.2) & (tone != "S")
    out[under_band] = P["cool1"]
    under_band_s = upper_band & (vv >= V2.V1.PER - 1.2) & (tone == "S")
    out[under_band_s] = P["ink2"]

    u = np.full(z.shape, -1e9)
    n_wins = np.zeros(z.shape, dtype=int)
    for k, b in enumerate(V2.V1.BLOCKS):
        ws = V2.V1.window_starts(b)
        if not ws:
            continue
        bm = m & (blk == k)
        u[bm] = (ang[bm] - ws[0]) * math.pi / 180 * V2.V1.R + 10.0
        n_wins[bm] = len(ws)

    # Refine window interiors for both upper storeys and ground floor shopfronts
    pitch = 6.17 * math.pi / 180 * V2.V1.R
    bay_idx = np.floor(np.maximum(u, 0.0) / pitch)
    valid_bay = (u >= 9.0) & (bay_idx >= 0) & (bay_idx < n_wins)
    uu = np.mod(u, pitch)
    rel = uu - 10.0

    # Upper windows: win_x0=10, win_w=20, win_v0=8, win_v1=23
    u_inside = upper_band & valid_bay & (uu >= 10.0) & (uu < 30.0) & (vv >= 8) & (vv <= 23)
    u_inner = u_inside & (rel >= 1.2) & (rel < 18.8) & (vv >= 9) & (vv <= 22)
    # Deterministic bay variation breaking up identical diagonal reflection stamps across adjacent bays:
    # v0=quiet cool1/ink2 + tiny top-left corner glint, v1=soft sky catch, v2=quiet matte blind,
    # v3=single soft diagonal glint (varied phase), v4=left-pane gentle sky reflection
    var = hash01(bay_idx, blk * 17 + storey, 91)
    bright_bay = var < 0.18
    vtype = np.mod(np.floor(var * 25.0).astype(int) + np.floor(bay_idx).astype(int) * 3 + storey.astype(int), 5)

    out[u_inner & (tone != "S")] = P["cool1"]
    out[u_inner & (tone == "S")] = P["ink2"]
    # Variant 1 & 4: subtle muted sky-lit glass depth (no bright highlight glare)
    out[u_inner & (tone != "S") & (vtype == 1)] = P["cool2"]
    out[u_inner & (tone == "S") & (vtype == 1)] = P["cool1"]
    out[u_inner & (tone != "S") & (vtype == 4) & (rel < 10.0)] = P["cool2"]
    out[u_inner & (tone == "S") & (vtype == 4) & (rel < 10.0)] = P["cool1"]
    # Variant 2: interior dark drawn blind in upper glass half
    out[u_inner & (vtype == 2) & (vv >= 16)] = P["ink2"]
    out[u_inner & (tone == "S") & (vtype == 2) & (vv >= 16)] = P["ink"]

    # Upper blind/header shadow row inside recess (top 2 px below frame head)
    out[u_inner & (vv >= 21)] = P["ink2"]
    out[u_inner & (tone == "S") & (vv >= 21)] = P["ink"]

    # Restrained varied reflections (eliminates uniform 'S' / '//' stamps on every single bay):
    # vtype 0: tiny upper-left corner glint cluster; vtype 3: subtle single diagonal streak in left/right pane
    corner_glint = u_inner & (vtype == 0) & (rel >= 2.2) & (rel < 5.0) & (vv >= 17) & (vv <= 19)
    single_diag = u_inner & (vtype == 3) & (vv >= 12) & (vv <= 19) & (
        (np.floor(rel + (20 - vv) + np.mod(bay_idx, 3)) == 9)
        | (np.floor(rel + (20 - vv) + np.mod(bay_idx, 3)) == 10)
    )
    half_catch = u_inner & (vtype == 1) & (rel >= 2.5) & (rel < 7.0) & (vv >= 15) & (vv <= 18)
    glint_u = corner_glint | single_diag | half_catch
    out[glint_u & (tone != "S") & ~bright_bay & (vtype != 1)] = P["cool2"]
    out[glint_u & (tone != "S") & (bright_bay | (vtype == 1))] = P["cool3"]
    out[glint_u & (tone == "S")] = P["cool1"]

    # Center mullion & outer frame edges readable against wall + bright sill highlight lip
    u_mullion = u_inside & (np.abs(rel - 10.0) < 0.65)
    out[u_mullion & (tone != "S")] = P["ink2"]
    out[u_mullion & (tone == "S")] = P["ink"]
    # Sills (v == 7) crisp light lip
    u_sill = upper_band & valid_bay & (uu >= 9.0) & (uu < 31.0) & (np.floor(vv) == 7)
    out[u_sill & (tone != "S")] = P["n3"]
    out[u_sill & (tone == "S")] = P["cool2"]

    # Ground floor shopfront windows: restrained asymmetrical corner/panel glint & sill (not identical slashes)
    gfm = m & (z >= V2.V1.PLINTH) & (z < V2.V1.GF)
    gv = z - V2.V1.PLINTH
    g_inside = gfm & valid_bay & (uu >= 10.0) & (uu < 30.0) & (gv >= 3) & (gv <= 15)
    g_inner = g_inside & (rel >= 1.2) & (rel < 18.8) & (gv >= 4) & (gv <= 14)
    g_var = np.mod(np.floor(bay_idx).astype(int), 3)
    g_glint = g_inner & (
        ((g_var == 0) & (rel >= 2.0) & (rel < 6.0) & (gv >= 10) & (gv <= 12))
        | ((g_var == 1) & (rel >= 11.5) & (rel < 15.5) & (gv >= 9) & (gv <= 11))
    )
    out[g_glint & (tone != "S")] = P["cool2"]

    return out


_ORIG_SHADE = V2.V1.shade
V2.V1.shade = _remaster_b_shade


def _refine_b1_b2_parapet_seam(png_path: Path) -> None:
    """Replace buried cool-blue wall pixels peeking along UpperB1's left parapet seam (x=577..592, y=42..155)
    with UpperB1's adjacent parapet cream (#eee5cf), keeping UpperB2's step outline and exterior silhouette."""
    im = Image.open(png_path).convert("RGBA")
    arr = np.array(im)
    sub = arr[42:156, 577:592]
    blue_seam = (
        (sub[:, :, 3] == 255)
        & (
            ((sub[:, :, 0] == 139) & (sub[:, :, 1] == 187) & (sub[:, :, 2] == 193))
            | ((sub[:, :, 0] == 85) & (sub[:, :, 1] == 137) & (sub[:, :, 2] == 153))
            | ((sub[:, :, 0] == 53) & (sub[:, :, 1] == 86) & (sub[:, :, 2] == 107))
        )
    )
    sub[blue_seam] = [238, 229, 207, 255]
    Image.fromarray(arr, "RGBA").save(png_path)


def main() -> None:
    TMP.mkdir(exist_ok=True)
    # Redirect every output of the v02 pipeline into TMP, including the touch-up folder: v02 rewrites its
    # `base_generated` layer there, and that file belongs to the approved v02 render.
    shutil.copyfile(V2.TOUCH / "building_b_touchup_v02.png", TMP / "building_b_touchup_v02.png")
    V2.OUT, V2.REV, V2.TOUCH = TMP, TMP, TMP
    V2.main()
    fresh = json.loads((TMP / "uit_building_b_v02.atlas.json").read_text(encoding="utf-8"))
    approved = json.loads((OUT / "uit_building_b_v02.atlas.json").read_text(encoding="utf-8"))
    for key in ("size", "sprite_top_left_game_px", "regions"):
        assert fresh[key] == approved[key], f"v03 changed the atlas {key}: the scene nodes would have to move"
    _refine_b1_b2_parapet_seam(TMP / "uit_building_b_v02.png")
    fresh["asset"] = "uit_building_b_v03"
    fresh["texture"] = "uit_building_b_v03.png"
    fresh["note"] = "v03 = v02 geometry with the 2026 light-blue wall ramps (CONFLICTS C-22); regions identical to v02."
    (OUT / "uit_building_b_v03.atlas.json").write_text(json.dumps(fresh, indent=2, ensure_ascii=False), encoding="utf-8")
    shutil.copyfile(TMP / "uit_building_b_v02.png", OUT / "uit_building_b_v03.png")
    shutil.copyfile(TMP / "uit_building_b_v02.png", PUBLISH)
    shutil.copyfile(TMP / "building_b_v02_full_1x.png", REV / "building_b_v03_full_1x.png")
    shutil.rmtree(TMP)
    print(f"published {PUBLISH.name} {fresh['size']}, regions identical to v02")


if __name__ == "__main__":
    main()
