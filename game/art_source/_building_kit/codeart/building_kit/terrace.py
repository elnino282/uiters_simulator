"""Paved terraces seen on a flat game ground: paving and stair treads painted as a ground decal, and low raised edges
(planters, beds, curbs) as small 3D parts. First used by the Tòa C - Tòa E link.

The game ground is flat, so a stair is drawn as treads on the ground: each riser line becomes a nosing (lit) and a
shadow line, and nothing blocks the player. Materials (register them first): prefix + "_tread", prefix + "_nosing",
prefix + "_shadow"; planters use prefix + "_rim", prefix + "_rim_top", prefix + "_soil".
"""
import numpy as np
from .facade import extrude_polygon
from .ramps import paint
from .upl_pixel import P, hash01


def paint_pavers(out, mask, a, b, pitch: int, fill: str, joint: str, stagger: bool = False, seed: int = 0,
                 speckle: str | None = None) -> None:
    """Pavers on a decal: fill colour with joint lines every `pitch` px along the two plan axes a and b (per-pixel
    coordinates), optionally staggered every other course, and sparse speckle."""
    out[mask] = P[fill]
    ka = np.floor(a)
    kb = np.floor(b) + (np.floor(ka / pitch) % 2) * (pitch // 2 if stagger else 0)
    out[mask & ((np.mod(ka, pitch) == 0) | (np.mod(kb, pitch) == 0))] = P[joint]
    if speckle:
        out[mask & (hash01(np.floor(a), np.floor(b), seed) < 0.02)] = P[speckle]


def paint_treads(out, mask, run, edges, tone, prefix: str = "terrace") -> None:
    """Stair treads on a decal. `run` = per-pixel distance along the climb direction; `edges` = the run positions of
    the risers. Each riser shows as a lit nosing on the upper tread and a 1 px shadow on the lower one."""
    paint(out, mask, prefix + "_tread", tone)
    for e in edges:
        paint(out, mask & (run >= e) & (run < e + 1), prefix + "_nosing", tone)
        paint(out, mask & (run >= e - 1) & (run < e), prefix + "_shadow", tone)


def raised_bed(zb, pts, h: float, data: dict, kind: str = "planter", top_kind: str = "planter_top") -> None:
    """A low planter / bed / curb standing on the flat ground: plan polygon `pts` extruded to height h."""
    extrude_polygon(zb, pts, h, dict(data), z0=0.0, kind=kind, top_kind=top_kind)


def paint_bed(out, wall_mask, top_mask, edge_dist, tone, rim: float = 2.0, prefix: str = "terrace",
              plants: str | None = "veg3", seed: int = 0, gx=None, gy=None) -> None:
    """Paint a raised bed: rim walls, a rim cap `rim` px wide on top, soil inside with sparse low plants."""
    paint(out, wall_mask, prefix + "_rim", tone)
    cap = top_mask & (edge_dist < rim)
    paint(out, cap, prefix + "_rim_top", tone)
    soil = top_mask & ~cap
    paint(out, soil, prefix + "_soil", tone)
    if plants and gx is not None:
        out[soil & (hash01(np.floor(gx), np.floor(gy), seed) < 0.45)] = P[plants]
