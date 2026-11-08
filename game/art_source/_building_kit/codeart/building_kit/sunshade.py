"""Box sun hoods over windows, built as small 3D parts for the z-buffer. First used by Tòa C.

A hood is a horizontal slab standing `depth` px proud of a straight facade, under each floor line, with two short side
fins that drop to the window head. Seen from the 3/4 camera its top face shows as a light band and its front as a thin
edge, so the rhythm reads without painting fake shading on the wall. Works for any straight facade segment.
"""
import math
from .facade import extrude_polygon


def _slab(zb, a, b, s0: float, s1: float, depth: float, z0: float, z1: float, kind: str, top_kind: str, data: dict):
    """Box over facade segment a->b between distances s0..s1, from the wall plane out to `depth`, heights z0..z1."""
    (ax, ay), (bx, by) = a, b
    L = math.hypot(bx - ax, by - ay)
    tx, ty = (bx - ax) / L, (by - ay) / L
    nx, ny = -ty, tx                               # outward normal (right of a->b, y down), as facade.wall
    p0 = (ax + tx * s0, ay + ty * s0)
    p1 = (ax + tx * s1, ay + ty * s1)
    pts = [p0, (p0[0] + nx * depth, p0[1] + ny * depth), (p1[0] + nx * depth, p1[1] + ny * depth), p1]
    area = sum(pts[i][0] * pts[i - 1][1] - pts[i - 1][0] * pts[i][1] for i in range(4))
    extrude_polygon(zb, pts if area > 0 else pts[::-1], z1, dict(data), z0=z0, kind=kind, top_kind=top_kind)


def hood_boxes(zb, a, b, starts, x0: float, w: float, floors, band: tuple, depth: float, fin_down: float = 7.0,
               fin_w: float = 2.0, data: dict | None = None, kind: str = "hood", top_kind: str = "hood_top") -> int:
    """Hoods along facade a->b.
    starts: facade distances (from a) where each bay starts; the hood covers [start + x0, start + x0 + w).
    floors: storey base heights; band: (z0, z1) of the hood slab relative to each storey base.
    fin_down: how far the side fins reach below the slab. Returns the number of boxes added."""
    data = data or {}
    n = 0
    L = math.hypot(b[0] - a[0], b[1] - a[1])
    for k, s in enumerate(starts):
        s0, s1 = s + x0, s + x0 + w
        if s1 <= 0 or s0 >= L:
            continue
        s0, s1 = max(s0, 0.0), min(s1, L)
        for f, base in enumerate(floors):
            z0, z1 = base + band[0], base + band[1]
            d = dict(data, bay=k, floor=f)
            _slab(zb, a, b, s0, s1, depth, z0, z1, kind, top_kind, d)
            for fs in (s0, s1 - fin_w):
                _slab(zb, a, b, fs, fs + fin_w, depth, z0 - fin_down, z0, kind + "_fin", kind + "_fin_top", d)
            n += 3
    return n
