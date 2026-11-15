> Đã thay thế 15/11/2026 – xem [ONLINE_PLAN.md](../ONLINE_PLAN.md)

# Project status

Updated 2026-11-11. Keep this page short and current. History belongs in
`ARCHITECTURE.md` and the playtest docs.

## Where the project stands

- **Playable:** the full pixel-art campus (`scenes/main/main.tscn` inherits the generated
  `CampusPixelArt.tscn`) plus the **first gameplay loop**:
  - three NPCs, an E interaction and dialogue;
  - one quest, "Ngày đầu đến trường", made of talk → visit → talk → return;
  - a quest HUD (period, quest, step), an [E] prompt that floats above the target, and a typed, paged dialogue box
    with a blinking ▼, styled by the project UI theme (VT323, [UI_STYLE.md](../art/UI_STYLE.md), all samples on the
    `scenes/tests/ui_gallery.tscn` preview page);
  - MVP step 1 (2026-11-06): admission letter / student card flags in `GameState`, dialogue lines
    conditioned on those flags, and a gate check at gate A (`GateCheckpoint` + invisible
    `GateBarrier`): card → passes without dialogue, letter only → `gate_no_card` then passes,
    neither → `gate_refused`;
  - gate A in the v04 art (2026-11-06): booth, stone sign, pillars and leaves at 1x, closed leaves that follow
    `GateBarrier`, and **E** at the stone sign for a close-up with all five lines (`ReadableSign` + `SignView`);
  - the gate A frontage (2026-11-06): one continuous low fence from the west to the east edge of the ground, in a new
    Pixelorama kit (`FenceRun`, `World/GateFrontage`), leaves that fold against the pillars when the gate opens, a
    shrub bed at the stone sign, trees behind the fence, and the gate labels, markers and scale-test figures hidden in
    `main.tscn` (L still shows the labels). Screenshots: `docs/campus/gate_frontage/`;
  - Tòa A (2026-11-07): repainted building, plaza, stepping-slab path, benches and trees (`ToaAForecourtGround`,
    `World/ToaAForecourt`);
  - Tòa B (2026-11-08, PD-024), Tòa E (2026-11-08, PD-025) and Tòa C (2026-11-08, PD-026): code-drawn v02 art with
    Y-sorted upper layers, entrance locations `loc_toa_b_door`, `loc_toa_b_lobby`, `loc_toa_e_door` and
    `loc_toa_c_door`. Between Tòa C and Tòa E, the canopy walkway and the stone terrace (2026-11-08, PD-027) have a
    roof that fades while the player stands under it. Tòa D (2026-11-08, PD-028): code-drawn v02 with a hipped roof
    and a porch, location `loc_toa_d_door`. Nhà ăn (2026-11-09, PD-029): code-drawn v02 with a covered walkway whose
    roof fades, location `loc_nha_an_door` and an entrance Interactable `door_nha_an` ("Đang chuẩn bị"; quest step 4
    and the canteen NPC are MVP step 2). Canteen (2026-11-09, PD-030; shown as Café Vối until the owner renamed it on 2026-11-10, ids keep `cafe_voi`): code-drawn v02 with tables, umbrellas and a
    tarp that fade, location `loc_cafe_voi`, Interactables `counter_cafe_voi` ("Đang chuẩn bị") and `board_cafe_voi`
    (its public description; reading it is recorded as `TALKED_TO` for the Sổ tay). The other buildings are still drafts;
  - Hàn Thuyên in front of the gate (2026-11-06, display only): paved sidewalks, a red curb, street trees in pits, lamps,
    a sign, a bin and a notice board, a median with trees, lane marks and two crossings (`GateStreet`, `PropRow`);
  - a pause menu (`pause_menu.tscn`, last child of `HUD`, action `pause` = Esc). An open campus map takes Esc first, and
    a running dialogue waits behind the menu. "Về màn hình chính" leads to `title_screen.tscn`.

  See [GAMEPLAY_LOOP_PLAYTEST.md](GAMEPLAY_LOOP_PLAYTEST.md).
- **Game flow:** the game starts on the title screen (`run/main_scene`, 2026-11-07); Bắt đầu puts the player outside gate A,
  facing it, and the gate check in front of the gate lets them in.
- **Partly in the game flow (UI wave 2, 2026-11-06):** the journal frame `journal_screen.tscn` is not instanced and has
  no key and no data yet.
- **Architecture:** the GoF-based proposal is accepted, with the review outcome recorded in
  [PATTERN_DECISIONS.md](../PATTERN_DECISIONS.md). Phases B0–E are implemented, as described in
  [ARCHITECTURE.md](../ARCHITECTURE.md) ("Gameplay layer").
- **Not started:** save/load, clock and schedules, NPC movement and interiors.

## Basketball minigame (analysis, 2026-11-15)

- Mechanics of the reference browser game analysed from its public build and by play: physics, shooting formula, AI
  tiers, rules ([docs/minigames/basketball/](basketball_v1/BASKETBALL_STARS_ANALYSIS.md)).
- Godot design and phased plan G0–G9 (side view, offline first, super skills in G8); decisions PD-038…040 and PD-042 accepted (2026-11-15).
- Figma "Uiters Online – Wireframe UI": new section "đề xuất v3" (12v3, 13v3, 15v3, 16v3, 19v3, review notes); the
  old frames 01–19 are unchanged ([FIGMA_REVIEW.md](basketball_v1/FIGMA_REVIEW.md)).
- Owner decisions (2026-11-15): side view, super skills in G8, 2:00 + 15 s overtime, no passing, reference 3-point line,
  no contest effect on shots, online and Android in scope after offline (PD-041 accepted for scope; G10–G11).
- Online technical design drafted ([ONLINE_DESIGN.md](basketball_v1/ONLINE_DESIGN.md)): server-authoritative
  headless Godot over WebSocket, client prediction, anonymous token + Elo (PD-042 accepted; PD-043 deferred).
- Owner (2026-11-15): server provided later (localhost/LAN until then), identity and Elo deferred, no Elo with NPC fill.
- Online order (owner): minimal room (code + member list), then online basketball (N1–N3), then full online campus (01–10).
- No code yet. Next: G1 (court + player movement in a test scene), see [IMPLEMENTATION_PLAN.md](basketball_v1/IMPLEMENTATION_PLAN.md).

## Chapter 1 (decided 2026-11-11)

The owner approved the Chapter 1 design "Nhập học và khám phá khuôn viên" ([CHAPTER_1.md](CHAPTER_1.md)) and the
decisions PD-032…036. It replaces the MVP quest of `MVP_CAMPUS_TOUR.md` §4 and folds MVP steps 2–5 below into its own slices. In short:
- the card desk is in the A–E courtyard;
- An stays at the desk;
- there is a minimal key-item bag, quest-step rewards, a `ModeController`, photo mode and an album on the journal, and
  autosave.

VS0 (decisions, docs, baseline) is done. **PR 1.1 is done (2026-11-11, not committed):** key items and `InventorySystem`,
story flags, quest-step rewards and `auto_start`, Chapter 1 steps 0–2 (gate → card desk in the A–E courtyard → An gives
the student card), and a placeholder desk with An and Huy ([ARCHITECTURE.md](../ARCHITECTURE.md)). The quest completes
after step 2 for now. Next is PR 1.2 (dialogue choices, the guard figure).

## VS7 (2026-11-11, branch `feat/chapter1-vs7`, not committed)

- "Về bàn phát thẻ" in the pause menu: locked until the gate check (and while another overlay holds the controls).
  It moves the player to the desk and saves.
- A VISIT step completes at once when the player already stands in its area (CHAPTER_1 §7).
- The pause menu lists C, J and I.
- Owner playtest 2026-11-12: after the gate the quest card hid the edge arrow. The arrow now slides along its edge out
  of the quest card and the toast.
- Web build: see "Web build (2026-11-11)" below.
- Timed playtest: the sheet is in `GAMEPLAY_LOOP_PLAYTEST.md`; it waits for the owner.

Tests: all 47 Godot steps of `validate.yml` exit 0 locally:
- the new `stuck_test` (15 checks);
- `ui_screens_test` (1125), `pause_flow_test` (74), `gameplay_loop_test` (211) and `save_test` (48).

The builder freshness checks report no changes, and the Python checks pass. No manual timed playtest yet.

## VS6 (2026-11-11, PR #51)

- Autosave to `user://save_slot_1.json`:
  - after every quest change, gate pass and new album photo, and when leaving for the title screen;
  - at most once per frame;
  - the file is written to a temp file and then renamed.
- The title screen's **Tiếp tục** unlocks when a save exists and resumes the step, items, album, outfit, play time and
  position. **Bắt đầu** over a save asks for a second press. The pause menu's "Về màn hình chính" saves and leaves
  at once.
- A save that cannot be read is moved aside (`.bad.json`), and the game starts fresh with a notice.
- Only games started from the title save. Running `main.tscn` directly, and every test suite, never touches the
  real slot.
- "Về bàn phát thẻ" (anti-stuck) moved to VS7.

Tests: all 46 Godot steps of `validate.yml` exit 0 locally:
- the new `save_test` (48 checks);
- `pause_flow_test` (74: title → play → leave → Tiếp tục resumes the step and position);
- `ui_screens_test` (1067) and `gameplay_loop_test` (211).

The builder freshness checks report no changes, and the Python checks pass. After the full run there was no
`save_slot_1.json` or test file in the user data folder. A capture checked the title confirm. No manual playtest,
no Web build (IndexedDB persistence untested).

## VS5 (2026-11-11, PR #50)

- Chapter 1 now runs to the end:
  - step 5: An gives the UIT shirt;
  - step 6: open the bag (**I**) and press "Mặc";
  - then "Chương 1 hoàn thành" (photos x/6, play time, a hook to Chapter 2) with "Tiếp tục khám phá".
- The uniform is a temporary palette swap on the placeholder player: the yellow shirt turns white. The polo's blue
  trim is not shown until real player art exists.
- The bag shows names and descriptions; there are no item icons yet.
- Autosave and "Tiếp tục" on the title screen are VS6.

Tests: all 45 Godot steps of `validate.yml` exit 0 locally:
- the new `bag_screen_test` (178 checks);
- `gameplay_loop_test` (211: steps 5–6 and the chapter end);
- `inventory_system_test` (64), `pause_flow_test` (68), `quest_tracker_test` (87) and `ui_theme_test` (2062).

The builder freshness checks report no changes, and the Python checks pass. Captures checked the bag, the chapter
screen and the uniform swap. No manual playtest, no Web build.

## VS4 (2026-11-11, PR #49)

- Chapter 1 step 4: photograph any 3 of 5 landmarks (Cổng A, Tòa B, Sảnh C, Nhà ăn, Canteen).
  - The HUD shows "(x/3)".
  - The map marks every landmark not yet photographed; the ! points at the nearest.
  - The quest completes after step 4 until VS5.
- The album has content in all 6 slots. The 5 new pictures are crops of the in-game render (sheet
  `ui_album_places_v01` regenerated, still `review`); the notes are fictional drafts for the owner to edit.
- Bình (in front of the Canteen, with photo tips and a choice) and Chi (by Nhà ăn) moved and got new lines. Their
  looks are still placeholder.

Tests: all 44 Godot steps of `validate.yml` exit 0 locally: `album_test` (79 checks, new any-of step tests),
`gameplay_loop_test` (180: step 4, Bình, the album at 67%), `quest_tracker_test` (79), `ui_screens_test` (1063) and
`pause_flow_test` (64). The builder freshness checks report no changes, and the Python checks pass. Captures checked
the map markers, the 2/3 HUD, Bình at the Canteen and the album card. No manual playtest, no Web build.

## PR 1.4 (2026-11-11, PR #48)

- Chapter 1 step 3: photograph the Tòa E entrance. **C** opens photo mode with the zoom locked at 1:1. **E** takes
  the photo, which counts when the player stands near the landmark; otherwise the view says why.
- `JournalSystem` (PD-021) and the album on the Sổ tay "Địa điểm" page (**J**): 6 slots, and a card with the picture,
  the verified name, an appearance line and a fictional note. Only Tòa E has content until VS4.
- The quest completes after the Tòa E photo for now; VS4 adds steps 4–6.
- Album picture sheet `ui_album_places_v01` (`review`): a crop of the in-game render of existing art, not new art.

Tests: all 44 Godot steps of `validate.yml` exit 0 locally, including the new `album_test` (33 checks) and
`photo_view_test` (75), and `gameplay_loop_test` (159), `pause_flow_test` (64) and `ui_screens_test` (1063). The builder
freshness checks report no changes, and the Python checks pass. Captures checked the viewfinder and the album card. No
manual playtest, no Web build. The exit-time ObjectDB leak warnings in suites that load `main.tscn` were already there
before this PR (baseline PR 1.3).

## PR 1.3 (2026-11-11, PR #47)

- M is now the `toggle_map` InputMap action; this closes open item 5 below.
- The map stays locked until An gives the card, and pressing M before that explains why.
- Top-right notices for items received and for the map.

Tests: all 42 Godot steps of `validate.yml` exit 0 locally, including the new `toast_test` (19 checks) and
`gameplay_loop_test` (127). The builder freshness checks report no changes, and the Python checks pass. A capture
checked the notice beside the quest card. No manual playtest.

## PR 1.2 (2026-11-11, PR #46)

- One-level dialogue choices: `DialogueChoice`, runner rules, and a choice menu in the dialogue box.
- Jokes at the gate (three answers) and at An's desk (two answers). Choices change no state.
- A display-only gate guard with new art (`npc_gate_guard_v01`, master take 1 chosen by the owner).

Tests: all 41 Godot steps of `validate.yml` exit 0 locally (`dialogue_runner_test` 144, `dialogue_box_test` 335,
`gameplay_loop_test` 122, `ui_theme_test` 1751). The Python checks pass. Captures checked the choice menu and the guard
at the gate. No manual playtest, no Web build.

## Guidance pass (2026-11-11, branch `feat/chapter1-guidance`, PR #45)

The owner's playtest feedback is fixed in code (PD-037):
- a "!" over the objective and an edge arrow when it is off screen;
- talk/look icons over nearby interactables;
- a map with a "Bạn" pin, an objective marker, a legend and a new title;
- a 4 s quest card.

Art (same day):
- The card desk is now real art: a table with a UIT cloth, and a banner reading "CHÀO MỪNG TÂN SINH VIÊN".
- An and Huy wear the UIT polo (16×24, 4 directions).
- Route: the owner chose the Agent Sprite Forge masters (Codex local CLI, no API spend); the frames were then
  reduced and finished by hand in pixel maps.
- Manifests are `review`. The owner approved the UIT blue ramp (0f2c96, 0954d3, 7fa0e6); it is now part of
  `upl_core_v1` (STYLE_GUIDE, `tools/art/render_phase03_art.py`).
- The Pixelorama MCP bridge did not write pixels in this session, so there is no `.pxo` for these assets yet; their
  editable sources are the pixel-map scripts.
- A local `.venv` (Python 3.12, `tools/requirements-dev.txt`) was added on this Mac; `.forge/` (the Forge ledger) is
  gitignored.

Final local run (2026-11-11, after the art): all 41 Godot steps of `validate.yml` exit 0, with no `FAIL` or script
error in any log. The Python checks also pass: `validate_repo.py`, `build_uit_campus.py --check`,
`build_asset_index.py --check`, and `unittest` (35 tests, OK). No manual playtest.

Tests: all 41 Godot steps of `validate.yml` exit 0 locally, including the new `guidance_test` (41 checks) and
`gameplay_loop_test` (117). `campus_boundary_test` now skips `GateACheck`, which stands outside the closed gate by
design. With the `.venv`, the Python checks pass for the first time on this Mac: `validate_repo.py`,
`build_uit_campus.py --check`, `build_asset_index.py --check` and `unittest` (OK). Windowed captures checked the edge
arrow, the "!", the icons and the map. No manual playtest yet.

## UX pass (2026-11-11)

[UX_AUDIT.md](../UX_AUDIT.md) records the audit. Changes:
- **Quest tracker:** a two-row card (320×76 instead of 320×140). It peeks for 6 s on every quest change, then folds to
  a 136×44 "Tab Nhiệm vụ" chip. **Tab** opens or folds it. It hides during dialogue, signs and the map.
- **`ModeController` (PD-033):** the map cannot open over a dialogue, and an open map freezes the player.
- **Pause menu:** a key list, and a confirm step before leaving for the title screen.

All 40 Godot CI steps exit 0 locally (new `mode_controller_test` 13; `hud_widgets_test` 185; `gameplay_loop_test`
103; `ui_screens_test` 714; `pause_flow_test` 52; `quest_tracker_test` 62). Windowed captures checked the card, the
chip, dialogue without the tracker, M during dialogue and the pause menu. No manual playtest yet.

## Test results (local, macOS, Godot 4.7.2, 2026-11-11, after Chapter 1 PR 1.1)

All 39 Godot steps of `validate.yml` exit 0, including the new `inventory_system_test` (47 checks) and the updated
`gameplay_loop_test` (91), `quest_tracker_test` (59), `dialogue_runner_test` (118: three removed dialogues are no
longer listed), `scene_load_test` (194), `hud_widgets_test` (168) and `pause_flow_test` (51). No `FAIL` or script error
in any log; the builder freshness checks report no changes; no `.import` churn. Visual check: one windowed capture of
the card desk (An and Huy draw behind the benches and in front of the Tòa A wall). Python checks as in the VS0 baseline
below. There was no manual keyboard playtest and no Web build.

## Test results (local, macOS, Godot 4.7.2, 2026-11-11, VS0 baseline on `main` @ f87a96c)

All 38 Godot steps of `validate.yml` exit 0 with Godot 4.7.2.stable on macOS:
import, smoke, the 32 suites (for example `gameplay_loop_test` 81, `quest_tracker_test` 51, `dialogue_runner_test` 124,
`scene_load_test` 192, `campus_pixel_art_test` 150 checks, 0 failures each), and the four builder freshness checks
("no changes"). The only `ERROR` line in the logs is the deliberate unknown-flag check in `gate_checkpoint_test`.
No `.import` churn. Python: `build_asset_index.py --check` passes; `validate_repo.py`, `build_uit_campus.py --check` and 4 unittest cases need Pillow, which is not installed on this Mac (not run). There was no manual keyboard playtest.

## Test results (local, Windows, Godot 4.7.2, 2026-11-09, after the Café Vối integration)

All 33 Godot CI steps pass locally, including the new `cafe_voi_area_test.gd` (154 checks), `gameplay_loop_test.gd`
(81, unchanged), `quest_tracker_test.gd` (51) and `canteen_area_test.gd` (187). The new suite loads `main.tscn` and
checks the PD-030 sort against the atlas pixels (entrance, front strip, south-west end, behind the annex), the umbrella
and tarp fades, the footprint collision, the small footprints of tables, chairs and poles, the way from the pavement to
the door and the counter, `loc_cafe_voi`, both Interactables, and that `GameplayRoot` records `VISITED(loc_cafe_voi)` and
`TALKED_TO(board_cafe_voi)` after reading the board. The kit gained new functions and modules only; the Nhà ăn and
Tòa D scripts re-run byte-identical, and the Café Vối scripts re-run byte-identical (27/27). Python checks as before
(CRLF-only failures). Visual check: in-game captures (`game/art_source/uit_cafe_voi_v01/review/ingame_cafe_voi_*_v02.png`).
There was no manual keyboard playtest.

## Test results (local, Windows, Godot 4.7.2, 2026-11-09, after the Nhà ăn integration)

All 32 Godot CI steps pass locally, including the new `canteen_area_test.gd` (187 checks), `gameplay_loop_test.gd`
(81, unchanged 3-step loop) and `quest_tracker_test.gd` (50). The new suite loads `main.tscn` and checks the PD-029 sort
against the atlas pixels for players at the entrance, in front of the railing, on the paved ring, beside the small drum,
behind the back block and in the walkway's inner part; the walkway roof fade; the footprint collision; the railing
blocking; the entrance anchor and the way into the walkway; and the `door_nha_an` Interactable's placeholder line.
The kit gained two new modules only (`awning`, `easel`), so the Tòa B, C, D, E and C–E link outputs are unchanged; the
Nhà ăn scripts re-run byte-identical (28/28). Python checks as before (CRLF-only failures). Visual check: in-game
captures at the entrance and under the walkway roof (`game/art_source/uit_canteen_v01/review/ingame_nha_an_*_v02.png`).
There was no manual keyboard playtest.

## Test results (local, Windows, Godot 4.7.2, 2026-11-08, after the Tòa D integration)

All 31 Godot CI steps pass locally, including the new `toa_d_area_test.gd` (110 checks). It loads `main.tscn` and checks
the PD-028 sort against the atlas pixels for players at the door, under the porch, in front of the long face, beside
the short end and behind the building, plus the footprint collision, the door anchor and the way in. Tòa B, C, E and the
C–E link outputs re-run byte-identical after the kit addition (`pitched_roof`); Tòa D re-runs byte-identical (19/19).
Python checks as before (CRLF-only failures). Visual check: in-game capture at Tòa D's door
(`game/art_source/uit_building_d_v01/review/ingame_toa_d_entrance_v02.png`). There was no manual keyboard playtest.

## Test results (local, Windows, Godot 4.7.2, 2026-11-08, after the C–E link integration)

All 30 Godot CI steps pass locally, including the two new suites:
- `canopy_fade_test.gd` (10 checks): the PD-027 fade on its own;
- `c_e_link_test.gd` (112 checks), on `main.tscn`:
  - layers and footprints;
  - both 5-step flights and the path under the canopy can be walked, while the wall bed blocks;
  - the roof fades while the player is under it and comes back after;
  - the roof edges meet Tòa C and Tòa E within 1 px.

Tòa B, Tòa E and Tòa C outputs re-run byte-identical after the kit additions; the link re-runs byte-identical. Python
checks as before (CRLF-only failures). Visual check: in-game captures under the canopy (faded) and at the east steps
(`game/art_source/uit_link_c_e_v01/review/ingame_c_e_link_*_v01.png`). There was no manual keyboard playtest.

## Test results (local, Windows, Godot 4.7.2, 2026-11-08, after the Tòa C integration)

All 28 Godot CI steps pass locally, including the new `toa_c_area_test.gd`. It runs 334 checks, among them:
- the PD-026 sort against the atlas pixels, for players at the lobby entrance, in front of the north wing, beside the
  west end and behind the building;
- the footprint collision;
- the entrance anchor and the ways in from the north and the east.

The builder freshness checks report no changes. `validate_repo.py` and the asset index `--check` pass. Tòa C v01's outputs
are unchanged and v02's 12 outputs re-run byte-identical. On this CRLF checkout, `test_campus_layout` and
`build_uit_campus.py --check` still fail on line endings only (30/31 unittest). Visual check: one in-game capture of
the Tòa C entrance (`game/art_source/uit_building_c_v01/review/ingame_toa_c_entrance_v02.png`). There was no manual
keyboard playtest.

## Test results (local, Windows, Godot 4.7.2, 2026-11-08, after the Tòa E integration)

All 27 Godot CI steps pass locally, including the new `toa_e_area_test.gd` (171 checks; it also checks the PD-025 sort
against the atlas pixels for players in front of, beside and behind the slab). Campus pixel art: 142 checks. Quest
tracker: 47 checks. The builder freshness checks report no changes. `validate_repo.py` and the asset index `--check`
pass. Tòa B's 29 code-drawn outputs and Tòa E v01's 16 are byte-identical after the kit changes. On this CRLF checkout,
`test_campus_layout` still fails on line endings only (30/31 unittest). Visual check: windowed captures of Tòa E in
`main.tscn` (overview, entrance, south-east face). There was no manual keyboard playtest.

## Test results (local, Windows, Godot 4.7.2, 2026-11-08, after the Tòa B integration)

All 26 Godot CI steps pass locally, including the new `toa_b_area_test.gd` (70 checks). Pixel campus: 141 checks. Quest
tracker: 46 checks. The other counts are the same as on 2026-11-06 below. The builder freshness checks report no
changes. `validate_repo.py` and the asset index `--check` pass. On this CRLF checkout, `build_uit_campus.py --check` and
`test_campus_layout` still fail on line endings only (30/31 unittest). A separate `.gitattributes` fix is pending on its
own branch. Visual check: windowed captures of Tòa B in `main.tscn` (overview, convex door, east end, plaza). There was
no manual keyboard playtest.

## Test results (local, Windows, Godot 4.7.2, 2026-11-06, after the gate A frontage)

All 25 Godot CI steps pass locally. `validate_repo.py` and the asset index `--check` pass on the checkout. On the CRLF
checkout, `build_uit_campus.py --check` and `test_campus_layout` fail on line endings only; both pass on an LF copy
(see `TESTING_STRATEGY.md`).

| Group | Results |
|---|---|
| Python | `validate_repo.py`, `build_uit_campus.py --check`, asset index `--check`, `unittest` (31/31) |
| Godot basics | Import/parse, smoke, scene loading (150 checks) |
| Gameplay suites | Dialogue runner (104), quest tracker (44), NPC + interaction (26), gate checkpoint (43), gameplay loop on the main scene (81), pause flow on the main scene (51), readable sign on the main scene (44), gate frontage on the main scene (81), Tòa A forecourt on the main scene (20, new) |
| UI suites | UI theme (1323), dialogue box (310), HUD widgets (168), UI screens (648) |
| Other suites | Player (78), FenceRow (840), Phase 02 (741), gate demo (106), pixel campus (140), campus debug keys (24) |
| Builder freshness | Re-import dry-run, gate demo, pixel campus: all "no changes" |

Not run:
- the Web build on other browsers, on slower machines, on a real host, or in fullscreen (see "Web build" below);
- a manual keyboard playtest by a person, including the UI wave 2 steps in `GAMEPLAY_LOOP_PLAYTEST.md`. The pause menu
  on the main scene was driven by synthetic key events only (`pause_flow_test.gd`, plus one windowed capture). The
  frontage was checked with a physics sweep, the suites and screenshots, not by walking it by hand.

### Web build (2026-11-11, VS7, release export, this Mac, built-in browser of the Claude desktop app, localhost)

- **Templates:** official `Godot_v4.7.2-stable_export_templates.tpz`; the SHA-512 matches the release's
  `SHA512-SUMS.txt`. Only the Web templates were installed, to
  `~/Library/Application Support/Godot/export_templates/4.7.2.stable/`.
- **Export:** `godot --headless --path game --export-release "Web" ../builds/web/index.html`, no errors. 47 MB on disk,
  about 12 MB with gzip (`index.wasm` 39.5 MB → 10.1 MB, `index.pck` 8.8 MB → 2.1 MB). A host must still compress
  `.wasm` and `.pck`.
- **Boot:** WebGL 2.0, Compatibility renderer, single-threaded. Title screen without Thoát; Tiếp tục locked with no
  save.
- **Flow:** Bắt đầu → campus with the quest card → Esc menu (Về bàn phát thẻ locked before the gate, three key rows)
  → Về màn hình chính → Tiếp tục unlocked.
- **Persistence:** after a full page reload (new server process, same origin), Tiếp tục was still unlocked and resumed
  the game. The save lives in the browser's IndexedDB, and the "Không lưu được lâu dài" notice did not show.
- **Console:** no errors. Two WebGL "framebuffer has zero size" warnings appeared while the pane was hidden.
- **Frame time:** 8.3 ms median, 9.4 ms worst over 240 frames, on the title-to-campus scene at the display rate (Apple
  M5 Pro).
- **Not tested:** walking far with held keys (the tool sends taps; walking was covered in the 2026-11-06 run), other
  browsers, slower machines, and a real host.

### Web build (2026-11-06, release export, Chromium in the Claude desktop app, this Windows machine, localhost)

- Export: exit 0, no errors. 45 MB on disk, about 11 MB with gzip (`index.wasm` 38 MB, `index.pck` 7.4 MB). A host must
  compress `.wasm` and `.pck`, or players download all 45 MB.
- Boots on WebGL 2.0 with the Compatibility renderer. No console errors in the whole run.
- Works: movement, the [E] prompt, dialogue, the quest HUD, the gate check and folded leaves, walking the street, the M map
  (runtime JSON), Esc pause, leaving for the title screen and starting again. Vietnamese text renders correctly.
- Frame time while walking the street, the densest area: 6.1 ms median, 6.3 ms worst, at the browser's 165 Hz.
  This machine has an RTX 3060; slower machines were not measured. Keys were synthetic browser events, not a person playing.
- 2026-11-07: the build starts on the title screen, Bắt đầu enters the campus, and the Tòa A area renders with the same
  frame time and no console errors. A browser throttles a hidden page to about 1 frame per second, so measure with the
  page in front.

### Repository cleanup (2026-11-05)
- Removed the legacy schematic campus (`main_legacy.tscn` and everything only it reached) with its
  three suites, the test-only `ModularFence` and its suite, one unreferenced duplicate concept set,
  and dead helpers. Recoverable from `7087b09`.
- Added `CampusDebugKeys` (shared inspection glue) and `class_name` for the four glue helpers.
  One-off reports were archived, then deleted in the docs consolidation; recover them from Git
  history (`git log -- docs/archive`). Index: [README.md](../README.md).

## Sprint plan (03–30 November 2026)

| Sprint | Dates | Goal |
|---|---|---|
| 01 First Playable | 03–10 Nov | Player, campus, 3 NPCs, E interaction, dialogue, one quest, HUD, browser export, release v0.1.0 |
| 02 Campus Alpha | 11–17 Nov | Wider campus, 10–20 NPC profiles, game clock, simple schedules, save/load |
| 03 Student Life | 18–24 Nov | Academic schedule, relationships, event conditions; optional AI dialogue NPC via an opt-in server |
| 04 Public Alpha | 25–30 Nov | Visual consistency, performance profiling, QA, campus accuracy review, browser release |

**Scope control:** if behind schedule, cut NPC count and building interiors before cutting the
completed player → NPC → quest loop.

## Phased roadmap

| Phase | Status | Content |
|---|---|---|
| A | Done | Audit, pattern evaluation, proposal, governance, skills |
| B0 | Done | Green baseline (R1, R2) |
| B | Done | `SceneTreeTest` base, scene-load test, `interact` action, physics layer names, Web export preset |
| C | Done | `Interactable`, `InteractionDetector`, `InteractionPrompt`, `CampusLocations`/`LocationTrigger`, `GameplayRoot` |
| D | Done | `NPCDefinition`, `npc.tscn` (enum FSM), `DialogueData`/`DialogueLine`, `DialogueRunner`, `DialogueBox`, 3 NPCs |
| E | Done (pending manual + browser playtest) | `GameState`, `QuestDefinition`/`QuestObjective`, `QuestTracker`, `QuestHud`, one quest |
| **Next** | — | Chapter 1 PR 1.1 ([CHAPTER_1.md](CHAPTER_1.md) §8); its slices take over MVP steps 2–5 below. Owner review of PD-023 before the NPC cast grows. Host the Web build and test it on another browser and a slower machine. A manual playtest. |
| F (MVP) | In progress (PD-018…022 accepted 2026-11-06; step 1 done) | [MVP_CAMPUS_TOUR.md](MVP_CAMPUS_TOUR.md) §10, in this order: (1) **done 2026-11-06** (without `Outside_Gate` and without the letter → card exchange); (2) extend `quest_orientation_day` to 6 steps + `TimeSystem` (PD-020; the canteen step visits `loc_nha_an_door`, and the canteen NPC can stand at `canteen_staff_spot` in `uit_canteen_landmarks_v01.json`); (3) `SaveService` autosave, 1 slot (PD-019, PD-022); (4) `JournalSystem` + journal UI (PD-021; reading an info board such as `board_cafe_voi` is already recorded as `TALKED_TO` and should count as visiting its place); (5) full campus map (`toggle_map`, M; not inside buildings) + objective markers; (6) minimal character creation. Interiors and `Outside_Gate` first need the PD-018 shell (`game.tscn` + `LevelHost`). |
| F+ (later) | Deferred | Clock and schedules (Strategy PD-010, GoF State), AI dialogue (below). NPC roster spawning is PD-023 (proposed; needed for the MVP cast). |
| G (P2) | Deferred | Optional server-side AI dialogue (Adapter/Proxy PD-012) |

Optional cleanup, in its own PRs and only on request (the debug-key helper, `class_name`s, single grid
constant and legacy-stack removal were done in the 2026-11-05 cleanup):
- InputMap actions for the campus debug keys;
- migrating the older suites to `SceneTreeTest`;
- snake_case names for the PascalCase campus scenes and scripts.

## Phase 3 campus pass (2026-11-10)

Audit baseline (`audit/REPORT.md`), then: map edge (P3a), ground v02 textures and polygon overlay (P3b, PD-031), outdoor
prop kit and landscaping in seven areas (P3c). Local results on the last branch: every Godot step of `validate.yml`
exits 0 (including the new `campus_boundary_test`, `campus_ground_v02_test`, `landscape_test` and the ground v02
freshness check); Python checks pass except the known CRLF-only `test_campus_layout` case.

Then the owner authorized the repaint (2026-11-10): Tòa A (`uit_building_toa_a_v02`) and Tòa B (`uit_building_b_v03`)
now have the 2026 light-blue walls; the cream v01/v02 files are kept and their manifests are `approved`, not
`integrated`.

Gate B then got its art (2026-11-10, F-07): `World/GateBArtSet` is a closed steel bar gate between two brick piers
with a guard booth, stone sign and small dressing, on the `gate_b` data anchor, plus a `GateBApron` ground scene.
Six new `uit_gate_b_*_v01` sprites, a new `gate_b_test.gd` suite in CI, and no gameplay change: there is still no
checkpoint at gate B and `World/Boundary` keeps the player inside. Not done: building moves, the Tòa C centre block
and Tòa D roof differences (C-23, C-24), a manual playtest and the Web export.

## Known issues

- Fixed 2026-11-10 (P3b, PD-031): stair-stepped road edges and the blue court and parking placeholders are replaced by
  the ground v02 polygon overlay. One 12-point walkway sliver (`walkway_d88ad6ef`) is not drawn. Yellow Phase 02
  site-furniture marks are still visible in a few places.

- Fixed 2026-11-10 (P3a): the grey area beyond the ground at the west, north and east edges is now lawn with a tree
  line, and the player can no longer walk onto it. A few asphalt slivers remain along the north edge.

- `python tools/art/render_phase03_art.py --check` does not only compare: it re-renders and
  overwrites the published files in place (tileset `.tres`, palettes, `docs/art/manifests/*`,
  `docs/art/ASSET_MANIFEST.json`) and then reports the difference. On Windows it also rewrites
  those files with LF endings, which shows up as LF→CRLF churn in `git status`. Do not run it on
  a working tree with uncommitted work; restore with `git checkout -- docs/art game/art_source/palettes`
  (and re-save the tileset only through the generator). The script is not fixed yet.

- "Về màn hình chính" still discards all progress, but since 2026-11-11 it asks for a second press first. `SaveService`
  (VS6) removes the loss.
- UI gaps against `UI_STYLE.md`: plain `Button`s and tabs still have no inner wood line (only `UiMenuButton` draws
  one); the HUD period is a fixed "Sáng" until `TimeSystem` exists; the ✓ on a finished quest step is not done.
- The opening of the gate is instant: the closed leaves are swapped for the folded stacks, with no retract animation.
- A building sorts by its front-most ground point, so anything behind that point is drawn under the whole sprite. A
  player against a wall in a recess, such as the Tòa A plaza, can lose the top of the head behind the wall. Props must stay
  clear of the facade for the same reason. Splitting building sprites would fix it.
- Asphalt pockets elsewhere on the campus (for example near gate B) remain; `GateStreet` only covers the gate A frontage.
- The sidewalk and road run on past the fence ends over the grey area at the west and east edges of the world.
- `InteractionPrompt.target_height` (16 px) is one value for all targets, so the prompt over `GateCheckpoint`, which has
  no sprite, sits by its origin. A per-target height on `Interactable` would fix it.
- Godot suites can report `0 failures` and exit 0 after a script error in an awaited function, with the remaining
  checks skipped (see `TESTING_STRATEGY.md`). `scene_load_test.gd` now guards its gallery section; other suites do not.
- The project theme also changes the generated world labels (for example `gate_a`, toggled with L): they now
  use VT323 at 25 px. `CampusPixelMap` still draws with the engine fallback font.

## Risks

| Risk | Mitigation |
|---|---|
| Esc may be kept by the browser in fullscreen, so `pause` could need a second key on Web (works in a window, 2026-11-06) | Check in fullscreen on a hosted build |
| Web performance on slower machines: the main scene has about 5,000 nodes, and only one fast machine was measured | Measure on a slower laptop before optimizing |
| A builder renaming `World`/`HUD` breaks the gameplay additions | `scene_load_test.gd` asserts the inherited paths |
| `GameplayRoot` grows into a god object | About 150-line limit (currently about 50); split by feature |
| NPC/location placement read as campus claims | Provisional flags in data and `CAMPUS_REFERENCE.md` |
| NPC art is a tinted player placeholder | Replace through `pixel-art-integration` once approved art exists |
| The gate barrier's open state is per session, not in `GameState` | Decide persistence with `SaveService` / day change |
| `main.tscn` hides three generated layout placeholders by name (`court_or_plaza_7e32a67b`, `gate_structure_9b643db3`, `gate_structure_ba398992`) that the smaller v04 art no longer covers | If the campus is regenerated with new IDs they show again; `readable_sign_test.gd` checks they stay hidden |
| `main.tscn` turns off `Phase02/Fences/fence_29db2da7` and `fence_a68e9c88` collision by name; new data IDs would bring back the invisible fence | `gate_frontage_test.gd` checks both bodies and sweeps the whole frontage |
| Stone sign lettering comes from the owner's photo and is not verified | `CAMPUS_REFERENCE.md`; `campus_verified` is false in the manifests |
| A quest objective targeting `npc_gate_guard` would override the gate dialogue | Check in MVP step 2 (quest step 1 "talk to the guard") |
| The headless smoke test exits 0 even on script errors | The gameplay loop suite asserts the wiring explicitly |

## Assumptions

- "No 3D-to-2D conversion" means no **new** conversion work. The existing pipeline is untouched.
- The pixel campus is the long-term world. The legacy schematic scene was removed (2026-11-05).
- Godot 4.7.2 stays pinned. No GUT or GdUnit4 release for 4.7.2 was verified (PD-016).
- Claude Code reads `.claude/skills/`. Codex reads them through `AGENTS.md`.

## Open items for the owner

1. Choose a host for the Web build (it must serve `.wasm` and `.pck` compressed), then test it on another browser and a
   slower machine.
2. Do a manual playtest of [GAMEPLAY_LOOP_PLAYTEST.md](GAMEPLAY_LOOP_PLAYTEST.md) and give feedback on
   NPC positions, dialogue text and pacing.
3. Review the defaults applied in `PATTERN_DECISIONS.md` ("Review outcome"). Each can be superseded.
4. Review PD-023 (NPC roster spawning; the PD-011 trigger is met by the MVP cast of 7–9 NPCs) and its
   open question in `PATTERN_DECISIONS.md`, then mark it `Accepted` or `Rejected`.
5. *Done 2026-11-11 (PR 1.3):* the map key is the `toggle_map` InputMap action (PD-014).
6. VT323 UI font (manifest `ui_font_vt323`, status `review`): the 25 px size was confirmed on 2026-11-06. Check
   the larger panels in a playtest and record the download source.
7. *Resolved 2026-11-11 by PD-032 (typed reward fields, no Command classes).* PD-007 (Command) watch: if the MVP authors effects in quest/dialogue data (letter → card, period
   change, journal unlock: 2 or more effect kinds), its trigger fires and needs a decision first.
