# Building kit (code-drawn buildings, upl_core_v1, 3/4 top-down)

Shared Python modules for the code-drawn campus buildings. They were moved here from
`uit_building_b_v01/codeart/modules/` on 2026-11-08, when Tòa E started.

## Use from a building script
```python
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "_building_kit" / "codeart"))
from building_kit.upl_pixel import P, save
```
The package is called `building_kit`, not `modules`. Tòa B has its own `modules/` folder, and a package with the
same name would be shadowed by it. Requirements: Python 3, numpy and Pillow.

## Modules
| Module | Contents | Used by |
|---|---|---|
| `upl_pixel` | upl_core_v1 palette as indices `P`, `canvas`, `outline`, `crop`, `to_rgba`/`from_rgba`. `save()` refuses off-palette or soft-alpha pixels. `hash01` noise | B, E |
| `projection` | `ZBuffer`: 3/4 projection (screen Y = y − z) that keeps the world point and surface of every pixel | B, E |
| `facade` | `extrude_polygon`, `arc_prism`, `facade_s` (distance along the facade), `LIGHT` | B, E |
| `ramps` | material → light/mid/shade colours, `paint()`. `register()` adds a building's own materials; it refuses to change an existing one | B, E |
| `window_bay`, `column`, `railing`, `roof`, `steps` | repeating windows, pilasters, corridor railings, flat roof + pergola, small stamped steps | B (E uses `roof`) |
| `curtain_wall` | glass curtain wall: ledge at every floor, spandrel, mullions, optional `transom` | E |
| `solids` | `cylinder`, `box`, `ccw`, `edge_distance`, `inside` | E |
| `stairs` | `flight()`: straight external stair with side walls in the z-buffer | E |
| `helpers` | `tones`, `split` (base/upper by height), `rdp` (copied from Tòa B's v01 script), `pack` (atlas shelf packing, from B's v02 script), `fill_labels` (grow region labels into unlabelled pixels, no wrap-around) | E |
| `sign_font` | Hand-drawn narrow 4×7 capitals with Vietnamese marks (TRƯỜNG ĐẠI HỌC CÔNG NGHỆ THÔNG TIN), per-letter `glyphs()`, `slim_i` (1 px I) and `line_pixels(mirror=)` for letters seen from behind | E |

## Rules
- Tòa B's output must not change. `uit_building_b_v01/codeart/modules/*.py` are re-export shims. After any kit change,
  re-run the six B scripts (see the B `HANDOFF.md`). `git status` must stay clean for `uit_building_b_v01/export_draft`
  and `review` (verified 2026-11-08: 29/29 files byte-identical).
- Add new behaviour as a new function or an optional argument whose default keeps the old output. Do not change
  existing defaults, ramps or the order of `ZBuffer.add` calls.
