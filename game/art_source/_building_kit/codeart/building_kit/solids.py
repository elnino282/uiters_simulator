"""Small solids for the 3/4 z-buffer (cylinders, boxes) and plan helpers. First used by Tòa E."""
import math
import numpy as np
from .facade import extrude_polygon


def circle_points(c, r: float, sides: int = 24, phase: float = 0.0):
    """Counter-clockwise on screen (y down) polygon approximating a circle."""
    return [(c[0] + r * math.cos(phase - 2 * math.pi * i / sides), c[1] + r * math.sin(phase - 2 * math.pi * i / sides))
            for i in range(sides)]


def cylinder(zb, c, r: float, z0: float, z1: float, kind: str, data: dict, sides: int = 24, top_kind: str | None = None):
    """Vertical cylinder as an extruded polygon. Each facet keeps nx/ny, so shading can use the facet normal."""
    extrude_polygon(zb, circle_points(c, r, sides), z1, dict(data), z0=z0, kind=kind, top_kind=top_kind or kind + "_top")


def box(zb, c, w: float, d: float, z0: float, z1: float, kind: str, data: dict, top_kind: str | None = None):
    """Axis-aligned box centred on c (plan size w x d)."""
    x, y = c
    pts = [(x - w / 2, y + d / 2), (x + w / 2, y + d / 2), (x + w / 2, y - d / 2), (x - w / 2, y - d / 2)]
    extrude_polygon(zb, pts, z1, dict(data), z0=z0, kind=kind, top_kind=top_kind or kind + "_top")


def ccw(pts):
    """Return the polygon counter-clockwise on screen (y down), as extrude_polygon expects."""
    a = sum(pts[i][0] * pts[i - 1][1] - pts[i - 1][0] * pts[i][1] for i in range(len(pts))) / 2
    return list(pts) if a > 0 else list(pts)[::-1]


def edge_distance(gx, gy, poly) -> np.ndarray:
    """Per-pixel plan distance from (gx, gy) to the nearest edge of `poly` (for roof parapets)."""
    d = np.full(np.shape(gx), np.inf)
    for (ax, ay), (bx, by) in zip(poly, poly[1:] + poly[:1]):
        dx, dy = bx - ax, by - ay
        L2 = dx * dx + dy * dy or 1e-9
        t = np.clip(((gx - ax) * dx + (gy - ay) * dy) / L2, 0, 1)
        d = np.minimum(d, np.hypot(gx - (ax + t * dx), gy - (ay + t * dy)))
    return d


def inside(gx, gy, poly) -> np.ndarray:
    """Even-odd point-in-polygon test, vectorised over pixel arrays."""
    c = np.zeros(np.shape(gx), bool)
    for (x1, y1), (x2, y2) in zip(poly, poly[1:] + poly[:1]):
        cross = (y1 > gy) != (y2 > gy)
        with np.errstate(divide="ignore", invalid="ignore"):
            xi = (x2 - x1) * (gy - y1) / (y2 - y1) + x1
        c ^= cross & (gx < xi)
    return c
