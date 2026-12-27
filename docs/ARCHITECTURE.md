# Architecture

This page describes the current code by system. It is updated in place when the code changes; history lives in git.
Rules for agents are in [AGENTS.md](../AGENTS.md), decisions in [PATTERN_DECISIONS.md](PATTERN_DECISIONS.md) (cited
below as PD-xxx) and their reasoning in [DESIGN_RATIONALE.md](DESIGN_RATIONALE.md). Test suite names below are files in
`game/tests/`. The Tests lists name the main suites of an area, not all of them: `game/tests/suites.txt` is complete, and
`python tools/run_godot_suites.py --only <text> --list` finds the ones that match a word.

## 1. Overview and stack

- **Engine.** Godot 4.7.2 Standard, typed GDScript, Compatibility renderer (`gl_compatibility`, also for mobile). The
  project root is `game/project.godot`. No autoloads. Two addons: the `godot-sqlite` GDExtension, used by the
  server only (PD-048) and excluded from the Web and Android exports, and `uiters_signin`, an export plugin that adds the
  Android sign-in library to Gradle builds (PD-100).
- **Picture.** 640x360 base viewport and a 16 px grid. `project.godot` sets stretch mode `canvas_items`, so dynamic
  fonts rasterise at the window's own resolution (PD-072). The project uses nearest filtering, 2D transform snapping
  and integer scaling only (PD-069). `WindowFit` chooses the largest whole multiple of 640x360 that fits, minimum 1x.
  Only during EXPLORE on `level_campus`, `GameShell` expands the logical viewport to even dimensions at that scale.
  The camera stays at 1x and HUD anchors follow the viewport. Mode and level changes restore the fixed stage immediately
  for menus, interiors and all matches. Unused space is letterboxed. The desktop minimum is 640x360. The Web shell
  requests a larger window below that size and places the loader and Google button in device pixels (`uitersFit`). It
  also sizes the canvas (`uitersPageSize`, `html/canvas_resize_policy=0`), because the engine counts in whole CSS pixels:
  on a phone with 2.625 device pixels to one the canvas came out as 2399x1078 instead of 2400x1080, one scale step less.
  A page zoom then keeps the canvas's pixels and the game hears nothing, so the page itself moves Google's button.
- **World rendering (PD-124).** Above 1x, PixelSurface routes the level or 2D court canvas item to a separate
  logical-size SubViewport using RenderingServer. The nearest-filtered picture replaces only that draw subtree.
  LevelHost keeps the level under its original parent, preserving simulation, input and RPC paths. The buffer copies
  the window camera before drawing. Covered scenes and 1x windows bypass the pass. OverheadLabels stays on the
  window canvas with the actor's global transform. Court signs keep their boards on the pixel grid and their titles
  on a camera-following CanvasLayer at window resolution. Match names, cues and HUD use the native canvas. Piano and
  classroom questions are UI. Table tennis renders its own 3D viewport at 640x360.
- **Scenes.** The main scene is `scenes/boot/splash.tscn`. Feature-tag overrides start `scenes/net/server_main.tscn`
  on a dedicated server and the standalone playtest scenes
  `scenes/minigames/{head_football,badminton,pool,pingpong}/prototype.tscn`.
- **Folders.** Code, scenes and data follow `game/{scenes,scripts,data}/<domain>/`. Runtime art is in `game/assets/`;
  art sources and references in `game/art_source/` and `game/references/` (both `.gdignore`). Tests are in
  `game/tests/` (harness in `game/tests/support/`).

| Domain | Contents |
|---|---|
| `main` | the persistent shell (`game.tscn`), the campus level (`main.tscn`), the shell's `*_wiring.gd` helpers |
| `world`, `levels` | `LevelHost`, `LevelFacade`, doors, interiors, props, campus world components |
| `gameplay`, `state`, `quest`, `inventory`, `dialogue`, `interaction`, `npc` | the simulation and its rules |
| `net` | client and server networking, accounts, scores, friends, progression on the server |
| `campus` | the generated campus scenes and their offline builders |
| `avatar`, `characters`, `player` | the paperdoll, looks, the local player |
| `minigames/<game>` | one module per minigame (`core/`, `ai/`, `view/`, `net/`; head football keeps its match core at the module root) |
| `progression`, `daily` | ĐRL, milestones, titles, seasonal events, daily challenges (pure rules) |
| `ui`, `boot` | HUD, screens, menus, touch widgets, the boot splash |

- **Builds** (`game/export_presets.cfg`). `Web` and `Web Hosted` (feature `hosted`: the server is the page's own host
  at `/ws`), `Head Football Playtest` (Web, the playtest scene), `Linux Server` (`dedicated_server=true`), and
  `Android` (debug APK, `arm64-v8a`, `INTERNET`, `window/handheld/orientation=4`, `keep_screen_on.mobile`,
  `import_etc2_astc`), `Web Campus Audio` (a pack with the campus's music and ambience, PD-121, section 10), and
  `Android Hosted` (Gradle, feature `android_hosted`, which selects the `uiters/network/server_url.android_hosted`
  override, with the sign-in plugin and the engine library compressed; `android/build.sh` builds it and
  `android/publish.sh` publishes a release build as a GitHub Release). Both Android presets carry the app's
  `version/code` and `version/name`. Every preset excludes
  `tests/`, `scenes/tests/`, the offline campus builders with their inputs and the two review scenes (§4), and superseded art
  (the files stay in the repo); only `Head Football Playtest`, which no release ships, keeps the layout JSON (`data/campus_3d/*.json`). Web and Android presets also exclude
  `addons/godot-sqlite/`, the competitive classroom question bank (with its answers) and the server-only
  scripts no client script needs (`server_main.tscn`, `NetServer`, `ModerationCli`, `HttpCallbackServer`, `AdminHttpServer`,
  `AdminRules`, `DeletedAccounts`, `NetMovementRules`, `PoolServerMatch` and the 21 `server_*.gd` the test lists; SEC-M5).
  `Linux Server` also leaves out the campus's music and ambience (`assets/audio/campus/`). `ServerScores`, `ServerMatches`, `AccountStore` and what they load stay, because client
  scripts read their enums and constants; `tests/test_export_presets.py` checks the lists and that no shipped file needs a left-out one. `deploy/build.sh` exports `Web Hosted`, `Web Campus Audio` and `Linux Server`;
  the stack (`deploy/compose.yaml`, `deploy/Caddyfile`), manual deploy, the Android USB debug APK build and the
  release of the APK are in [DEPLOYMENT.md](DEPLOYMENT.md).

## 2. Composition root and levels

**Shell (PD-018).** `scenes/main/game.tscn` is the persistent shell; its root `Game` runs `GameShell`
(`scripts/main/game_shell.gd`). It outlives levels and holds:

- `LevelHost` (`scripts/world/level_host.gd`): the active level.
- `Gameplay` (`GameplayRoot`, `scripts/gameplay/gameplay_root.gd`): the composition root / mediator (PD-002). It owns
  `GameState`, `DialogueRunner`, `ModeController`, `InventorySystem`, `QuestTracker`, `PlaySpots` and `GuidanceWiring`,
  and wires the HUD once in `_ready()` and the level in `bind_level()`. It holds no rules or state of its own. Items
  come from the shared `ItemCatalog` (`data/items/item_catalog.tres`, PD-079); the quest is
  `data/quests/quest_orientation_day.tres`.
- `Net` (`NetClient`), `PlayerPicker` (finds a room member under the pointer; in touch mode the nearest one within
  `TOUCH_RADIUS` of a tap, and its `pointer_world` is the pointer of the `BubbleArranger`: the mouse, or on touch the
  last tap that reached the campus) and `BubbleArranger` (each frame,
  lifts the chat bubbles of the characters in view clear of each other, of the [E] prompt and of the guidance mark, and
  folds the rest to "…", using the pure `BubbleLayout`; people near the player, then whoever spoke last, keep their place;
  where name tags cover each other the nearest keeps its place and each one further off rises a line (`name_lifts`, the
  same `BubbleLayout`); past six of them it hides all but the player's, friends', speakers' and the six nearest, and the one
  under the pointer, `ChatWiring` giving it the kept labels).
- `CampusAudio`: the campus's music and ambience by zone (section 10).
- `HUD` (a `CanvasLayer`): `UiAudio`, `InteractHints`, `ObjectivePointer`, `RoomPanel`, `QuestHud`, `StudentCardReminder`, `Celebration`,
  `Toast`, `ChatPanel` (its Nói nhanh drawer sends the four quick lines; one log holds the room's and the private lines; the prefix before the field names where a line goes, and Tab in the field or a press on the prefix changes it: the room asks for a friend's name, Tab again completes it by account id, Tab there goes back to the room), `InviteBadge`, `InviteCard` (PD-083), `ReturnCard` (PX-46), `ClapCard` (PD-094), `KeyHints`, `NetStats`, `CampusTouchHud`,
  `InteractionPrompt`, `DialogueBox`, `SignView`, `NewsView`, `LoginScreen`, `CharacterScreen`, `RoomScreen`, `WardrobeScreen`,
  `ClockPanel`, `MiniCard` (after the panels it can open over, so it draws above them and gets the mouse first), `RewardDialog`, `GameMenu`, `MinigameHost` (minigame screens are added to its `Stage`, 640x360 in the middle; its `Backdrop` fills the view
  around the stage while a game covers the screen),
  `SceneTransition` (PD-091), `ConnectionScreen`, `LockedScreen` (a locked account, OPS-02), `GateOpening` (the first pass through gate A, section 2) and `PauseMenu` (kept with `listens = false`; out of the game flow since PD-057).

`GameShell` holds most of these as `@export` references (`GameplayRoot` holds the dialogue box, prompt, sign view,
objective pointer and interact hints; nothing references `PauseMenu`) and creates the feature helpers (`RefCounted`, one
per feature, each connected to the nodes it needs): `MinigamesWiring` (which makes the seven minigame wirings, section 6),
`MenuWiring`, `MenuPages`, `ChatWiring`, `GreetWiring`, `TipWiring`, `NewsWiring`, `MeetWiring`, `FriendsWiring`, `ConnectionWiring`,
`DailyWiring`, `PlayerCardWiring`, `DrlWiring`, `SessionWiring`, `DiscordWiring`, `PianoAudience` (section 7),
`WelcomeWiring` (the student card and confetti once, when the first quest ends in this session; PX-01), `ReturnWiring` (the
once-a-day `ReturnCard` of a returning player, and the answer to a friend's link that came too late; PX-46, PX-26),
`MeasureWiring` (PD-122), `OnlineScreensWiring`, `WardrobeWiring` and `ShellHudWiring` (`scripts/main/` and
`scripts/minigames/<game>/`); `NpcTalkWiring.bind` feeds the NPCs' memory (PX-32). `OnlineScreensWiring` runs the login and room
screens (auth_info, a refused login, a stopped resume, join and create with the display name it keeps), Đăng xuất,
Đổi phòng and Cài đặt over the login and room screens (`MenuWiring.open_over_screens`, alone: no tab bar, no mode, no account buttons). A login, a
saved session (on `ConnectionScreen`), a join or a new character with no answer within `ANSWER_SECONDS` gets its
buttons back with a line that says so; `WardrobeWiring` runs the account's look, character creator, wardrobe saves and milestone rewards; and
`ShellHudWiring` runs HUD panel visibility, touch UI syncing and display-cutout safe-area layout. `ChatWiring` sends
the chat box (with its Nói nhanh drawer) through the `NetClient`, puts each message in the log and a bubble over its sender, and
gives the `BubbleArranger` the speakers drawn in the player's level. It names a speaker in another level with the
level's `LevelDefinition.display_name`, and applies the chat settings (`SettingsPage.CHAT_*` in `LocalSettings`:
text size, bubbles, join lines; `EXPRESSIONS_*`: `shows_expressions(peer)` decides whether a clap and the offer to clap show). The shell clears the room's conversation only when the player joins a different room.

**Modes (PD-033, PD-044).** `ModeController` (`scripts/gameplay/mode_controller.gd`) allows one mode at a time:
`EXPLORE`, `DIALOGUE`, `MAP`, `PHOTO`, `MENU`, `MINIGAME`. An overlay `request()`s a mode from `EXPLORE` and
`release()`s it; only `EXPLORE` gives the player movement and interaction. It emits `mode_changed(mode)`. The game is
online, so nothing pauses the tree.

**Levels.** A level is a hand-owned scene with a `LevelFacade` child (`scripts/world/level_facade.gd`) at its root.
The facade is the only thing the shell reads: `level_id`, `player`, `detector`, `hint_sensor`, `locations`, `npcs`,
`gate`, `campus_map`, `net_lobby`, `presence`, `bench_seats`, `readable_signs`, `news_boards`, `spawns` (`Marker2D` children named by spawn ID),
`exits`, `corner_exit`, `camera`, `minigame_entries`, `play_spots`, `classroom_crowd`, `projector`, `lesson_sign` and `decorations`.
Optional entries stay empty. `LevelHost.level_loaded(facade)` tells the shell; `GameShell._on_level_loaded` connects doors, minigame
entries, the gate check-in and the detector, and `GameplayRoot.bind_level()` rebinds the simulation. `LevelLinks`
(`scripts/gameplay/level_links.gd`) records every connection to the bound level so the next bind undoes them first.

| Level ID | Scene | Notes |
|---|---|---|
| `level_campus` | `scenes/main/main.tscn` | inherits the generated `CampusPixelArt.tscn`; `keep_loaded` |
| `level_toa_a` | `scenes/levels/toa_a/toa_a_f1.tscn` | Tòa A tầng 1 (PD-092): shared; the whole floor after the owner's walk videos (`CAMPUS_REFERENCE.md`, Tòa A floor 1): the granite steps (`entrance`, `ExitDoor` = `exits[0]`, back to the plaza), the main lobby with the reception, An, Huy and the card desk (`back_door`, `BackDoor` to `ToaABackDoor` behind Tòa A), the piano at the A116/A118 wood box, the corridors and halls, stairs 1 and 3 up to floor 2 (`Stair3`, `Stair1` = `exits[2]`, `exits[3]`, spawns `stair_3`, `stair_1` for the way down), stair 2 closed, readable signs; the camera follows the player |
| `level_toa_a_f2` | `scenes/levels/toa_a/toa_a_f2.tscn` | Tòa A tầng 2 (PD-093): shared; the floor after the owner's walk video (`CAMPUS_REFERENCE.md`, Tòa A floor 2): stairs 3 and 1 down to floor 1 (`Stair3Down` = `exits[0]`, `Stair1Down`, spawns `stair_3`, `stair_1`), the double-height game hall with the four billiard tables (each a `MinigameEntry` of the pool minigame, PD-102) and the table-tennis tables (`MinigameEntry`, PD-104), foosball tables (`InspectableSpot`s), the mezzanine slab that fades over the player (`CanopyFade`), the study halls, the balcony, closed flights to floor 3; the camera follows the player |
| `level_toa_c_classroom` | `scenes/levels/toa_c_classroom.tscn` | shared interior with 36 seats (the classroom); its doors lead to the T1 lobby |
| `level_toa_c_f1` | `scenes/levels/toa_c/toa_c_f1.tscn` | Tòa C tầng 1 (PD-090): shared; the lobby with the main entrance (`entrance`, `exits[0]`) and the torii (`torii`), both back to the campus, the CLC door, both corridors, stairs A, B and C up to T2, street doors to the café side (`street_c`) and Tòa E side (`street_b`); the camera follows the player |
| `level_toa_c_f2` | `scenes/levels/toa_c/toa_c_f2.tscn` | Tòa C tầng 2 (PD-090): shared; the gallery around the atrium, both corridors, stairs A, B and C down to T1 and up to T3; entry at stair A |
| `level_toa_c_f3` | `scenes/levels/toa_c/toa_c_f3.tscn` | Tòa C tầng 3 (PD-090): shared; the loggia and gallery around the atrium, both corridors, stairs A, B and C down to T2; entry at stair A |
| `level_toa_b_g` | `scenes/levels/toa_b/toa_b_g.tscn` | Tòa B tầng G (PD-091): shared; the open ground-floor car park after the owner's walk videos: the curved core in five flat faces (`Walls/Core1..5`) with lift lobbies, stairs, WCs and fire cabinets, the yellow walkway, columns, parked cars and the guard `npc_toa_b_guard` at a desk on the floor (order and what is filmed: `CAMPUS_REFERENCE.md`, Tòa B interior floors), only two campus exits down the ramps of the open south edge (`ExitCampusFront` east at `ToaBFrontDoor`, `ExitCampusBack` west at `ToaBBackDoor`); camera follows player |
| `level_toa_b_f1` | `scenes/levels/toa_b/toa_b_f1.tscn` | Tòa B tầng 1 (PD-091): shared; courtyard view of a faceted classroom corridor with a directory. The seven shaft IDs mirror G horizontally. The entry is `elevator_1` (328,168). Only the middle steps connect to the stage via `[O]` (`ExitStageCourt` → `toa_b_courtyard_door`) |

`LevelDefinition` resources (`data/levels/*.tres`, `scripts/data/level_definition.gd`) list them on `LevelHost.levels`.

**Doors.** `LevelExit` (`scripts/world/level_exit.gd`, extends `Interactable`) names `target_level` and
`target_spawn` by ID and emits `exit_requested(level_id, spawn_id)`; the shell calls `LevelHost.enter()`
through `SceneTransition` (opaque `#222034` stepped pixel shutter curtain in `game.tscn`, PD-091). `LevelExit.transition` is on by default and every door uses it; `false` changes the level without the curtain. The curtain moves one step at most per drawn frame and opens only after the new level was drawn once, so the time a level takes to load never makes it jump. A move key held through a door stays held (`Player.set_controls_enabled(true, true)`); every other return of the controls lets the keys go. Stairs and lifts between floors are plain `LevelExit`s: E changes the floor at once. `building_travel_test` goes through every door of the game.
`Interactable` supports custom `interact_action` (`interact_alt` = O at the Tòa B Floor 1 mini-stage exit, PD-091) and clickable `InteractionPrompt` badges; the prompt stands above the player's own name tag rather than on it (`OverheadLabels.tag_rect`). `GameplayRoot` takes no interaction for `REOPEN_DELAY` (0.3 s) after a dialogue closes, so a repeated E does not reopen it. A `LevelExit` with `closed = true` plays its `dialogue` and leads nowhere (no door uses it now; an open door has no `dialogue`, because the shell plays any `dialogue` an `Interactable` carries).
`leads_to` lists the levels behind its target (the campus Tòa C and Tòa B doors), and
`LevelFacade.exit_to()` uses it before falling back to the level's first door, so guidance points through it.
`enter()` places the player on the spawn (optional `facing` metadata), snaps the level's camera onto the player
(`snap_to_target()`, so no frame shows the old place), makes it current and reports the facade.

**Physics interpolation (GF-02).** `physics/common/physics_interpolation` is on: bodies and the cameras that follow
them in `_physics_process` are drawn between their last two ticks, so the view scrolls smoothly above 60 Hz. Code that
moves a body at once calls `reset_physics_interpolation()` after it (`LevelFacade.place_player`, `Player.sit_at` and
`stand_up`, `SpawnSpread.step_aside`). Nodes moved in `_process` are `PHYSICS_INTERPOLATION_MODE_OFF`: `RemotePlayer`,
`PlayerProxy` and the table-tennis SubViewport; Controls (every minigame screen and its children) are OFF by default.

**Level cache (PD-049).** A `keep_loaded` level being left (the campus) stays in the tree, hidden, with processing
disabled, so its bodies and areas leave physics and its canvas layers hide; its `NetLobby` keeps processing, so the
room and its RPC paths survive. Other levels are freed when left. A full-screen minigame (basketball, head football,
badminton, pool, table tennis; not the piano or the classroom, which show their room) covers the current level the
same way while it is open (`LevelHost.cover()`, from `MinigamesWiring` on `ModeController.mode_changed`, PERF-02).
The login screen, which hides the whole view, covers it too (`GameShell`, `LevelHost.COVER_LOGIN`, also re-applied
after a level loads; PERF-06). The level shows again only when nothing covers it; a level change clears every cover.
"Hidden" here means that the level's root has `visibility_layer` 0: `visible` would redraw every node of the campus in the
frame that shows it again (0.3 to 0.6 s on a phone-class CPU). The root stays `visible`, so what asks `is_visible_in_tree()` goes by
the parts that `LevelHost` really hides: the canvas layers and `LevelFacade.people()` (the characters, whose name tags draw
on the window's canvas).

**Shared interiors (PD-050).** `data/net/shared_levels.tres` (`SharedLevels`) lists the interiors whose players see
each other, with each level's walkable box and entry point. Inside one, the client keeps sending positions in the
level's coordinates and `RemotePlayer.level_id` says where each member is (`""` is the campus). The interior's
`LevelPresence` (`scripts/net/level_presence.gd`) keeps one `PlayerProxy` (`scenes/net/player_proxy.tscn`) per other
member in that level; the replicated `RemotePlayer`s stay under the parked campus `NetLobby`. A level can have several
doors (the Tòa C floors, PD-090): the server starts a member at the entry, takes its first position in the level near
one of `SharedLevels.arrivals_of` (`ARRIVAL_REACH`, inside the box) and checks the ones after against the movement
budget (`NetServer._arriving`).

**Gameplay layer.** `GameState` (`scripts/state/game_state.gd`) holds all mutable gameplay state as plain data; the
server keeps its progress part (`to_progress_json`, PD-048) and there is no local save. `QuestTracker` advances quests
from gameplay events and applies step rewards (PD-032); `InventorySystem` owns key-item rules (PD-034);
`DialogueRunner` plays `DialogueData` with flag conditions and choices. A line may also carry a `DialogueCondition` (period
of the day, year badge, latest match, running event, days since the last talk, first talk) and words in braces (`{day}`,
`{game}`, `{opponent}`, `{year}`); it is left out while something it needs is not known. With `one_at_a_time` each talk
says one line: the first in the file never heard, else the one heard longest ago. `NpcMemory` (`DialogueRunner.memory`)
answers with `DialogueFacts`; it keeps the talks, the lines heard and the latest match per account in `LocalSettings`
(section `npc`, never on the server), and `NpcTalkWiring` feeds it from `DrlWiring`, `DailyWiring` and the minigames'
`match_finished`. `Interactable` areas use their own physics
layer (PD-015); the player's `InteractionDetector` focuses the nearest, scored by distance minus 8 px times how much
the paperdoll faces it, and moves the focus only to a target better by 6 px; it emits `interaction_requested` and the
player turns to face whom they talk to. NPCs
(`scenes/npc/npc.tscn`, `scripts/npc/npc.gd`) take identity from `NPCDefinition` (`data/npcs/npc_*.tres`), run a small
enum state machine (PD-006) and draw a `Paperdoll` from their `avatar_json` (legacy frames through `PlayerAnimation`
when it is empty), with optional 48x48 dialogue portraits (PD-080). `GateCheckpoint` owns the gate's card rule and
shows its distance hint while its `GateBarrier` is closed. The open gate offers a greeting through the Nói chuyện prompt.
For temporary inspection, a graphical debug run with the Godot editor binary opens the barrier on level binding,
keeps the map available and skips the card check for level destinations. To try it, start a new offline preview,
press M before talking to the guard, then walk through gate A and enter Tòa B. This leaves the card and quest flags
unchanged. Headless runs and exported builds keep the usual locks.

The barrier frees the way at once and slides its leaves aside (`GateBarrier.slide`, whole pixels, 0.25 s on an ordinary
pass). `GateOpening` (`scenes/ui/gate_opening.tscn`, PX-44) plays the first pass: it starts when `passage_granted` is
followed by a `QuestTracker.quest_updated` that sets `map_unlocked`, so progress loaded from the server never starts it and nothing
new is saved. It holds `ModeController.Mode.MENU`, points `PrototypeCamera.target` at a node of its own (`flag_yard` is
the exported end point) and holds the music back until the name shows; a press, another level, or MENU released by the
shell when the connection is lost ends it and gives the camera back.
`GuidanceWiring` drives the "!" marker, the edge arrow and the map marker (PD-037); a quest step's door with a
`LevelExit.guide_route` hands its waypoints to `ObjectivePointer`. After the gate, crossing the nearest waypoint
in the direction of the next leg counts as passing it even on a wide turn. The arrow takes its direction from
the player's screen position, including when the camera stops at a level boundary (MAP-01,
[campus/FULL_CAMPUS_PIXEL.md](campus/FULL_CAMPUS_PIXEL.md#guidance-waypoints)); then the tour of `PlaySpots` once
the quest is done: the nearest unseen spot. A quest step with a `QuestObjective.follow_up` (the polo step, after the
card: `data/dialogue/first_play_offer.tres`) has its target say those lines on its own once the step is done and the
player explores again, after the reward box for the step's items (`GameplayRoot._say_follow_up`, session only). A
`DialogueChoice.travel_to` names a `QuickTravel` target (`scripts/world/quick_travel.gd`): when the conversation
closes `GameplayRoot.travel_requested` asks the shell, whose `GameShell.travel(target, true)` moves the player there
and opens the minigame of the target's `court` (Chơi bida, Chơi bóng bàn: table 1 on Tòa A floor 2). During the first
quest's student-card objective the shell asks `GameplayRoot.allow_student_activity` before entering another level,
opening a minigame or a `QuickTravel` move; the objective's own level and the campus stay open. A refused request shows
`HUD/StudentCardReminder` (an `InviteCard` with a single Đóng button) under the quest HUD while the quest pointer keeps
guiding the player. Photo mode, the bag and the album screens
(`PhotoView`, `BagScreen`, `JournalScreen`, `AlbumWiring`) still exist with their tests but are not wired into the
shell.

Tests: `game_shell_test`, `level_swap_test`, `gameplay_loop_test`, `interior_presence_test`, `mode_controller_test`,
`quest_tracker_test`, `inventory_system_test`, `dialogue_runner_test`, `npc_interaction_test`, `gate_checkpoint_test`, `gate_opening_test`,
`orientation_quest_test`, `first_play_offer_test`, `guidance_test`, `scene_load_test`; the parked photo, bag and album screens: `photo_view_test`,
`album_test`, `bag_screen_test`.

## 3. Networking and server

**Shape (PD-047).** One headless Godot server process runs every room over `WebSocketMultiplayerPeer` (`wss` behind
the proxy). The server is authoritative for positions, scores, progress and matches. The client keeps the local
`Player`; other players are replicated `RemotePlayer`s. `NetClient` is a shell node, not an autoload. Before any RPC
both sides exchange `NetProtocol.VERSION` while the connection authenticates (PD-082); a client of another version is
not let in and `ConnectionScreen` tells it to reload. The Android app cannot load itself again: there the screen says
to download the new build and its button opens the newest release's APK (`ConnectionWiring.update_url`, which the
shell sets on Android).

**Dedicated server.** `scenes/net/server_main.tscn` (root `ServerMain`, script `NetServer`, `scripts/net/net_server.gd`) is the
`dedicated_server` main scene and the `Linux Server` export:
`godot --headless --path game res://scenes/net/server_main.tscn -- --port 9080`. `NetConfig`
(`scripts/net/net_config.gd`) reads the options: `--port`, `--db <path>` (SQLite file, default `user://uiters.db`),
`--google-client-id`, and the debug-only `--dev-login`, `--dev-mssv=<8 digits>` and `--event-now=<id>`. The client
takes its server URL from `--server`, then the page query `?server=`, then the project setting
`uiters/network/server_url` (`same-origin` in the hosted export, which ignores `?server=`). For the public server
`BootSplash` probes its second address (`NetConfig.fast_url`, PD-126) along with its own, and `NetClient` goes by the one
that opened first; when the second one does not open, `connect_to` goes on to the server's own. The server pings each
client every 30 s (`HEARTBEAT_INTERVAL`) so proxies keep idle connections open. The browser answers those pings
itself, so the server also sends each logged-in player a keepalive RPC every 5 s (`NetLobby._keepalive`, NET-13); a
client that hears none for 15 s after its login while its loop runs closes the connection and `ConnectionWiring` picks it up. On the Web a page being left (`pagehide`) closes its
connection (`NetClient.drop`): a browser that keeps the page (bfcache) keeps the connection too, and the account would
stay "in the game". A tab hidden for `HIDDEN_DROP_SECONDS` (60 s) closes it too (`visibilitychange` and a browser
timer, since a hidden tab stops the game loop; NET-01); with a private table waiting for a friend (`hold_hidden`, set by
`MatchLobbyWiring`) it stays connected for `HIDDEN_HOLD_SECONDS` (10 min), polls every 5 s and `WebShare.call_back` puts the
friend's name in the tab's title. Each connection buffers 4 MiB / 65536 messages, so a full
room's traffic until then is kept. A private room is freed when its last member leaves;
when that member's connection ended instead, only after `empty_room_grace` (10 min, as long as a private table is held), so that `ConnectionWiring` can
put the player back in it. `OpenRooms` keeps the open private codes in `open_rooms.json` beside the database, and a
restarted server opens them again with the same grace. `PositionHolds` keeps server-confirmed account positions
(campus + shared level + Unix expiry, capped by `MAX_ENTRIES`/`MAX_FILE_BYTES`) in `position_holds.json` beside the
database, flushed every 30 s when dirty and during a deploy's notice, so reconnecting players keep their spot across a
restart under `SEC-M2`. Local runs: [NETWORK_DEV.md](NETWORK_DEV.md).

**Wire nodes.** The same node paths exist on the server and on each client, so RPCs match:

- `NetLobby` (`scenes/net/net_lobby.tscn`): the login, profile, room, progress, score, daily, ĐRL and profile-card
  RPCs; its children include `Friends` (`NetFriends`) and `Matches` (`NetMatchLobby`, PD-115). On the client it lives in the campus level (`World/NetLobby`).
- `NetRoom` (`scenes/net/net_room.tscn`), one child `room_<CODE>` per room: `Players` and its `PlayerSpawner`
  (`MultiplayerSpawner`), the position, level, chat and piano RPCs, and the children `Match` (`NetMatch`, basketball),
  `Football`, `Badminton` and `Pool` (each sport has its own `NetMatch`)
  and `Classroom` (`NetClassroom`). A client holds only the room it joined.
- `RemotePlayer` (`scenes/net/remote_player.tscn`): `net_stamp`, `net_position`, `display_name`, `avatar_json`, `title`, `year` and
  `level_id`, replicated only to members of its room and only when they change (`net_position` too, at most every
  0.05 s: NET-11, protocol 21; the client sends its position only when it moved more than 0.5 px, and once a second
  while it stands). A repeated position is not stored, and past the newest snapshot the player stays there (no run-on:
  a player who stops sends nothing more); it stands (walk cycle off) only after 0.15 s without a move
  (`RemotePlayer.WalkHold`, also used by `PlayerProxy`).
- **When a position was reached** (protocol 33). The client sends its own clock's time with each position. The server's
  `PositionStamp` (one per member) turns it into server time with an offset fixed at the first position, so the member's
  spacing survives a burst; a time that is not finite, not later than the last or over 1 s off (`MAX_SKEW`) is replaced
  by the server's, and so are the server's own moves. `RemotePlayer.place()` sets `net_stamp` with `net_position`, only
  when the position changes, and both are replicated in one message. `NetMovementRules` never sees the client's time.
- **Ping.** In a room `NetClient` sends `NetLobby._ping` every 2 s, one at a time, and the server answers `_pong` (only
  members of a room, `PING_RATE`). `ping_ms` and `pinged` time the way there and back with the wait for a frame at both
  ends; an answer that waited for a stopped game loop (a hidden tab) is not counted. `NetStats` in the shell's HUD shows
  it with the frame rate when Cài đặt → "Hiện ping và FPS" (`SettingsPage.NET_STATS`, off by default) is on and the
  place is free (`ShellHudWiring.refresh`); it takes no touch. `MeasureWiring` reports it (PD-122).
- **How late it is drawn.** `RemotePlayer.Playout` keeps the last 100 differences between arrival and stamp: the smallest
  is the clock offset, and the 95th percentile above it plus 0.05 s is the wait, from 0.075 to 0.25 s (0.15 s until 20
  have come). The wait changes by at most 0.12 s per second up and 0.03 down, at once while the player stands.
  `render_time()` is a function of time, not of `_process`, because the campus is parked while an interior is active
  (PD-049); `PlayerProxy` draws by it too. `tests/support/walk_link_print.gd` prints uneven frames and visible delay
  over seeded links.

The wire nodes hold no rules: server-side signals go to `NetServer` and its helpers, client-side signals are relayed
by `NetClient` as typed signals (`logged_in`, `room_joined`, `chat_received`, `progress_received`, …).

**Server helpers** (`scripts/net/`, `RefCounted` unless the row says otherwise). `NetServer.start()` is the server's
composition root: it creates them and connects their signals, except the helpers that connect their own wire node in
`_init` (`ServerFriends`, `ServerModeration`, …). Three create others: `ServerMatchHub` the match registries
(`ServerMatches`, `ServerBadmintonMatches`, `ServerPoolMatches`, `ServerMatchLobbies`), `ServerMatchLobbies` a
`ServerCourtPair` per court match, `ServerDiscord` the `ServerDiscordRoles`. `ServerRatings` has static functions only.

| Helper | Job |
|---|---|
| `ServerLogin` | Google ID token or dev name → account; one peer per account (a new login takes the session over, NET-07: `NetServer._take_over`); profile save with a strict look check; a saved or joining name may not hold a blocked word or a hidden character (Hangul fillers included), fold to `ChatRules.SYSTEM_NAME` or mix Latin letters with look-alike Cyrillic or Greek ones (`RoomRules.is_allowed_name`, SEC-04); `NetServer` places a joining name that folds like a member's (`RoomRules.is_taken`, which keeps caseless letters apart) in the next shared room (`UIT2`…) and refuses it in a private room, or when every shared room has it, as `RoomRules.Refusal.NAME_TAKEN` |
| `ServerChat` | `ChatRules` (120 chars, over 480 refused unread; a `RateLimit` bucket per account that survives room changes, three at once then one a second; blocked words in `data/chat/blocked_words.txt`, matched on `ChatRules.fold`: no case, diacritics, hidden characters, Cyrillic or Greek look-alikes, dots between letters or stretched letters; `clean` composes Vietnamese marks, keeps at most two combining marks per letter, turns line breaks and wide spaces into one space and drops hidden characters: format, bidi, tag, filler and variation characters), room-only delivery |
| `ServerProgress` | a `GameState` + `QuestTracker` per peer; replays reported quest events that happened near their target (the client sends one only after its first position in a new level) (`SPOTS`: id → level and position, a const table like `NetMovementRules.GATE`; `room_of` set by `NetServer`), saves progress, grants items |
| `ServerScores` | rounds and leaderboards through a `ScoreGame` per game ID (PD-056) |
| `ServerDaily` | the day's challenges and the daily title (PD-070); `published` holds the pools of the admin page, each from its day on (PD-125) |
| `ServerPiano` | relays a pianist's session and notes to the room members in the same level |
| `ServerPianoDuet` | pairs two members of a level for Song tấu (PD-095, section 7); nothing is scored or stored |
| `ServerMatches` | online versus lobbies and matches, one `ServerMatch` per court, ticked on `physics_frame`; an invited member may open its lobby away from the court (PD-083) |
| `ServerBadmintonMatches` | online badminton lobbies and matches (PD-101), one `BadmintonServerMatch` per badminton court, ticked on `physics_frame`, over the room's `Badminton` node; saves each match as game `badminton`, unrated; opening a lobby of one game leaves the other's |
| `ServerPoolMatches` | online pool lobbies and matches (PD-103), one `PoolServerMatch` per pool table, over the room's `Pool` node; saves each match as game `pool`, unrated; a player whose connection ends keeps its seat for 45 s and gets it back when its room is ready again (`member_ready`); two accounts that play again at a table take turns to break |
| `ServerMatchLobbies` | Owns private codes, friend invitations, same-court queues, account holds, table tennis and rematch voting (PD-115). A table waits `HOLD` (10 min); a seated player who hides the tab or drops keeps the seat (`away` in the table's state) and gets it back with the room. A private game never awards Elo. |
| `ServerCourtPair` | Runs the basketball, football, pool or badminton simulation for two pre-seated players. Sends game traffic to the matching sport node in each recipient's current room. |
| `ServerMatchHub` | Ticks the registries, enforces exclusive access to courts and accounts and routes room signals, reconnects and departures. Ends the connection of a player who sends no keys for `SILENT_TICKS` (5 s) in a running match other than pool, so that its seat is held. |
| `ServerRatings` | Computes per-game boards and rating changes, then persists both player rows and the match together through `AccountStore.record_match`. |
| `ServerContent` | loads the questions and challenge pools published on the admin page at every start and gives them to `ServerClassroom` and `ServerDaily`; the only writer of `content_revisions` (PD-125) |
| `ServerAdmin` | the admin page's API (PD-125): login, sessions, requests, the audit; off without `--admin-port` and its environment |
| `ServerClassroom` | One authoritative `ClassSession` per room, ticked on physics frames. Holds a dropped seat for up to 30 seconds during play (PD-111). |
| `ServerMaintenance` | the deploy's notice (OPS-03): reads `maintenance.json` beside the database every 5 s, tells each logged-in player once over the announcement channel and pauses `ServerMatchHub` and `ServerClassroom` (no new match or lesson); writes `status.json` (online, matches, lessons) for `deploy/remote/activate.sh` and `status.sh` ([DEPLOYMENT.md](DEPLOYMENT.md) §3) |
| `ServerMeasure` | anonymous measurements (PD-122): one JSON line per visit, written when it ends to `measure/<day>.jsonl` beside the database: seconds to the login, the campus, each step of the first quest and the first game, games started and finished, loading time, median FPS, and median and 95th percentile of the ping (told by `MeasureWiring` as the `measure` kind of `report_quest_event`). No account, name or address; a person's random ID lasts one day and lives in memory only; files go after 90 days. Read by `tools/playtest_report.py` |
| `ServerActivity` | which Vietnam days each account was online, for how many minutes and visits (PD-128): `player_days`, written every 5 minutes. A gap under 30 minutes is the same visit |
| `ServerHealth` | a sample of the server a minute, a line every 5 in `health/<day>.jsonl`, its grouped errors (`ErrorLog`) and the alerts of `HealthRules`, posted by `ServerDiscordFeed.alert` (PD-128) |
| `ServerDrl` | the ĐRL ledger, milestones and graduation (PD-075, PD-076) |
| `ServerFriends` | the only writer of friendships (PD-058); a sender that takes its request back waits `FriendRules.WITHDRAW_COOLDOWN` (120 s) before asking the same player again (SEC-L4) |
| `ServerMeets` | meeting invitations and their states (PD-085, PD-098) |
| `ServerPianoMail` | the only writer of `piano_letters`, the melodies between friends (PD-096) |
| `ServerCleanup` | once an hour, ticked on `physics_frame`: drops the letters older than 14 days, the expired sessions (DATA-04) the handled reports older than 180 days (SEC-L7) and the admin audit older than 180 days (PD-125) |
| `ServerDiscordFeed` | a node, ticked on `physics_frame`, looks once a minute (PD-116): posts the week's leaderboard to a Discord webhook from Monday 08:00 Vietnam time (the last week posted is `meta.discord_feed_week`) and a notice of new reports (`ServerModeration.report_saved`, at most one every five minutes) to another, with a reminder while reports are open (after a start, then once a day from 09:00; `meta.discord_report_day`); payloads come from `DiscordFeedRules`. A 401 or 404 turns that webhook's posts off until a restart; other failures are tried again after 10 minutes. Absent without `DISCORD_FEED_WEBHOOK_URL` / `DISCORD_MOD_WEBHOOK_URL` |
| `ServerModeration` | blocks (no chat, request or invitation across one), reports with the room's chat or a pair's private messages (PD-110); reads the CLI's mutes and bans (PD-084) |
| `ServerDiscord` | Discord account linking (PD-105): link transactions, their generations and limits, the HTTP callback's answer, the owner's status |
| `ServerDiscordRoles` | Huy hiệu Discord (PD-107): the only writer of `discord_role_sync`; seals refresh tokens (`DiscordTokenVault`), pushes role connections, sweeps for changed values |

Pure shared rules: `RoomRules` (shared room `UIT`, which overflows into `UIT2`, `UIT3`… up to 10 when full; private 6-character codes drawn from `Crypto` random bytes (SEC-L4), 20 players, names of 2 to 16
characters; `NetServer` sends an account whose connection ended in a shared room back to it for 30 s while it has a
place, NET-12), `NetMovementRules` (speed cap on submitted positions after the first one, which places the player; the server has no
campus collision; it drops positions that are not finite, keeps campus positions inside the campus frame and counts a
check-in only near Gate A's check),
`LoginRules`, `FriendRules`, `EloRules`, `DiscordRules`, `RateLimit` (token bucket).

**Login (PD-048, PD-100).** On connect the server sends `auth_info`: dev login on or off, the OAuth client ID and a
nonce of its own for this connection (`ServerLogin.greet`, PD-109), which the client hands to Google with the sign-in. On the Web, `GoogleSignInWeb` asks the Google
Identity Services bridge in `web/shell.html` for an ID token (Google's button drawn over the login slot; a key press on
the slot calls `GoogleSignInWeb.prompt()`, Google's account chooser, and the page gives the DOM focus back to the canvas
when the token arrives or the button goes); on Android `AndroidSignIn` asks the plugin of
`android/uiters_signin` (Credential Manager), which the export plugin `addons/uiters_signin` adds to Gradle exports.
A sheet closed by the player leaves the login screen quiet; a sign-in that ends cancelled after the game went out of
sight (Google's full-screen pages to add an account report a cancellation even when one was added) asks the player to
press the button again (`"cancelled_away"`).
`ServerLogin` checks the token with `GoogleIdToken` (RS256 signature, `aud`, expiry, a verified email, the connection's
nonce, used up by a login that succeeds; any Google account) against `GoogleKeys` (Google's JWKS, cached by `max-age`). No call to Google per login. A UIT account
(`GoogleIdToken.is_uit`) has the MSSV of its email (`LoginRules.mssv_from_email`); any other account gets a made-up
`YY99xxxx` (`LoginRules.guest_mssv`) once. Other players never receive an MSSV. A new account goes through the character
creator and then straight into the shared room (`OnlineScreensWiring.enter_first_room`, ONB-02).

**Sessions and logout (PD-088).** After a Google or dev login `ServerLogin` issues a session: 32 random bytes, hex, sent
to that client only (`NetLobby.send_session`); the server keeps only its SHA-256 in `sessions`. A later login of kind `session` (`NetLobby.LOGIN_SESSION`) skips
Google and rotates the token (`AccountStore.rotate_session`, SEC-L2): the client gets a new one through
`send_session`, the old row gets `replaced_by` and stays usable once within `ServerLogin.GRACE_SECONDS` (120 s, for a
reconnect while the new token was in flight), and using the new token deletes it. Every token of a chain keeps the
`created_at` of the Google or dev login that started it and expires 30 days after its last use and at most 90 days
after that login (`SESSION_MAX_DAYS`). An unknown, used or expired token is refused with `SESSION_EXPIRED`. `NetClient` swaps its remembered Google login for the session, so the
automatic reconnect works after the Google token expires. In the shell `SessionWiring` keeps the token in
`LocalSettings` (`session/token`) when `GameShell.persist_session` is on (the Web build), or on Android in the plugin,
encrypted under a Keystore key (`SessionVault`); `OnlineScreensWiring` tries it
on `auth_info`, and `SessionWiring` forgets it when it is refused, except while the account is online elsewhere
or the database does not answer. Next to it `SessionWiring` keeps the last room joined
(`session/room`, forgotten with the token): a login that is not a new account goes back into it without the room
screen (`OnlineScreensWiring.enter`, ONB-02); a refused join opens the room screen with the reason, and so does a join
without the room screen that gets no answer within `ANSWER_SECONDS` (15 s, UI-02). Đăng xuất (Cài đặt, room screen) sends `_logout`:
the server deletes the session, takes the player out of its room as a leave (not a drop, so an emptied private room closes at once) and closes the
connection. Đăng xuất mọi nơi (Cài đặt → Quyền riêng tư, two presses) sends `_logout_everywhere`, which deletes every
session of the account (`ServerLogin.logout_everywhere`) and then logs out the same way. The client does not treat
either as a lost connection, signs Google out
(`GoogleSignInWeb.sign_out`, `AndroidSignIn.sign_out`) and starts a fresh shell via `TitleScreen.enter_game` for login.
Đổi phòng opens the `RoomScreen` over the game with
Quay lại. The server leaves the old room once it accepts the join. The player appears in the next room at the last
position the server accepted, with an empty movement budget and no new first placement (`NetServer._hold_position`,
[NETWORK_DEV.md](NETWORK_DEV.md) §1), so somebody at a court stays there.

**Account deletion (PD-100).** Xóa tài khoản in Cài đặt (asked twice) sends `_delete_account`: `NetServer` takes the
player out and calls `AccountStore.delete_account`, which erases the account's rows in one transaction and empties its
`players` row, kept so that other people's matches and the reports still resolve. The client then returns to the title.
`DeletedAccounts` appends the deletion (account id, SHA-256 of the google_sub, time) to `deleted_accounts.txt` beside the
database; at every start `NetServer` deletes again an account of that file that a restored backup brought back with the
same google_sub (SEC-L6, PD-110).
`web/privacy.html`, linked from the login screen and Cài đặt (`PrivacyPage`), tells players what is kept. Deletion also
removes the Discord link and ends any link in progress (PD-105). `web/credits.html` (`CreditsPage`, linked from
Cài đặt → Quyền riêng tư → Ghi công) credits Godot, the fonts, the music and the sounds; both Web
presets ship the same licence files (`tools/validate_repo.py`).

**Discord account linking (PD-105).** Cài đặt → Liên kết shows Google (the primary account) and Discord. The server
holds the secret and talks to Discord; the client only opens Discord's page in the browser:

```mermaid
sequenceDiagram
    participant C as Client (DiscordWiring)
    participant S as Game server (ServerDiscord)
    participant B as Browser tab
    participant D as Discord
    participant H as Caddy → HttpCallbackServer :9081
    C->>S: _discord_link()
    S->>S: new state + PKCE verifier, generation of the account, one-time start id
    S->>C: _discord_link_url(start URL, op)
    C->>B: OS.shell_open(start URL)
    B->>H: GET /api/auth/discord/start?t=id
    H->>B: "Liên kết Discord với tài khoản <name>", Tiếp tục
    B->>H: POST start (same origin)
    H->>B: 303 to Discord + cookie uiters_discord
    B->>D: authorize (identify, code_challenge S256, prompt=consent)
    D->>B: redirect to /api/auth/discord/callback?code&state
    B->>H: GET callback (with the cookie)
    H->>S: callback_received(query, ip, cookies, reply)
    S->>S: remove state; check expiry, cookie, generation, session, account
    S->>C: _discord_status(processing)
    S->>D: POST /oauth2/token (code, verifier, secret)
    S->>D: GET /users/@me, then revoke the token
    S->>S: check again, then UPSERT discord_links
    S->>C: _discord_status(linked, op)
    H->>B: branded page: "Đã liên kết @name", back to the game tab
```

- **Door.** `NetServer` opens `HttpCallbackServer` when `--http-port` is given and wires `start_received` to
  `ServerDiscord.handle_start` and `callback_received` to `ServerDiscord.handle_callback`; `error_page` renders
  `DiscordCallbackPage`. One request per connection (8 KB head, a form body of at most 1 KB on the start POST only,
  5 s), 32 connections at most, an answer within 25 s, then the connection closes.
- **Browser binding (SEC-M7).** The game gets a start URL on the redirect URI's origin with a one-time id (120 s). Its
  GET shows a confirmation page naming the in-game account and uses nothing up; the page's Tiếp tục POST, accepted only
  from the same origin (`Sec-Fetch-Site`, else `Origin`), uses the id up, sets the `uiters_discord` cookie (32 random
  bytes; the transaction keeps its SHA-256; `Path=/api/auth/discord`, HttpOnly, SameSite=Lax, Secure when the redirect
  is https) and answers 303 to Discord. A callback without the matching cookie is refused as `WRONG_BROWSER` and writes
  nothing. The success page names the in-game account. Starts and callbacks have separate limits: per address
  (`ServerDiscord.ip_key`: IPv6 by its /64) 80 at once, then 30 a minute; for the server 300 at once, then 5 a second. The
  address is checked first.
- **Transactions.** One per account in memory, keyed by the SHA-256 of `state`, 10 minutes. A request, Hủy, Ngắt kết
  nối, logout and deletion raise the account's generation; a callback whose generation, session or account no longer
  matches is refused before and after Discord answers, so a late callback never writes. 4 Discord exchanges run at once.
- **Status.** `_discord_status` (JSON: `enabled`, `linked`, `username`, `display_name`, `visible`, `pending`, `event`,
  `op`, `refusal`) goes to the owner's peer at login and when an operation ends; no other payload carries Discord data.
  `DiscordLinkState` turns it into the row (and one toast for this client's own op only).
- **Who sees it (PR 2).** Thẻ SV's Discord row (`WardrobeScreen.show_discord`, from `DiscordLinkState.profile_view()`)
  has a Bạn bè thấy Bật/Tắt pair that sends `_discord_visibility` (`ServerDiscord.set_visible`), or Liên kết, which
  opens Cài đặt › Liên kết. A friend's mini card gets `discord: "@username"` (`ServerDiscord.shown_to_friends`) with a
  Chép button; anyone who is not an accepted friend never gets the key. `DiscordWiring` also opens the community invite
  from Bạn bè's Mở Discord; the title screen's Discord button (`UiMenuButton.mark`) opens it itself.
- **Off.** Without `DISCORD_LINK_ENABLED=1` and a valid configuration (`NetConfig.discord_config`) the status says
  `enabled: false`, the row is greyed and the callback answers 503; nothing else changes.
- **Logs.** One JSON line per operation (`discord_link`, `result`, `ms`) and a counter line every 10 minutes; never a
  code, state, verifier, token, secret or Discord ID. An error Discord sends back is logged by name (`discord_error`).
- **Huy hiệu Discord (PD-107).** With `DISCORD_TOKEN_KEY` set, the status adds `roles_available` (linked) and `roles`
  (the card has no row for them; the link's toast names them). A link asks for `identify role_connections.write` at once, so one
  consent links and turns the badges on; the start page says what Discord will receive. That authorize URL carries no
  PKCE: Discord answers `invalid_scope` to the badge scope with a `code_challenge`. If it still answers `invalid_scope`,
  the callback answers 303 to a new authorize URL for `identify` alone (with PKCE, same cookie) and the link goes on
  without badges. The badges end with Ngắt kết nối, and a player linked before gets
  them by linking again. The old `_discord_roles(on)` RPC was removed in `NetProtocol.VERSION` 35 (PD-082);
  `ServerDiscord.request_roles()` remains only as an internal helper for tests (`badges_only`: the callback must bring
  the linked Discord account, else `WRONG_ACCOUNT`).
  The refresh token is not revoked: `ServerDiscordRoles` seals it (`DiscordTokenVault`:
  AES-256-CBC + HMAC-SHA256 under keys derived from the env key, `key_id` names the key) into `discord_role_sync` and
  pushes at once. Every 60 s it reads up to 20 rows not looked at for 10 minutes (`checked_at`) and pushes those whose
  `DiscordRules.role_values` changed (`year`, `graduated`, `drl`, `best_elo`, `first_played`; ĐRL alone at most once a
  day), 2 at a time: refresh grant, then the rotated token is sealed back (never into a row that was removed meanwhile:
  it is revoked instead), then `PUT /users/@me/applications/{id}/role-connection`. An older app's Tắt, Ngắt
  kết nối and account deletion remove the row first, then push an empty connection and revoke the grant. A refresh
  that Discord answers with `invalid_grant` (the member removed the app) turns the row off and tells the owner. When Discord
  refuses the app's credentials instead, every row stays and pushes pause for `CREDENTIALS_PAUSE` (60 minutes) or until a
  restart. Logs say `discord_roles` and the
  outcome only. The five metadata records are registered by `tools/discord/role_metadata.mjs` on the
  `DISCORD_CLIENT_ID` application (not the community bot's).

**Friends (PD-058).** `NetFriends` carries list, request, answer and removal RPCs; `ServerFriends` applies
`FriendRules` (50 friends, 10 pending requests each way) with rate limits; `FriendsWiring` fills the Bạn bè tab and
the invite list of the versus lobby. A request from the tab or from a `MiniCard` goes through `FriendsWiring.request`: the
notice that it was sent, and the emptied name field, wait for the server's list that holds it; a refusal shows only its reason.

**Moderation (PD-084).** `NetFriends` also carries `_block` and `_report` (a room member, by peer) and `_unblock`
(by account); `ServerModeration` saves them, caches each account's block ties and gives `ServerChat`, `ServerFriends`,
`ServerMeets`, `ServerMatches` and `ServerPiano` the check. A block also ends what waits between the two
(`ServerModeration.cut`, set by `NetServer`: meeting and match invitations, and a walk under way; PD-099). `ServerChat` keeps each room's latest 50 lines for reports, as said (cleaned, before the word filter: SEC-L7). `_report_whispers(account, reason)` (PD-110, protocol 25) reports the private messages of a friend, a player with a request between the two, a blocked player or one whispered with in the last hour: the report takes the pair's latest 30 private messages that `ServerFriends` keeps in memory (`whispers_between`, an hour after the last one) and is saved with the room `ModerationRules.WHISPER_ROOM`, under the same rate, merge and open-report rules. The owner works on the live
database with `ModerationCli`, run by the server binary itself: `-- --db <file> --mod <command>` makes `NetServer`
hand over to `ModerationCli.main` and quit before listening (an exported build ignores `--script`); on the VPS
`deploy/ctl.sh mod <command>`: `reports`, `done`, `find`, `mute`/`unmute` (hours), `ban`/`unban` (days), `rename` (back to "Sinh viên <id>"), `wipe-scores <account> [game]` (its `scores` and `ratings` rows), `discord-feed` and `discord-status` (print only). `ServerModeration.tick` reads the online players' bans every 60 s and has `NetServer._end_banned` tell a banned peer, clean it up at once and close its connection 2 s later (as a takeover, NET-07); until then `ServerFriends`, `ServerMeets` and `ServerMatches` refuse its invitations (`is_banned`). A report of the same pair within 10 minutes joins the open row; a reporter has at most 10 open reports (OPS-02), then is refused with `FriendRules.Refusal.TOO_MANY_REPORTS`. `wipe-scores` that finds no row exits 1 and says so. On the
client the `MiniCard` has Ẩn tin, Chặn (pressed twice) and Báo cáo (three reasons) behind its "···" button; `ChatWiring` drops the chat of
hidden peers until the next room; the Bạn bè tab lists the blocked players with Báo cáo and Bỏ chặn, and a picked friend's
buttons end with Báo cáo; there Báo cáo shows the three reasons and Hủy in the row (`FriendsPage.report_requested` →
`FriendsWiring` → `NetFriends.report_whispers`).

**What a locked player is told (OPS-02).** `ServerModeration.tell_ban` sends an `AccountLock` (end, reason code, account, the
server's time) as the friends channel's event `banned`, which older clients ignore: `ServerLogin` calls it just before it refuses
a login with `BANNED`, `NetServer._end_banned` before it ends an online player's play. It is information only; the refusal and
the close never depend on it, and only a login that proved the account gets it. The reason is one of the codes of
`AccountLock.REASONS`, kept in the ban's audit row (`detail.why`, read by `AccountStore.ban_code`); the admins' own words, the
reports and the reporters are never sent. After `AUDIT_KEEP_SECONDS` a longer ban has no reason left to show. `NetClient` answers
with `account_locked` once its connection is closed (no `connection_lost`, nothing to resume); `OnlineScreensWiring` then forgets the
remembered login and opens `LockedScreen` over everything.

**Admin page (PD-125).** `game/web/admin` (plain HTML, CSS, JS) calls `/api/admin/<request>` on `AdminHttpServer`
(`--admin-port`), which hands the request to `ServerAdmin.handle` and writes its answer. Pages: overview, reports,
players, server health; growth, retention, journey, games, community (PD-128); questions, daily challenges, audit. `lib.js` holds what
needs no page (`tests/web_admin.mjs`), `dom.js` the building blocks, `charts.js` the SVG charts, `numbers.js` the pages of PD-128;
`admin.js` starts with the three rules that keep unsaved text. A new file must be copied by `deploy/build.sh` (`tests/test_admin_page.py`).
- Every good answer carries `waiting` (`reports`, `draft`, `alerts`; null when the database is busy) for the numbers in the menu. A
  request renews the session, which must end after 30 idle minutes; only `live`, asked for every 20 s while the page is visible, does not.
- `ServerAnalytics.routes()` answers the pages of numbers (PD-128, [ANALYTICS.md](ANALYTICS.md)): counts for at most 90 Vietnam days, one query a frame,
  one route at a time, files on a worker thread, kept 2 minutes. A part the database could not answer is null, never 0.
- `NetServer._start_admin` wires it; `NetConfig.admin_config` reads `ADMIN_GOOGLE_CLIENT_ID`, `ADMIN_ORIGIN` and
  `ADMIN_GOOGLE_SUB_HASHES`. `--admin-dev` (debug builds only) skips Google and listens on 127.0.0.1.
- A change goes through `AccountStore.audited(actor, action, target, reason, detail, at, work)`: the work and its
  `admin_audit` row are one transaction. What reaches a player (closing the connection, logging out, new content)
  happens after it is saved. A ban from the page is immediate; one from the CLI takes up to 60 s.
- `mute`, `ban` and `report_done` take the reports they close, all of one player, in the same `audited` call. A report closed
  already is skipped, so a request whose answer was lost can be sent again.
- An account whose hash is in the list cannot be banned from the page. No answer holds a `google_sub` or a whole MSSV.
- `ServerContent.load_published` runs in `NetServer.start` whatever the admin configuration. Questions: `QuestionBank.from_texts`
  builds the bank, `ServerClassroom.set_bank` passes it to every `ClassSession`, and a lesson under way keeps the
  questions it drew. `ServerContent.differences` compares the draft with the bank in use (`changes` counts it); a draft without a
  difference is dropped, and `question_revert` takes one question back. Daily challenges: `ServerDaily.pool_of(day)`.
- These scripts and the ones of PD-128 are in every client preset's `exclude_filter` (`tests/test_export_presets.py`).

**Greetings.** No RPC of their own. The client says `ChatRules.greeting_to(name)` ("Chào An!") through `ChatWiring.say`, so
the server's rate, mutes, filter and blocks apply as to any room line. `ServerChat` recognises a line that greets a member
of the room, remembers the first one of the Vietnam day per pair of accounts (`greeting`, in memory only: a restart
forgets the day's) and `NetServer` tells the member greeted with the `NetFriends` event `"greeted"`; an older client
ignores that kind. The profile card carries `greeting` (`ChatRules.Greeting`: CLOSED across a block, OPEN, SAID, HEARD,
MET). `NewsWiring` (PX-31) fills the page the campus notice boards open (`LevelFacade.news_boards`, `NewsView`) from the leaderboards the server
already sends (`request_board`), today's `DailyShot` twist and the running event. `TipWiring` (PX-10) shows a tip once each on this device: a player's card, Đi nhanh, the room chat. On the client `GreetWiring` (shell) picks whom to offer within 48 px: whoever greeted first, then the nearest,
never a hidden peer. It asks for the profile of someone who comes near and keeps the answer 60 s, at most one question a
second; `PlayerCardWiring` ignores those answers. Its `GreetOffer`, a child of each level's player, puts the offer in
`InteractionDetector.fallback`, which takes the focus only while nothing is in reach. `ChatWiring` shows only "Chào!" in the bubble.

**Meeting invitations (PD-085, PD-098).** The `MiniCard`'s Rủ chơi sends `NetFriends.meet(peer, spot)` (places in
`MeetRules`); `ServerMeets` gives every invitation an id and an end (120 s, at most five waiting per player, none
replacing another's) and tells both players each `MeetRules.State` (`NetFriends.meet_changed`). On the client
`MeetWiring` (shell) keeps them in `MeetInbox` with the basketball invitations: `InviteCard` shows one at a time while
exploring, the Bạn bè tab lists them, and `InviteBadge` counts them over a minigame or a dialogue. Only the server's
ACCEPTED starts the walk: `MeetWiring` points `GuidanceWiring.set_meet_target` at the play spot or the inviter (their `LevelPresence` stand-in on a shared
floor) until the player arrives, cancels or the inviter leaves. `MeetWiring.place_of` works the place out from the level the player is in: in another
level it is the door or stair towards it (`LevelFacade.exit_to`, from the inviter's replicated `level_id`, or out to the
campus for a play spot), again every 0.5 s and on each level load. The profile card carries `common` (same major, same
cohort).

**Private messages (PD-086).** `NetFriends.whisper(account, text, id)` → `ServerFriends.whisper` (friends only, no block,
any room) checks the text with `ServerChat.screen` and sends `WHISPER_IN` to the friend and `WHISPER_OUT` back;
`ChatWiring` writes them in that friend's conversation. Nhắn riêng in the Bạn bè tab or on a friend's `MiniCard` opens
`ChatPanel.start_whisper`; `FriendsWiring` puts a dot on the Bạn bè tab while requests wait.

**Conversations and confirmed sending (PD-097).** `ChatPanel` shows one conversation of its `ChatConversations` at a time
(the room, or a friend by account id), each with its own lines, unread count and draft. `ChatWiring` puts every message
the player sends in its `ChatOutbox` under a random number, sends it, and clears it when the server's copy comes back
(`NetClient.chat_confirmed`, `WHISPER_OUT`); a refusal, a lost connection or 5 s without an answer leaves it as "Chưa
gửi". `ServerChat.already_sent` recognises a number sent again and only confirms it.

**Emoji.** `twemoji_upl.ttf`, a colour subset built by `game/art_source/ui_font_emoji_v01/make_emoji_font.py`, is the
fallback of the body fonts in `ui_theme.tres`. `ChatEmoji.PICKER` is the chat box's drawer. `ChatRules.fit` cuts a line
at 120 code points without splitting an emoji; it is written out because the Web build lacks the TextServer's ICU data.

**Free seats (PD-087).** `LevelFacade.bench_seats` exposes each level's `BenchSeats`. The scene lists furniture
(including the forecourt `PropRow`). `BenchPlaces` derives slot offsets, facing and exit direction. The server uses
`data/net/bench_places.tres` for the corresponding anchors. Update the resource when moving or renaming furniture.
`bench_seats_test` compares every slot against the loaded scenes and checks focus and collision at each exit.

Offline seating is immediate. Online, `NetClient.request_seat` sends a level-qualified slot and request number to
`NetRoom._submit_bench`. The server checks membership, level, distance (32 px), and room occupancy before assigning
`RemotePlayer.bench_id` and pinning the member at the slot. The matching `_bench_answer` seats the local player or
displays a refusal. Movement cancels even pending requests. An empty slot releases only the matching request.
Travel, room changes and disconnects clear the claim before saving the standing position. `PlayerProxy` shows
the pose indoors. `ChatWiring` doubles bubble duration for seated neighbors within 40 px on the same level.

**Scores (PD-056).** A client opens a round (`NetClient.open_round`) when it starts and sends its summary
(`finish_round`) when it ends. `ServerScores` accepts it only for an open round at that place, long enough, and that
its `ScoreGame` (`scripts/net/score_games/`) finds plausible (`is_possible`, then `fits_play` with the round's measured
length and the piano notes the client sent while it was open, which reach `ServerScores.notes_heard` only through
`ServerPiano.notes` (room, batch size, a rate limit whose burst `ROUND_BURST` takes what a stalled link held back; the
relay to the listeners keeps the small `BURST`) and only when their song time is not ahead of the round's time
on the server clock, `PianoScoreGame.notes_on_time`, `NOTE_LEAD_MS` 1.5 s plus 1 s), then saves and rewards what
`ScoreGame.recount` returns (PD-108): the client's summary for most games, and for `ShootoutScoreGame` the server's
own count, `ShootoutRules.replay` of the summary's `throws` with the shared basketball core; a summary over
`SUMMARY_MAX` (16 KB) is refused unread. Games: `ShootoutScoreGame`, `PianoScoreGame` (variant: song and
difficulty; a play below `PianoParams.min_counted_accuracy` is refused), `NpcMatchScoreGame` (`versus_npc`, `football_npc`; the winner must match the score, pool exempt, and statistics
names are 1–24 characters of `[a-z0-9_]`), `BadmintonScoreGame` (`badminton_npc`), `PoolScoreGame` (`pool_npc`), `PingpongScoreGame`
(`pingpong_npc`) and
`ClassroomScoreGame` (saved by the server itself, weekly personal bests for the hot seat). An open round belongs to the account: when its
connection ends it waits `RESUME_SECONDS` (60 s) for the same account to log in again (`ServerScores.resume`), and a
summary sent later finds none (`NO_ROUND`, "mất kết nối giữa lượt"). On the client `MinigamesWiring` pauses the screen
on show when the connection is lost, as leaving the window does (NET-06). A board also names the friend just ahead of the
player's best (`rival`, `AccountStore.friend_ahead`); the Ném bóng and piano boards show it (`BoardRival`, which also builds
their lines and those of the versus result). A peer's
board requests pass a `RateLimit` bucket (three at once, then one a second); one over the limit runs no query and is
answered with the last board sent to the peer for that game, variant and place, or an empty board
(`ServerScores.empty_board`), so a screen waiting for its board (the classroom's Sổ điểm) always gets one. Accepted rounds may grant items through
`ServerProgress.grant` and feed the ĐRL ledger (`round_recorded`). A round the database cannot write is answered
as a refused one (`Refusal.NOT_SAVED`): no item, no signal, and the round stays open, so Thử lại can send it again. A
summary sent again after it was saved gets the same answer for `RESUME_SECONDS` and is not saved twice. The save answer also carries the details of the
player's round before it (`previous`, `AccountStore.last_detail`; the Ném bóng result shows "Lượt trước").

**Database.** `AccountStore` (`scripts/net/account_store.gd`) is the only class that touches SQLite;
`SCHEMA_VERSION` is **13**, and `open()` migrates older files in place. Tables: `meta`, `players` (incl.
`avatar_json`, `progress_json`, `mssv`, `drl_total`, `last_login`, `chat_muted_until`, `banned_until`), `scores`,
`ratings`, `matches`, `match_players`, `friendships`, `drl_events`, `blocks`, `reports`, `sessions` (token hash, player,
created, expiry, `replaced_by`), `piano_letters`, `discord_links` (one per player, `discord_user_id` UNIQUE, written by UPSERT; PD-105),
`discord_role_sync` (Huy hiệu Discord: a sealed refresh token per opted-in player, what was last sent; PD-107), `admin_audit` (every moderation or content change of the admin page and the CLI) and `content_revisions` (published questions and challenge pools, and the questions' draft; PD-125) and `player_days` (one row for an account and a day online; PD-128). Multi-row writes go through `transaction()`.
`open()` turns on `PRAGMA secure_delete`, so deleted rows (a deleted account's name and student number) are overwritten in the file.
Besides the per-game indexes of `scores` (`scores_by_game`, `scores_by_song`), `open()` keeps per-player lookup indexes
(PERF-06): `scores_by_player`, `sessions_by_player`, `sessions_by_replaced`, `friendships_by_a`, `friendships_by_b` and
`match_players_by_player`, so a player's rounds, sessions, friends and rated meetings are read without scanning a table
(`auth_test` checks the query plans). Only indexes: the schema version does not change.
A query waits up to `BUSY_TIMEOUT_MS` (200 ms, `PRAGMA busy_timeout`) for a lock another connection holds; a
round, profile, progress, friend or report write that still fails logs a warning naming it (DATA-05). A login whose
account or session cannot be read or created is refused with `NO_DATABASE`. `open()` is false for a file it cannot read
and write, and the server then ends with exit code 1 before it listens, so that Docker starts it again.

**Online 1v1 (PD-115).** `MatchLobbyWiring` opens `MatchLobby` from a sport, Friends, `MeetInbox` or a Web link.
`GameShell` holds a validated code through login and onboarding; a page opened with a match link goes straight to the
shared room (`OnlineScreensWiring.to_match`), one opened with `#room=` to that room. The server checks the host at
the court and uses one code space across sports. Same-court games have no code and require both players there.
The server revokes invitations when a friend becomes busy, declines, is blocked or the code changes. Neither
guest nor host switches campus rooms. The sport's start message takes control from the shared page. A late start after leaving is ignored.
The two players can vote for a rematch within 60 seconds. Table tennis and football request the same-court friendly
queue directly from `Đấu tại chỗ`. `MatchLobby` presents the two seats through scenes that inherit `VersusLobby`.
Football also shows the lobby countdown and its existing warm-up action beside the seats. The code page handles
private rooms, ranked play and the Elo board. See [NETWORK_DEV.md](NETWORK_DEV.md) §5d.

**Head football (PD-115, PD-123).** `ServerCourtPair` runs `FootballServerMatch` on the server at 60 Hz. The player's
`NetRoom/Football` channel carries a sequence number, the last server tick seen and a packed pair of round ID and
button mask. The server queues each seat's masks by sequence number and plays one per tick; a snapshot acknowledges
the last one **played**. With none waiting it holds the last keys for 12 ticks (`HOLD_TICKS`), then the player stands.
Masks that come late with just the keys held for them are not played twice; the snapshot carries how many ticks were
held, so the client replays only what is left. A burst longer than `QUEUE_LIMIT` (6) drops the oldest masks but keeps
their presses, and a queue that never empties is shortened every `DRAIN_TICKS`. `FootballSnapshot` sends state
and contact events every three ticks to the two seats. `FootballMatchClient` predicts its own player, replays up to
30 unacknowledged masks and interpolates the opponent and ball. A correction of the own player moves `sim` at once;
`own_offset` keeps the drawing where it was and fades (draw only, as in badminton). The `%OnlineChip` shows
`delay_ms()` or "Mạng nghẽn", measured as in basketball. Only the server decides goals, time and results.
A dropped seat freezes the match for up to 30 seconds per drop and 60 seconds total per player. Resuming takes two
seconds. `FootballStats` counts the same moves and contacts for server matches and local matches against the computer.

**Five-a-side football.** At the pitch, co-op and local 2v2 use the existing `NetRoom/Football` open and
ready methods. The server checks proximity and room membership for every local seat. For private 2v2,
`MatchLobbyWiring` uses the existing football CREATE request with target 4. `ServerMatchLobbies` reserves
the host's pitch and uses four ready and away flags. The host starts once all four seats are present and
ready. The first two seats play red. In co-op, white is controlled by the CPU at the host's difficulty.
All formats run through `FivesServerMatch`. `ServerMatchHub` routes private match events through each
participant's own campus room. The round number scopes input.
It keeps movement for up to 12 ticks and merges button presses received between ticks. Every third tick
it sends a `FivesSnapshot` to each connected seat. `FivesClient` predicts local movement for up to 12 ticks,
reconciles acknowledged commands and interpolates other runners and the ball. A disconnected account has
30 seconds of cumulative grace. The match waits until all participants reconnect or one runs out of time.
A deliberate departure cancels play. The table releases all seats at full time and sends scores directly
to each participant. This friendly has no rating, result write or reward.

**Basketball.** `ServerMatch` (`scripts/minigames/basketball/net/`) runs
`MatchSim` at 60 Hz, sends a snapshot every 3 ticks (20 Hz) and keeps a dropped seat for 30 s (`REJOIN_TICKS`).
`MatchClient` predicts the local athlete (run, jump and shot meter, `MatchSim.predict`), interpolates the rest 100 ms
behind, holds each event until the tick on show, and resends recent Intents (PD-055). `Intent.CANCEL` says the player
lost the keys (focus, menu, stalled link), which is not a release: a held shot comes down. After a stall `ServerMatch`
drains its Intent queue without losing a press. A match whose two people are both gone is cancelled and not saved; a
match the database refused is sent with `saved: false` and no Elo.
Rated matches change Elo independently for `basketball_versus`, `football`, `badminton`, `pool` and `pingpong`.
A draw (`winner == -1`) scores 0.5 for both teams and increments neither wins nor losses. The existing
`friend_1v1` mode stays on disk. The server sets `rated` from the lobby rules. For the same opponents in the same sport over the last 24 h,
K halves for each such match (`EloRules.repeat_k`, counted by `AccountStore.rated_meetings` before the match is saved; SEC-L5). In-match chat is the room chat (PD-054).

Tests: `net_test`, `net_rooms_test`, `room_screen_test`, `session_test`, `chat_test`, `chat_panel_test`, `bubble_layout_test`, `auth_test`,
`login_screen_test`, `connection_screen_test`, `progress_test`, `scores_test`, `friends_test`, `friends_page_test`,
`moderation_test`, `meet_test`, `net_protocol_test`, `whisper_test`, `bench_seats_test`,
`match_lobbies_test`, `elo_test`, `versus_netcode_test`, `versus_online_test`, `piano_relay_test`, `remote_sync_test`,
`connection_wiring_test`, `net_abuse_test`, `net_anti_cheat_test`, `fuzz_server_test`, `social_privacy_test`,
`discord_link_test`, `discord_roles_test`, `discord_feed_test`, `admin_test`, `admin_content_test`, `measure_test`.

## 4. Campus

**Generated scenes (PD-004).** Built offline by CLIs under `scripts/campus/`; never hand-edit or editor-save them.

| Scene (`scenes/campus/`) | Built by | Role |
|---|---|---|
| `Campus2DPrototype.tscn` | `campus_reimport_cli.gd` (`CampusLayoutImporter`, `CampusCoordinateConverter`, `CampusSceneBuilder`) | Phase 02 review scene; collision source; in no export |
| `GatePixelArtDemo.tscn` | `gate_demo_cli.gd` (`GateDemoBuilder`) | Phase 03 gate demo, build input; in no export |
| `CampusPixelArt.tscn` | `campus_pixel_cli.gd` (`CampusPixelBuilder`) | the full pixel-art campus |
| `CampusGroundV02.tscn` | `campus_ground_v02_cli.gd` | display-only polygon ground overlay (PD-031): one `Polygon2D` for each run of outlines with the same surface. `CampusGroundV02Builder.pieces(layer)` lists the outlines; to hide one, name it in `hidden_pieces` of `data/campus/ground_v02_surfaces.json` and rebuild |
| `data/campus/campus_map_shapes.tres` | `campus_map_cli.gd` | the campus map's triangles and names (`CampusMapShapes`, PERF-06) |

Each CLI has a read-only check (`-- --check`, or `-- --dry-run` for the re-import) that CI runs. Inputs are the
hash-pinned Phase 01 export in `data/campus_3d/` and `gate_demo_conversion.tres`. The tileset, building sprite data and
Phase 03 PNGs come from `tools/art/render_phase03_art.py`; `docs/campus/UIT_LANDMARKS.json` and `UIT_BLUEPRINT.png`
from `tools/build_uit_campus.py`. The layout workflow is in `docs/campus/LAYOUT_WORKFLOW.md`.

**Campus level.** `scenes/main/main.tscn` inherits `CampusPixelArt.tscn` (root script `campus_pixel_art.gd`) and adds
only hand-owned level content: the building art sets `ToaA`, `ToaB`, `ToaE`, `ToaC`, `LinkCE`, `ToaD`, `NhaAn`, `CafeVoi`,
`GateFrontage`, `GateBArtSet`, `ToaAForecourt`, `Boundary` and `Landscape`; ground overlays (`CampusGroundV02` with road/paver/verge/kerb layers hidden while preserving `Lawn`, `PilotRoadRemasterGround`, `CampusRoadRemasterGround`, boundary, gate B apron, Tòa A forecourt, flag-yard and pitch grounds, court markings, `GateStreet`); `Locations`, `NPCs`, `GateA` (checkpoint and stone sign); `NetLobby`; the doors `ToaADoor`, `ToaABackDoor` (PD-092), `ToaCClassroomDoor`, `ToaCCafeDoor`, `ToaCBackDoor`, `ToaCTowerBDoor`, `ToaBFrontDoor` and `ToaBBackDoor` (both `O`/click, PD-091); `BasketballCourts`, `BadmintonCourts` and `FootballPitch` (minigame entries);
`Spawns`; `LevelFacade`; and `BuildingOcclusion`. The campus map (`CampusPixelMap`, `HUD/CampusMap`) and the
inspection `Camera2D` come from the generated scene. No gameplay HUD lives in the level: it is in the shell.

`CampusGroundV02Builder` keeps the base `Lawn` polygons and coordinate reference. On top (`z_index = -48`), the
display-only CAD remasters `scenes/world/pilot_road_remaster_ground.tscn` (`game/art_source/uit_pilot_road_v03/build_pilot_road_scene.py`, Phase 2B.3A) and
`scenes/world/campus_road_remaster_ground.tscn` (`game/art_source/uit_campus_road_v03/build_campus_road_scene.py`, Phase 2B.3B, 4 spatial sectors) render world-locked `uit_asphalt_v03.png` carriageways, `uit_paver_v03.png` sidewalks/plazas, `uit_grass_v02.png` interior lawn cutouts, and 3/4-view shaded stone kerbs with `20 px` radial joints (`Textures` & zero collision).
The road generator reconstructs each named paving and lawn outline from the polygon indices and piece names of each CampusGroundV02 run in draw order. The CafeVoi and Toa C aprons clip their props atlases to keep legacy paving off the campus paths. The road surface continues through the Gate B checkpoint to the external lane. Sidewalks end at the checkpoint plaza, at the Gate A jambs and on either side of the east sports spur. The two diagonal Toa A approaches are visual paving only. The west path joins the entrance branch with a grass gap along the road. Only the kerb wraps around the sports road endpoint.
Hand-owned exterior ground overlays (`football_pitch.tscn`, `toa_b_stage_court.tscn`, `gate_b_apron.tscn`, `san_co_ground.tscn`, `parking_ground.tscn`, `toa_a_forecourt.tscn`, and the north and west paths under `NhaAn/Apron`) align to `uit_paver_v03.png` / `uit_asphalt_v03.png`.

`World/Landscape/Lawns` also holds `PropRow` tree rows along the marked grass-plot boundaries. The lawns are open: the
player walks across the grass, and only trunks, props and the map edge (`World/Boundary/Blocker`) stop them. The rows are open lines, not hedges: trees stand about 64 px apart, at least 48 px from a tree
of another row and 40 px from a single lawn tree, so a row stops short of a join. Tree roots avoid
paved surfaces and courts. The
`World/Boundary/Trees` rows stand on the lawn, off the edge road and its verge (`campus_boundary_test.gd`).
The campus camera trims the lawn beyond the east row and follows the sloping west and northeast rows
in whole pixels. The map and server retain the full `demo_area`. Over the whole campus, generated trees included, two trees
stand at least 24 px apart and none stands on a road or its kerb (`landscape_test.gd`); a generated tree that breaks
this is hidden by an override in `main.tscn`. The hand-owned level supplies these, not a generated scene.
`landscape_test` and `campus_boundary_test` check their placement and accessibility.

`World/Landscape/Parking` (y-sorted) is the motorbike parking: `Marks` (z -2 ground decals: lane dashes, arrows, bay
lines), `Gate1` (lit reader), `Gate2` (retired reader only), `Lane` (`L1`…`L4` and the shade net `Net`, z 1, no fade), `Hall`, `HallBikes`, `SouthStrip`
and `RoadSide` (barrier lines and the two fee machines). Reader states are visual only. Its prop scenes are in `scenes/campus/parking/`: sheds are a
`StaticBody2D` with 3×3 post footprints and a `CanopyFade/Roof` at z 1 (every parking `CanopyFade` is listed in
`BuildingOcclusion.canopies`); the strip's long roof is five segments of one repeating sheet
(`parking_strip_roof.tscn`, with `parking_strip_roof_west.tscn` and `_east.tscn` carrying the end outline), each
fading on its own. Parked bikes are plain `Sprite2D`s in `main.tscn` (regions of the
`uit_parking_bikes_v02` atlas), one `StaticBody2D` per row or run carrying all its sprites and a footprint per run of
bays, and a barrier line is one body with a repeated sprite, so the parking stays within a node and body budget. The bend of the west road,
the strip's straight pad and the hall's apron are the display-only overlay `scenes/world/parking_ground.tscn` (z -48,
before the badminton markings), and
`World/Boundary/WestBank` draws the bank, railing and wall outside the west blocker with no bodies.
`parking_area_test` checks the structure, the fades, reachability and the budgets.

**World facade (PD-003).** `CampusLocations` (`World/Locations`) gives gameplay stable `loc_*` IDs instead of builder
node paths. Its children are `LocationTrigger` areas, each with a `CampusLocation` resource (`data/locations/*.tres`)
holding identity evidence, album data and whether the placement is verified ([CAMPUS_REFERENCE.md](CAMPUS_REFERENCE.md)).
Everything else the shell needs goes through `LevelFacade`.

**Tòa B stage court.** The hand-owned `scenes/world/toa_b_stage_court.tscn` is instanced under `World/ToaB` at the
center of the building arc. A display-only `GroundOverlay` (`z_index = -48`) above `CampusGroundV02` shapes the
surrounding north and east lawns, bench terrace aprons and the paved east-south-east plaza/walkway to `LinkCE`
without altering generated ground geometry (PD-031). A circular court follows the offset stage using the model footprint and joins the
existing east sidewalk. Eight continuous treads fan from the circular paving out to the building arc, with even spacing
along each cross-section. The stage's planted rim
wraps around its north and east sides and uses a separate collision footprint.
The nine benches flank the north-east walkway mouth along the circular paving edge (`r ~ 113 px`) and use the campus `BenchSeats` wiring (PD-087).

**Y-sort and occlusion.** `World` sorts the player, NPCs, trees, props and building uppers by Y.
On the C–E terrace, umbrella tops and the five planter tree crowns draw above actors. Poles, trunks and the
individual pots sort with actors, with each pot's sprite pivot just behind its trunk inside the existing footprint.
Buildings are split into a base layer under the player and Y-sorted upper slices (PD-024…PD-030, PD-118). Walk-under
roofs sit at `z_index = 1` and fade through `CanopyFade` (PD-027). `BuildingOcclusionController`
(`scripts/world/building_occlusion_controller.gd`) opens a dithered pixel window in building uppers that cover the
player, and `PlayerSilhouette` draws a rim over occluders (PD-073). It tests the opaque pixels of a sprite's picture,
which it reads back from the GPU the first time the player's body meets that sprite, not for every building when the
level loads (a slow read-back in a phone's browser, and the picture stays in memory). Tòa B uses the same local per-player dithered window (`outer_radii`) whenever an opaque upper block covers the player, keeping the surrounding roof opaque instead of opening the whole courtyard. Fences use `fence_row.tscn`, `FenceRun` and their
segment and pillar scenes under `scenes/world/entrance/`.

**Inspection keys.** The three campus scene scripts share `CampusDebugKeys` (`scripts/campus/campus_debug_keys.gd`,
static): inspection-camera setup, O (reference overlay), [ / ] (opacity), N (missing fence lines), L (gate labels).
They act only while exploring and never in a release export (`inspection_allowed`). Debug keys stay physical keycodes;
gameplay keys are `InputMap` actions (PD-014).

Tests: `campus_pixel_art_test`, `campus_2d_prototype_test`, `gate_pixel_art_demo_test`, `campus_ground_v02_test`,
`campus_debug_keys_test`, the area suites (`gate_frontage_test`, `toa_a_forecourt_test`, `toa_b_area_test`,
`toa_c_area_test`, `toa_d_area_test`, `toa_e_area_test`, `c_e_link_test`, `canteen_area_test`, `cafe_voi_area_test`,
`campus_boundary_test`, `landscape_test`, `sports_ground_test`, `gate_b_test`, `pilot_road_remaster_test`, `campus_road_remaster_test`), `canopy_fade_test`,
`building_occlusion_test`, `readable_sign_test`, `fence_row_test`, `player_day2_test`, plus the builder checks.

## 5. Characters and looks

**Paperdoll (PD-078).** `scenes/characters/paperdoll.tscn` (`Paperdoll`, `scripts/avatar/paperdoll.gd`) draws a 24x32
character from synchronised `Sprite2D` layers: body, bottom, top, lanyard, bag, held, hair, glasses, accessory, with a
per-direction sibling order (`LAYER_ORDER`). The sprite layers share one world depth so the same Y-sort also hides
clothes and accessories behind signs. Sheets (`assets/characters/char_paperdoll_v04/`) are 12 columns x 4 rows
of 24x32 cells (idle, blink, six walk frames, sit, raise hand, item overhead; down, left, right, up); the walk plays at
`WALK_FPS` (9) at `full_speed` (120 px/s) and scales with actual speed from 35% to 140%.
`CELL_OFFSET = (-12, -24)`, `HEAD_TOP = 24`. Skin and hair are recoloured by `paperdoll_swap.gdshader` from the
catalog's key ramps. At inspection zooms below 1x, the paperdoll material uses the eye columns and mouth row
(`face_sample`) to shift all layers together by up to half a logical pixel when nearest sampling would skip them.
A full-body top hides the bottom; a hat that covers the hair uses the hair style's capped sheet.
The layers' frame and z order are set only when the shown sheet frame changes, not every frame (PERF-06).
The local `Player` (`scenes/player/player.tscn`) has a 12x8 collision strip at the feet (-1 to +7 below the origin, GF-08). It is Y-sorted by
its origin, 7 px above the feet: the strip reaches 1 px above the origin, so a player stopped against an object from
the south keeps its origin below the object's lower edge (its sort line) and is drawn in front of it
(`tests/foot_box_sort_test.gd`). It walks at 120 px/s and carries
`Paperdoll`, `PlayerSilhouette`, `OverheadLabels` (name tag, title, year badge, up to two chat bubbles with a tail;
`BubbleArranger` may lift or fold them), a pixel-snapped camera and the interaction areas. Every client starts on the
level's spawn; on joining a room the shell steps its player to a free slot around it (`SpawnSpread`, 0.5 s after joining: slot = members
already there, skipping slots another member stands on and those `test_move` finds blocked), and the server takes that first position within `NetMovementRules.FIRST_REACH` of the spawn.

In exploration, `campus_jump` (Space) lifts the local paperdoll, silhouette and overhead labels along a 14 px,
0.4 s parabola. Holding repeats on landing. The shadow, camera, collision, interaction areas and network position
stay on the ground. `campus_sprint` (Shift) scales movement by 1.4, up to 168 px/s within the server's existing
180 px/s distance budget. `GameplayRoot` supplies one session-local `Player.Stamina` to each level's player.
Only actual movement while sprinting drains it. After exhaustion the player walks until fully recovered.
Other clients receive ground movement as usual. Jump height and stamina stay local.

**Look data.** `AvatarCatalog` (`data/avatar/avatar_catalog.tres`, generated with the sheets by
`art_source/char_paperdoll_v04/make_paperdoll_v04.py`) lists `AvatarOption`s by kind: `skin`, `hair_style`,
`hair_colour`, `top`, `bottom`, `accessory` (the Mũ slot), `glasses`, `bag`, `held`, `card`; the last five are optional.
Options carry a 24x24 icon, a lock reason, `full_body`, `covers_hair` and `npc_only`. `AvatarLook`
(`scripts/avatar/avatar_look.gd`) is one option ID per kind plus `lanyard` and the chosen `title`; it is stored as
`players.avatar_json`. `from_json` is lenient for drawing and strict on the server (unknown, NPC-only or unowned
options are refused). `MajorList` (`data/avatar/majors.tres`) holds the majors for the card.

**Screens.** `CharacterScreen` (the creator: preview, options, card; emits `profile_submitted`), `WardrobeScreen`
(the Thẻ SV and Tủ đồ tabs; `look_saved` on close), `WardrobeStage` (the ×5 preview), `StudentCard` (one
card for login, Thẻ SV and `MiniCard`) and `LookPortrait` (a head-and-shoulders photo of a look for the shootout and
piano results).

**Side-view athletes.** The three side-view games draw an athlete per look from shared art. `VersusArt`
(`scripts/minigames/basketball/view/versus_art.gd`) reads the court and athlete frame tables (JSON under
`data/minigames/basketball/`), projects a match point `(x, z)` to the screen and recolours skin and hair with the same
shader and key ramps as the paperdoll. `VersusArt.headgear_entries()` overlays glasses and hats from
`assets/minigames/shared/headgear_v02/` on the `head` anchor (PD-080). In `scripts/minigames/shared/`: `AthleteHead`
composes a head image on the CPU (scoreboard chips, `small()`), `AthleteFace` shows it at full size (lobby rows,
result chips), `AthleteFigure` shows the whole athlete (the Thể thao preview of the creator and wardrobe), and
`VersusHudBase` is the shared HUD base of the versus screens. With `AthleteFigure.outfit` (the wardrobe's stage only)
`AthleteHead.figure()` swaps the jersey for the look's own top and puts its bottom under it, from the single-frame
layers of `assets/minigames/shared/outfit_v01/` (`char_athlete_outfit_v01`); a match always draws the team jersey.

**How looks travel.** The server sets `RemotePlayer.avatar_json` with the spawn and again when the look changes
(`ServerProgress.look_changed`, or a profile saved from the wardrobe), so remote players and interior proxies draw
the right paperdoll. Online versus seats carry each person's `avatar_json` as `"look"` in the lobby, start and
result messages (`ServerMatch`); the classroom HUD gets looks through `ServerClassroom` from `ServerLogin`. Each
minigame wiring gets the local look through a `player_look` Callable. On screen, `VersusArt.look_of(json, "<seat>:<name>")` uses the
sent JSON and falls back to `VersusArt.look_for(key)`, a look seeded by the key, for the computer or a missing look
(`"football:<opponent>"`, `"badminton:<rival>"`, `"seat0"`).

Tests: `avatar_test`, `character_screen_test`, `wardrobe_screen_test`, `student_card_test`, `character_sync_test`,
`character_sync_ui_test`, `headgear_fit_test`, `side_view_test`.

## 6. Minigame framework

**Module layout (PD-045).** Each minigame is a module in `scripts/minigames/<game>/` with a headless `RefCounted`
core stepped at a fixed 60 Hz (seeded, no physics bodies, no nodes), an `ai/` computer player with per-level
`Resource` params, `view/` screens, and data in `data/minigames/<game>/`. Head football is the exception to the folder
names: `football_match.gd`, `football_player.gd` and `football_params.gd` sit at the module root. `core/` holds
the tutorial rules, statistics and the five-a-side simulation. Screens are in `scenes/minigames/<game>/`.

**Entry.** A level lists `MinigameEntry` nodes (`scripts/world/minigame_entry.gd`, extends `Interactable`) with
`game_id` and `court_id`; E emits `minigame_requested(game_id, court_id)`. `GameShell._on_minigame_requested` passes
it to `MinigamesWiring.open`, which opens the matching wiring: `basketball`, `football`, `badminton` (campus courts),
`piano` (Tòa A), `classroom` (Tòa C seats), `pool` and `pingpong` (the four pool tables and the four table-tennis
tables of Tòa A floor 2).
Pool, table tennis and piano use a local `MinigameEntry.reach_rect` covering the furniture footprint. The piano
rectangle also covers the bench approach. The player's circular detector overlaps the rectangle from any accessible
side. The detector scores the closest point on the rectangle when several targets are in reach. The entry origin
places the prompt and the guidance marker. The server's place boxes cover the resulting reach for online games.
On the campus each court entry stands at a `MinigameSign` (`scenes/world/minigame_sign.tscn`, display only: the notice
board with the court's name on a tag, set by its `title`) on the court's edge, where the server's court box plus its
margin (`CourtAreas`) still takes the player as at the court. The campus signs and classroom seats use a circular
reach. The campus court entries set `show_hint = false` and use the usual interaction prompt at the sign.

**Wirings.** `BasketballWiring` (with its `VersusWiring`), `FootballWiring`, `BadmintonWiring`, `PianoWiring`,
`ClassroomWiring`, `PoolWiring` and `PingpongWiring` are `RefCounted` mediators made by `MinigamesWiring`
(`scripts/main/minigames_wiring.gd`, PD-102) with the `ModeController`, the `MinigameHost` and what each needs from the
shell (the `NetClient`, the settings, the player's look and name); the shell reaches a flow it works with directly
through its fields (`minigames.basketball.versus`, `minigames.piano`). A wiring
`request()`s `MINIGAME` when it opens (the player stands still and stays visible to the room), shows one screen at a
time in `MinigameHost`, steps back on Esc and `release()`s the mode when it closes (`closed`). Keys are per-game
`InputMap` actions (`bb_*`, `hf_*`, `bd_*`, `pn_lane_*`, `cl_*`; PD-046; pool has no key, only the two touch turns `pl_nudge_*`). First-run questions and finished tutorial
chapters are kept in `LocalSettings`.

**Shared versus screens.** The basketball versus scenes are the base for the other games: football, badminton and
pool inherit `versus_mode_menu.tscn`, `versus_how_to.tscn` and `versus_result.tscn`
(their own `football_*`/`badminton_*`/`pool_*` scenes add a pitch, court or table view; badminton and pool also inherit
`versus_lobby.tscn`), and their matches use `VersusPause`. Flow: Vào trận (level, play
now, play with people, learn, on one page) → match → result (Đấu lại / Rời sân, Rời bàn for pool and table tennis). `MatchEntry`
(`scripts/minigames/shared/`) remembers the last level and the stars held at each in `LocalSettings`, and gives a first
match its `MatchCoach`: one short line at a time, gone when the player did what it says. In the side-view games
(basketball, football, badminton: `low`) it lies below the players' feet, where the key strip is hidden meanwhile, and a
line not acted on goes after 8 seconds (a pause stops the clock) without the hints being kept as learned. After a match against the
computer `MatchEntry.offer_next` puts `MatchAdvice`'s line under the table (one praise from a statistic that is not
zero, one tip unless the match was won; fixed rules per game, PX-03) and a third button (PX-20): the next level after a
win, an easier one after a loss, the game's practice after a loss at Dễ. Online results have neither.
Table tennis also inherits `versus_result.tscn`. The bottom row spans the statistics and optional Elo columns.
Đấu lại sits at the bottom left and Rời sân at the bottom right (Rời bàn for pool and table tennis).
**Short practices (PX-39).** `PingpongDrillScreen` (a `PingpongScreen` whose feeder serves through `PingpongMatch.feed`)
and `PoolLesson` (a node on the practice `PoolScreen` that places the balls and listens to the match's events) show their
lines with `MatchCoach`; neither opens a round. `MatchEntry.is_new_to_drill` keeps on this device that they were seen.
**Stars (PX-36).** `StarRules` gives each match three independent stars as bits (the win, a skill, a fine play; five
games, three levels). Nothing is stored for them on the server: `ServerDaily.stars` reads them from the saved rounds
(`AccountStore.won_rounds`) and sends them in the daily state; in a room `GameReport` holds those, outside one
`MatchEntry` keeps this device's own. The level menu, the result and Sổ tay (`MinigamesWiring.stars`) show the same bits.
`VersusPause`'s Cài đặt (`settings_requested`, MENU-02) goes up through the match screen and its wiring (connected in
`_swap`) to `MinigamesWiring`; the shell's `MenuPages.open_settings_over()` shows the Cài đặt page alone over the match
(`GameMenu.open_over`: only that tab, drawn above `MinigameHost`, no account buttons). The pause stays open under it,
so Esc or Đóng goes back to the pause; table tennis shares this pause too.

**Score saving.** Each wiring has `bind_net(net)`. Online, a round is opened on the server when it starts and its
summary sent when it ends (section 3, Scores); the answer (saved, best, record, items) fills the menus and results.
Offline nothing is saved and the record is the session's. Each wiring has a `GameReport` (`scripts/minigames/shared/`),
which puts what the server sent after the game into at most three lines: the record or new stars, the day's challenge, the
ĐRL with the nearest milestone. Every result shows it in the same `RewardStrip`; while it does, `DrlWiring` keeps its own
notice back. A saved result says nothing about the saving; otherwise it reads "Đang lưu…", "Chưa xác nhận lưu" after
`CONFIRM_SECONDS` (a later answer still counts) or the reason, with Thử lại where sending the summary again can help.

**Shared minigame feedback.** `GameFeel` (`scripts/minigames/shared/game_feel.gd`, a `Control` the screen makes in
code and places under its HUD) gives pool, table tennis and the classroom one entry point, `play(tier, at, points,
options)`, with the tiers `SMALL`, `MEDIUM`, `BIG` and `LOSS`, and the seven match screens (these three, the basketball
versus match, Ném bóng, head football, badminton) one end, `finish(outcome, options)`; its numbers are a `GameFeelParams` resource
(`data/minigames/shared/game_feel.tres`). The screen decides what succeeded and passes where (its own coordinates):
pool's cue-ball contact and the player's own legal pot; table tennis's paddle hit and the player's point; the
classroom's picked answer and right answer (MEDIUM without hit-stop or shake). It owns a screen shake on a bound target (trauma 0…1 decaying 1.5 a second, offset `max_offset`
× trauma² × `FastNoiseLite` noise in whole pixels, leaning toward a given direction; none while `calm`, as pool sets
while a shot is aimed), a hit-stop capped at `MAX_HIT_STOP_FRAMES` (9) that freezes only visuals (its own reused
`CPUParticles2D` sparks and confetti and its pop-ups; screens skip their own drawing while `is_frozen()`, never the
match's step, so an online client keeps sending and receiving), "+N" pop-ups and a loss's kind line drawn by
`OutlineLabel.draw_outlined` above the scoring point and below `hud_bottom`, the chime's streak pitch (a semitone a
success, at most 5, `miss()` resets it), fewer particles as a rally grows, and the win jingle with the Music bus ducked
6 dB (put back afterwards unless the slider moved).
The end of a match (`finish`) lasts `end_seconds` (1.4 s) and is timed by the view only: a `WIN` holds the picture 6
frames, then THẮNG lands with the shake, the confetti and the jingle; a `LOSS` is the LOSS tier; `EVEN` (a draw, a round
without a rival, a watched match) lands its own word softly; each vibrates the phone once for 30 ms. "line" adds `CLOSE_LINE` for a match
decided by one point or in overtime (`close_rally` for the rally games). A new key, click or tap skips it at once unless
a card is open ("skippable"). A screen reports its match when its own `END_TICKS`/`FINISH_TICKS` (`hold_frames()`) are up
or `holds_result()` is false. The feel then waits for the page that enters under the screen's parent with a
`show_result` or `show_summary`, and `ResultSlide` slides that page's cards up (0.3 s, `offset_transform_*`, so layout and
focus stay) and takes the presses meanwhile (0.2 s after a skip); neither the wirings nor the result scenes know of it.
The classroom has no result page: it keeps the last question until the end is over, then slides its own stage up.
Online the server's flow and times are the same: the wirings show the result by their own timers, so a skip there only
ends the word and the jingle.
`vibrate()` needs touch controls and `SettingsPage.VIBRATION` ("Rung điện thoại"), and on Android the `VIBRATE` permission of
the export presets; Safari on iOS has no vibration.
`GameFeelParams.level_db` stores playback gains in tier order. Pool keeps the visual streak with only the recorded
drop and defers a foul until the end of the step so a simultaneous result takes priority. Table tennis plays a
single delayed note for a point. The classroom passes the streak pitch to its own ting. Its answer buttons set
`custom_press_sound` before entering the HUD so `UiAudio` skips the standard confirmation.
"Giảm chuyển động (mọi môn)" (`SettingsPage.FOOTBALL_REDUCED`, read by `follow(settings)`) sets `reduced_motion`: no shake,
no hit-stop, half the particles, and at the end a still word, no vibration and no slide. Tests: `game_feel_test`.

Tests: `versus_menus_test`, `football_menus_test`, `scores_test`, `daily_test` (NPC match rounds).

## 7. Minigames

- **Basketball** ([BASKETBALL.md](BASKETBALL.md)). Ném bóng (shootout): `ShootoutRules`, `BallSim`, `ShotSolver`,
  `DailyShot` (Cú ném hôm nay: a day's ten spots and wind as a `ShootoutParams`, seeded by the day number; client only),
  `ShotCamera`, an Arcade round and Luyện tập from the court menu. The aim's forgiveness (straight snap, release
  smoothing, the landing ring's warm-up) is pure logic in `ShotCamera`, `ShotSolver` and `ShootoutRules` tuned in
  `shootout.tres`, and so is the coaching word after a miss (`ShotSolver.aim_error`, `ShootoutRules.coach_word`);
  `BallView`, `ShotFx` and `ShootoutHud` only draw it. The Arcade hoop slides in stages (`hoop_stages`): its place is
  `ShootoutParams.hoop_x(clock)`, a function of the round clock without `sin`, and `BallSim` runs the board, the rim and
  the score in the hoop's frame, so the screen and the server's replay see the same hoop. `board_solid`, `net_drag` and
  `hoop_stages` are off by default: the versus ball does not use them. Godot's Web build reports the browser's `touchcancel` as a plain
  release, so `TouchInput.watch_web_cancel()` (one listener for the page; the pool pointers and `TouchActionButton`
  use it too) sends a cancelled `InputEventScreenTouch` ahead of it, and the aim is cancelled instead of thrown.
  A finger let go within 24 px of its press cancels as well. `WebShare.copy()` is what the copy buttons (match link
  and code, room code, Discord name) call: the clipboard everywhere, plus the share sheet on a touch browser.
  `ShootoutRules.weak_spot()` gives the result screen its Tập góc này; it stays on the client. Đối kháng (versus, PD-059…065): a 1v1 side view on
  `MatchSim` driven by `Intent`s from `LocalInput`, `AIInput`/`BasketballAI` or the network; Học chơi lessons are
  `TutorialLesson` data in `tutorial_course.tres`; `VersusFeel`, `VersusAudio` and `VersusSounds` add feel and sound
  without changing the match. Offline against the computer, or online through the court lobby (section 3).
  Tests: `basketball_core_test`, `shot_camera_test`, `shootout_test`, `match_rules_test`, `match_sim_test`,
  `basketball_ai_test`, `versus_test`, `versus_audio_test`, `tutorial_test`, `versus_touch_test`.
- **Head football** ([HEAD_FOOTBALL.md](HEAD_FOOTBALL.md), PD-066). `FootballMatch`/`FootballPlayer` (core),
  `FootballAI`, `FootballVersusScreen` with `FootballHud`, Học chơi from `football_course.tres`, Thử một cú sút and its
  optional Tập thêm (the same `FootballTutorial`, from `football_first_shot.tres`, no server round), and a standalone playtest scene
  (`FootballScreen`). Results use `football_npc` against the computer and `football` online in 1v1. `FootballModeMenu` extends the
  shared mode menu. Entry at the sign shows two format cards with static pitch previews. Each opens its own
  form with independent difficulty controls. Practice belongs to head football. Back restores focus to the
  last format card. Leaving a waiting room goes directly to its form. "Giảm chuyển động (mọi môn)"
  (`SettingsPage.FOOTBALL_REDUCED`) is read when a match (football, badminton, basketball, pool, table tennis) or a
  shootout round starts, and by the classroom. Focus loss (`NOTIFICATION_WM_WINDOW_FOCUS_OUT` on the Web)
  pauses a local game. Online it releases the controls while the server keeps playing. The rules against mashing (recovery after a kick, tired hops, the
  varied serve) and against jams live in the core, so a scripted, a computer and a remote seat meet the same ones.
  The team form pairs the two CPU actions. Private games use the shared `MatchLobby` entry, friend
  invitations and `WebShare.MATCH` links. While waiting, the player can start a local solo game.
  Both the form and `FivesScreen` use `fives_how_to.tscn` with the keyboard and touch layouts in `VersusHowTo`.
  During play the guide returns to `VersusPause`. Both panels suspend solo simulation and send neutral
  input online while the server clock runs.
  For co-op and local 2v2, `FootballWiring` opens `FivesLobby` then `FivesScreen`. Solo opens the pitch directly.
  Its local `FivesClient` reads live positions, stops on pause and follows possession on red.
  In practice, `FivesPractice` runs four untimed drills on the solo simulation. Each step checks movement,
  reception, a change of controlled player or a goal. `VersusPause.open_done` offers replay, return or a
  solo match at the selected difficulty. Practice sends no scores and saves no progress.
  `FivesMatch` runs ten players at 60 Hz. `FivesRules` holds the lineups and geometry. `FivesAI` positions
  unselected players and supplies input for CPU seats at fixed decision intervals. Red's solo helper
  plays at normal strength. The selected difficulty applies to white.
  A keeper as ball owner freezes that keeper and bypasses tackles for 40 live ticks. The simulation
  then targets an open teammate or clears to the wing. `FivesRules.avoid_keeper` also applies to
  `FivesClient` input prediction and replay. The existing owner, last kicker and release ticks
  drive the catch and throw visuals without extra snapshot fields.
  `FivesPitch` reuses `FootballAthlete` and its hand anchors for the held ball. `FivesHud` draws the
  ball at the resulting screen position, the radar and the cards.
  Coverage includes `football_fives_test`, `football_fives_view_test` and `football_fives_online_test`.
  Tests: `head_football_test`, `football_fair_play_test`, `football_ai_test`, `football_balance_test`,
  `football_versus_test`, `football_tutorial_test`, `football_touch_test`, `football_netcode_test`, `football_online_test`.
- **Badminton** ([BADMINTON.md](BADMINTON.md), PD-074). `BadmintonMatch`, `BadmintonFlight`, `BadmintonPlayer`,
  `BadmintonAI`; the playtest scene `BadmintonScreen` and its campus subclass `BadmintonVersusScreen` (plus
  `BadmintonTouchHud` on touch screens). `BadmintonFlight` slows the shuttle by quadratic drag. Within a tick
  `BadmintonMatch` settles racket, bodies, net and floor in the order the
  shuttle meets them; `forecast()` is that flight with nobody striking, read by the landing mark and the computer.
  `BadmintonDrillScreen` (Tập trả cầu, offered by its menu) feeds two shuttles and opens no server round.
  Against the computer; results reported as `badminton_npc`, the longest rally kept on the device.
  Friendly court games (PD-101): `BadmintonMatch.snapshot()`/`restore()` carry the whole state bit for bit and
  `forfeit()` ends a match; `net/BadmintonServerMatch` is the lobby and the 60 Hz match on the server (a mask queue per
  seat, a snapshot every 3 ticks, a player who leaves forfeits; one whose connection ends holds its seat for 30 s while
  the match stands still (60 s in all of a match), and `ServerBadmintonMatches.member_ready` gives it back, NET-04; play
  goes on 2 s later). The server measures each seat's delay from the snapshot tick that comes with its masks and holds
  the messages to the faster one by the difference, 100 ms at most, so both have about the same time to answer a stroke; `net/BadmintonMatchClient`
  restores each snapshot and plays the unanswered masks again, so `BadmintonVersusScreen.start_online()` draws the court at the tick the player's
  keys are for, and it passes events to the court on `sim.event` (the player's own at once, the rest from the server).
  Ahead of the server a shuttle that is down waits for its word while the players go on (`BadmintonMatch.await_verdict`), and
  one that passes the other player is not stopped on its body: whether it struck is not known yet (`unseen_seat`).
  A snapshot that moves the shuttle or a player more than 4 px leaves draw-only offsets on the client
  (`shuttle_offset`, `opponent_offset`, `own_offset`, fading 25 % a frame) that `BadmintonCourtView` adds when it draws (NET-05); the
  client measures the delay as `MatchClient` does and the screen's `%OnlineChip` shows it in `VersusHud`'s words.
  `BadmintonWiring` asks for the lobby over `NetRoom.badminton`, shows `badminton_lobby.tscn` (the shared `VersusLobby`
  with badminton's words), the match and the server's result.
  Tests: `badminton_core_test`, `badminton_ai_test`, `badminton_balance_test`, `badminton_prototype_test`,
  `badminton_campus_test`, `badminton_touch_test`, `badminton_netcode_test`, `badminton_online_test`.
- **Pool** ([POOL.md](POOL.md), PD-102). 8-ball from above at the four tables of Tòa A floor 2. Core: `PoolTable`
  and `PoolParams` (geometry and numbers), `PoolShot` (a shot as integers), `PoolSim` (16 balls at 60 Hz: velocity,
  roll and side spin per ball, sub-steps so that no ball moves more than 0.4 radius, contacts of one sub-step solved
  together in ball order, `hits` of the last tick for the sounds, `write`/`read`), `PoolAim` (the guide's geometry),
  `PoolTrace` and `PoolRules` (the verdict on a shot from what it did), `PoolMatch` (turns, groups, ball in hand, shot
  clock, forfeit, `event`, `snapshot()`/`restore()`). `PoolAI` lists ghost-ball shots and tries the best on a copy of
  the table in slices of a frame; three `PoolAIParams` levels. View: `PoolScreen` (the match page: mouse and touch only, the
  computer's turn, the stroke, notices; `begin_practice` runs a `PoolMatch` with `practice` set, one player with no
  turns, fouls or end, which the wiring opens from `PoolModeMenu`'s Luyện tập card and never reports) over a native-size
  `PoolTableView` (496x264 including the frame). Below 588 logical pixels of safe width, the power bar joins the
  right-hand controls. The table uses `PoolAimGuide`, `PoolBallArt` and `PoolFx` (streaks, chalk, rings, dust and pocket glow from
  `PoolSim.hits`; all drawn in code, the table itself once),
  `PoolHud`, `PoolPowerBar`, `PoolSpinPicker`, `PoolTouchHud`, `PoolResult`; `PoolPrototype` is the standalone playtest
  scene with a tick-time readout. `PoolWiring` runs the flow; a match against the computer is reported as `pool_npc`
  (`PoolScoreGame`, whose place check is by level: `pool_places.tres`).
  Friendly court games (PD-103): the client sends `PoolWire` records (AIM, PLACE, SHOOT with a sequence number and the
  shot number) over `NetRoom.pool`; `net/PoolServerMatch` is the lobby and the match on the server (it takes a command
  once, from the seat whose turn it is, for the current shot; a snapshot when a shot is struck, every 3 ticks while
  balls move and every 6 otherwise; a seat held for `hold_ticks` when its connection ends, at most `hold_total_ticks`
  over the match, the seconds in the `away` event, the shot clock standing while that seat has the table);
  `net/PoolMatchClient` runs the whole shot on the shared core from its first snapshot, a few ticks a frame when it is
  behind, never past the tick that judges the shot, and compares every snapshot at its tick, so the balls glide through
  a stall and a verdict only ever comes from the server.
  Measuring (QA-03): the client compares each snapshot with the tick it ran itself and reports a shot's corrections
  over 1 px (`shot_measured`, logged in debug builds); `core/PoolSimHash` fingerprints 100 breaks to compare the
  simulation across machines (`pool_physics_test -- --hash`, `uitersPoolSimHash()` in the Web build's console).
  A returning account gets `started` with `resumed` and the table as it stands, also after a restart of the game.
  Tests: `pool_physics_test`, `pool_perf_test`, `pool_rules_test`, `pool_ai_test`, `pool_balance_test`,
  `pool_prototype_test`, `pool_touch_test`, `pool_campus_test`, `pool_netcode_test`, `pool_online_test`.
- **Table tennis** ([PINGPONG.md](PINGPONG.md), PD-104, PD-114). Four tables on Tòa A floor 2 support computer, friendly and ranked 1v1 play.
  Core (`scripts/minigames/pingpong/core`, `RefCounted`, 60 Hz with four sub-steps, metres): `PingpongParams`,
  `PingpongInput` (the paddle's place as one integer a seat a tick), `PingpongPaddle` (its velocity from the last
  inputs), `PingpongSim` (the ball: gravity, drag, spin, the table as a slab, net, wall, swept paddle contact; `stroke` turns the swing as
  its seat sees it into speed, direction and spin; `hits` of the last tick for sounds and sparks), `PingpongRules`
  (verdicts, and `may_strike`: only the receiver, once the ball bounced on its half),
  `PingpongMatch` (serve, rally, point, `snapshot()`/`restore()`). `PingpongAI` picks a swing by flying candidates on a
  copy of the ball; three `PingpongAIParams` levels. View: the court is the game's only 3D scene, `PingpongCourt3D`
  inside `PingpongStage`'s `SubViewport` (its own `World3D`, unsmoothed, 640x360 on both desktop and touch),
  with `PingpongCamera` a node-free pinhole camera that also maps the pointer to the paddle, so suites run headless;
  `PingpongScreen` (the match page: the pointer is the paddle, drawn each frame between ticks), `PingpongHud`,
  `PingpongBackdrop` (the room behind the menus), `PingpongHowTo`; sounds through the pool's `PoolAudio` with
  `pingpong_sounds.tres`. The match uses a safe-area-adjusted 50 px pause target on touch, releases the held finger
  on pause, and opens the controls page from the shared pause. `PingpongWiring` updates the visible page when the
  shell refreshes touch settings. It runs the flow on the shared versus pages; a computer match is reported as
  `pingpong_npc` (`PingpongScoreGame`, place check by level: `pingpong_places.tres`). `PingpongPrototype` is the
  standalone playtest scene.
  `PingpongServerMatch` runs the same simulation at 60 Hz, accepts sequenced packed inputs for the current round
  and sends a full snapshot with an acknowledgement every three ticks, also on the tick of a contact, a point,
  a drop or countdown completion. Inputs that arrive in a burst wait their turn (up to six) while the seat has a ball
  to meet, so a swing is played sample by sample; else all but a cushion are given up, and a paddle that lost more than
  `GAP` in a row starts from its new place, not with a swing. `PingpongServerMatch.holds`
  says when the match stands still (an absence or a countdown, only before a serve): a seat that drops in a rally has its
  paddle put aside, and its absences with the countdowns after them add up to at most `HOLD_TOTAL`.
  `PingpongMatchClient` restores the state and replays unacknowledged input. It keeps the ball, the contacts and the
  other paddle by match tick and shows them at a time that slides between "as predicted" (the own stroke, a ball coming
  in) and "as confirmed" (a ball on its way to the other seat, whose swing is only known later), so an answer never makes
  the ball jump. A contact is told as the shown ball passes it, once; points come from server frames only. Seat 1
  rotates the view by 180 degrees. Rejoining by account restores the held game for that seat only, resets its input
  history and starts another countdown. The server writes one `pingpong` / `friend_1v1` result
  through `AccountStore.record_match` and signals `ServerDrl` on success.
  Tests: `pingpong_physics_test`, `pingpong_rules_test`, `pingpong_ai_test`, `pingpong_view_test`,
  `pingpong_audio_test`, `pingpong_prototype_test`, `pingpong_campus_test`, `pingpong_netcode_test`, `pingpong_online_test`.
- **Piano** ([PIANO.md](PIANO.md), PD-051). In Tòa A. `PianoChart`, `PianoJudge`, `PianoRules`, `PianoClock`; charts
  in `data/minigames/piano/songs/*.json` written by `tools/midi_to_beatmap.py`; `tools/piano_song.py` adds and removes
  songs and keeps the record of where each is from; `tools/music_rights.py` refuses a song whose rights are not verified
  (in CI and before a release export). Four lanes at every difficulty; `assign_lanes` moves the tune one lane
  at a time. `piano_easy.tres` gives Dễ wider windows; its points stay those the server checks with. A chart may say how long its notes sound (`lengths`, `PianoVoices.play`). The latency offset from
  `PianoCalibration` is kept in `LocalSettings`. Online, `ServerPiano` relays a play to the people nearby, who hear it
  through `PianoListener`; their proxies sit at the piano. A saved song lets them clap (`PianoAudience`, `ClapCard`, PD-094). `PianoJam` (Đàn tự do) plays `PianoJamLoop` and five keys
  locally; it opens no round and relays nothing. `PianoScreen` plays a `PianoRun`: the whole song (`FULL`, the only
  ranked and relayed kind) or one phrase to practise, which ends on `PianoPracticeEnd` (`DEMO` then `PHRASE` is
  Tập câu, the phrase missed most in the play just ended). The screen holds the final chord; `PianoResult` plays the bow
  and the count-up when the summary's `ending` says so (PX-41), so the play is saved before them.
  Song tấu (PD-095): `ServerPianoDuet` pairs two members, `PianoDuetWiring` follows it on the client, and each plays its
  part of the song (`PianoRun.Kind.DUET`) by its own clock.
  Melodies between friends (PD-096): `PianoJam` records and plays one (`PianoLetter`'s numbers), `PianoMailbox` lists them,
  `PianoMailWiring` talks to `ServerPianoMail` over `NetFriends`; kept in `piano_letters`.
  The song list (`PianoMenu`) shows what `PianoLibrary` (no nodes: search, favourites, order) finds; `PianoWiring` keeps
  that library and the built `PianoMenu` itself between visits (PERF-03), saves the favourites in `LocalSettings` and asks
  for a board only once a song stays chosen 0.2 s. `PianoVoices` share the samples for the session: each is loaded (on
  the Web registered) once, and the song list's voices load the rest one a frame while it is open. The board's
  `accuracies` (`PianoScoreGame.board_extra`) fill every row's letter. `PianoPreview` plays 10 s of a song locally, from
  its start or the chart's `preview_ms`.
  Tests: `piano_core_test`, `piano_test`, `piano_relay_test`, `piano_duet_test`, `piano_mail_test`, `piano_touch_test`.
- **Classroom** ([CLASSROOM.md](CLASSROOM.md), PD-111). `ClassroomWiring` binds the 36 CLC seats, crowd,
  projector and `ClassroomScreen`. Online, `ServerClassroom` checks location and membership. `NetClassroom`
  carries actions tagged with run and question numbers (introduced in protocol 26). `ClassSession` owns the queue, host,
  shuffled deck, deadlines, locks and lifelines. It filters snapshots by recipient, checks voting eligibility
  by account and reveals the solution only after locking or timeout. An invited friend must be seated and eligible.
  An online session can also run one independent `ClassRace`. The existing action RPC uses negative run IDs for
  the contest. The server advertises `race_run` and `race_count` to available seats. Only entrants receive a nested
  `race` snapshot. Old clients ignore those keys and new clients hide entry when the offer is absent. RPC signatures
  and the existing action values stay unchanged. Seat indices survive peer changes. Server arrival order decides
  the first correct answer, with a single server draw among remaining leaders after three scoreless playoffs.
  `ClassRaceView` uses the classroom question board and answer styles with a scoreboard in place of lifelines.
  Contest results never reach the hot-seat save callback.
  Offline, the wiring drives the hot seat with the practice bank and no save callback.
  Client exports exclude the competitive bank and demo list. `--class-demo` fixes the deck and skips persistence.
  `ClassroomScreen` rebuilds its HUD from each snapshot out of theme variations (UI_STYLE.md §11): the MC's bust
  (`TeacherLines.busts`, by phase), the board, four answers, one action row and the ladder under the lifelines; under
  590 px of safe width the ladder folds into a button. The bank's subjects are `QuestionBank.SUBJECTS`; the packaged bank counts until the owner publishes one on the admin page (PD-125).
  `ClassroomScoreGame` knows only the `hotseat_v1` variant: scores saved under the old subjects stay in the database, unread.
  `ClassroomScoreGame` uses `AccountStore.hotseat_board` for weekly and all-time bests under `hotseat_v1`.
  Old subject data remains readable. Tests cover the room, core, session, online, scores, help, events and regression.

## 8. Progression

Design: [PROGRESSION.md](PROGRESSION.md). Everything is decided on the server; the client only shows it.

- **ĐRL ledger (PD-075).** `DrlRules` (`scripts/progression/drl_rules.gd`, static) holds the points per source, the
  day caps, the friend bonus and the years (200 ĐRL each, graduation at 800). `ServerDrl` writes one `drl_events` row
  per award, unique per `(player, source, ref)`, only while the player is in a room. Sources arrive as signals:
  `ServerScores.round_recorded`, the four match registries' `match_saved`, `ServerClassroom.lesson_saved`,
  `ServerProgress.progress_changed`, the room entry and the gate check-in (`GateCheckpoint.card_presented` →
  `NetClient.report_checkin`, at each approach with the card, also when the gate is open already; the server counts
  one a day). After each award the server sends the state with the sources of what was gained (`reasons`);
  `DrlWiring` keeps it and shows "+N ĐRL · <source>" (`DrlRules.NAMES`). `DrlTable`, behind Thẻ SV's
  "Hôm nay", lists every source from `DrlRules` and what is left today (`awards`).
- **Check-in card.** Five check-ins on any days fill a card (+15). `ServerDrl.card_stamps` derives the stamps from the
  ledger: check-ins since `DrlRules.CARDS_SINCE` less five per full card. The bonus keeps the stored source ID
  `checkin_week` (a weekly bonus before the cards); `week_checkins` stays in the state for older clients.
- **School years and milestones (PD-076).** `DrlMilestoneList` (`data/progression/drl_milestones.tres`) gives items at
  each milestone through `ServerProgress.grant`. `RemotePlayer.year` shows a badge before the name; a graduation is
  announced to every logged-in player (`Celebration`, for the lines `ChatRules.is_graduation_line` knows; any other
  announcement, like the deploy's notice, is a toast and a chat line). `RewardDialog` shows milestone items, and the
  clothes a quest gives (the polo and the cap) with a Mặc ngay button (`WardrobeWiring.wear`, saved through the profile
  online); it ignores E and Enter (also on a focused button) for 0.3 s after a reward shows; after that Enter on a focused button
  presses that button (A11Y-05). `TitleRules.pick` chooses
  the title; it shows on the cards and in the wardrobe preview, not over the head.
- **Student card.** `StudentCard` shows name, major, MSSV (the player's own card only, PD-100) and Khoá
  (`LoginRules.cohort`). `PlayerPicker` and
  `PlayerCardWiring` open another member's `MiniCard` (same room only), with Chào, Rủ chơi, Kết bạn and
  the safety row behind "···" (PD-084). `MiniCard` takes Esc in `_input`, before the menu's `_unhandled_input`.
- **Wardrobe.** Items unlock options; `WardrobeScreen` edits the look and title and saves once on close (section 5).
- **Daily challenges (PD-070).** `DailyRules` picks three challenges a day from `data/daily/daily_challenges.tres` by
  the Vietnam day number, the eight games taking turns so that each comes up within every block of three days (PX-16), or from the pool the owner saved on the admin page for that day (PD-125; each challenge has its own `reward`); `ServerDaily` derives progress from the day's saved rounds (a challenge's `min_accuracy` leaves
  out weaker rounds), and the daily title, kept once earned, from the ĐRL
  ledger's `daily_all` rows (PD-081); `DailyWiring`
  shows them on the quest card, and Sổ tay with Tới đó (`ReturnWiring.target_of` the challenge's game, then `travel`).
- **Seasonal events (PD-077).** `SeasonalEventList` (`data/events/events.tres`) and `SeasonRules`; while an event runs
  its challenge replaces the day's third, it can give a limited item (named in the ĐRL state's `event_items`, told in a
  notice) and multiply ĐRL. A `yearly` event runs on the same dates every year, and the wardrobe names its month on
  the item. Levels list `SeasonalDecor`
  nodes in `LevelFacade.decorations` (props in `scenes/props/xmas_*.tscn`), shown for the event the server names.

Tests: `drl_test`, `progression_test`, `seasonal_test`, `student_card_test`, `daily_test`, `wardrobe_screen_test`.

## 9. UI, theme and touch

**Theme and fonts (PD-072).** One project theme, `assets/ui/ui_theme.tres` (`gui/theme/custom`), with type
variations (`Online*`, `Minigame*`, `NameTag`, `ChatBubble`, `HudChip`, …) and the wood kit `ui_kit_wood_v1.png`.
Body, UI and title text is Be Vietnam Pro (Medium and Bold TTF, default size 10; titles use the `font_heading`
variation); only the logo (`OnlineLogo`) uses the Uiters Pixel bitmap fonts (`uiters_pixel_{regular,bold}.fnt`). Fonts live in `assets/ui/font/` with their OFL licences. Visual rules:
[art/UI_STYLE.md](art/UI_STYLE.md).

**Screen flow.** Boot splash → the shell; `TitleScreen` shows between them only on a desktop build, after Esc or Back
during the intro, and on returning from login via Quay lại, Esc or Back. At startup with a server URL, `ConnectionWiring` takes `MENU` before
the first level loads and `ConnectionScreen` covers the campus until the server sends the login options or the
connection fails. `ConnectionWiring` also reconnects and rejoins the room after a connection drops.
In the shell, `ConnectionScreen`,
`LoginScreen`, `CharacterScreen` (new accounts) and `RoomScreen` hold `MENU` in turn until a room is joined; offline
"Xem thử trường" walks the campus without saving. Confirming Đăng xuất during this preview (`NetClient.offline`)
returns directly to the title. In a room, `RoomPanel`, `ChatPanel`, `QuestHud`, `ClockPanel`
and `KeyHints` form the HUD. `QuestHud` folds or opens its card on Tab, a tap or a click. Its compact chip accepts touches
in a region at least 44 px tall and discards the mouse duplicate of a touch. `ClockPanel` shows Vietnam
time from `WallClock` on one line; the period and the explored share take a second line for a few seconds after either
changes, or while the pointer is over it or after a click. Indoors a fixed line under the time names the level (its
`LevelDefinition.display_name`, e.g. "Tòa C tầng 2"): `GameShell._on_level_loaded` passes it to
`ClockPanel.show_place`, and an empty name (the campus, the level with a `NetLobby`) hides it. `KeyHints` shows the [M] and [Esc] caps
with their words; each is a button that opens the map or the menu. Until the player has walked 32 px in the session
(`ShellHudWiring` sums `Player.motion_updated`) it starts with "WASD / mũi tên: Di chuyển". On touch, the clock and
notices leave room for the Menu button at the top right. `Toast` holds its notices
while a dialogue is open and shows them after it. Connecting while another overlay holds the controls,
`GameShell` takes `MENU` as soon as they come back (until a room is joined, the connection drops or the game goes offline).
When the connection screen leaves the scene tree, its wiring cancels pending retries and detaches the Web online listener.

**Esc menu (PD-057).** `GameMenu` has six tabs (`Tab`: `CARD`, `WARDROBE`, `MAP`, `FRIENDS`, `NOTEBOOK`, `SETTINGS`).
The first two are the pages of the `WardrobeScreen` (its `Page` values are the tab indices; Esc opens `CARD`, I opens
`WARDROBE`) and the third the level's own map (`CampusPixelMap`, with `MapSide`); the others are
`FriendsPage`, `NotebookPage` and `SettingsPage`. `MenuWiring` opens the right screen per tab and `MenuPages` fills
the pages (Sổ tay gets the `DrlWiring` state and the `DailyWiring` challenges). The menu holds `MENU`; nothing pauses.
While the menu (or the wardrobe) is open, keys 1–6 (`menu_tab_1`…`menu_tab_6`, `GameMenu.TAB_ACTIONS`) pick a tab as a
click on the bar does, except while a text field has the focus; while a page shows alone (`open_over`, Cài đặt over a
match) or the piano calibration covers Cài đặt they are swallowed and change nothing; closed, the keys are free (the
classroom's `cl_answer_*` share 1–4). On a computer the bar shows each key before the tab's name (`GameMenu.show_tab_keys`), not on touch.
Reselecting Cài đặt from Quyền riêng tư or Liên kết returns to the top of the main settings page and focuses the
music slider. The menu stays open and retains the current values. `SettingsPage` saves each toggle or reset on the
device in a single write (`LocalSettings.set_values`). Moving a volume slider applies the level immediately and saves
on release or when leaving the page after a keyboard adjustment. Only touch and chat changes refresh their respective
controls. Inside a building the map is the campus's:
the cached campus lends it (`LevelHost.away_map()`), shown on its own canvas layer while the campus stays parked, with
the pin where the player left the campus; M and the Bản đồ tab open it as outdoors. A level with no map at all keeps
the open tab and a toast says why. `CampusPixelMap` draws its shapes from `CampusMapShapes` (baked from the layout
export, one mesh; the released packs leave the 4.7 MB layout JSON out, PERF-06), its building names as tags and
gate names beside their dots, kept inside the panel and clear of the player's pin, play spots, and each other
(`label_rects()`); a play spot names itself under the pointer, and a place row in `MapSide` (pointed at, or focused from the keyboard) marks that place
(`place_focused`): a building's or a gate's tag, else the place's location anchor (`MenuWiring.place_positions`).
Below the places, `MapSide` lists the Đi nhanh rows (`show_travel`, filled by `MenuPages` from `QuickTravel.ORDER`:
the basketball court, the football pitch, the badminton courts, billiards, table tennis, the piano, the classroom); a click, a tap or Enter on one emits `travel_requested` and
`GameShell.travel()` closes the menu and, a frame later, moves the player to the target's spawn through
`LevelHost.enter`, as a door does (in the level the player is in, `LevelFacade.place_player`). Every target spawn is
also an arrival of its shared level (`SharedLevels.arrivals`), so the server takes the first position there as it is,
and `RemotePlayer.level_id` clears the remote players' interpolation, so nobody is seen sliding. A jump inside the
level the player is in would be cut to the movement budget on the server (SEC-M2) and seen as a slide, so online
`QuickTravel.can_go` refuses it inside a building and the row says "Đang ở đây"; offline it moves the player. On the
campus the client asks for the court instead (`NetLobby.TRAVEL`, a kind of the existing `report_quest_event` RPC) and
`NetServer._on_travel_reported` moves the member to one of `NetMovementRules.CAMPUS_ARRIVALS` itself; the others drop
their interpolation on a step longer than `RemotePlayer.JUMP_DISTANCE` (PX-17). A court's row says "Đi bộ tới để mở"
until the player has been at its sign once (`GameplayRoot`, `ServerProgress` keeps the visit in `visited`). Online the column (title and
rows) shows only once `QuickTravel.unlocked` reads from `QuestTracker` that the orientation quest is past its step with
the first play offer (the polo) or done, and `GameShell.travel()` refuses a move before that; offline it always shows.
A visit reported right after a level change (the piano's trigger the player lands in) waits in `NetClient` for the
first position sent in the new level, so the server judges it where the player stands, not at the level's entry.

**Touch (PD-068).** `TouchSettings` (Auto / On / Off in `LocalSettings`; Auto turns on for mobile Web or native, or
after the first screen touch). Widgets in `scripts/ui/touch/`: `VirtualStick` and `TouchActionButton` track their own
finger and inject `InputEventAction`s through `TouchInput`, so the game reads ordinary `InputMap` actions (sibling
`TouchActionButton`s sharing a `slide_group`, the ←/→/Thủ pads of basketball, football and badminton, hand a held finger
over when it slides from one to another); `TouchUi`
adapts desktop views (back and close buttons, 44 px targets) and restores them; `TouchHitButton` expands
`_has_point()` hit testing to at least 44×44 px on touch while keeping compact visual pills/buttons inside tight
cards and drawers (`ChatPanel` `%Quick` and `%Prefix`,
`WardrobeScreen` `ChangeTitle`/`RotateLeft`/`RotateRight`/`SchoolMode`/`SportMode`);
`MiniCard` and `SettingsPage` use full-size buttons in scroll containers in touch mode.
`ChatPanel` fits two rows of 44×44 emoji buttons into the safe area, reducing the column count as needed.
`MobilePlatform.virtual_keyboard_height_px()` reads `window.uitersKeyboard.height` on Web (the page, `web/shell.html`,
updates it from the visual viewport's and the focus events) and asks the display server on native builds.
`TouchComposeBar` keeps text entry
above the virtual keyboard (a tap arrives as an emulated click, `DEVICE_ID_EMULATION`, then the touch: it opens and
closes on the touch only; a press outside the bar and its field closes it in `_input()` before the GUI routes it, so
the control under it gets the same tap; `LoginScreen`, `FriendsPage`, `CharacterScreen`, and `RoomScreen` skip programmatic `LineEdit.grab_focus()` when touch is enabled so the virtual keyboard waits for an explicit tap); `MobilePlatform` (static, no autoload) configures `auto_accept_quit = false` and `quit_on_go_back = false` on Android (`configure_back_handling()`), debounces duplicate `WM_GO_BACK_REQUEST` notifications (`claim_go_back_request()`, 200 ms on Android), handles Android system Back
(`NOTIFICATION_WM_GO_BACK_REQUEST` on `BootSplash`, `TitleScreen`, and `GameShell`: dismisses `TouchComposeBar`, closes
Cài đặt over the online screens, `Đổi phòng` via `OnlineScreensWiring.close_room_switch()`, exits onboarding screens, hides open `MiniCard`, keeps
active `DialogueBox` intact, absorbs Back during `SceneTransition`, else dispatches `&"pause"`) and non-cumulative
display-cutout safe-area helpers (on Web the engine knows no cutout, so `safe_area_insets()` asks the page, `window.uitersSafeArea`; `viewport_safe_insets()` gives a node inside a frame that does not reach the view's edges, such as a screen on the minigames' stage, only the part of an inset that reaches into that frame; `MobilePlatform.apply_full_rect_safe_area()`, `apply_anchored_safe_area()` across
`CampusTouchHud`, shell top chips `RoomPanel`/`ClockPanel`/`QuestHud`/`Toast`/`InviteCard`/`ClapCard` (`Toast` also tracks
`ClockPanel.resized`), `InviteBadge`, `MiniCard`, 4-edge safe-area + portrait width clamping + `%FinderScroll` keyboard-height clamping + virtual keyboard + viewport resize layout on `ChatPanel`, minigame HUDs, `PoolHud`/`PoolScreen` (including non-cumulative safe-area + 44 px `%Rerack` on touch and `gone`-state Back like `BadmintonVersusScreen`), `PianoMenu`'s `%TouchClose` (with `PianoTouchHud` keeping its pause
button active during `DEMO` while hiding `%Pad`, without shifting the centered note pad; an anchored chip moves by the inset and keeps
its current size, so the folded quest chip and the clock's status line keep their own width), and `ClassroomScreen`
(MC, question tiles, controls, ladder and result inside the safe rect). `InteractionPrompt` keeps its 19 px visual
bar while expanding touch hit testing (`_has_point`) to at least 44×44 px on mobile; `ClapCard`, `InviteCard`, `FriendsPage`, `GameMenu` tabs, `PianoMailbox`,
`CourtMenu`, `VersusModeMenu`/`FootballModeMenu`/`PoolModeMenu`, `VersusHowTo`, `VersusTutorialMenu`, `VersusLobby`, `VersusResult`, `ShootoutPause` (44 px buttons), `ShootoutResult` (44 px `%PracticeSpot`), `VersusTutorial` (`start_quick` / `DEMO_LABEL_TOUCH` / `touch_instruction` / touch button caps / `_touch_hint` / pause / done), and `BadmintonDrillScreen` (`DONE_LINE_TOUCH` / Done card buttons) expand action targets to >= 44 px on touch (`PianoMailbox` uses `MOUSE_FILTER_PASS` + scroll
guard). On Android `LoginScreen` shows
the Google button when the build has the sign-in plugin (else `ANDROID_NO_PLUGIN`) and, without `--dev-login`, an
`%Offline` fallback inside the `StudentCard` layout, while `SettingsPage` hides `FullscreenRow`. HUDs: `CampusTouchHud` (shell, `EXPLORE` only and hidden/released
while `transition_locked`), `VersusTouchHud`, `FootballTouchHud` (synced on `FootballTutorial` pause/done),
`BadmintonTouchHud`, `PianoTouchHud`. Minigame touch pause controls use the upper right inside the safe area.
Football and basketball show latency on the left. Pool places pause below the player strip, above spin and
turn controls. Piano moves the score and spectators below pause when the inset changes.
When a level exposes a `corner_exit` (Tòa C, T1 at stair B), `ShellHudWiring`
uses the hint sensor to move the desktop key strip left before the door gains focus.
Leaving hint range or changing levels restores the strip. Touch buttons stay anchored to the safe area.
Only the exploration HUD enables the floating stick. The home pad accepts presses directly. Elsewhere in the
lower 45% of the safe area's left half, the stick takes unhandled presses after UI controls. The initial press
sets a neutral origin in window pixels. Beyond one radius the origin follows the thumb. The floating stick sends
a unit direction from 14% travel while the knob tracks the actual drag. Fixed sticks keep proportional input and
an 18% deadzone. Releasing returns the pad to its home anchor. The campus arrow drives `campus_jump` independently
of the stick and hand. Only the hand sets `TouchActionButton.hold_action`. A short release taps the focused action,
including `interact_alt`. A hold of 0.2 s engages `campus_sprint` until release. Focus changes cancel pending taps
but preserve holds. Hiding the HUD, losing focus (`WM_WINDOW_FOCUS_OUT` is the only notice the Web build sends; `Player`
releases its held keys on it too) or cancelling a touch releases input without a tap. Behind a door's curtain
(`configure(…, at_door)`) `VirtualStick` still follows the thumb that holds it and walks on when the curtain opens, as a
held key does. It steers in window pixels, because the door can change the view under the thumb; after a window resize
it steers from the stick's new place.
`Interactable.prompt_offset` places the exit label
beside the door while leaving its hint and interaction area in place. The football and badminton HUDs reuse the basketball movement and jump arrows
and draw live captions on their own action button textures. Football selects the grey super texture when the local
player's super is unavailable. `ShootoutScreen`
handles direct `InputEventScreenTouch`/`Drag` (cancelling aim on touchcancel and pausing on focus loss) and `ShootoutHud` keeps the pause key at 44×44 and expands `PrevSpot`/`NextSpot` to 44×44
(and the Luyện tập `ArcadeHint` to 44 px high) on touch, `PianoResult` and `ShootoutResult` handle `&"pause"` Back, and `ClassroomScreen` adapts layout and safe area too. `ShellHudWiring` switches the shell's views and calls `PianoWiring.sync_touch()`. `web/shell.html`
asks a phone held upright to rotate; its card has a **Chơi toàn màn hình** button where the browser can go fullscreen (a
phone with its rotation locked) and a hint about the rotation lock on an iPhone.

**The page on a phone (`web/shell.html`).** The page under the game does not scroll, bounce or pull to refresh, and the
canvas takes no long-press menu, pinch or double-tap zoom; the page's own layers (Google's button, the rotate card, the
outage screen) keep the browser's defaults. `window.uitersScreen` owns fullscreen: `enter()`/`exit()` put the **whole
page** in fullscreen (not the canvas, as the engine's own fullscreen does, which would hide the HTML drawn over it) and
lock it to landscape while it lasts; `canFullscreen()`, `isFullscreen()`, `isStandalone()` (opened from the home
screen), `isIOS()` (an iPad too, which calls itself a Mac), `isMobile()` and `onChange(listener)` report the state. On a
phone the first touch that ends on the running game (the press on the logo) enters fullscreen, because a browser grants
it only inside the event of a gesture; `localStorage['uiters.fullscreen'] = 'off'` turns that off, written by
`choose(on)`, which Cài đặt → Toàn màn hình calls in a browser (`SettingsPage.apply_fullscreen`; the row shows the
page's real state and is hidden where a page cannot go fullscreen, an iPhone). Fullscreen taken by
another window (Google's popup) comes back at the next touch; fullscreen the player left stays off until the page is
opened again. In fullscreen the page holds Esc with the keyboard lock where the browser has one (Chrome, Edge), so a short
press stays the game's Menu and a long one leaves fullscreen; Firefox and Safari leave it at the first press. The same
touch asks for a screen wake lock, asked again when the tab comes back. `manifest.webmanifest`
(name, landscape, fullscreen, three icons) lets a phone add the game to its home screen; there is no service worker,
so the game still needs the network. **Back** on a phone's browser: `window.uitersBack` keeps one history entry of
the page's own (added at a touch, once the game listens), so Back comes to the game instead of leaving it.
`MobilePlatform.configure_back_handling()` registers the listener and `dispatch_web_back()` sends the scenes the same
`NOTIFICATION_WM_GO_BACK_REQUEST` an Android app gets, then asks for the entry again; the splash and the title call
`release_web_back()`, so the next Back leaves the page. An iPad's Safari calls itself a Mac, so
`TouchSettings.is_mobile_platform()` also asks the page (`page_is_mobile()`). `tests/web_screen.mjs` runs the page's
script in a simulated browser.

Tests: `ui_theme_test`, `ui_screens_test`, `hud_widgets_test`, `dialogue_box_test`, `toast_test`, `pixel_scale_test`,
`game_menu_test`, `touch_controls_test`, `touch_ui_conversion_test`, `android_platform_test`.

## 10. Audio, boot splash and loading

**Buses** (`default_bus_layout.tres`): Master, `Music`, `SFX`, `Piano`; the Cài đặt sliders set them (defaults
`SettingsPage.DEFAULT_VOLUMES`: Music 60%, SFX and Piano 80%). `UiAudio` (in
the shell's HUD) plays one cue per frame for focus, press, notice, item, quest and door (focus and confirm under 150 ms,
at a pitch within ±4%), emits `cue_played`, and watches every button
under the HUD; the shell plays a `LevelExit`'s own `sound` when the player goes through it (stairs and lifts have
none). `ClassroomAudio` (a child of `ClassroomScreen`) plays the last-seconds ticks, the applause and the right/wrong
cues; `MillionaireAudioController` (its sibling, PD-112) follows the snapshots: two cross-fading bed players on the Music
bus (Stream playback) and one sting player on the SFX bus, and while its `in_turn()` holds the shell reports a scored
match so the campus music is silent. `GameFeel` plays its tap, chime, jingle and soft loss sound (`assets/audio/shared/`) on the SFX bus.
Sound streams are synthesised by `tools/audio/make_{ui,bb,bd,fb,pl,pp,cl,gf}_sfx.py`, `make_cl_music.py` and `make_piano_samples.py` (pool's
table sounds are cut by `make_pl_sfx.py` from the CC0 recordings of `art_source/pool_sfx_papapley_v01`)
into `assets/audio/` (CI checks they are current). The hot seat's long beds are Ogg Vorbis, encoded by the same tool from
the WAV masters in `art_source/classroom_hotseat_v01`; a sound that must answer at once, and a match's loops (browser
samples), stay WAV. Per-game sound sets are data (`versus_sounds.tres`,
`football_sounds.tres`, `badminton_sounds.tres`); the piano plays through `PianoVoices`. Pool has its own player,
`PoolAudio` with a `PoolSounds` list (`pool_sounds.tres`): it plays the hits the simulation reports (`PoolSim.hits`),
each as loud and bright as it was hard, from one of several variants, on its side of the table (2D players placed on
the screen), from a pool that counts ticks instead of asking the players, with one long, non-looping sound of
balls rolling under them and silence at rest. Pool selects brighter ball takes for harder hits and trims secondary
contacts during a break. The cue and ball envelopes are baked into the WAVs. Table tennis uses its own unchanged set. It is written for the Web build's Sample playback: the sounds are
registered as samples when the table opens, their levels leave headroom for a break since nothing limits the sum,
and nothing loops, because the Web audio driver repeats a looping sample by starting it again on the browser's
`ended` event, with a gap each time round ([POOL.md](POOL.md) §8). `VersusAudio` registers its cues and loops as
samples in `setup()` too; its crowd is two players that cross-fade before the file ends, so it has no gap; its music
still loops that way.

**Campus audio.** `CampusAudio` (`scripts/audio/campus_audio.gd`, a child of the shell's `Game`) plays the campus's
music and ambience by zone from a `CampusAudioConfig` (`data/audio/campus_audio.tres`; `CampusAudioZone` entries in
`scripts/data/`). `GameShell` binds it to `LevelHost`, `ModeController`, `NetClient` (piano sessions in the level) and
`UiAudio` (jingles), with `PianoWiring.is_open` for the player's own piano. Each frame it reads the zone
(`CampusAudioConfig.zone_for`: an interior is its zone; on the campus, the nearest `LocationTrigger` anchor within the
zone's radius, kept for `edge_margin` past it, else the default zone) and the situation from the mode (explore,
dialogue, minigame, the piano), and targets levels through `CampusAudio.levels()`. Two ambience players cross-fade in power immediately.
The Music bus carries ambience 6 dB below the score outdoors (8 indoors and in the canteen). A new song waits for 1.25 s
of continuous presence, then `AudioStreamInteractive` switches on the next bar for matching tempi (immediate otherwise).
Music rests 20–40 s after one or two loops. `hold_music(true)` keeps the music out, ambience going on, until
`hold_music(false)` lets it in from its beginning, even out of a rest (`GateOpening`). The shell supplies the match situation through a callable. Scored matches and
piano silence the campus score. During active shootout play only, the court's `AudioStreamSynchronized` enables
its second stem at unity relative to the ducked parent. Footsteps use SFX every 40 px with gain and pitch variation
and no adjacent repeats. The door cue belongs to the level exit. Every player uses Stream playback: the Web build mixes both stream
types in the engine (checked on a Web export: the cross-fade and a layer's volume change both sound), while Sample
playback plays neither. On Web, TitleScreen passes the prior press to the shell. Standalone shells wait for a key, click or touch. An empty entry plays nothing; the files
needed and their credits are in `assets/audio/campus/README.md`.

**Later packs (PD-121).** "Web Hosted" leaves out what `CampusAudio` plays. When `CampusAudio.is_complete()` is false the
shell adds a `WebPack` (`scripts/main/web_pack.gd`), which downloads `index.<version>.campus_audio.pck` into the page's memory,
adds it with `ProjectSettings.load_resource_pack` and lets `CampusAudio.use_config()` start. Nothing in the first pack may
`preload` a file of a later one; the Web export check compares both packs together.

**Download progress (PX-47).** `window.uitersDownload` in `web/shell.html` counts the engine's two downloads itself, because
the engine reports unpacked bytes (the `.wasm` is 60 % of those and 31 % of the traffic). `deploy/web_size.py` writes each file's
brotli and gzip size and the curve from unpacked to sent bytes into the release's `index.html`; the page picks the size by the
answer's `Content-Encoding` and shows "Đang tải… 42% · 6,2 trên 14,8 MB". A plain export has no sizes: uncompressed files
show their own, any other encoding a percent only. The engine's loader never hears of a body that breaks, so
`uitersDownload` also finishes such a download: after an error, an early end or 20 s of silence it asks for the file again
(5 tries in all) and leaves out the bytes the engine already has. When that fails too, the outage screen below takes over.

**Before Web startup (PD-117).** `deploy/build_outage.py` inlines the title background and login portrait in
`game/web/outage.html`. The Cloudflare Worker can serve it on a failed game page request
([DEPLOYMENT.md](DEPLOYMENT.md) §5). The hosted release embeds the same dialogue in an inert HTML template.
If the loader is missing or a download of the engine or the pack fails, the shell replaces the loading and rotation
overlays with an imported copy of that template. Only the active outage screen polls Caddy's `/healthz`.
After an `ok`, it reads the live entry page without caching and checks the current release's JS, WASM and PCK
with HEAD requests. Success reloads the original URL including any match fragment.
`Engine.load` exposes the WASM fetch error that Godot 4.7.2's `startGame` alone
does not propagate. Unsupported browsers (WebAssembly SIMD is checked too) keep the feature-specific notice. After
startup, `ConnectionWiring` owns connection failures (§9).

**When only a reload helps.** `window.uitersBroken` in `web/shell.html` shows a card with a **Tải lại** button over the
page: the browser took the WebGL context away (Godot cannot rebuild its resources; the page's listener also stops the
engine's English alert), the engine crashed (an uncaught `WebAssembly.RuntimeError`, or a `RangeError` for the call
stack), or everything arrived and the engine did not start (too little memory, a browser that cannot compile it). Those
failures do not use the outage screen, whose polling would reload the page again and again while the server is fine.

**The scissor answer.** The engine's page code asks WebGL for `SCISSOR_TEST` in every frame, which waits for the browser's
graphics process (1.3 ms on a desktop). `web/shell.html` keeps the answer from `enable()` and `disable()` instead.

**Boot splash (PD-071).** `scenes/boot/splash.tscn` (`BootSplash`) plays the logo, voice and music from
`BootSplashConfig` (`data/boot/boot_splash.tres`). On the Web it continues the page's loading screen in
`web/shell.html` and waits for a press ("Nhấn để bắt đầu") before sound. That press is also the title's Bắt đầu
(ONB-02): the intro then ends in the game (`TitleScreen.enter_game`), and a click during the intro goes there at once.
Web and desktop play the full slogan on the first start (`boot/intro_seen` in `LocalSettings`). Later the Web press
goes straight into the game and desktop opens on the title. Android plays the full slogan on each cold start.
The title is added under `TitleHost`, so the splash's music plays on without an autoload. Web and desktop load the
title and `game.tscn` before the intro, once the splash is on the screen (on the Web with "Đang khởi động…" under the
logo): the load compiles nearly all scripts and holds the main thread. For the same reason `BootSplash` and `TitleScreen` never
name a class of the game such as `GameShell` or `NetClient`, which would compile it with them (`boot_order_test`).
Android Hosted keeps the white system splash during engine initialization.
The USB debug preset uses Godot's static UIT emblem on white. The Android intro starts the slogan as soon as it
shows the complete logo and loads the other scenes on entry. Android displays “Đang tải game…” before loading the shell. Threaded loading
failed to resolve classes. A short probe connection warms up the server route.
Quay lại from login returns to the splash, which then skips the intro (`intro_played`).

**Into the game.** `TitleScreen.enter_game` instantiates `game.tscn`, gives its `NetClient` the server URL and changes to it;
`GameShell` loads the campus through `LevelHost`.

Tests: `boot_splash_test`, `boot_order_test`, `ui_audio_test`, `campus_audio_test`, `versus_audio_test`.

## 11. Testing and CI

Strategy and harness: [TESTING_STRATEGY.md](TESTING_STRATEGY.md). Suites extend `SceneTreeTest`
(`game/tests/support/scene_tree_test.gd`, PD-005; no GUT or GdUnit4, PD-016) and print
`<SUITE>: N checks, M failures`.

- **`game/tests/suites.txt`** lists every Godot check in order, one line each: `kind | seconds | arguments | label`.
  Kinds: `import` (`--editor --quit`), `check` (exit 0 and no `SCRIPT ERROR`: the smoke run and the builder checks),
  `export` (`export_overrides_check.gd`: the Web and server exports keep every scene's properties and the data resources) and `suite`. A new suite is
  added here in the same change.
- **`tools/run_godot_suites.py`** runs them: all in order locally, `--jobs n` suites at a time (CI uses 2), `--shard k/n`, `--only <name>` and `--list`.
  The Godot binary comes from `--godot`, `$GODOT` or `godot` on PATH.
- **`.github/workflows/ci.yml`** runs them on GitHub Actions for every pull request, push to `main` and run by hand: `lint`
  (actionlint), then `godot-tests` in 4 shards (`--shard k/4`), `python-tests` and `web-export` side by side, the last building the release
  with `deploy/build.sh`, summed up by `ci`, the required check ([TESTING_STRATEGY.md](TESTING_STRATEGY.md)). On a pull
  request `tools/ci_scope.py` skips the Godot checks when only documentation changed.
- Its job `python-tests` runs `tools/run_python_checks.sh`, the authoritative list: `tools/validate_repo.py`,
  `tools/check_ai_config.py`, the `--check` of every generator (campus data, asset index, beatmaps, sounds and the code-drawn art in
  `game/art_source/`), the quiz question check (`tools/check_questions.py`) and every
  `tests/test_*.py`, several at a time.
  Before them it scans the tree for secrets with a pinned, SHA-256-checked gitleaks (`.gitleaks.toml` allows the two
  known test keys and the RFC 6455 sample key by value).
  The same job runs the Discord tools' tests, `node --test tools/discord/test/*.test.mjs` (PD-106; no npm package needed).
- **`.github/workflows/build.yml`** builds the release (`deploy/build.sh`, section 1) for `v*`
  tags or by hand and keeps it as an artifact; it deploys nothing.

## 12. Dependency and code rules

The rules are in [AGENTS.md](../AGENTS.md) (Architecture rules, Code, Protect existing work)
and [DESIGN_RATIONALE.md](DESIGN_RATIONALE.md) (Dependency rules, composition roots). Not stated there:

- Simulation state is in `GameState` or, online, in the server helpers and `AccountStore`.
- The shell and its helpers reach a level only through its `LevelFacade` (section 2).
- Stable IDs also use the prefixes `item_*` and `level_*`.
