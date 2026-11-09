"""A service counter for the z-buffer: a body along a wall and a slightly larger top slab. First used by Café Vối.

Kinds: kind + "_body", kind + "_top" (slab top), kind + "_edge" (slab sides).
"""
import numpy as np
from .solids import ccw
from .facade import extrude_polygon


def counter(zb, a, b, depth: float, h: float, data: dict, slab: float = 1.0, lip: float = 0.8,
            kind: str = "counter") -> None:
    """Counter whose back runs from plan point a to b, `depth` px deep on the right of a->b (y down), `h` px high."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = (b - a) / np.linalg.norm(b - a)
    n = np.array([-d[1], d[0]])

    def quad(grow, dep):
        return ccw([tuple(p) for p in (a - d * grow, b + d * grow, b + d * grow + n * dep, a - d * grow + n * dep)])
    extrude_polygon(zb, quad(0.0, depth), h - slab, dict(data), kind=kind + "_body", top_kind=kind + "_body")
    extrude_polygon(zb, quad(lip, depth + lip), h, dict(data), z0=h - slab, kind=kind + "_edge", top_kind=kind + "_top")
