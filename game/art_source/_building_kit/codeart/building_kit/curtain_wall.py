"""Glass curtain wall with horizontal ledges (fins) at every floor and vertical mullions. First used by Tòa E.

Coordinates as in window_bay: u = distance along the facade (px), v = height inside the storey (0 = floor line).
Materials (register them with ramps.register first): glass, glass_hi, glass_lo, mullion, ledge, ledge_shadow,
spandrel.
"""
from dataclasses import dataclass
import numpy as np
from .ramps import paint


@dataclass
class CurtainStyle:
    period: int = 32           # storey height
    ledge: int = 2             # fin thickness at the floor line
    spandrel: int = 4          # opaque band above the fin
    mullion_pitch: float = 8.0
    head: int = 1              # highlight rows under the next fin
    reflection_pitch: float = 0.0   # > 0: diagonal sky-reflection streaks every pitch px
    transom: int = 0                # > 0: extra horizontal frame line every `transom` px inside the storey


def paint_curtain(out, mask, u, v, tone, st: CurtainStyle, prefix: str = "") -> np.ndarray:
    """Paint the curtain wall into `out` where `mask`; returns the glass mask."""
    m = lambda name: prefix + name
    vv = np.mod(v, st.period)
    ledge = mask & (vv < st.ledge)
    shadow = mask & (vv == st.ledge)
    span = mask & (vv > st.ledge) & (vv < st.ledge + 1 + st.spandrel)
    glass = mask & (vv >= st.ledge + 1 + st.spandrel)
    paint(out, glass, m("glass"), tone)
    paint(out, glass & (vv >= st.period - st.head), m("glass_hi"), tone)
    paint(out, glass & (vv < st.ledge + 1 + st.spandrel + 2), m("glass_lo"), tone)
    if st.reflection_pitch > 0:
        streak = glass & (np.mod(u + vv * 1.0, st.reflection_pitch) < 2)
        paint(out, streak, m("glass_hi"), tone)
    paint(out, glass & (np.mod(np.floor(u), st.mullion_pitch) == 0), m("mullion"), tone)
    if st.transom > 0:
        paint(out, glass & (np.mod(np.floor(vv), st.transom) == 0), m("mullion"), tone)
    paint(out, span, m("spandrel"), tone)
    paint(out, shadow, m("ledge_shadow"), tone)
    paint(out, ledge, m("ledge"), tone)
    return glass
