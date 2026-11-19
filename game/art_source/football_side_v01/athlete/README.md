# Head-football athlete moves (`char_athlete_fb_v01`)

Football poses for the side-view v02 athlete (PD-066): kicks with wind-up and follow-through, chip, volley, header,
chest and thigh traps, the overhead (bicycle) kick and running with the ball. Same chibi, frame (64x96, origin
(32, 92)), layers and look swap as `char_athlete_v02`; standing, running and jumping still come from that set.

Code-drawn by the v02 rig (no image model, no paid API), at the owner's request (2026-11-19). **Draft:** exported
straight from the rig, without the Pixelorama polish pass the basketball set had.

| Path | What |
| --- | --- |
| `football_poses.json` | The pose table, same fields as `bb_side_v02/athlete/athlete_poses.json`; the far leg kicks. |
| `make_athlete_fb.py` | Reuses `make_athlete_v02.py` unchanged with this pose table and its own output paths. |
| `rig/` | Rig strips per layer and `rig_frames.json`. |
| `review/` | `athlete_fb_moves_4x.png`, `athlete_fb_moves_x3.gif`, `rig_preview.png`. |

Runtime: `game/assets/minigames/head_football/athlete_fb_*.png` (11 sheets, 384x768) and
`game/data/minigames/head_football/athlete_fb_frames.json`. `FootballArt` reads them; `FootballAthlete` picks the
frame from `FootballPlayer.move` and the swing, and turns the sprite back about the hips for the overhead kick.

```sh
cd game/art_source/football_side_v01/athlete
../../../../.venv/bin/python make_athlete_fb.py preview      # quick look at the poses
../../../../.venv/bin/python make_athlete_fb.py rig
../../../../.venv/bin/python make_athlete_fb.py export
../../../../.venv/bin/python make_athlete_fb.py --check
```
