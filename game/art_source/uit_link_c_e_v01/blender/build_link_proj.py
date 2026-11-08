"""Build uit_link_c_e_v01.blend: the parts shared by Tòa C and Tòa E (blue canopy walkway, raised stone terrace with
its steps) from NewMap.glb, projected for 3/4 pixel art (same method as Gate_Proj and build_c_proj.py).

Run (background Blender 5.2, from any folder):
  blender -b --factory-startup --python build_link_proj.py -- <NewMap.glb>

- Imports the model into a NEW file; the .glb itself is only read (its sha256 is checked first).
- Region: in Tòa C's facade axes (u along C's long axis, v out of C's north face; building_c_geometry_v01.json),
  u 880..1540, v -1250..-680, which holds the canopy run from C's north face to Tòa E and the terrace between them.
- `Ref_Link_FromModel` keeps the faces in the region that are not part of Tòa C or Tòa E (outside their Phase 01
  footprints); `Ref_Link_Context` keeps the C and E faces in the region (render context only).
- `Link_CE_Proj` (scale 1, √2, √2) holds copies moved into the game frame of gate_demo_conversion.tres (256 px/unit,
  origin gate A, rotation -136.3398°). Camera: ortho, rotation (45°, 0, 0).
- Writes ref_link_faces.json (every link face in the game frame, ignored by git) and renders ../render_1x/.
"""
import bpy, bmesh, hashlib, json, math, sys
from pathlib import Path
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
GLB = Path(sys.argv[sys.argv.index("--") + 1])
SHA = "adf68211b928db256156293e661db59fea708c921f279199f98d9baf01deabea"
PPU, OX, OZ, ROT = 256.0, -7.53, -0.41, math.radians(-136.33982379904756)
R1X = HERE.parent / "render_1x"
MARGIN = 8
U_RANGE, V_RANGE = (880.0, 1540.0), (-1250.0, -680.0)

digest = hashlib.sha256(GLB.read_bytes()).hexdigest()
assert digest == SHA, f"NewMap.glb sha256 mismatch: {digest}"

layout = json.loads((ROOT / "game/data/campus_3d/campus_layout.json").read_text(encoding="utf-8"))
FOOTS = [[(x, -z) for x, z in p["outer"]] for r in layout["records"] if r["id"] in ("building_02", "building_04")
         for p in r["footprint"]["polygons"]]

cr, sr = math.cos(ROT), math.sin(ROT)
EU, NV = (cr, sr), (sr, -cr)                      # Tòa C's facade axes in the game frame


def game_xy(bx, by):
    px, py = (bx - OX) * PPU, (-by - OZ) * PPU
    return px * cr - py * sr, px * sr + py * cr


def uv(bx, by):
    gx, gy = game_xy(bx, by)
    return gx * EU[0] + gy * EU[1], gx * NV[0] + gy * NV[1]


def inside(p, poly):
    x, y = p; c = False
    for i in range(len(poly)):
        x1, y1 = poly[i]; x2, y2 = poly[(i + 1) % len(poly)]
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
            c = not c
    return c


def in_region(c):
    u, v = uv(c.x, c.y)
    return U_RANGE[0] <= u <= U_RANGE[1] and V_RANGE[0] <= v <= V_RANGE[1]


def in_building(c):
    return any(inside((c.x, c.y), f) for f in FOOTS)


gx0, gy0 = game_xy(0, 0); gxx, gyx = game_xy(1, 0); gxy, gyy = game_xy(0, 1)
TO_GAME = Matrix((((gxx - gx0) / PPU, (gxy - gx0) / PPU, 0, gx0 / PPU),
                  (-(gyx - gy0) / PPU, -(gyy - gy0) / PPU, 0, -gy0 / PPU),
                  (0, 0, 1, 0), (0, 0, 0, 1)))

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=str(GLB))
src = [o for o in bpy.data.objects if o.type == "MESH"]


def coll(name):
    c = bpy.data.collections.new(name); scene.collection.children.link(c); return c


c_ref, c_ctx, c_main = coll("Ref_Link_FromModel"), coll("Ref_Link_Context"), coll("Link_CE_Main")


def extract(o, keep, name, target):
    me = o.data.copy(); me.transform(o.matrix_world)
    bm = bmesh.new(); bm.from_mesh(me)
    dead = [f for f in bm.faces if not keep(f.calc_center_median())]
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    if not bm.faces:
        bm.free(); bpy.data.meshes.remove(me); return None
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); target.objects.link(ob); return ob


ref, ctx = [], []
for o in src:
    a = extract(o, lambda c: in_region(c) and not in_building(c), f"Link_{o.name}", c_ref)
    b = extract(o, lambda c: in_region(c) and in_building(c), f"Ctx_{o.name}", c_ctx)
    if a: ref.append(a)
    if b: ctx.append(b)
for o in list(bpy.data.objects):
    if o not in ref and o not in ctx:
        bpy.data.objects.remove(o, do_unlink=True)
for c in list(bpy.data.collections):
    if c not in (c_ref, c_ctx, c_main) and not c.objects and not c.children:
        bpy.data.collections.remove(c)
bpy.data.orphans_purge(do_recursive=True)

proj = bpy.data.objects.new("Link_CE_Proj", None)
proj.scale = (1.0, math.sqrt(2), math.sqrt(2)); c_main.objects.link(proj)


def proj_copy(o, prefix):
    me = o.data.copy(); me.transform(TO_GAME)
    ob = bpy.data.objects.new(prefix + o.name.split("_", 1)[1], me); c_main.objects.link(ob); ob.parent = proj
    return ob


pl = [proj_copy(o, "L_") for o in ref]
pc = [proj_copy(o, "LCtx_") for o in ctx]
for o in ref + ctx: o.hide_render = True

faces = []
for ob in pl:
    me = ob.data
    for f in me.polygons:
        mat = me.materials[f.material_index].name if me.materials else "?"
        faces.append({"m": mat, "c": [round(v, 5) for v in f.center], "n": [round(v, 4) for v in f.normal],
                      "a": round(f.area, 7), "v": [[round(v, 5) for v in me.vertices[i].co] for i in f.vertices]})
(HERE / "ref_link_faces.json").write_text(json.dumps({"frame": "game frame / 256 (x right, y = -game_y, z up)",
    "source_sha256": SHA, "faces": faces}), encoding="utf-8")

xs = [v[0] for f in faces for v in f["v"]]
ups = [v[1] + v[2] for f in faces for v in f["v"]]
x0, x1 = min(xs) * PPU - MARGIN, max(xs) * PPU + MARGIN
u0, u1 = min(ups) * PPU - MARGIN, max(ups) * PPU + MARGIN
W, H = math.ceil(x1 - x0), math.ceil(u1 - u0)
cx, cu = (x0 + W / 2) / PPU, (u0 + H / 2) / PPU
cam_d = bpy.data.cameras.new("Camera"); cam_d.type = "ORTHO"; cam_d.ortho_scale = max(W, H) / PPU
cam_d.clip_start, cam_d.clip_end = 0.01, 400
cam = bpy.data.objects.new("Camera", cam_d); c_main.objects.link(cam)
fwd = Vector((0, math.sin(math.radians(45)), -math.cos(math.radians(45))))
cam.rotation_euler = (math.radians(45), 0, 0)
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
render(R1X / "link_c_e_raw.png", light="STUDIO", color_type="TEXTURE", show_cavity=True)
for o in pc: o.hide_render = False
render(R1X / "link_c_e_context_raw.png", light="STUDIO", color_type="TEXTURE", show_cavity=True)

t = bpy.data.texts.new("link_build"); t.from_string(Path(__file__).read_text(encoding="utf-8"))
frame = {"canvas_px": [W, H], "origin_px": [round(x0, 3), round(u0, 3)],
         "note": "render pixel (i, j) covers game x = origin_x + i, screen-up = origin_u + (H - j); screen-up = -game_y + height_px",
         "objects_link": len(pl), "objects_context": len(pc), "faces": len(faces)}
(HERE / "render_frame_v01.json").write_text(json.dumps(frame, indent=2), encoding="utf-8")
bpy.ops.wm.save_as_mainfile(filepath=str(HERE.parent / "uit_link_c_e_v01.blend"), compress=True)
print("@@DONE@@", json.dumps(frame))
