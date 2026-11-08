"""Pilasters / ground-floor columns at a fixed pitch along a facade."""
import numpy as np
from .ramps import paint


def paint_columns(out, mask, u, v, tone, pitch: float, x0: float, w: float, v0: int, v1: int) -> np.ndarray:
    """Column of width w starting at x0 in every pitch, from v0 to v1. Left edge lit, right edge shaded."""
    uu = np.mod(u, pitch)
    col = mask & (uu >= x0) & (uu < x0 + w) & (v >= v0) & (v <= v1)
    paint(out, col, "wall", tone)
    paint(out, col & (uu < x0 + 1), "rail", tone)
    paint(out, col & (uu >= x0 + w - 1), "wall_dark", tone)
    return col
