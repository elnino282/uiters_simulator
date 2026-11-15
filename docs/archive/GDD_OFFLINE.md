> Đã thay thế 15/11/2026 – xem [ONLINE_PLAN.md](../ONLINE_PLAN.md)

# Game Design Document — University Pixel Life

## Current playable behavior (2026-11-05)

The main scene is the full pixel-art campus, built offline from the Phase 01 campus layout with
code-drawn draft art ([campus/FULL_CAMPUS_PIXEL.md](../campus/FULL_CAMPUS_PIXEL.md)). The player
explores in eight directions, M opens the campus map, and the first gameplay loop is in: three NPCs,
E to talk, and one quest ("Ngày đầu đến trường": talk → visit → talk → return) with a quest HUD
([GAMEPLAY_LOOP_PLAYTEST.md](GAMEPLAY_LOOP_PLAYTEST.md)). There are no interiors, schedules or
save/load yet. Building identities and relative order are evidence-backed; exact footprints, doors,
fence, current access and metre scale remain unverified ([CAMPUS_REFERENCE.md](../CAMPUS_REFERENCE.md)). The Day 1–3 and Phase 01 sections below are history;
that schematic campus was removed in the 2026-11-05 cleanup.

**MVP design (2026-11-05):** the next playable target, the campus tour with the
"Tuần đầu tân sinh viên" quest, the discovery journal, the gate card check and autosave, is
specified in [MVP_CAMPUS_TOUR.md](MVP_CAMPUS_TOUR.md). Where it differs from the P1 list below
(for example: no running clock, periods change with quest progress), the MVP document wins for
the MVP. Its architecture follows PD-018…022 (accepted 2026-11-06) and the proposed PD-023 in
[PATTERN_DECISIONS.md](../PATTERN_DECISIONS.md).

Status: draft v0.1, 2026-11-03. Owner: solo developer.

## Game vision
Explore a recognizable top-down pixel-art reconstruction of the University of Information Technology (UIT), VNU-HCM, while role-playing student life with classes, peers, quests and events.

## Audience and platform
Desktop browser first. Developer uses Windows and macOS. Single-player and keyboard-first. No account or backend required for the prototype. Owner decision 2026-11-15
(PD-041, PD-042): online play (a minimal room, then online basketball, then online campus) and an Android build come
later, on a headless Godot server; see [ONLINE_DESIGN.md](basketball_v1/ONLINE_DESIGN.md).

## Player fantasy
Walk across campus, recognize destinations, meet memorable students, learn about schedules, and complete a short exploration quest.

## Core loop
Explore -> notice NPC / point of interest -> interact -> receive goal -> visit place / take action -> receive feedback -> continue exploring.

## Priority features
- P0 (Day 1): playable scene, player movement, camera, collision and placeholder terrain.
- P0 (Week 1): campus outdoor blockout, 3 NPCs, E interaction, dialogue, one quest, browser build.
- P1 (Weeks 2-4): verified campus layout, more NPCs, in-game clock, schedules, first academic activity, save/load.
- P2 (after first playable): dynamic friendships, deeper academics, AI-powered NPC dialogue using server proxy.

## World scope
Ultimate geography: entire UIT campus. Quality levels: L1 map blockout (all principal outdoor areas), L2 playable areas with interactions, L3 deep simulation. One area should be high fidelity before expanding the entire campus. All real-world placement must be reviewed against references.

## Art direction
Top-down readable pixel art; 16x16 tiles; 16x24 characters (provisional standard in `art/STYLE_GUIDE.md`); nearest filtering; 640x360 reference resolution. Placeholder geometry is allowed until the art style guide is approved.

## NPC design
- Background NPC: routes / schedule, low-cost offscreen simulation.
- Interactive NPC: stable id, profile, relationship, schedule, canned/contextual dialogue.
- AI-enabled NPC: optional server-based dialogue in a later phase; no AI calls per frame; deterministic game state remains authoritative.

## Day 1 exit criteria
- Project opens in Godot 4.7.2.
- F5 starts a scene with keyboard-controlled character and following camera.
- At least one obstacle blocks movement.
- Headless import and smoke test succeed on developer machine.
- Code and docs are committed to Git; no secrets.

## Explicit non-goals for Day 1
Detailed campus accuracy, advanced NPCs, classes, inventory, save/load, audio, multiplayer, LLM backend, monetization.

## Day 2 playable behavior (historical)
The player moves in eight directions with WASD or arrows at the same cardinal and diagonal speed. Four facing directions each have idle and walk animations; releasing movement retains facing, and pressing into an obstacle faces it without walking in place. Diagonal facing uses the horizontal direction. The camera follows on whole pixels with configurable zoom and future world limits. Original placeholder sprites and the abstract Day 1 obstacles remain temporary. No NPC or quest features are part of Day 2.

## Day 3 playable behavior (historical)
The outdoor campus blockout includes verified building names A–E in an explicitly provisional gameplay arrangement. A continuous road loop, pedestrian paths, plaza and lawn connect accessible entrance aprons and eight stable destination markers. Walls and a closed fence prevent passage; the camera follows within the map. Interiors remain closed. Building positions, footprints, entrances, vegetation and boundary geometry are unverified and visibly marked as provisional; screen directions are not geographic bearings. See `CAMPUS_REFERENCE.md`. No NPC, academic or quest system is part of Day 3.

## UIT entrance prototype (historical)

The arrival area contains concept-A low white retractable gates, a blue-white
guard booth and brown-gold Vietnamese stone sign. The player can walk through
the middle gap; prop bases block movement. Artwork derives from user-supplied
photos; game position/size remain provisional. The surrounding A-E blockout is
still abstract. This adds no external map exit, NPC, quest or generation service.

## Risks
Campus scale and artwork time; web performance; unverified locations; inconsistent AI art; scope creep; LLM cost/privacy. Mitigations: placeholder blockout, short tasks, human review, measure before optimization, server-side LLM later.

## UIT relative layout — 2026-11-04 (historical)

The outdoor blockout now uses the official March 2026 exam diagram with the main
gate at screen bottom: A left/E right near arrival, B above A, C right of B and
above E, D by the upper secondary entrance. Existing placeholder building forms
and entrance props remain. Data resources own placement and route geometry;
scale, exact footprints/doors, boundary and outdoor anchors remain provisional.
No new final or placeholder art, interiors or external transition is added.
Source evidence is in [CAMPUS_REFERENCE.md](../CAMPUS_REFERENCE.md); the earlier Day 3 description above records the historical abstract arrangement.
