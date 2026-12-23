"""Tòa E v02 surroundings: props atlas and the placement layout used by main.tscn and the review.

- Stair v02: built on an exact 45° axis (the slab's axis is 43.7°), so the 10 nosings are clean pixel diagonals that
  shift (2, -5) px per step; touchup/uit_steps_e_v02.pxo holds the hand edits (rail highlight, glass joints), exported
  as touchup/uit_steps_e_v02_touchup.png and laid on top.
- Draw order: apron z -3, building base z -2, stair z -1 (over the podium), everything else z 0 sorted by ground y.
- uit_building_e_props_v02.png (+ .atlas.json): apron decal, stair, topiary, two palms (the second mirrored and
  shorter), flagpole, UIT letters; each region with its ground pivot, offset, z_index and a collision hint.
- uit_building_e_surroundings_v02.json: every placement in game px, the reused prop scenes and the location anchor.
  The campus already has generated trees right beside the stair foot and at the south corner (World/Trees), so v02
  adds no trees of its own and keeps every prop clear of them.
Run from this folder after building_e_v02.py:  python surroundings_e_v02.py
"""
import json, math
from pathlib import Path
import numpy as np
from PIL import Image

import building_e_v01 as V1
import surroundings_e_v01 as S1
from building_kit.upl_pixel import P, save, from_rgba, outline              # noqa: E402
from building_kit.projection import ZBuffer                                 # noqa: E402
from building_kit.ramps import paint                                        # noqa: E402
from building_kit.helpers import tones, pack                                # noqa: E402
from building_kit.stairs import flight                                      # noqa: E402

HERE = Path(__file__).resolve().parent
OUT, TOUCH = HERE.parent / "export_draft", HERE / "touchup"
EU, NV = V1.EU, V1.NV
D45 = np.array([math.sqrt(0.5), math.sqrt(0.5)])          # stair width axis, snapped to 45°
N45 = np.array([-math.sqrt(0.5), math.sqrt(0.5)])         # stair run axis (out of the facade), snapped
RUN = 28.3                                               # 10 steps x 2.83 plan px (model: 28.4) -> 2 px a step on screen
FOOT = V1.STAIR_TOP + N45 * RUN


def ipt(p):
    return [int(round(float(p[0]))), int(round(float(p[1])))]


def stair_v02():
    """Stair on the 45° axis, same look as v01 (dark grey treads, blue side walls). Returns (array, top-left)."""
    top, foot = V1.STAIR_TOP, FOOT
    pts = np.array([top + D45 * 20, top - D45 * 20, foot + D45 * 20, foot - D45 * 20])
    x0, y0 = math.floor(pts[:, 0].min()) - 4, math.floor(pts[:, 1].min()) - 50
    zb = ZBuffer(math.ceil(pts[:, 0].max()) - x0 + 4, math.ceil(pts[:, 1].max()) - y0 + 4, x0, y0)
    flight(zb, tuple(foot), tuple(top), S1.STAIR_W, V1.PODIUM, S1.STAIR_N, {}, rail_h=8.0, wall_w=2.0)
    out = np.zeros(zb.sid.shape, np.uint8)
    tone = tones(zb.field("nx", 0.0), zb.field("ny", 0.0))
    tr, ris = zb.kind_mask("tread"), zb.kind_mask("riser")
    out[tr] = P["n2"]
    nose = tr & np.roll(ris, -1, axis=0)
    out[nose] = P["n3"]
    paint(out, ris, "e_stone_dark", tone)
    paint(out, ris & np.roll(tr, 1, axis=0), "e_stone", tone)
    w = zb.kind_mask("stair_wall")
    paint(out, w, "e_rail", tone)
    paint(out, w & (zb.wz < 2), "e_glass_lo", tone)
    out[zb.kind_mask("stair_rail")] = P["cool3"]
    e = zb.depth_edges(3.0, group=zb.field("side", 0).astype(int))
    out[e & w] = P["cool1"]
    full = outline(out)
    ys, xs = np.nonzero(full)
    a = full[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    return a, (zb.x0 + xs.min(), zb.y0 + ys.min())


def with_touchup(arr, name):
    """Save the generated sprite for Pixelorama and lay the exported touch-up layer on top when it exists."""
    TOUCH.mkdir(exist_ok=True)
    save(arr, TOUCH / f"{name}_generated.png")
    tp = TOUCH / f"{name}_touchup.png"
    if not tp.exists():
        return arr, 0
    t = from_rgba(Image.open(tp))
    assert t.shape == arr.shape, f"{name}: touch-up {t.shape} != {arr.shape}"
    out = arr.copy(); out[t > 0] = t[t > 0]
    return out, int((t > 0).sum())


def _calm_e_apron(arr):
    """Calm 2% random sparkle dots on apron pavers and add subtle top-edge contact AO."""
    out = arr.copy()
    from building_kit.upl_pixel import P
    pav = out > 0
    # Soften harsh random n4 bright sparkles on granite apron while keeping paver joints
    iso_n4 = (out == P["n4"]) & (np.roll(out, 1, 0) == P["n3"]) & (np.roll(out, -1, 0) == P["n3"])
    out[iso_n4] = P["n3"]
    top_edge = pav & (np.roll(out, 1, 0) == 0)
    top_edge[0, :] = False
    out[top_edge & (out == P["n3"])] = P["n2"]
    return out


def main():
    regions, tl, nodes = {}, {}, {}
    arr, pos = S1.apron()
    arr = _calm_e_apron(arr)
    regions["apron"], tl["apron"], nodes["apron"] = arr, pos, (ipt(pos), -3, None)
    st, pos = stair_v02()
    st, n_touch = with_touchup(st, "uit_steps_e_v02")
    regions["stair"], tl["stair"], nodes["stair"] = st, pos, (ipt(FOOT), -1, None)
    sprites = {"topiary": S1.topiary(), "palm_a": S1.palm(), "palm_b": np.fliplr(S1.palm(h=56, seed=37)).copy(),
               "flagpole": S1.flagpole(), "letters_uit": S1.letters_uit()}
    regions.update(sprites)
    approved = json.loads((OUT / "uit_building_e_props_v02.atlas.json").read_text(encoding="utf-8"))
    old_regions = {n: r["region"] for n, r in approved["regions"].items()}
    atlas = np.zeros((approved["size"][1], approved["size"][0]), np.uint8)
    rects = {}
    for n, patch in regions.items():
        rx, ry, rw, rh = old_regions[n]
        assert patch.shape[1] == rw and patch.shape[0] == rh, f"E prop {n} shape mismatch"
        atlas[ry:ry + rh, rx:rx + rw] = patch
        rects[n] = [rx, ry, rw, rh]
    size = save(atlas, OUT / "uit_building_e_props_v02.png")
    save(atlas, HERE.parents[2] / "assets/campus/toa_e/uit_building_e_props_v02.png")

    # placements (game px, ground pivot = bottom centre for standing props); all clear of the generated trees
    foot = FOOT
    stand = {
        "TopiaryLeft": ("topiary", foot - EU * 28 - NV * 2, {"circle": 8}),
        "TopiaryRight": ("topiary", foot + EU * 28 - NV * 2, {"circle": 8}),
        "PalmLeft": ("palm_a", V1.STAIR_TOP + NV * 10 - EU * 46, {"circle": 2}),
        "PalmRight": ("palm_b", V1.STAIR_TOP + NV * 10 + EU * 46, {"circle": 2}),
        "PalmFar": ("palm_a", V1.STAIR_TOP + NV * 10 + EU * 76, {"circle": 2}),
        "Flagpole": ("flagpole", foot + NV * 24 + EU * 80, {"circle": 2}),
        "LettersUIT": ("letters_uit", foot + NV * 90 - EU * 80, {"rect": [38, 6]}),
    }
    meta = {"asset": "uit_building_e_props_v02", "texture": "uit_building_e_props_v02.png", "size": list(size),
            "regions": {n: {"region": r} for n, r in rects.items()}}
    place = {"pivot_game_px": V1.PIVOT, "props_atlas": "uit_building_e_props_v02.atlas.json", "decals": [], "props": [],
             "reused": []}
    for n in ("apron", "stair"):
        node, z, _ = nodes[n]
        x0, y0 = ipt(tl[n])
        place["decals"].append({"name": n.capitalize(), "region": n, "node_pos_game_px": node,
                                "offset": [x0 - node[0], y0 - node[1]], "z_index": z})
    for name, (reg, g, col) in stand.items():
        h, w = regions[reg].shape
        node = ipt(g)
        place["props"].append({"name": name, "region": reg, "node_pos_game_px": node, "offset": [-(w // 2), -h + 1],
                               "z_index": 0, "collision": col})
    scenes = {"lamp": "res://scenes/campus/gate_demo/props/uit_street_lamp.tscn",
              "bin": "res://scenes/campus/gate_demo/props/uit_bin.tscn",
              "bench": "res://scenes/campus/gate_demo/props/uit_bench.tscn",
              "board": "res://scenes/campus/gate_demo/props/uit_notice_board.tscn",
              "shrub_bed": "res://scenes/campus/gate_demo/props/uit_shrub_bed.tscn"}
    # the paved path runs from the stair foot along NV, 32 px wide: everything stands at least 20 px off its axis
    for key, g in (("lamp", foot + NV * 40 - EU * 20), ("lamp", foot + NV * 90 + EU * 20),
                   ("bench", foot + NV * 70 - EU * 28), ("bin", foot + NV * 70 - EU * 46),
                   ("board", foot + NV * 62 + EU * 34),
                   ("shrub_bed", foot - EU * 70 + NV * 4), ("shrub_bed", foot + EU * 70 + NV * 4)):
        place["reused"].append({"scene": scenes[key], "node_pos_game_px": ipt(g)})
    place["locations"] = {"loc_toa_e_door": ipt(foot + NV * 14)}
    (OUT / "uit_building_e_props_v02.atlas.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False),
                                                             encoding="utf-8")
    (OUT / "uit_building_e_surroundings_v02.json").write_text(json.dumps(place, indent=2, ensure_ascii=False),
                                                              encoding="utf-8")
    print("props atlas", size, "stair touch-up pixels", n_touch)
    for d in place["decals"] + place["props"]:
        print(d["name"], d["region"], d["node_pos_game_px"], d["offset"])


if __name__ == "__main__":
    main()
