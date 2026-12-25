# Design guide

The short version of how the game looks, and where each rule and value lives. Read this first, then only the sections it
names. The code is the source of the values: when a document and the theme disagree, the theme is what players see.

## Where things are

| Topic | Source of truth | Rules |
|---|---|---|
| UI colours, fonts, sizes, frames | `game/assets/ui/ui_theme.tres` (large text: `ui_theme_large.tres`) | [art/UI_STYLE.md](art/UI_STYLE.md) §2 colours, §3 frames, §4 grid, §5 type, §7 buttons, §8 contrast, §9 what not to do |
| One screen's layout | its scene in `game/scenes/ui/` or `game/scenes/minigames/` | the screen's heading in `art/UI_STYLE.md` §6, §10, §11 |
| Touch | `game/scripts/ui/touch/` | `art/UI_STYLE.md` §12 |
| Figma | file and node IDs in `art/UI_STYLE.md` §13 | layout reference only: never copy its font or sizes |
| World art, palette, projection, pivots | `game/art_source/palettes/upl_core_v1.*` | [art/STYLE_GUIDE.md](art/STYLE_GUIDE.md) |
| Image registry, rights, review state | `docs/art/manifests/` | [art/ASSET_PIPELINE.md](art/ASSET_PIPELINE.md) |

## UI: "Sổ tay gỗ" (wooden notebook)

- **Pick a theme variation.** Do not set fonts, sizes or colours in scenes or scripts. If none fits, add a variation to the
  theme.
- Every colour comes from the `upl_core_v1` palette. No blue: UIT is shown by content, not by UI colour. Exceptions:
  the student card wherever it is shown (its own colours, and text under 9 px), the boot splash, Web loader and icon (white
  ground, UIT-blue text), and brand logos.
- Main roles: paper `#eee5cf`, buttons and secondary surfaces `#dfbf8a`, wood frame `#674c3b`, ink outline `#222034`, text
  `#3f3f55`, secondary text `#674c3b` (on paper only), highlight `#e5ac69`.
- Be Vietnam Pro, body 10 px, nothing below 9 px. It has no arrows, ▸, ▼ or ✓: draw them or use words, or they show as
  boxes on the Web.
- 640x360 viewport, spacing 2, 4, 8, 12, 16 px, 8 px screen margin. Square corners; no gradients, blur or smoothing.
- Text contrast is at least 4.5:1, symbols at least 3:1. Touch targets are at least 44x44 px.
- Player-facing text is Vietnamese. Text width is measured, not counted in characters.

## World

- Top-down 3/4 view, 16x16 tiles, nearest filtering, whole-pixel scale, light from the upper left, 1 px `#222034` outline
  on props and characters.
- The pivot and the Y-sort origin are at the ground contact. Collision is its own shape, never derived from the art.
- A changed design gets a new `_vNN` file. Approved exports are never overwritten, and generated images are changed
  through their generator (`tools/generated_files.json`).

## Checks

`ui_theme_test` (sizes and fonts), `scene_load_test` (glyphs), the suite of the screen, and `tools/validate_repo.py` for
images. Look at the screen at 640x360 and on touch: the suites do not judge how it looks.
