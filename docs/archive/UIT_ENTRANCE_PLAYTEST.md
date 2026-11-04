# UIT entrance — integration and playtest, 2026-11-04

> **Archived (repository cleanup, 2026-11-05).** Historical record kept for provenance. Paths, scenes, tests and results it describes may no longer exist: the legacy schematic campus (`main_legacy.tscn`, `CampusWorld`, `uit_entrance.tscn`, `ModularFence`) was removed and is recoverable from commit `7087b09`. Current docs: [docs/README.md](../README.md).

Open `game/project.godot` with Godot 4.7.2 Standard and press F5. The player
starts near the new entrance. WASD/arrows work as before. No export or plugin
installation is needed for the native prototype.

## Manual checks

1. At spawn, inspect two white accordion gates, the blue-white booth and the
   brown-gold sign on the right. There is no overhead arch.
2. Walk north/south through the opening. Walk into each prop from the south:
   its base stops movement, while transparent areas above are not full walls.
3. Walk around the ends, behind the booth/sign and back in front. The player
   is hidden behind and visible in front. Gates are static, not animated.
4. Visit the plaza and buildings A-E; existing routes remain connected.
5. Resize at integer 640x360 scales and inspect sharpness. Small baked sign text
   is not promised readable at native runtime size.

The entrance is inside the existing closed map perimeter. No outside-world
exit is added. The surrounding map remains a provisional blockout, not the
trees and glass-building background in concept A.

## Reproduction commands

Run from repository root; replace `godot` with the installed executable path
if absent from PATH. Sandbox-local APPDATA settings are in REPOSITORY_SETUP.md.

```powershell
godot --headless --path game --editor --quit
godot --headless --path game --quit-after 60
godot --headless --path game --fixed-fps 60 --script res://tests/uit_entrance_test.gd
godot --headless --path game --fixed-fps 60 --script res://tests/player_day2_test.gd
godot --headless --path game --fixed-fps 60 --script res://tests/campus_day3_test.gd
godot --path game --fixed-fps 60 --disable-vsync --script res://tests/uit_entrance_test.gd -- --preview
python tools/validate_repo.py
python -m unittest discover -s tests -v
```

Preview mode requires a real renderer and writes captures to `game/.godot/`.
Preserved captures: `game/art_source/uit_gate/runtime_v01/preview/`.

## Results on installed Windows engine

| Check | Result |
| --- | --- |
| Engine | 4.7.2.stable.official.ed1daf0bf |
| Final headless editor import/parse | Exit 0, clean |
| Main smoke, 60 process frames | Exit 0, clean |
| New entrance physics/configuration | 35 checks, 0 failures |
| Entrance + actual renderer/capture checks | 40 checks, 0 failures |
| Day 2 movement/animation regression | 78 checks passed |
| Day 3 campus/routes regression | 302 checks passed |
| Asset validator | Passed |
| Python unit tests | 16 passed |
| Whitespace check | Passed |

The initial baseline Day 3 run failed 171/302 checks because tests assumed
zero world origin despite the existing translated campus. Tests were corrected
without resetting its authored transform. The first baseline editor run logged
a safe-save error; final runs with both APPDATA/LOCALAPPDATA redirected to the
ignored validation directory were clean.

Actual OpenGL 3.3 Compatibility captures on NVIDIA RTX 3060 were inspected:
spawn, behind booth, front of sign and a native 640x360 frame. The physics test
uses the real player controller through the gap both ways and into all four
props. It also verifies translated reuse, shared texture and render settings.

No new image generation occurred: existing A props were processed offline with
Agent Sprite Forge. Runtime PNGs use binary alpha and the proposed shared
32-color palette. Palette checks passed; color-error gate was skipped because
no threshold was set. These checks do not approve visual quality or rights.

## Remaining limits and next task

Browser/Web export, macOS and human keyboard playtest have not been run. Native
captures do not measure browser FPS. Reference photo rights/dates and final
production visual review remain open, so manifests stay at review despite the
user-authorized local prototype integration. Small lettering, reconstructed
booth faces and mirrored right-gate highlights remain visual limitations.

Next: review scale with the player and separately plan verified surrounding
trees/glass-building art. No such broader asset replacement is implicit here.
