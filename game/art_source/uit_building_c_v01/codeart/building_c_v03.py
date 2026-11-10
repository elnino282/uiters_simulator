"""Tòa C v03: the lobby block (the centre block) one storey taller than the wings (CONFLICTS C-23, audit F-08).

    cd game/art_source/uit_building_c_v01/codeart && python building_c_v03.py

Panorama 40 "Sân bóng đá" of cs.uitmap.site shows the centre block one level above the 3-storey wings. v01/v02 took
every height from the 3D model (owner's choice 2026-11-08), which has the lobby at 112.8 px. On 2026-11-10 the owner
chose to raise only the lobby block by one 32 px storey. The blue fins, terracotta lattice, red parapet letters and the
unpainted left wing that the panorama also shows are on the field side, which is the back of Tòa C and faces away from
the game camera, so they are not drawn. The roof colour stays as v02 (unverified from the ground).

How: building_c_v01's geometry dict is changed in this process only (LOBBY["roof_z"] += 32; the geometry JSON file and
building_c_geometry_v01.json readers such as the C-E link are untouched). The new storey gets the lobby's existing
pattern: v01's blue frame and slab band plus v02's loggias (railing, inner wall with doors, slab shadow), applied to
lobby pixels between the old parapet start (99 px) and 131 px; above that the solid parapet band and the white coping
move up with the roof. Everything else is building_c_v02's pipeline unchanged: shading, the Pixelorama touch-up overlay
(same 907 x 977 canvas, asserted), PD-026 regions and packing. Region names and node positions must equal v02's
(asserted), so only region rects and offsets change in main.tscn.
Outputs: ../export_draft/uit_building_c_v03.png + .atlas.json, touchup/building_c_generated_v03.png,
         ../review/building_c_v03_full_{1x,4x}.png, and game/assets/campus/buildings/uit_building_c_v03.png
Run from this folder (not with -I: the script imports its neighbours): python building_c_v03.py
"""
import json
import shutil
from pathlib import Path

import numpy as np
from PIL import Image

import building_c_v01 as V1
import building_c_v02 as V2
from building_kit.upl_pixel import P, save, from_rgba, to_rgba        # noqa: E402 (path set by building_c_v01)
from building_kit.ramps import paint                                  # noqa: E402
from building_kit.helpers import tones, pack                          # noqa: E402

HERE = Path(__file__).resolve().parent
OUT, REV, TOUCH = HERE.parent / "export_draft", HERE.parent / "review", HERE / "touchup"
PUBLISH = HERE.parents[2] / "assets/campus/buildings/uit_building_c_v03.png"
V2_ATLAS = OUT / "uit_building_c_v02.atlas.json"

OLD_TOP = V1.SLABS[-1]                    # 99: where v01 starts the lobby's solid parapet band
NEW_TOP = OLD_TOP + V1.PER                # 131: the added storey ends here; the parapet band starts here
V1.LOBBY["roof_z"] = V1.LOBBY["roof_z"] + V1.PER      # 112.8 -> 144.8 (this process only)
_v02_shade = V2.v02_shade


def v03_shade(zb, img):
    """v02's shading, then the lobby's fourth storey painted with the lobby's own storey pattern."""
    _v02_shade(zb, img)
    z, gx, gy = zb.wz, zb.wx, zb.wy
    nx, ny = zb.field("nx", 0.0), zb.field("ny", 0.0)
    tone = tones(nx, ny)
    u = gx * V2.EU[0] + gy * V2.EU[1]
    facing_n = (nx * V2.NV[0] + ny * V2.NV[1]) > 0.9
    m = zb.kind_mask("lobby")
    band = m & (z >= OLD_TOP) & (z < NEW_TOP)
    rz = np.mod(z - V1.GF, V1.PER)

    # v01: blue frame, darker slab band at the bottom of every storey
    paint(img, band, "c_wall", tone)
    paint(img, band & (rz < 3), "c_wall_dark", tone)
    # v01 + v02: open loggia on the north face, away from the frame columns
    cols = sorted({round(p["center_uv"][0]) for p in V1.PILOTIS})
    near_col = np.zeros(m.shape, bool)
    for cu in cols + list(V1.LOBBY["u"]):
        near_col |= np.abs(u - cu) < 3.5
    open_ = band & facing_n & ~near_col & (rz >= 3)
    paint(img, open_, "c_white_dark", tone)                                   # inner wall
    door = open_ & (rz >= 11) & (rz < 27) & (np.mod(np.floor(u), 19) >= 6) & (np.mod(np.floor(u), 19) < 13)
    paint(img, door, "c_hood", tone)
    paint(img, door & ((np.mod(np.floor(u), 19) == 6) | (np.mod(np.floor(u), 19) == 12)), "c_wall_dark", tone)
    paint(img, open_ & (rz >= 27), "c_void", tone)                            # shadow under the slab above
    rail = open_ & (rz < 11)
    paint(img, rail, "c_void", tone)
    paint(img, rail & ((np.floor(rz) == 10) | (np.floor(rz) == 3)), "c_white", tone)
    paint(img, rail & (np.mod(np.floor(u), 4) == 0), "c_white", tone)          # balusters
    # outline the repainted band again, as v02 does after its own repaint
    part = zb.field("part", -1).astype(int)
    e = zb.depth_edges(4.0, group=part)
    img[e & band] = P["ink2"]


def main() -> None:
    V2.v02_shade = v03_shade                       # building_c_v02.render() looks it up at call time
    full, layer, info, (ox, oy) = V2.render()
    TOUCH.mkdir(exist_ok=True)
    save(full, TOUCH / "building_c_generated_v03.png")
    t = from_rgba(Image.open(TOUCH / "building_c_touchup_v02.png"))
    assert t.shape == full.shape, f"touch-up canvas {t.shape} != {full.shape}: the taller lobby changed the crop"
    tm = t > 0
    new = tm & (layer == 0)
    full = full.copy(); full[tm] = t[tm]
    layer = layer.copy(); layer[new] = 2
    n_touch = int(tm.sum())
    lab, names, pivots = V2.regions_for(full, layer, info)

    regions, nodes = {"base": np.where(layer == 1, full, 0).astype(np.uint8)}, {"base": (V1.PIVOT, (0, 0))}
    for k, name in enumerate(names):
        a = np.where(lab == k, full, 0).astype(np.uint8)
        ys, xs = np.nonzero(a)
        rx0, ry0 = xs.min(), ys.min()
        regions[name] = a[ry0:ys.max() + 1, rx0:xs.max() + 1]
        nodes[name] = (pivots[k], (int(rx0), int(ry0)))
    atlas, rects = pack(regions)
    size = save(atlas, OUT / "uit_building_c_v03.png")
    meta = {"asset": "uit_building_c_v03", "texture": "uit_building_c_v03.png", "size": list(size),
            "decision": "PD-026: base under the player (z_index -2, over the apron decal at -3); the upper layer in 16 px "
                        "strips along the long axis, each at the front-most ground point of the building in the strip, "
                        "and 16 px rows on the west end of the west block, each at its front-most point",
            "note": "v03 = v02 with the lobby block one storey taller (CONFLICTS C-23, owner 2026-11-10); region names and "
                    "node positions equal v02's, region rects and offsets differ.",
            "sprite_top_left_game_px": [ox, oy], "touchup_pixels": n_touch, "regions": {}}
    for n in ["base"] + sorted(names):
        pivot, (sx, sy) = nodes[n]
        gx, gy = ox + sx, oy + sy
        meta["regions"][n] = {"region": rects[n], "node_pos_game_px": pivot,
                              "offset": [int(gx - pivot[0]), int(gy - pivot[1])], "z_index": -2 if n == "base" else 0}

    approved = json.loads(V2_ATLAS.read_text(encoding="utf-8"))
    assert sorted(meta["regions"]) == sorted(approved["regions"]), "v03 changed the set of regions"
    for n, r in meta["regions"].items():
        assert r["node_pos_game_px"] == approved["regions"][n]["node_pos_game_px"], f"{n} moved"
    assert meta["sprite_top_left_game_px"] == approved["sprite_top_left_game_px"], "the sprite crop moved"

    (OUT / "uit_building_c_v03.atlas.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")
    re = np.zeros_like(full)
    for n, r in meta["regions"].items():
        x, y, w, h = r["region"]
        px0 = int(r["node_pos_game_px"][0] + r["offset"][0] - ox)
        py0 = int(r["node_pos_game_px"][1] + r["offset"][1] - oy)
        src = atlas[y:y + h, x:x + w]
        dst = re[py0:py0 + h, px0:px0 + w]
        dst[src > 0] = src[src > 0]
    assert np.array_equal(re, full), "atlas regions do not rebuild the sprite"
    shutil.copyfile(OUT / "uit_building_c_v03.png", PUBLISH)
    sheet = to_rgba(np.where(full > 0, full, P["n1"]).astype(np.uint8))
    sheet.save(REV / "building_c_v03_full_1x.png")
    sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST).save(REV / "building_c_v03_full_4x.png")
    changed = sum(1 for n in meta["regions"] if meta["regions"][n]["region"][2:] != approved["regions"][n]["region"][2:])
    print("atlas", size, "regions", len(meta["regions"]), "resized regions", changed, "touch-up pixels", n_touch,
          "sprite", full.shape[::-1], "top-left", (ox, oy))


if __name__ == "__main__":
    main()
