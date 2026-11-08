"""Repeating window bay on a storey band (u = distance in the bay, v = height in the storey, both px)."""
from dataclasses import dataclass
import numpy as np
from .ramps import paint


@dataclass
class BayStyle:
    pitch: float = 41.0        # bay width along the facade
    win_x0: float = 10.0       # window start inside the bay
    win_w: float = 20.0        # window width
    win_v0: int = 8            # window bottom (from storey base)
    win_v1: int = 23           # window top (inclusive)
    mullions: int = 1          # vertical mullions inside the window
    sill: bool = True


def paint_bays(out, mask, u, v, tone, st: BayStyle) -> np.ndarray:
    """Paint frames, glass and sills where (u, v) falls in a window; returns the window mask."""
    uu = np.mod(u, st.pitch)
    inside = mask & (uu >= st.win_x0) & (uu < st.win_x0 + st.win_w) & (v >= st.win_v0) & (v <= st.win_v1)
    rel = uu - st.win_x0
    edge = inside & ((rel < 1) | (rel >= st.win_w - 1) | (v == st.win_v0) | (v == st.win_v1))
    paint(out, inside, "glass", tone)
    paint(out, inside & (v == st.win_v1 - 1), "glass_hi", tone)          # sky reflection under the head
    for k in range(1, st.mullions + 1):
        mx = st.win_w * k / (st.mullions + 1)
        paint(out, inside & (np.abs(rel - mx) < 0.5), "frame", tone)
    paint(out, edge, "frame", tone)
    if st.sill:
        sill = mask & (uu >= st.win_x0 - 1) & (uu < st.win_x0 + st.win_w + 1) & (v == st.win_v0 - 1)
        paint(out, sill, "wall_line", tone)
    return inside
