# Basketball athlete v02 (`char_athlete_v02`)

Side-view 1v1 athlete for G8R: a chibi (about 2.5 heads, 88 px standing) in a three-quarter view facing right,
the player's campus paperdoll (`char_paperdoll_v02`) in sport clothes. Code-drawn rig plus hand polish in
Pixelorama; no image model, no paid API.

## Files

| Path | What |
| --- | --- |
| `athlete_parts.py` | Hand-authored pixel parts as ASCII maps: skull, four faces, six hair styles (+ the ponytail tail and long-hair fall behind the body), torso, shorts, shoes (flat / toe / heel), hands (fist / open_up / flick / reach). |
| `athlete_poses.json` | The pose table: per frame the pelvis, torso lean / squash / shrug, head offset / tilt / face, wrists and ankles (elbows and knees by IK unless given), shoe and hand variants, which palm carries the ball, airborne. |
| `make_athlete_v02.py` | The rig, the `.pxo` reader, the export and the check. |
| `rig/` | Rig output: one strip per layer (`strip_<layer>.png`, 50 frames of 64x96 in animation order) and `rig_frames.json` (frame order, tags, anchors). |
| `athlete_v02.pxo` | **The production source.** Pixelorama project: 50 frames, 12 layers (`body`, `jersey`, `number_7`, `number_7_mirror`, `number_3`, `number_3_mirror`, `hair_<style>` x6), one animation tag per action. |
| `review/` | Review images written by `export`. |

Runtime: `game/assets/minigames/basketball/side_v02/athlete_v02_*.png` (11 sheets, 384x1248) and
`game/data/minigames/basketball/athlete_v02_frames.json`.

## Workflow

```sh
cd game/art_source/bb_side_v02/athlete
../../../../.venv/bin/python make_athlete_v02.py rig      # 1. parts + poses -> rig/ strips and rig_frames.json
# 2. Pixelorama: import each rig/strip_<layer>.png into the layer of the same name of athlete_v02.pxo
#    (64x96 frames), polish by hand, save the .pxo.
../../../../.venv/bin/python make_athlete_v02.py export   # 3. .pxo -> runtime sheets, frames JSON, review/
../../../../.venv/bin/python make_athlete_v02.py --check  # 4. verify (also run by tests/test_side_view_art.py)
```

`rig` re-renders every frame, so re-importing a strip **overwrites the polish** of that layer. After changing a
pose, re-import only the changed frames (that is how frames 28, 32, 41 and 42 were updated after the polish),
or redo the polish listed below. `export` and `--check` read the `.pxo` directly (a zip of `data.json` and raw
RGBA cels), so they never depend on the rig reproducing the polished pixels; `--check` fails if the runtime sheets
differ from what the `.pxo` exports, if the frames JSON is stale, if a colour is outside the palettes, if alpha is
not binary, if an anchor leaves its frame or a sheet lacks its key colours.

The rig also checks, for every frame, that body + jersey + any number + any hair style composites to the full
render of that combination (each layer only holds what it adds over the layers below).

## Rig rules

- Parts are fill only; the rig adds the 1 px `#222034` silhouette outline, inner lines where a part overlaps
  another (outline colour; skin shade under the shorts' hem, skin deep under the hair) and fills pinholes.
- Cel shading from the upper left: map tones by edge distance, limbs by the side of the limb axis, hair by an
  ellipsoid per style plus hand-placed lighter (`+`) and darker (`-`) strands.
- Far limbs (the character's left side, screen right) are drawn behind the body and one tone darker.
- Arms: upper 14 + forearm 13 px by IK; extreme poses (shot release, block, dunk) stretch them and shrug the
  shoulders, and tuck the legs so the hands clear the hair.

## Hand polish in Pixelorama (on top of the rig)

- Frames 43, 46-49 (super follow-through, celebrate): cheek blush (`#ec8a6e`, avatar tee_0) on the happy face.
- Frames 44-45 (stun): a sweat drop beside the head (cool ramp).
- Frame 22 (shoot release): the shooting hand redrawn as a wrist flick with the fingers dropping forward; stray
  deep pixels removed. Frame 23 (follow-through): hand cleaned up.
- All frames: a pinhole pass on `body` and the hair layers (empty pixels closed in on four sides became line
  work); the rig now does the same, so after the polish the `.pxo` differs from `rig/` only in `body` frames 22,
  23, 43-49, the hair layers of frame 23 (two closing pixels next to the polished hand) and `hair_curly` frame 44
  (one closing pixel next to the sweat drop). `--check` scans every team/hair composite for pinholes.
- After the polish, frames 17, 28, 32, 35, 41, 42 were re-posed in the rig and re-imported, and `hair_curly` was
  redrawn in the rig and re-imported for every frame (none of them carried polish).

## Layers, team, mirroring

- Composite `body -> jersey_<team>[_mirror] -> hair_<style>`. Skin and hair use the paperdoll key ramps
  (`SKIN_KEY` = skin_light, `HAIR_KEY` = hair_brown), so the paperdoll swap shader recolours them to the player's
  `AvatarLook`; the brows use the hair key and follow the hair colour.
- Two baked team jerseys like v01 (red `#c46c56` ramp with number 7, green `#527a49` ramp with number 3); the
  `.pxo` holds the jersey once in the red ramp, `export` swaps it to green.
- Facing left: mirror the whole sprite and use `jersey_<team>_mirror`, whose number glyph is pre-flipped so the
  7 / 3 read correctly after the mirror. Everything else is identical between the two jersey sheets.
