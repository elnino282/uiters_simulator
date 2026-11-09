"""Build uit_cafe_voi_v01.blend: Café Vối (building_03) from NewMap.glb, projected for 3/4 pixel art (same method as Gate_Proj).

Run (background Blender 5.2, from any folder):
  blender -b --factory-startup --python build_cafe_voi_proj.py -- <NewMap.glb>

- Imports the model into a NEW file; the .glb itself is only read (its sha256 is checked first).
- Keeps Café Vối (faces inside the Phase 01 footprint of building_03) in `Ref_CafeVoi_FromModel` and the faces around it
  (hitboxes plus 0.4 unit, written to ref_cafe_voi_context.json for the ground decal) in `Ref_CafeVoi_Context`; the rest of the campus is deleted to keep the file small.
- `Building_CafeVoi_Proj` (scale 1, √2, √2) holds copies of both, moved into the game frame of gate_demo_conversion.tres
  (256 px/unit, origin gate A, rotation -136.3398°). Camera: ortho, rotation (45°, 0, 0) -> 1 unit = 256 px on screen,
  ground plan 1:1, heights 1:1 straight up.
- Writes ref_cafe_voi_faces.json (every Café Vối face in the game frame) and renders ../render_1x/.
- Before the campus is deleted, scans the model around Café Vối for raised structures (canopies, walls, kiosks; not
  trees) more than 20 px above its ground and writes their faces to ref_cafe_voi_links.json, so measure_cafe_voi.py can
  report canopies, kiosks and anything that joins Café Vối to its neighbours.
"""
import bpy, bmesh, hashlib, json, math, sys
from pathlib import Path
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]                       # repository root
GLB = Path(sys.argv[sys.argv.index("--") + 1])
SHA = "adf68211b928db256156293e661db59fea708c921f279199f98d9baf01deabea"
PPU, OX, OZ, ROT = 256.0, -7.53, -0.41, math.radians(-136.33982379904756)
R1X = HERE.parent / "render_1x"
MARGIN = 8

digest = hashlib.sha256(GLB.read_bytes()).hexdigest()
assert digest == SHA, f"NewMap.glb sha256 mismatch: {digest}"

layout = json.loads((ROOT / "game/data/campus_3d/campus_layout.json").read_text(encoding="utf-8"))
rec = next(r for r in layout["records"] if r["id"] == "building_03")
FOOT = [[(x, -z) for x, z in p["outer"]] for p in rec["footprint"]["polygons"]]           # Blender XY
HIT = [[(x, -z) for x, z in poly] for poly in rec["extras"]["hitboxPolygons"]]

def inside(p, poly):
    x, y = p; c = False
    for i in range(len(poly)):
        x1, y1 = poly[i]; x2, y2 = poly[(i + 1) % len(poly)]
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
            c = not c
    return c

def near_poly(p, poly, d):
    if inside(p, poly): return True
    for i in range(len(poly)):
        a = Vector(poly[i]); b = Vector(poly[(i + 1) % len(poly)]); q = Vector(p)
        t = max(0.0, min(1.0, (q - a).dot(b - a) / max((b - a).length_squared, 1e-12)))
        if (a + (b - a) * t - q).length <= d: return True
    return False

def in_building(c):
    return any(inside((c.x, c.y), f) for f in FOOT) or any(near_poly((c.x, c.y), f, 0.012) for f in FOOT)

def in_context(c):
    return any(near_poly((c.x, c.y), h, 0.4) for h in HIT)

# Blender model XY -> game frame (px / 256), Blender Y = -game y so the camera sees game "down" as screen down.
cr, sr = math.cos(ROT), math.sin(ROT)
def game_xy(bx, by):
    px, py = (bx - OX) * PPU, (-by - OZ) * PPU
    return px * cr - py * sr, px * sr + py * cr
# affine form for mesh transforms
gx0, gy0 = game_xy(0, 0); gxx, gyx = game_xy(1, 0); gxy, gyy = game_xy(0, 1)
TO_GAME = Matrix(((  (gxx - gx0) / PPU, (gxy - gx0) / PPU, 0, gx0 / PPU),
                  (-(gyx - gy0) / PPU, -(gyy - gy0) / PPU, 0, -gy0 / PPU),
                  (0, 0, 1, 0), (0, 0, 0, 1)))

# --- new file, import -------------------------------------------------------------------------------------------
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=str(GLB))
src = [o for o in bpy.data.objects if o.type == "MESH"]

def coll(name, parent=None):
    c = bpy.data.collections.new(name); (parent or scene.collection).children.link(c); return c
c_ref, c_ctx, c_main = coll("Ref_CafeVoi_FromModel"), coll("Ref_CafeVoi_Context"), coll("Building_CafeVoi_Main")

def extract(o, keep, name, target):
    me = o.data.copy(); me.transform(o.matrix_world)
    bm = bmesh.new(); bm.from_mesh(me)
    dead = [f for f in bm.faces if not keep(f.calc_center_median())]
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    if not bm.faces: bm.free(); bpy.data.meshes.remove(me); return None
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); target.objects.link(ob); return ob

ref, ctx = [], []
for o in src:
    a = extract(o, in_building, f"CafeVoi_{o.name}", c_ref)
    b = extract(o, lambda c: in_context(c) and not in_building(c), f"Ctx_{o.name}", c_ctx)
    if a: ref.append(a)
    if b: ctx.append(b)

# raised structures (canopies, walls, kiosks; not trees) around Café Vối, outside its footprint, game frame / 256
GROUND = -0.05025                                              # Café Vối ground (worldBounds min y of building_03)
links = []
for o in src:
    mw = o.matrix_world
    for f in o.data.polygons:
        mat = o.data.materials[f.material_index].name if o.data.materials else "?"
        if "C08" in mat or "E08" in mat or mat.startswith("Material"):
            continue                                           # tree canopies and trunks
        ws = [mw @ o.data.vertices[i].co for i in f.vertices]
        if min(w.z for w in ws) < GROUND + 20 / PPU:
            continue
        gs = [game_xy(w.x, w.y) for w in ws]
        if not all(-1050 < gx < -50 and -2850 < gy < -1850 for gx, gy in gs) or any(inside((w.x, w.y), f) for f in FOOT for w in ws[:1]):
            continue
        links.append({"m": mat, "v": [[round(gx / PPU, 5), round(-gy / PPU, 5), round(w.z, 5)]
                                      for (gx, gy), w in zip(gs, ws)]})
(HERE / "ref_cafe_voi_links.json").write_text(json.dumps({"frame": "game frame / 256 (x right, y = -game_y, z up)",
    "faces": links}), encoding="utf-8")

# trees around Café Vối (canopy / trunk materials), as 8 px grid cells of game px with their top height -> trees_v01.json
cells = {}
for o in src:
    mw = o.matrix_world
    for f in o.data.polygons:
        mat = o.data.materials[f.material_index].name if o.data.materials else "?"
        if not ("C08" in mat or "E08" in mat or mat.startswith("Material")):
            continue
        for i in f.vertices:
            w = mw @ o.data.vertices[i].co
            gx, gy = game_xy(w.x, w.y)
            if -1050 < gx < -50 and -2850 < gy < -1850:
                k = (int(gx // 8), int(gy // 8))
                cells[k] = max(cells.get(k, -9.0), (w.z - GROUND) * PPU)
(HERE / "ref_cafe_voi_trees.json").write_text(json.dumps({"frame": "game px, 8 px cells: [cx, cy, top_z_px]",
    "cells": [[k[0] * 8 + 4, k[1] * 8 + 4, round(z, 1)] for k, z in sorted(cells.items())]}), encoding="utf-8")

# delete the rest of the imported campus
for o in list(bpy.data.objects):
    if o not in ref and o not in ctx:
        bpy.data.objects.remove(o, do_unlink=True)
for c in list(bpy.data.collections):
    if c not in (c_ref, c_ctx, c_main) and not c.objects and not c.children:
        bpy.data.collections.remove(c)
bpy.data.orphans_purge(do_recursive=True)

# --- projection rig ---------------------------------------------------------------------------------------------
proj = bpy.data.objects.new("Building_CafeVoi_Proj", None)
proj.scale = (1.0, math.sqrt(2), math.sqrt(2)); c_main.objects.link(proj)
def proj_copy(o, prefix):
    me = o.data.copy(); me.transform(TO_GAME)
    ob = bpy.data.objects.new(prefix + o.name.split("_", 1)[1], me); c_main.objects.link(ob); ob.parent = proj
    return ob
pb = [proj_copy(o, "N_") for o in ref]
pc = [proj_copy(o, "NCtx_") for o in ctx]
for o in ref + ctx: o.hide_render = True

# --- per-face export + classification colour attribute ---------------------------------------------------------
def mclass(name):
    n = name.lower()
    if "glass" in n: return 1
    if "white" in n: return 2
    if "mainblue" in n: return 3
    if "supportblue" in n: return 4
    if "roof" in n: return 5
    if "road" in n: return 6
    return 7
faces = []
for ob in pb:
    me = ob.data
    att = me.color_attributes.new("cls", "BYTE_COLOR", "CORNER")
    for f in me.polygons:
        mat = me.materials[f.material_index].name if me.materials else "?"
        n = f.normal
        orient = 2 if n.z > 0.7 else (0 if n.z < -0.7 else 1)
        az = (math.degrees(math.atan2(n.y, n.x)) % 360) if orient == 1 else 0.0
        col = (mclass(mat) * 30 / 255, (40 + orient * 100) / 255, (az / 360 * 250 + 4) / 255 if orient == 1 else 0, 1)
        for li in f.loop_indices: att.data[li].color = col
        faces.append({"m": mat, "c": [round(v, 5) for v in f.center], "n": [round(v, 4) for v in n],
                      "a": round(f.area, 7), "v": [[round(v, 5) for v in me.vertices[i].co] for i in f.vertices]})
(HERE / "ref_cafe_voi_faces.json").write_text(json.dumps({"frame": "game frame / 256 (x right, y = -game_y, z up)",
    "source_sha256": SHA, "faces": faces}), encoding="utf-8")
# ground and low context around Café Vối (pavements, roads, lawns, beds) for the apron decal
ctx_faces = []
for ob in pc:
    me = ob.data
    for f in me.polygons:
        mat = me.materials[f.material_index].name if me.materials else "?"
        ctx_faces.append({"m": mat, "n": [round(v, 4) for v in f.normal],
                          "v": [[round(v, 5) for v in me.vertices[i].co] for i in f.vertices]})
(HERE / "ref_cafe_voi_context.json").write_text(json.dumps({"frame": "game frame / 256 (x right, y = -game_y, z up)",
    "source_sha256": SHA, "faces": ctx_faces}), encoding="utf-8")

# --- camera framing at exactly 256 px / unit -------------------------------------------------------------------
xs = [v[0] for f in faces for v in f["v"]]
ups = [v[1] + v[2] for f in faces for v in f["v"]]            # screen-up = Y' + Z'
x0, x1 = min(xs) * PPU - MARGIN, max(xs) * PPU + MARGIN
u0, u1 = min(ups) * PPU - MARGIN, max(ups) * PPU + MARGIN
W, H = math.ceil(x1 - x0), math.ceil(u1 - u0)
cx, cu = (x0 + W / 2) / PPU, (u0 + H / 2) / PPU
cam_d = bpy.data.cameras.new("Camera"); cam_d.type = "ORTHO"; cam_d.ortho_scale = max(W, H) / PPU
cam_d.clip_start, cam_d.clip_end = 0.01, 400
cam = bpy.data.objects.new("Camera", cam_d); c_main.objects.link(cam)
fwd = Vector((0, math.sin(math.radians(45)), -math.cos(math.radians(45))))
cam.rotation_euler = (math.radians(45), 0, 0)
# point on the ground plane (world) whose screen-up equals cu: world (cx, Yw, 0) has screen-up Yw*sin45 = cu
cam.location = Vector((cx, cu / math.sin(math.radians(45)), 0)) - fwd * 100
scene.camera = cam
scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = W, H, 100
scene.render.engine = "BLENDER_WORKBENCH"
scene.render.film_transparent = True
scene.display.render_aa = "OFF"
sh = scene.display.shading

def render(path, **kw):
    for k, v in kw.items(): setattr(sh, k, v)
    scene.render.filepath = str(path); bpy.ops.render.render(write_still=True)

R1X.mkdir(exist_ok=True)
for o in pc: o.hide_render = True
render(R1X / "cafe_voi_cls.png", light="FLAT", color_type="VERTEX", show_cavity=False, show_shadows=False,
       show_object_outline=False)
render(R1X / "cafe_voi_raw.png", light="STUDIO", color_type="TEXTURE", show_cavity=True)
for o in pc: o.hide_render = False
render(R1X / "cafe_voi_context_raw.png", light="STUDIO", color_type="TEXTURE", show_cavity=True)
scene.render.resolution_percentage = 400
render(R1X / "cafe_voi_raw_4x.png", light="STUDIO", color_type="TEXTURE", show_cavity=True)
scene.render.resolution_percentage = 100

# keep this script inside the file, like rg_build in uit_gate_v04.blend and e_build in uit_building_e_v01.blend
t = bpy.data.texts.new("cafe_voi_build"); t.from_string(Path(__file__).read_text(encoding="utf-8"))
frame = {"canvas_px": [W, H], "origin_px": [round(x0, 3), round(u0, 3)],
         "note": "render pixel (i, j) covers game x = origin_x + i, screen-up = origin_u + (H - j); screen-up = -game_y + height_px",
         "objects_building": len(pb), "objects_context": len(pc), "faces": len(faces)}
(HERE / "render_frame_v01.json").write_text(json.dumps(frame, indent=2), encoding="utf-8")
bpy.ops.wm.save_as_mainfile(filepath=str(HERE.parent / "uit_cafe_voi_v01.blend"), compress=True)
print("@@DONE@@", json.dumps(frame))
