"""3/4 top-down projection with a z-buffer, matching Gate_Proj (scale 1, √2, √2; ortho camera tilted 45°).

World: game-frame pixels, x right, y down (ground plan), z up (height in px, same scale as the plan).
Screen: X = x, Y = y - z. Nearer to the camera = larger (y + z).
Each planar polygon is rasterised at pixel centres; the visible surface per pixel is kept together with its world
point, so shading code can work in surface coordinates (arc length, height) instead of screen pixels.
"""
from dataclasses import dataclass, field
import numpy as np
from PIL import Image, ImageDraw


@dataclass
class Surface:
    kind: str                       # e.g. "roof", "outer", "inner", "side", "beam", "post"
    normal: tuple                   # outward unit normal (x, y, z)
    data: dict = field(default_factory=dict)


class ZBuffer:
    def __init__(self, w: int, h: int, x0: float, y0: float):
        """Canvas w x h; pixel (i, j) covers screen X in [x0 + i, x0 + i + 1), Y in [y0 + j, y0 + j + 1)."""
        self.w, self.h, self.x0, self.y0 = w, h, x0, y0
        self.depth = np.full((h, w), -np.inf)
        self.sid = np.full((h, w), -1, np.int32)
        self.wx = np.zeros((h, w)); self.wy = np.zeros((h, w)); self.wz = np.zeros((h, w))
        self.surfaces: list[Surface] = []

    def add(self, pts, surface: Surface, cull: bool = True) -> int:
        """Rasterise one planar polygon `pts` [(x, y, z), ...]. Back faces (normal away from the camera) are skipped."""
        n = np.array(surface.normal, float)
        if cull and n[1] + n[2] <= 1e-6:
            return -1
        if abs(n[1] + n[2]) < 1e-6:
            return -1
        p0 = np.array(pts[0], float)
        d = n @ p0
        scr = [(x - self.x0, (y - z) - self.y0) for x, y, z in pts]
        xs, ys = [p[0] for p in scr], [p[1] for p in scr]
        bx0, by0 = max(int(np.floor(min(xs))) - 1, 0), max(int(np.floor(min(ys))) - 1, 0)
        bx1, by1 = min(int(np.ceil(max(xs))) + 1, self.w), min(int(np.ceil(max(ys))) + 1, self.h)
        if bx0 >= bx1 or by0 >= by1:
            return -1
        m = Image.new("1", (bx1 - bx0, by1 - by0), 0)
        # PIL fills pixel (i, j) when its centre is inside; shift by -0.5 so pixel centres are sampled.
        ImageDraw.Draw(m).polygon([(x - bx0 - 0.5, y - by0 - 0.5) for x, y in scr], fill=1)
        mask = np.array(m, bool)
        if not mask.any():
            return -1
        jj, ii = np.nonzero(mask)
        X = self.x0 + bx0 + ii + 0.5
        Y = self.y0 + by0 + jj + 0.5
        z = (d - n[0] * X - n[1] * Y) / (n[1] + n[2])
        y = Y + z
        dep = y + z
        sid = len(self.surfaces)
        self.surfaces.append(surface)
        gy, gx = by0 + jj, bx0 + ii
        win = dep > self.depth[gy, gx] + 1e-6
        gy, gx = gy[win], gx[win]
        self.depth[gy, gx] = dep[win]; self.sid[gy, gx] = sid
        self.wx[gy, gx] = X[win]; self.wy[gy, gx] = y[win]; self.wz[gy, gx] = z[win]
        return sid

    def kind_mask(self, kind: str) -> np.ndarray:
        ids = [i for i, s in enumerate(self.surfaces) if s.kind == kind]
        return np.isin(self.sid, ids) if ids else np.zeros(self.sid.shape, bool)

    def field(self, key: str, default=np.nan) -> np.ndarray:
        """Per-pixel value of surface.data[key] (or `default`)."""
        lut = np.array([s.data.get(key, default) for s in self.surfaces] + [default], float)
        return lut[self.sid]          # sid -1 maps to the last entry (default)

    def depth_edges(self, jump: float = 4.0, group: np.ndarray | None = None) -> np.ndarray:
        """Pixels lying just behind a nearer surface (silhouette edges inside the sprite).
        With `group` (e.g. block index per pixel) only jumps between different groups count, so a wall seen almost
        edge-on (large depth change from pixel to pixel on one surface) is not outlined."""
        d = np.where(np.isfinite(self.depth), self.depth, -1e9)
        g = np.zeros(d.shape, np.int64) if group is None else group
        e = np.zeros(d.shape, bool)
        e[:-1] |= (d[1:] - d[:-1] > jump) & (g[1:] != g[:-1])
        e[1:] |= (d[:-1] - d[1:] > jump) & (g[:-1] != g[1:])
        e[:, :-1] |= (d[:, 1:] - d[:, :-1] > jump) & (g[:, 1:] != g[:, :-1])
        e[:, 1:] |= (d[:, :-1] - d[:, 1:] > jump) & (g[:, :-1] != g[:, 1:])
        if group is None:
            e = np.zeros(d.shape, bool)
            e[:-1] |= d[1:] - d[:-1] > jump
            e[1:] |= d[:-1] - d[1:] > jump
            e[:, :-1] |= d[:, 1:] - d[:, :-1] > jump
            e[:, 1:] |= d[:, :-1] - d[:, 1:] > jump
        return e & (self.sid >= 0)
