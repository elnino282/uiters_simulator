# Sprint 01 — Day 2 validation

> **Archived (repository cleanup, 2026-11-05).** Historical record kept for provenance. Paths, scenes, tests and results it describes may no longer exist: the legacy schematic campus (`main_legacy.tscn`, `CampusWorld`, `uit_entrance.tscn`, `ModularFence`) was removed and is recoverable from commit `7087b09`. Current docs: [docs/README.md](../README.md).

**Historical Day 2 arena checklist.** Day 3 replaces the default map; use [DAY3_PLAYTEST.md](DAY3_PLAYTEST.md) for current F5 exploration/collision steps. The automated Day 2 test now uses an isolated player plus the same rectangle fixture, so its input, animation, wall and camera assertions remain independent of campus changes. Results below describe the original Day 2 validation.

## Run
Use Godot 4.7.2 Standard. From the repository root:

```sh
godot --headless --path game --editor --quit
godot --headless --path game --quit-after 60
godot --headless --path game --script res://tests/player_day2_test.gd
godot --path game --script res://tests/player_day2_test.gd -- --visual
godot --path game
```

If Godot is absent from PATH, substitute the full executable path. In PowerShell, invoke a quoted executable path with `&`. The rendered test opens a short-lived game window and writes `game/.godot/day2_preview.png`; this generated preview is ignored by Git.

## Manual acceptance checks
1. Start the main scene with F5. The player initially faces down and idles.
2. Hold W, A, S, D individually, then each arrow key. Confirm the body moves and walks up, left, down, and right. Release each key; movement stops immediately and the matching idle pose remains.
3. Hold each diagonal: W+A, W+D, S+A, S+D. Repeat with arrow pairs and a mixed pair such as W+Right. All eight movement directions work. Diagonals use a left/right animation consistently and cover the same total distance per second as straight movement. The regression test measures this distance precisely.
4. Hold opposite keys together. They cancel along that axis. Releasing all keys must not change facing.
5. From the initial position, walk right into the blue rectangle directly to the right (its left edge is x=280). The body stops at the wall and idles facing right. Keep right held and add down: the body slides along the wall and walks. Walk around its lower corner and verify movement resumes freely. Repeat on other obstacle faces and corners; no tunneling or overlap should occur at the default speed.
6. On open ground, hold a diagonal for several seconds and reverse repeatedly. Watch the character and rectangle edges. The character stays centered without alternating one-pixel offsets, and the world stays crisp. Whole-pixel motion steps are expected; the camera has no easing or trailing lag.
7. Resize the game window to 1280x720 and a non-multiple such as 1100x700. Pixels remain uniformly sized; extra space is letterboxed. Use a window at least 640x360 for the intended desktop view.
8. Stop the game, open `scenes/player/player.tscn`, and select Camera2D. Temporarily change Zoom from `(1,1)` to `(2,2)` and play. The camera still follows and art stays crisp. Restore the property after checking. Fractional zoom is permitted by Godot but is not part of the pixel-perfect guarantee.
9. To check future boundaries without inventing campus data, temporarily set Camera2D limits to left=0, top=0, right=1200, bottom=760 (the current abstract arena rectangle). Near an edge, the camera stops with the world edge at the viewport edge. Restore default limits afterward. Camera limits only constrain the view; they do not add world collision.
10. Check the Godot debugger/output for script or resource errors.

## Automated results — 2026-11-03
- Engine: `4.7.2.stable.official.ed1daf0bf`, Windows.
- Headless import: exit 0, no script/resource errors on the successful run.
- Headless smoke, 60 process frames: exit 0, no errors.
- Player regression: exit 0, **78 checks passed**. Exercises real physical-key input events for WASD/arrows, normalized cardinal/diagonal travel, all animation names and transitions, stopped-facing retention, opposing keys, wall collision, wall sliding, camera grid follow, zoom, and native limits.
- Compatibility/OpenGL rendered regression on NVIDIA RTX 3060: exit 0, **104 checks passed**, including the same 78 checks plus animation frame advancement and unchanged head-pixel screen position across 24 rendered diagonal movement samples. The generated 640x360 preview was inspected visually.
- The first sandboxed import could not write Godot's standard per-user editor settings. Import was repeated with normal local-directory access and completed cleanly; no game-code workaround was needed.

## Known limitations and remaining checks
- The rendered regression samples one diagonal at default zoom; it does not replace a human checking all directions, resize behavior, wall corners, or monitor refresh rates. The full manual checklist above remains to be performed by a person.
- Web export and macOS have not been run. This repository still has no Web export preset/templates configured. Keep Compatibility rendering and test a served Web build in desktop browsers before release.
- Idle poses use one looping frame each; walk cycles are simple original placeholder art. Left/right wins diagonal ties. A fully blocked player idles; sliding uses intent for facing.
- The camera intentionally uses whole-pixel steps without interpolation or easing. Equal integer zoom and integer viewport scaling preserve crisp pixels; fractional zoom can produce uneven pixels.
- Camera limits are ready to configure but remain at default values. The abstract world has no perimeter collision; the player can still leave its rectangle, as in Day 1. Existing obstacle collision is preserved.
- Next task: Day 3 verified-reference outdoor blockout. No NPCs, quests, real campus labels, deployment, or GitHub push were included.
