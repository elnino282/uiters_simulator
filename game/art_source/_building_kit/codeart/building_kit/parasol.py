"""Patio umbrellas: an octagonal canopy on a pole, built as 3D parts for the z-buffer. First used by Café Vối.

The canopy is a shallow pyramid from a rim at z_rim (radius r) to the apex at z_top, with a short valance under the rim.
Kinds: kind + "_top" (canopy facets, data['panel'] = facet index for alternating panels), kind + "_valance",
kind + "_pole". No lettering is drawn on the valance (brand text stays off the art).
"""
import math
from .projection import Surface
from .solids import cylinder


def parasol(zb, c, r: float, z_rim: float, z_top: float, data: dict, sides: int = 8, valance: float = 1.5,
            pole_r: float = 0.6, kind: str = "parasol") -> None:
    cx, cy = c
    rim = [(cx + r * math.cos(2 * math.pi * (i + 0.5) / sides), cy + r * math.sin(2 * math.pi * (i + 0.5) / sides))
           for i in range(sides)]
    for i in range(sides):
        (ax, ay), (bx, by) = rim[i], rim[(i + 1) % sides]
        mx, my = (ax + bx) / 2 - cx, (ay + by) / 2 - cy
        L = math.hypot(mx, my) or 1.0
        rise = max(z_top - z_rim, 1e-6)
        n = (mx / L * rise, my / L * rise, L)
        k = math.sqrt(n[0] ** 2 + n[1] ** 2 + n[2] ** 2)
        zb.add([(ax, ay, z_rim), (bx, by, z_rim), (cx, cy, z_top)],
               Surface(kind + "_top", (n[0] / k, n[1] / k, n[2] / k), dict(data, panel=i)))
        zb.add([(ax, ay, z_rim - valance), (bx, by, z_rim - valance), (bx, by, z_rim), (ax, ay, z_rim)],
               Surface(kind + "_valance", (mx / L, my / L, 0.0), dict(data, panel=i, nx=mx / L, ny=my / L)))
    cylinder(zb, c, pole_r, 0.0, z_top, kind + "_pole", dict(data), sides=6)
