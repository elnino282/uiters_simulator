"""Tòa D v03: a flat roof behind a stepped parapet, a blue water tank and a slab porch on round columns (CONFLICTS C-24).

    cd game/art_source/uit_building_d_v01/codeart && python building_d_v03.py

On 2026-11-10 the owner confirmed that the single-storey building just inside Cổng B in panorama 53 (cs.uitmap.site)
is Tòa D, and chose to follow it and the 3D model: a flat roof (the model's) behind a stepped flat parapet with blue
trim, a blue water tank on top, and a flat slab porch on light-blue round columns, still in front of the double door of
the front long face (its position stays a game choice; the model's porch at the far short end faces away from the
camera). This replaces the hipped roof and the two-post porch of v01/v02 (owner's choice of 2026-11-08). The banner
over the door turns blue, as panorama 53 shows. Walls, windows, the door and the sign are v01's.

How: building_d_v01's wall box, openings and wall shading are reused unchanged; only its `build()` is swapped in this
process for build_v03() below, and the new parts are coloured in a post-shade step. The upper layer is split into
PD-028's regions by building_d_v02's region code (porch, rows on the visible short end, strips along the long axis).
v02's Pixelorama touch-up is carried over only where it lies on the sign and on the banner (its eave-shadow pixels
belonged to the hipped roof). Parapet, step and tank heights are game choices.
Outputs: ../export_draft/uit_building_d_v03.png + .atlas.json, touchup/building_d_{generated,touchup}_v03.png,
         ../review/building_d_v03_full_{1x,4x}.png, and game/assets/campus/buildings/uit_building_d_v03.png
"""
import functools
import json
import math
import shutil
from pathlib import Path

import numpy as np
from PIL import Image

import building_d_v01 as V1
import building_d_v02 as V2
from building_kit.upl_pixel import P, save, from_rgba, to_rgba        # noqa: E402 (path set by building_d_v01)
from building_kit.projection import ZBuffer                          # noqa: E402
from building_kit.facade import extrude_polygon                      # noqa: E402
from building_kit.ramps import paint, register                       # noqa: E402
from building_kit.solids import cylinder, edge_distance               # noqa: E402
from building_kit.helpers import tones, pack                          # noqa: E402
from building_kit import canopy, roof                                 # noqa: E402

HERE = Path(__file__).resolve().parent
OUT, REV, TOUCH = HERE.parent / "export_draft", HERE.parent / "review", HERE / "touchup"
PUBLISH = HERE.parents[2] / "assets/campus/buildings/uit_building_d_v03.png"
V2_ATLAS = OUT / "uit_building_d_v02.atlas.json"

PARAPET = 40.0                      # parapet top along the whole box; the roof is the box top inside it
STEPS = [(44.0, 46.0), (52.0, 26.0)]  # (top z, half-length in u) of the raised parapet over the door bay, outermost first
STEP_DEPTH = 3.0                    # plan depth of the stepped parapet, from the front face inwards
TRIM = 2.0                          # blue trim at the top of every parapet face
TANK_R, TANK_Z1 = 5.0, 58.0
COLUMN_R = 1.6
N_COLUMNS = 3

register({
    "d3_parapet": {"L": "cool3", "M": "cool3", "S": "cool2"},
    "d3_trim":    {"L": "cool1", "M": "cool1", "S": "ink2"},
    "d3_tank":    {"L": "cool2", "M": "cool2", "S": "cool1"},
    "d3_column":  {"L": "cool3", "M": "cool3", "S": "cool2"},
})

U0, U1, W0, W1 = V1.U0, V1.U1, V1.W0, V1.W1
DOOR_U = V1.DOOR_U
TANK_AT = V1.uw(U1 - 36, (W0 + W1) / 2 - 12)
_porch_u = np.linspace(DOOR_U - V1.PORCH_HALF + 2.5, DOOR_U + V1.PORCH_HALF - 2.5, N_COLUMNS)
COLUMNS = [V1.uw(u, W1 + V1.PORCH_DEPTH - 2.5) for u in _porch_u]
_state: dict = {}


def build_v03():
    pts = np.array(V1.rect(U0 - 12, U1 + 12, W0 - 12, W1 + V1.PORCH_DEPTH + 4))
    x0 = math.floor(pts[:, 0].min()) - 12
    y0 = math.floor(pts[:, 1].min() - TANK_Z1) - 12
    w = math.ceil(pts[:, 0].max()) - x0 + 12
    h = math.ceil(max(V1.PIVOT[1], pts[:, 1].max())) - y0 + 12
    zb = ZBuffer(w, h, x0, y0)
    extrude_polygon(zb, V1.WALLS, V1.WALL, {"part": 0}, kind="wall", top_kind="wall_top")
    extrude_polygon(zb, V1.WALLS, PARAPET, {"part": 1}, z0=V1.WALL, kind="parapet", top_kind="flat_roof")
    for k, (z1, half) in enumerate(STEPS):
        step = V1.rect(DOOR_U - half, DOOR_U + half, W1 - STEP_DEPTH, W1)
        extrude_polygon(zb, step, z1, {"part": 2 + k}, z0=PARAPET if k == 0 else STEPS[k - 1][0],
                        kind="parapet", top_kind="parapet_top")
    cylinder(zb, TANK_AT, TANK_R, PARAPET, TANK_Z1, "tank", {"part": 5}, top_kind="tank_top")
    canopy.roof_slab(zb, V1.PORCH, V1.PORCH_Z0, V1.PORCH_Z1, {"part": 6}, kind="porch_edge", top_kind="porch_top")
    for k, c in enumerate(COLUMNS):
        cylinder(zb, c, COLUMN_R, 0.0, V1.PORCH_Z0, "post", {"part": 10 + k}, sides=12, top_kind="post_top")
    _state["origin"] = (zb.x0, zb.y0)
    return zb


def shade_v03(zb: ZBuffer, out: np.ndarray) -> None:
    """Colour the parts v01's shade() does not know, without touching the outline pixels it drew."""
    z, gx, gy = zb.wz, zb.wx, zb.wy
    nx, ny = zb.field("nx", 0.0), zb.field("ny", 0.0)
    tone = tones(nx, ny)
    u = gx * V1.EU[0] + gy * V1.EU[1]
    front = (nx * V1.NV[0] + ny * V1.NV[1]) > 0.9
    keep = out != P["ink2"]                                   # v01 outlines every part with ink2; keep them

    par = zb.kind_mask("parapet") & keep
    paint(out, par, "d3_parapet", tone)
    tops = [PARAPET] + [s[0] for s in STEPS]
    trim = np.zeros(par.shape, bool)
    for t in tops:
        trim |= (z >= t - TRIM) & (z < t + 0.01)
    paint(out, par & trim, "d3_trim", tone)

    flat = zb.kind_mask("flat_roof") & keep
    # the parapet's inner shadow line is drawn on every edge: the roof is small and a one-sided line reads as a gap
    roof.paint_flat_roof(out, flat, gx, gy, edge_distance(gx, gy, V1.WALLS), np.ones(flat.shape, bool),
                         parapet=2.0, seed=7)
    # paint_flat_roof fills n3, the colour of the paved apron around Tòa D, so in the game the roof merged with the
    # plaza: one step darker for the field and its marks; the light parapet cap stays
    field = flat & (out == P["n2"])
    out[flat & (out == P["n3"])] = P["n2"]
    out[field] = P["n1"]
    out[zb.kind_mask("parapet_top") & keep] = P["n4"]

    paint(out, zb.kind_mask("tank") & keep, "d3_tank", tone)
    out[zb.kind_mask("tank_top") & keep] = P["cool3"]

    paint(out, zb.kind_mask("post"), "d3_column", tone)         # columns are thin and never outlined by v01
    out[zb.kind_mask("post_top")] = P["cool3"]

    pe = zb.kind_mask("porch_edge")
    banner = pe & front & (np.abs(u - DOOR_U) < V1.PORCH_HALF - 3) & keep
    out[banner] = P["cool1"]
    _state["banner"] = banner.copy()
    sign = zb.kind_mask("wall") & front & (u >= V1.SIGN_U[0]) & (u < V1.SIGN_U[1]) \
        & (z >= V1.SIGN_Z[0]) & (z < V1.SIGN_Z[1])
    _state["sign"] = sign.copy()


def carried_touchup(full: np.ndarray, ox: float, oy: float) -> np.ndarray:
    """v02's touch-up layer moved onto the v03 canvas, keeping only the pixels on the sign and on the banner."""
    old = json.loads(V2_ATLAS.read_text(encoding="utf-8"))
    oox, ooy = old["sprite_top_left_game_px"]
    t_old = from_rgba(Image.open(TOUCH / "building_d_touchup_v02.png"))
    t = np.zeros_like(full)
    dx, dy = int(round(oox - ox)), int(round(ooy - oy))
    ys, xs = np.nonzero(t_old)
    nx_, ny_ = xs + dx, ys + dy
    ok = (nx_ >= 0) & (ny_ >= 0) & (nx_ < full.shape[1]) & (ny_ < full.shape[0])
    t[ny_[ok], nx_[ok]] = t_old[ys[ok], xs[ok]]
    zx, zy = _state["origin"]
    cx0, cy0 = int(round(ox - zx)), int(round(oy - zy))
    crop = lambda a: a[cy0:cy0 + full.shape[0], cx0:cx0 + full.shape[1]]
    banner = crop(_state["banner"])
    where = crop(_state["sign"]) | banner
    t = np.where(where, t, 0).astype(np.uint8)
    # v02 painted the banner field red under its white letters; panorama 53 shows a blue banner
    for warm, cool in (("warm1", "cool1"), ("warm2", "cool1"), ("warm3", "cool2")):
        t[banner & (t == P[warm])] = P[cool]
    return t


def main() -> None:
    V1.build = build_v03
    V1.OVERHANG = 0.0                                          # no eaves: rows and strips follow the walls
    V1.render = functools.partial(V1.render, post_shade=shade_v03)   # building_d_v02.render() calls V1.render()
    full, layer, info, (ox, oy) = V2.render()
    TOUCH.mkdir(exist_ok=True)
    save(full, TOUCH / "building_d_generated_v03.png")
    t = carried_touchup(full, ox, oy)
    save(t, TOUCH / "building_d_touchup_v03.png")
    tm = t > 0
    full = full.copy(); full[tm] = t[tm]
    n_touch = int(tm.sum())

    lab, names, pivots = V2.regions_for(full, layer, info)
    regions, nodes = {"base": np.where(layer == 1, full, 0).astype(np.uint8)}, {"base": (V1.PIVOT, (0, 0))}
    for k, name in enumerate(names):
        a = np.where(lab == k, full, 0).astype(np.uint8)
        ys, xs = np.nonzero(a)
        rx0, ry0 = xs.min(), ys.min()
        regions[name] = a[ry0:ys.max() + 1, rx0:xs.max() + 1]
        nodes[name] = (pivots[k], (int(rx0), int(ry0)))
    atlas, rects = pack(regions, min_width=512)
    size = save(atlas, OUT / "uit_building_d_v03.png")
    meta = {"asset": "uit_building_d_v03", "texture": "uit_building_d_v03.png", "size": list(size),
            "decision": "PD-028: base under the player (z_index -2, over the apron decal at -3); the porch as its own "
                        "region at its front edge; 16 px rows on the visible short end and 16 px strips along the long "
                        "axis, each at its front-most ground point",
            "note": "v03 = flat roof, stepped parapet, water tank and slab porch on round columns (CONFLICTS C-24, "
                    "owner 2026-11-10); walls, openings and sign as v02.",
            "sprite_top_left_game_px": [ox, oy], "touchup_pixels": n_touch, "regions": {}}
    for n in ["base"] + sorted(names):
        pivot, (sx, sy) = nodes[n]
        gx, gy = ox + sx, oy + sy
        meta["regions"][n] = {"region": rects[n], "node_pos_game_px": pivot,
                              "offset": [int(gx - pivot[0]), int(gy - pivot[1])], "z_index": -2 if n == "base" else 0}
    (OUT / "uit_building_d_v03.atlas.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")
    re = np.zeros_like(full)
    for n, r in meta["regions"].items():
        x, y, w, h = r["region"]
        px0 = int(r["node_pos_game_px"][0] + r["offset"][0] - ox)
        py0 = int(r["node_pos_game_px"][1] + r["offset"][1] - oy)
        src = atlas[y:y + h, x:x + w]
        dst = re[py0:py0 + h, px0:px0 + w]
        dst[src > 0] = src[src > 0]
    assert np.array_equal(re, full), "atlas regions do not rebuild the sprite"
    shutil.copyfile(OUT / "uit_building_d_v03.png", PUBLISH)
    sheet = to_rgba(np.where(full > 0, full, P["n1"]).astype(np.uint8))
    sheet.save(REV / "building_d_v03_full_1x.png")
    sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST).save(REV / "building_d_v03_full_4x.png")
    print("atlas", size, "regions", len(meta["regions"]), "touch-up pixels", n_touch, "sprite", full.shape[::-1],
          "top-left", (ox, oy), "strips", sum(n.startswith("upper_s") for n in names),
          "rows", sum(n.startswith("upper_e") for n in names))


if __name__ == "__main__":
    main()
