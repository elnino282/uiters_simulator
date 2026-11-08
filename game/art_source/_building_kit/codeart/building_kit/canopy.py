"""Covered walkway canopies: a flat roof slab on rows of thin posts, built as 3D parts for the z-buffer, and the roof's
bay ribs painted by distance along the walkway. First used by the Tòa C - Tòa E link.

Coordinates: `s` = distance along the walkway (px), as facade_s for walls. Materials for paint_roof (register them with
ramps.register first): prefix + "" (roof), prefix + "_rib", prefix + "_fascia".
"""
import numpy as np
from .facade import extrude_polygon
from .ramps import paint
from .solids import box


def roof_slab(zb, pts, z0: float, z1: float, data: dict, kind: str = "canopy_edge", top_kind: str = "canopy_roof"):
    """Roof slab over the plan polygon `pts` (counter-clockwise on screen) from z0 (underside) to z1 (top)."""
    extrude_polygon(zb, pts, z1, dict(data), z0=z0, kind=kind, top_kind=top_kind)


def posts(zb, points, size: float, z0: float, z1: float, data: dict, kind: str = "post") -> int:
    """Square posts of plan size `size` centred on `points`, from z0 to z1. data['part'] is offset per post so the
    silhouette pass can outline each one; data['post'] holds the post index."""
    for k, p in enumerate(points):
        box(zb, p, size, size, z0, z1, kind, dict(data, post=k, part=data.get("part", 0) + k))
    return len(points)


def paint_roof(out, mask, s, tone, pitch: float, offset: float = 0.0, rib: int = 1, prefix: str = "canopy") -> None:
    """Roof sheet with a rib line every `pitch` px of walkway (at the post lines), a lit line beside each rib."""
    paint(out, mask, prefix, tone)
    k = np.mod(s - offset, pitch)
    paint(out, mask & (k < rib), prefix + "_rib", tone)
    paint(out, mask & (k >= rib) & (k < rib + 1), prefix + "_fascia", tone)
