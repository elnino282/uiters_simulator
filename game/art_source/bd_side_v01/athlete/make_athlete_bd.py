"""Badminton athlete moves (PD-074): a full set of badminton poses for the v02 athlete, drawn by the same code rig.

Code-drawn pixel art (no image model, no paid API), at the owner's request (2026-11-25: extend the existing rig;
2026-11-26: "hoàn thiện đầy đủ art"). Like game/art_source/football_side_v01/athlete/make_athlete_fb.py it reuses
game/art_source/bb_side_v02/athlete/make_athlete_v02.py unchanged: the same parts, palette, layers and checks, with
this folder's pose table (badminton_poses.json) and its own runtime sheets. There is no Pixelorama polish: the runtime
sheets are exported straight from the rig strips (draft art, see README.md).

The racket is not in the sheets. Each frame's `racket` (degrees clockwise from screen right, in the pose table) becomes
the index of one of the 16 racket frames of bd_side_v01_racket.png in the frames JSON, laid on the `hand` anchor.

    python make_athlete_bd.py rig        # badminton_poses.json -> rig/ strips and rig_frames.json
    python make_athlete_bd.py export     # rig/ -> game/assets/minigames/badminton/side_v01/athlete_bd_*.png + frames JSON
    python make_athlete_bd.py --check    # runtime sheets match the rig and the frames JSON
    python make_athlete_bd.py preview [anim,anim]   # review/rig_preview.png, with the racket
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "game/art_source/bb_side_v02/athlete"))
import make_athlete_v02 as M  # noqa: E402
from PIL import Image  # noqa: E402

POSES = os.path.join(HERE, "badminton_poses.json")
RES_BASKETBALL = "res://assets/minigames/basketball/side_v02/"
RES_BADMINTON = "res://assets/minigames/badminton/side_v01/"
RACKET_SHEET = os.path.join(ROOT, "game/assets/minigames/badminton/side_v01/bd_side_v01_racket.png")
RACKET = 80
DIRECTIONS = 16

M.RIG_DIR = os.path.join(HERE, "rig")
M.REVIEW = os.path.join(HERE, "review")
M.POSES = POSES
M.RUNTIME = os.path.join(ROOT, "game/assets/minigames/badminton/side_v01")
M.FRAMES_JSON = os.path.join(ROOT, "game/data/minigames/badminton/athlete_bd_frames.json")
M.PREFIX = "athlete_bd_"
# check() compares the runtime sheets with derive() whenever this path exists; derive() reads the rig here.
M.PXO = POSES
with open(POSES, encoding="utf-8") as f:
    POSE_TABLE = json.load(f)["anims"]
M.ANIMS = list(POSE_TABLE)

_frames_json = M.frames_json


def direction(degrees):
    return round(degrees / (360.0 / DIRECTIONS)) % DIRECTIONS


def _retarget(value):
    if isinstance(value, str):
        return value.replace(RES_BASKETBALL, RES_BADMINTON)
    if isinstance(value, dict):
        return {k: _retarget(v) for k, v in value.items()}
    if isinstance(value, list):
        return [_retarget(v) for v in value]
    return value


def frames_json(meta):
    fj = _retarget(_frames_json(meta))
    fj["anchor_note"] = ("Per-frame points relative to the origin (x right, y down), all inside the frame. hand: the "
                         "racket hand (the grip's holding point goes here). palm: the same point. racket: which of the "
                         "16 frames of bd_side_v01_racket.png to lay on it (frame k points k * 22.5 degrees clockwise "
                         "from screen right; a mirrored athlete mirrors the racket). head, head_tilt, face: as in "
                         "athlete_v02_frames.json. The racket and the shuttle are never drawn in the sheets.")
    for name, anim in fj["anims"].items():
        anim["racket"] = [direction(frame["racket"]) for frame in POSE_TABLE[name]["frames"]]
    return fj


def derive():
    """Runtime sheets straight from the rig strips (the badminton set has no Pixelorama pass)."""
    meta = M.load_rig_meta()
    strips = {ln: Image.open(os.path.join(M.RIG_DIR, f"strip_{ln}.png")).convert("RGBA") for ln in M.RIG_LAYERS}
    layers = {ln: [im.crop((k * M.W, 0, k * M.W + M.W, M.H)) for k in range(meta["frames"])]
              for ln, im in strips.items()}
    sheets = M.runtime_sheets(layers, meta)
    for name, im in sheets.items():
        M.check_pixels(name, im)
    return sheets, frames_json(meta), meta


M.frames_json = frames_json
M.derive = derive


def export():
    sheets, fj, _ = derive()
    os.makedirs(M.RUNTIME, exist_ok=True)
    for name, im in sheets.items():
        im.save(os.path.join(M.RUNTIME, M.PREFIX + name + ".png"))
    os.makedirs(os.path.dirname(M.FRAMES_JSON), exist_ok=True)
    with open(M.FRAMES_JSON, "w", encoding="utf-8") as f:
        f.write(M.dump_json(fj))
    review(sheets, fj)
    print(json.dumps({"ok": True, "sheets": len(sheets), "size": list(sheets["body"].size)}))


# A review cell: the 64x96 frame with room round it for the racket.
PAD = (44, 40)
CELL = (M.W + PAD[0] * 2, M.H + PAD[1])


def with_racket(frame, hand, index):
    """One frame on a review cell with the racket laid on its hand anchor."""
    cell = Image.new("RGBA", CELL, (0, 0, 0, 0))
    cell.alpha_composite(frame, (PAD[0], PAD[1]))
    if os.path.exists(RACKET_SHEET):
        with Image.open(RACKET_SHEET) as sheet:
            racket = sheet.convert("RGBA").crop((index * RACKET, 0, (index + 1) * RACKET, RACKET))
        at = (PAD[0] + M.ORIGIN[0] + hand[0] - RACKET // 2, PAD[1] + M.ORIGIN[1] + hand[1] - RACKET // 2)
        cell.alpha_composite(racket, at)
    return cell


def review(sheets, fj):
    """Every move in the default look at 3x with its racket, plus an animated preview."""
    from PIL import ImageDraw
    os.makedirs(M.REVIEW, exist_ok=True)
    bg = M.hexc("#558999")
    comp = M.composite(sheets, M.LOOKS[0])
    label = 72
    scale = 3
    act = Image.new("RGBA", (label + M.COLUMNS * CELL[0] * scale, len(M.ANIMS) * CELL[1] * scale), bg)
    d = ImageDraw.Draw(act)
    for r, a in enumerate(M.ANIMS):
        m = fj["anims"][a]
        d.text((4, r * CELL[1] * scale + 8), f"{a}\n{m['count']}f {m['fps']}fps", fill=M.hexc(M.N4))
        for i in range(m["count"]):
            cell = with_racket(M.cell(comp, fj, a, i), m["hand"][i], m["racket"][i])
            act.alpha_composite(cell.resize((CELL[0] * scale, CELL[1] * scale), Image.NEAREST),
                                (label + i * CELL[0] * scale, r * CELL[1] * scale))
    act.save(os.path.join(M.REVIEW, "athlete_bd_moves_3x.png"))
    frames = []
    for t in range(12):
        f = Image.new("RGBA", (len(M.ANIMS) * CELL[0], CELL[1]), bg)
        for k, a in enumerate(M.ANIMS):
            m = fj["anims"][a]
            i = t % m["count"] if m["loop"] else min(t % (m["count"] + 3), m["count"] - 1)
            f.alpha_composite(with_racket(M.cell(comp, fj, a, i), m["hand"][i], m["racket"][i]), (k * CELL[0], 0))
        frames.append(f.resize((f.width * 2, f.height * 2), Image.NEAREST).convert("P"))
    frames[0].save(os.path.join(M.REVIEW, "athlete_bd_moves_x2.gif"), save_all=True, append_images=frames[1:],
                   duration=110, loop=0, disposal=2)


def preview(names=None, scale=3):
    """The rig's render of the poses (default look: body, jersey 7, short hair) with the racket, into
    review/rig_preview.png."""
    rows = [(a, v["frames"]) for a, v in POSE_TABLE.items() if not names or a in names]
    sheet = Image.new("RGBA", (max(len(f) for _, f in rows) * CELL[0], len(rows) * CELL[1]), M.hexc("#558999"))
    for r, (name, frames) in enumerate(rows):
        for c, fr in enumerate(frames):
            M.CLIPPED.clear()
            layers, info = M.frame_layers(fr)
            if M.CLIPPED:
                print(f"warning: {name} frame {c} touches the frame edge")
            frame = Image.new("RGBA", (M.W, M.H), (0, 0, 0, 0))
            for ln in ("body", "jersey", "number_7", "hair_short"):
                frame.alpha_composite(M.to_image(layers[ln]))
            _, hand = M.ball_anchor(fr, POSE_TABLE[name], info)
            sheet.alpha_composite(with_racket(frame, M.rel(hand), direction(fr["racket"])), (c * CELL[0], r * CELL[1]))
    os.makedirs(M.REVIEW, exist_ok=True)
    sheet.resize((sheet.width * scale, sheet.height * scale), Image.NEAREST).save(
        os.path.join(M.REVIEW, "rig_preview.png"))


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "export"
    if cmd == "rig":
        M.rig()
    elif cmd == "export":
        export()
    elif cmd == "--check":
        M.check()
    elif cmd == "preview":
        preview(sys.argv[2].split(",") if len(sys.argv) > 2 else None)
    else:
        raise SystemExit(__doc__)
