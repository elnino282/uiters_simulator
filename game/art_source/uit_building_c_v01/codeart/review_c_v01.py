"""Review sheet for Tòa C v01 beside Tòa B and Tòa E at their real game positions (Phase 01 layout = satellite
layout), plus the gate A v04 strip at the side for scale and 16x24 mannequins.

- Tòa B v02 and Tòa E v02 (atlases, props atlases, reused prop scenes; read-only) are placed at their
  node_pos_game_px and drawn in Godot order (decals by z, then everything at z 0 by ground y).
- Tòa C v01 is drawn in the intended order (see the y_sort_note in uit_building_c_landmarks_v01.json): apron and base
  first, then everything standing behind its north face / beyond its east end, then the upper layer, then everything
  in front of it. How Godot gets there (strips / sort points) is decided at integration.
- Generated campus trees (World/Trees in CampusPixelArt.tscn) are included, as in Tòa E's v02 review.
- Mannequins: A at the main entrance (lobby opening), B in front of the north wing, C behind the south wing (hidden),
  D on the walkway by the benches.
Run from this folder after building_c_v01.py and surroundings_c_v01.py:  python review_c_v01.py
"""
import json, re, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
SRC = HERE.parent
sys.path.insert(0, str(SRC.parent / "_building_kit" / "codeart"))
from building_kit.upl_pixel import P, ROOT, to_rgba, from_rgba, hash01       # noqa: E402
import building_c_v01 as C                                                  # noqa: E402

OUT, REV = SRC / "export_draft", SRC / "review"
BSRC = SRC.parent / "uit_building_b_v01" / "export_draft"
ESRC = SRC.parent / "uit_building_e_v01" / "export_draft"
GATE = SRC.parent / "uit_gate_v04/review/gate_a_full_v04_1x.png"
MANNEQUIN = ROOT / "game/assets/campus/gate_demo/uit_scale_test_16x24.png"
CAMPUS = ROOT / "game/scenes/campus/CampusPixelArt.tscn"
BLOCKS = C.WINGS + C.GALLERIES + [C.LOBBY, C.WEST] + C.TOWERS


def load(path):
    return from_rgba(Image.open(path))


def scene_sprite(res_path):
    text = (ROOT / "game" / res_path.replace("res://", "")).read_text(encoding="utf-8")
    tex = re.search(r'path="(res://[^"]+\.png)"', text).group(1)
    off = re.search(r"offset = Vector2\((-?[\d.]+), (-?[\d.]+)\)", text)
    return load(ROOT / "game" / tex.replace("res://", "")), (int(float(off.group(1))), int(float(off.group(2))))


def campus_trees(box):
    """Generated World/Trees instances inside box (x0, y0, x1, y1): (scene res path, position)."""
    txt = CAMPUS.read_text(encoding="utf-8")
    res = {i: p for p, i in re.findall(r'\[ext_resource [^\]]*path="([^"]+)" id="([^"]+)"\]', txt)}
    out = []
    for m in re.finditer(r'\[node name="[^"]+" parent="World/Trees"[^\]]*instance=ExtResource\("([^"]+)"\)\]\n'
                         r'position = Vector2\(([-\d.]+), ([-\d.]+)\)', txt):
        x, y = float(m.group(2)), float(m.group(3))
        if box[0] < x < box[2] and box[1] < y < box[3]:
            out.append((res[m.group(1)], (int(x), int(y))))
    return out


def godot_items(src, atlas_json, props_json, place_json):
    """Atlas regions, props and reused scenes of a building already integrated in v02 (Tòa B or Tòa E)."""
    items = []
    bmeta = json.loads((src / atlas_json).read_text(encoding="utf-8"))
    pmeta = json.loads((src / props_json).read_text(encoding="utf-8"))
    batlas, patlas = load(src / bmeta["texture"]), load(src / pmeta["texture"])
    for meta, atlas in ((bmeta, batlas), (pmeta, patlas)):
        for r in meta["regions"].values():
            x, y, w, h = r["region"]
            node = r.get("node_pos_game_px")
            if node is None:
                continue
            items.append((r.get("z_index", 0), node[1], atlas[y:y + h, x:x + w],
                          (node[0] + r["offset"][0], node[1] + r["offset"][1])))
    place = json.loads((src / place_json).read_text(encoding="utf-8"))
    for d in place.get("decals", []) + place.get("props", []):
        x, y, w, h = pmeta["regions"][d["region"]]["region"]
        node = d["node_pos_game_px"]
        items.append((d["z_index"], node[1], patlas[y:y + h, x:x + w], (node[0] + d["offset"][0], node[1] + d["offset"][1])))
    for r in place.get("reused", []):
        arr, off = scene_sprite(r["scene"])
        node = r["node_pos_game_px"]
        items.append((0, node[1], arr, (node[0] + off[0], node[1] + off[1])))
    return items


def face_v(u):
    """v of Tòa C's front-most face at long-axis position u (None outside the building)."""
    vs = [r["v"][1] for r in BLOCKS if r["u"][0] - 1 <= u <= r["u"][1] + 1]
    return max(vs) if vs else None


def behind_c(g):
    g = np.asarray(g, float)
    u, v = float(g @ C.EU), float(g @ C.NV)
    if u > max(r["u"][1] for r in BLOCKS) + 1:                       # beyond the east end (hidden end face)
        return min(r["v"][0] for r in BLOCKS) - 40 < v < max(r["v"][1] for r in BLOCKS) + 2
    fv = face_v(u)
    return fv is not None and v < fv - 2


def main():
    piv = np.array(C.PIVOT, float)
    fp = json.loads((OUT / "uit_building_c_footprint_v01.json").read_text(encoding="utf-8"))
    sur = json.loads((OUT / "uit_building_c_surroundings_v01.json").read_text(encoding="utf-8"))
    lm = {x["id"]: x for x in json.loads((OUT / "uit_building_c_landmarks_v01.json").read_text(encoding="utf-8"))["landmarks"]}
    ox, oy = fp["sprite_top_left_game_px"]
    man = load(MANNEQUIN)

    # B v02 (in its pre-v02 layout file the props atlas sits inside the surroundings JSON) and E v02
    b_items = []
    bmeta = json.loads((BSRC / "uit_building_b_v02.atlas.json").read_text(encoding="utf-8"))
    batlas = load(BSRC / bmeta["texture"])
    for r in bmeta["regions"].values():
        x, y, w, h = r["region"]; node = r["node_pos_game_px"]
        b_items.append((r["z_index"], node[1], batlas[y:y + h, x:x + w], (node[0] + r["offset"][0], node[1] + r["offset"][1])))
    bsur = json.loads((BSRC / "uit_building_b_surroundings_v02.json").read_text(encoding="utf-8"))
    pmeta = json.loads((BSRC / "uit_building_b_props_v02.atlas.json").read_text(encoding="utf-8"))
    patlas = load(BSRC / pmeta["texture"])
    for r in pmeta["regions"].values():
        x, y, w, h = r["region"]; node = r["node_pos_game_px"]
        b_items.append((r["z_index"], node[1], patlas[y:y + h, x:x + w], (node[0] + r["offset"][0], node[1] + r["offset"][1])))
    bikes = load(BSRC / "uit_motorbike_v01.png")
    for bk in bsur["bikes"]:
        node, f = bk["node_pos_game_px"], bk["frame"]
        b_items.append((0, node[1], bikes[:, f * 20:(f + 1) * 20], (node[0] + bk["offset"][0], node[1] + bk["offset"][1])))
    for r in bsur["reused"]:
        arr, off = scene_sprite(r["scene"])
        node = r["node_pos_game_px"]
        b_items.append((0, node[1], arr, (node[0] + off[0], node[1] + off[1])))
    e_items = godot_items(ESRC, "uit_building_e_v02.atlas.json", "uit_building_e_props_v02.atlas.json",
                          "uit_building_e_surroundings_v02.json")

    under, behind, front = [], [], []        # (z, sort y, array, top-left game px)
    for z, sy, arr, tl in b_items + e_items:
        (under if z < 0 else front).append((z, sy, arr, tl))
    # Tòa C
    for p in sur["placements"]:
        tl = (p["top_left_pivot_px"][0] + piv[0], p["top_left_pivot_px"][1] + piv[1])
        gr = (p["ground_pivot_px"][0] + piv[0], p["ground_pivot_px"][1] + piv[1])
        arr = load(ROOT / p["reuse"]) if p["reuse"] else load(OUT / f"{p['sprite']}.png")
        if p["sprite"].endswith("_apron_v01"):
            under.append((-3, -1e9, arr, tl))
        else:
            (behind if behind_c(gr) else front).append((0, gr[1], arr, tl))
    under.append((-2, 0, load(OUT / "uit_building_c_base_v01.png"), (ox, oy)))
    c_upper = load(OUT / "uit_building_c_upper_v01.png")

    # generated campus trees around all three buildings
    for scene, pos in campus_trees((-1250, -2500, 620, -980)):
        arr, off = scene_sprite(scene)
        (behind if behind_c(pos) else front).append((0, pos[1], arr, (pos[0] + off[0], pos[1] + off[1])))

    # mannequins
    ent = np.array(lm["main_entrance"]["game_px"])
    men = {"A main entrance": ent + C.NV * 6,
           "B north wing": np.array(C.uv(1250, max(r["v"][1] for r in C.WINGS) + 10)),
           "C behind": np.array(C.uv(1200, min(r["v"][0] for r in C.WINGS) - 10)),
           "D walkway": np.array(C.uv(1160, -1196))}
    for name, g in men.items():
        item = (0, int(round(g[1])), man, (int(round(g[0])) - 8, int(round(g[1])) - 23))
        (behind if behind_c(g) else front).append(item)

    gate = load(GATE)[:90]
    boxes = [(tl[0], tl[1], tl[0] + a.shape[1], tl[1] + a.shape[0]) for lst in (under, behind, front) for _, _, a, tl in lst]
    boxes.append((ox, oy, ox + c_upper.shape[1], oy + c_upper.shape[0]))
    bx = np.array(boxes, float)
    X0, Y0 = int(bx[:, 0].min()) - 16, int(bx[:, 1].min()) - 16
    gate_x = int(bx[:, 2].max()) + 24
    X1 = gate_x + gate.shape[1] + 16
    Y1 = int(bx[:, 3].max()) + 16
    W, H = X1 - X0, Y1 - Y0
    yy, xx = np.mgrid[0:H, 0:W]
    n = hash01(xx, yy, 3)
    sheet = np.where(n < 0.06, P["veg3"], np.where(n > 0.95, P["veg1"], P["veg2"])).astype(np.uint8)
    sheet[:, gate_x - X0 - 8:] = P["ink"]

    def blit(arr, tl):
        x, y = int(round(tl[0])) - X0, int(round(tl[1])) - Y0
        h, w = arr.shape
        dst = sheet[y:y + h, x:x + w]
        src = arr[:dst.shape[0], :dst.shape[1]]
        dst[src > 0] = src[src > 0]

    for z, sy, arr, tl in sorted(under, key=lambda t: (t[0], t[1])):
        blit(arr, tl)
    for z, sy, arr, tl in sorted(behind, key=lambda t: t[1]):
        blit(arr, tl)
    blit(c_upper, (ox, oy))
    for z, sy, arr, tl in sorted(front, key=lambda t: t[1]):
        blit(arr, tl)
    gy0 = int(piv[1]) - 64 - Y0
    gx0 = gate_x - X0
    sheet[gy0:gy0 + gate.shape[0], gx0:gx0 + gate.shape[1]] = np.where(gate > 0, gate, sheet[gy0:gy0 + gate.shape[0],
                                                                                                gx0:gx0 + gate.shape[1]])

    img = to_rgba(sheet).convert("RGB")
    img.save(REV / "building_c_full_v01_1x.png")
    img.resize((W * 4, H * 4), Image.NEAREST).save(REV / "building_c_full_v01_4x.png", optimize=True)
    cx, cy = int(ent[0]) - X0, int(ent[1]) - Y0
    crop = img.crop((cx - 120, cy - 150, cx + 120, cy + 60))
    crop.resize((crop.width * 4, crop.height * 4), Image.NEAREST).save(REV / "building_c_door_v01_4x.png")
    print("sheet", (W, H), "origin", (X0, Y0), "gate x", gate_x,
          "mannequins", {k: [round(float(v[0])), round(float(v[1]))] for k, v in men.items()})


if __name__ == "__main__":
    main()
