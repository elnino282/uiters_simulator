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
| `upl_pixel` | upl_core_v1 palette as indices `P`, `canvas`, `outline`, `crop`, `to_rgba`/`from_rgba`. `save()` refuses off-palette or soft-alpha pixels. `hash01` noise | B, E, C |
| `projection` | `ZBuffer`: 3/4 projection (screen Y = y − z) that keeps the world point and surface of every pixel | B, E, C |
| `facade` | `extrude_polygon`, `arc_prism`, `facade_s` (distance along the facade), `LIGHT` | B, E, C |
| `ramps` | material → light/mid/shade colours, `paint()`. `register()` adds a building's own materials; it refuses to change an existing one | B, E, C |
| `window_bay`, `column`, `railing`, `roof`, `steps` | repeating windows, pilasters, corridor railings, flat roof + pergola, small stamped steps. `paint_bays(mat=)` (optional, default = the shared ramps) lets a building use its own glass/frame ramps | B (E uses `roof`; C uses `window_bay`, `railing`, `roof`) |
| `curtain_wall` | glass curtain wall: ledge at every floor, spandrel, mullions, optional `transom` | E |
| `solids` | `cylinder`, `box`, `ccw`, `edge_distance`, `inside` | E, C |
| `stairs` | `flight()`: straight external stair with side walls in the z-buffer | E |
| `helpers` | `tones`, `split` (base/upper by height), `rdp` (copied from Tòa B's v01 script), `pack` (atlas shelf packing, from B's v02 script), `fill_labels` (grow region labels into unlabelled pixels, no wrap-around) | E, C |
| `sign_font` | Hand-drawn narrow 4×7 capitals with Vietnamese marks (TRƯỜNG ĐẠI HỌC CÔNG NGHỆ THÔNG TIN), per-letter `glyphs()`, `slim_i` (1 px I) and `line_pixels(mirror=)` for letters seen from behind | E |
| `sunshade` | `hood_boxes()`: box sun hoods (slab under each floor line + two side fins) as small 3D parts along any straight facade, one per bay and storey. Kinds `hood`, `hood_top`, `hood_fin`, `hood_fin_top` | C |
| `louver` | `paint_louvers()`: framed panels of horizontal ventilation slats on a facade (slat / dark gap / frame ramps with a prefix) | C |
| `canopy` | `roof_slab()` (roof slab over a plan polygon), `posts()` (rows of thin square posts, one part per post), `paint_roof()` (sheet with a rib per bay, lit line beside it) | C–E link |
| `terrace` | `paint_pavers()` / `paint_treads()` (paving and stair treads drawn flat on a ground decal), `raised_bed()` / `paint_bed()` (low planters, beds, curbs with rim and soil) | C–E link |
| `pitched_roof` | `hip_roof()` (hipped roof over any rotated rectangle: two trapezoid slopes, two hip triangles, eave overhang, ridge height), `paint_tiles()` (tile courses and a light ridge / hip line; pass the long-axis coordinate instead of z for corrugated sheet ribs), `gable_roof()` (two slopes and the gable triangles) | D, Café Vối |
| `awning` | Arched walkway awning (Nhà ăn) and `shed()` (flat or single-pitch tarp with a valance, Café Vối): `sheet()` (vaulted sheet from a given height up, half-ellipse section, top and underside facets), `arches()` (round arches whose legs reach the ground, one part per arch), `coords()` (distance along / position across the walkway per pixel), `paint_awning()` (sheet, purlins, underside, arches) | Nhà ăn (meant for Café Vối too) |
| `easel` | `easel_board()`: a board on an A-frame easel (front, back, three legs) | Nhà ăn |
| `parasol` | `parasol()`: patio umbrella (octagonal canopy, valance, pole; panels in `data['panel']`; no lettering) | Café Vối |
| `dining` | `drum_table()` (barrel table), `chair()` (seat block + thin back, facing a table) | Café Vối |
| `counter` | `counter()`: service counter along a wall (body, top slab with a lip) | Café Vối |
| `planter_pot` | `potted_plant()`, `hanging_basket()` | Café Vối |

## Rules
- Tòa B's output must not change. `uit_building_b_v01/codeart/modules/*.py` are re-export shims. After any kit change,
  re-run the six B scripts and the six E scripts (see their `HANDOFF.md`). `git status` must stay clean for
  `uit_building_{b,e}_v01/export_draft` and `review` (verified 2026-11-08 after the Tòa C additions: clean).
- Add new behaviour as a new function or an optional argument whose default keeps the old output. Do not change
  existing defaults, ramps or the order of `ZBuffer.add` calls.
