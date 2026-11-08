"""A board on an A-frame easel (menu / notice whiteboard standing at an entrance), as small 3D parts for the z-buffer.
First used at the entrance of Nhà ăn (white board on a wooden easel, 360 'Trước nhà phục vụ sinh viên').

`foot` = ground point under the board's centre, `facing` = unit plan vector the board's front looks along. Kinds:
kind + "_front" (the board face), kind + "_back", kind + "_leg" (and their tops from solids.box).
"""
import numpy as np
from .projection import Surface
from .solids import box


def easel_board(zb, foot, facing, board_w: float, board_h: float, top_z: float, data: dict, leg: float = 1.0,
                kind: str = "easel") -> None:
    f = np.asarray(facing, float) / np.linalg.norm(facing)
    side = np.array([-f[1], f[0]])
    c = np.asarray(foot, float)
    z0 = top_z - board_h
    corners = [c - side * board_w / 2, c + side * board_w / 2]
    pts = [(*corners[0], z0), (*corners[1], z0), (*corners[1], top_z), (*corners[0], top_z)]
    zb.add(pts, Surface(kind + "_front", (float(f[0]), float(f[1]), 0.0), dict(data)))
    zb.add(pts[::-1], Surface(kind + "_back", (float(-f[0]), float(-f[1]), 0.0), dict(data)))
    for p in (c - side * (board_w / 2 - 1) + f * 0.8, c + side * (board_w / 2 - 1) + f * 0.8, c - f * 3):
        box(zb, tuple(p), leg, leg, 0.0, top_z - (1 if (p - c) @ f < 0 else 0), kind + "_leg", dict(data))
