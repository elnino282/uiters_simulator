"""Building masses for the 3/4 z-buffer: footprint edges extruded to a height, with surface coordinates.

Every wall facet carries `s0`/`s1` (distance along the facade at its ends) so shading can place repeating modules
(window bays, columns, railings) by facade distance and height, independent of the projection. Works for straight
edges (`extrude_polygon`) and for circular arcs (`arc_prism`, used by Tòa B).
"""
import math
import numpy as np
from .projection import Surface, ZBuffer

LIGHT = (-0.62, -0.78)          # screen light direction (from the upper left), STYLE_GUIDE


def tone_for_normal(nx: float, ny: float, lit: float = 0.2, shade: float = -0.3) -> str:
    """'L' / 'M' / 'S' for a vertical wall from its plan normal. Light from the upper left: left-facing walls are
    lit, front walls mid, right-facing walls shaded (front walls are not darkened, as in the gate A drafts)."""
    k = nx * LIGHT[0] - ny * 0.2
    if k >= lit:
        return "L"
    return "M" if k >= shade else "S"


def wall(zb: ZBuffer, a, b, z0: float, z1: float, kind: str, data: dict) -> int:
    """Vertical quad over plan segment a->b (outward normal on the right of a->b in y-down coordinates)."""
    (ax, ay), (bx, by) = a, b
    L = math.hypot(bx - ax, by - ay)
    if L < 1e-9:
        return -1
    nx, ny = -(by - ay) / L, (bx - ax) / L
    d = dict(data); d.setdefault("tone", tone_for_normal(nx, ny))
    d.update(nx=nx, ny=ny, ax=ax, ay=ay, bx=bx, by=by)
    return zb.add([(ax, ay, z0), (bx, by, z0), (bx, by, z1), (ax, ay, z1)], Surface(kind, (nx, ny, 0.0), d))


def arc_points(c, r: float, a0: float, a1: float, step: float = 1.0):
    n = max(1, math.ceil(abs(a1 - a0) / step))
    return [(c[0] + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)),
             c[1] + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def arc_prism(zb: ZBuffer, c, r_in: float, r_out: float, a0: float, a1: float, h: float, data: dict,
              step: float = 1.0, z0: float = 0.0, top_kind: str = "roof", prefix: str = "") -> None:
    """Annular sector a0..a1 (degrees, screen angles: 0 = +x, 90 = +y) from z0 to h.
    Outer wall facets: kind prefix+'outer', inner: prefix+'inner', ends: prefix+'side', top: top_kind."""
    outer = arc_points(c, r_out, a0, a1, step)
    inner = arc_points(c, r_in, a0, a1, step)
    zb.add([(x, y, h) for x, y in outer + inner[::-1]], Surface(top_kind, (0.0, 0.0, 1.0), dict(data)))
    s = 0.0
    for p, q in zip(outer, outer[1:]):                       # increasing angle = clockwise on screen
        L = math.hypot(q[0] - p[0], q[1] - p[1])
        wall(zb, q, p, z0, h, prefix + "outer", dict(data, s0=s + L, s1=s, r=r_out))
        s += L
    s = 0.0
    for p, q in zip(inner, inner[1:]):
        L = math.hypot(q[0] - p[0], q[1] - p[1])
        wall(zb, p, q, z0, h, prefix + "inner", dict(data, s0=s, s1=s + L, r=r_in))
        s += L
    wall(zb, outer[0], inner[0], z0, h, prefix + "side", dict(data, s0=r_out, s1=r_in, end="a0"))
    wall(zb, inner[-1], outer[-1], z0, h, prefix + "side", dict(data, s0=r_in, s1=r_out, end="a1"))


def extrude_polygon(zb: ZBuffer, pts, h: float, data: dict, z0: float = 0.0, kind: str = "outer",
                    top_kind: str = "roof") -> None:
    """Straight-edged footprint (counter-clockwise on screen, y down) extruded to height h. For other buildings."""
    zb.add([(x, y, h) for x, y in pts], Surface(top_kind, (0.0, 0.0, 1.0), dict(data)))
    s = 0.0
    for p, q in zip(pts, pts[1:] + pts[:1]):
        L = math.hypot(q[0] - p[0], q[1] - p[1])
        wall(zb, p, q, z0, h, kind, dict(data, s0=s, s1=s + L))
        s += L


def facade_s(zb: ZBuffer):
    """Per-pixel distance along the facade for wall pixels: s0 + t * (s1 - s0), t = position along the facet."""
    s0, s1 = zb.field("s0"), zb.field("s1")
    ax, ay, bx, by = (zb.field(k) for k in ("ax", "ay", "bx", "by"))
    dx, dy = bx - ax, by - ay
    L2 = dx * dx + dy * dy
    with np.errstate(invalid="ignore", divide="ignore"):
        t = ((zb.wx - ax) * dx + (zb.wy - ay) * dy) / L2
    return s0 + np.clip(t, 0, 1) * (s1 - s0)
