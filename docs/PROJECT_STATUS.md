# Project status

Updated 2026-11-15 (G0). Keep this page short and current. The full status up to Chapter 1 VS7, with every test run
and the Web build notes, is archived in [archive/PROJECT_STATUS_CHAPTER1.md](archive/PROJECT_STATUS_CHAPTER1.md).

## Direction (owner, 2026-11-15)

- **The game is online only.** Chapter 1 (single-player) and the idea of chapters are dropped. Players will sign in
  with a UIT Google account, meet in rooms, chat and play minigames (piano, basketball).
- Plan, roadmap G0–G11 and the prompt for each step: [ONLINE_PLAN.md](ONLINE_PLAN.md). Design: [GDD.md](GDD.md).
  Basketball: [BASKETBALL.md](BASKETBALL.md). The old designs are in [archive/](archive/).
- Decisions ([PATTERN_DECISIONS.md](PATTERN_DECISIONS.md)): PD-044…046 accepted (minigame mode, basketball module,
  `bb_*` actions). PD-047 (network) and PD-048 (account data) are **Proposed**. PD-036 (Chapter 1) and PD-038…043
  (the PR #55 basketball design) are superseded. The handoff numbered the new decisions PD-038…042; the mapping is in
  ONLINE_PLAN §1.

## Where the code stands

- **Playable today:** title screen → Bắt đầu → gate A check → the full outdoor pixel-art campus with dialogue, NPCs,
  the quest HUD, guidance markers, the M map and the Esc pause menu.
- **Chapter 1 code is still in the repo** (VS0–VS7, PR #44–#52): card desk in the A–E courtyard, steps 3–6 of
  `quest_orientation_day`, `ChapterWiring`, `StuckWiring`, `SaveService` autosave and Tiếp tục, photo mode and album.
  G0b removes it or takes it out of the flow ([ONLINE_PLAN.md](ONLINE_PLAN.md) §3). What it keeps is listed there too.
- **No network, account, room or minigame code exists yet.**
- Architecture of what exists: [ARCHITECTURE.md](ARCHITECTURE.md).

## Roadmap

| Step | Content | Status |
|---|---|---|
| G0 | Online docs in the repo, Chapter 1 docs archived, decisions recorded, basketball court IDs | **Done 2026-11-15** (not committed) |
| G0b | Remove the Chapter 1 code, keep the tests green | **Next** |
| G1 | Network spike: headless server, two clients see each other | Waits for PD-047 `Accepted` |
| G2–G11 | Shell and rooms, Google sign-in (needs PD-048), avatar, first quest, minigames, release | See ONLINE_PLAN §5 |

## Test baseline

- Last full local run (2026-11-11, VS7, macOS, Godot 4.7.2): all 47 Godot steps of `validate.yml` exit 0, the builder
  freshness checks report no changes, and the Python checks pass. Details in the archived status.
- G0 changed docs only. Its checks are reported in the G0 summary; no Godot suite was run for it.

## Known issues (still valid)

- `python tools/art/render_phase03_art.py --check` re-renders and overwrites the published files before it compares
  (tileset `.tres`, palettes, `docs/art/manifests/*`, `docs/art/ASSET_MANIFEST.json`). Do not run it on a working
  tree with uncommitted work.
- Godot suites can report `0 failures` and exit 0 after a script error in an awaited function (see
  `TESTING_STRATEGY.md`). The headless smoke test also exits 0 on script errors.
- A building sorts by its front-most ground point, so a player against a wall in a recess can lose the top of the head
  behind the wall.
- Asphalt pockets remain on the campus (for example near gate B). The sidewalk and road run past the fence ends at the
  west and east edges. One 12-point walkway sliver (`walkway_d88ad6ef`) is not drawn.
- `InteractionPrompt.target_height` is one value for all targets, so the prompt over `GateCheckpoint` sits by its origin.
- `main.tscn` hides three generated layout placeholders and turns off two fence collisions by name; new data IDs would
  bring them back (`readable_sign_test.gd` and `gate_frontage_test.gd` check this).
- `game/scenes/main/main.tscn` still has a metadata note pointing to `MVP_CAMPUS_TOUR.md` (now archived); G0b fixes it.

## Risks

| Risk | Mitigation |
|---|---|
| Network is the largest unknown (WebSocket latency, sync of 20 players per room on the Web) | G1 first, before other online work |
| `godot-sqlite` is a GDExtension plugin | Check a 4.7.2 build for the Linux server before PD-048 is accepted |
| Web performance on slower machines (about 5,000 nodes in the main scene, one fast machine measured) | Measure on a slower laptop before optimizing |
| `GameplayRoot` grows into a god object (156 lines at VS7, limit about 150) | G0b removes three wirings; split by feature |
| Basketball paperdoll animation volume (about 18 frames × 4 directions × layers) | Greybox first; art only on request |
| Placements read as campus claims | Provisional flags in data and `CAMPUS_REFERENCE.md` |

## Open items for the owner

1. Review PD-047 (network) and PD-048 (account data) and mark them `Accepted` or change them. G1 and G3 wait for them.
2. Confirm the two basketball courts behind Tòa C and their order (`court_or_plaza_f087a84d` = court 1,
   `court_or_plaza_ea31bca0` = court 2) in [CAMPUS_REFERENCE.md](CAMPUS_REFERENCE.md).
3. PD-023 (NPC roster spawning) is still `Proposed`.
4. The open questions marked [MỞ] in [GDD.md](GDD.md) §8, for example the server host and domain.
