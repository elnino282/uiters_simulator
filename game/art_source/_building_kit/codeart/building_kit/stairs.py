"""Straight external stair flight for the 3/4 z-buffer: treads, risers and two side parapets with rails.
First used by Tòa E (the stair up to the raised lobby). The older steps.entrance_steps (small stamped sprite) is kept
unchanged for Tòa B."""
import math
from .facade import extrude_polygon


def flight(zb, bottom, top, width: float, z_top: float, n: int, data: dict, rail_h: float = 9.0,
           wall_w: float = 2.0) -> None:
    """Stair from `bottom` (ground, z 0) to `top` (plan point at the landing, z_top) in n steps.
    Kinds: 'tread' (top faces) / 'riser' (step fronts) via one extruded box per step, and 'stair_wall' for the two
    side parapets, which follow the slope and stand rail_h above the nosings."""
    (bx, by), (tx, ty) = bottom, top
    L = math.hypot(tx - bx, ty - by)
    ux, uy = (tx - bx) / L, (ty - by) / L          # run direction (up the stair)
    px_, py_ = -uy, ux                             # across
    run = L / n
    hw = width / 2
    for k in range(n):
        s0, s1 = k * run, L
        z = z_top * (k + 1) / n
        c0 = (bx + ux * s0, by + uy * s0)
        c1 = (bx + ux * s1, by + uy * s1)
        pts = [(c0[0] + px_ * hw, c0[1] + py_ * hw), (c1[0] + px_ * hw, c1[1] + py_ * hw),
               (c1[0] - px_ * hw, c1[1] - py_ * hw), (c0[0] - px_ * hw, c0[1] - py_ * hw)]
        a = sum(pts[i][0] * pts[i - 1][1] - pts[i - 1][0] * pts[i][1] for i in range(4))
        extrude_polygon(zb, pts if a > 0 else pts[::-1], z, dict(data, step=k), z0=z * k / (k + 1), kind="riser",
                        top_kind="tread")
    for side in (1, -1):
        o = hw + wall_w / 2
        for k in range(n):
            s0, s1 = k * run, (k + 1) * run
            z = z_top * (k + 1) / n + rail_h
            c0 = (bx + ux * s0 + px_ * o * side, by + uy * s0 + py_ * o * side)
            c1 = (bx + ux * s1 + px_ * o * side, by + uy * s1 + py_ * o * side)
            ww = wall_w / 2
            pts = [(c0[0] + px_ * ww, c0[1] + py_ * ww), (c1[0] + px_ * ww, c1[1] + py_ * ww),
                   (c1[0] - px_ * ww, c1[1] - py_ * ww), (c0[0] - px_ * ww, c0[1] - py_ * ww)]
            a = sum(pts[i][0] * pts[i - 1][1] - pts[i - 1][0] * pts[i][1] for i in range(4))
            extrude_polygon(zb, pts if a > 0 else pts[::-1], z, dict(data, side=side, step=k), z0=0.0,
                            kind="stair_wall", top_kind="stair_rail")
