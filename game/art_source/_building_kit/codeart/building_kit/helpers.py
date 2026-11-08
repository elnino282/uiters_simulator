"""Helpers copied from uit_building_b_v01/codeart/building_b_v01.py (tones, split, rdp) so other buildings can reuse
them without importing Tòa B's script. Tòa B keeps its own copies, so its output does not depend on this file."""
import numpy as np

from .facade import LIGHT
from .projection import ZBuffer
from .upl_pixel import outline


def tones(nx, ny):
    """Vectorised facade.tone_for_normal: 'L' / 'M' / 'S' per pixel from the plan normal."""
    k = nx * LIGHT[0] - ny * 0.2
    return np.where(k >= 0.2, "L", np.where(k >= -0.3, "M", "S"))


def split(zb: ZBuffer, img: np.ndarray, base_top: float, upper_kinds=("roof", "beam", "post")):
    """Base = wall pixels whose 3D height < base_top; upper = the rest. Outline pixels follow their neighbour.
    Returns (full, base, upper) index arrays on one canvas."""
    has = zb.sid >= 0
    roofish = np.zeros(has.shape, bool)
    for k in upper_kinds:
        roofish |= zb.kind_mask(k)
    base = has & (zb.wz < base_top) & ~roofish
    full = outline(img)
    ring = (full > 0) & (img == 0)
    member = np.where(base, 1, np.where(has, 2, 0))
    for dx, dy in ((-1, 0), (1, 0), (0, 1), (0, -1)):
        nb = np.roll(np.roll(member, dy, 0), dx, 1)
        take = ring & (member == 0) & (nb > 0)
        member[take] = nb[take]
    return full, np.where(member == 1, full, 0).astype(np.uint8), np.where(member == 2, full, 0).astype(np.uint8)


def rdp(pts, eps):
    """Ramer-Douglas-Peucker polyline simplification."""
    if len(pts) < 3:
        return pts
    a, b = np.array(pts[0]), np.array(pts[-1])
    ab = b - a
    L = np.hypot(*ab) or 1e-9
    d = [abs(ab[0] * (p[1] - a[1]) - ab[1] * (p[0] - a[0])) / L for p in pts[1:-1]]
    i = int(np.argmax(d)) + 1
    if d[i - 1] > eps:
        return rdp(pts[:i + 1], eps)[:-1] + rdp(pts[i:], eps)
    return [pts[0], pts[-1]]
