"""Basketball athletes v01 (G8): the 16x32 campus character as a versus-match player, drawn in code.

Code-drawn pixel art (no image model), in the manner of char_paperdoll_v02/make_paperdoll.py: the head and hair
are that script's own label grids (imported, so an athlete has the campus character's head, proportions and
outline), the body is a small rig. A pose places the torso, two arms and two legs by their joints; the rig
stamps them as region labels, far limbs first, closes the silhouette with a 1 px outline and shades it with the
paperdoll's rules (light from the top left, far limbs a shade darker, lit outline pixels take the darkest shade
of the fill they hold).

Every colour is read from game/art_source/palettes/upl_core_v1.json (the paperdoll's avatar ramps are mapped to
the nearest core colours); the script stops on any other colour or a half-transparent pixel.

Four sheets, one layout (athlete_frames.json): teams red (#c46c56) and green (#527a49), variant a (short dark
hair, light skin) and variant b (brown bun, medium skin). Sleeveless jersey with a pale trim, dark shorts with
a team stripe, white shoes. Frames are 16x32 with the feet on the bottom row; `side` faces right. A jump is a
pose only: the game lifts the sprite by its height. The ball is never drawn.

    python make_athlete.py [<runtime_out_dir> <review_out_dir> <frames_json>]

From the repository root, with no arguments, it writes game/assets/minigames/basketball/athlete,
game/art_source/char_athlete_v01/review and game/data/minigames/basketball/athlete_frames.json.
"""
from PIL import Image
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(HERE, "..", "char_paperdoll_v02"))
import make_paperdoll as paperdoll  # noqa: E402  (head and hair label grids)

W, H = 16, 32


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


with open(os.path.join(HERE, "..", "palettes", "upl_core_v1.json"), encoding="utf-8") as _f:
    PAL = {c["name"]: hexc(c["hex"]) for c in json.load(_f)["colors"]}
OUT, DEEP = PAL["outline"], PAL["deep_shade"]
N1, N2, N3, N4 = (PAL["neutral_%d" % i] for i in (1, 2, 3, 4))
V1, V2, V3 = (PAL["vegetation_%d" % i] for i in (1, 2, 3))
E1, E2, E3 = (PAL["earth_%d" % i] for i in (1, 2, 3))
R1, R2 = PAL["warm_1"], PAL["warm_2"]
S1, S2, S3, S4 = (PAL["skin_%d" % i] for i in (1, 2, 3, 4))

# Ramps: highlight, base, shade, deep (the lit outline).
TEAMS = {"red": [R2, R2, R1, S1], "green": [V3, V2, V1, OUT]}
VARIANTS = {
    "a": {"hair": "short", "skin": [S4, S4, S3, S2], "hair_ramp": [DEEP, OUT, OUT, OUT]},
    "b": {"hair": "bun", "skin": [S4, S3, S2, S1], "hair_ramp": [E3, E2, E1, E1]},
}
SHORTS = [N1, DEEP, DEEP, OUT]
SHOE = [N4, N4, N3, N2]
TRIM = N4

# ---------------------------------------------------------------- labels
# O outline; F face, E eye, N neck (paperdoll head); G H M D hair, k its skin shadow (paperdoll hair);
# T jersey, t trim; U shorts, u far-leg shorts, v team stripe; A near arm, a far arm, B/b the front views' lit and
# shaded arm; L near leg, l far leg; S shoe, s far shoe.
FIXED = {"E": ("eye", 0), "G": ("hair", 0), "H": ("hair", 1), "M": ("hair", 2), "D": ("hair", 3), "k": ("skin", 2),
         "A": ("skin", 1), "a": ("skin", 2), "l": ("skin", 2), "B": ("skin", 1), "b": ("skin", 2), "u": ("shorts", 3),
         "s": ("shoe", 2), "t": ("trim", 0), "v": ("jersey", 1)}
AUTO = {"F": "skin", "N": "skin", "L": "skin", "T": "jersey", "U": "shorts", "S": "shoe"}
GROUP = {"F": "head", "N": "head", "E": "head", "k": "head", "G": "head", "H": "head", "M": "head", "D": "head",
         "A": "arm", "L": "leg", "T": "jersey", "t": "jersey", "U": "shorts", "v": "shorts", "S": "shoe"}


def line(x0, y0, x1, y1):
    """Bresenham, both ends included."""
    dx, dy = abs(x1 - x0), abs(y1 - y0)
    sx, sy = (1 if x1 > x0 else -1), (1 if y1 > y0 else -1)
    err, pts = dx - dy, []
    while True:
        pts.append((x0, y0))
        if (x0, y0) == (x1, y1):
            return pts
        e2 = 2 * err
        if e2 > -dy:
            err -= dy
            x0 += sx
        if e2 < dx:
            err += dx
            y0 += sy


def limb(points, label, thick=2):
    """A jointed limb as cells {(x, y): label}; 2 px across its direction of travel. Returns cells in path order."""
    cells = {}
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        steep = abs(y1 - y0) >= abs(x1 - x0)
        for x, y in line(x0, y0, x1, y1):
            cells.setdefault((x, y), label)
            if thick == 2:
                cells.setdefault((x + 1, y) if steep else (x, y + 1), label)
    return cells


SHOES = {  # from the ankle's top-left pixel
    "flat": [(0, 0), (1, 0), (0, 1), (1, 1), (2, 1)],  # on the ground, toe to the right
    "flat_l": [(0, 0), (1, 0), (-1, 1), (0, 1), (1, 1)],  # the front views' left foot, toe outwards
    "comp": [(0, 0), (1, 0), (0, 1), (1, 1)],  # in the air or seen end-on
    "toe": [(0, 0), (1, 0), (1, 1), (2, 1)],  # pointing down, in a jump
    "heel": [(0, 0), (1, 0), (-1, 0), (0, 1)],  # kicked up behind, the sole to the left
}


def leg(points, far, shoe, shorts=2):
    """Leg cells: the first `shorts` rows of the path are the shorts, the rest skin, then the shoe."""
    skin, cloth, foot = ("l", "u", "s") if far else ("L", "U", "S")
    cells = limb(points, skin)
    top = points[0][1]
    for (x, y) in list(cells):
        if y < top + shorts:
            cells[(x, y)] = cloth
    ax, ay = points[-1]
    for dx, dy in SHOES[shoe]:
        cells[(ax + dx, ay + 1 + dy)] = foot
    return cells


def head_cells(view, hair, dx=0, dy=0):
    upper = {"down": paperdoll.DOWN_UPPER, "up": paperdoll.UP_UPPER, "side": paperdoll.SIDE_UPPER}[view]
    cells = {}
    for grid in (upper[:16], paperdoll.HAIR[hair][view]):
        for y, row in enumerate(grid):
            for x, ch in enumerate(row):
                if ch != ".":
                    cells[(x + dx, y + dy)] = ch
    return cells


class Canvas:
    def __init__(self):
        self.g = [["."] * W for _ in range(H)]

    def stamp(self, cells, halo=""):
        """Draw a part over what is there. `halo` (letters of L R U D) outlines it against the parts it covers."""
        for (x, y), ch in cells.items():
            assert 0 <= x < W and 0 <= y < H, ("part outside the frame", x, y, ch)
            self.g[y][x] = ch
        for side, (dx, dy) in (("L", (-1, 0)), ("R", (1, 0)), ("U", (0, -1)), ("D", (0, 1))):
            if side not in halo:
                continue
            for (x, y), ch in cells.items():
                nx, ny = x + dx, y + dy
                if ch != "O" and (nx, ny) not in cells and 0 <= nx < W and 0 <= ny < H \
                        and self.g[ny][nx] not in ".O":
                    self.g[ny][nx] = "O"

    def close(self):
        """Outline every empty pixel that touches a fill."""
        g = self.g
        for y in range(H):
            for x in range(W):
                if g[y][x] in ".O":
                    continue
                assert 0 < x < W - 1 and 0 < y < H - 1, ("fill on the frame edge", x, y, g[y][x])
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if g[ny][nx] == ".":
                        g[ny][nx] = "O"
        return g


def rnd(v):
    return int(v + 0.5) if v >= 0 else -int(-v + 0.5)


# ---------------------------------------------------------------- side view (faces right)
def side_frame(hair, ox=0, drop=0, lean=0, squash=0, head=(0, 0), na=None, fa=None, nl=None, fl=None,
               ns="flat", fs="flat", halo="LD", shorts=1):
    """drop: the hips and all above them come down (bent knees). lean: the shoulders lead the hips by this many
    px. squash: breathing, the head and shoulders one px lower. na/fa: near and far arm as offsets from the
    shoulder. nl/fl: near and far leg from the hip to the ankle (absolute, before ox)."""
    c = Canvas()
    sx, sy = 7 + lean, 17 + drop + squash
    move = lambda pts, bx, by: [(bx + ox + x, by + y) for x, y in pts]  # noqa: E731
    if fa:
        c.stamp(limb(move(fa, sx + 1, sy), "a"))
    c.stamp(leg(move(fl, 0, 0), True, fs, shorts))
    c.stamp(leg(move(nl, 0, 0), False, ns, shorts))
    torso = {}
    for y in range(16 + squash, 25):
        shift = rnd(lean * (24 - y) / 8.0)
        for x in range(5, 11):
            torso[(x + ox + shift, y + drop)] = "T" if y < 23 else "U"
        if y == 16 + squash:
            for x in (8, 9, 10):
                torso[(x + ox + shift, y + drop)] = "t"
        if y >= 23:
            torso[(8 + ox + shift, y + drop)] = "v"
    c.stamp(torso)
    c.stamp(head_cells("side", hair, ox + lean + head[0], drop + squash + head[1]))
    if na:
        c.stamp(limb(move(na, sx, sy), "A"), halo)
    return c.close()


UP = [(0, 0), (6, 0), (7, -1)]  # a raised arm: forward under the chin, then up in front of the face
SIDE = {
    # ready stance: knees bent, hands forward
    "idle": [
        dict(drop=1, na=[(0, 0), (0, 3), (3, 4)], fa=[(0, 0), (2, 3), (5, 3)],
             fl=[(5, 26), (4, 28)], nl=[(8, 26), (9, 28)]),
        dict(drop=1, squash=1, na=[(0, 0), (0, 3), (3, 4)], fa=[(0, 0), (2, 3), (5, 3)],
             fl=[(5, 26), (4, 28)], nl=[(8, 26), (9, 28)]),
    ],
    "run": [
        dict(lean=1, na=[(0, 0), (-2, 2), (-4, 4)], fa=[(0, 0), (3, 2), (4, 0)],
             nl=[(8, 25), (11, 27), (12, 28)], fl=[(5, 25), (3, 26), (2, 27)], fs="heel"),
        dict(lean=1, drop=1, na=[(0, 0), (0, 3), (2, 4)],
             nl=[(7, 26), (7, 28)], fl=[(6, 26), (4, 27)], fs="heel"),
        dict(lean=1, na=[(0, 0), (3, 2), (4, 0)], fa=[(0, 0), (-3, 2), (-5, 4)],
             fl=[(5, 25), (9, 27), (11, 28)], nl=[(8, 25), (6, 26), (4, 27)], ns="heel"),
        dict(lean=1, drop=1, na=[(0, 0), (0, 3), (2, 4)],
             fl=[(6, 26), (6, 28)], nl=[(8, 26), (5, 27)], ns="heel"),
    ],
    "dribble": [
        dict(lean=1, drop=1, na=[(0, 0), (3, 1), (5, 1)], fa=[(0, 0), (-3, 2), (-4, 3)],
             nl=[(8, 26), (11, 27), (12, 28)], fl=[(5, 26), (3, 27)], fs="heel"),
        dict(lean=1, drop=1, na=[(0, 0), (3, 2), (5, 4)], fa=[(0, 0), (-3, 2), (-4, 3)],
             nl=[(7, 26), (7, 28)], fl=[(6, 26), (4, 27)], fs="heel"),
        dict(lean=1, drop=1, na=[(0, 0), (2, 3), (4, 7)], fa=[(0, 0), (-3, 2), (-4, 3)],
             fl=[(5, 26), (9, 27), (11, 28)], nl=[(8, 26), (5, 27)], ns="heel"),
        dict(lean=1, drop=1, na=[(0, 0), (3, 2), (5, 4)], fa=[(0, 0), (-3, 2), (-4, 3)],
             fl=[(6, 26), (6, 28)], nl=[(8, 26), (5, 27)], ns="heel"),
    ],
    # gather, jump with the arms up, follow-through
    "shoot": [
        dict(drop=1, squash=1, na=[(0, 0), (1, 3), (4, 1)], fa=[(0, 0), (3, 2), (5, 0)],
             fl=[(5, 26), (4, 28)], nl=[(8, 26), (9, 28)]),
        dict(ox=-2, na=UP + [(7, -13)], fa=UP + [(7, -13)], halo="D",
             fl=[(5, 25), (5, 28)], nl=[(8, 25), (8, 28)], ns="toe", fs="toe"),
        dict(ox=-2, na=UP + [(7, -14), (9, -13)], fa=[(0, 0), (4, 1), (6, 0)], halo="D",
             fl=[(5, 25), (5, 28)], nl=[(8, 25), (8, 28)], ns="toe", fs="toe"),
    ],
    # pump fake: the ball goes up, the feet stay down
    "fake": [
        dict(ox=-2, drop=1, na=UP + [(7, -11)], fa=UP + [(7, -11)], halo="D",
             fl=[(5, 26), (3, 28)], nl=[(8, 26), (10, 28)]),
        dict(drop=1, squash=1, na=[(0, 0), (1, 3), (4, 1)], fa=[(0, 0), (3, 2), (5, 0)],
             fl=[(5, 26), (3, 28)], nl=[(8, 26), (10, 28)]),
    ],
    # reach, one arm stretched up, hang
    "dunk": [
        dict(ox=-1, lean=1, na=[(0, 0), (5, -1), (6, -3), (6, -9)], fa=[(0, 0), (-3, 2), (-4, 4)], halo="D",
             nl=[(8, 25), (11, 26)], fl=[(5, 25), (4, 28)], ns="comp", fs="toe"),
        dict(ox=-2, na=UP + [(7, -16)], fa=[(0, 0), (-3, 2), (-5, 2)], halo="D",
             nl=[(8, 25), (8, 26), (6, 27)], fl=[(5, 25), (4, 28)], ns="heel", fs="toe"),
        dict(ox=-1, lean=-1, na=UP + [(7, -16)], fa=UP + [(7, -16)], halo="D",
             nl=[(8, 25), (10, 28)], fl=[(5, 25), (8, 28)], ns="toe", fs="toe"),
    ],
    # lunge with the arm out, then the swipe down
    "steal": [
        dict(ox=-1, lean=2, drop=1, squash=1, na=[(0, 0), (6, 0)], fa=[(0, 0), (-4, 2)], halo="D",
             nl=[(8, 26), (11, 28)], fl=[(5, 26), (2, 28)]),
        dict(ox=-1, lean=2, drop=1, squash=1, na=[(0, 0), (4, 3), (5, 5)], fa=[(0, 0), (-4, 1)],
             nl=[(8, 26), (11, 28)], fl=[(5, 26), (2, 28)]),
    ],
    # the jump, then both arms up
    "block": [
        dict(ox=-2, drop=1, squash=1, na=UP + [(7, -6)], fa=UP + [(7, -6)], halo="D",
             fl=[(5, 26), (4, 28)], nl=[(8, 26), (9, 28)]),
        dict(ox=-2, drop=1, na=UP + [(7, -17)], fa=[(0, 0), (-1, -17)], halo="D",
             fl=[(5, 26), (5, 28)], nl=[(8, 26), (8, 28)], ns="toe", fs="toe"),
    ],
    # leaning sprint, arms trailing
    "dash": [
        dict(ox=-2, lean=3, drop=1, squash=1, na=[(0, 0), (-4, 1), (-7, 0)], fa=[(0, 0), (-4, 3), (-7, 3)], halo="D",
             nl=[(8, 26), (12, 28)], fl=[(5, 26), (4, 27)], fs="heel"),
        dict(ox=-2, lean=3, drop=1, squash=1, na=[(0, 0), (-4, 2), (-7, 2)], fa=[(0, 0), (-4, 0), (-7, -1)], halo="D",
             fl=[(6, 26), (11, 28)], nl=[(7, 26), (5, 27)], ns="heel"),
    ],
    # chest pass: wind up, push
    "pass": [
        dict(drop=1, na=[(0, 0), (0, 3), (3, 2)], fa=[(0, 0), (2, 3), (4, 2)],
             fl=[(5, 26), (4, 28)], nl=[(8, 26), (8, 28)]),
        dict(ox=-1, drop=1, lean=1, na=[(0, 0), (6, 0)], fa=[(0, 0), (6, 1)], halo="D",
             fl=[(5, 26), (3, 28)], nl=[(8, 26), (11, 28)]),
    ],
    # arms up, then a fist pump
    "celebrate": [
        dict(ox=-2, drop=1, na=UP + [(7, -17)], fa=[(0, 0), (-1, -17)], halo="D",
             fl=[(5, 26), (4, 28)], nl=[(8, 26), (9, 28)]),
        dict(ox=-1, drop=1, squash=1, na=UP + [(7, -8)], fa=[(0, 0), (-3, 2), (-4, 4)], halo="D",
             fl=[(5, 26), (4, 28)], nl=[(8, 26), (9, 28)]),
    ],
}


# ---------------------------------------------------------------- front and back views
def front_frame(view, hair, drop=0, squash=0, la=None, ra=None, ll=3, rl=3, back=False):
    """la/ra: the arm on the screen's left and right, absolute points (1 px wide). ll/rl: rows of bare leg under
    the shorts; a lifted leg is shorter and its foot is off the ground."""
    c = Canvas()
    hip = 25 + drop
    for x0, rows, toe in ((5, ll, "flat_l"), (9, rl, "flat")):
        lifted = hip + rows < 28
        pts = [(x0, hip), (x0, hip + rows)]
        cells = leg(pts, lifted, "comp" if lifted else toe, shorts=1)
        c.stamp(cells)
    torso = {}
    for y in range(16 + squash, 25):
        for x in range(4, 12):
            torso[(x, y + drop)] = "T" if y < 23 else "U"
    top = 16 + squash + drop
    if view == "down":  # V neck
        for x, ch in ((6, "t"), (7, "N"), (8, "N"), (9, "t")):
            torso[(x, top)] = ch
        torso[(7, top + 1)] = torso[(8, top + 1)] = "t"
    else:  # back: the neckline and a pale number block
        for x in (6, 7, 8, 9):
            torso[(x, top)] = "t"
        for y in (top + 3, top + 4, top + 5):
            torso[(7, y)] = torso[(8, y)] = "t"
    for y in (23 + drop, 24 + drop):
        torso[(4, y)] = torso[(11, y)] = "v"
    torso[(7, 24 + drop)] = torso[(8, 24 + drop)] = "O"
    c.stamp(torso)
    for pts, right in ((la, False), (ra, True)):
        cells = limb(pts, "B")
        if right:  # the arm away from the light: its outer column is in shade
            for (x, y) in cells:
                if (x + 1, y) not in cells:
                    cells[(x, y)] = "b"
        c.stamp(cells)
    c.stamp(head_cells(view, hair, 0, drop + squash))
    return c.close()


def front_poses(view):
    """Idle, run and dribble seen from the front (down) or the back (up). An arm is the pair of rows it spans
    down the body's side; one that swings towards the camera is longer. The ball hand is the right hand: the
    screen's left arm from the front, its right arm from the back."""
    lx, rx = 1, 13

    def arms(left, right, shift=0):
        return ([(lx, left[0] + shift), (lx, left[1] + shift)], [(rx, right[0] + shift), (rx, right[1] + shift)])

    out = {"idle": [], "run": [], "dribble": []}
    for squash in (0, 1):
        la, ra = arms((17, 23), (17, 23), squash)
        out["idle"].append(dict(squash=squash, la=la, ra=ra))
    # run: left foot down, passing, right foot down, passing; the opposite arm swings forward.
    swing = [((17, 20), (17, 25)), ((17, 22), (17, 22)), ((17, 25), (17, 20)), ((17, 22), (17, 22))]
    legs = [(3, 1), (3, 3), (1, 3), (3, 3)]
    for i in range(4):
        drop = i % 2
        la, ra = arms(swing[i][0], swing[i][1], drop)
        out["run"].append(dict(drop=drop, la=la, ra=ra, ll=legs[i][0] - drop, rl=legs[i][1] - drop))
        ball, free = (17, (20, 23, 26, 23)[i]), (17, 21)
        la, ra = arms(ball, free, 1) if view == "down" else arms(free, ball, 1)
        out["dribble"].append(dict(drop=1, la=la, ra=ra, ll=max(legs[i][0] - 1, 1), rl=max(legs[i][1] - 1, 1)))
    return out


# ---------------------------------------------------------------- sheet layout
COLUMNS = 10
ROWS = [  # (view, [(anim, frames)])
    ("down", [("idle", 2), ("run", 4), ("dribble", 4)]),
    ("up", [("idle", 2), ("run", 4), ("dribble", 4)]),
    ("side", [("idle", 2), ("run", 4), ("dribble", 4)]),
    ("side", [("shoot", 3), ("fake", 2), ("dunk", 3), ("steal", 2)]),
    ("side", [("block", 2), ("dash", 2), ("pass", 2), ("celebrate", 2)]),
]


def layout():
    anims = {}
    for row, (view, items) in enumerate(ROWS):
        col = 0
        for name, count in items:
            anims.setdefault(name, {})[view] = [row, col, count]
            col += count
        assert col <= COLUMNS
    return {"frame": [W, H], "columns": COLUMNS, "anims": anims}


def labels(view, anim, index, hair):
    if view == "side":
        assert len(SIDE[anim]) == dict(sum((items for _, items in ROWS), []))[anim], anim
        return side_frame(hair, **SIDE[anim][index])
    return front_frame(view, hair, **front_poses(view)[anim][index])


# ---------------------------------------------------------------- colour (the paperdoll's shading rules)
def colour(g, ramps):
    def same(y, x, grp):
        return 0 <= y < H and 0 <= x < W and GROUP.get(g[y][x]) == grp

    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    def ramp_of(ch):
        return ramps[FIXED[ch][0] if ch in FIXED else AUTO[ch]]

    for y in range(H):
        for x in range(W):
            ch = g[y][x]
            if ch == ".":
                continue
            if ch == "O":
                img.putpixel((x, y), OUT)
            elif ch in FIXED:
                img.putpixel((x, y), ramp_of(ch)[FIXED[ch][1]])
            else:
                grp = GROUP[ch]
                right, down = not same(y, x + 1, grp), not same(y + 1, x, grp)
                up, left = not same(y - 1, x, grp), not same(y, x - 1, grp)
                idx = 1
                if right and down:
                    idx = 3 if not (up or left) else 2
                elif right or down:
                    idx = 2
                elif up and left:
                    idx = 0
                img.putpixel((x, y), ramp_of(ch)[idx])
    # Selective outline: an outline pixel on the lit (top or left) outside of a fill takes that fill's deep shade.
    for y in range(H):
        for x in range(W):
            if g[y][x] != "O":
                continue
            for dy, dx in ((1, 0), (0, 1)):
                ny, nx, oy, ox = y + dy, x + dx, y - dy, x - dx
                if ny < H and nx < W and g[ny][nx] not in ".OEtv":
                    if not (0 <= oy and 0 <= ox) or g[oy][ox] == ".":
                        img.putpixel((x, y), ramp_of(g[ny][nx])[3])
                        break
    return img


def build(team, variant):
    look = VARIANTS[variant]
    ramps = {"skin": look["skin"], "hair": look["hair_ramp"], "jersey": TEAMS[team], "shorts": SHORTS,
             "shoe": SHOE, "trim": [TRIM] * 4, "eye": [OUT] * 4}
    sheet = Image.new("RGBA", (COLUMNS * W, len(ROWS) * H), (0, 0, 0, 0))
    for row, (view, items) in enumerate(ROWS):
        col = 0
        for anim, count in items:
            for i in range(count):
                g = labels(view, anim, i, look["hair"])
                assert any(ch == "O" for ch in g[H - 1]), ("feet are not on the bottom row", view, anim, i)
                sheet.alpha_composite(colour(g, ramps), ((col + i) * W, row * H))
            col += count
    return sheet


def check(name, im):
    palette = set(PAL.values())
    for _, p in im.getcolors(1 << 20):
        if p[3] not in (0, 255):
            sys.exit(f"{name}: half-transparent pixel {p}")
        if p[3] and p not in palette:
            sys.exit(f"{name}: colour {p} is not in upl_core_v1")


# ---------------------------------------------------------------- review sheets
FONT = {  # 3x5, for the contact sheet's labels
    "A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110",
    "E": "111100110100111", "F": "111100110100100", "G": "011100101101011", "H": "101101111101101",
    "I": "111010010010111", "K": "101110100110101", "L": "100100100100111", "M": "101111111101101",
    "N": "110101101101101", "O": "010101101101010", "P": "110101110100100", "R": "110101110101101",
    "S": "011100010001110", "T": "111010010010010", "U": "101101101101111", "W": "101101101111101",
    " ": "000000000000000",
}


def text(im, x, y, label, c):
    for ch in label.upper():
        for i, bit in enumerate(FONT[ch]):
            if bit == "1":
                im.putpixel((x + i % 3, y + i // 3), c)
        x += 4


def contact_sheet(sheets, frames):
    """Each animation's frames in a row with its name, for red_a and green_b, on the court's green."""
    rows = [(view, anim, col, count, row) for row, (view, items) in enumerate(ROWS)
            for anim, col, count in ((a, frames["anims"][a][view][1], n) for a, n in items)]
    label_w, gap, pad = 66, 6, 4
    width = label_w + 2 * (4 * (W + 2)) + gap + pad
    im = Image.new("RGBA", (width, pad + len(rows) * (H + 4)), V1)
    for i, (view, anim, col, count, row) in enumerate(rows):
        y = pad + i * (H + 4)
        text(im, pad, y + 14, f"{anim} {view}", N4)
        for k, name in enumerate(("red_a", "green_b")):
            x0 = label_w + k * (4 * (W + 2) + gap)
            for f in range(count):
                cell = sheets[name].crop(((col + f) * W, row * H, (col + f + 1) * W, (row + 1) * H))
                im.alpha_composite(cell, (x0 + f * (W + 2), y))
    return im


def main():
    args = sys.argv[1:]
    runtime = args[0] if len(args) > 0 else os.path.join(ROOT, "game/assets/minigames/basketball/athlete")
    review = args[1] if len(args) > 1 else os.path.join(HERE, "review")
    frames_json = args[2] if len(args) > 2 else os.path.join(ROOT, "game/data/minigames/basketball/athlete_frames.json")
    for d in (runtime, review, os.path.dirname(frames_json)):
        os.makedirs(d, exist_ok=True)
    frames = layout()
    sheets = {f"{team}_{variant}": build(team, variant) for team in TEAMS for variant in VARIANTS}
    for name, im in sheets.items():
        check(name, im)
        im.save(os.path.join(runtime, f"char_athlete_v01_{name}.png"))
        flat = Image.new("RGBA", im.size, V1)
        flat.alpha_composite(im)
        flat.save(os.path.join(review, f"char_athlete_v01_{name}_1x.png"))
        flat.resize((im.width * 4, im.height * 4), Image.NEAREST).save(
            os.path.join(review, f"char_athlete_v01_{name}_4x.png"))
    with open(frames_json, "w", encoding="utf-8", newline="\n") as f:
        f.write("{\n  \"frame\": [%d, %d],\n  \"columns\": %d,\n  \"anims\": {\n" % (W, H, COLUMNS))
        f.write(",\n".join("    %s: %s" % (json.dumps(a), json.dumps(d)) for a, d in frames["anims"].items()))
        f.write("\n  }\n}\n")
    poses = contact_sheet(sheets, frames)
    poses.resize((poses.width * 4, poses.height * 4), Image.NEAREST).save(os.path.join(review, "athlete_poses_4x.png"))
    print(json.dumps({"ok": True, "sheets": sorted(sheets), "size": list(sheets["red_a"].size)}))


if __name__ == "__main__":
    main()
