"""Pitched (hipped) roofs over a rectangular plan, built as planar 3D faces for the z-buffer. First used by Tòa D.

The plan rectangle is given by its centre and two unit axes (long axis `eu`, across `ev`) in game px, so it works for any
rotation. The roof starts at the eaves (`z_eave`, the rectangle grown by `overhang`) and rises to a ridge along the long
axis at `z_ridge`; the two long slopes are trapezoids, the two ends hip triangles. Kinds: prefix + "_slope" for all four
faces (data['face'] = 'front' / 'back' / 'end_a' / 'end_b'), so shading can light each slope by its normal.
paint_tiles: tile courses every `course` px of height plus a light ridge / hip line; materials prefix, prefix + "_course",
prefix + "_ridge" (register them first).
"""
import numpy as np
from .projection import Surface
from .ramps import paint


def _normal(a, b, c):
    n = np.cross(np.subtract(b, a), np.subtract(c, a))
    n = n / (np.linalg.norm(n) or 1.0)
    return tuple(n if n[2] > 0 else -n)


def hip_roof(zb, centre, eu, ev, length: float, width: float, z_eave: float, z_ridge: float, overhang: float,
             data: dict, prefix: str = "roof") -> None:
    """Hipped roof over the rectangle centre +- eu * length/2 +- ev * width/2 (game px)."""
    c, eu, ev = np.asarray(centre, float), np.asarray(eu, float), np.asarray(ev, float)
    hl, hw = length / 2 + overhang, width / 2 + overhang
    ridge = max(hl - hw, 0.0)                                # hips at 45 deg in plan
    p = lambda a, b, z: (*(c + eu * a + ev * b), z)
    e = [p(-hl, -hw, z_eave), p(hl, -hw, z_eave), p(hl, hw, z_eave), p(-hl, hw, z_eave)]
    r0, r1 = p(-ridge, 0, z_ridge), p(ridge, 0, z_ridge)
    faces = {"front": [e[3], e[2], r1, r0], "back": [e[1], e[0], r0, r1], "end_a": [e[0], e[3], r0],
             "end_b": [e[2], e[1], r1]}
    for name, pts in faces.items():
        zb.add(pts, Surface(prefix + "_slope", _normal(*pts[:3]), dict(data, face=name)))


def paint_tiles(out, mask, z, tone, course: float = 3.0, ridge_mask=None, prefix: str = "roof") -> None:
    """Tile courses (a darker line every `course` px of height) and an optional light ridge / hip line."""
    paint(out, mask, prefix, tone)
    paint(out, mask & (np.mod(np.floor(z), course) == 0), prefix + "_course", tone)
    if ridge_mask is not None:
        paint(out, mask & ridge_mask, prefix + "_ridge", tone)


def gable_roof(zb, centre, eu, ev, length: float, width: float, z_eave: float, z_ridge: float, overhang: float,
               end_overhang: float, data: dict, prefix: str = "roof") -> None:
    """Gable roof over the rectangle centre +- eu * length/2 +- ev * width/2 (game px): two slopes from the eaves
    (grown by `overhang` across and `end_overhang` along) to a ridge along eu, and the two gable triangles on the end
    walls (kind prefix + "_gable", from the eave line to the ridge at the wall line). First used by Café Vối."""
    c, eu, ev = np.asarray(centre, float), np.asarray(eu, float), np.asarray(ev, float)
    hl, hw = length / 2 + end_overhang, width / 2 + overhang
    p = lambda a, b, z: (*(c + eu * a + ev * b), z)
    faces = {"front": [p(-hl, hw, z_eave), p(hl, hw, z_eave), p(hl, 0, z_ridge), p(-hl, 0, z_ridge)],
             "back": [p(hl, -hw, z_eave), p(-hl, -hw, z_eave), p(-hl, 0, z_ridge), p(hl, 0, z_ridge)]}
    for name, pts in faces.items():
        zb.add(pts, Surface(prefix + "_slope", _normal(*pts[:3]), dict(data, face=name)))
    w2 = width / 2
    z_wall = z_eave + (z_ridge - z_eave) * overhang / (w2 + overhang)    # roof height above the wall line
    for name, a, sign in (("end_a", -length / 2, -1.0), ("end_b", length / 2, 1.0)):
        pts = [p(a, -w2, z_wall), p(a, w2, z_wall), p(a, 0, z_ridge)]
        n = (float(eu[0] * sign), float(eu[1] * sign), 0.0)
        zb.add(pts, Surface(prefix + "_gable", n, dict(data, face=name, nx=n[0], ny=n[1])))
