"""Open corridor band with a railing (concave courtyard side of Tòa B; reusable for gallery buildings)."""
import numpy as np
from .ramps import paint


def paint_corridor(out, mask, u, v, tone, v0: int, v1: int, rail_v: int, post_pitch: int = 3,
                   door_pitch: float = 20.0, door_w: int = 8) -> np.ndarray:
    """Dark recess between v0 and v1 with a top rail at rail_v, balusters every post_pitch px and doors behind."""
    band = mask & (v >= v0) & (v <= v1)
    paint(out, band, "recess", tone)
    door = band & (np.mod(u, door_pitch) < door_w) & (v >= v0 + 2) & (v < rail_v)
    paint(out, door, "wall_dark", tone)
    paint(out, band & (v == rail_v), "rail", tone)
    bal = band & (v > rail_v) & (np.mod(np.floor(u), post_pitch) == 0)
    paint(out, bal, "wall_line", tone)
    return band
