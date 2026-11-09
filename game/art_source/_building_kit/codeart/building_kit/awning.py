"""Arched walkway awnings: a vaulted sheet on round steel arches whose legs reach the ground, built as 3D parts for the
z-buffer. First used by the covered walkway in front of Nhà ăn (red arches, white sheets, 360 'Trước nhà phục vụ sinh
viên'); meant for other awnings too (Café Vối's).

Plan: the walkway starts at point `a` and runs `length` px along the unit vector `ax`; it is `width` px wide. Section:
a half ellipse (half-width = width / 2, rise = `crown`), so the arch legs stand vertical on the ground. The sheet covers
the section from height `z_edge` up; below it the arches stand open. Per-pixel walkway coordinates come from
`coords()`: s = distance along the walkway from `a`, t = position across it (-1 .. 1, +1 on the `nv` side, nv = ax
turned 90 degrees clockwise on screen: (-ax.y, ax.x)).
Materials for paint_awning (register them with ramps.register first): prefix (sheet top), prefix + "_under" (sheet
underside), prefix + "_arch" (arches), prefix + "_purlin" (lines along the walkway on the sheet).
"""
import math
import numpy as np
from .projection import Surface
from .ramps import paint


def _nv(ax):
    return np.array([-ax[1], ax[0]], float)


def _pt(a, ax, s, lat, z):
    a, ax = np.asarray(a, float), np.asarray(ax, float)
    p = a + ax * s + _nv(ax) * lat
    return (float(p[0]), float(p[1]), float(z))


def _quad(zb, pts, kind, data, outward):
    """Planar quad with its normal from the points, flipped to agree with `outward`; culled if it faces away."""
    p = [np.array(q) for q in pts]
    n = np.cross(p[1] - p[0], p[3] - p[0])
    L = np.linalg.norm(n)
    if L < 1e-9:
        return -1
    n = n / L
    if n @ np.asarray(outward, float) < 0:
        n = -n
    return zb.add(pts, Surface(kind, tuple(float(v) for v in n), dict(data)))


def _section(width, crown, theta):
    return width / 2 * math.cos(theta), crown * math.sin(theta)


def sheet(zb, a, ax, length: float, width: float, crown: float, z_edge: float, data: dict, n: int = 16,
          kind: str = "awning", under_kind: str = "awning_under") -> None:
    """The vaulted sheet from z_edge up to the crown, as n flat facets across the section (top and underside)."""
    t0 = math.asin(min(1.0, z_edge / crown))
    ths = [t0 + (math.pi - 2 * t0) * i / n for i in range(n + 1)]
    for th0, th1 in zip(ths, ths[1:]):
        (l0, z0), (l1, z1) = _section(width, crown, th0), _section(width, crown, th1)
        pts = [_pt(a, ax, 0, l0, z0), _pt(a, ax, length, l0, z0), _pt(a, ax, length, l1, z1), _pt(a, ax, 0, l1, z1)]
        thm = (th0 + th1) / 2
        lm, zm = math.cos(thm) / (width / 2), math.sin(thm) / crown
        out = (*(_nv(ax) * lm), zm)
        _quad(zb, pts, kind, data, out)
        _quad(zb, pts, under_kind, data, tuple(-v for v in out))


def arches(zb, a, ax, ribs, width: float, crown: float, data: dict, tube: float = 1.5, n: int = 24,
           kind: str = "arch") -> None:
    """A round arch (tube `tube` px) at each walkway distance in `ribs`, from the ground on one side to the ground on
    the other, just outside the sheet. data['part'] is offset per arch (outlines); data['rib'] holds its index."""
    ths = [math.pi * i / n for i in range(n + 1)]
    for k, s in enumerate(ribs):
        d = dict(data, rib=k, part=data.get("part", 0) + k)
        for th0, th1 in zip(ths, ths[1:]):
            for grow, sign in ((tube, 1), (0.0, -1)):              # outer face, inner face
                (l0, z0), (l1, z1) = _section(width + 2 * grow, crown + grow, th0), _section(width + 2 * grow, crown + grow, th1)
                pts = [_pt(a, ax, s - tube / 2, l0, z0), _pt(a, ax, s + tube / 2, l0, z0),
                       _pt(a, ax, s + tube / 2, l1, z1), _pt(a, ax, s - tube / 2, l1, z1)]
                thm = (th0 + th1) / 2
                out = (*(_nv(ax) * math.cos(thm) * sign), math.sin(thm) * sign)
                _quad(zb, pts, kind, d, out)
            for side in (-1, 1):                                    # the two faces across the walkway
                (lo0, zo0), (lo1, zo1) = _section(width + 2 * tube, crown + tube, th0), _section(width + 2 * tube, crown + tube, th1)
                (li0, zi0), (li1, zi1) = _section(width, crown, th0), _section(width, crown, th1)
                ss = s + side * tube / 2
                pts = [_pt(a, ax, ss, li0, zi0), _pt(a, ax, ss, lo0, zo0), _pt(a, ax, ss, lo1, zo1), _pt(a, ax, ss, li1, zi1)]
                _quad(zb, pts, kind, d, (*(np.asarray(ax, float) * side), 0.0))


def coords(zb, a, ax, width: float):
    """Per-pixel walkway distance s and cross position t (-1 .. 1) of the z-buffer's visible points."""
    a, ax = np.asarray(a, float), np.asarray(ax, float)
    nv = _nv(ax)
    dx, dy = zb.wx - a[0], zb.wy - a[1]
    return dx * ax[0] + dy * ax[1], (dx * nv[0] + dy * nv[1]) / (width / 2)


def paint_awning(out, sheet_mask, under_mask, arch_mask, s, t, tone, purlins=(-0.55, 0.0, 0.55),
                 prefix: str = "awning") -> None:
    """Sheet with purlin lines along the walkway at the cross positions `purlins`, a darker underside, arches."""
    paint(out, sheet_mask, prefix, tone)
    pur = np.zeros(sheet_mask.shape, bool)
    for p in purlins:
        pur |= np.abs(t - p) < 0.045
    paint(out, sheet_mask & pur, prefix + "_purlin", tone)
    paint(out, under_mask, prefix + "_under", tone)
    paint(out, arch_mask, prefix + "_arch", tone)


def shed(zb, a, ax, length: float, depth: float, z_back: float, z_front: float, data: dict, valance: float = 0.0,
         kind: str = "tarp", under_kind: str = "tarp_under") -> None:
    """A flat or single-pitch tarp: from the back edge a .. a + ax * length (at z_back) out `depth` px on the nv side to
    the front edge (at z_front), with an optional vertical valance `valance` px deep under the front and side edges
    (kind + "_valance"). Posts: canopy.posts. Added for Café Vối; sheet() and arches() are unchanged."""
    p = lambda s, d, z: _pt(a, ax, s, d, z)
    pts = [p(0, 0, z_back), p(length, 0, z_back), p(length, depth, z_front), p(0, depth, z_front)]
    up = np.cross(np.subtract(pts[1], pts[0]), np.subtract(pts[3], pts[0]))
    up = up if up[2] > 0 else -up
    _quad(zb, pts, kind, data, tuple(up))
    _quad(zb, pts, under_kind, data, tuple(-up))
    if valance > 0:
        axv = np.asarray(ax, float)
        nv = _nv(ax)
        edges = [((0, depth), (length, depth), (nv[0], nv[1], 0.0)), ((0, 0), (0, depth), (-axv[0], -axv[1], 0.0)),
                 ((length, 0), (length, depth), (axv[0], axv[1], 0.0))]
        for (s0, d0), (s1, d1), out in edges:
            z0 = z_back + (z_front - z_back) * d0 / depth
            z1 = z_back + (z_front - z_back) * d1 / depth
            q = [p(s0, d0, z0 - valance), p(s1, d1, z1 - valance), p(s1, d1, z1), p(s0, d0, z0)]
            _quad(zb, q, kind + "_valance", dict(data, nx=out[0], ny=out[1]), out)
