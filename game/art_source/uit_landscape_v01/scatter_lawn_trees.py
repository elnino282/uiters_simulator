"""Authoring aid for P3c-2: proposes tree positions on the empty lawns (audit F-04).

    python game/art_source/uit_landscape_v01/scatter_lawn_trees.py docs/campus/audit/after/p3b/overview_1x.png

Reads a 1:1 overview capture (origin = demo_area position) and prints one line per tree: species x y.
A candidate on a jittered 110 px grid is kept when the 56 px square round it is plain lawn in the capture
(so it stays clear of roads, paving, courts, buildings and existing props), it lies well inside the map-edge
blocker, away from locations, NPCs and the spawn, and at least 90 px from the previous picks. Deterministic.
Positions are a game choice: no source records where the real trees stand.
"""
import sys

import numpy as np
from PIL import Image

ORIGIN = (-2304, -2976)
GRASS = {(0x52, 0x7a, 0x49), (0x71, 0x93, 0x6b), (0x36, 0x5b, 0x3d), (0xa4, 0xbb, 0x72)}
BASE = (0x52, 0x7a, 0x49)
# Inside of World/Boundary/Blocker and of the Gate A frontage fence (main.tscn), clockwise.
INSIDE = [(-2151, 292), (-2212, -2868), (-600, -2876), (-40, -2728), (744, -2464), (744, 2), (284, 67), (220, 3),
          (-100, -9), (-228, 119), (-268, 119), (-2178, 310)]
KEEP_CLEAR = [(-4, 70), (-4, -150), (-716, -436), (-853, -1435), (-917, -1723), (-75, -1182), (-207, -1890),
              (164, -2460), (-1119, -2193), (-492, -2278), (40, -168), (-660, -428), (-300, -248), (-31, -2740)]
STEP, JITTER, HALF, MIN_GAP, EDGE = 110, 35, 28, 90, 70


def hash01(a: int, b: int, seed: int) -> float:
    v = (a * 73856093) ^ (b * 19349663) ^ (seed * 83492791)
    v = ((v ^ (v >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((v ^ (v >> 16)) & 0xFFFF) / 65536.0


def inside(x: float, y: float) -> bool:
    hit = False
    n = len(INSIDE)
    for i in range(n):
        (x1, y1), (x2, y2) = INSIDE[i], INSIDE[(i + 1) % n]
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
            hit = not hit
    return hit


def edge_distance(x: float, y: float) -> float:
    best = 1e9
    n = len(INSIDE)
    for i in range(n):
        (x1, y1), (x2, y2) = INSIDE[i], INSIDE[(i + 1) % n]
        dx, dy = x2 - x1, y2 - y1
        t = max(0.0, min(1.0, ((x - x1) * dx + (y - y1) * dy) / (dx * dx + dy * dy)))
        best = min(best, ((x - x1 - t * dx) ** 2 + (y - y1 - t * dy) ** 2) ** 0.5)
    return best


def main() -> None:
    a = np.array(Image.open(sys.argv[1]).convert('RGB'))
    h, w, _ = a.shape
    grass = np.zeros((h, w), bool)
    for c in GRASS:
        grass |= (a == np.array(c, np.uint8)).all(axis=2)
    base = (a == np.array(BASE, np.uint8)).all(axis=2)
    picks = []
    for gj in range(h // STEP + 1):
        for gi in range(w // STEP + 1):
            x = ORIGIN[0] + gi * STEP + int((hash01(gi, gj, 1) - 0.5) * 2 * JITTER)
            y = ORIGIN[1] + gj * STEP + int((hash01(gi, gj, 2) - 0.5) * 2 * JITTER)
            px, py = x - ORIGIN[0], y - ORIGIN[1]
            if px < HALF or py < HALF or px >= w - HALF or py >= h - HALF or hash01(gi, gj, 3) > 0.6:
                continue
            if not inside(x, y) or edge_distance(x, y) < EDGE:
                continue
            box = (slice(py - HALF, py + HALF), slice(px - HALF, px + HALF))
            if not grass[box].all() or base[box].mean() < 0.8:
                continue
            if any((x - cx) ** 2 + (y - cy) ** 2 < 80 ** 2 for cx, cy in KEEP_CLEAR):
                continue
            if any((x - qx) ** 2 + (y - qy) ** 2 < MIN_GAP ** 2 for _, qx, qy in picks):
                continue
            r = hash01(gi, gj, 4)
            picks.append(('round' if r < 0.55 else 'tall' if r < 0.9 else 'flame', x, y))
    for species, x, y in picks:
        print(species, x, y)


if __name__ == '__main__':
    main()
