"""Code-drawn draft of Tòa B (v01): base + upper sprites, footprint and landmarks.

Geometry: ../blender/building_b_geometry_v01.json (measured from NewMap.glb in uit_building_b_v01.blend).
Colours: the user's UIT Tour 360 reference "Sảnh nhà B" - white walls, green plinth, teal glass strips with blue
frames, open corridors with railings on the courtyard side. The convex facade (the side the player sees from gate A)
is not covered by any 360 view: its window rhythm follows the model, its look is a game choice.
Run from this folder:  python building_b_v01.py   -> ../export_draft/, ../review/ (debug sheet)
"""
import json, math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

from modules.upl_pixel import P, canvas, outline, save, to_rgba, hash01
from modules.projection import ZBuffer
from modules.facade import arc_prism, LIGHT, facade_s
from modules.ramps import paint
from modules.window_bay import BayStyle, paint_bays
from modules.column import paint_columns
from modules.railing import paint_corridor
from modules.roof import paint_flat_roof, pergola_arc

HERE = Path(__file__).resolve().parent
SRC = HERE.parent
OUT, REV = SRC / "export_draft", SRC / "review"
G = json.loads((SRC / "blender/building_b_geometry_v01.json").read_text(encoding="utf-8"))
ROOT = SRC.parents[2]

CX, CY = G["arc"]["center_px"]
R, RI = G["arc"]["outer_radius_px"], G["arc"]["inner_radius_px"]
FM = G["floor_module"]
GF = FM["ground_floor_px"][1]            # 27: ground floor top
PER = FM["period_px"]                    # 32: storey
PARA = FM["parapet_px"]                  # 15
PLINTH = 9                               # green plinth band (360 photo), game proportion
BASE_TOP = GF + 8                        # base sprite = plinth + ground floor + first spandrel (35 px)
BLOCKS = G["blocks"]
PIVOT = G["pivot_px"]

# Entrances (decided with the user at Checkpoint A, 2026-11-08)
DOOR_CONVEX_A = (BLOCKS[1]["a0"] + BLOCKS[1]["a1"]) / 2     # game-choice side door, middle of block 2, faces gate A
DOOR_CONVEX_HALF = 1.4                                       # degrees (≈18 px)
LOBBY_A = BLOCKS[3]["a0"]                                    # main lobby: concave side, gap between blocks 3 and 4
SIDE_ENTRY_A = BLOCKS[5]["a0"]                               # visible concave entry between blocks 5 and 6


def window_starts(block):
    """Window start angles in a block from the measured pane list (pairs of panes = one window)."""
    panes = [p for p in G["outer_panes_deg"] if block["a0"] <= p < block["a1"]]
    return panes[0::2]


def build():
    x0, y0 = math.floor(CX - R) - 12, math.floor(min(CY - R, PIVOT[1]) - max(b["parapet_px"] for b in BLOCKS)) - 40
    w, h = math.ceil(2 * R) + 24, math.ceil(PIVOT[1] - y0) + 12
    zb = ZBuffer(w, h, x0, y0)
    for k, b in enumerate(BLOCKS):
        arc_prism(zb, (CX, CY), RI, R, b["a0"], b["a1"], b["parapet_px"], {"block": k, "top": b["parapet_px"]}, step=1.0)
    for k, b in enumerate(BLOCKS):
        if b.get("pergola_top_px"):
            mid = (b["a0"] + b["a1"]) / 2
            pergola_arc(zb, (CX, CY), 262, 332, mid - 7, mid + 7, b["parapet_px"], b["pergola_top_px"], 7,
                        {"block": k})
    return zb


def tones(nx, ny):
    k = nx * LIGHT[0] - ny * 0.2
    return np.where(k >= 0.2, "L", np.where(k >= -0.3, "M", "S"))


def shade(zb: ZBuffer) -> np.ndarray:
    out = np.zeros(zb.sid.shape, np.uint8)
    z, gx, gy = zb.wz, zb.wx, zb.wy
    ang = np.degrees(np.arctan2(gy - CY, gx - CX)) % 360
    rr = np.hypot(gx - CX, gy - CY)
    nx, ny = zb.field("nx", 0.0), zb.field("ny", 0.0)
    tone = tones(nx, ny)
    top = zb.field("top", 0.0)
    blk = zb.field("block", -1).astype(int)

    # ---- outer (convex) facade ------------------------------------------------------------------------------
    m = zb.kind_mask("outer")
    paint(out, m, "wall", tone)
    paint(out, m & (z < 1.0), "wall_dark", tone)
    plinth = m & (z >= 1.0) & (z < PLINTH)
    paint(out, plinth, "plinth", tone)
    paint(out, m & (np.floor(z) == PLINTH - 1), "plinth_top", tone)
    u = np.full(z.shape, -1e9)
    for k, b in enumerate(BLOCKS):
        ws = window_starts(b)
        if not ws:
            continue
        bm = m & (blk == k)
        u[bm] = (ang[bm] - ws[0]) * math.pi / 180 * R + 10.0
    style = BayStyle(pitch=6.17 * math.pi / 180 * R, win_x0=10.0, win_w=20.0, win_v0=8, win_v1=23, mullions=1)
    # storeys above the ground floor
    v = z - GF
    storey = np.floor(v / PER)
    vv = v - storey * PER
    upper_band = m & (v >= 0) & (z < top - PARA)
    paint(out, upper_band & (vv < 1), "wall_line", tone)                    # slab line
    paint_bays(out, upper_band, u, vv, tone, style)
    # ground floor: shopfront windows in the same rhythm, columns between them
    gfm = m & (z >= PLINTH) & (z < GF)
    paint_bays(out, gfm, u, z - PLINTH, tone, BayStyle(style.pitch, 10.0, 20.0, 3, 15, 1, True))
    # parapet: cap and a shadow line under the cap
    paint(out, m & (z >= top - 1), "wall", tone)
    paint(out, m & (z >= top - PARA) & (z < top - PARA + 1), "wall_line", tone)
    # convex side door (game choice): glazed double door with a canopy
    d = m & (np.abs(ang - DOOR_CONVEX_A) <= DOOR_CONVEX_HALF)
    du = (ang - (DOOR_CONVEX_A - DOOR_CONVEX_HALF)) * math.pi / 180 * R
    dw = 2 * DOOR_CONVEX_HALF * math.pi / 180 * R
    door = d & (z >= 1) & (z < 22)
    paint(out, door, "glass", tone)
    paint(out, door & (np.floor(z) == 20), "glass_hi", tone)
    paint(out, door & ((du < 1.5) | (du > dw - 1.5) | (np.abs(du - dw / 2) < 0.6) | (np.floor(z) == 17)), "frame", tone)
    paint(out, d & (z < 1), "wall_dark", tone)
    canopy = m & (np.abs(ang - DOOR_CONVEX_A) <= DOOR_CONVEX_HALF + 0.5) & (z >= 22) & (z < 26)
    paint(out, canopy, "wall_line", tone)
    paint(out, canopy & (np.floor(z) == 25), "wall", tone)

    # ---- inner (concave courtyard) facade: corridors with railings --------------------------------------------
    m = zb.kind_mask("inner")
    paint(out, m, "wall", tone)
    paint(out, m & (z < 1), "wall_dark", tone)
    paint(out, m & (z >= 1) & (z < PLINTH), "plinth", tone)
    paint(out, m & (np.floor(z) == PLINTH - 1), "plinth_top", tone)
    ui = ang * math.pi / 180 * RI
    ub = m & (v >= 0) & (z < top - PARA)
    paint(out, ub & (vv < 1), "wall_line", tone)
    paint_corridor(out, ub, ui, vv, tone, v0=6, v1=27, rail_v=17, post_pitch=3, door_pitch=21.0, door_w=8)
    gf = m & (z >= PLINTH) & (z < GF)
    paint_corridor(out, gf, ui, z - PLINTH, tone, v0=1, v1=17, rail_v=99, door_pitch=21.0, door_w=8)
    paint_columns(out, gf, ui, z - PLINTH, tone, pitch=21.0, x0=17.0, w=3.0, v0=0, v1=17)
    paint(out, m & (z >= top - PARA) & (z < top - PARA + 1), "wall_line", tone)
    ent = m & (np.abs(ang - SIDE_ENTRY_A) < 1.6) & (z >= 1) & (z < 22)
    paint(out, ent, "recess", tone)
    paint(out, ent & (np.floor(z) == 21), "frame", tone)

    # ---- radial end walls: white with the teal stair-glass strip (360 photo) ---------------------------------
    m = zb.kind_mask("side")
    paint(out, m, "wall", tone)
    paint(out, m & (z < 1), "wall_dark", tone)
    paint(out, m & (z >= 1) & (z < PLINTH), "plinth", tone)
    paint(out, m & (np.floor(z) == PLINTH - 1), "plinth_top", tone)
    paint(out, m & (v >= 0) & (np.mod(v, PER) < 1) & (z < top - PARA), "wall_line", tone)
    strip = m & (rr >= RI + 6) & (rr < RI + 15) & (z >= PLINTH + 2) & (z < top - PARA)
    paint(out, strip, "glass", tone)
    paint(out, strip & (np.mod(z, 8) < 1), "frame", tone)
    paint(out, strip & ((rr < RI + 7) | (rr >= RI + 14)), "frame", tone)
    paint(out, strip & (rr >= RI + 7) & (rr < RI + 8), "glass_hi", tone)

    # ---- roofs -----------------------------------------------------------------------------------------------
    m = zb.kind_mask("roof")
    a0 = np.array([b["a0"] for b in BLOCKS] + [0])[blk]
    a1 = np.array([b["a1"] for b in BLOCKS] + [0])[blk]
    d_out, d_in = R - rr, rr - RI
    d_a0, d_a1 = np.radians(ang - a0) * rr, np.radians(a1 - ang) * rr
    dist = np.minimum.reduce([d_out, d_in, d_a0, d_a1])
    rad = np.radians(ang)
    n_x = np.select([dist == d_out, dist == d_in, dist == d_a0], [np.cos(rad), -np.cos(rad), np.sin(np.radians(a0))],
                    -np.sin(np.radians(a1)))
    n_y = np.select([dist == d_out, dist == d_in, dist == d_a0], [np.sin(rad), -np.sin(rad), -np.cos(np.radians(a0))],
                    np.cos(np.radians(a1)))
    lit_side = (n_x * LIGHT[0] + n_y * LIGHT[1]) > 0
    paint_flat_roof(out, m, gx, gy, dist, lit_side, parapet=3.0, seed=7)
    # roof hatches / plant boxes: one per block, game choice
    for k, b in enumerate(BLOCKS):
        mid = (b["a0"] + b["a1"]) / 2 + (6 if b.get("pergola_top_px") else 0)
        hb = m & (blk == k) & (np.abs(ang - (mid + 9)) < 1.6) & (np.abs(rr - 226) < 7)
        out[hb] = P["n2"]
        out[hb & (np.abs(rr - 226) < 6) & (np.abs(ang - (mid + 9)) < 1.3)] = P["n4"]

    # ---- pergolas ------------------------------------------------------------------------------------------
    out[zb.kind_mask("beam")] = P["n4"]
    out[zb.kind_mask("post")] = P["n2"]

    # ---- internal silhouette edges (skip edges caused by the thin pergola parts) ---------------------------------
    near_thin = np.zeros_like(m)
    thin = zb.kind_mask("beam") | zb.kind_mask("post")
    near_thin[1:] |= thin[:-1]; near_thin[:-1] |= thin[1:]; near_thin[:, 1:] |= thin[:, :-1]; near_thin[:, :-1] |= thin[:, 1:]
    e = zb.depth_edges(4.0, group=blk) & ~near_thin & ~thin
    out[e] = P["ink2"]
    return out


def split(zb: ZBuffer, img: np.ndarray):
    """Base = wall pixels below BASE_TOP; upper = the rest. Outline pixels follow their horizontal neighbour."""
    has = zb.sid >= 0
    roofish = zb.kind_mask("roof") | zb.kind_mask("beam") | zb.kind_mask("post")
    base = has & (zb.wz < BASE_TOP) & ~roofish
    full = outline(img)
    ring = (full > 0) & (img == 0)
    member = np.where(base, 1, np.where(has, 2, 0))
    for dx, dy in ((-1, 0), (1, 0), (0, 1), (0, -1)):
        nb = np.roll(np.roll(member, dy, 0), dx, 1)
        take = ring & (member == 0) & (nb > 0)
        member[take] = nb[take]
    return full, np.where(member == 1, full, 0).astype(np.uint8), np.where(member == 2, full, 0).astype(np.uint8)


def rdp(pts, eps):
    if len(pts) < 3:
        return pts
    a, b = np.array(pts[0]), np.array(pts[-1])
    ab = b - a
    L = np.hypot(*ab) or 1e-9
    d = [abs(ab[0] * (p[1] - a[1]) - ab[1] * (p[0] - a[0])) / L for p in pts[1:-1]]
    i = int(np.argmax(d)) + 1
    if d[i - 1] > eps:
        return rdp(pts[:i + 1], eps)[:-1] + rdp(pts[i:], eps)
    return [pts[0], pts[-1]]


def main():
    zb = build()
    img = shade(zb)
    full, base, upper = split(zb, img)
    ys, xs = np.nonzero(full)
    cx0, cy0, cx1, cy1 = xs.min(), ys.min(), xs.max(), ys.max()
    crop = lambda a: a[cy0:cy1 + 1, cx0:cx1 + 1]
    full, base, upper = crop(full), crop(base), crop(upper)
    W, H = full.shape[1], full.shape[0]
    ox, oy = float(zb.x0 + cx0), float(zb.y0 + cy0)         # game px of the sprite top-left
    pivot_local = [PIVOT[0] - ox, PIVOT[1] - oy]
    sizes = {}
    sizes["base"] = save(base, OUT / "uit_building_b_base_v01.png")
    sizes["upper"] = save(upper, OUT / "uit_building_b_upper_v01.png")

    # footprint: the layout polygon (= collision basis), same canvas as the sprites, ground plane
    lay = json.loads((ROOT / "game/data/campus_3d/campus_layout.json").read_text(encoding="utf-8"))
    rec = next(x for x in lay["records"] if x["id"] == "building_06")
    a = math.radians(-136.33982379904756); c, s = math.cos(a), math.sin(a)
    fp = [(((x + 7.53) * 256) * c - ((z + 0.41) * 256) * s, ((x + 7.53) * 256) * s + ((z + 0.41) * 256) * c)
          for x, z in rec["footprint"]["polygons"][0]["outer"]]
    loc = [(x - ox, y - oy) for x, y in fp]
    mask = Image.new("1", (W, H), 0)
    ImageDraw.Draw(mask).polygon([(x - 0.5, y - 0.5) for x, y in loc], fill=1)
    fpa = np.where(np.array(mask, bool), P["warm2"], 0).astype(np.uint8)
    sizes["footprint"] = save(fpa, OUT / "uit_building_b_footprint_v01.png")
    simple = rdp(loc + [loc[0]], 1.5)[:-1]
    fp_json = {
        "asset": "uit_building_b_footprint_v01", "canvas": [W, H], "units": "px, 1 texel = 1 game px",
        "sprite_top_left_game_px": [round(ox, 2), round(oy, 2)],
        "pivot_sprite_px": [round(p, 2) for p in pivot_local],
        "polygon_sprite_px": [[round(x, 1), round(y, 1)] for x, y in simple],
        "polygon_pivot_px": [[round(x - pivot_local[0], 1), round(y - pivot_local[1], 1)] for x, y in simple],
        "simplification": "Ramer-Douglas-Peucker 1.5 px of the Phase 01 footprint (campus_layout.json building_06)",
        "arc_alternative": {"center_pivot_px": [round(CX - PIVOT[0], 2), round(CY - PIVOT[1], 2)], "outer_r": R,
                            "inner_r": RI, "angle_deg": [BLOCKS[0]["a0"], BLOCKS[-1]["a1"]]},
        "satellite_check": "Shape compared by eye with Google Maps satellite (2026-11-08): half ring, six roof "
                           "segments, plaza on the concave side. Not traced; no scale calibration.",
    }
    (OUT / "uit_building_b_footprint_v01.json").write_text(json.dumps(fp_json, indent=2, ensure_ascii=False), encoding="utf-8")

    def point(angle, r, tag, **kw):
        gx, gy = CX + r * math.cos(math.radians(angle)), CY + r * math.sin(math.radians(angle))
        return dict(id=tag, game_px=[round(gx, 1), round(gy, 1)],
                    sprite_px=[round(gx - ox, 1), round(gy - oy, 1)],
                    pivot_px=[round(gx - PIVOT[0], 1), round(gy - PIVOT[1], 1)], **kw)
    lm = {
        "asset": "uit_building_b_landmarks_v01", "frame": G["frame"],
        "pivot": {"game_px": PIVOT, "sprite_px": [round(p, 2) for p in pivot_local], "rule": G["pivot_rule"]},
        "base_upper_split": {"height_px": BASE_TOP, "rule": "wall pixels whose 3D height < 35 px go to base; roofs, "
                             "pergolas and everything higher go to upper. Both PNGs share one canvas and offset."},
        "landmarks": [
            point(LOBBY_A, RI, "main_entrance", kind="entrance", side="concave (plaza)", facing_deg=(LOBBY_A + 180) % 360,
                  width_px=18, verified=False,
                  source="UIT Tour 360 'Sảnh nhà B': entrances at the foot of the plaza steps between blocks. Which "
                         "gap is the main lobby is not verified; the middle gap is a game choice. Hidden from the "
                         "default camera; not painted."),
            point(SIDE_ENTRY_A, RI, "courtyard_entrance_west", kind="entrance", side="concave (plaza)",
                  facing_deg=(SIDE_ENTRY_A + 180) % 360, width_px=18, verified=False,
                  source="Same 360 view (entrances between blocks); this gap is visible from the game camera and painted."),
            point(DOOR_CONVEX_A, R, "convex_door", kind="entrance", side="convex (towards gate A)",
                  facing_deg=DOOR_CONVEX_A, width_px=18, verified=False,
                  source="Game choice requested by the owner (2026-11-08) so players arriving from gate A find a door. "
                         "No 360 view covers the convex side; the model shows continuous glazing there."),
            point(DOOR_CONVEX_A - 8.0, R + 34, "info_board", kind="info_board", facing_deg=DOOR_CONVEX_A,
                  verified=False, source="Game choice: beside the path from the convex door, on the grass. Sprite: reuse "
                  "uit_notice_board_v01. No real board position is known."),
        ],
        "blocks": [{"index": k, "angle_deg": [b["a0"], b["a1"]], "parapet_px": b["parapet_px"],
                    "floors_estimated": b["floors_total_estimated"], "pergola": bool(b.get("pergola_top_px"))}
                   for k, b in enumerate(BLOCKS)],
    }
    (OUT / "uit_building_b_landmarks_v01.json").write_text(json.dumps(lm, indent=2, ensure_ascii=False), encoding="utf-8")

    # debug sheet: full sprite, base only, upper only, footprint over base
    gap = 8
    sheet = np.full((H + 2 * gap, 3 * W + 4 * gap), P["ink2"], np.uint8)
    sheet[gap:gap + H, gap:gap + W] = np.where(full > 0, full, P["n1"])
    sheet[gap:gap + H, 2 * gap + W:2 * gap + 2 * W] = np.where(base > 0, base, P["n1"])
    sheet[gap:gap + H, 3 * gap + 2 * W:3 * gap + 3 * W] = np.where(upper > 0, upper, np.where(fpa > 0, P["warm1"], P["n1"]))
    to_rgba(sheet).save(REV / "building_b_layers_v01_1x.png")
    print("sizes", sizes, "pivot", pivot_local, "top-left game px", (ox, oy))
    return dict(full=full, base=base, upper=upper, ox=ox, oy=oy, pivot=pivot_local)


if __name__ == "__main__":
    main()
