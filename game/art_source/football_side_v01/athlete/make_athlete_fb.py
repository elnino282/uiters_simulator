"""Head-football athlete moves (PD-066): extra poses for the v02 athlete, drawn by the same code rig.

Code-drawn pixel art (no image model, no paid API), at the owner's request (2026-11-19). It reuses
game/art_source/bb_side_v02/athlete/make_athlete_v02.py unchanged: the same parts, palette, layers and checks, with this
folder's pose table (football_poses.json) and its own runtime sheets. Unlike the basketball set there is no Pixelorama
polish yet: the runtime sheets are exported straight from the rig strips (draft art, see README.md).

    python make_athlete_fb.py rig        # football_poses.json -> rig/ strips and rig_frames.json
    python make_athlete_fb.py export     # rig/ -> game/assets/minigames/head_football/athlete_fb_*.png + frames JSON
    python make_athlete_fb.py --check    # runtime sheets match the rig and the frames JSON
    python make_athlete_fb.py preview [anim,anim]   # review/rig_preview.png
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "game/art_source/bb_side_v02/athlete"))
import make_athlete_v02 as M  # noqa: E402
from PIL import Image  # noqa: E402

POSES = os.path.join(HERE, "football_poses.json")
RES_BASKETBALL = "res://assets/minigames/basketball/side_v02/"
RES_FOOTBALL = "res://assets/minigames/head_football/"

M.RIG_DIR = os.path.join(HERE, "rig")
M.REVIEW = os.path.join(HERE, "review")
M.POSES = POSES
M.RUNTIME = os.path.join(ROOT, "game/assets/minigames/head_football")
M.FRAMES_JSON = os.path.join(ROOT, "game/data/minigames/head_football/athlete_fb_frames.json")
M.PREFIX = "athlete_fb_"
# check() compares the runtime sheets with derive() whenever this path exists; derive() reads the rig here.
M.PXO = POSES
with open(POSES, encoding="utf-8") as f:
    M.ANIMS = list(json.load(f)["anims"])

_frames_json = M.frames_json


def _retarget(value):
    if isinstance(value, str):
        return value.replace(RES_BASKETBALL, RES_FOOTBALL)
    if isinstance(value, dict):
        return {k: _retarget(v) for k, v in value.items()}
    if isinstance(value, list):
        return [_retarget(v) for v in value]
    return value


def frames_json(meta):
    return _retarget(_frames_json(meta))


def derive():
    """Runtime sheets straight from the rig strips (the football set has no Pixelorama pass yet)."""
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


def review(sheets, fj):
    """Every move in the default look at 4x, plus an animated preview."""
    from PIL import ImageDraw
    os.makedirs(M.REVIEW, exist_ok=True)
    bg = M.hexc("#71936b")
    comp = M.composite(sheets, M.LOOKS[0])
    label = 72
    act = Image.new("RGBA", (label + M.COLUMNS * M.W * 4, len(M.ANIMS) * M.H * 4), bg)
    d = ImageDraw.Draw(act)
    for r, a in enumerate(M.ANIMS):
        m = fj["anims"][a]
        d.text((4, r * M.H * 4 + 8), f"{a}\n{m['count']}f {m['fps']}fps", fill=M.hexc(M.N4))
        for i in range(m["count"]):
            act.alpha_composite(M.cell(comp, fj, a, i).resize((M.W * 4, M.H * 4), Image.NEAREST),
                                (label + i * M.W * 4, r * M.H * 4))
    act.save(os.path.join(M.REVIEW, "athlete_fb_moves_4x.png"))
    frames = []
    for t in range(12):
        f = Image.new("RGBA", (len(M.ANIMS) * M.W, M.H), bg)
        for k, a in enumerate(M.ANIMS):
            m = fj["anims"][a]
            i = t % m["count"] if m["loop"] else min(t % (m["count"] + 3), m["count"] - 1)
            f.alpha_composite(M.cell(comp, fj, a, i), (k * M.W, 0))
        frames.append(f.resize((f.width * 3, f.height * 3), Image.NEAREST).convert("P"))
    frames[0].save(os.path.join(M.REVIEW, "athlete_fb_moves_x3.gif"), save_all=True, append_images=frames[1:],
                   duration=110, loop=0, disposal=2)


def preview(names=None, scale=4):
    """The rig's render of the poses (default look: body, jersey 7, short hair) into review/rig_preview.png."""
    with open(POSES, encoding="utf-8") as f:
        anims = json.load(f)["anims"]
    rows = [(a, v["frames"]) for a, v in anims.items() if not names or a in names]
    sheet = Image.new("RGBA", (max(len(f) for _, f in rows) * M.W, len(rows) * M.H), M.hexc("#71936b"))
    for r, (_, frames) in enumerate(rows):
        for c, fr in enumerate(frames):
            M.CLIPPED.clear()
            layers, _ = M.frame_layers(fr)
            if M.CLIPPED:
                print(f"warning: row {r} frame {c} touches the frame edge")
            for ln in ("body", "jersey", "number_7", "hair_short"):
                sheet.alpha_composite(M.to_image(layers[ln]), (c * M.W, r * M.H))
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
