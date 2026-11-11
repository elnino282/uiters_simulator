"""Render frames.py into the 64x96 sheets (player layout: rows down, up, left, right; 4 identical idle columns)."""
import sys
from pathlib import Path
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import frames  # noqa: E402


def cell(rows: list) -> Image.Image:
    assert len(rows) == 24 and all(len(r) == 16 for r in rows), [len(r) for r in rows]
    im = Image.new("RGBA", (16, 24))
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c != ".":
                im.putpixel((x, y), tuple(int(frames.PALETTE[c][i:i + 2], 16) for i in (0, 2, 4)) + (255,))
    return im


def sheet(views: dict) -> Image.Image:
    cells = {v: cell(views[v]) for v in ("down", "up", "left")}
    cells["right"] = cells["left"].transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    out = Image.new("RGBA", (64, 96))
    for row, view in enumerate(("down", "up", "left", "right")):
        for col in range(4):
            out.paste(cells[view], (col * 16, row * 24))
    return out


if __name__ == "__main__":
    out_dir = Path(sys.argv[1])
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet(frames.AN).save(out_dir / "npc_guide_an_v01.png")
    sheet(frames.HUY).save(out_dir / "npc_desk_staff_v01.png")
