"""Horizontal louvre (ventilation slat) panels painted on a facade. First used by Tòa C (white panels on the gable ends).

Coordinates as window_bay: s = distance along the facade, z = height (px). Materials: `prefix` (slat), prefix + "_gap"
(the dark gap under each slat) and prefix + "_frame"; register them with ramps.register first.
"""
import numpy as np
from .ramps import paint


def paint_louvers(out, mask, s, z, tone, panels, pitch: int = 3, frame: int = 1, prefix: str = "louver") -> np.ndarray:
    """panels: [(s0, s1, z0, z1), ...]. Each panel gets a `frame` px border and slats every `pitch` px with a 1 px dark
    gap under each slat. Returns the union mask of the panels."""
    union = np.zeros(mask.shape, bool)
    for s0, s1, z0, z1 in panels:
        p = mask & (s >= s0) & (s < s1) & (z >= z0) & (z < z1)
        if not p.any():
            continue
        union |= p
        inner = p & (s >= s0 + frame) & (s < s1 - frame) & (z >= z0 + frame) & (z < z1 - frame)
        paint(out, p & ~inner, prefix + "_frame", tone)
        paint(out, inner, prefix, tone)
        gap = inner & (np.mod(np.floor(z - z0 - frame), pitch) == 0)
        paint(out, gap, prefix + "_gap", tone)
    return union
