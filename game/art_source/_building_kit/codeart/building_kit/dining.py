"""Outdoor dining furniture for the z-buffer: drum tables and small chairs. First used by Café Vối (white drum tables,
folding chairs and yellow plastic chairs in the photos).

`facing` = unit plan vector the chair's seat looks along (its back is on the other side). Kinds: kind / kind + "_top"
for drum tables, kind + "_seat" / kind + "_seat_top" and kind + "_back" for chairs.
"""
import numpy as np
from .solids import cylinder, ccw
from .facade import extrude_polygon


def drum_table(zb, c, r: float, h: float, data: dict, kind: str = "drum") -> None:
    """A barrel used as a table: a cylinder of radius r and height h."""
    cylinder(zb, c, r, 0.0, h, kind, dict(data), sides=12, top_kind=kind + "_top")


def chair(zb, c, facing, data: dict, w: float = 3.0, d: float = 3.0, seat: float = 4.0, back: float = 8.0,
          kind: str = "chair") -> None:
    """A small chair: the seat block (legs are painted on its sides) and a thin back on the far side of `facing`."""
    f = np.asarray(facing, float) / np.linalg.norm(facing)
    s = np.array([-f[1], f[0]])
    c = np.asarray(c, float)
    seat_pts = [c + s * w / 2 + f * d / 2, c - s * w / 2 + f * d / 2, c - s * w / 2 - f * d / 2, c + s * w / 2 - f * d / 2]
    extrude_polygon(zb, ccw([tuple(p) for p in seat_pts]), seat, dict(data), kind=kind + "_seat",
                    top_kind=kind + "_seat_top")
    b0 = c - f * d / 2
    back_pts = [b0 + s * w / 2, b0 - s * w / 2, b0 - s * w / 2 - f * 0.8, b0 + s * w / 2 - f * 0.8]
    extrude_polygon(zb, ccw([tuple(p) for p in back_pts]), back, dict(data), z0=seat, kind=kind + "_back",
                    top_kind=kind + "_back")
