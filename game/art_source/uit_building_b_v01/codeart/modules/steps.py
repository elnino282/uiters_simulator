"""Front-facing entrance steps (3/4 view) as a small indexed sprite."""
import numpy as np
from .upl_pixel import canvas, rect, outline


def entrance_steps(width: int, n: int = 3, tread: int = 3, riser: int = 2) -> np.ndarray:
    """n steps rising away from the viewer; top landing is one tread deep. 1 px outline included."""
    h = n * (tread + riser) + 2
    a = canvas(width + 2, h + 1)
    y = 1
    for k in range(n):                       # back (highest) step first; each lower step is wider by 2 px
        inset = (n - 1 - k)
        x0, x1 = 1 + inset, width - inset
        rect(a, x0, y, x1, y + tread - 1, "n4" if k == 0 else "n3")
        rect(a, x0, y + tread, x1, y + tread + riser - 1, "n2")
        rect(a, x0, y + tread + riser - 1, x1, y + tread + riser - 1, "n1")
        y += tread + riser
    return outline(a)
