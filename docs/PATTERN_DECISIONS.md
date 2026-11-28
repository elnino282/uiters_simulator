# Pattern and architecture decisions

This log records architecture decisions in short ADR form. The rationale, dependency rules and
deferred designs are in [DESIGN_RATIONALE.md](DESIGN_RATIONALE.md).

**Statuses:** `Proposed` (awaiting the owner's review; do not implement) ·
`Accepted` (may be implemented) · `Deferred` (waiting for a trigger) ·
`Rejected` · `Superseded by PD-xxx`.

Agents: implement only `Accepted` decisions. To change a decision, add a new
entry that supersedes it. Do not edit history.

| ID | Decision | Pattern(s) | Status | Trigger / scope |
|---|---|---|---|---|
| PD-001 | Typed Godot signals are the only event mechanism between systems. Connections are made in `.tscn` files or the composition root. No custom observer classes and no global event bus. | Observer | Accepted | Week 1 gameplay slice |
| PD-002 | One `GameplayRoot` node in `main.tscn` wires the systems. It holds no rules or state and is split by feature beyond about 150 lines. | Mediator | Accepted | Week 1 gameplay slice |
| PD-003 | A hand-owned `World/Locations` node (`CampusLocations`) is the only world API for gameplay. Gameplay never addresses builder-generated node paths. | Facade | Accepted | Before the first quest |
| PD-004 | Keep the existing offline scene builders and their generated/hand-owned contract. Add no new builders for gameplay. Do not extend the 3D-to-2D conversion. | Builder | Accepted (documents the status quo) | Now |
| PD-005 | New GDScript tests extend a shared `SceneTreeTest` base. Existing tests migrate only when they are touched for other reasons. | Template Method | Accepted | Phase B |
| PD-006 | NPC behaviour uses an enum FSM with a `state_changed` signal. Promote it to GoF state objects only when the trigger is met. | State | Accepted (enum) / Deferred (GoF) | Trigger: more than 4 NPC states or per-state enter/exit/update logic |
| PD-007 | Data-authored dialogue and quest effects as `Resource` commands. | Command | Deferred | Trigger: 2 or more effect kinds authored in data |
| PD-008 | Versioned `GameState` snapshots for save/load. All mutable gameplay state lives in `GameState` from day one. | Memento | Superseded by PD-019 (2026-11-06) | Trigger: Sprint 02 save/load |
| PD-009 | At most one autoload (`GameState`), holding state only. | Singleton | Superseded by PD-018 (2026-11-06) | Trigger: first scene change that must preserve state, or save/load |
| PD-010 | `NPCMovementBehavior` resources (stationary, route, schedule). | Strategy | Deferred | Trigger: a second movement behaviour |
| PD-011 | An NPC spawner instantiates NPCs from roster data. | Factory Method | Deferred (trigger met; see PD-023) | Trigger: NPCs come from data, or more than about 5 NPCs |
| PD-012 | A `DialogueProvider` port: a local deterministic provider, plus an optional remote adapter behind a caching/rate-limit wrapper. Never call a model API from the client. | Adapter, Proxy | Deferred | Trigger: P2 server-side AI dialogue is approved |
| PD-013 | Abstract Factory, Prototype, Bridge, Composite, Decorator, Flyweight, Chain of Responsibility, Interpreter, Iterator and Visitor are not implemented as custom code. Engine features or conventions cover them (see `DESIGN_RATIONALE.md`). | — | Accepted | Now |
| PD-014 | New gameplay and UI keys are `InputMap` actions (`interact` = E). Debug keys of the campus inspection scenes stay physical keycodes, shared through `CampusDebugKeys` since the 2026-11-05 cleanup; moving them to `InputMap` is still open. | (engine input propagation) | Accepted | Week 1 gameplay slice |
| PD-015 | Interaction areas use their own physics layer (proposed layer 3) and never collide with bodies. | — | Accepted | Week 1 gameplay slice |
| PD-016 | Do not install GUT or GdUnit4 now. Keep the in-repo `SceneTree` harness. Re-evaluate in a spike branch once a release that explicitly supports Godot 4.7.2 is verified. | — | Accepted | See `TESTING_STRATEGY.md` |
| PD-017 | Gameplay nodes are added to `main.tscn` (inherited) rather than to the generated `CampusPixelArt.tscn`. | — | Superseded by PD-018 (2026-11-06) | Week 1 gameplay slice |
| PD-018 | Scene changes keep state **without an autoload** (option A below). A hand-owned persistent shell `scenes/main/game.tscn` becomes the main scene and holds `GameplayRoot`, the gameplay HUD and a `LevelHost`. Campus (`main.tscn`), `Outside_Gate` and building interiors are level scenes swapped under `LevelHost`; the campus level is cached, not freed. Systems and HUD go in the shell, level-specific nodes in hand-owned level scenes, never in the generated campus scene. No new autoload. | Mediator (existing), Facade (level facade, extends PD-003) | Accepted (2026-11-06) | MVP: `Outside_Gate` and building interiors (`MVP_CAMPUS_TOUR.md` §5, §8.5) |
| PD-019 | Save game = versioned `GameState` snapshot (`to_snapshot()` / `restore()`), keeping PD-008's rule that all mutable gameplay state lives in `GameState`. One slot, `user://save_slot_1.json`, with `schema_version` inside the JSON, written only by `SaveService`. Saved: quest, flags and items, period, journal progress, current level ID and player position; no node is serialized. Loading resumes in the saved level at the saved position; "a new day starts outside the gate" applies only on a day change. | Memento | Superseded by PD-048 (2026-11-15; removed in G0b) | MVP step 3: autosave, 1 slot (§2 #13, §8.3) |
| PD-020 | `TimeSystem` (`RefCounted`, created by `GameplayRoot`): no clock and no `_process`. Listens to `QuestTracker.quest_updated`/`quest_completed`, reads the period of the new objective from quest data, writes `GameState.period` and emits `period_changed(period)`. Holds no state of its own. | Observer (signals only) | Accepted (2026-11-06) | MVP step 2 (§2 #7, §8.2) |
| PD-021 | `JournalSystem` (`RefCounted`, created by `GameplayRoot`): rules only, no save functions of its own. Progress is stored in `GameState` (it reuses `event_counts`, plus new event kinds for signs and hidden details); per-zone percentages are computed from read-only location data. Emits `entry_unlocked` and `zone_progress_changed`. | Observer (signals only) | Accepted (2026-11-06) | MVP step 4 (§6, §8.2) |
| PD-022 | `SaveService` (`RefCounted`, created by `GameplayRoot`): file I/O only (`save`, `load`, `has_save`, `is_persistent`). The path is injected. Writes go to a temp file and are then renamed. `GameplayRoot` (or a feature helper split from it) triggers autosave on quest step, period change and gate pass, at most once per frame. | — | Superseded by PD-048 (2026-11-15; removed in G0b) | MVP step 3 (§8.3) |
| PD-023 | NPCs come from per-level roster data (activates PD-011). An `NPCRoster` `Resource` per level lists entries (`NPCDefinition`, anchor `loc_*` ID, periods present). A hand-owned `NPCSpawner` node under each level's `World/NPCs` instantiates `npc.tscn` for the entries of the current period, places them through the level's `CampusLocations` anchors, and re-spawns on `period_changed`. No spawn state of its own: presence is derived from `GameState.period`. The three hand-placed NPCs move into the campus roster. | Factory Method | Proposed | Trigger of PD-011 met: MVP cast of 7–9 NPCs with per-period presence (§7, §8.4) |
| PD-024 | Tòa B, a concave (half-ring) building the player can walk around and into: its art is a **base** layer (wall pixels below 35 px) drawn under the player (`z_index = -1`) and an **upper** layer split **per block** into six Y-sorted `Sprite2D`s, each placed at its own ground pivot (the block's front-most footprint point), all regions of one atlas. Hand-owned set `World/ToaB` in `main.tscn`; the generated `building_06` draft is hidden by an override. No new script type. | — | Accepted (2026-11-08) | Large concave buildings (Tòa B); other buildings keep one pivot until an occlusion error is shown |
| PD-025 | Tòa E, a long slab seen diagonally (two visible faces): **base** layer (podium, wall pixels below 33 px) under the player (`z_index = -2`, so the entrance-stair decal at -1 draws over the podium); the **upper** layer split into Y-sorted `Sprite2D` regions of one atlas: 16 px **strips along the long axis**, each at the front-most point of the tower footprint inside the strip; the south-east short face in 16 px **rows across the slab**, each at its front-most point; the spiral stair and each round column as their own sprite at their front-most point. Hand-owned set `World/ToaE` in `main.tscn`; the generated `building_04` draft is hidden by an override. No new script type. Extends PD-024 to a convex diagonal slab. | — | Accepted (2026-11-08) | Tòa E; other diagonal slabs when an occlusion error is shown |
| PD-026 | Tòa C, a long block with two wings round courtyards, seen diagonally (north faces and the west end visible): PD-025's method. **base** layer (ground-floor storey, lobby pillars and inner lobby, wall pixels below 35 px) under the player (`z_index = -2`, the apron decal at -3); the **upper** layer split into Y-sorted `Sprite2D` regions of one atlas: 16 px **strips along the long axis**, each at the front-most ground point of the building's blocks inside the strip, and the west end of the west block in 16 px **rows**, each at its front-most point. Hand-owned set `World/ToaC` in `main.tscn`; the generated `building_02` draft is hidden by an override; collision stays the generated footprint. The canopy walkway and terrace shared with Tòa E are left for a separate task. No new script type. | — | Accepted (2026-11-08) | Tòa C |
| PD-027 | Roofs the player can walk under (first: the C–E canopy walkway): the roof layer is its own `Sprite2D` at `z_index = 1`, so it always draws above the player; a small `CanopyFade` (`Area2D`, mask = player layer, roof injected by `@export`) tweens the roof's `modulate.a` to 0.35 in 0.2 s while a player body is inside the roof's ground footprint and back to 1 when the last one leaves (it counts bodies, emits `faded_changed`). Roof pixels that a nearer building hides are removed in the art, so the roof never covers them. Posts and beds Y-sort at their feet. No autoload, no tree lookups. | Observer (Godot signals) | Accepted (2026-11-08) | Canopies and other walk-under roofs; answers PD-024's occlusion-fade question for roofs only (building uppers still do not fade) |
| PD-028 | Tòa D, a one-storey hall with a hipped roof, rotated 25° against Tòa C (front long face and one short end visible): PD-025/PD-026's method. **base** layer (lower walls below 12 px) under the player (`z_index = -2`, apron at -3); the **porch** (roof and two posts) as its own Y-sorted sprite at its front edge, so a player under it draws in front of the door wall and behind the porch; the visible short end in 16 px **rows**; the rest in 16 px **strips along the long axis**, each at the front-most point of the walls in the strip. Hand-owned `World/ToaD` in `main.tscn`; the generated `building_01` draft is hidden by an override (the generated scenes still use the draft PNG, so it is not deleted); collision stays the generated footprint. No new script type. | — | Accepted (2026-11-08) | Tòa D |
| PD-029 | Nhà ăn, a two-storey block of two drums, a V between them and a back block, with a covered walkway on its north-east side: PD-025…PD-028's method, cut by **screen columns** because the front is curved. **base** layer (plinth, walls below 12 px and the railing) under the player (`z_index = -2`, apron at -3); the **upper** layer in 16 px **screen columns**, each Y-sorted at the front-most ground point of the walls (with the 2 px fins) in its column. The walkway roof follows PD-027 (`z_index = 1` under a `CanopyFade`, roof pixels the large drum hides are left out); its arch legs, the easel and the step cheeks are Y-sorted props with small footprints; the railing has thin collision bands. Hand-owned `World/NhaAn` in `main.tscn`; the generated `building_05` draft is hidden by an override (kept: the generated scenes use it); collision stays the generated footprint. No new script type. | — | Accepted (2026-11-09) | Nhà ăn |
| PD-030 | Café Vối, a tall one-storey hall with a gable roof, a front strip of tables under the eaves and a tarp at the north-east end: PD-029's method. **base** layer (walls below 12 px) under the player (`z_index = -2`, apron at -3); the **upper** layer in 16 px **screen columns**, each Y-sorted at the front-most ground point of the walls (hall, back annex, south-west lean-to) in its column, not of the layout footprint. The three umbrellas and the tarp follow PD-027 (each its own `Sprite2D` at `z_index = 1` under a `CanopyFade` on its ground area). Tables, chairs, poles, planters, counter, board and tarp posts are Y-sorted `StaticBody2D` props with small footprints; the pots are plain sprites. Hand-owned `World/CafeVoi` in `main.tscn`; the generated `building_03` draft is hidden by an override (kept); collision stays the generated footprint. The counter and the board are plain `Interactable`s (no new script type). | — | Accepted (2026-11-09) | Café Vối |
| PD-031 | Roads run at about 45° to the 16 px grid, so the v01 tile ground shows 16 px stair-steps, and courts and parking are flat placeholder fills | Builder (existing pattern) | Accepted (2026-11-10) | Ground v02: a generated, display-only polygon overlay |
| PD-032 | Quest-step rewards are typed fields on `QuestObjective` (`give_items`, `take_items`, `set_flags`), applied by `QuestTracker` when the step completes. No effect classes. Supersedes PD-007 for quest-step effects. | — (data fields; Command rejected) | Accepted (owner, 2026-11-11) | Chapter 1: card + map unlock at the desk, shirt on return |
| PD-033 | `ModeController` (`RefCounted`, created by `GameplayRoot`): one gameplay mode at a time (`EXPLORE`, `DIALOGUE`, `MAP`, `PHOTO`, `MENU`), entered only from `EXPLORE`; emits `mode_changed`. Player, detector, map, photo overlay, bag and album follow it. Pause stays on `get_tree().paused` above every mode. | State (enum) | Accepted (owner, 2026-11-11) | Chapter 1: five overlays would otherwise each lock the player |
| PD-034 | Minimal key-item bag: `ItemDefinition` resources (`item_*`), item IDs in `GameState.items`, rules in `InventorySystem` (`RefCounted`): give, take, equip outfit. No grid, stacks, use or trade. Supersedes "Inventory is not planned" in `DESIGN_RATIONALE.md`. | — | Accepted (owner, 2026-11-11); the bag view is out of the game flow since G0b (2026-11-15) | Chapter 1: admission letter, student card, UIT shirt |
| PD-035 | Photo mode checks framing with pure rules (`PhotoRules`); a valid shot records `PHOTOGRAPHED(loc_*)`. The album shows a curated image per landmark (an `AtlasTexture` of existing art); runtime screenshots are never saved. The album is the "Địa điểm" page of the journal (PD-021). | — | Accepted (owner, 2026-11-11); out of the game flow since G0b (2026-11-15), code kept | Chapter 1 photo and album |
| PD-037 | Guidance to the current objective: a "!" above the target while it is on screen, an 8-direction arrow at the screen edge while it is not, and an objective marker on the campus map, all fed by `QuestObjective.marker_location_id` (else the VISIT location or the TALK_TO NPC). Nearby interactables get a small talk/look icon. Supersedes `MVP_CAMPUS_TOUR.md` §2 #6 ("no arrows"). | — (presentation; `GuidanceWiring` split from `GameplayRoot`, PD-002) | Accepted (owner, 2026-11-11) | Owner playtest: after the gate the player did not know where to go |
| PD-036 | Chapter 1 "Nhập học và khám phá khuôn viên" replaces the MVP quest "Tuần đầu tân sinh viên" (`MVP_CAMPUS_TOUR.md` §4) and keeps the id `quest_orientation_day`. An is a **stationary** desk NPC (supersedes MVP §2 #5). The card desk stands in the A–E courtyard, all outdoors, so PD-018 is not needed for Chapter 1. `TimeSystem` (PD-020) moves to Chapter 2. | — | Superseded (owner, 2026-11-15: Chapter 1 dropped, the game is online only; [ONLINE_PLAN.md](ONLINE_PLAN.md)) | Chapter 1 scope |
| PD-038 | Minigame host: `ModeController` gains `MINIGAME`; a court `Interactable` asks `BasketballWiring` (split from `GameplayRoot`, PD-002) to request the mode and open `HUD/BasketballMinigame` (a `CanvasLayer` in `main.tscn` until the PD-018 shell exists). The minigame emits `finished(result)`/`closed()`; the wiring records the result and releases the mode. | State (enum, extends PD-033) | Superseded by PD-044, PD-045 (2026-11-15) | Basketball minigame ([archive/basketball_v1/](archive/basketball_v1/GODOT_ARCHITECTURE.md)) |
| PD-039 | The basketball match is a deterministic fixed-step simulation (`BasketballMatchSim`, `RefCounted`, seeded RNG, custom circle/box collisions, no physics bodies). Players are driven by interchangeable `BasketballInputSource`s (keyboard, AI, later network) that each return a `BasketballCommand` per step; views only read the sim. | Strategy (input sources); State (enum) for player, ball and match | Superseded by PD-045 (2026-11-15) | Basketball minigame |
| PD-040 | `GameState.minigame_stats` (per mode and difficulty: played, won, lost, best score, streak) in the snapshot; `SCHEMA_VERSION` 1 → 2 with a migration that fills missing keys. Matches in progress are not saved. | Memento (extends PD-019) | Superseded (owner, 2026-11-15: no local progress save; [ONLINE_PLAN.md](ONLINE_PLAN.md) §3) | Basketball minigame G7 |
| PD-041 | Online play (rooms, lobby, Elo, leaderboards) and an Android build, as drawn in the Figma "Uiters Online" wireframes, are **in scope** after the offline minigame (G10–G11). The owner allows a backend and network dependency in principle. No online work starts until a separate decision fixes the server, sync model (lockstep/rollback over `BasketballCommand`), accounts and Elo; until then the minigame stays offline and keeps a `BasketballNetInput` slot only. The GDD ("single-player, no backend") must be updated with that design. | — | Superseded (owner, 2026-11-15: the game is online only; design in PD-047, PD-048) | Figma Uiters Online 01–19 |
| PD-042 | Online basketball is server-authoritative: a headless Godot 4.7.2 server (same repo, same `BasketballMatchSim`) over WebSocket (`wss` behind a reverse proxy), raw binary packets through a `NetTransport` (WebSocket / loopback for tests), not SceneTree RPC. Clients predict only their own player and reconcile from 30 Hz snapshots; others and the ball are interpolated; steals and blocks use server-side lag compensation up to 150 ms. | Strategy (transport) | Superseded by PD-047 (2026-11-15) | PD-041 scope; [ONLINE_DESIGN.md](archive/basketball_v1/ONLINE_DESIGN.md) |
| PD-043 | Online identity and rating: **deferred by the owner (2026-11-15)**; until then online players have a session-only display name and no stored profile. When resumed, the draft is an anonymous 128-bit server token in `user://`, a display name and faculty, no email or password; Elo (start 1200, K 40 for 10 matches then 24, team mean in 2v2; matches with an NPC fill do not count (owner); leaving loses); profiles in server-side JSON with atomic writes. | — | Superseded by PD-048 (2026-11-15) | PD-041 scope; ONLINE_DESIGN.md §6 |
| PD-044 | `ModeController` gains `MINIGAME` (extends PD-033: entered only from `EXPLORE`). The overlays on J, I, C and M (Sổ tay, bag, photo, map) ignore their keys while the mode is not `EXPLORE`. Entering a minigame is `request(MINIGAME)`, leaving it `release(MINIGAME)`. | State (enum, extends PD-033) | Accepted (owner, 2026-11-15) | Minigames; [BASKETBALL.md](BASKETBALL.md) §2.5, §4.2. Supersedes PD-038 |
| PD-045 | Each minigame is a module. Basketball lives in `game/scripts/minigames/basketball/` (`core/`, `input/`, `ai/`, `view/`, `modes/`) with a headless `RefCounted` core (`BallSim`, `ShotSolver`, `MatchRules`, `AthleteState`, `MatchSim`): fixed 60 Hz step, own integration, no physics bodies, driven by `Intent`s from `LocalInput`/`AIInput`/`NetInput`. `BasketballWiring` (a `*_wiring.gd` split from `GameplayRoot`, PD-002) connects it. A match runs in its own court scene, never on the generated campus scene; parameters are `.tres` in `game/data/minigames/basketball/`. No autoload. | Mediator (existing wiring); Strategy (input sources) | Accepted (owner, 2026-11-15) | [BASKETBALL.md](BASKETBALL.md) §4.2–4.3. Supersedes PD-038, PD-039 |
| PD-046 | Minigame keys are their own `InputMap` actions (`bb_*`: J throw, K steal, L/Space block, Shift dash, I pass) on the same physical keys as the overlays; they act only in `MINIGAME` mode. No new physical key (no U). | — (InputMap, PD-014) | Accepted (owner, 2026-11-15) | [BASKETBALL.md](BASKETBALL.md) §3.3 |
| PD-047 | Network: a headless Godot 4.7.2 server (same repo) with `WebSocketMultiplayerPeer`, `wss` (TLS) only. Many rooms in one server process, each room a child node; sync is filtered per room by `MultiplayerSynchronizer` visibility. `MultiplayerSpawner`/`MultiplayerSynchronizer` for players. The server is authoritative (it validates positions and scores); minigames send only scores and events, except online versus matches, where the server runs `MatchSim` (60 Hz tick, 20 Hz snapshots). The local `Player` stays; others are a separate `RemotePlayer`. Client-side `NetClient` is not an autoload; the server address comes from configuration. | — (engine high-level multiplayer) | Accepted (owner, 2026-11-15) | G1, G2, G9 ([ONLINE_PLAN.md](ONLINE_PLAN.md), [GDD.md](GDD.md) §3). Replaces PD-042 |
| PD-048 | Account data: SQLite on the server (`godot-sqlite` plugin) in a Docker volume with daily backup. Only the server writes; the client keeps no progress save (only local settings). Accounts are Google sign-in limited to `@gm.uit.edu.vn` (the server checks the ID token signature, `aud` and `hd`). Tables: `players(id, google_sub, name, major, avatar_json, created_at)`, `scores(player_id, game, song_id, score, accuracy, created_at)`, plus first-quest progress and items, and versus Elo with match history. Accepting this entry is also the owner's permission for the `godot-sqlite` plugin. | — | Accepted (owner, 2026-11-15) | G3, G5, G6, G9 ([GDD.md](GDD.md) §2 #3, §3). Replaces PD-043 |
| PD-049 | Amends one point of PD-018: while an interior is active, the cached campus level **stays in the tree**, hidden and with `process_mode = DISABLED` (its bodies and areas leave physics, its canvas layers are hidden), instead of being removed from the tree. Its `World/NetLobby` is `PROCESS_MODE_PAUSABLE` on its own, so the room, chat and spawned players keep working. Interiors are still freed when left. Levels are `LevelDefinition` resources (`level_*`, scene, `keep_loaded`) listed on `LevelHost`; doors are `LevelExit` interactables that name their target level and spawn by ID. | — (engine process modes) | Accepted (owner approved the G5a plan, 2026-11-16) | G5a: the Tòa A interior ([ONLINE_PLAN.md](ONLINE_PLAN.md) G5) |
| PD-050 | Nội thất dùng chung. `RemotePlayer.level_id` (đồng bộ khi đổi, `""` = campus) thay cờ `away`; `away` còn là getter tính ra (`level_id != ""`). Level có trong `game/data/net/shared_levels.tres` thì người cùng phòng thấy nhau: client gửi vị trí theo tọa độ level, server chặn trong khung của level và trả lại vị trí campus khi ra. Nội thất vẽ proxy cục bộ (`LevelPresence`) của các node campus đang đỗ có cùng `level_id`; node đồng bộ vẫn chỉ nằm dưới `NetLobby` của campus. Level không có trong danh sách vẫn riêng tư như cũ. Dự phòng nếu không ổn định: không đồng bộ vị trí trong nhà, chỉ hiện người đang đàn ngồi ở ghế. | — (engine replication) | Accepted (chủ dự án duyệt plan G7–G10 ở Cổng 1, 2026-11-17) | G7: đàn piano trong `level_toa_a`. Bổ sung PD-047 và PD-049 |
| PD-051 | Module piano ở `game/scripts/minigames/piano/` (`core/`, `view/`) theo cùng khuôn PD-045: core `RefCounted` chạy headless (`PianoChart`, `PianoJudge`, `PianoRules`), tham số trong `game/data/minigames/piano/piano.tres`, beatmap JSON sinh bằng `tools/midi_to_beatmap.py`. Phím là action `pn_lane_0…6` (A S D F J K L), chỉ chạy trong mode `MINIGAME`. Nhịp đọc từ `PianoClock` (đồng hồ neo vào lúc bắt đầu bài, không cộng dồn `delta`; nguồn đồng hồ chốt sau spike Web), trừ độ lệch hiệu chỉnh lưu cục bộ. Âm thanh: bus `Piano`, mẫu tổng hợp bằng script. Server chuyển tiếp nốt đang đàn cho người cùng phòng và cùng level. | Mediator (wiring có sẵn) | Accepted (chủ dự án duyệt plan G7–G10 ở Cổng 1, 2026-11-17) | G7 ([GDD.md](GDD.md) §4) |
| PD-052 | Trận đối kháng online có giới hạn 6 phút: hết giờ đội nhiều điểm hơn thắng; hòa thì bàn thắng vàng. Trận offline với NPC giữ luật chạm 11, không đồng hồ. Số phút nằm trong `match.tres`. | — | Accepted (chủ dự án duyệt plan G7–G10 ở Cổng 1, 2026-11-17); superseded in part by PD-059 (2026-11-17) | G9. Chốt mục [MỞ] của [BASKETBALL.md](BASKETBALL.md) §3.2 |
| PD-053 | Camera đối kháng trượt ngang theo bóng, khóa trục dọc. Màn đấu nằm trong `HUD/MinigameHost` nên camera là độ lệch của một `Node2D`, không phải `Camera2D`. | — | Accepted (chủ dự án duyệt plan G7–G10 ở Cổng 1, 2026-11-17); superseded in part by PD-059 (2026-11-17) | G8 ([BASKETBALL.md](BASKETBALL.md) §4.1) |
| PD-054 | Chat trong trận dùng lại chat phòng (`ServerChat`, `ChatPanel`); không có kênh chat riêng cho trận. | — | Accepted (chủ dự án duyệt plan G7–G10 ở Cổng 1, 2026-11-17) | G9 |
| PD-055 | Netcode trận: server chạy `MatchSim` 60 Hz và gửi snapshot 20 Hz; client gửi `Intent` có số thứ tự, dự đoán chuyển động của mình, nội suy người khác 100 ms, bóng theo server; bù trễ chặn/cướp tối đa 150 ms. Ghế trong trận giữ theo **account id**: rớt mạng thì NPC thay, đăng nhập lại trong 30 giây thì nhận lại ghế, quá hạn tính thua. Elo: K = 32, khởi đầu 1200, 2v2 dùng trung bình đội, rời trận tính thua; trận có NPC lấp chỗ không đổi Elo. | Strategy (nguồn input, PD-045) | Accepted (chủ dự án duyệt plan G7–G10 ở Cổng 1, 2026-11-17) | G9 ([BASKETBALL.md](BASKETBALL.md) §4.6). Bổ sung PD-047 |
| PD-056 | Dữ liệu server, schema 4 (bổ sung PD-048): bảng `ratings`, `matches`, `match_players`, `friendships`; truy vấn điểm lọc theo `song_id`; `AccountStore` vẫn là lớp duy nhất chạm SQLite và có `transaction()`. `ServerScores` thành bảng đăng ký theo game (`ScoreGame`): Ném bóng giữ nguyên hành vi, piano thêm vào. | Strategy (`ScoreGame`) | Accepted (chủ dự án duyệt plan G7–G10 ở Cổng 1, 2026-11-17) | G7 (điểm piano), G9 (Elo), G10 (bạn bè) |
| PD-057 | Menu Esc 5 tab (`GameMenu`: Thẻ SV & Tủ đồ · Bản đồ · Bạn bè · Sổ tay · Cài đặt) thay `PauseMenu` trong luồng chơi; game online nên Esc không dừng cây. M mở thẳng tab Bản đồ. HUD phải hiện giờ thật Việt Nam và buổi qua helper `WallClock` chỉ để hiển thị (không ghi vào `GameState`, không đổi PD-020); % khám phá tính từ `GameState.visited` lưu ở server. | — | Accepted (chủ dự án duyệt plan G7–G10 ở Cổng 1, 2026-11-17) | G10 ([GDD.md](GDD.md) §2 #13, #14) |
| PD-058 | Bạn bè: bảng `friendships(user_a, user_b, status, created_at)`, server là bên ghi duy nhất (`ServerFriends`); luật dùng chung client–server ở `FriendRules` (50 bạn, 10 lời mời chờ); `RateLimit` (token bucket) chặn spam lời mời và cũng dùng cho relay piano. | — | Accepted (chủ dự án duyệt plan G7–G10 ở Cổng 1, 2026-11-17) | G10 |
| PD-059 | Đối kháng bóng rổ nhìn ngang 1v1 (G8R). Thay phần đồng hồ của PD-052 (trận 60 giây, hòa thì hiệp phụ 15 giây lặp lại, cả offline và online; không còn chạm 11, 6 phút hay bàn thắng vàng) và phần camera của PD-053 (cả sân trong một màn 640×360, camera đứng yên). Bổ sung PD-046: `bb_jump` (W, ↑, Space, L) thay `bb_block`, `bb_super` (I) thay `bb_pass`, không thêm phím vật lý. Bỏ 2v2 (offline và online), chuyền và alley-oop. Thêm năng lượng và Siêu ném (bổ sung 2026-11-17 theo chủ dự án: Siêu ném không bị chặn). `MatchSim` giữ bề mặt dùng ở tầng mạng (PD-055 không đổi); vị trí `(x, 0)` + độ cao `z`; `BallSim` dùng lại với bộ tham số `versus_ball.tres` riêng. Art chibi 32×48 vẽ bằng script, màu da/tóc theo nhân vật người chơi. Bổ sung 2026-11-17 (Cổng R1 chưa đạt, chủ dự án chọn): art v02 vẽ bằng code theo khung xương từ bộ phận pixel vẽ tay, chỉnh tay trong Pixelorama, cùng bảng màu và viền với nhân vật campus (ảnh tạo bằng Codex đã thử và bị loại vì không đồng bộ), khung 64×96, nhìn 3/4, vành cao 150 px trên sàn, bóng 16 px (BASKETBALL.md R.8b). Chi tiết: BASKETBALL.md mục R. | PD-046, PD-052, PD-053 | Accepted (chủ dự án duyệt plan G8R, 2026-11-17) | G8R |
| PD-060 | Đối kháng G8S, bổ sung PD-059 (chi tiết: BASKETBALL.md mục S). (1) **Kiểu cầu thủ** chọn trước trận: `Archetype` Resource (`data/minigames/basketball/archetypes/*.tres`) gồm hệ số chỉ số và một kỹ năng; 4 kiểu Xạ thủ, Phi công, Bức tường, Tia chớp, cùng kiểu mặc định Cân bằng giữ đúng thông số G8R. (2) Siêu ném (I) thành **kỹ năng theo kiểu**, cùng phím và cùng thanh năng lượng: Ném chuẩn, Úp rổ bay, Khoá chặt, Bứt tốc. (3) **Đang nóng** từ lần ghi điểm liên tiếp thứ 3; mất khi ném trượt hoặc khi đối thủ ghi điểm; đối thủ chặn hoặc cướp được thì "dập lửa" và nhận năng lượng. (4) **Vật phẩm trên sân** (Cà phê sữa đá, Vở ghi chép, Sạc dự phòng): mỗi lúc tối đa 1, sinh theo `sim.rng`, nhặt bằng cách chạy qua, không thêm phím (PD-046 giữ); bật/tắt bằng `powerups_enabled` trong `match.tres`. (5) Âm thanh (tự tổng hợp bằng `tools/audio/make_bb_sfx.py`, phát qua bus SFX/Music sẵn có), slow-motion và chữ bình luận **chỉ ở phần nhìn**; sim chỉ thêm event `rim`, `board`, `bounce`, `perfect`, `buzzer`. `MatchSim` giữ tất định và giữ bề mặt dùng ở tầng mạng (PD-055 không đổi); kiểu, chuỗi, buff và vật phẩm nằm trong snapshot, kèm tăng phiên bản snapshot. Không dùng code, số liệu, hình, âm thanh, tên hay danh sách kỹ năng của game tham khảo; không dùng người thật hay logo đội. | PD-059 (bổ sung) | Accepted (chủ dự án duyệt ở Cổng S0, 2026-11-17) | G8S |
| PD-061 | Đối kháng G8T: lối chơi theo cơ chế của thể loại (chi tiết: BASKETBALL.md mục T). Bổ sung PD-059 và PD-046. (1) **Phím:** W, ↑, Space, L nhảy; **J là phím Hành động theo ngữ cảnh**: có bóng dưới đất là ném tại chỗ, có bóng trên không là ném, hoặc úp rổ nếu ở trong vùng úp rổ; không bóng dưới đất là cướp. K là phím cướp phụ. **S/↓ (`move_down`, không thêm phím vật lý)**: có bóng là giả ném (giữ), không bóng là thế thủ. Shift **hoặc chạm đúp hướng** để lướt. I là Siêu ném. (2) **Ném:** không còn thanh lực giữ J; độ chuẩn tính từ độ cao lúc thả (gần đỉnh nhảy là tốt nhất), khoảng cách (có vùng ngọt ngay sau vạch 3 điểm), tốc độ ngang và người kèm. Nhảy có bóng mà không ném thì tự ném khi tiếp đất. 2 hay 3 điểm tính theo chỗ bật nhảy. (3) **Úp rổ** chỉ khi bấm J trên không trong vùng úp rổ; có tỉ lệ hụt; không bị chặn sau khi bắt đầu. (4) **Chặn** có hiệu lực suốt cú nhảy không bóng, chỉ với bóng đi tới từ phía trước, có chống goaltending; bóng bị chặn rơi vào rổ mà người chặn tấn công thì tính 2 điểm (chặn ghi điểm). (5) **Cướp** trúng chắc chắn với đối thủ đứng dưới đất trong tầm phía trước; nạn nhân bị choáng, bóng văng ra; người cướp không bị khựng. (6) **Thế thủ:** bóng dội vào thân. (7) Luôn **nhìn về mục tiêu**; khựng ngắn khi tiếp đất. (8) **Tung bóng** ở giữa sân đầu trận và mỗi hiệp phụ; đội bị ghi điểm giao bóng ở cuối sân của mình. Học cơ chế của *Basketball Legends 2019* (MadPuffers), là repo re-host không có giấy phép, nên không dùng code, hằng số, art, âm thanh, tên hay chữ của game đó. `MatchSim` giữ tất định và bề mặt dùng ở tầng mạng (PD-055). | PD-059, PD-046 (bổ sung) | Accepted (chủ dự án duyệt plan G8T, 2026-11-17) | G8T |
| PD-062 | Đối kháng G8T-2, chỉnh sau lần chơi thử đầu tiên, bổ sung PD-061 (chi tiết: BASKETBALL.md T.9). (1) **Ném bằng thanh lực:** giữ J khi có bóng dưới đất thì bật nhảy nhỏ và con trỏ chạy; thả trong vùng xanh quanh tick ngọt; giữ tới `max_hold_ticks` thì tự ném. Vùng xanh hẹp lại khi bị kèm sát và khi xa rổ (`easy_range`→`hard_range`, xuống còn `far_green_min`). Thay mô hình độ cao lúc thả của PD-061. (2) Nhảy W có bóng **không tự ném** khi tiếp đất. J trên không chỉ có tác dụng là úp rổ sát rổ. (3) **Cướp trúng người cầm bóng thì người cướp lấy luôn bóng**; nạn nhân choáng `steal_stun_ticks`. (4) **Bóng bị chặn bật lên rồi rơi về chỗ người chặn**; người bị chặn không chạm được bóng trong `block_lock_ticks`. (5) Bóng Đối kháng bán kính 9 (to gấp 1,5); hình vẽ phóng ×1,5 (`VersusFeel.ball_scale`). (6) **Bộ đệm phím** (`buffer_ticks`) cho người đang bận; tiếp đất 6 tick; cướp 16 tick, chạm ở tick 8. `MatchSim` giữ tất định; trường mới (`buffered`, `buffer_left`) nằm trong snapshot. | PD-061 (bổ sung) | Accepted (chủ dự án duyệt plan G8T-2, 2026-11-18) | G8T |
| PD-063 | Đối kháng G8T-3, bổ sung PD-062 (chi tiết: BASKETBALL.md T.10). (1) **Ném trên không:** đang nhảy W có bóng, ngoài vùng úp rổ, nhấn J thì vào `AIR_SHOT`. Thanh lực chạy theo cú nhảy (tick ngọt là đỉnh nhảy, `ShotModel.air_sweet`); vùng xanh hẹp theo khoảng cách và người kèm (× `air_green_scale`); vẫn lái được; nhả J để ném, chạm đất thì tự ném. Sát rổ J vẫn là úp rổ. (2) **Stamina cho lướt:** mỗi lần lướt tốn `dash_cost` (35/100); hồi `stamina_per_second` (70) sau `stamina_delay_ticks` (30) không lướt; thiếu stamina thì không lướt và phát event `tired`; hồi chiêu lướt 84 → 12 tick. Vạch stamina hiện dưới thẻ tên. `MatchSim` giữ tất định; `stamina` và `stamina_idle` nằm trong snapshot. | PD-062 (bổ sung) | Accepted (chủ dự án duyệt plan G8T-3, 2026-11-18) | G8T |
| PD-064 | Đối kháng G8T-4: hệ khắc chế (chi tiết: BASKETBALL.md T.11), bổ sung PD-061..063. (1) **Chặn úp rổ:** người nhảy có tay chạm bóng trong `dunk_block_ticks` (8) tick cuối của cú lướt úp rổ thì đập bóng văng ra sân (`dunk_swat_distance`); luật chống goaltending không áp dụng cho trường hợp này; siêu úp không chặn được. (2) **Cướp trên không:** nhảy không bóng rồi nhấn J/K, mỗi cú nhảy một lần; lấy bóng của đối thủ đang ở trên không trong `air_steal_reach`. (3) **Cướp hụt bị hớ** `whiff_stun_ticks`. (4) **Lướt có bóng đâm vào thế thủ** thì ngã `charge_stun_ticks`, mất bóng cho người thế thủ; lướt không bóng thì dừng. (5) **Bắt bài giả ném:** nhảy khi đối thủ đang giả ném trong `bait_range` thì tiếp đất khựng thêm `bait_land_ticks`; người giả ném được năng lượng. (6) **W rồi I** khi đầy năng lượng: sát rổ là siêu úp (không chặn được, không hụt), xa rổ là siêu ném ngay từ trên không. Siêu ném dưới đất lấy đà trên sàn và có thể bị cướp. (7) Thưởng năng lượng: chặn úp rổ 30, cướp trên không 25, đâm đổ 20, bắt bài 10. Trường mới trong snapshot: `baited`, `dunk_super`. | PD-061..063 (bổ sung) | Accepted (chủ dự án duyệt plan G8T-4, 2026-11-18) | G8T |
| PD-065 | Đối kháng G8T-5: **Học chơi**, phần hướng dẫn tương tác (chi tiết: BASKETBALL.md T.12). (1) **3 chương, 12 bài** là `TutorialLesson` Resource (`data/minigames/basketball/tutorial_course.tres`, id `l_*`). Mỗi bài dạy một động tác, có một câu hướng dẫn, phím, mẹo và lời khen. (2) Mỗi bài: **XEM MẪU** (máy điều khiển cầu thủ của người chơi bằng `TutorBot` ngay trên `MatchSim`, không dùng file video, nên luôn khớp luật hiện tại; Enter để bỏ qua), rồi **ĐẾN LƯỢT BẠN** trong tình huống dàn sẵn. `TutorialRules` (thuần, không có node) chấm bằng event của sim và trạng thái sau mỗi bước: đạt mục tiêu thì có dấu tích, lời khen và tự sang bài; trượt thì Thử lại! và dàn lại; sau 3 lần trượt thì hiện mẹo. (3) `MatchSim.stage_drill()` là hàm **chỉ thêm, chỉ dùng offline** để dàn tình huống (bóng sống ngay, không tung bóng, đồng hồ không hết); bề mặt dùng ở tầng mạng không đổi (PD-055). Không thêm event mới cho sim: lướt và ném trên không được nhận ra từ trạng thái. (4) Vào từ thẻ **Học chơi** ở Kiểu đấu và nút ở Cách chơi; lần đầu vào Kiểu đấu thì hỏi một lần. Câu hỏi đã hỏi và các chương đã xong lưu trong `LocalSettings` mục `basketball` (cài đặt riêng của máy, PD-048). (5) Esc mở tạm dừng của bài: Tiếp tục, Xem mẫu lại, Bỏ qua bài, Chọn chương, Thoát. Không thêm phím vật lý (PD-046), không thêm autoload, không vẽ art mới; chưa có frame Figma. | PD-059, PD-061..064, PD-048 (bổ sung) | Accepted (chủ dự án duyệt plan G8T-5, 2026-11-18) | G8T |
| PD-066 | Minigame **UIT Head Football** trên campus theo khuôn PD-045. Module `game/scripts/minigames/head_football/`: lõi `FootballMatch`/`FootballPlayer` là RefCounted chạy 60 Hz headless; `ai/` có `FootballAI` và `FootballAIParams`; `view/` chứa các màn. `GameShell` tạo mediator `FootballWiring`, mở từ `MinigameEntry` ở tâm sân bóng đá (`game_id=&"football"`, `court_id=&"loc_football_pitch"`). Wiring giữ mode `MINIGAME` (PD-044) và thay từng màn trong `MinigameHost`: Kiểu đấu → Độ khó → Cách chơi → trận → kết quả, cùng Học chơi (chọn chương → bài). **Khung UI đối kháng dùng chung (vòng 6, 2026-11-20):** các màn bóng đá là scene kế thừa của màn bóng rổ (`football_{mode_menu,difficulty,how_to,result,tutorial_menu}.tscn` ⟵ `versus_*`), chỉ ghi đè chữ, phím và nền (`FootballPitchView.standalone`); pause dùng thẳng `versus_pause.tscn`. Phần HUD chung (lời hô, banner, 3-2-1, nháy điểm, mặt cầu thủ, chip đội) tách thành `VersusHudBase`, `VersusHud` và `FootballHud` cùng kế thừa. `VersusResult` có `stat_keys` (mặc định bộ bóng rổ) và trường hợp Hòa; `VersusTutorialMenu` nhận `course`. Học chơi dùng `TutorialCourse`/`TutorialLesson` chung, luật riêng `FootballTutorialRules`. Âm thanh dùng `VersusAudio` với `football_sounds.tres` (wav bóng rổ). Lõi nhận **mặt nạ nút theo ghế** (`FootballPlayer.Action`), tương đương `Intent` của bóng rổ. Ghế 0 là phím `hf_p1_*` của người chơi; ghế 1 là `FootballAI`: nhìn bóng trễ `reaction_ticks`, nghĩ lại mỗi `think_ticks`, RNG có seed, ba mức trong `data/minigames/head_football/ai_{easy,normal,hard}.tres`. Luật B (Hybrid) cùng phản hồi và một Siêu sút của C. Trận 60 giây mở bằng 3-2-1, bằng điểm thì hòa, đấu máy không tính Elo. `hf_p1_super` chuyển từ G sang I (phím Siêu ném): không thêm phím vật lý (PD-046), không thêm autoload. Art mới duy nhất là khung thành `fb_goal_v01` (vòng 7, chủ dự án yêu cầu), vẽ bằng script và chờ duyệt. **Vòng 7 (2026-11-21):** `FootballPitchView` nội suy cầu thủ và bóng giữa hai tick ngay trong view, không bật `physics_interpolation` cho cả project. Hit-stop chỉ dùng cho bàn, cứu thua và Siêu sút. Khung thành tách lớp sau và lớp trước quanh bóng. Cân bằng "sút là chính" nằm trong `FootballParams` và `FootballAIParams.volley_preference`. Scene thử A/B/C (`prototype.tscn`) giữ nguyên cho playtest. | Mediator, Strategy (nguồn input theo ghế), Template Method nhẹ (`VersusHudBase`) | Proposed (theo plan Head Football vòng 3, 2026-11-19; chờ chủ dự án ghi Accepted) | Head Football ([HEAD_FOOTBALL_PLAYTEST.md](HEAD_FOOTBALL_PLAYTEST.md)) |
| PD-067 | Minigame **Lớp học** ở phòng CLC Tòa C (chi tiết: [CLASSROOM.md](CLASSROOM.md)). (1) **Phiên do server chạy:** `ServerClassroom` (RefCounted, tạo trong `NetServer.start()`, chạy theo `physics_frame`) giữ một `ClassSession` cho mỗi phòng mạng. `ClassSession` là RefCounted không có node, gửi qua Callable `send` như `ServerMatch`; máy trạng thái enum `LOBBY` (60 giây từ người ngồi đầu tiên) → mỗi câu `READ` 3 s → `ANSWER` → `REVEAL` 2 s → `BOARD` 2 s, 3 hiệp × 5 câu → `PODIUM` → `ENDED`. Server giữ đồng hồ, thứ tự câu, thứ tự giơ tay (theo thời điểm server nhận), chấm điểm, loại người ở hiệp 3, câu vàng và điểm danh (RNG có seed), NPC bạn học (lấp cho đủ 12). (2) **Lõi thuần** trong `scripts/minigames/classroom/core/`: `ClassRules` (bảng điểm), `QuestionBank`, `ClassSchedule` (thứ → môn, giờ Việt Nam), `ClassBot` (4 tính cách). (3) **RPC:** node `Classroom` (`NetClassroom`) là con của `net_room.tscn`, theo mẫu `NetMatch`. Client gửi `sit`, `answer(i)`, `raise_hand`, `guess(bool)`, `present`; server gửi `deliver(kind, JSON)` với `state`, `question`, `reveal`, `board`, `podium`, `result`. (4) **Hiệp 3:** server đọc vị trí người chơi trong level dùng chung (PD-050) đúng tick khóa và so với ô thảm trong `classroom_places.tres`; không có RPC chạy riêng. (5) **Chế độ:** đang ngồi là `MINIGAME` (PD-044), với action `cl_answer_1..4`, `cl_raise_hand`, `cl_present` trong `InputMap`; hiệp 3 tạm về `EXPLORE` để đi lại, HUD vẫn hiện. (6) **Câu hỏi:** JSON `data/minigames/classroom/questions/<môn>.json`, `format: 1`; mỗi câu có `id` (`q_<môn>_NNN`), `text`, `choices` (4), `answer`, `kind` (`text` / `clip` / `rebus`), `clip` hoặc `rebus` nếu có, `note`. Kiểm bằng `tools/check_questions.py --check` trong `assets.yml` và bằng loader kiểm chặt như `PianoChart`. Lịch môn và thoại thầy là `.tres`. (7) **Điểm:** server tính, nên thêm đường ghi `ServerScores.record_server_round()` không qua bản tóm tắt của client; `ClassroomScoreGame` vào registry (PD-056), variant là mã môn. "Tuần này" = tổng điểm tuần của môn (truy vấn SUM mới), hạng 1 là thủ khoa; "Mọi lúc" = điểm cao nhất một buổi (truy vấn MAX có sẵn). Sổ điểm (buổi đạt khi đúng ≥ 50%, 5 buổi đạt là qua môn) tính từ cột `accuracy` của `scores`, không cần schema 5. NPC không được ghi điểm. (8) **Phòng:** `toa_c_classroom.tscn` (16×22 ô, 2 cửa) là level dùng chung; thêm `LevelExit` ở cửa Tòa C trên campus (vị trí tạm). (9) **Màn chiếu (C8):** `ProjectorClip` là lõi thuần (loại, seed, tham số → các bước vẽ và đáp án); `ProjectorView` dùng `SubViewport`, một `ViewportTexture` hiện ở prop màn chiếu và khung HUD; không dùng file video (giữ PD-065). Không có autoload, plugin hay schema mới. | State (enum trong `ClassSession`), Strategy (`ScoreGame`, có sẵn) | Accepted (chủ dự án duyệt trong chat, 2026-11-23) | Lớp học C1–C9 ([CLASSROOM.md](CLASSROOM.md) mục 14) |
| PD-068 | Giao diện cảm ứng (Web mobile trước, APK/iOS sau; chi tiết: [ANDROID_UI_PLAN.md](ANDROID_UI_PLAN.md)). Không thêm autoload, không tra `/root`, không đổi lõi mô phỏng (`Player`, `MatchSim`, `FootballMatch`, `PianoJudge`). (1) **Widget dùng chung** (`scripts/ui/touch/`): `VirtualStick` và `TouchActionButton` là `Control` tự vẽ theo `UI_STYLE.md`, tự đọc `InputEventScreenTouch`/`InputEventScreenDrag` theo `event.index` (kèm chuột để test trên PC) và bơm vào `InputMap` qua `Input.parse_input_event(InputEventAction)` (cả nhấn/nhả và `strength` cho cần gạt). Ẩn widget, đổi mode hay `_exit_tree()` gọi `release_all()`. (2) **`TouchSettings`**: đọc `LocalSettings` (`settings/touch_mode`: `auto` / `on` / `off`, mặc định `auto`); `auto` bật khi `OS.has_feature("web_android" / "web_ios" / "mobile")` hoặc khi nhận lần chạm màn hình đầu tiên (không dùng `is_touchscreen_available()` vì laptop cảm ứng). (3) **HUD theo ngữ cảnh**: `CampusTouchHud` trong `game.tscn` (hiện khi `EXPLORE` và không gõ chat), `VersusTouchHud`, `FootballTouchHud`, `PianoTouchHud`; đồng thời sửa `SignView`/`CampusPixelMap` nhận `_unhandled_input`, chạm `DialogueBox` để qua câu, và nút Chat/Đóng. | Adapter (`InputEventAction`), Observer (Godot signals) | Accepted (chủ dự án duyệt trong chat, 2026-11-24) | Web mobile / Android / iOS ([ANDROID_UI_PLAN.md](ANDROID_UI_PLAN.md)) |
| PD-069 | The game scales by whole numbers when the window holds at least twice the 640x360 base, and by a fraction below that (`PixelScale`, applied every frame by the title screen and the shell; `viewport` stretch mode sends no resize signal). Fullscreen is offered on the title screen. Rejected after an A/B on a 1366x650 window: integer only (the game is 26 % of a browser page on a 768p laptop), integer with `expand` (still 1x), always fractional (uneven pixels at sizes that are sharp today), `canvas_items` (seams between panel layers), 2x then a smooth downscale (soft text). | — (Window.content_scale_stretch) | Accepted (owner, 2026-11-24) | [ARCHITECTURE.md](ARCHITECTURE.md) "Audit Sprint 2" |
| PD-070 | **Daily challenges** (audit Sprint 4). (1) Three challenges a day, the same for every player, drawn from a pool of `DailyChallenge` resources (`data/daily/daily_challenges.tres`, IDs `daily_*`) by the day's number in Vietnam time (`DailyRules.pick`: three different games). (2) **No new state:** a challenge is judged from the rounds `ServerScores` saved for the player that day (`AccountStore.rounds_between`): the count of rounds, the score, the accuracy or one detail, as the best round or the day's total. No table, no schema change, nothing in `progress_json`. (3) `ServerDaily` (RefCounted, made in `NetServer.start()`) sends the list on entering a room and after each saved round (`NetLobby.send_daily`, client signal `daily_received`). (4) **Reward:** a player who finished the three today or yesterday holds the title "Chăm chỉ": `RemotePlayer.title` (replicated on change) shows it over the name tag for the room; the local player shows its own. (5) So that the two matches against the computer can count, and for balancing, they are saved through the existing round protocol as `NpcMatchScoreGame` (`versus_npc`, `football_npc`; variant = level); no leaderboard shows them. (6) Client: `DailyWiring` gives the list to `QuestHud`, which shows it once no quest is left. No autoload, plugin or schema change. | — (derived data; `ScoreGame` Strategy of PD-056 reused) | Accepted (owner chose daily challenges and the name-tag title in chat, 2026-11-24) | [ARCHITECTURE.md](ARCHITECTURE.md) "Audit Sprint 4"; [GDD.md](GDD.md) §2d |
| PD-071 | **Boot splash** (Opening Experience). The main scene is `scenes/boot/splash.tscn` (`BootSplash`): on the Web a "Nhấn để bắt đầu" gate (the browser plays no sound before a press) once the page's loading screen has settled, then an intro driven by an `AnimationPlayer` whose two animations (`full`, `short`) are built from a read-only `BootSplashConfig` resource (`data/boot/boot_splash.tres`: streams, cue times, block steps, levels). (1) The splash **hosts the unchanged title screen as a child** (`TitleHost`) instead of changing the scene to it, so the music it owns plays on over the title with no autoload (PD-018 stays: no autoload); it lowers the music on the title's `start_requested` and is freed when the title changes the scene to the shell. (2) One static flag, `BootSplash.intro_played`, lets a return in the same run (`PauseMenu.TITLE_SCENE` now points at the splash) skip the gate and the intro; a per-device flag in `LocalSettings` (`boot/intro_seen`) picks the short intro. (3) Before the first frame it loads the title and the shell with plain `load()` (a threaded load of the shell failed to resolve script classes) and opens one throwaway `WebSocketPeer` connection to the server to warm the route; `NetClient` and the real connection are unchanged. The title screen, `web/shell.html` and `NetClient` are not edited. **Amended 2026-11-25 (owner):** the Web loading page is the first half of the splash (same light ground, same logo at the same place, resolving from blocks with the download; the photo loading screen is removed), the press prompt stands under the logo, there is one intro (`intro`, and `intro_web` without the logo's blocks) and the voice plays on every start: the `short` animation and the `boot/intro_seen` flag are gone. | Composition (host scene); Resource as data | Accepted (the owner approved the plan in chat, 2026-11-25) | Owner's request for an opening with a logo, a voice and music |
| PD-072 | **Hybrid high-DPI fonts** (owner's branch `fix_font_building_opacity`, commit `43dda3e`, merged 2026-11-25; the commit calls it PD-071, a number the boot splash already had). (1) The window stretch mode is `canvas_items` instead of `viewport` (`project.godot`, `PixelScale`): the 640x360 base and the scale rule of PD-069 stay (whole numbers from 2x up, a fraction below), but the canvas is drawn at the window's own resolution, so dynamic fonts rasterise sharply instead of being scaled up from 640x360. Pixel art keeps nearest filtering and is the same at whole-number scales. (2) Body and UI text is **Be Vietnam Pro** (Medium and Bold TTF, OFL, `ui_font_be_vietnam_pro`; no system fallback), theme default 10 px logical with a 16 px `OnlineSubheading`; display text (`UiTitleLabel`, `OnlineLogo`, `OnlineHeading`) stays **Uiters Pixel**, rebuilt as v2 by `make_font.py`. One theme, no per-scene font overrides beyond what the theme gives. Changes G2f's "Uiters Pixel everywhere" (GDD §6a). | — (engine setting; theme) | Accepted (the owner made the change and asked for its integration, 2026-11-25) | Owner: text was hard to read at 16 px bitmap |
| PD-073 | **Building occlusion cutout and player silhouette** (same branch; the commit calls it PD-072). `BuildingOcclusionController` (a node in the hand-owned level `main.tscn`, wired by exported paths, no autoload and no group lookup) gives each campus building one shared `ShaderMaterial` at runtime on its `Upper*`/`Porch` sprites, without touching the generated `CampusPixelArt.tscn` or the Y-sort of PD-024…030, and opens a smooth radial cutout (`building_occlusion.gdshader`) only when an opaque pixel of a sprite in front of the player really covers the player's body; canopies (`CanopyFade`) join the same signal. `PlayerSilhouette` (child of `player.tscn`, given the `Paperdoll` by export) draws a rimmed silhouette above the occluder while that holds, and costs nothing while hidden. Rendering only: no simulation state lives in it. Verified by `building_occlusion_test`. **Amended 2026-11-28 (owner):** the cutout is a small pixel window (30 x 38 px radii, clear inside, a 4x4 ordered-dither rim, opening by growing) instead of a soft, tinted radial fade; no pixel is blended. | Composition (component nodes); Observer (`occluded_changed`) | Accepted (the owner made the change and asked for its integration, 2026-11-25) | Known issue "a player against a wall in a recess can lose the top of the head behind the wall" |
| PD-074 | **UIT Badminton** (owner's request, 2026-11-25), a 1v1 side-view badminton minigame against the computer, in two parts. **(a) Module, core, computer player and playtest scene.** A module on the pattern of PD-045 under `game/scripts/minigames/badminton/`: `core/` holds `BadmintonMatch`, `BadmintonPlayer`, `BadmintonFlight` and `BadmintonParams` (RefCounted and Resource, a fixed 60 Hz step, no physics bodies, no clock and no RNG); `ai/` holds `BadmintonAI` and `BadmintonAIParams` with three levels in `data/minigames/badminton/ai_{easy,normal,hard}.tres`; `view/` holds the court, the athlete and the standalone screen. The match takes **one button mask per seat** a tick (left, right, jump, swing), so a person, the computer and, later, a remote seat are the same to it; its state is plain typed fields (`copy_state_from`). One swing button: the shot follows from where the shuttle is around the chest at contact, holding toward the net makes it a drop, and the distance of the contact grades it (Perfect, Good, Early, Late). Arcade rules with lines: first to 7, win by 2, cap 10. `BadmintonFlight.tick()` is the only integrator (the match, the computer and the assists share it). The view reuses the side-view athlete sheets and backdrop (`VersusArt`, PD-059) and the sound classes (`VersusAudio`/`VersusSounds`, PD-060) with the basketball sounds; racket, shuttle, net and court were placeholders drawn in code; on 2026-11-26, at the owner's request, draft art drawn by the project's own scripts replaced them (`BadmintonArt`, `game/art_source/bd_side_v01/`: no image model, no paid API), and the net (mesh below the tape, open under it) and the serve (struck standing still, must reach the far service line) follow real badminton. Four InputMap actions `bd_left`, `bd_right`, `bd_jump`, `bd_swing` on keys the game already has (PD-046). The scene `scenes/minigames/badminton/prototype.tscn` runs by itself (feature tag `badminton_playtest`); stars and the longest rally go to `LocalSettings`. Nothing in the shell, the campus level or the server changes. The mechanics are re-implemented from the public clone b-z/StickFigureBadminton, which has no licence: no code or asset of it is used. **(b) Campus flow (built 2026-11-27).** A `BadmintonWiring` mediator, the menus inherited from the shared versus frame (`badminton_{mode_menu,difficulty,how_to,result}.tscn`), `BadmintonVersusScreen` for the match, a `MinigameEntry` at each of the two court areas the owner named (`court_or_plaza_4a61f474`, `court_or_plaza_1355dcb5`; three display-only courts painted in each, not surveyed), and rounds saved by the server as `badminton_npc` (`BadmintonScoreGame`: at a court, at least 15 s, a finished score). **Rules added the same day at the owner's request:** stamina (a swing, a swing through the air, a smash in the air and a slide spend it; out of breath a player strikes weakly), a slide on the dash key (`bd_dash`, Shift, a key the game already had) as the only way to save a low shuttle out of reach, replacing the automatic lunge, so that pressing the swing key blindly loses. | Mediator (later, part b); Strategy (the source of a seat's buttons); Resource as data | (a) Accepted (the owner approved the plan in chat, 2026-11-25). (b) Accepted (the owner asked for the campus courts and approved the plan in chat, 2026-11-27); it uses the shared versus frame as head football does, while PD-066 itself stays Proposed | Owner's request for a badminton minigame ([BADMINTON.md](BADMINTON.md)) |
| PD-075 | **ĐRL ledger** (G12a, [PROGRESSION.md](PROGRESSION.md) §2.1, §2.2, §2.10). Điểm rèn luyện is an append-only ledger on the server: table `drl_events(id, player_id, source, ref, amount, day, created_at)` with `UNIQUE(player_id, source, ref)` and an index on `(player_id, day)` (schema 5; `players.drl_total` is a cache that can be rebuilt from it; `players.last_login` and `players.mssv` join it). The server is the only writer; the client only shows what it is sent. `DrlRules` (RefCounted, static, no node) holds the points per source, the day caps (minigames 20, classroom 2 sessions; Vietnam days from `DailyRules`), the +20% with a friend (rounded up) and the year from the total (200 per year, graduation at 800). `ServerDrl` (RefCounted, made in `NetServer.start()` like `ServerDaily`) adds an event only while the player is in a room, applies the caps, relies on the unique key against double counting, and sends `{drl, year, next_milestone, today_drl, today_cap, week_checkins}` (`NetLobby.send_drl`). The sources report through signals (`ServerScores.round_recorded`, `ServerProgress.progress_event`, the classroom result, the end of an online match) and the classroom result gains the list of real classmates. ĐRL only grows. | — (append-only log; static rules like `DailyRules`) | Accepted (the owner approved the G12 plan in chat, 2026-11-28) | Owner's progression design (PROGRESSION.md) |
| PD-076 | **Outfit slots and milestones as data** (G12b, G12d). (1) `AvatarCatalog` gains the kinds `bag`, `held` and `card`; the Mũ slot keeps its G5b kind ID `accessory` (so every saved `avatar_json` reads unchanged; amended while building G12d, 2026-11-28), `accessory`, `bag`, `held` and `card` may be empty (an empty card is the student card), and an `AvatarOption` can be `full_body` (the bachelor's gown hides the bottom layer). The paperdoll draws body → bottom → top → card (lanyard) → bag → held → hair → accessory. (2) The chosen title is `avatar_json.title`: `auto` or an owned title item; `TitleRules` (static) picks `auto` as Thủ khoa > Chăm chỉ > the highest ĐRL title. (3) ĐRL milestones are a read-only Resource (`DrlMilestoneList`, `data/progression/drl_milestones.tres`: ĐRL → item IDs), so the table can be tuned without code; the server grants the items through `ServerProgress.grant` when the total passes a milestone (on entering a room and after each event), never twice. Title items are `ItemDefinition`s with a `title_text`. (4) The year shows as a 7x7 badge before the name: `RemotePlayer.year` is replicated like `title`. | Resource as data; Strategy-free static rules | Accepted (the owner approved the G12 plan in chat, 2026-11-28) | PROGRESSION.md §2.3–2.5, §2.9 |
| PD-077 | **Seasonal events as data** (G12e). A `SeasonalEvent` Resource (id, name, first and last day in Vietnam time, decorations by level, an event challenge, a limited item, a ĐRL multiplier for named minigames) in `SeasonalEventList` (`data/events/events.tres`); `SeasonRules.active(list, now)` is static. The server decides which event runs and sends its ID with the daily state; during it the event challenge replaces the third daily challenge, finishing it grants the limited item for good, and the multiplier is applied before the day cap. Decorations are hand-owned `SeasonalDecor` nodes in the level scenes, shown when the event ID matches. No code per event; `--event-now=<id>` (ignored in a release export) tests one out of season. First event: Christmas, 15–31 Dec 2026. | Resource as data | Accepted (the owner approved the G12 plan in chat, 2026-11-28) | PROGRESSION.md §2.7 |
| PD-078 | **Padded 24×32 `Paperdoll` v3, separate `glasses` slot & Wardrobe hair editing** (Character & Item Overhaul, branch `dev`). (1) Character layer sheets move to `char_paperdoll_v03` (`288×128 px` = `12 columns × 4 rows` of `24×32 px`, `CELL_OFFSET = Vector2(-12, -24)`), keeping `HEAD_TOP = 24.0` and the `13×14` physics hitbox unchanged while giving arm swing, backpacks, held props, `raise_hand` (col 10) and `item_overhead` (col 11) room without clipping; single campus walk speed `120 px/s` stays (6-frame walk cycle cols `3..8`, natural `blink` col `2`). (2) `Paperdoll.LAYER_Z` applies per-direction relative `z_index` so backpacks render over hair from behind and right-hand props tuck behind the torso when facing left; `PlayerSilhouette` reads `Paperdoll.CELL_OFFSET` and includes `glasses`. (3) `AvatarCatalog` adds optional kind `glasses` (`glasses_square`, `glasses_round`) and `npc_only` role options (`guard_uniform`, `guard_cap`, `lecturer_vest`, `lecturer_silver`), backward-compatible with existing `avatar_json` rows in SQLite. (4) `WardrobeScreen` unlocks editing `hair_style` and `hair_colour` alongside `glasses`. | Composition (layered `Sprite2D` + Z-table); Resource as data | Accepted (owner approved Option B, `24×32` cell, `glasses` + Wardrobe hair editing, and no campus sprint in chat, 2026-11-28) | Character & Item Overhaul |
| PD-079 | **Shared `ItemCatalog` & data-driven `24×24` icons** (`data/items/item_catalog.tres`, `ItemCatalog`). Both client `GameplayRoot` (`game.tscn`) and authoritative `NetServer` (`server_main.tscn`) read the canonical 26-item list from one `ItemCatalog` Resource instead of duplicating exported arrays; all 26 `ItemDefinition`s and player `AvatarOption`s carry dedicated `24×24` pixel-art icons (`ui_g12_wardrobe_icons_v02`), eliminating `cut_icon()` auto-crops and hardcoded icon path strings in `WardrobeScreen`. | Resource as data (single source of truth) | Accepted (owner approved overhaul plan in chat, 2026-11-28) | Character & Item Overhaul |
| PD-080 | **NPC role unified `Paperdoll`, `48×48` dialogue portraits & Minigame headgear bridge**. (1) `npc_gate_guard`, `npc_guide_an` and `npc_lecturer_bien` render as `24×32` `Paperdoll`s with role-specific silhouettes and `portraits: Dictionary[StringName, Texture2D]` (`48×48` native bust-up frames for `default`, `happy`, `thinking`), wired from `GameplayRoot` into `DialogueBox.set_portrait()`. (2) Classroom Round 2 drives `Paperdoll.raising_hand` on both `ClassroomCrowd` bots and `PlayerProxy`. (3) `VersusArt.headgear_entries()` overlays synced side-view chibi `glasses` and `accessory` sprites (`40×36`) onto the existing `head` anchor across Basketball Versus (`AthleteView`), Badminton (`BadmintonAthlete`), and Head Football (`FootballAthlete`). | Mediator (`GameplayRoot`); Resource as data | Accepted (owner approved visual candidates after `v03c` glasses upgrade in chat, 2026-11-28) | Character & Item Overhaul |

## Review outcome: 2026-11-05

The owner reviewed the proposal and asked to continue, so every `Proposed` row above became `Accepted`.
`Deferred` rows still wait for their triggers. Where the owner gave no specific answer, the
recommended defaults below were applied. Each is reversible with a new superseding row.

1. **Main-scene composition (PD-017):** gameplay nodes are added to the inherited `main.tscn`.
   *Superseded 2026-11-06 by PD-018.*
2. **Location anchors:** new `loc_*` IDs (`loc_gate_a_arrival`, `loc_toa_a_front`) with
   `placement_verified = false`, recorded as provisional in `CAMPUS_REFERENCE.md`.
3. **Legacy stack:** kept, with its CI suites. *Superseded 2026-11-05:* the owner approved removing it in the repository cleanup (recoverable from `7087b09`).
4. **Indentation:** tabs for new files. Existing space-indented files are not reformatted.
5. **`FenceRow2` (legacy entrance):** restored to y = 32 (a CI fix); the legacy entrance was later removed. The x = 321 set in `4281c51` is kept.

## MVP campus tour review: 2026-11-05, decided 2026-11-06

Source: [MVP_CAMPUS_TOUR.md](archive/MVP_CAMPUS_TOUR.md) (§ numbers below refer to it).

### Owner decisions (2026-11-06)
1. **PD-018:** option A. PD-018…022 are `Accepted`. PD-023 is `Proposed`.
2. **Snapshot API:** `to_snapshot()` / `restore()`. `JournalSystem` has no save functions of its
   own; its state lives in `GameState` (PD-021). `MVP_CAMPUS_TOUR.md` §8.3 updated to match.
3. **Save file:** `user://save_slot_1.json`, with `schema_version` inside the file.
4. **Map:** `InputMap` action `toggle_map` (M). In the MVP the map does not open inside buildings.
   Replacing the physical keycode in `game/scripts/campus/campus_pixel_map.gd:63` is an open
   item; no code change yet.
5. **Load:** resume in the saved scene at the saved position. "A new day starts outside the gate"
   applies only when the day changes.

### Where the MVP touches existing decisions

| PD | MVP section | Effect |
|---|---|---|
| PD-002 (`GameplayRoot` mediator) | §2 #14, §8.1, §8.2 | Consistent: every new system is created and wired by `GameplayRoot`, which moves into the PD-018 shell. Risk: it is about 50 lines today; `TimeSystem`, `JournalSystem`, `SaveService`, the gate and level switching will push it past the 150-line limit. Split by feature (for example save wiring and level wiring as helper scripts it owns). The card check of `GateCheckpoint` (§5) is a rule: keep it out of `GameplayRoot` and out of UI; the gate component reads injected state and emits a typed signal. |
| PD-008 (Memento; "state in `GameState`") | §8.2, §8.3 | Trigger met (save is MVP step 3). Settled by PD-019: `to_snapshot()`/`restore()`, journal state inside `GameState`, `schema_version` in the file. |
| PD-009 (at most one autoload) | §2 #14, §5 (`Outside_Gate` scene), §8.3, §8.5 (interiors) | Both triggers fired. Settled by PD-018: no autoload. |
| PD-011 (NPC spawner) | §7, §8.4 | Trigger met: 4 named roles + 3–5 passers-by = 7–9 NPCs (3 exist), above "about 5", and §8.4 adds per-period presence → PD-023 (Proposed). Per-period presence is visibility, not movement, so PD-010 is not triggered. |
| PD-017 (gameplay nodes in inherited `main.tscn`) | §5, §8.5 | Assumed one world scene. Superseded by PD-018; `AGENTS.md` updated. |

Other touch points:
- **PD-014:** M opens `CampusMap` through a physical keycode
  (`game/scripts/campus/campus_pixel_map.gd:63`). MVP step 5 moves it to the `toggle_map` action.
- **PD-007 (Command; Deferred):** the gate turns the admission letter into a card, quest steps
  change the period and the quest end unlocks the journal. While these are code, PD-007 stays
  deferred; if they are authored in quest/dialogue data (2 or more effect kinds), its trigger fires.
  Tracked in `PROJECT_STATUS.md` open items.
- **PD-003:** signs and hidden details are reached through the `CampusLocations` facade; every
  interior level needs its own `Locations` facade.

### PD-018: keep state across scene changes without an autoload

**Problem.** `run/main_scene` is `scenes/main/main.tscn`, which inherits the generated
`CampusPixelArt.tscn` (4,763 nodes) and contains `GameplayRoot` (`main.tscn:76`). `GameplayRoot`
owns `GameState` (`gameplay_root.gd:14`). Any `change_scene_to_*` frees it, so `Outside_Gate`
and interior scenes would lose quest, flags and period. `AGENTS.md` and §2 #14 rule out an
autoload.

**Option A (accepted): persistent shell with swapped levels.**
```
Game (game.tscn, hand-owned, run/main_scene)
├─ Gameplay (GameplayRoot: owns GameState and all systems; never freed)
├─ LevelHost (Node: instances, caches and swaps level scenes)
│  └─ <active level>: main.tscn (campus) | outside_gate.tscn | interior_*.tscn
└─ HUD (CanvasLayer: QuestHud, InteractionPrompt, DialogueBox, later journal and start screen)
```
- Each level root has a hand-owned `LevelFacade` child (extends the PD-003 idea): `level_id`,
  the level's `Player` and `InteractionDetector`, its `CampusLocations`, and spawn markers by ID.
  Level definitions are read-only `Resource`s (`level_*` ID, `PackedScene`, facade path).
- Doors are `LevelExit` components (`target_level`, `target_spawn`) that emit a typed signal;
  `GameplayRoot` asks `LevelHost` to swap, then rebinds player, detector and locations.
- `LevelHost` keeps the campus level in memory (removed from the tree, not freed) while an
  interior is active, so leaving a building does not re-instance 4,763 nodes. Interiors are freed.
- `main.tscn` stays the campus level (still inherits the generated scene; keeps `World/Locations`
  and `World/NPCs`). `Gameplay` and the gameplay HUD children move to `game.tscn`. The generated
  `HUD/CampusMap` stays in the campus level; `toggle_map` does nothing in interiors.
- Cost: one medium refactor (new main scene; `main.tscn` loses the gameplay nodes;
  `scene_load_test.gd`, `gameplay_loop_test.gd` and `pause_flow_test.gd` retarget `game.tscn`), plus a new level-swap
  suite (same `GameState` instance after a swap, player at the target spawn, old level's signals
  disconnected). The implementing PR also updates `ARCHITECTURE.md`, `DESIGN_RATIONALE.md` and
  the `gameplay-feature`, `npc-development` and `godot-testing` skills, which still name `main.tscn`.

**Option B (rejected): `SceneTree.change_scene_to_packed` with a state hand-off.**
Each scene has its own `GameplayRoot` and gameplay HUD. Before changing scene the state is written
out, and the new scene's `GameplayRoot` reads it in `_ready`. Without an autoload the only carriers
are the save file (`SaveService`), a `static var`, or metadata on the root window.
- For: native Godot flow; `main.tscn` stays as it is for now.
- Against: a `static var` or root metadata is a hidden global that bypasses injection and the
  "no `/root` lookups" rule, so the save file is the only clean carrier. That turns every door
  into a disk write (IndexedDB on Web) and makes autosave timing implicit. Returning to the campus
  re-instances the 4,763-node scene every time (the top Web performance risk in
  `PROJECT_STATUS.md`). The gameplay layer is duplicated in every level scene.

**Why A.** One `GameState` in memory, no I/O on transitions, HUD and systems built once, the campus
level cached, and dependency injection unchanged. B is cheaper today but costs more with each
interior.

### PD-019 / PD-022: save game details

**Implemented in VS6 (2026-11-11).**
- `GameState.to_snapshot()` / `restore()`, schema version 1, level `campus`.
- `SaveService` handles I/O only: temp file then rename, `quarantine()` to `.bad.json`.
- `SaveWiring` (split from `GameplayRoot`) saves after a quest change, a gate pass and a new album photo, at most once
  per frame, and at once on "Về màn hình chính".
- Differences from the notes below:
  - There is no `LevelHost` yet (PD-018 not built), so loading means the title screen instances `main.tscn` with
    `save_path` and `resume_from_save` set.
  - An empty `save_path` (main.tscn run directly, test suites) saves nothing.
  - Test suites also redirect `SaveService.default_path()` to a throwaway file.
  - No period yet (PD-020 is Chapter 2).
- Snapshot: `GameState.to_snapshot() -> Dictionary` and `restore(snapshot: Dictionary) -> bool`,
  with plain JSON types only (`StringName` → `String`, `Vector2` → `[x, y]`, enums → names).
- Contents: `schema_version`, quest status and step, event counts (journal), flags and items
  (admission letter, student card), period, journal unlocked, `level_id`, player position.
- Load: `LevelHost` opens the saved `level_id` and places the player at the saved position.
- Migrations keyed by `schema_version`. A newer or unreadable file is not overwritten; the player
  is told and the game starts fresh.
- Web: `SaveService.is_persistent()` wraps `OS.is_userfs_persistent()`; when false the HUD shows a
  notice (§8.3). The start screen's "Tiếp tục" button lives in the PD-018 shell.
- Tests: round-trip suite (snapshot → JSON → restore equals the original), migration from an older
  version, corrupt-file handling, one autosave per trigger, load into a non-campus level.

### PD-020 / PD-021: data they need
- `QuestObjective` gets a `period` field (§4 table); `GameState` gets `period`.
- Location data gets `zone_id`, sign text and hidden-detail IDs (§8.4), on the existing
  `CampusLocation` resource (`game/scripts/data/campus_location.gd`); check that no builder writes
  these resources before adding fields.
- New event kinds for reading a sign and finding a hidden detail (names decided when implemented;
  reading a sign also counts as `visited`, §6).

### PD-023: NPC roster spawning (Proposed)

**Problem.** Three NPCs are hand-placed in `main.tscn` (`World/NPCs/GuideAn`, `StudentBinh`,
`StudentChi`). The MVP needs 7–9 across the campus, `Outside_Gate` and interiors (§7), and §8.4 makes
presence depend on the period. Hand-placing them per level and toggling visibility from
`GameplayRoot` would put a rule in the mediator (PD-002) and duplicate placement per level.

**Proposal.**
- Data: `NPCRoster` (`Resource`, one per level) with `NPCRosterEntry` items: `npc: NPCDefinition`,
  `anchor_id: StringName` (`loc_*`), `periods: Array[GameState.Period]` (empty = all periods).
  `NPCDefinition` gains the journal intro line (§6, §8.4).
- World: `NPCSpawner` (`Node2D`, hand-owned, under each level's `World/NPCs`, so Y-sort is kept)
  with `@export roster` and `@export locations: CampusLocations`. `spawn_for(period)` frees the
  previous spawns and instantiates `npc.tscn` for matching entries at their anchors. The level
  facade exposes it; `GameplayRoot` calls it on level entry and on `TimeSystem.period_changed`.
- Passers-by stay stationary in the MVP (no PD-010).
- Tests: roster validation (every `npc_*` and `loc_*` ID exists), spawn count per period, respawn
  on `period_changed`, spawned NPCs are interactable.

**Rejected alternative.** Keep hand-placed NPC nodes per level and toggle `visible`/`process_mode`
by period: no new type, but the period rule ends up in `GameplayRoot` or in every NPC, placement
data lives only in scene files, and hidden NPCs still occupy the interaction layer unless disabled
one by one.

**Open question.** Do passers-by need their own lines per period, or one line each for the MVP?

## Building art: 2026-11-08

### PD-024: Y-sort for a concave building (Accepted)

**Problem.** Every building sprite sorts by one pivot, its front-most footprint point
(`docs/campus/FULL_CAMPUS_PIXEL.md`, "Known limits"). Tòa B is a half ring of six stepped blocks around a plaza
(`game/art_source/uit_building_b_v01/HANDOFF.md`, "Việc còn mở"). With one pivot at the front of the convex
side, a player behind the east block, or in the plaza next to a back block, is drawn on the wrong side of
blocks whose ground line is far from that pivot.

**Decision.** The owner chose this option in chat on 2026-11-08.
- `codeart/building_b_v02.py` exports one atlas, `uit_building_b_v02.png`, plus a JSON with the regions:
  - `base`: every wall pixel whose 3D height is below 35 px, at the building pivot, `z_index = -1`;
  - `upper_b1`…`upper_b6`: the rest of each block, each at that block's front-most footprint point.
- `main.tscn` gets a hand-owned, Y-sorted `World/ToaB` holding:
  - one `Sprite2D` per region (`centered = false`, `region_enabled`, integer offsets);
  - the decals (apron, steps) at negative `z_index`.
- `World/BuildingArt/building_06` is hidden by an override. The generated scene and its builder are unchanged.
- Collision stays the generated footprint placeholder (same Phase 01 polygon).

**Rejected alternatives.**
- *One pivot* (as Tòa A): no new nodes, but the plaza and the east end sort wrongly.
- *A script that re-sorts the upper layer every frame from the player position*: precise, but it adds a new
  script type and per-frame work for one building.

**Open question.** In the 3/4 view the front blocks hide most of the plaza, so a player there is mostly
covered, even though the sort is correct. Whether to fade the upper layers around the player (an occlusion
fade) is a separate decision. Nothing is implemented for it.

### PD-025: Y-sort for a diagonal slab (Accepted)

**Problem.** Tòa E's long axis runs at 44° on screen, and two faces are visible: the long face towards the A–E
courtyard (with the entrance stair) and the short south-east face (`game/art_source/uit_building_e_v01/HANDOFF.md`,
"Việc còn mở"). With one pivot at the south corner, a player at the stair foot, about 100 px further up the screen,
sorts behind the whole building and disappears under it.

**Decision.** The owner chose this option in chat on 2026-11-08.
- `codeart/building_e_v02.py` exports one atlas, `uit_building_e_v02.png`, plus a JSON with the regions:
  - `base`: every wall pixel whose 3D height is below 33 px (the stone podium, the column feet), at the building pivot,
    `z_index = -2`, so the entrance-stair decal (`z_index = -1`) draws over the podium and the apron (`-3`) under both;
  - `upper_sNN`: 16 px strips across the long axis, each at the front-most point of the tower footprint inside the
    strip. A player standing in front of the long face sorts in front of the strips around them, and the error is at
    most one strip;
  - `upper_eNN`: the south-east face in 16 px rows across the slab, each at its front-most point, so a player beside
    that face sorts correctly too;
  - `upper_spiral` and `upper_col1`…`upper_col6`: the spiral stair and the round columns, each at its front-most
    point.
- `main.tscn` gets a hand-owned, Y-sorted `World/ToaE`:
  - one `Sprite2D` per region (`centered = false`, `region_enabled`, integer offsets);
  - the decals (apron, stair) at negative `z_index`.
- `World/BuildingArt/building_04` is hidden by an override. The generated scene and its builder are unchanged.
- Collision stays the generated footprint placeholder (Phase 01 polygon of `building_04`).

**Rejected alternatives.**
- *One pivot* (as Tòa A): the long face, including the main entrance, sorts wrongly.
- *A script that re-sorts the upper layer every frame*: precise, but it adds a new script type and per-frame work.

### PD-026: Y-sort for Tòa C (Accepted)

**Problem.** Tòa C runs at 44° on screen like Tòa E, but it is 907 px wide and lower (3 storeys): two long wings round
courtyards, an open lobby block with a stair tower in front, and a west block whose west end faces the camera
(`game/art_source/uit_building_c_v01/HANDOFF.md`). With the draft's single pivot at the west end, a player anywhere in
front of the north face sorts behind the whole building.

**Decision.** The owner chose PD-025's method for Tòa C in chat on 2026-11-08.
- `codeart/building_c_v02.py` exports one atlas, `uit_building_c_v02.png`, plus a JSON with the regions:
  - `base`: every wall pixel whose 3D height is below 35 px (the ground-floor storey, the lobby pillars and the inner
    lobby), at the building pivot, `z_index = -2`; the apron decal is at `-3`;
  - `upper_sNN`: 16 px strips across the long axis, each at the front-most ground point of the building's blocks (wings,
    lobby, west block, stair towers, as measured from the model) inside the strip;
  - `upper_wNN`: the west end of the west block in 16 px rows, each at its front-most point, so a player beside that end
    sorts correctly.
- `main.tscn` gets a hand-owned, Y-sorted `World/ToaC` (one `Sprite2D` per region, `centered = false`, `region_enabled`,
  integer offsets; the apron decal at `z_index = -3`; reused prop scenes).
- `World/BuildingArt/building_02` is hidden by an override. The generated scene and its builder are unchanged.
- Collision stays the generated footprint placeholder (Phase 01 polygon of `building_02`). Known limit: that polygon has
  a thin wall spike where the north wing meets the lobby (about 60 px out of the face), so the walkway along the wing
  does not lead straight to the lobby opening.
- The blue canopy walkway from the north face to Tòa E and the raised terrace between the two buildings are shared
  parts. They are not drawn here; they are a separate task.

**Rejected alternatives.**
- *Per-block sprites* (PD-024): a wing is 575 px long, so one sort point per block sorts a player in front of the middle
  of the north face wrongly.
- *One pivot*: the whole north face, including the lobby entrance, sorts wrongly.

### PD-027: Fading roofs the player walks under (Accepted)

**Problem.** The blue canopy between Tòa C and Tòa E (`game/art_source/uit_link_c_e_v01/HANDOFF.md`) is a roof the
player walks under. Y-sorting it like a building upper would draw it under a player standing at its far side, and
drawing it above the player hides them completely while they are under it.

**Decision.** The owner chose this option in chat on 2026-11-08 (Area2D + alpha tween, alpha 0.35, 0.2 s).
- The roof layer is a `Sprite2D` at `z_index = 1`: always above the player and every Y-sorted sprite.
- `CanopyFade` (`scripts/world/canopy_fade.gd`, `Area2D`): `collision_layer = 0`, `collision_mask` = the player
  layer, `@export var roof: CanvasItem`, `faded_alpha = 0.35`, `duration = 0.2`. Its shape is the roof's ground
  footprint. It counts bodies inside, tweens `roof.modulate:a` to `faded_alpha` on the first entry and back to 1 on the
  last exit, and emits `faded_changed(faded)`.
- The art leaves out every roof pixel that Tòa C or Tòa E hides from the camera (both are occluders in the z-buffer when
  the roof is drawn), so a roof above everything never covers a nearer building.
- Posts, beds and umbrellas stand on the ground as Y-sorted `StaticBody2D`s with small footprints; the terrace and its
  steps are a flat decal (`z_index = -4`) and block nothing.
- Tests: `tests/canopy_fade_test.gd` (unit) and `tests/c_e_link_test.gd` (on `main.tscn`).

**Rejected alternatives.**
- *Y-sorting the roof at one point*: wrong on one side of the walkway or the other.
- *A shader that dithers the roof around the player*: needs the player position every frame and a new shader for one
  roof.
- *Fading building uppers too* (PD-024's open question): not asked for; it stays open for buildings.

### PD-028: Y-sort for Tòa D (Accepted)

**Problem.** Tòa D (`game/art_source/uit_building_d_v01/HANDOFF.md`) is a 256 px long hall rotated 25° against Tòa C,
with a porch in front of its door. With the draft's single pivot, a player in front of the long face or under the porch
sorts wrongly.

**Decision.** The owner chose PD-025/PD-026's method for Tòa D in chat on 2026-11-08.
- `codeart/building_d_v02.py` exports `uit_building_d_v02.png` plus a JSON with the regions:
  - `base`: wall pixels below 12 px, at the building pivot, `z_index = -2` (the apron decal at `-3`);
  - `upper_porch`: the porch roof and its two posts, at the porch's front edge: a player under the porch draws in front
    of the door wall and behind the porch;
  - `upper_eNN`: the visible short end in 16 px rows, each at its front-most point;
  - `upper_sNN`: 16 px strips along the long axis, each at the front-most point of the walls in the strip.
- `main.tscn` gets a hand-owned, Y-sorted `World/ToaD` and `World/Locations/ToaDDoor`. `World/BuildingArt/building_01` is
  hidden by an override; the generated scenes (`CampusPixelArt.tscn`, `Campus2DPrototype.tscn`) still reference the
  draft PNG, so the draft is kept.
- Collision stays the generated footprint placeholder (Phase 01 polygon of `building_01`).

**Rejected alternatives.**
- *One pivot*: a player under the porch or in front of the long face sorts wrongly.
- *The porch inside the strips*: the strip holding the porch would sort at the porch's front edge and draw the door wall
  over a player standing under the porch.

### PD-029: Y-sort for Nhà ăn (Accepted)

**Problem.** Nhà ăn (`game/art_source/uit_canteen_v01/HANDOFF.md`) is 443 × 449 px on the ground and 91 px tall, with a
curved front of two drums and a V between them. With the draft's single pivot, a player beside a drum, on the paved ring
in front of it or behind the back block sorts wrongly. Strips along one long axis (PD-026, PD-028) do not fit a front
made of arcs.

**Decision.** The owner approved the proposal with the v01 review in chat on 2026-11-09.
- `codeart/building_canteen_v02.py` exports `uit_canteen_v02.png` plus a JSON with the regions:
  - `base`: the plinth, wall pixels below 12 px and the railing, at the building pivot, `z_index = -2` (the apron decal
    at `-3`);
  - `upper_cNN`: 16 px screen columns of the rest, each at the front-most ground point of the walls (offset by the 2 px
    fins) inside the column.
- The covered walkway uses PD-027 unchanged: `World/NhaAn/CanopyFade` with `Roof` at `z_index = 1`. Its arch legs, the
  easel and the two step cheeks are `StaticBody2D` props Y-sorted at their feet; the railing on the paved ring has thin
  collision bands and no sprite of its own (it is drawn in the base layer).
- `main.tscn` gets a hand-owned, Y-sorted `World/NhaAn` and `World/Locations/NhaAnDoor`; `World/BuildingArt/building_05`
  is hidden by an override and the draft PNG is kept.
- Collision stays the generated footprint placeholder (Phase 01 polygon of `building_05`).

**Rejected alternatives.**
- *Strips along one axis*: the two drums and the V face different ways; a strip would mix front and side walls.
- *One sprite per drum and block*: the V and the drums overlap on screen, so one block's sprite would cover a player
  standing in front of the other.

### PD-030: Y-sort for Café Vối (Accepted)

Note (2026-11-10): the owner renamed this building "Canteen" for display. Ids, node names, files and assets keep
`cafe_voi`, and this decision is unchanged.

**Problem.** Café Vối (`game/art_source/uit_cafe_voi_v01/HANDOFF.md`) is a 232 px long hall seen diagonally, with tables,
chairs and umbrellas on a 23 px front strip and a tarp over the north-east end. With the draft's single pivot, players
on the strip or under the umbrellas sort wrongly, and nothing shows the umbrellas over a player.

**Decision.** The owner approved the proposal with the v01 review in chat on 2026-11-09.
- `codeart/building_cafe_voi_v02.py` exports `uit_cafe_voi_v02.png` plus a JSON with the regions: `base` (walls below
  12 px, `z_index = -2`, the apron at -3) and `upper_cNN` (16 px screen columns, each at the front-most ground point of
  the walls in the column). The anchor is the walls, not the Phase 01 footprint, whose silhouette is the same here; it
  keeps a player on the front strip in front of the wall.
- The umbrellas and the tarp use PD-027 unchanged: one `CanopyFade` + `Roof` (`z_index = 1`) each.
- Outdoor props are `StaticBody2D`s with small footprints (tables 5 × 4, chairs 3 × 3, poles 2 × 2 in the café's axes);
  the brick planters' collision is 1.5 px shorter at each end, so the player's box passes the 19 px door gap; the pots
  against the wall have no collision.
- `main.tscn` gets a hand-owned, Y-sorted `World/CafeVoi` and `World/Locations/CafeVoiDoor`; `building_03` is hidden by
  an override and the draft PNG is kept. Collision stays the generated footprint (it ends at the front wall).

**Rejected alternatives.**
- *Columns anchored at the layout footprint*: equal here, but would break wherever a footprint includes a terrace.
- *One Y-sorted sprite per table group*: chairs on both sides of a table would sort as one.

### PD-031: Ground v02 as a generated polygon overlay (Accepted)

**Problem.** 58 % of the road edge length lies within 5° of 45° in the game frame, and the corner Wang tileset has only
axis-aligned transitions, so every diagonal edge is a 16 px staircase (audit F-03). Courts, plazas and parking were flat
Phase 02 fills in an off-palette colour (F-02). The tile generator has no diagonal tiles and caps a corner set at three
materials.

**Decision (owner, 2026-11-10).** `scenes/campus/CampusGroundV02.tscn` is a new generated scene, built by
`scripts/campus/campus_ground_v02_cli.gd` (`CampusGroundV02Builder`) from the same Phase 01 records and the same
`gate_demo_conversion.tres` as the pixel-art campus. Each lawn, paving, court and road record becomes a `Polygon2D` with a
repeating 64 px v02 texture; outlines are simplified (3 px, roads 5 px) so long edges are straight; every road gets a 2 px
kerb and a 12 px paved verge. `data/campus/ground_v02_surfaces.json` names the surface of each court or plaza record with
its basis. `main.tscn` instances the scene at z −49 and hides `Phase02/GroundLayer`.

**What does not change.** The v01 tile ground (`uit_campus_tileset_v01.tres`, `Ground` in the generated campus scenes) stays
underneath, untouched: tests and props keep reading its terrain bits. The overlay has no collision and no gameplay role.
The 3D-to-2D conversion is not extended; no new script type beyond one builder and its CLI, mirroring the existing builders.

**Verification.** `tests/campus_ground_v02_test.gd` (display only, z order, coverage, surface table, freshness) and the CI
step `campus_ground_v02_cli.gd -- --check`.

**Rejected alternatives.**
- *A v02 tileset with diagonal tiles*: not supported by the generator; four or more materials need N⁴ corner tiles.
- *Hand-drawn polygons per area*: 60 road records and 44 paving records; most roads would stay stepped.
- *Changing the builder of `CampusPixelArt.tscn`*: touches both generated scenes and every test that reads terrain bits.

## Chapter 1: 2026-11-11

Source: the Chapter 1 audit and plan (owner review in chat on 2026-11-11, answers to 12 questions). The owner accepted
PD-032…036 in that review. Implementation follows the vertical slices VS0–VS7: VS0 is these decisions and a test
baseline; PR 1.1 adds items and quest effects; PR 1.2 dialogue choices; PR 1.3 `ModeController` and the map lock; PR 1.4
photo mode and the album.

### PD-032: quest-step rewards as typed fields (Accepted)

**Problem.** Chapter 1 hands out a student card and unlocks the map when the player talks to An, and hands out the UIT
shirt on the return. These are 3 effect kinds authored per quest step, so the PD-007 trigger ("2 or more effect kinds
authored in data") has fired.

**Decision.** `QuestObjective` gains `give_items`, `take_items` and `set_flags` (`Array[StringName]`, empty by default).
`QuestTracker._advance` applies them in that order when the step completes, through the injected `InventorySystem`
(PD-034) and `GameState` flags. Existing `.tres` files keep their behaviour because every new field is empty.

**Rejected alternative.** PD-007's `Resource` effect commands (`GiveItemEffect.apply(state)`…): more types for 3 cases
that the fields cover. Revisit if effects need parameters beyond an ID or conditional execution.

### PD-033: ModeController (Accepted)

**Problem.** Chapter 1 adds a map lock, photo mode, a bag and an album next to dialogue and the sign view. Today each
overlay freezes the player itself (`GameplayRoot._set_exploring`, `SignView`, `CampusPixelMap` does not freeze at all),
and Esc is handled in three places. Two overlays opening or closing at once can release the player at the wrong time.

**Decision.** `scripts/gameplay/mode_controller.gd` (`RefCounted`, owned by `GameplayRoot`):
`enum Mode { EXPLORE, DIALOGUE, MAP, PHOTO, MENU }`, `request(mode) -> bool` (only from `EXPLORE`),
`release(mode)` (only the current mode), `current()`, signal `mode_changed(mode)`. Player controls and the detector are
on only in `EXPLORE`. In `PHOTO` the inspection camera's zoom input is off and the zoom is 1:1 (the owner keeps the
debug keys in release builds). Pause is unchanged: `get_tree().paused` over any mode.

Amended 2026-11-24 (owner, audit Sprint 0): the inspection zoom (wheel, + / −, F, 1) and the campus debug keys (P, N, L,
O, [ ]) see input only in `EXPLORE`, and not at all in a release export (`CampusDebugKeys.inspection_allowed`,
`LevelFacade.set_inspection_enabled`, called from `GameplayRoot._on_mode_changed`). Before this, the mouse wheel and
the keys of a minigame or a menu reached the campus under it: a wheel turn in Ném bóng left the campus zoomed out.

**Rejected alternative.** Each overlay locks the player itself (status quo): no new type, but the lock rule is copied
into five places.

### PD-034: minimal key-item bag (Accepted)

**Decision.**
- `ItemDefinition` (`scripts/data/item_definition.gd`, `data/items/item_*.tres`): `item_id`, `display_name`,
  `description`, `icon` (null shows text), `kind` (`DOCUMENT`, `KEY_ITEM`, `OUTFIT`).
- `GameState.items: Array[StringName]`, `GameState.equipped_outfit`, and `GameState.flags` for non-item flags
  (`map_unlocked`, `chapter_1_completed`…). `has_admission_letter` and `has_student_card` stay readable as before (derived
  from `items`), so `GateCheckpoint` and dialogue conditions do not change.
- `InventorySystem` (`RefCounted`): `give`, `take`, `equip(id) -> bool` (owned `OUTFIT` only); signals `item_added`,
  `item_removed`, `outfit_changed`.
- No grid, stacks, quantities, use or trade.

**PD-034 note (VS5, 2026-11-11).**
- `ItemDefinition.wearable` and `GameState.outfit` (one worn item; no taking it off yet).
- `InventorySystem.wear()` emits `outfit_changed`.
- Quest kind `EQUIP` listens for `QuestTracker.EQUIPPED`, which `ChapterWiring` records after a successful `wear()`.
- `GameState.play_seconds` counts unpaused play time for the chapter-end screen.

### PD-035: photo mode and curated album (Accepted)

**Decision.** `PhotoRules` (static, pure) accepts a shot when the player is within the landmark's `photo_radius` and
its `photo_subject` point is inside the central frame. A valid shot records `PHOTOGRAPHED(loc_*)` once per landmark.
`CampusLocation` gains album fields (`album_title`, `album_note`, `album_image`, `photo_subject`, `photo_radius`,
`fact_source_url`, `fact_verified`). The album image is an `AtlasTexture` region of existing art. A runtime screenshot may
flash on screen but is never written to disk (Web storage is IndexedDB). The album is the "Địa điểm" page of
`JournalScreen`, driven by `JournalSystem` (PD-021).

**Amendment (owner, 2026-11-11, PR 1.4).**
- No aiming: the viewfinder stays centred on the player, so `PhotoRules` checks only the distance to `photo_subject`
  (OK within `photo_radius`, a "come closer" hint within 3 radii).
- `CampusLocation` also gets `album_appearance`, for the appearance line below.
- The Tòa E art is split into strips, so the album image is an `AtlasTexture` of a sheet cropped from the in-game render
  of existing art (`album_sheet_cli.gd`), not of one building atlas.

**VS4 (2026-11-11).**
- A PHOTOGRAPH step may accept any `required_count` of `target_ids` (CHAPTER_1 step 4: 3 of 5).
- Progress is derived from the PHOTOGRAPHED counts, so there is no new state. Photos taken before the step count too.
- Each new landmark re-emits `quest_updated` for the same step, so the HUD shows "(x/3)" and guidance re-picks the
  nearest landmark.

**Album rules.** Titles use verified names (UIT 360 scene names, SOURCES S29). One line of appearance from
`docs/campus/APPEARANCE_EVIDENCE.md`. One "ghi chú tân sinh viên" line that is fictional and marked as such. No office or
department functions until a source is recorded.

### PD-036: Chapter 1 scope (Superseded 2026-11-15)

**Decision.**
- Chapter 1 replaces the MVP quest "Tuần đầu tân sinh viên" and keeps the id `quest_orientation_day`. Steps: show the
  admission letter at gate A → go to the card desk → talk to An (card, map) → photograph the Tòa E entrance → photograph
  3 of 5 landmarks → return to An (shirt) → wear the shirt.
- An is a stationary desk NPC, not a guide who follows the player (supersedes `MVP_CAMPUS_TOUR.md` §2 #5).
- The card desk (two staff) stands in the A–E courtyard by Tòa A's side entrance facing Tòa E. The place is the UIT 360
  scene 07 "Sân giữa tòa nhà A - E" (SOURCES S29); the desk is a fictional enrolment event. New anchor
  `loc_courtyard_a_e` with `identity_verified = true`, `placement_verified = false`.
- Everything is outdoors, so the PD-018 shell is not needed for Chapter 1. `TimeSystem` (PD-020) moves to Chapter 2; the
  HUD period stays "Sáng".
- Autosave (PD-019/022) is in scope. Character creation and Android/touch are deferred.
- Cast: at most 5 NPCs (guard, An, a second desk staff member, Bình, Chi), so PD-023 is not needed yet.
- Keys: M map, I bag, C photo, J journal/album (all `InputMap` actions).

### PD-037: guidance markers (Accepted)

**Problem.** In the owner's playtest (2026-11-11) the player did not know where to go after the gate, could not tell
what was interactable, and could not find themselves on the map. `MVP_CAMPUS_TOUR.md` §2 #6 ruled out arrows.

**Decision** (owner choice among three options, 2026-11-11):
- `ObjectivePointer` (HUD): a bobbing "!" above the target while it is on screen, hidden when the target is the
  focused interactable (the [E] prompt takes over); off screen, an arrow at the edge in one of 8 fixed directions.
- `InteractHints` (HUD) with `InteractionHintSensor` (player, 96 px): a talk or look icon above nearby interactables,
  except the focused one and the guided one.
- Campus map: "you are here" pin drawn last, an objective diamond, a legend and the UI frame; the "north unverified"
  note left the title (it stays in `CAMPUS_REFERENCE.md`).
- `QuestObjective.marker_location_id` picks the target; `GuidanceWiring` resolves it and feeds the three views; all
  hide outside EXPLORE (PD-033).

**Extended 2026-11-24 (owner, audit Sprint 1).** After the first quest nothing pointed anywhere. GDD §2 #1 keeps one
quest, so the same pointer now leads a player whose quest completed in this session to the level's play spots
(`LevelFacade.play_spots`, `PlaySpots`: session memory, no game state), and the map marks them for everyone.

**Rejected alternatives.** A dotted trail on the ground (clutter, needs path data); "!" and map only, without the edge
arrow (the owner wanted direction after the gate).

## Basketball minigame: 2026-11-15

Analysis of the reference game and the Godot design: [docs/archive/basketball_v1/](archive/basketball_v1/GODOT_ARCHITECTURE.md) (archived 2026-11-15; see "Online direction" below).
The owner chose a side view for matches and super skills in a later phase (2026-11-15). PD-038…PD-040 and PD-042 were accepted by the owner (2026-11-15). PD-041 is accepted for scope only; PD-043 is
deferred.

- **PD-038.** Rejected alternative: a separate scene swap via `change_scene_to_file` (loses campus state without the
  PD-018 shell) and a new autoload (PD-009).
- **PD-039.** Rejected alternative: `CharacterBody2D`/`RigidBody2D` (not deterministic across machines, hard to test
  headless, and the reference sets most velocities directly anyway). Risk: hand-written ball–rim collisions need tuning.
- **PD-040.** Rejected alternative: a separate stats file (two save paths to keep in sync).
- **PD-041.** The owner answered the scope question (2026-11-15): online and Android are in. The technical design is
  still open and needs its own `Proposed` entry (server hosting, sync model, accounts, Elo, Android export).
- **PD-042 / PD-043** (2026-11-15). Rejected: deterministic lockstep (whole match waits for the slowest client, no
  cross-platform float guarantee in GDScript, clients see full state), P2P rollback (needs WebRTC, a plugin on desktop),
  and hosted backends such as Nakama or Firebase (external accounts, possible cost, not allowed without permission).
  Owner answers (2026-11-15): the server will be provided later (develop on localhost/LAN), identity and Elo later,
  no Elo with NPC fill. Order (owner): a minimal room (code and member list) first, then online basketball, then full online campus.

## Online direction: 2026-11-15

The owner dropped Chapter 1 and made the game online only ([ONLINE_PLAN.md](ONLINE_PLAN.md), [GDD.md](GDD.md)). The
handoff numbered its decisions PD-038…042, but those numbers were already taken by the basketball design of PR #55
(above, now in `archive/basketball_v1/`). The owner chose new numbers and superseding the old rows (G0, 2026-11-15):

| Handoff | Repo | Old row it replaces |
|---|---|---|
| PD-038 | PD-044 | PD-038 |
| PD-039 | PD-045 | PD-038, PD-039 |
| PD-040 | PD-046 | — |
| PD-041 | PD-047 | PD-041, PD-042 |
| PD-042 | PD-048 | PD-040, PD-043 |

PD-036 is superseded by the same owner decision; there is no replacement row.

- **PD-044.** Rejected alternative: each overlay checking a flag of its own (five places to keep in sync; PD-033 already
  owns "one mode at a time").
- **PD-045.** Rejected alternatives: simulating the match on the campus map (the campus scene is generated and its layout
  must not change) and `CharacterBody2D`/`RigidBody2D` (not deterministic, hard to test headless; kept from PD-039).
  The court scene and the PD-038 `CanvasLayer` host differ only in where the match is drawn; G6 decides the host node.
- **PD-046.** Rejected alternative: new physical keys for the minigame (more to learn, and the overlay keys are free while
  a match runs).
- **PD-047** (accepted by the owner, 2026-11-15; unblocks G1). Rejected alternatives: ENet/UDP (not available in browsers); PD-042's raw
  binary packets over a custom `NetTransport` (more code than the engine's spawner and synchronizer for the campus); one
  server process per room (harder to deploy); hosted backends such as Nakama or Firebase (external accounts, possible
  cost). Risk: `MultiplayerSynchronizer` bandwidth with 20 players per room on the Web; G1 measures it.
- **PD-048** (accepted by the owner, 2026-11-15; unblocks G3; also the permission for `godot-sqlite`). Rejected alternatives: client save files (easy to edit, one account on two
  devices) and server-side JSON profiles (PD-043; no queries for leaderboards). Postgres later if SQLite is too small.
  Risk: `godot-sqlite` is a GDExtension; a build for Godot 4.7.2 and for the Linux headless server must be checked
  before acceptance. AGENTS.md forbids plugins without permission, hence the explicit note in the row.
- **PD-049** (accepted with the G5a plan, 2026-11-16). Problem: the client's `SceneMultiplayer` is rooted at the
  campus `World/NetLobby` (`net_client.gd`, `get_tree().set_multiplayer(api, lobby.get_path())`), so removing the
  campus from the tree, as PD-018 planned, would break the room's RPCs and replication while the player is inside.
  Rejected alternative: moving `NetLobby` into the shell (`game.tscn`), which changes the replicated paths on the
  server (`server_main.tscn`) and takes remote players out of the campus Y-sort. Cost: the campus keeps its memory and
  draw list while hidden, which PD-018 already accepted by caching it. Doors name levels by ID so two scenes that lead
  to each other never preload each other.
- **PD-050…058** (duyệt cùng plan G7–G10 ở Cổng 1, 2026-11-17). Bối cảnh: chủ dự án chỉ vị trí đàn thật ở tầng trệt tòa A
  trước phòng A116–A118 (ảnh 360° của cs.uitmap.site) và chọn đặt đàn trong `level_toa_a`; yêu cầu "người đứng gần nghe và thấy
  người đang đàn" vì thế cần nội thất dùng chung (PD-050). Phương án bị loại cho PD-050: một `NetLobby` thứ hai cho mỗi nội thất,
  chuyển `NetLobby` lên shell (đổi đường dẫn đồng bộ trên server), lọc visibility theo level. PD-052: chủ dự án đề xuất 6 phút và
  bàn thắng vàng. PD-055: chủ dự án chọn "có NPC lấp chỗ thì không tính Elo". PD-051: chủ dự án chọn mẫu piano tổng hợp bằng
  script. PD-057: `TimeSystem` của PD-020 chưa từng được dựng trong code (chỉ có nhãn buổi của `QuestHud`), nên đồng hồ hiển thị
  không đụng hệ thống nào.
- **PD-051, kết quả spike Web (2026-11-17).** Bản Web không luồng (template `web_nothreads`, phát kiểu Sample) chạy trong trình duyệt:
  `AudioStreamPlayer.get_playback_position()` tăng đúng tốc độ đồng hồ thật (lệch không đổi trong 9 giây đo), theo bước khoảng
  10,7 ms; `AudioServer.get_output_latency()` báo 72 ms; lần `play()` đầu tiên sau cú nhấp đầu chậm khoảng 1 giây. Kết luận: dùng
  được đồng hồ audio. `PianoClock` chạy bằng đồng hồ đơn điệu cho mượt và được kéo về vị trí phát của một track im lặng
  (`PianoVoices.track_ms()`): lệch nhỏ sửa dần, lệch lớn (track khởi động chậm, tab bị ngủ) sửa ngay. Không có audio (test headless)
  thì chỉ còn đồng hồ đơn điệu. Độ trễ đo ở màn hiệu chỉnh dịch cả việc chấm lẫn vị trí nốt rơi.
  Spike thứ hai cùng ngày: mẫu piano đã import (WAV nén QOA, mặc định của Godot) phát được ở chế độ Sample trên Web, không có lỗi
  console; track im lặng 8-bit 8 kHz phát từ giữa chừng (`play(2.0)`) vẫn chạy đúng tốc độ. Chưa ai nghe bằng tai.

## Lớp học: 2026-11-23

- **PD-067** (đề xuất theo plan lớp học ngày 2026-11-23; chủ dự án duyệt cùng ngày). Bối cảnh: lớp học là trò đầu tiên có tới 20 người thật cùng thi
  một lúc (cộng NPC), nên điểm phải công bằng và do server chấm; đồng hồ, thứ tự giơ tay và việc loại người ở hiệp 3 cũng
  phải do server quyết. Phương án bị loại:
  - client tự chấm rồi gửi bản tóm tắt như `ServerScores` hiện nay: sửa được điểm, và đồng hồ mỗi máy lệch nhau;
  - mỗi phiên là một node trong cây server: khó kiểm thử bằng `tests/support/link_sim.gd`, trong khi `ServerMatch` đã chứng
    minh cách RefCounted với Callable `send`;
  - bảng `class_marks` riêng (schema 5) cho sổ điểm: tính ra được từ bảng `scores`;
  - file video cho màn chiếu: trái PD-065, làm nặng bản Web, và STYLE_GUIDE cấm ảnh chụp.

  Rủi ro:
  - độ trễ mạng khác nhau khi giơ tay trên bản Web ([CLASSROOM.md](CLASSROOM.md) mục 10);
  - vị trí người chơi ở tick khóa của hiệp 3 đến từ gói vị trí 20 Hz, nên có thể trễ khoảng 50 ms (khoảng 6 px khi đi bộ
    120 px/giây); đề xuất nới mép thảm 4 px và chốt khi chơi thử;
  - đây là lần đầu `ServerScores` ghi điểm do server tính, nên đường ghi mới cần test riêng.

  Ghi chú khi làm C2 (2026-11-23): ngoài 4 lớp lõi đã nêu, có thêm 3 kiểu dữ liệu đi kèm, không phải pattern mới:
  - `ClassParams`: bảng điểm và số liệu NPC trong `.tres`, theo cặp `PianoRules`/`PianoParams` của PD-051;
  - `ClassQuestion`: một câu hỏi;
  - `ClassSubject`: một môn trong lịch môn.

  Ghi chú khi làm C3 (2026-11-23), theo đúng PD-067 với vài chi tiết cụ thể hơn:
  - **Server gửi thêm 3 loại tin:** `choices` (đáp án chỉ gửi khi hết 3 giây đọc), `progress` (số người đã trả lời) và `refused`.
  - **Client gửi thêm:** `stand` và `request_state`.
  - **Audit Sprint 3 (2026-11-24, chủ dự án chọn):** client gửi thêm `start_now` ("Vào học ngay"); `ClassSession.ready_up()` kết thúc sảnh chờ khi mọi người thật đang ngồi đã bấm. Đồng hồ 60 giây giữ nguyên; tin `state` có thêm `ready`.
  - **Bỏ hiệp 3 (2026-11-24, chủ dự án quyết trong chat):** bước C5 không làm. Buổi học là 2 hiệp × 5 câu = 10 câu (7 câu môn + 3 câu UIT; Chủ nhật 5 + 5). Các phần của PD-067 nói về hiệp 3 không còn hiệu lực: điểm (4) (đọc vị trí người chơi so với ô thảm), "hiệp 3 tạm về `EXPLORE`" ở điểm (5), "loại người ở hiệp 3" ở điểm (1) và thảm trong `classroom_places.tres`. Đã gỡ khỏi code: `ClassRules.round3_points`, `last_standing_bonus`, `ClassParams.r3_*`, `ClassBot.pick_mat`. Rủi ro "vị trí ở tick khóa của hiệp 3" không còn.
  - **C7 (2026-11-24), theo điểm (7):** `ServerScores.record_server_round()` và `ClassroomScoreGame` như đã ghi; `ScoreGame` có thêm `week_adds_up()` và `board_extra()`; truy vấn mới `AccountStore.sum_board`, `sum_place`, `passed_count`. `ClassSession` không biết tới việc lưu: server gắn Callable `on_result`. Chủ dự án chốt thêm (24/11): danh hiệu "Thủ khoa <môn>" hiện trên bảng tên, dùng ô danh hiệu của PD-070 và được ưu tiên hơn "Chăm chỉ" (`ServerDaily.extra_title`); `ClassSubject.short_name` cho vừa bảng tên.
  - **C4 (2026-11-24), theo điểm (1), (3), (5):** pha `HAND`, `TURN`, `PASS` trong `ClassSession`; client gửi `raise_hand`, `guess(number, right)`; server gửi thêm `hands` (cho cả phòng), `turn`, `pass`, `guesses`; action `cl_raise_hand` (Space) trong `InputMap`, đoán dùng lại `cl_answer_1`/`cl_answer_2`. Chốt khi code, chờ chủ dự án xem lại: người giơ tay thứ hai đóng cửa sổ giơ tay; ở hiệp 2 đoán trúng cũng tính là một câu đúng trong sổ điểm ([CLASSROOM.md](CLASSROOM.md) mục 14.4).
  - **C6 (2026-11-24), theo điểm (1), (3), (5), (6):** pha `PODIUM` và tin `podium`; tin `roll_call`, RPC `present`, action `cl_present` (Space); tin `teacher` gửi cả phòng; thoại thầy là `TeacherLines` `.tres`; câu vàng dùng cờ `golden` có sẵn trong `ClassRules`, tin `question` có thêm `golden`. Thầy là NPC thường (`NPCDefinition` + `avatar_json`), không phải kiểu node mới. Xác suất câu vàng và điểm danh (60%) là tham số trong `classroom.tres`, chốt khi code.
  - **Dữ liệu và hiển thị:**
    - `classroom_places.tres` (`ClassroomPlaces`) chứa 36 ghế; thảm của hiệp 3 sẽ thêm vào đây ở C5;
    - `LevelFacade` có thêm trường `classroom_crowd` (giống các trường riêng của từng level như `campus_map`);
    - `Interactable.show_hint` để tắt icon gợi ý trên ghế.
  - Không có autoload, plugin hay schema mới.

- **PD-070** (audit Sprint 4, 2026-11-24; the owner chose "Thử thách ngày" and "Danh hiệu trên bảng tên" the same day).
  Context: after the first quest a player had nothing to aim for but the leaderboards (audit, "Lý do quay lại").
  Alternatives not taken:
  - a `daily_done` table (schema 5) or flags in `progress_json`: the saved rounds already say everything, and derived
    data cannot drift from them;
  - weekly goals, or both daily and weekly: the owner chose daily only;
  - a new accessory as the reward: needs art and its review; the owner chose the title;
  - challenges counted by the client: the server already decides what a saved round is (PD-047/048).

  Limits, stated so they are not surprises:
  - a round's summary is the client's word (as for Ném bóng since G6b), so a challenge is no harder to fake than a
    score;
  - if the pool changes, yesterday's list changes with it, and a title earned yesterday may come or go that day;
  - the list and the title are refreshed on entering a room and after a saved round, not at midnight: a player who
    stays in a room across 00:00 sees the new day's list after the next round or the next room;
  - the classroom saves no rounds yet (C7), so it has no challenge; its challenges join the pool with C7;
  - targets are provisional until the playtest ([PLAYTEST.md](PLAYTEST.md)).

## G12 ĐRL và năm học: 2026-11-28

- **PD-075, PD-076, PD-077** (G12, the owner approved the plan in chat on 2026-11-28, which accepts the three; design in
  [PROGRESSION.md](PROGRESSION.md)). Alternatives not taken:
  - a ĐRL total in `progress_json` without a ledger: no protection against counting twice and no audit of where points came from;
  - ĐRL derived from the saved rounds, like the daily challenges of PD-070: several sources (quest, places, check-in, return)
    are not saved rounds;
  - the milestone table in code: the numbers are provisional until the playtest, so they live in a `.tres`;
  - one script per seasonal event: each event would need code and a release.

  Limits, stated so they are not surprises:
  - the sources that come from the client (round summaries, places, the gate check-in) are the client's word, as before;
  - "with a friend" counts only games played together (online match, classroom), not a friend watching a solo round;
  - schema 5 is a migration of the live database: back it up before the deploy.

