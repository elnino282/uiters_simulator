"""Tone ramps per material: 'L' lit, 'M' mid (front), 'S' shaded. Values are upl_core_v1 short names."""
import numpy as np
from .upl_pixel import P

RAMPS = {
    "wall":       {"L": "n4", "M": "n4", "S": "n3"},
    "wall_line":  {"L": "n3", "M": "n3", "S": "n2"},
    "wall_dark":  {"L": "n2", "M": "n2", "S": "n1"},
    "plinth":     {"L": "veg3", "M": "veg2", "S": "veg1"},
    "plinth_top": {"L": "veg4", "M": "veg3", "S": "veg2"},
    "glass":      {"L": "cool2", "M": "cool2", "S": "cool1"},
    "glass_hi":   {"L": "cool3", "M": "cool3", "S": "cool2"},
    "frame":      {"L": "cool1", "M": "cool1", "S": "ink2"},
    "recess":     {"L": "n1", "M": "ink2", "S": "ink2"},
    "rail":       {"L": "n4", "M": "n3", "S": "n2"},
    "roof":       {"L": "n4", "M": "n3", "S": "n2"},
}


def register(materials: dict) -> None:
    """Add materials for another building. Existing entries can only be re-registered with identical ramps, so
    adding a building never changes the colours of one that already uses this kit."""
    for name, ramp in materials.items():
        if name in RAMPS and RAMPS[name] != ramp:
            raise ValueError(f"material {name!r} already registered with a different ramp")
        RAMPS[name] = dict(ramp)


def paint(out: np.ndarray, mask: np.ndarray, material: str, tone: np.ndarray) -> None:
    """out[mask] = ramp colour of `material` for each pixel's tone ('L'/'M'/'S' array)."""
    for t, name in RAMPS[material].items():
        m = mask & (tone == t)
        out[m] = P[name]
