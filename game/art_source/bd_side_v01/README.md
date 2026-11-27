# Badminton side-view set (`bd_side_v01`, `char_athlete_bd_v01`)

Art of UIT Badminton (PD-074, `docs/BADMINTON.md`). Code-drawn (no image model, no paid API) at the owner's request
(2026-11-25: extend the existing athlete rig; 2026-11-26: complete the art and draw a real net). **Draft:** straight
from the scripts, not hand-polished and not yet reviewed by the owner.

| Path | What |
| --- | --- |
| `court/make_bd_side_v01.py` | The court floor, the net (back and front layers, 4 shake frames), the racket and the shuttle in 16 directions, the shuttle's shadow, the stroke spark, the landing mark and the off-screen arrow; also writes `game/data/minigames/badminton/side_court_v01.json`, the manifests that are missing and `court/review/`. Sky, campus, trees, pavement, the athlete's shadow and the dust are the basketball set's (`bb_side_v02`), named in the JSON. |
| `athlete/badminton_poses.json` | The pose table (same fields as `bb_side_v02/athlete/athlete_poses.json`) plus `racket`: the way the racket points in each frame. |
| `athlete/make_athlete_bd.py` | Reuses `bb_side_v02/athlete/make_athlete_v02.py` unchanged with this pose table and its own output paths. |
| `review/` | Screenshots with the set in place: `bd_ingame_serve.png`, `bd_ingame_smash.png`, `bd_ingame_slide.png` (the slide and the stamina bars), `bd_campus_courts.png` (the painted courts on the campus), `bd_campus_result.png`. |
| `athlete/rig/`, `athlete/review/` | Rig strips per layer and `rig_frames.json`; `athlete_bd_moves_3x.png`, `athlete_bd_moves_x2.gif`, `rig_preview.png`. |

Runtime: `game/assets/minigames/badminton/side_v01/` (`bd_side_v01_*.png`, eleven `athlete_bd_*.png` sheets of
384x1056) and `game/data/minigames/badminton/{side_court_v01,athlete_bd_frames}.json`. `BadmintonArt` reads them.

The net is drawn as seen from tape height a little to one side, so its tape is level: the tape's top row (y 246) is
exactly the height the shuttle must clear, and the mesh ends 34 px below it at the feet line, as in the match. Its
far half is the back layer, its near half and post the front one.

```sh
.venv/bin/python game/art_source/bd_side_v01/court/make_bd_side_v01.py            # sprites, JSON, review
.venv/bin/python game/art_source/bd_side_v01/court/make_bd_side_v01.py --check
cd game/art_source/bd_side_v01/athlete
../../../../.venv/bin/python make_athlete_bd.py preview      # quick look at the poses, with the racket
../../../../.venv/bin/python make_athlete_bd.py rig
../../../../.venv/bin/python make_athlete_bd.py export
../../../../.venv/bin/python make_athlete_bd.py --check
```

Draw the court set before the athlete's review images: they lay the racket sheet on the hand.
