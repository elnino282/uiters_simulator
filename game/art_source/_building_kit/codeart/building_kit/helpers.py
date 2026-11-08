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


def pack(regions, gap: int = 2, min_width: int = 1600):
    """Shelf packing, tallest first (copied from Tòa B's building_b_v02.py). regions: name -> index array.
    Returns (atlas, name -> [x, y, w, h])."""
    order = sorted(regions, key=lambda n: (-regions[n].shape[0], n))
    max_w = max(min_width, max(a.shape[1] for a in regions.values()))
    x = y = shelf_h = 0
    rects = {}
    for n in order:
        h, w = regions[n].shape
        if x + w > max_w:
            x, y, shelf_h = 0, y + shelf_h + gap, 0
        rects[n] = [x, y, w, h]
        x += w + gap
        shelf_h = max(shelf_h, h)
    W = max(r[0] + r[2] for r in rects.values())
    H = max(r[1] + r[3] for r in rects.values())
    atlas = np.zeros((H, W), np.uint8)
    for n, (rx, ry, w, h) in rects.items():
        atlas[ry:ry + h, rx:rx + w] = regions[n]
    return atlas, rects


def fill_labels(label: np.ndarray, want: np.ndarray, rounds: int = 12) -> np.ndarray:
    """Give pixels in `want` that have no label (< 0) the label of a labelled 8-neighbour, growing `rounds` times."""
    lab = label.copy()
    for _ in range(rounds):
        todo = want & (lab < 0)
        if not todo.any():
            break
        H, W = lab.shape
        for dx, dy in ((-1, 0), (1, 0), (0, 1), (0, -1), (-1, -1), (1, 1), (1, -1), (-1, 1)):
            nb = np.full_like(lab, -1)                    # shifted copy without wrap-around at the canvas edges
            nb[max(dy, 0):H + min(dy, 0), max(dx, 0):W + min(dx, 0)] =                 lab[max(-dy, 0):H + min(-dy, 0), max(-dx, 0):W + min(-dx, 0)]
            take = todo & (lab < 0) & (nb >= 0)
            lab[take] = nb[take]
    return lab
