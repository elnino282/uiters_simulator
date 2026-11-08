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


MATERIALS = {"glass": "glass", "glass_hi": "glass_hi", "frame": "frame", "sill": "wall_line"}


def paint_bays(out, mask, u, v, tone, st: BayStyle, mat: dict | None = None) -> np.ndarray:
    """Paint frames, glass and sills where (u, v) falls in a window; returns the window mask.
    `mat` maps glass / glass_hi / frame / sill to registered ramps (default: the shared ramps used by Tòa B)."""
    m = dict(MATERIALS, **(mat or {}))
    uu = np.mod(u, st.pitch)
    inside = mask & (uu >= st.win_x0) & (uu < st.win_x0 + st.win_w) & (v >= st.win_v0) & (v <= st.win_v1)
    rel = uu - st.win_x0
    edge = inside & ((rel < 1) | (rel >= st.win_w - 1) | (v == st.win_v0) | (v == st.win_v1))
    paint(out, inside, m["glass"], tone)
    paint(out, inside & (v == st.win_v1 - 1), m["glass_hi"], tone)          # sky reflection under the head
    for k in range(1, st.mullions + 1):
        mx = st.win_w * k / (st.mullions + 1)
        paint(out, inside & (np.abs(rel - mx) < 0.5), m["frame"], tone)
    paint(out, edge, m["frame"], tone)
    if st.sill:
        sill = mask & (uu >= st.win_x0 - 1) & (uu < st.win_x0 + st.win_w + 1) & (v == st.win_v0 - 1)
        paint(out, sill, m["sill"], tone)
    return inside
