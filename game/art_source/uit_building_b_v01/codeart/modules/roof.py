"""Flat roofs with parapets, and pergola frames built as small 3D parts for the z-buffer."""
import math
import numpy as np
from .projection import Surface, ZBuffer
from .upl_pixel import P, hash01


def paint_flat_roof(out, mask, gx, gy, edge_dist, lit_side, parapet: float = 3.0, seed: int = 0) -> None:
    """Roof fill n3 with a parapet cap (n4) `parapet` px wide along the edges, a 1 px shadow (n2) inside the
    parapets on the lit (upper-left) side, and sparse 1 px marks."""
    out[mask] = P["n3"]
    marks = mask & (hash01(np.floor(gx), np.floor(gy), seed) < 0.012)
    out[marks] = P["n2"]
    cap = mask & (edge_dist < parapet)
    out[cap] = P["n4"]
    shadow = mask & (edge_dist >= parapet) & (edge_dist < parapet + 1) & lit_side
    out[shadow] = P["n2"]


def _bar(zb: ZBuffer, a, b, z: float, w: float, data: dict) -> None:
    """Horizontal beam top face of width w along plan segment a->b at height z."""
    (ax, ay), (bx, by) = a, b
    L = math.hypot(bx - ax, by - ay)
    nx, ny = -(by - ay) / L * w / 2, (bx - ax) / L * w / 2
    zb.add([(ax - nx, ay - ny, z), (bx - nx, by - ny, z), (bx + nx, by + ny, z), (ax + nx, ay + ny, z)],
           Surface("beam", (0.0, 0.0, 1.0), dict(data)))


def _post(zb: ZBuffer, p, z0: float, z1: float, data: dict) -> None:
    x, y = p
    zb.add([(x - 1, y + 0.5, z0), (x + 1, y + 0.5, z0), (x + 1, y + 0.5, z1), (x - 1, y + 0.5, z1)],
           Surface("post", (0.0, 1.0, 0.0), dict(data)))


def pergola_arc(zb: ZBuffer, c, r0: float, r1: float, a0: float, a1: float, z_roof: float, z_top: float,
                n_rafters: int, data: dict) -> None:
    """Pergola over an annular patch: two arc beams (r0, r1), n_rafters radial rafters, posts at the corners."""
    def pt(r, a):
        return c[0] + r * math.cos(math.radians(a)), c[1] + r * math.sin(math.radians(a))
    for r in (r0, r1):
        steps = max(2, int(abs(a1 - a0)))
        pts = [pt(r, a0 + (a1 - a0) * i / steps) for i in range(steps + 1)]
        for p, q in zip(pts, pts[1:]):
            _bar(zb, p, q, z_top, 2.0, data)
    for i in range(n_rafters):
        a = a0 + (a1 - a0) * i / (n_rafters - 1)
        _bar(zb, pt(r0 - 3, a), pt(r1 + 3, a), z_top + 1, 1.2, data)
    for r in (r0, r1):
        for a in (a0, (a0 + a1) / 2, a1):
            _post(zb, pt(r, a), z_roof, z_top, data)
