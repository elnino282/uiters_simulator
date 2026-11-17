"""Basketball athlete v02 (G8R side view): a 64x96 three-quarter-view chibi, drawn by a code rig, polished in
Pixelorama.

Code-drawn pixel art (no image model, no paid API), at the owner's request. Workflow (README.md in this folder):

    1. rig     python make_athlete_v02.py rig
               Renders every frame from the hand-authored parts (athlete_parts.py) placed by the pose table
               (athlete_poses.json) into per-layer rig sheets in rig/ (body, jersey, number, number_mirror,
               hair_<style>), plus rig/frames.json (anchors). These are the starting point, not the final art.
    2. polish  Import the rig sheets into athlete_v02.pxo (Pixelorama; one frame per pose, one layer per rig
               sheet, a tag per action), hand-polish, save, export every layer as a sheet into pxo_export/.
    3. export  python make_athlete_v02.py export
               Builds the runtime sheets from pxo_export/ (team jerseys by ramp swap, the jersey number merged,
               a mirror-safe jersey sheet per team), checks palette and alpha, writes the frames JSON and the
               review images.
    4. check   python make_athlete_v02.py --check
               Verifies the runtime sheets against the frames JSON and against pxo_export/ (no rig re-render:
               polished frames exist only in the .pxo and its export).

Frames face RIGHT, three-quarter view (body turned ~30 degrees toward the camera). The game mirrors the sprite to
face left; the jersey number then comes from the `_mirror` jersey sheet, whose glyph is pre-flipped so it reads
correctly once mirrored. Origin (32, 92): the ground point between the feet. The ball is never drawn; the JSON
gives where its centre goes (`hand`) per frame.
"""
from PIL import Image
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(ROOT, "game/art_source/char_paperdoll_v02"))
import athlete_parts as P  # noqa: E402
import make_paperdoll as paperdoll  # noqa: E402  (SKIN_KEY, HAIR_KEY, look ramps, swap)

W, H = 64, 96
ORIGIN = (32, 92)
RIG_DIR = os.path.join(HERE, "rig")
PXO_EXPORT = os.path.join(HERE, "pxo_export")
REVIEW = os.path.join(HERE, "review")
RUNTIME = os.path.join(ROOT, "game/assets/minigames/basketball/side_v02")
FRAMES_JSON = os.path.join(ROOT, "game/data/minigames/basketball/athlete_v02_frames.json")
POSES = os.path.join(HERE, "athlete_poses.json")
PREFIX = "athlete_v02_"
HAIR_STYLES = ["short", "side_part", "curly", "ponytail", "long", "bun"]  # avatar_catalog.tres ids
TEAMS = {"red": "7", "green": "3"}  # team -> jersey number
NUMBER_LAYERS = [f"number_{d}{m}" for d in ("7", "3") for m in ("", "_mirror")]
RIG_LAYERS = ["body", "jersey"] + NUMBER_LAYERS + ["hair_" + s for s in HAIR_STYLES]
ANIMS = ["idle", "run", "dribble", "jump", "shoot", "fake", "dunk", "steal", "block", "dash", "super", "stun",
         "celebrate"]
COLUMNS = 6
PXO = os.path.join(HERE, "athlete_v02.pxo")


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


def load_palette(name):
    with open(os.path.join(ROOT, "game/art_source/palettes", name + ".json"), encoding="utf-8") as f:
        return {c["name"]: c["hex"] for c in json.load(f)["colors"]}


CORE = load_palette("upl_core_v1")
AVATAR = load_palette("upl_avatar_v1")
PALETTE = {hexc(h)[:3] for h in list(CORE.values()) + list(AVATAR.values())}

OUTLINE = CORE["outline"]
N1, N2, N3, N4 = (CORE["neutral_%d" % i] for i in (1, 2, 3, 4))
RAMPS = {
    "skin": paperdoll.SKIN_KEY,
    "hair": paperdoll.HAIR_KEY,
    "jersey": ["#ec8a6e", CORE["warm_2"], CORE["warm_1"], "#73304a"],  # red is the key; green by swap
    "trim": [N4, N4, N3, N2],
    "shorts": paperdoll.CLOTH["jeans"],
    "sock": [N4, N4, N3, N2],
    "shoe": [N4, N4, N3, N2],
    "accent": [CORE["cool_3"], CORE["cool_2"], CORE["cool_1"], CORE["cool_1"]],
    "sole": [N2, N1, CORE["deep_shade"], CORE["deep_shade"]],
}
JERSEY_TEAM = {
    "red": RAMPS["jersey"],
    "green": [CORE["vegetation_3"], CORE["vegetation_2"], CORE["vegetation_1"], "#2d4838"],
}
FIXED = {  # single colours
    "line": OUTLINE,
    "white": "#ffffff",
    "iris": CORE["earth_1"],
    "mouth": CORE["warm_1"],
    "teeth": N4,
    "tongue": CORE["warm_2"],
}


# ---------------------------------------------------------------- small geometry
def rnd(v):
    return int(math.floor(v + 0.5))


def grid(rows):
    w = max(len(r) for r in rows)
    return [r.ljust(w, ".") for r in rows]


def auto_tones(rows, fill, hi=1, shade=2, bottom=1):
    """Cel tones for the fill pixels of a map, light from the upper left: `shade` px along the right edge and
    `bottom` px along the lower edge take tone 2 (the outermost right/bottom pixel of a big form tone 2 too),
    `hi` px along the top/left edge tone 0, the rest tone 1."""
    rows = grid(rows)
    h, w = len(rows), len(rows[0])

    def inside(x, y):
        return 0 <= x < w and 0 <= y < h and rows[y][x] in fill

    def run(x, y, dx, dy):
        n = 0
        while inside(x + dx * (n + 1), y + dy * (n + 1)):
            n += 1
        return n + 1

    out = {}
    for y in range(h):
        for x in range(w):
            if rows[y][x] not in fill:
                continue
            r, d, l, u = run(x, y, 1, 0), run(x, y, 0, 1), run(x, y, -1, 0), run(x, y, 0, -1)
            if r <= shade or d <= bottom:
                t = 2
            elif l <= hi or u <= hi:
                t = 0
            else:
                t = 1
            out[(x, y)] = t
    return out


def sphere_tone(x, y, cx, cy, rx, ry):
    """Cel tone of a point on an ellipsoid lit from the upper left and a little from the front."""
    nx, ny = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
    nz = math.sqrt(max(1.0 - nx * nx - ny * ny, 0.0))
    d = (nx * -0.55 + ny * -0.65 + nz * 0.52)
    return 0 if d > 0.62 else (1 if d > 0.22 else (2 if d > -0.25 else 3))


def ik(a, c, l1, l2, bend):
    """Middle joint of a two-segment limb from a to c; bend +1 puts it on the 'forward' side (the side the limb's
    direction rotated a quarter turn counter-clockwise on screen points to: right of a downward limb)."""
    ax, ay = a
    cx, cy = c
    dx, dy = cx - ax, cy - ay
    d = math.hypot(dx, dy) or 1e-6
    ux, uy = dx / d, dy / d
    if d >= l1 + l2:
        k = l1 / (l1 + l2)
        return (ax + dx * k, ay + dy * k)
    along = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
    h = math.sqrt(max(l1 * l1 - along * along, 0.0))
    px, py = uy, -ux  # forward perpendicular
    return (ax + ux * along + px * h * bend, ay + uy * along + py * h * bend)


def capsule(p0, p1, r0, r1, t_lo=-1.0, t_hi=2.0):
    """Pixels of a tapered capsule from p0 to p1 with tones across the axis. t_lo/t_hi clip the ends (flat cut)."""
    (x0, y0), (x1, y1) = p0, p1
    dx, dy = x1 - x0, y1 - y0
    L2 = dx * dx + dy * dy or 1e-6
    L = math.sqrt(L2)
    nx, ny = -dy / L, dx / L
    light = (-0.62, -0.78)
    side = nx * light[0] + ny * light[1]
    if abs(side) < 0.2:  # axis points at the light: use the left side as lit
        side = -nx if nx else 1.0
    sgn = 1.0 if side > 0 else -1.0
    rmax = max(r0, r1)
    out = {}
    for y in range(int(min(y0, y1) - rmax - 1), int(max(y0, y1) + rmax + 2)):
        for x in range(int(min(x0, x1) - rmax - 1), int(max(x0, x1) + rmax + 2)):
            px, py = x + 0.5, y + 0.5
            t = ((px - x0) * dx + (py - y0) * dy) / L2
            if t < t_lo or t > t_hi:
                continue
            tc = min(max(t, 0.0), 1.0)
            cx, cy = x0 + dx * tc, y0 + dy * tc
            dist = math.hypot(px - cx, py - cy)
            r = r0 + (r1 - r0) * tc
            if dist > r:
                continue
            s = ((px - cx) * nx + (py - cy) * ny) * sgn / max(r, 0.5)
            tone = 0 if s > 0.62 else (2 if s < -0.2 else 1)
            out[(x, y)] = (tone, t)
    return out


# ---------------------------------------------------------------- parts
class Part:
    def __init__(self, name, group, z, far=False):
        self.name, self.group, self.z, self.far = name, group, z, far
        self.pix = {}  # (x, y) -> (material, tone)

    def put(self, x, y, mat, tone):
        self.pix[(x, y)] = (mat, tone)


def place_map(part, rows, anchor, at, legend, shear=None, flip=False):
    """Stamp a map with its anchor at frame point `at`. legend(ch, x, y, tones) -> (mat, tone) or None.
    shear(y_map) -> dx shift for that map row (lean / tilt)."""
    rows = grid(rows)
    w = len(rows[0])
    ax, ay = anchor
    ox, oy = rnd(at[0]) - ax, rnd(at[1]) - ay
    for y, row in enumerate(rows):
        dxs = shear(y) if shear else 0
        for x, ch in enumerate(row):
            if ch == ".":
                continue
            m = legend(ch, x, y)
            if m is None:
                continue
            mx = (w - 1 - x) if flip else x
            if flip:
                mx = mx - (w - 1 - 2 * ax)
            part.put(ox + mx + dxs, oy + y, *m)


def skull_shear(tilt):
    # tilt > 0 leans the top of the head forward (right): the rows above the neck shift by up to `tilt` px.
    h = len(P.SKULL)
    return lambda y: rnd(tilt * (h - y) / h) if tilt else 0


def hair_part(key, zz, grp, sox, soy, shear, head):
    hrows = grid(P.HAIR[key])
    hox, hoy = P.HAIR_ORIGINS[key]
    cx, cy, rx, ry = P.HAIR_SPHERE[key]
    hair = Part(grp, grp, zz)
    for y, r in enumerate(hrows):
        sy = hoy + y
        for x, ch in enumerate(r):
            if ch == ".":
                continue
            sx = hox + x
            pos = (sox + sx + shear(max(sy, 0)), soy + sy)
            if ch == "k":
                if pos in head.pix:
                    hair.put(*pos, "skin", 3)
            elif ch == "O":
                hair.put(*pos, "line", 0)
            elif ch in "0123":
                hair.put(*pos, "hair", int(ch))
            else:
                t = sphere_tone(sx, sy, cx, cy, rx, ry)
                below = hrows[y + 1][x] if y + 1 < len(hrows) else "."
                if below in ".k":
                    t = max(t, 2)
                if ch == "+":
                    t = max(t - 1, 0)
                elif ch == "-":
                    t = min(t + 1, 3)
                hair.put(*pos, "hair", t)
    return hair


def build_parts(fr, opts):
    """All parts of one frame. opts: jersey (bool), number ('normal' / 'mirror' / None), hair (style or None)."""
    parts = []
    z = dict(far_arm=0, far_leg=1, far_shoe=2, far_shorts=3, near_leg=4, near_shoe=5, near_shorts=6, waist=7,
             torso=8, head=9, hair=10, near_arm=11)
    z.update(fr.get("z", {}))
    pel = fr["pelvis"]
    lean = fr.get("lean", 0)
    squash = fr.get("squash", 0)

    # torso: lean shears rows above the waist; squash removes rows from the middle
    rows = grid(P.TORSO)
    keep = list(range(len(rows)))
    for i in range(abs(squash)):  # squash > 0 removes rows from the belly, < 0 repeats them (stretch)
        r = 9 + (i % 6)
        if squash > 0:
            keep.remove(r)
        else:
            keep.insert(keep.index(r), r)
    trows = [rows[i] for i in keep]
    remap = {}  # old row -> new row (the first copy)
    for new, old in enumerate(keep):
        remap.setdefault(old, new)

    def new_row(y):
        while y not in remap and y > 0:
            y -= 1
        return remap.get(y, 0)

    th = len(trows)
    wx, wy = P.TORSO_ANCHORS["waist"]
    wy_new = new_row(wy - 1) + 1
    tshear = (lambda y: rnd(lean * (wy_new - y) / th)) if lean else None
    tx, ty = rnd(pel[0]) - wx, rnd(pel[1]) - wy_new

    def tpoint(name):
        x, y = P.TORSO_ANCHORS[name]
        yn = new_row(y)
        return (tx + x + (tshear(yn) if tshear else 0), ty + yn)

    torso = Part("torso", "torso", z["torso"])
    jersey_on = opts["jersey"]
    t_jersey = auto_tones(trows, "J", hi=1, shade=3, bottom=1)
    t_trim = auto_tones(trows, "t", hi=0, shade=1, bottom=0)

    def tleg(ch, x, y):
        if ch == "J":
            return ("jersey", t_jersey[(x, y)]) if jersey_on else ("skin", min(t_jersey[(x, y)], 2))
        if ch == "t":
            return ("trim", t_trim[(x, y)]) if jersey_on else ("skin", 1)
        if ch == "n":
            return ("skin", 2)
        return None
    place_map(torso, trows, (wx, wy_new), pel, tleg, shear=tshear)
    if jersey_on and opts.get("number"):
        glyph = grid(P.DIGITS[opts["digit"]])
        if opts["number"] == "mirror":
            glyph = [r[::-1] for r in glyph]
        nx, ny = P.NUMBER_ORIGIN
        nyn = new_row(ny)
        for gy, r in enumerate(glyph):
            for gx, ch in enumerate(r):
                if ch == "#":
                    yy = nyn + gy
                    x = tx + nx + gx + (tshear(yy) if tshear else 0)
                    torso.put(x, ty + yy, "number", 0)
    parts.append(torso)
    neck = tpoint("neck")
    shrug = fr.get("shrug", 0)
    sh_near = (tpoint("near_shoulder")[0], tpoint("near_shoulder")[1] - shrug)
    sh_far = (tpoint("far_shoulder")[0], tpoint("far_shoulder")[1] - shrug)

    # head + face + hair, sheared by the tilt
    hd = fr.get("head", {})
    hx, hy = neck[0] + hd.get("dx", 0), neck[1] + hd.get("dy", 0)
    tilt = hd.get("tilt", 0)
    sk_t = auto_tones(P.SKULL, "#", hi=2, shade=2, bottom=2)
    head = Part("head", "head", z["head"])
    shear = skull_shear(tilt)

    def skleg(ch, x, y):
        if ch == "#":
            return ("skin", sk_t[(x, y)])
        if ch == "e":
            return ("skin", 2)
        if ch == "E":
            return ("skin", 3)
        return None
    place_map(head, P.SKULL, P.SKULL_ANCHOR, (hx, hy), skleg, shear=shear)
    sox, soy = rnd(hx) - P.SKULL_ANCHOR[0], rnd(hy) - P.SKULL_ANCHOR[1]  # skull (0,0) in the frame
    face = grid(P.FACES[hd.get("face", "neutral")])
    fx0, fy0 = P.FACE_ORIGIN
    fleg = {"L": ("line", 0), "W": ("white", 0), "I": ("iris", 0), "b": ("hair", 3), "m": ("mouth", 0),
            "t": ("teeth", 0), "n": ("skin", 2), "r": ("tongue", 0)}
    for y, r in enumerate(face):
        for x, ch in enumerate(r):
            if ch in fleg:
                sy = fy0 + y
                key = (sox + fx0 + x + shear(sy), soy + sy)
                if key in head.pix:
                    head.put(*key, *fleg[ch])
    parts.append(head)
    if opts.get("hair"):
        for key, zz, grp in ((opts["hair"], z["hair"], "hair"), (opts["hair"] + "_back", z.get("hair_back", -1),
                                                                   "hair_back")):
            if key in P.HAIR:
                parts.append(hair_part(key, zz, grp, sox, soy, shear, head))

    # shorts waist
    waist = Part("waist", "waist", z["waist"])
    w_t = auto_tones(P.SHORTS_WAIST, "#", hi=1, shade=3, bottom=1)
    place_map(waist, P.SHORTS_WAIST, P.SHORTS_ANCHOR, (pel[0], pel[1]), lambda ch, x, y: ("shorts", w_t[(x, y)]),
              shear=None)
    for yy in sorted({y for (_, y) in waist.pix}):
        xs = [x for (x, y) in waist.pix if y == yy]
        waist.put(min(xs), yy, "trim", 1)
    parts.append(waist)

    # legs: hip -> knee -> ankle; shorts leg over the thigh; sock above the ankle; shoe at the ankle
    for side in ("far", "near"):
        lg = fr["legs"][side]
        hip = (pel[0] + (4 if side == "far" else -4), pel[1] + (0 if side == "far" else 1))
        ankle = tuple(lg["ankle"])
        knee = tuple(lg["knee"]) if "knee" in lg else ik(hip, ankle, 13, 12, lg.get("bend", 1))
        leg = Part(side + "_leg", side + "_leg", z[side + "_leg"], far=side == "far")
        for (x, y), (tone, t) in capsule(hip, knee, 3.6, 3.1).items():
            leg.put(x, y, "skin", tone)
        calf_len = math.hypot(ankle[0] - knee[0], ankle[1] - knee[1]) or 1
        for (x, y), (tone, t) in capsule(knee, ankle, 3.1, 2.6).items():
            if (1 - t) * calf_len <= 5:
                leg.put(x, y, "sock", tone)
            else:
                leg.put(x, y, "skin", tone)
        parts.append(leg)
        sh = Part(side + "_shorts", side + "_shorts", z[side + "_shorts"], far=side == "far")
        thigh = math.hypot(knee[0] - hip[0], knee[1] - hip[1]) or 1
        for (x, y), (tone, t) in capsule(hip, knee, 4.8, 4.6, t_lo=-1.0, t_hi=min(8.0 / thigh, 0.95)).items():
            sh.put(x, y, "shorts", tone)
        if side == "near":  # pale side stripe on the outer seam
            for yy in sorted({y for (_, y) in sh.pix}):
                xs = [x for (x, y) in sh.pix if y == yy]
                sh.put(min(xs), yy, "trim", 1)
        parts.append(sh)
        shoe = Part(side + "_shoe", side + "_shoe", z[side + "_shoe"], far=side == "far")
        kind = lg.get("shoe", "flat")
        s_t = auto_tones(P.SHOES[kind], "ua", hi=1, shade=1, bottom=0)

        def shleg(ch, x, y, s_t=s_t):
            if ch == "u":
                return ("shoe", s_t[(x, y)])
            if ch == "a":
                return ("accent", 1)
            if ch == "l":
                return ("sole", 1)
            if ch == "L":
                return ("sole", 2)
            return None
        place_map(shoe, P.SHOES[kind], P.SHOE_ANCHOR[kind], ankle, shleg)
        parts.append(shoe)

    # arms: shoulder -> elbow -> wrist, hand at the wrist
    hands = {}
    for side in ("far", "near"):
        am = fr["arms"][side]
        sh = sh_far if side == "far" else sh_near
        wrist = tuple(am["wrist"])
        elbow = tuple(am["elbow"]) if "elbow" in am else ik(sh, wrist, 14, 13, am.get("bend", -1))
        arm = Part(side + "_arm", side + "_arm", z[side + "_arm"], far=side == "far")
        for (x, y), (tone, t) in capsule(sh, sh, 3.3, 3.3).items():  # deltoid
            arm.put(x, y, "skin", tone)
        for (x, y), (tone, t) in capsule(sh, elbow, 2.9, 2.4).items():
            arm.put(x, y, "skin", tone)
        for (x, y), (tone, t) in capsule(elbow, wrist, 2.4, 2.1).items():
            arm.put(x, y, "skin", tone)
        kind = am.get("hand", "fist")
        h_t = auto_tones(P.HANDS[kind], "#", hi=1, shade=1, bottom=1)
        before = set(arm.pix)
        place_map(arm, P.HANDS[kind], P.HAND_ANCHOR[kind], wrist, lambda ch, x, y, h_t=h_t: ("skin", h_t[(x, y)]),
                  flip=am.get("flip", False))
        hp = [k for k in arm.pix if k not in before] or [(rnd(wrist[0]), rnd(wrist[1]))]
        hands[side] = (sum(p[0] for p in hp) / len(hp), sum(p[1] for p in hp) / len(hp))
        parts.append(arm)
    info = {"neck": neck, "skull": (sox, soy), "hands": hands}
    return parts, info


# ---------------------------------------------------------------- render
SAME_GROUP_LINE = {frozenset(("near_shorts", "far_shorts"))}
NO_LINE = {frozenset(("waist", "near_shorts")), frozenset(("waist", "far_shorts"))}


def colour(mat, tone):
    if mat in FIXED:
        return FIXED[mat]
    if mat == "number":
        return N4
    return RAMPS[mat][tone]


CLIPPED = []  # (part, x, y) of fill pixels that reach the frame edge, collected by render()


def render(parts):
    """Paint parts back to front, add inner lines where a part overlaps another, then the silhouette outline.
    Returns {(x, y): hex}."""
    canvas = {}
    for i, p in sorted(enumerate(parts), key=lambda e: (e[1].z, e[0])):
        for (x, y), (mat, tone) in p.pix.items():
            if not (0 < x < W - 1 and 0 < y < H - 1):  # no room left for the outline
                CLIPPED.append((p.name, x, y))
            if 0 <= x < W and 0 <= y < H:
                if p.far and mat not in FIXED and mat != "number":
                    tone = min(tone + 1, 3)
                canvas[(x, y)] = (p, mat, tone)
    lines = {}
    for (x, y), (a, mat, tone) in canvas.items():
        if mat in ("line", "white", "iris", "mouth", "teeth", "tongue"):
            continue
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = canvas.get((x + dx, y + dy))
            if q is None:
                continue
            b = q[0]
            if b.z <= a.z:
                continue
            pair = frozenset((a.group, b.group))
            if pair in NO_LINE or (a.group == b.group and pair not in SAME_GROUP_LINE):
                continue
            if b.group == "hair" and a.group == "head":
                lines[(x, y)] = RAMPS["skin"][3]
            elif b.group.endswith("shorts") and a.group.endswith("_leg") and mat == "skin":
                lines[(x, y)] = RAMPS["skin"][2]
            elif b.group.endswith("shorts") and a.group.endswith("shorts"):
                lines[(x, y)] = RAMPS["shorts"][3]
            else:
                lines[(x, y)] = OUTLINE
            break
    out = {k: colour(m, t) for k, (p, m, t) in canvas.items()}
    out.update(lines)
    for y in range(H):
        for x in range(W):
            if (x, y) in out:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if (x + dx, y + dy) in canvas:
                    out[(x, y)] = OUTLINE
                    break
    for y in range(H):  # pinholes: an empty pixel closed in on four sides is part of the line work
        for x in range(W):
            if (x, y) not in out and all((x + dx, y + dy) in out for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out[(x, y)] = OUTLINE
    return out


def diff(top, base):
    return {k: v for k, v in top.items() if base.get(k) != v}


def to_image(px):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for (x, y), h in px.items():
        if 0 <= x < W and 0 <= y < H:
            im.putpixel((x, y), hexc(h))
    return im


def frame_layers(fr, verify=False):
    """The rig layers of one pose: {layer: {(x, y): hex}} and the anchors. Each layer holds only what it adds over
    the layers below it (body -> jersey -> number -> hair), so any jersey number and hair style composite to the
    full render; verify=True checks that for every combination."""
    base = dict(jersey=False, number=None, hair=None, digit="7")
    parts, info = build_parts(fr, base)
    r_body = render(parts)
    r_jersey = render(build_parts(fr, dict(base, jersey=True))[0])
    layers = {"body": r_body, "jersey": diff(r_jersey, r_body)}
    full = {}
    for d in ("7", "3"):
        for m in ("normal", "mirror"):
            r = render(build_parts(fr, dict(base, jersey=True, number=m, digit=d))[0])
            layers[f"number_{d}" + ("_mirror" if m == "mirror" else "")] = diff(r, r_jersey)
            full[(d, m)] = r
    r_ref = full[("7", "normal")]
    for s in HAIR_STYLES:
        r = render(build_parts(fr, dict(base, jersey=True, number="normal", digit="7", hair=s))[0])
        layers["hair_" + s] = diff(r, r_ref)
        if verify:
            for d in ("7", "3"):
                for m in ("normal", "mirror"):
                    want = render(build_parts(fr, dict(base, jersey=True, number=m, digit=d, hair=s))[0])
                    got = dict(r_body)
                    for ln in ("jersey", f"number_{d}" + ("_mirror" if m == "mirror" else ""), "hair_" + s):
                        got.update(layers[ln])
                    if got != want:
                        raise SystemExit(f"layer split does not composite: hair {s}, number {d} {m}")
    return layers, info


def load_poses():
    with open(POSES, encoding="utf-8") as f:
        return json.load(f)


def ball_anchor(fr, anim, info):
    spec = fr.get("ball", anim.get("ball", {"hand": "far", "offset": [0, 0]}))
    palm = info["hands"][spec["hand"]]
    return palm, (palm[0] + spec["offset"][0], palm[1] + spec["offset"][1])


def rel(p):
    return [rnd(p[0]) - ORIGIN[0], rnd(p[1]) - ORIGIN[1]]


def in_frame(p):
    return 0 <= rnd(p[0]) < W and 0 <= rnd(p[1]) < H


# ---------------------------------------------------------------- 1. rig
def rig():
    """Render every pose into per-layer strips for Pixelorama (one 64x96 frame after the other, in ANIMS order)
    and rig/rig_frames.json with the anchors."""
    poses = load_poses()["anims"]
    assert list(poses) == ANIMS, list(poses)
    os.makedirs(RIG_DIR, exist_ok=True)
    order = [(a, i) for a in ANIMS for i in range(len(poses[a]["frames"]))]
    strips = {ln: Image.new("RGBA", (W * len(order), H), (0, 0, 0, 0)) for ln in RIG_LAYERS}
    anchors = {}
    for k, (a, i) in enumerate(order):
        fr = poses[a]["frames"][i]
        CLIPPED.clear()
        layers, info = frame_layers(fr, verify=True)
        if CLIPPED:
            raise SystemExit(f"{a} {i}: {len(CLIPPED)} pixels touch the frame edge, e.g. {CLIPPED[0]}")
        for ln in RIG_LAYERS:
            strips[ln].alpha_composite(to_image(layers[ln]), (k * W, 0))
        palm, hand = ball_anchor(fr, poses[a], info)
        sox, soy = info["skull"]
        tilt = fr.get("head", {}).get("tilt", 0)
        head = (sox + len(P.SKULL[0]) / 2 + tilt / 2, soy + len(P.SKULL) / 2)
        for name, pt in (("hand", hand), ("palm", palm), ("head", head)):
            if not in_frame(pt):
                raise SystemExit(f"{a} {i}: {name} anchor {pt} outside the frame")
        e = anchors.setdefault(a, {"hand": [], "palm": [], "head": [], "head_tilt": [], "airborne": [], "face": []})
        e["hand"].append(rel(hand))
        e["palm"].append(rel(palm))
        e["head"].append(rel(head))
        e["head_tilt"].append(tilt)
        e["airborne"].append(bool(fr.get("airborne", False)))
        e["face"].append(fr.get("head", {}).get("face", "neutral"))
    for ln, im in strips.items():
        im.save(os.path.join(RIG_DIR, f"strip_{ln}.png"))
    data = {"frames": len(order), "order": [f"{a}:{i}" for a, i in order], "layers": RIG_LAYERS,
            "tags": [[a, order.index((a, 0)), order.index((a, len(poses[a]["frames"]) - 1))] for a in ANIMS],
            "anims": {a: {"fps": poses[a]["fps"], "loop": poses[a]["loop"], "count": len(poses[a]["frames"]),
                          **anchors[a]} for a in ANIMS}}
    with open(os.path.join(RIG_DIR, "rig_frames.json"), "w", encoding="utf-8") as f:
        json.dump(data, f, indent=1)
        f.write("\n")
    print(json.dumps({"ok": True, "frames": len(order), "layers": len(RIG_LAYERS)}))


# ---------------------------------------------------------------- 2. read the Pixelorama project
def read_pxo(path=PXO):
    """{layer name: [RGBA Image per frame]} from a Pixelorama .pxo (a zip: data.json + raw RGBA8 cel images)."""
    import zipfile
    with zipfile.ZipFile(path) as z:
        data = json.loads(z.read("data.json"))
        size = (data["size_x"], data["size_y"])
        names = [ly["name"] for ly in data["layers"]]
        out = {n: [] for n in names}
        for fi, frame in enumerate(data["frames"]):
            for li, cel in enumerate(frame["cels"]):
                im = Image.new("RGBA", size, (0, 0, 0, 0))
                key = f"image_data/frames/{fi + 1}/layer_{li + 1}"
                if key in z.namelist():
                    raw = z.read(key)
                    cw, ch = (int(v) for v in cel.get("image_size", f"Vector2i({size[0]}, {size[1]})")
                              .replace("Vector2i(", "").replace(")", "").split(","))
                    ox, oy = (int(float(v)) for v in cel.get("offset", "(0, 0)").strip("()").split(","))
                    if len(raw) != cw * ch * 4:
                        raise SystemExit(f"{key}: {len(raw)} bytes for a {cw}x{ch} cel (compressed .pxo?)")
                    if cw and ch:
                        im.alpha_composite(Image.frombytes("RGBA", (cw, ch), raw), (ox, oy))
                out[names[li]].append(im)
    return data, out


# ---------------------------------------------------------------- 3. export
def swap(im, src, dst):
    m = {hexc(a)[:3]: hexc(b) for a, b in zip(src, dst)}
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            if p[3] and p[:3] in m:
                px[x, y] = m[p[:3]]
    return out


def runtime_sheets(pxo_layers, rig_meta):
    """The runtime sheets (name -> Image) derived from the polished Pixelorama layers."""
    order = [tuple(o.split(":")) for o in rig_meta["order"]]
    cell = {(a, int(i)): (ANIMS.index(a), int(i)) for a, i in order}

    def sheet(frames):
        im = Image.new("RGBA", (W * COLUMNS, H * len(ANIMS)), (0, 0, 0, 0))
        for k, (a, i) in enumerate(order):
            r, c = cell[(a, int(i))]
            im.alpha_composite(frames[k], (c * W, r * H))
        return im

    out = {"body": sheet(pxo_layers["body"])}
    for team, digit in TEAMS.items():
        for mirror in ("", "_mirror"):
            frames = []
            for k in range(len(order)):
                j = swap(pxo_layers["jersey"][k], JERSEY_TEAM["red"], JERSEY_TEAM[team])
                j.alpha_composite(pxo_layers[f"number_{digit}{mirror}"][k])
                frames.append(j)
            out[f"jersey_{team}{mirror}"] = sheet(frames)
    for st in HAIR_STYLES:
        out["hair_" + st] = sheet(pxo_layers["hair_" + st])
    return out


def rgba(im):
    b = im.convert("RGBA").tobytes()
    return [tuple(b[i:i + 4]) for i in range(0, len(b), 4)]


def check_pixels(name, im):
    bad = set()
    for p in rgba(im):
        if p[3] not in (0, 255):
            raise SystemExit(f"{name}: half-transparent pixel {p}")
        if p[3] and p[:3] not in PALETTE:
            bad.add("#%02x%02x%02x" % p[:3])
    if bad:
        raise SystemExit(f"{name}: colours outside upl_core_v1/upl_avatar_v1: {sorted(bad)}")


def frames_json(rig_meta):
    res = "res://assets/minigames/basketball/side_v02/" + PREFIX + "%s.png"
    anims = {}
    for r, a in enumerate(ANIMS):
        m = rig_meta["anims"][a]
        anims[a] = {"row": r, "start": 0, "count": m["count"], "fps": m["fps"], "loop": m["loop"],
                    "hand": m["hand"], "palm": m["palm"], "head": m["head"], "head_tilt": m["head_tilt"],
                    "airborne": m["airborne"], "face": m["face"]}
    return {
        "frame": [W, H],
        "columns": COLUMNS,
        "rows": len(ANIMS),
        "sheet": [W * COLUMNS, H * len(ANIMS)],
        "origin": list(ORIGIN),
        "layout": "One row per animation (rows in `anims` order), frames left to right from column `start`; "
                  "unused cells are transparent. Every layer sheet uses the same layout.",
        "origin_note": "Frame pixel (32, 92): the ground point between the feet (the shoe soles end on row 91). "
                       "Frames face RIGHT in a three-quarter view; mirror the sprite to face left (negate the x of "
                       "hand/palm/head) and use the jersey's `left` sheet. Airborne frames are poses only: the game "
                       "lifts the sprite.",
        "anchor_note": "Per-frame points relative to the origin (x right, y down), all inside the frame. hand: where "
                       "the ball's centre goes (16 px ball). palm: the centre of the ball hand. head: the centre of "
                       "the head (skull), head_tilt: px the top of the head leans forward (hair is already in the hair "
                       "sheets, this is for extra head items). face: the expression drawn in the frame. The ball is "
                       "never drawn in the sheets; in dribble the game bounces it between `hand` and the floor.",
        "layers": {
            "order": ["body", "jersey", "hair"],
            "body": res % "body",
            "jersey": {team: {"right": res % f"jersey_{team}", "left": res % f"jersey_{team}_mirror"}
                       for team in TEAMS},
            "hair": {st: res % f"hair_{st}" for st in HAIR_STYLES},
        },
        "jersey": {team: {"number": int(d), "ramp": JERSEY_TEAM[team]} for team, d in TEAMS.items()},
        "jersey_note": "Composite body -> jersey -> hair. The jersey sheets differ only in the number: `right` reads "
                       "correctly as drawn (facing right), `left` holds the glyph pre-flipped so it reads correctly "
                       "once the sprite is mirrored to face left. Trim, socks and shoes are team-neutral.",
        "hair_styles": HAIR_STYLES,
        "skin_key": list(RAMPS["skin"]),
        "hair_key": list(RAMPS["hair"]),
        "swap_note": "Skin and hair use the paperdoll's key ramps (avatar_catalog.tres skin_key / hair_key); the "
                     "paperdoll swap shader recolours them to the player's AvatarLook. The eyebrows are drawn with "
                     "the hair key, so they follow the hair colour.",
        "anims": anims,
    }


def load_rig_meta():
    with open(os.path.join(RIG_DIR, "rig_frames.json"), encoding="utf-8") as f:
        return json.load(f)


def derive():
    data, layers = read_pxo()
    meta = load_rig_meta()
    if [ly["name"] for ly in data["layers"]] != RIG_LAYERS:
        raise SystemExit(f"pxo layers {[ly['name'] for ly in data['layers']]} != {RIG_LAYERS}")
    if len(data["frames"]) != meta["frames"] or (data["size_x"], data["size_y"]) != (W, H):
        raise SystemExit("pxo frame count or size does not match rig/rig_frames.json")
    sheets = runtime_sheets(layers, meta)
    for name, im in sheets.items():
        check_pixels(name, im)
    return sheets, frames_json(meta), meta


def export():
    sheets, fj, meta = derive()
    os.makedirs(RUNTIME, exist_ok=True)
    for name, im in sheets.items():
        im.save(os.path.join(RUNTIME, PREFIX + name + ".png"))
    with open(FRAMES_JSON, "w", encoding="utf-8") as f:
        f.write(dump_json(fj))
    review(sheets, fj)
    print(json.dumps({"ok": True, "sheets": len(sheets), "size": list(sheets["body"].size)}))


def dump_json(fj):
    """Compact per-frame arrays, one animation per line."""
    head = {k: v for k, v in fj.items() if k != "anims"}
    lines = json.dumps(head, indent=2, ensure_ascii=False)[:-2] + ',\n  "anims": {\n'
    items = [f'    "{a}": ' + json.dumps(v, separators=(", ", ": ")) for a, v in fj["anims"].items()]
    return lines + ",\n".join(items) + "\n  }\n}\n"


# ---------------------------------------------------------------- 4. check
def check():
    with open(FRAMES_JSON, encoding="utf-8") as f:
        fj = json.load(f)
    problems = []
    sw, sh = fj["sheet"]
    if fj["frame"] != [W, H] or fj["origin"] != list(ORIGIN) or [sw, sh] != [W * fj["columns"], H * fj["rows"]]:
        problems.append("frame / origin / sheet size")
    files = {"body": fj["layers"]["body"]}
    for team, js in fj["layers"]["jersey"].items():
        files[f"jersey_{team}"] = js["right"]
        files[f"jersey_{team}_mirror"] = js["left"]
    for st, path in fj["layers"]["hair"].items():
        files["hair_" + st] = path
    keys = {"body": RAMPS["skin"][1:3] + [OUTLINE], "jersey_red": JERSEY_TEAM["red"][:3] + [N4],
            "jersey_green": JERSEY_TEAM["green"][:3] + [N4]}
    sheets = {}
    for name, path in files.items():
        disk = os.path.join(ROOT, "game", path.replace("res://", ""))
        if not os.path.exists(disk):
            problems.append(f"missing {path}")
            continue
        im = Image.open(disk).convert("RGBA")
        sheets[name] = im
        if im.size != (sw, sh):
            problems.append(f"{name}: size {im.size} != {(sw, sh)}")
        colours = {"#%02x%02x%02x" % p[:3] for p in rgba(im) if p[3]}
        want = keys.get(name.replace("_mirror", ""), RAMPS["hair"][1:3] if name.startswith("hair") else [])
        for c in want + ([] if name.startswith("jersey") else [OUTLINE]):
            if c not in colours:
                problems.append(f"{name}: key colour {c} missing")
        try:
            check_pixels(name, im)
        except SystemExit as e:
            problems.append(str(e))
    for a, m in fj["anims"].items():
        n = m["count"]
        if m["start"] + n > fj["columns"] or not 0 <= m["row"] < fj["rows"]:
            problems.append(f"{a}: row/start/count outside the sheet")
        for key in ("hand", "palm", "head", "head_tilt", "airborne", "face"):
            if len(m[key]) != n:
                problems.append(f"{a}: {key} has {len(m[key])} entries, count {n}")
        for key in ("hand", "palm", "head"):
            for x, y in m[key]:
                if not (0 <= x + ORIGIN[0] < W and 0 <= y + ORIGIN[1] < H):
                    problems.append(f"{a}: {key} ({x}, {y}) outside the frame")
        if "body" in sheets:
            for c in range(fj["columns"]):
                box = (c * W, m["row"] * H, c * W + W, m["row"] * H + H)
                filled = sheets["body"].crop(box).getbbox() is not None
                if filled != (m["start"] <= c < m["start"] + n):
                    problems.append(f"{a}: column {c} {'has' if filled else 'lacks'} a body frame")
    if "body" in sheets:  # every look composites without pinholes in its line work
        for team in TEAMS:
            for st in HAIR_STYLES:
                if f"jersey_{team}" not in sheets or "hair_" + st not in sheets:
                    continue
                comp = sheets["body"].copy()
                comp.alpha_composite(sheets[f"jersey_{team}"])
                comp.alpha_composite(sheets["hair_" + st])
                a = comp.split()[3].load()
                for y in range(1, sh - 1):
                    for x in range(1, sw - 1):
                        if not a[x, y] and a[x + 1, y] and a[x - 1, y] and a[x, y + 1] and a[x, y - 1]:
                            problems.append(f"{team}/{st}: pinhole at sheet pixel ({x}, {y})")
    if os.path.exists(PXO):  # the runtime sheets must be what the polished .pxo exports
        derived, fj2, _ = derive()
        for name, im in derived.items():
            if name in sheets and im.tobytes() != sheets[name].tobytes():
                problems.append(f"{name}: differs from the export of athlete_v02.pxo (run export)")
        if json.loads(dump_json(fj2)) != fj:
            problems.append("frames JSON differs from rig/rig_frames.json (run export)")
    else:
        problems.append("athlete_v02.pxo missing")
    if problems:
        print("\n".join(problems))
        sys.exit(1)
    print(json.dumps({"ok": True, "sheets": len(sheets), "anims": len(fj["anims"])}))


# ---------------------------------------------------------------- review images
LOOKS = [  # Vietnamese students first: black and dark brown hair
    {"skin": "skin_light", "hair": "short", "hair_colour": "hair_black", "team": "red"},
    {"skin": "skin_medium", "hair": "side_part", "hair_colour": "hair_black", "team": "green"},
    {"skin": "skin_tan", "hair": "curly", "hair_colour": "hair_dark_brown", "team": "red"},
    {"skin": "skin_light", "hair": "ponytail", "hair_colour": "hair_black", "team": "green"},
    {"skin": "skin_medium", "hair": "long", "hair_colour": "hair_dark_brown", "team": "red"},
    {"skin": "skin_light", "hair": "bun", "hair_colour": "hair_brown", "team": "green"},
]


def composite(sheets, look, left=False):
    comp = sheets["body"].copy()
    comp.alpha_composite(sheets[f"jersey_{look['team']}" + ("_mirror" if left else "")])
    comp.alpha_composite(sheets["hair_" + look["hair"]])
    comp = swap(comp, paperdoll.SKIN_KEY, paperdoll.SKIN_TONES[look["skin"]])
    return swap(comp, paperdoll.HAIR_KEY, paperdoll.HAIR_COLOURS[look["hair_colour"]])


def cell(comp, fj, anim, i, left=False):
    m = fj["anims"][anim]
    im = comp.crop(((m["start"] + i) * W, m["row"] * H, (m["start"] + i + 1) * W, (m["row"] + 1) * H))
    return im.transpose(Image.FLIP_LEFT_RIGHT) if left else im


def draw_ball(img, centre, r=8):
    """A 16 px placeholder ball for the review mocks only (the game has its own ball art)."""
    cx, cy = centre
    for y in range(int(cy - r - 1), int(cy + r + 2)):
        for x in range(int(cx - r - 1), int(cx + r + 2)):
            d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
            if not (0 <= x < img.width and 0 <= y < img.height) or d > r:
                continue
            c = CORE["warm_2"]
            if d > r - 1:
                c = OUTLINE
            elif x + 0.5 - cx < -2 and y + 0.5 - cy < -2:
                c = CORE["warm_3"]
            elif abs(x + 0.5 - cx) < 0.6 or abs(y + 0.5 - cy) < 0.6:
                c = CORE["warm_1"]
            img.putpixel((x, y), hexc(c))


def review(sheets, fj, REVIEW=REVIEW):
    from PIL import ImageDraw
    os.makedirs(REVIEW, exist_ok=True)
    bg = hexc("#71936b")
    # every action, default look, x4, with the ball where the JSON puts it
    comp = composite(sheets, LOOKS[0])
    label_w = 18
    act = Image.new("RGBA", (label_w * 4 + COLUMNS * W * 4, len(ANIMS) * H * 4), bg)
    d = ImageDraw.Draw(act)
    for r, a in enumerate(ANIMS):
        m = fj["anims"][a]
        d.text((4, r * H * 4 + 8), f"{a}\n{m['count']}f {m['fps']}fps", fill=hexc(N4))
        for i in range(m["count"]):
            fr = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            fr.alpha_composite(cell(comp, fj, a, i))
            act.alpha_composite(fr.resize((W * 4, H * 4), Image.NEAREST), (label_w * 4 + i * W * 4, r * H * 4))
    act.save(os.path.join(REVIEW, "athlete_v02_actions_4x.png"))
    # the same with the ball anchor, at 1x and 2x (silhouette check)
    sil = Image.new("RGBA", (COLUMNS * W, len(ANIMS) * H), bg)
    for r, a in enumerate(ANIMS):
        m = fj["anims"][a]
        for i in range(m["count"]):
            fr = cell(comp, fj, a, i)
            sil.alpha_composite(fr, (i * W, r * H))
            if a not in ("steal", "block", "stun", "celebrate", "run", "idle", "dash", "jump"):
                hx, hy = m["hand"][i]
                draw_ball(sil, (i * W + ORIGIN[0] + hx, r * H + ORIGIN[1] + hy))
    sil.save(os.path.join(REVIEW, "athlete_v02_actions_ball_1x.png"))
    sil.resize((sil.width * 2, sil.height * 2), Image.NEAREST).save(
        os.path.join(REVIEW, "athlete_v02_actions_ball_2x.png"))
    black = Image.new("RGBA", sil.size, bg)
    for r, a in enumerate(ANIMS):
        for i in range(fj["anims"][a]["count"]):
            fr = cell(comp, fj, a, i)
            black.alpha_composite(Image.new("RGBA", (W, H), hexc(OUTLINE)), (i * W, r * H), )
            black.paste(Image.new("RGBA", (W, H), bg), (i * W, r * H), fr.split()[3].point(lambda v: 255 - v))
    black.resize((black.width * 2, black.height * 2), Image.NEAREST).save(
        os.path.join(REVIEW, "athlete_v02_silhouettes_2x.png"))
    # lineup: six looks, each idle facing right and dribbling facing left (mirror jersey)
    line = Image.new("RGBA", (len(LOOKS) * (2 * W + 8), H), hexc(N4))
    for k, look in enumerate(LOOKS):
        right = composite(sheets, look)
        left = composite(sheets, look, left=True)
        line.alpha_composite(cell(right, fj, "idle", 0), (k * (2 * W + 8), 0))
        line.alpha_composite(cell(left, fj, "dribble", 0, left=True), (k * (2 * W + 8) + W - 8, 0))
    line.resize((line.width * 4, line.height * 4), Image.NEAREST).save(
        os.path.join(REVIEW, "athlete_v02_lineup_4x.png"))
    # on the v01 court, scaled x2 so the 88 px athlete stands on its floor
    court = Image.open(os.path.join(ROOT, "game/assets/minigames/basketball/side/bb_side_court_bg_v01.png"))
    court = court.convert("RGBA").resize((1280, 720), Image.NEAREST)
    hb = Image.open(os.path.join(ROOT, "game/assets/minigames/basketball/side/bb_side_hoop_back_v01.png")).convert("RGBA")
    hf = Image.open(os.path.join(ROOT, "game/assets/minigames/basketball/side/bb_side_hoop_front_v01.png")).convert("RGBA")
    hb = hb.transpose(Image.FLIP_LEFT_RIGHT).resize((128, 256), Image.NEAREST)
    hf = hf.transpose(Image.FLIP_LEFT_RIGHT).resize((128, 256), Image.NEAREST)
    scene = court.crop((640, 250, 1280, 610))  # the right half: floor line (y 600) -> 350
    scene.alpha_composite(hb, (1152 - 640, 360 - 250))
    shadow = Image.open(os.path.join(ROOT, "game/assets/minigames/basketball/side/bb_side_athlete_shadow_v01.png"))
    shadow = shadow.convert("RGBA").resize((48, 12), Image.NEAREST)
    cast = [  # (look, anim, frame, x, ground y, lift, facing left)
        (0, "dribble", 0, 90, 336, 0, False), (1, "block", 2, 470, 330, 60, True), (2, "shoot", 2, 360, 344, 70, False),
        (3, "run", 2, 230, 322, 0, True), (4, "idle", 0, 560, 318, 0, True), (5, "steal", 1, 300, 340, 0, True),
    ]
    for look_i, a, i, x, gy, lift, left in sorted(cast, key=lambda c: c[4]):
        look = LOOKS[look_i]
        comp_l = composite(sheets, look, left=left)
        fr = cell(comp_l, fj, a, i, left=left)
        scene.alpha_composite(shadow, (x - 24, gy - 6))
        scene.alpha_composite(fr, (x - ORIGIN[0], gy - lift - ORIGIN[1]))
        if a in ("dribble", "shoot"):
            hx, hy = fj["anims"][a]["hand"][i]
            draw_ball(scene, (x + (-hx if left else hx), gy - lift + hy))
    scene.alpha_composite(hf, (1152 - 640, 360 - 250))
    scene.save(os.path.join(REVIEW, "athlete_v02_court_1x.png"))
    scene.resize((1280, 720), Image.NEAREST).save(os.path.join(REVIEW, "athlete_v02_court_2x.png"))
    # animated preview: every action, x3
    frames = []
    for t in range(12):
        f = Image.new("RGBA", (len(ANIMS) * W, H), bg)
        for k, a in enumerate(ANIMS):
            m = fj["anims"][a]
            i = t % m["count"] if m["loop"] else min(t % (m["count"] + 3), m["count"] - 1)
            f.alpha_composite(cell(comp, fj, a, i), (k * W, 0))
        frames.append(f.resize((f.width * 2, f.height * 2), Image.NEAREST).convert("P"))
    frames[0].save(os.path.join(REVIEW, "athlete_v02_anims_x2.gif"), save_all=True, append_images=frames[1:],
                   duration=110, loop=0, disposal=2)


def preview(names=None, scale=4, out="rig_preview.png"):
    poses = load_poses()
    rows = []
    for anim, a in poses["anims"].items():
        if names and anim not in names:
            continue
        rows.append((anim, a["frames"]))
    cols = max(len(f) for _, f in rows)
    sheet = Image.new("RGBA", (cols * W, len(rows) * H), hexc("#71936b"))
    for r, (anim, frames) in enumerate(rows):
        for c, fr in enumerate(frames):
            layers, _ = frame_layers(fr)
            comp = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            for ln in ("body", "jersey", "number", "hair_short"):
                comp.alpha_composite(to_image(layers[ln]))
            sheet.alpha_composite(comp, (c * W, r * H))
    os.makedirs(REVIEW, exist_ok=True)
    sheet.resize((sheet.width * scale, sheet.height * scale), Image.NEAREST).save(os.path.join(REVIEW, out))
    sheet.save(os.path.join(REVIEW, out.replace(".png", "_1x.png")))


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "export"
    if cmd == "rig":
        rig()
    elif cmd == "export":
        export()
    elif cmd == "--check":
        check()
    elif cmd == "rigreview":  # review images straight from the rig strips (before Pixelorama), into argv[2]
        meta = load_rig_meta()
        strips = {ln: Image.open(os.path.join(RIG_DIR, f"strip_{ln}.png")).convert("RGBA") for ln in RIG_LAYERS}
        lay = {ln: [im.crop((k * W, 0, k * W + W, H)) for k in range(meta["frames"])] for ln, im in strips.items()}
        review(runtime_sheets(lay, meta), frames_json(meta), sys.argv[2])
    elif cmd == "preview":
        preview(sys.argv[2].split(",") if len(sys.argv) > 2 else None)
    else:
        raise SystemExit(__doc__)
