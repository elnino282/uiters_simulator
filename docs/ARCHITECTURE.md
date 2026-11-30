# Technical Architecture — v0.1

> **Direction 2026-11-15: online only** ([ONLINE_PLAN.md](ONLINE_PLAN.md), [GDD.md](GDD.md)). This page describes the
> code that exists. G0b (below) removed most of Chapter 1; the dated sections after it (PR 1.1 to VS7) are history
> for what they describe as removed or out of the flow. Network and accounts exist since G1–G5a (PD-047, PD-048);
> minigames since G6 (PD-044…046): Ném bóng, and the piano since G7. Versus (G8, G9) is in
> [BASKETBALL.md](BASKETBALL.md) §4.7–4.8 and its side-view redo (G8R) in the first section below; then the Esc menu and
> friends (G10). Touch UI (Pha 1–4, PD-068 + Figma A00–A42 conversion) adds shared multi-touch widgets, `TouchUi` layout helpers, floating `TouchComposeBar`, Web portrait rotation/virtual-keyboard shell config, and desktop-reversible touch adaptations across onboarding, HUD, menus, Basketball Versus, Head Football, Piano, Shootout, and Classroom.

## G12: ĐRL, school years, student card, wardrobe, seasonal events (PD-075…077, 2026-11-28)

Design: [PROGRESSION.md](PROGRESSION.md). No autoload or plugin; schema 5 (a migration that keeps every row).

- **Ledger (G12a, PD-075).** `AccountStore` schema 5: `drl_events(id, player_id, source, ref, amount, day, created_at)`,
  unique per `(player_id, source, ref)`, and `players.mssv`, `players.drl_total` (cache), `players.last_login`.
  `DrlRules` (`scripts/progression/`, static) holds the points, the caps (minigames 20 a day, two lessons), the friend
  bonus (+20%, rounded up), the seasonal multiplier and the years (200 each, graduation at 800). `ServerDrl`
  (`scripts/net/server_drl.gd`, made in `NetServer.start()`) adds an award only for a peer in a room and listens to the
  sources: `ServerScores.round_recorded` (a saved round: +2, +1 for a record or a win; `add_score` now returns the row
  ID used as the ref), `ServerMatches.match_saved` (an online match, friends from `accounts.friendship`),
  `ServerClassroom.lesson_saved` (`ClassSession` now passes the real classmates), `ServerProgress.progress_changed`
  (first quest, first visits), the room entry (`on_room_ready`: saved progress from before G12, last week's Thủ khoa, the
  return after three days from `ServerLogin.previous_login`) and the gate check-in (`NetLobby.report_checkin`, campus
  only). After each award it sends `NetLobby.send_drl` (state with `gained`); `DrlWiring` (shell) shows "+N ĐRL".
- **Road and titles (G12b, PD-076).** `DrlMilestone`/`DrlMilestoneList` (`data/progression/drl_milestones.tres`);
  before each send `ServerDrl` grants the items of every milestone reached (`ServerProgress.grant(…, notify=false)`,
  one progress message) and reports `items`, `year_up`, `just_graduated`. Twenty new `ItemDefinition`s (new fields
  `title_text`, `limited`) are listed in both `server_main.tscn` and `game.tscn`. `TitleRules.pick` chooses the title
  (the player's choice in `AvatarLook.title`, else Thủ khoa > Chăm chỉ > the highest ĐRL title); `ServerDaily.titles`
  is set by `NetServer._titles_of`. `RemotePlayer.year` (replicated like `title`) and `OverheadLabels.set_year` draw the
  7x7 badge before the name. Graduation: `ServerDrl.graduated` → `NetLobby.send_announcement` to every logged-in peer
  (the graduate's room celebrates); the shell shows `Celebration` (banner + CPU confetti) and a system line.
  `RewardDialog` (Figma 28) shows milestone items when the player is free (it holds MENU while open).
- **Seasonal events (G12e, PD-077).** `SeasonalEvent`/`SeasonalEventList` (`data/events/events.tres`), `SeasonRules`
  (static). `ServerDaily.picked()` replaces the third challenge with the event's; the state names the event;
  `ServerDrl` grants the event item when its challenge is done and applies the multiplier through
  `ServerDrl.multiplier`. `--event-now=<id>` (`NetConfig.event_now`, dev only). Levels list `SeasonalDecor` nodes in
  `LevelFacade.decorations` (display-only props `scenes/props/xmas_*.tscn`); the shell shows them for the daily state's
  event.
- **Student card (G12c).** `StudentCard` (`scenes/ui/student_card.tscn`, built by its script) is the one card for the
  login screen (with Đậu Đậu), the Thẻ SV page and the `MiniCard`. The MSSV is read from the Google email at each login
  (`LoginRules.mssv_from_email`; `--dev-mssv` for dev logins) and the Khoá from it (`LoginRules.cohort`); both travel
  in the ĐRL state. `PlayerPicker` (a Node in the shell) finds the room member under the mouse or a tap from
  `PlayerCardWiring.members_here` (no physics); `NetLobby.request_profile` → `send_profile` (same room only) →
  `MiniCard` (Figma 27) with Kết bạn through the friends channel.
- **Wardrobe (G12c/G12d, PD-076).** `AvatarCatalog` gains `bags`, `helds`, `cards` (kinds `bag`, `held`, `card`,
  optional) and `AvatarOption.full_body`; the Mũ slot keeps the kind ID `accessory`, so saved looks read unchanged.
  `Paperdoll` draws body → bottom → top → lanyard (the chosen card) → bag → held → hair → accessory, and a full-body top
  hides the bottom. `WardrobeScreen` is rebuilt by its script with two sub-tabs (Thẻ SV, Figma 25; Tủ đồ, Figma 26):
  seven slots, seven categories (`wardrobe_prev`/`wardrobe_next`, Q/E), a six-column grid with locked, worn, new
  (per-device "seen" list in `LocalSettings`) and limited states; pressing wears at once and closing saves once. The
  menu's first tab carries a red dot (`GameMenu.set_tab_dot`) while something new is unseen. The server's strict look
  check covers the new kinds and the title through `owned_options`.
- **Wardrobe stage (2026-11-28, `dev`).** The Tủ đồ page is a "Sân khấu nhân vật": `WardrobeStage`
  (`scripts/ui/wardrobe_stage.gd`, a code-built `Control`) owns the preview only: the room backdrop and platform drawn
  on whole pixels, the `Paperdoll` ×4 with its `OverheadLabels`, the auto-turn (a quarter every 2.5 s until the player
  turns it; `reset()` on open) and the celebration when something is worn (`celebrate()`: face front, 4 px hop,
  pixel sparkles). `WardrobeScreen` keeps the model and places the ten worn icon slots on the stage's sides, the icon
  category tabs (icons in `CATEGORIES[i][2]`), the ×2 icon grid (in a `ScrollContainer`) and the details.

## UIT Badminton (PD-074; playtest build 2026-11-25, rules and art 2026-11-26, campus, stamina and slide 2026-11-27)

A minigame module on the pattern of PD-045, on the campus since 2026-11-27 (part b) and still runnable by itself.
Design, numbers and the playtest sheet: [BADMINTON.md](BADMINTON.md).

- **On the campus:** two `MinigameEntry` nodes (`World/BadmintonCourts/Court1`, `Court2`, `game_id = &"badminton"`,
  `court_id = &"loc_badminton_court_1/2"`) at the centres of two generated court areas, with three display-only
  courts painted in each (`scenes/world/badminton_court_markings.tscn`, instanced in `main.tscn`). `GameShell` owns
  a `BadmintonWiring` (a Mediator like `FootballWiring`: it holds the `MINIGAME` mode and shows, in `MinigameHost`,
  the inherited versus menus `badminton_{mode_menu,difficulty,how_to,result}.tscn` and the match
  `badminton_versus.tscn`). `BadmintonVersusScreen` extends the playtest's `BadmintonScreen` (same match loop, HUD and
  records), replaces its cards with the shared `VersusPause` and reports `match_finished(summary)`. Online the
  wiring opens and finishes a round `badminton_npc`; the server's `BadmintonScoreGame` (extends
  `NpcMatchScoreGame`) checks the place (`data/minigames/badminton/courts.tres`), a minimum length and that the
  score is a finished badminton score.

- **Core** (`game/scripts/minigames/badminton/core/`, headless, 60 Hz, pixels and seconds):
  - `BadmintonParams` (Resource, `data/minigames/badminton/match.tres`): every tuning number; the script defaults are
    the table.
  - `BadmintonFlight` (static): `tick(at, velocity, params)` is the only integrator of the shuttle (gravity and a
    linear drag on each axis); `landing()`, `height_at()` and `path()` fly it ahead. Positions move in distances
    from the net's line on a 1/256 grid, so mirrored play gives exactly mirrored numbers.
  - `BadmintonPlayer`: `enum Action { LEFT, RIGHT, JUMP, SWING, DASH }`, running, jumping, the swing's phases
    (wind-up, active, recovery; longer after a swing through the air), the slide (travel, then getting up) and the
    stamina they spend (`stamina`, `tired()`; rest gives it back).
  - `BadmintonMatch`: `step(left_keys, right_keys)`, `signal event(kind: StringName, seat: int)` (`swing`, `serve`,
    `hit`, `net`, `tape`, `floor`, `point`, `match`) with the detail in fields (`last_shot`, `last_grade`, `hit_at`,
    `point_reason`, `landed_at`, `stats`). Phases `COUNTDOWN`, `SERVE`, `RALLY`, `POINT`, `FINISHED`. It holds the
    rules (lines, scoring to 7 by 2 with a cap of 10; a real net: mesh `NET_DEPTH` below the tape and open under it,
    so a shuttle under the net is a fault, event `under`; the serve: the server stands still, the receiver waits
    behind `SERVICE_LINE`, a serve that falls before the far service line is a fault), the shot from the contact's
    place, the touch (drop), the block of a smash, the grades and the assists; a slide saves a low shuttle ahead of
    it (there is no automatic lunge), and events `whiff`, `slide` and `tired` tell the stamina's story. No clock, no
    RNG; `copy_state_from()` copies a match.
- **Computer player** (`ai/`): `BadmintonAI.decide(sim) -> int` returns its seat's button mask from what it reads of
  the match with `BadmintonFlight`; its level is a `BadmintonAIParams` resource (`ai_{easy,normal,hard}.tres`) and
  its RNG is seeded.
- **View** (`view/`): `BadmintonArt` (extends `VersusArt`; reads `data/minigames/badminton/side_court_v01.json`
  and `athlete_bd_frames.json`, written by the scripts under `game/art_source/bd_side_v01/`),
  `BadmintonCourtView` (Node2D: the backdrop layers, the court, the net's back layer under the athletes and its
  front layer over them and the shuttle, the shuttle in 16 directions, shadows, words, sparks, shake, hitstop, the
  trail, `VersusAudio` with `badminton_sounds.tres`; it interpolates between ticks and never writes to the match),
  `BadmintonAthlete` (the badminton moves of the v02 athlete and the racket sprite on each frame's hand point; for a
  moment after contact the racket points at the shuttle; a stamina bar under the feet), `BadmintonVersusScreen` (the
  campus match) and `BadmintonScreen` (the playtest scene
  `scenes/minigames/badminton/prototype.tscn`: setup, match, pause, result; records in `LocalSettings`, section
  `badminton`).
- **Input:** `bd_left`, `bd_right`, `bd_jump`, `bd_swing`, `bd_dash` (Shift) (PD-046: keys the game already had).
- **Sound:** `tools/audio/make_bd_sfx.py` synthesises nine cues into `game/assets/audio/badminton/` (helpers of
  `make_bb_sfx.py`; `--check` in `assets.yml`); crowd, whistle and music are the basketball set's.
  `run/main_scene.badminton_playtest` makes the scene the main scene of an export with that feature tag.
- **Not built:** a touch HUD, a lesson-by-lesson tutorial, daily challenges, online play, unlocking rivals by
  stars. The art and the sounds are drafts waiting for the owner's review.
- **Tests:** `badminton_core_test`, `badminton_ai_test`, `badminton_balance_test` (pure), `badminton_prototype_test`,
  `badminton_campus_test` (the shell: entries, menus, match, pause, result, the server's rules).

## Lớp học C6: lecturer, golden question, roll call, podium (2026-11-24)

- **Golden question:** when a lesson starts the session draws at most one (`ClassParams.golden_chance`, never the
  first question). Its `question` message carries `golden: true` and it is scored with the `golden` flag
  `ClassRules` has had since C2: points tripled, any wrong answer costs `golden_wrong`, no answer costs nothing, in
  both rounds. The HUD shows the chip "Câu vàng ×3 · sai -500" in place of the subject's.
- **Surprise roll call:** at most one a lesson (`roll_call_chance`), on the board of one question, which then stays
  `roll_call_ms`. One real player of the lesson is called, and one NPC when there is one. Message `roll_call` (open:
  `names`, `me`, `ms`; then `answered` to the one who pressed; then `done` with the results). Client RPC `present`,
  action `cl_present` (Space) and a "Có!" button. Whoever was called and did not answer loses `roll_call_miss`.
  NPCs miss by `ClassBot.misses_roll_call()`. The outcome reaches the player as a notice, since the next question
  replaces the panel at once.
- **Lecturer:** `TeacherLines` (`scripts/minigames/classroom/core/`, data `teacher_lines.tres`) holds a few lines for
  each event: open, a run of three right answers (named), nobody right, everybody right, the golden question,
  nobody raising a hand, the roll call, a missed roll call (named), close. The session picks one with its own RNG
  and sends `teacher {event, speaker, text}` to the whole room. In the level the lecturer is an ordinary NPC
  (`npc_lecturer_bien`, a 16x32 paperdoll by `avatar_json`, no new art) under `World/NPCs`, with an `OverheadLabels`
  child the crowd knows (`ClassroomCrowd.teacher_talk`): the line shows in a bubble over his head for anyone in the
  room, and in a bar at the bottom of the HUD of the seated (it outlives the frames above it, 4.5 s).
- **Podium:** phase `PODIUM` (`podium_ms`, 0 skips it) after the last board and before `RESULT`; message `podium`
  with the top three (NPCs included), the player's rank and the time. The HUD draws three steps with names and
  scores. Characters do not walk to a podium in the room.
- **Tests keep control:** suites that check exact scores or timing set `golden_chance`, `roll_call_chance` and
  `podium_ms` to 0 on their own copy of the parameters; `classroom_events_test` turns them on.

## Lớp học C4: round 2, raise a hand (2026-11-24)

A lesson is now both rounds (`ClassParams.rounds_played` 2): questions 6 to 10 are round 2.

- **`ClassSession`** gained three phases: `HAND` (after the reading time the answers show and hands may go up for
  `r2_hand_ms`; the server orders them as they arrive and the second hand closes the window), `TURN` (the hand whose
  turn it is has `r2_answer_ms` to answer; everyone else in the lesson may guess Right or Wrong, first guess only) and
  `PASS` (after a wrong or missing first answer, `r2_pass_ms` before the second hand's turn). A hand raised during the
  reading time locks its player out for `r2_early_lock_ms` once hands may go up. Nobody raising goes straight to the
  reveal and nobody scores. Points are `ClassRules.round2_points` and `guess_points` (unchanged since C2). The
  reveal of round 2 stays `r2_reveal_ms`.
- **Grade book in round 2:** a question counts as right for whoever answered it right **or guessed right on a turn
  of it** (`Member.counted`, once a question). Without this a lesson of ten could hardly reach the pass share, since
  only one or two players answer a round 2 question. This reading was chosen while coding; the owner has not ruled
  on it.
- **Messages:** `question` carries the real `round`; in round 2 `choices` carries `hand_ms` instead of `answer_ms`;
  new kinds `hands` (to the whole room: seats and names in order, and the seat answering), `turn` (whose turn, `me`,
  the time), `pass`, `guesses` (to the one answering: the class's tally) and the round 2 `reveal` (`turns`, `my_turn`,
  `counted`, `points`). Client RPCs `raise_hand` and `guess(number, right)` on `NetClassroom`; `answer` in a turn is
  taken only from the one whose turn it is.
- **NPCs** raise by `ClassBot.hand_delay_ms()`, answer with `choose()` and guess with `guess()` after
  `bot_guess_min_ms`…`bot_guess_max_ms`.
- **Client:** `ClassroomScreen` has a mode per moment (`tap`, `hand`, `answer`, `guess`, `wait`): a Giơ tay button
  (Space, the new `cl_raise_hand` action) that then says the player's place, the four answers always shown but
  tappable only in round 1 and on the player's own turn (with the class's tally on a chip), two buttons Đúng and Sai
  (keys 1 and 2) on someone else's turn, and a reveal that lists the turns. Every control is a button as well as a
  key (touch). `ClassroomWiring` routes the new kinds and marks raised hands in the room: `ClassroomCrowd.show_hands`
  for NPCs and `RemotePlayer.hand` (client side) for members, drawn by `ClassroomCrowd.draw_hand` (a mark beside the
  head: the paperdoll has no raised-arm frame).
- **Known limits:** during a question the answer tiles cover most of the room, so the marks are seen mainly around
  them; NPCs raise fast (`bot_hand_min_ms` from 250 ms), so a real player wins a turn only by pressing at once: to
  tune in the playtest.

## Lớp học C7: saved lessons (2026-11-24)

Round 3 (C5) was dropped by the owner the same day: a lesson is two rounds of five questions (`ClassParams.rounds`
2; 7 questions of the day's subject and 3 of UIT life). C7 follows PD-067 point 7; no schema change.

- **Saving:** `ClassSession.on_result` (a Callable the server sets) is called for each real player when a lesson
  reaches its result, with `{subject, score, correct, total, rank, count, passed}`; what it returns joins that
  player's `result` message. `ServerClassroom._save_lesson` calls `ServerScores.record_server_round(peer, "classroom",
  subject, score, correct / total, detail)`: the first save path with no client summary. It answers
  `{saved, best, new_record, week_total, week_rank}`, to which the classroom adds `passed_lessons` and
  `lessons_to_pass`. NPC classmates are never reported, so never saved. `round_saved` fires, so the daily list and the
  title refresh.
- **`ClassroomScoreGame`** (`scripts/net/score_games/`): game `classroom`, variants are the subjects a lesson can be
  on. `is_at` is never true, so a client cannot open a round of it. `ScoreGame` gained `week_adds_up()` and
  `board_extra()`: the classroom's week is the **sum** of the week's lessons (`AccountStore.sum_board`, `sum_place`),
  all time stays the best single lesson. Its board carries the grade book (`passed`, `lessons_to_pass`, from
  `AccountStore.passed_count`: rows whose accuracy reaches `ClassParams.pass_ratio`) and last week's first place
  (`champion`).
- **Thủ khoa:** `ClassroomScoreGame.champion_title` gives "Thủ khoa <short name>" to the first place of a subject's
  summed scores of the week before (`ClassSubject.short_name`, so the title fits a name tag). `ServerDaily.extra_title`
  (set to `ServerClassroom.champion_title`) comes before "Chăm chỉ"; the title travels as before
  (`RemotePlayer.title`).
- **Client:** `ClassroomWiring` asks for the subject's board when the lobby shows and after each result
  (`NetClient.request_board("classroom", "", subject)`). `ClassroomScreen` shows **Sổ điểm** in the lobby (passed
  lessons of 5 or "Đã qua môn", best lesson, this week's sum and rank, last week's Thủ khoa) and, on the result, what
  was saved ("Đã lưu · kỷ lục mới!", the week, the grade book) beside the leaderboard (`PianoBoard`, reused, with its
  Tuần này / Mọi lúc tabs).
- **Daily challenges:** two classroom challenges joined the pool (a whole lesson; three right answers in a lesson).
- **Report:** `tools/playtest_report.py` has a Lớp học table (lessons, players, mean accuracy, passed share).
- **Not done:** the certificate ("bằng khen") of a passed subject has no place to show yet (there is no profile
  screen); the leaderboard shows only inside the classroom.

## Giao diện cảm ứng (PD-068, Pha 1–4 — 2026-11-24)

Chi tiết lộ trình: [ANDROID_UI_PLAN.md](ANDROID_UI_PLAN.md). Không thêm autoload và không đổi logic mô phỏng (`Player`, `MatchSim`, `FootballMatch`, `PianoJudge`).

- **`TouchSettings`** (`scripts/state/touch_settings.gd`): đọc/ghi mục `settings/touch_mode` (`auto` / `on` / `off`, mặc định `auto`) qua `LocalSettings`. Chế độ `auto` bật khi chạy trên `web_android` / `web_ios` / `mobile` hoặc sau lần chạm màn hình đầu tiên trong phiên (không dùng `DisplayServer.is_touchscreen_available()` để tránh bật nhầm trên laptop màn cảm ứng).
- **Widget dùng chung** (`scripts/ui/touch/`):
  - `TouchInput`: bơm trạng thái nhấn/nhả và `strength` vào `InputMap` qua `Input.parse_input_event(InputEventAction)` để đồng nhất cho cả polling và `_input`/`_unhandled_input`.
  - `VirtualStick` và `TouchActionButton`: tự đọc đa chạm (`InputEventScreenTouch`/`Drag` theo `event.index`) kèm chuột để test trên PC; tự `release_all()` khi ẩn hoặc thoát cây; `TouchActionButton` vẽ mũi tên pixel (`KeyCap.ARROW`) cho `"←"` và `"→"`.
- **Pha 1 — HUD khám phá & sửa đầu vào** (`CampusTouchHud` trong `game.tscn`): hiện khi `EXPLORE` và cảm ứng đang bật, ẩn `KeyHints`, tự đẩy `VirtualStick` lên trên `ChatPanel` khi trong phòng. `SignView` và `CampusPixelMap` chuyển sang `_unhandled_input` (`GameplayRoot` đồng bộ bật/tắt `set_process_unhandled_input`); `DialogueBox` và `SignView` nhận chạm trực tiếp. `GameMenu` và `WardrobeScreen` có nút `%Close` phủ lên nhãn `Esc Đóng`; `ChatPanel` đóng khi chạm ra ngoài; `PianoCalibration` nhận chạm trên `BigKey`. `SettingsPage` có thêm hàng chọn **Cảm ứng** (`Tự động` / `Bật` / `Tắt`).
- **Pha 2 — Đối kháng Bóng rổ** (`VersusTouchHud`, `versus_touch_hud.tscn`): gắn vào `versus.tscn`, nhận `settings` từ `VersusWiring`. Hiện khi cảm ứng bật, có ghế (`my_seat >= 0`), không tạm dừng/kết thúc/đang mở `Cách chơi` và `touch_allowed` (tắt khi `VersusTutorial` ở `DEMO`/`DONE`). Cụm trái: `←`, `→`, `Thủ` (`move_down`); cụm phải: `Ném` (`bb_throw`), `Nhảy` (`bb_jump`), `Cướp` (`bb_steal`), `Lướt` (`bb_dash`), `Siêu` (`bb_super`, sáng khi đầy năng lượng); góc trên trái: `II` (`pause`). `VersusHowTo` mở khóa tab **Android** cho bóng rổ (`football_how_to.tscn` giữ `android_enabled = false` tới Pha 3); `VersusTutorial` thêm nút `%SkipDemo` ("Bỏ qua").
- **Pha 3 — UIT Head Football** (`FootballTouchHud`, `football_touch_hud.tscn`): gắn vào `football_versus.tscn`, nhận `settings` từ `FootballWiring`. Hiện khi cảm ứng bật, không tạm dừng/kết thúc/đang mở `Cách chơi` và `touch_allowed` (`FootballTutorial` ở `PLAY`). Cụm trái: `←`, `→` (`hf_p1_left/right`); cụm phải: `Sút`, `Nhảy`, `Siêu` (`hf_p1_kick/jump/super`, sáng khi có Siêu sút); góc trên trái: `II` (`pause`). `football_how_to.tscn` mở khóa tab **Android** với hướng dẫn bóng đá; `FootballTutorial` thêm nút `%SkipDemo`.
- **Pha 4 — Piano & Ném bóng** (`PianoTouchHud`, `piano_touch_hud.tscn`): gắn vào `piano_screen.tscn`, nhận `settings` từ `PianoWiring`. Vùng chạm 7 làn (`180..460 × 228..352`, 40 px mỗi làn) theo dõi từng ngón (`_finger_lanes`) hỗ trợ bấm hợp âm đa chạm đồng thời vào `pn_lane_0..6`, kèm nút `Tạm dừng` thay `PauseHint`. Ném bóng (`ShootoutScreen`) dùng sẵn vuốt chạm và nút `PauseButton` / `PrevSpot` / `NextSpot`.
- **Android thuần — vòng đời & nền tảng (`scripts/ui/touch/mobile_platform.gd`, 2026-11-27, đồng bộ `main` 2026-11-30):** `MobilePlatform` (helper tĩnh, giữ nguyên `PD-009`) xử lý nút/cử chỉ Back (`NOTIFICATION_WM_GO_BACK_REQUEST`) tại `BootSplash` (bỏ qua intro), `TitleScreen` (thoát) và `GameShell` (đóng `TouchComposeBar` → thoát onboarding về `TitleScreen` → bỏ qua hội thoại đang chạy → bơm action `&"pause"`), dịch lề safe-area cho `CampusTouchHud` trên màn cutout, ẩn tùy chọn `Toàn màn hình` trên `SettingsPage` khi chạy Android, và thêm fallback `"Xem thử trường (không lưu)"` trên `LoginScreen` khi chưa có Google OAuth plugin.

## Audit Sprint 4 (2026-11-24)

A reason to come back, and what is needed before the computer's levels can be balanced. The owner chose each approach
on 2026-11-24. New decision: PD-070. No autoload, plugin or schema change.

- **Matches against the computer are saved.** `NpcMatchScoreGame` (`scripts/net/score_games/`) is a `ScoreGame`
  (PD-056) for the basketball versus match (`versus_npc`) and head football (`football_npc`); the variant is the
  level. `VersusWiring` and `FootballWiring` (new `bind_net`) open a round when a match starts and send its summary
  when it ends, through the round protocol Ném bóng uses. The server takes a summary with two whole scores in range,
  the player's side and the round's level, after at least the match's length; it keeps the player's points as the
  score and `{against, won, seconds, stats, opponent_stats}` as details. Head football's place is
  `data/minigames/head_football/pitch.tres` (`CourtAreas`). Nothing is earned and no leaderboard shows these rows.
  Offline nothing is sent.
- **Balance report:** `python tools/playtest_report.py --db <uiters.db>` reads the database read-only and prints, per
  game and level, matches, players, win rate, mean scores and a verdict against a proposed win-rate band, plus Ném
  bóng and piano tables. A level is judged only with five players and three matches each. The procedure is
  [PLAYTEST.md](PLAYTEST.md). The computer's parameters are unchanged: the development database held no saved round.
- **Daily challenges (PD-070):**
  - `DailyChallenge` / `DailyChallengeList` (`scripts/data/`), the pool `data/daily/daily_challenges.tres` (nine
    challenges over four games), and `DailyRules` (`scripts/daily/`, static): the Vietnam day, `pick` (three
    challenges from three games, seeded by the day's number), `progress` (rounds, score, accuracy or a detail; best
    round or the day's total), `all_done`, and the title.
  - `ServerDaily` (`scripts/net/`) keeps nothing: `state(player, now)` reads the day's rounds
    (`AccountStore.rounds_between`) and returns `{day, challenges: [{id, text, progress, target, done}], done, total,
    title}`. `NetServer._refresh_daily(peer)` runs on `room_ready` and on `ServerScores.round_saved`: it sends the
    list (`NetLobby.send_daily` → `NetClient.daily_received`) and sets `RemotePlayer.title`.
  - `RemotePlayer.title` is replicated on change (remote_player.tscn property 5); `OverheadLabels.set_title` shows
    it as a paper tag sitting on the name tag (`Title`, `UiTagLabel`), only with a name; `PlayerProxy` follows it in
    shared interiors.
  - `DailyWiring` (`scripts/main/`, made by the shell) hands the list to `QuestHud.show_daily`, keeps the title for
    the player's own tag (set in `_refresh_bottom_hud`) and shows one notice when the last challenge of the day is
    finished in this session. `clear()` on leaving the room.
  - `QuestHud`: with no quest left, the card shows "<buổi> · Thử thách hôm nay", "Đã xong x/3" and one row per
    challenge ("… (2/5)" or "… · Xong"); the chip reads "Thử thách". It opens for `peek_seconds` when the list first
    arrives and when one more is done. A quest (or its "Hoàn thành" line) keeps the card until it is over.
- **Small fixes from audit item 14:**
  - one sentence for the throw everywhere: "Kéo lên phía rổ · thả để ném" (the court menu said "Kéo chuột để ngắm",
    the GDD "kéo ngược hướng ném"; the code is a swipe toward the hoop);
  - head football's "Sút trúng / sút": a kick that scores now counts as on target. Measured with an idle player
    against the easy computer: 16 goals by kicks but 6 of 21 shots counted on target before, 18 of 21 after;
  - `web/shell.html` renders Google's button into a fresh slot each time, so two calls in a row cannot leave two
    buttons. Not verified in a browser (no Web export here, no Google sign-in in tests).
- **Not done:** the balance table itself (needs the playtest), any change to the computer's levels, classroom
  challenges (C7), a streak or weekly goals.

## Audit Sprint 3 (2026-11-24)

The opening screens, the first interior and the classroom's wait. The owner chose each approach on 2026-11-24. No new
autoload, node type or decision.

- **Stretch mode and fonts (2026-11-25, PD-072, from the owner's branch `fix_font_building_opacity`):** the window
  stretch mode is `canvas_items`: the base is still 640x360 and `PixelScale` still picks whole-number scales from 2x
  up and a fraction below, but the canvas is drawn at the window's resolution, so the dynamic fonts are sharp. Body
  and UI text is Be Vietnam Pro (Medium, Bold; theme default 10 px, `OnlineSubheading` 16 px); display text
  (`UiTitleLabel`, `OnlineLogo`, `OnlineHeading`) stays Uiters Pixel v2. Pixel art keeps nearest filtering.
- **Building occlusion (2026-11-25, PD-073, same branch):** `BuildingOcclusionController` in `main.tscn` opens a
  small pixel window (clear inside, ordered-dither rim, opening by growing; 2026-11-28, it was a soft radial fade) in a
  building's upper sprites when they really cover the player, and `PlayerSilhouette` in
  `player.tscn` draws the player's rimmed silhouette over the occluder; `building_occlusion_test` covers both.
- **White ground (2026-11-25, owner):** the boot splash, the Web loading page and the game's icon use white
  (`#ffffff`), outside `upl_core_v1` on purpose: `ui_logo_uit_mark_v02` (the mark on white), `app_icon_uit_v02`
  (the emblem alone, no word and no frame). The splash's prompt and slogan are upper case in Uiters Pixel Bold 16 px (2026-11-28; they were
  Be Vietnam Pro Bold 20 px), in the logo's blue. Where the text below says "paper colour" for the splash or the loading page, read white.
- **Boot splash and loading screen (2026-11-25, PD-071):** the main scene is `scenes/boot/splash.tscn` (`BootSplash`,
  `scripts/boot/boot_splash.gd`): a light screen in the UI's paper colour, the pixel UIT logo
  (`ui_logo_uit_mark_v01`) in its middle with no frame, and text in the logo's blue. **Web:** the page's loading
  screen (`game/web/shell.html`, `window.uitersOpening`) is the first half of it: the same ground and the same logo
  at the same place (`LOGO`, `BLOCKS` in the page; `boot_splash_test` checks them against the scene and the config),
  drawn in blocks that get smaller with the download (16 → 1) over a thin progress bar. When the engine has started
  the page removes that screen and sets `window.uitersOpeningDone`; the splash, already drawn underneath with the
  logo whole, shows "Nhấn để bắt đầu" blinking under the logo (the press unlocks the browser's audio). The earlier
  loading screen with the owner's photo breaking into pixels was removed on the owner's instruction. **Desktop:** no
  loading page and no press; the logo steps through the blocks in the splash itself. Then the `AnimationPlayer`
  (`intro`, or `intro_web` without the logo's blocks; both built from `data/boot/boot_splash.tres`,
  `BootSplashConfig`) plays the voice with the slogan "Chọn UIT, chọn để dẫn đầu" shown in its three phrases, brings
  the music in under the end of the voice, and opens the light shutter on the title screen, which the splash hosts
  as a child so that the music it owns plays on over the title (it starts again when it ends); Bắt đầu takes the
  music down. The voice plays on every start: there is no shorter intro and no "seen" flag. A press, `ui_accept` or
  `ui_cancel` skips to the title. `BootSplash.intro_played` (static) lets a return in the same run skip the gate
  and the intro (`PauseMenu.TITLE_SCENE` points at the splash). In `_ready` the splash applies the saved volumes,
  loads the title and the shell (so Bắt đầu does not stop for a load) and opens one throwaway WebSocket connection
  to the server. Audio sources and rights: `game/assets/audio/boot/README.md`. `JavaScriptBridge.eval` returns a
  JavaScript boolean as an integer, so both the splash (`PAGE_DONE_JS`) and the title (`OPENING_DONE_JS`) ask the
  page for 1 or 0. The page's one picture, `opening/logo.png`, is copied beside `index.html` by `deploy/deploy.sh`.
- **Title screen:** the game's name is **UITERS** (`application/config/name` stays, so the
  user data folder does not move); it shows on the Web loading screen and on the login screen. The title screen had it
  on a wood plaque from audit Sprint 3 until the owner took the plaque off on 2026-11-25. Since 2026-11-25 (Opening Experience) the backdrop is the key art of the Sân cờ,
  `assets/ui/title/ui_title_flag_yard_v01.png` (640x360, still; built by
  `game/art_source/ui_title_flag_yard_v01/compose.py`) and the buttons are one
  row at the bottom, so the flags, the letters and the sign stay in view. The gate A render
  (`title_gate_a_v01.png`, `scripts/ui/title_backdrop_cli.gd`) is kept but no longer shown. The Web loading screen is described under "Boot splash and loading screen" above; a failed start shows a
  Vietnamese notice with Tải lại, and a blocked Google script shows a notice in the button's place. Motion,
  all by whole pixels, no fades: the buttons rise with a small overshoot, and
  Bắt đầu closes a two-bar ink shutter (0.3 s, 20 px steps) before the shell loads. `animate = false` shows the
  settled screen at once (tests, the screens preview).
- **Login screen:** the block sky, grass, road and gate are gone. It opens over the level like every other shell
  screen, behind a `#222034` 0.7 overlay, with the logo on its own plaque.
- **Classroom, "Vào học ngay":** `ClassSession.ready_up(peer, now_ms)` marks a seated player ready in LOBBY; when
  every seated player is ready the lobby ends at once (NPC classmates fill the room as before). A ready player who
  stands up no longer blocks the others; the flags clear when the next lobby opens. The 60 s countdown stays for
  everyone else. `state` carries `ready`. Path: `ClassroomScreen.start_requested` → `ClassroomWiring` →
  `NetClassroom.start_now()` (RPC `_start_now`) → `start_requested(peer)` → `ServerClassroom.start_now(peer, code)`.
  Measured alone: question 1 is on screen 38 ms after the press, 1.3 s after sitting down (was 60 s).
- **Classroom screen:** a locked answer tile turns to opaque palette greys (`UNPICKED_*`) instead of going
  half-transparent; the chips read "Hiệp 1 · …" (the lesson has one round until C4); the question uses
  `OnlineHeading` (32) or `OnlineTitle` (16) by width, never the size 24 the bitmap font cannot draw evenly.
- **Question bank:** 66 questions (was 30): ten for each of the six subjects and six about UIT, so a lesson of five
  no longer repeats within two sittings.
- **Staff as 16x32 paperdolls:** `npc_guide_an` and `npc_desk_staff` carry an `avatar_json` (UIT polo, lanyard) and
  are drawn by the player's paperdoll system. The gate guard stays 16x24: the paperdoll has no uniform yet.
- **Tòa A lobby surfaces:** the floor, carpet, walls and doorway of `toa_a_interior.tscn` each have an `Art`
  `TextureRect` child (tiled) over the old `ColorRect`, which stays as the node other code and tests address. The five
  images (`assets/interiors/toa_a/`: `floor_terrazzo_v01`, `wall_plaster_v01`, `carpet_runner_v01`, `wall_top_v01`,
  `door_mat_v01`) are drawn in code by `art_source/interior_toa_a_lobby_v01/make_lobby.py` from `upl_core_v1`
  (at most four colours each), manifest status `review`. Collision, anchors and the counter are unchanged.
- **CLC classroom surfaces:** the same treatment in `toa_c_classroom.tscn`: an `Art` child over the floor, the
  front wall, the three wall tops, the three large windows, the four high windows, the four door panes, the six
  curtains and the two air conditioners (24 nodes, eight images `assets/interiors/toa_c/class_*_v01.png`, drawn by
  `art_source/interior_toa_c_classroom_v01/make_classroom.py`, status `review`). The floor seams and the skirting are
  part of the art, so `FloorSeams` (15 lines) and `Skirting` are gone. `Floor` stays the `ColorRect` the server's box
  and `classroom_room_test` read. Desks, the lecturer's desk, the whiteboard and the projector screen are unchanged.
- **Not done:** the guard's 16x32 uniform; art for the desks, the whiteboard and the lecturer's desk.

## Audit Sprint 2 (2026-11-24)

- **Campus map drawing:** `CampusPixelMap` reads the layout once (`_load_layout`, `layout_loads` stays 1) and keeps
  every lawn, road, pavement and building as one `ArrayMesh` of coloured triangles in world space (12,887 triangles),
  drawn with `draw_mesh` under the fit transform: one draw call instead of 1,413 polygons triangulated and drawn every
  frame. `set_panel` only refits (`_fit`). The map redraws when the pin blinks or the player's marker moves, not every
  frame. Measured on the development Mac without vsync: map open 23.98 ms → 1.39 ms a frame (1,629 → 242 draw calls),
  `set_panel` 164 ms → 0.01 ms, coming back from an interior 184 ms → 4 ms.
- **Scaling (PD-069):** `PixelScale` (`scripts/main/pixel_scale.gd`, static) keeps whole-number scaling whenever the
  window holds twice the 640x360 base and switches the root window to fractional scaling below that. The title screen
  and the shell call `PixelScale.apply(get_window())` every frame: in `viewport` stretch mode Godot 4.7.2 sends no
  `size_changed` signal and no `NOTIFICATION_WM_SIZE_CHANGED` to nodes when the window is resized (measured), so
  nothing can be listened to. `web/shell.html` places Google's sign-in button with the same rule. Measured: a
  1366x650 window shows the game at 1155x650 (85 % of the window, was 26 %); 1000x700 at 80 % (was 33 %); windows of
  1280x720 and more are unchanged (2x or 3x). Fullscreen is a setting in the Esc menu (the title screen's
  **Toàn màn hình** button was removed on 2026-11-28): fullscreen on a 1366x768 laptop is 2x.
- **Hidden campus nodes: measured and left alone.** The generated campus has 4,349 nodes in hidden Phase 02 layers
  (`ReviewLayer` 1,976, `RoadLayer` 727, `PavementLayer` 698, `GroundLayer` 650, `Details` 298). Packed as a binary
  scene without them, the campus loads in 131 ms instead of 133 ms and instantiates in 15 ms instead of 17 ms; memory
  goes from 185 MB to 172 MB. The owner chose not to change the builder for that.
- **Known limit:** `LoginScreen` moves Google's button on `root.size_changed`, which for the reason above does not
  fire while the viewport keeps its size; the button is placed when the screen opens and when the stretch changes.

## Audit Sprint 1 (2026-11-24)

Four slices from the quality audit; the owner chose each approach on 2026-11-24. No new autoload and no new game state.

- **Connection screen:** `NetClient` emits `connect_failed` (the server could not be reached) and `connection_lost`
  instead of a short notice. `ConnectionWiring` (`scripts/main/connection_wiring.gd`, created by the shell) opens
  `ConnectionScreen` (`scenes/ui/connection_screen.tscn`, above `MinigameHost`) and holds MENU until the player presses
  **Thử lại** (`NetClient.connect_to(server_url)`; a connection hands MENU to the login screen) or **Xem thử trường
  (không lưu)** (`offline_started`: `RoomPanel.show_offline()` shows "Ngoại tuyến · Không lưu tiến độ" where the room
  would show). A game started without a server URL (tests, `main.tscn` alone) never sees it.
- **Play spots (PD-037 extension; GDD keeps one quest):** `LevelFacade.play_spots` lists where there is something to
  play (campus: the Tòa A door, the classroom door, basketball court 1, the football pitch; Tòa A: the piano).
  `CampusPixelMap.set_play_spots` draws a green square for each and the legend says "Điểm chơi". `PlaySpots`
  (`scripts/gameplay/play_spots.gd`, owned by `GameplayRoot`, session memory only) starts a tour when a quest completes
  while playing: with no quest step left, `GuidanceWiring.target_node()` returns the nearest spot the player has not
  stood at (the detector's focus marks it seen), so the same "!" and edge arrow lead on, and a toast says the map has
  them. A returning player, whose quest was already done, gets the markers but no arrow.
- **HUD (minimum, Figma layout kept):** in `GameShell._refresh_bottom_hud` the top-left corner holds one big panel at
  a time: the open quest card (`QuestHud.view_changed`) at the top, or the room panel with the quest chip under it;
  the room panel hides under any overlay. The emote bar stays hidden until there are emotes (`GameShell.EMOTES_READY`).
  `InteractionPrompt.avoid` (room, quest card, clock, chat, key hints) moves the prompt just past a visible panel it
  would cover. Measured in a room: 30.6 % of the screen covered before, 21–22 % now (the chat box is most of it).
- **Sound:** `tools/audio/make_ui_sfx.py` synthesises six UI cues into `game/assets/audio/ui/` (same approach and
  helpers as `make_bb_sfx.py`, PD-060; `--check` in `assets.yml`). `UiAudio` (`scripts/ui/ui_audio.gd`, a node under
  the shell's HUD, SFX bus) watches the buttons under the HUD as they enter the tree (focus tick, press blip) and the
  shell binds the notice (`Toast.message_shown`), item, finished-quest and door events; one cue per frame, the most
  important one. Ném bóng plays the versus match's cues through its own `VersusAudio`: the release, the rim, the
  board and the net. There is still no music or ambience on the campus.

## Audit Sprint 0 (2026-11-24)

Five fixes from the quality audit; no new system.

- **Inspection input (PD-033 amendment):** `GameplayRoot._on_mode_changed` calls
  `LevelFacade.set_inspection_enabled(CampusDebugKeys.inspection_allowed(exploring))`. The facade turns
  `_unhandled_input` on or off for the level root (the campus debug keys) and its camera (`PrototypeCamera` zoom).
  So the wheel and keys of a dialogue, a menu or a minigame no longer reach the campus, and a release export has no
  inspection keys. `main.tscn` run alone (no shell) keeps them.
- **Toast and clock:** `Toast.below` (set to `ClockPanel` in `game.tscn`) puts a notice 4 px under the clock while
  the clock shows, and back at the top margin when it hides. Before, the clock was drawn over the notice.
- **Map names:** `CampusPixelMap.configure()` clears its building and gate names before it reads them again
  (`set_panel` calls it on every level bind; the names piled up at two scales). Sprint 2 made it read the layout once.
- **Quest card:** `QuestHud.show_current()` hides the card when the loaded progress has no quest left to do, and the
  card's period row follows the clock (`ClockPanel.period_changed` → `QuestHud.set_period`, wired in `game.tscn`).
- **Dialogue:** Bình no longer explains the photo and album keys, which left the game flow in G0b.

## Sân thử UIT Head Football (2026-11-19)

`FootballScreen` nhận hai cụm action `hf_p1_*` và `hf_p2_*`, giữ các lần nhấn ngắn giữa hai tick và chuyển hai mặt nạ nút vào `FootballMatch.step` ở 60 Hz. Lõi `RefCounted` sở hữu bóng, hai cầu thủ, pha trận, giờ và điểm. `FootballParams` chứa thông số chung. Mỗi tick chia đường đi của bóng thành các đoạn nhỏ hơn nửa bán kính và giải quyết tiếp xúc đồng thời của hai người từ cùng một trạng thái. Classic và Hybrid thay luật tiếp xúc. Hybrid và WOW cùng dùng một luật; Super là tùy chọn thử riêng. Xà cao 145 px và đỉnh cú nhảy nâng chân khoảng 98 px. Trong cửa sổ sút, bóng trong `kick_reach` quanh hông, thấp hơn đỉnh đầu và không ở sau lưng thì bị sút, nên cú vô-lê thắng va chạm đầu và thân. Classic dùng hai góc cố định: căng, và lốp cho bóng trên gối hoặc bóng trên cỏ trong `chip_reach`. Hybrid lấy hướng từ `kick_origin()` tới bóng, cộng `kick_upward_bias` rồi kẹp góc. Gốc này nằm ngay dưới mặt cỏ, nên bóng trên cỏ càng sát chân thì càng bổng. Tốc độ tăng theo `kick_flat_bonus` khi cú sút càng căng. Bóng và cầu thủ dùng lưới vật lý 1/256 px để giảm sai số trái/phải.

`FootballMatch.preview_kick` dự báo cú sút trên bản sao trạng thái, dùng cùng bước 60 Hz và trả hướng sút, điểm tiếp xúc và loại va chạm đầu tiên trong 0,3 giây hoặc 96 px. Lõi ghi va chạm tại bước con để view vẽ đúng điểm trước khi bóng nảy. Hướng chân chốt theo phía có bóng khi bắt đầu sút. `FootballPitchView` vẽ mũi tên sát bóng và tối đa sáu điểm cho từng ghế và nhận signal va chạm để phát SFX và hiệu ứng. Hit-stop giữ hình sân hai tick chỉ khi có bàn, cứu thua hoặc Siêu sút (vòng 7); cú chạm thường chỉ rung nhẹ. Đồng hồ và input tiếp tục chạy. Scene độc lập và preset Web thử nghiệm dùng cùng điểm vào. Xem [hướng dẫn sân thử](HEAD_FOOTBALL_PLAYTEST.md).

**Trên campus (PD-066, Proposed).** Đường đi từ phím E tới trận như sau:
- `MinigameEntry` `World/FootballPitch/Entry` trong `main.tscn` (`game_id=&"football"`) được liệt kê trong `LevelFacade.minigame_entries`.
- `GameShell._on_minigame_requested` gọi `FootballWiring.open(court_id)`.
- Wiring xin mode `MINIGAME` và thay từng màn trong `HUD/MinigameHost`: Kiểu đấu (`VersusModeMenu`) → Độ khó (`VersusDifficulty`) → Cách chơi (`VersusHowTo`) → `FootballVersusScreen` → Kết quả (`VersusResult`). Thẻ Học chơi và nút trên trang Cách chơi mở `VersusTutorialMenu` → `FootballTutorial`. Lần đầu mở sân, wiring hỏi "Lần đầu chơi bóng đá?" một lần; chương đã xong lưu trong `LocalSettings` mục `football`.
- Các màn trên là scene kế thừa của màn bóng rổ cùng tên (`scenes/minigames/head_football/football_*.tscn`): bố cục chỉ nằm ở bản bóng rổ, bản bóng đá ghi đè chữ, phím, chip đội, `stat_keys` và nền (`CourtBack` đổi script thành `FootballPitchView` với `standalone = true`, `CourtFront` ẩn).
- `close()` trả mode về EXPLORE.

Trong trận, `FootballVersusScreen` sở hữu một `FootballMatch` (luật B kèm Super) và gọi `step` mỗi khung vật lý:
- ghế 0 lấy mặt nạ từ phím `hf_p1_*`;
- ghế 1 lấy mặt nạ từ `FootballAI.decide(sim)`.

AI hoạt động như sau:
- **Nhìn trễ:** giữ một bộ đệm trạng thái bóng dài `reaction_ticks` và chỉ nhìn bản cũ nhất. Khi cần đoán, nó ngoại suy bản đó tới hiện tại.
- **Chọn kế hoạch:** mỗi `think_ticks` chọn ATTACK hoặc DEFEND.
- **Sút:** dùng chính `preview_kick` của trận. Bản trace dài (`through`, đi qua các lần nảy cỏ và chạm khung, tới 700 px) cho biết cú sút có vào khung hay bị người chặn.
- **Tự bảo vệ:** không đánh đầu khi đứng sai phía bóng, nhảy qua bóng sát đất khi chạy về khung mình, và chống đổi kế hoạch liên tục.

**Tranh chấp và lưới an toàn** (`FootballMatch._touch_players`, `_separate_players`, `_check_stuck`):
- **Bóng bị ép:** khi hai lực đẩy ngang ngược chiều nhau, hai người bật lùi và bóng vọt lên.
- **Bóng dưới thân:** pháp tuyến luôn nằm ngang, nên bóng không bị dí xuống cỏ.
- **Bóng vắt trên hai đầu:** bóng nảy qua một bên.
- **Đầu chạm đầu:** mỗi tick tách tối đa `CLASH_PUSH`; người rơi xuống đầu người kia thì bật nhẹ lên.
- **Siêu sút:** thắng sút thường trong cùng bước con.
- **Bóng kẹt:** nếu bóng loanh quanh dưới 12 px trong `stuck_ticks` khi đang chạm người hoặc khung, bóng được thả lại.

**Dự báo:** `goal_ahead(n)` chạy chính `_advance_ball` của trận trên một bản sao, bỏ qua người, để báo cứu thua (`save`), cho phép bàn sát giờ (`overtime_left`, `buzzer`) và để màn hình quay chậm. Trận chỉ dùng cho kick preview và cho chính phép dự báo đặt `projections = false`, để không tự dự báo lồng nhau.

**Báo cho phần hình:** signal `contact` báo thêm các loại `scramble`, `drop_ball`, `stomp`, `save`, `buzzer`. Hai trường `last_kick_style` và `goal_style` cho phần hình biết để hô.

**Quay chậm:** màn hình chỉ bỏ bớt lần gọi `step`; bản thân trận không đổi.

**Động tác.** `FootballPlayer.move` cho biết động tác đang diễn:
- **Kiểu sút:** `kick_move()` chọn ngay lúc bấm (drive / chip / volley / bicycle).
- **Đánh đầu và đệm bóng:** trận gọi `show_move()` lúc chạm.

Lõi chỉ đọc `bicycle` để đổi tầm chạm và hướng sút. Đệm bóng là hệ số nảy riêng (`trap_rebound`) cho thân, áp dụng khi bóng chậm tới từ phía trước.

`FootballAthlete` giữ hai bộ sprite:
- `VersusArt` cho đứng, chạy, nhảy;
- `FootballArt` (`athlete_fb_frames.json`, cùng rig, `art_source/football_side_v01/athlete`) cho các động tác.

Khung sút đi theo `swing`: lấy đà → chạm → theo đà → thu chân. Khi móc bóng, sprite xoay quanh hông.

**Chuyển động mượt (vòng 7).**
- Chạy và dắt bóng đổi frame theo quãng đường, mỗi frame 20 px (`RUN_STRIDE`). Mỗi cầu thủ có đồng hồ riêng, và hai kiểu chạy dùng chung một pha.
- Dắt bóng giữ thêm 8 tick sau khi bóng rời chân, để hình không nhấp nháy giữa hai kiểu chạy.
- Frame nhảy lấy từ chính cú nhảy: thu người, bay lên, rơi, chạm đất.
- `FootballPitchView._process` vẽ cầu thủ và bóng ở giữa hai tick (`Engine.get_physics_interpolation_fraction()`, làm tròn pixel). Chỉ nội suy ngay sau tick mà view vừa nhận. Khi tạm dừng, hit-stop hay slow motion thì hiện đúng tick đó. Bước dài hơn 40 px thì nhảy thẳng tới vị trí mới.
- Không bật `physics_interpolation` cho cả project.
- Slow motion của trận chỉ dùng cho cú Siêu sút, hoặc cú sút gỡ hòa / vượt lên trong 10 giây cuối.

**Khung thành (vòng 7).**
- Ảnh pixel `assets/minigames/head_football/goal_v01/`, vẽ bằng `art_source/fb_side_v01/goal/make_fb_goal_v01.py`, giữ đúng hình học của trận.
- Lớp sau (`fb_goal_v01_back`) vẽ trong `_draw` của sân, dưới cầu thủ: cột sau, mái, lưới xa, thanh đế, bóng đổ.
- Lớp trước (`fb_goal_v01_front`, 4 frame) vẽ trên `goal_node`, đặt sau `ball_node`: cột dọc, xà, lưới gần, nên bóng trong lưới nằm sau lưới.
- Khi có bàn, lưới khung bị ghi bàn phồng 1 → 2 → 3 rồi về 0. Bóng trúng xà thì xà rung 1 px trong 6 tick.
- Khung phải là ảnh khung trái lật ngang.

Màn tạm dừng (`versus_pause.tscn` của bóng rổ) chỉ dừng trận, không dừng SceneTree. Màn trận xếp lớp như `versus.tscn`: `%World` chứa `FootballPitchView` (lớp duy nhất rung), `%Hud` là `FootballHud`. `FootballPitchView` có thêm `set_look()` để cầu thủ của người chơi mặc `AvatarLook` hiện tại, và máy mặc `VersusArt.look_for("football:<tên máy>")`, đúng look mặt máy trên bảng điểm; lời hô của sân phát qua signal `shouted` để HUD vẽ (`draw_words = false`).

**HUD dùng chung.** `VersusHudBase` (`scripts/minigames/shared/`) giữ lời hô (theo `VersusFeel`), banner, đếm ngược, nháy điểm, mặt cầu thủ và chip đội. Mặt trên bảng điểm là `AthleteHead.small()` (`scripts/minigames/shared/athlete_head.gd`): đầu của khung idle 0 ghép trên CPU từ đúng các sheet, bảng đổi màu và headgear mà `AthleteView` dùng, cắt hộp 36×40 quanh neo `head` (đỉnh mũ tới cằm) rồi thu nửa thành 18×20. Mỗi ô 2×2 thành màu viền nếu có 2 pixel viền (giữ mắt và silhouette), không thì lấy màu nhiều nhất; kính không sống sót khi thu nửa nên đầu được thu không kèm kính rồi vẽ một cặp kính làm riêng cho cỡ này (gọng trên, cạnh tròng, điểm sáng). HUD giữ `ImageTexture` trong `_faces`. `VersusHud` (bóng rổ) thêm thanh lực và thanh Siêu; `FootballHud` thêm hai ô Siêu sút sát bảng điểm gỗ và đồng hồ nháy đỏ 10 giây cuối.

**Kính và mũ của vận động viên (headgear v02, PD-080).** Tám overlay 52×42 (`assets/minigames/shared/headgear_v02/`, vẽ bằng `art_source/char_paperdoll_v03/make_paperdoll_v03.py --only headgear`) vẽ trên chính đầu vận động viên v02: neo `head` ở (28, 26) của canvas (`VersusArt.HEADGEAR_ORIGIN`). `VersusArt.headgear_entries(look)` trả `[texture, over_hair]`: kính nằm **dưới** tóc (càng kính chui vào tóc; không kiểu tóc nào che mắt), mũ nằm **trên** tóc. `VersusArt.headgear_position(entry, head, tilt)` đặt overlay theo `head_tilt` của khung (`VersusArt.tilt`): mũ dịch thêm `floor(tilt/2)` theo đỉnh đầu, kính lùi 1 px ở khung nghiêng tới lẻ (neo bị làm tròn nửa pixel tới, mắt thì không). Bốn nơi vẽ dùng chung quy tắc này: `AthleteView._draw`, `FootballAthlete` (sprite kính luôn ngay dưới lớp tóc của bộ sheet đang hiện), `BadmintonAthlete`, `AthleteHead`. `tests/headgear_fit_test.gd` kiểm mọi khung của ba môn với mọi kiểu tóc (mắt nằm trong tròng, kính không lơ lửng ngoài đầu, tóc không lộ trên hay trước mũ); `tests/tools/capture_character_review.gd` xuất bảng duyệt vào `art_source/char_paperdoll_v03/review/headgear_v02/`.

**Nhân vật trên các màn quanh minigame (đồng bộ nhân vật, giai đoạn 3, Figma S1–S8).** Ba thành phần hiển thị dùng chung, chỉ vẽ, không giữ trạng thái mô phỏng:
- `AthleteFace` (`scripts/minigames/shared/athlete_face.gd`): đầu 36×40 ở ×1 (`AthleteHead.image`, kính và mũ như trên sân), đội 1 lật quay vào giữa; không có look thì vẽ bóng người chấm (ghế trống); `star` vẽ huy hiệu ngôi sao.
- `AthleteFigure` (`scripts/minigames/shared/athlete_figure.gd`): cả vận động viên đứng (`AthleteHead.figure`: khung idle 0, 64×96 cộng 8 hàng cho đỉnh mũ, áo Đội Đỏ) trên bóng nhỏ, chân cách đáy `feet_margin`. `AthleteHead.compose` chỉ đọc ô khung của chính nó trong sheet, nên hộp vượt ra ngoài khung để trống chứ không lấy pixel khung bên cạnh.
- `LookPortrait` (`scripts/ui/look_portrait.gd`): paperdoll campus làm ảnh chân dung (`StudentCard.place_portrait`, ×`zoom`, nền tan viền nâu, cắt theo khung).

Nơi dùng: S1 `CharacterScreen` và S2 `WardrobeStage`/`WardrobeScreen` có nút **Đi học / Thể thao** (Thể thao hiện `AthleteFigure`, ẩn nút xoay; ở S1 nút xoay nằm ở hai góc dưới khung xem trước). S3 `VersusLobby` đặt `AthleteFace` đầu mỗi hàng ghế (look theo khóa `"%d:%s"` như trận). S4 `VersusResult` (chung cho bóng rổ, bóng đá, cầu lông): tiêu đề, `%RedFace`, chip, tỉ số, chip, `%GreenFace` trên một hàng; `show_faces([red, green])` do wiring gọi với `team_looks` của màn trận (`VersusScreen`, `FootballVersusScreen`, `BadmintonVersusScreen`); summary vẫn chỉ là giá trị thường (gửi server). S5 `BadmintonVersusScreen` thêm hai `AthleteHead.small` 18×20 hai bên chữ điểm trong dải HUD (đặt lại mỗi lần `_update_hud`, không đổi rect của `%Score`). S6 `ClassroomScreen.show_podium` đặt paperdoll ×2 đứng trên từng bậc (`podium_look`: người lấy `look`, NPC lấy `look_seed` như `ClassroomCrowd`; hạng 1 giơ tay). S7 `ShootoutHud.show_player` vẽ chip 20 px (đầu `AthleteHead.small` + tên; không phải panel, không có Paperdoll vì góc nhìn thứ nhất), `ShootoutResult.show_player` đặt `LookPortrait` trước quả bóng. S8 `PianoScreen.show_player` (hàng đầu InfoPanel) và `PianoResult.show_player` (trước ô hạng chữ); không tự đeo tai nghe. `BasketballWiring` và `PianoWiring` có `player_look`/`player_name` (Callable) do `GameShell` gán, như bóng đá và cầu lông.

Dữ liệu mạng thêm: `ServerMatch.lobby_state()` mỗi ghế có `"look"` (avatar_json, `""` cho ghế trống); bảng của buổi học (`ClassSession._board_for`, dùng cho `board` và `podium`) mỗi dòng `top` có `"look"` (avatar_json của người, qua `ClassSession.avatar_of` ← `ServerClassroom.avatar_of` ← `ServerLogin.avatar_of`) và `"look_seed"`. Client cũ bỏ qua khóa mới; server cũ không gửi thì sảnh dùng look theo khóa, bục dùng look mặc định. Kiểm ở `tests/character_sync_ui_test.gd`.

**Thống kê.** `FootballVersusScreen` đếm cho từng ghế từ signal `contact` và `player.move`: sút, sút trúng (`goal_ahead(120)` hướng vào khung đối phương), đánh đầu, vô-lê/móc bóng, Siêu sút, cứu thua, đệm bóng. `summary()` gửi `stats` và `opponent_stats` cho `VersusResult`.

**Âm thanh.** `FootballPitchView` dùng `VersusAudio` với `football_sounds.tres` (wav bóng rổ, `event_cues` theo loại `contact`), có nhạc nền và tiếng khán giả căng lên ở 10 giây cuối khi chênh ≤ 1 bàn.

**Học chơi.** `football_course.tres` (2 chương, 8 bài `l_fb_*`). `FootballTutorialRules` dàn tình huống trên một `FootballMatch` mới, đưa phím mẫu cho ghế 0 và chấm từ `contact` và trạng thái trận. `FootballTutorial` là bảng bài của bóng rổ đặt trên `FootballVersusScreen` (`start_lesson`, `demo`, `stepped`).

## Đối kháng nhìn ngang (G8R, PD-059, 2026-11-17)

Luật và art: [BASKETBALL.md](BASKETBALL.md) mục R (R.10 là màn đấu). Lõi `MatchSim` không đổi bề mặt; chỉ phần nhìn được viết lại.

- **Script mới** (`scripts/minigames/basketball/view/`):
  - `SideCourt`: nền và hai rổ. Một node BACK (nền, nửa sau rổ) và một node FRONT (vành gần, lưới). Đặt `standalone` thì node tự nạp art để làm nền cho các menu đối kháng.
  - `SideShadows`, `SideFx`: bóng đổ và hiệu ứng một lần (bụi, nổ điểm).
  - `VersusHud`: bảng tỉ số, ô Siêu ném, thanh lực, chữ nổi, đếm ngược.
  - `VersusFeel`: Resource chứa số liệu cảm giác.
- **Script viết lại:** `VersusScreen`, `AthleteView`, `VersusBall`; `VersusArt` (nay đọc art v02).
- **Script bỏ:** `VersusCourt`, `VersusHoop`. Art v01 vẫn giữ trong repo.
- **Dùng chung:**
  - `KeyCap` có thêm phím mũi tên vẽ bằng pixel và cỡ `compact` 15 px.
  - `OutlineLabel.draw_chunky` vẽ chữ pixel phóng nguyên lần, viền mực 8 hướng, bóng 1 px.
- **Dữ liệu:**
  - `data/minigames/basketball/side_court_v02.json`, `athlete_v02_frames.json`: do script art sinh ra, không sửa tay.
  - `versus_feel.tres`: bảng tư thế → khung hình, rung, hitstop, chữ nổi, đếm ngược.
  - Bản Web cần `data/minigames/basketball/*.json` trong `include_filter` của `export_presets.cfg` (đã thêm).
- **Chiếu lên màn:** điểm `(x, z)` của trận vẽ ở `(x, floor_y − z)`. Camera đứng yên (PD-059 thay phần camera của PD-053).
- **Look:** `GameShell` gán `VersusWiring.player_look` (look trên paperdoll của người chơi). `VersusWiring` đưa nó vào `VersusScreen.my_look` trước khi bắt đầu trận. Online, `ServerMatches` đưa `avatar_json` của tài khoản vào `ServerMatch.join()`; ghế giữ nó (cả khi người chơi rớt mạng rồi vào lại) và payload `started` có thêm `looks` (mỗi ghế một `avatar_json`, `""` cho ghế máy). Màn của mọi người, kể cả người xem, chọn look qua `VersusArt.look_of(json, ghế:tên)`: json khác rỗng thì dùng nó (đọc lenient: json hỏng ra look mặc định), rỗng thì `VersusArt.look_for(ghế:tên)` có seed, nên máy (và server cũ không gửi `looks`) vẫn giống nhau trên mọi client. Màu đổi bằng `paperdoll_swap.gdshader`, như trên campus. Không có tra cứu `/root`.
- **Cảm giác chỉ ở phần nhìn:**
  - Rung, hitstop, chữ nổi và hiệu ứng không gọi vào sim và không đổi Intent.
  - Hitstop chỉ dừng việc vẽ sân; sim và mạng vẫn chạy.
  - `side_view_test` chạy hai trận giống nhau, rung và dừng một trận, rồi so `snapshot()`.

## Lối chơi mới của Đối kháng (G8T, PD-061, 2026-11-17)

Luật và phân tích: [BASKETBALL.md](BASKETBALL.md) mục T. Bề mặt `MatchSim` dùng ở tầng mạng giữ nguyên (`step`, `snapshot`/`restore`, `history_at`, `step_movement`, `hand_of`, `ball_world`).

- **`Intent`:** thêm bit `DOWN` (32).
- **`LocalInput`:**
  - đọc `move_down` (S/↓) thành `DOWN`;
  - tự phát hiện **chạm đúp** A/D trong 27 tick (`double_tap`) và bật `DASH`. Sim không biết chuyện chạm đúp.
- **`AthleteState`:**
  - thêm hành động `SET_SHOT` (thay `JUMP_SHOT`), `STANCE`, `LAND`;
  - thêm trường `stun_ticks`, `take_off_x` (−1 khi không phải nhảy tấn công), `from_z`;
  - các trường mới đều ghi vào snapshot.
- **`MatchSim`:**
  - J theo ngữ cảnh: `_start_action`, nhánh `JUMP` của `_step_athlete`. Ném chấm bằng `ShotModel`. Úp rổ: `_can_dunk`, `_start_dunk`, `_brick`.
  - Chặn suốt cú nhảy: `_try_block` (đoạn tay, phía trước, chống goaltending). Chặn ghi điểm: `blocked_by`, `_score_blocked_ball`.
  - Cướp gây choáng: `_try_steal`. Thế thủ: `_bounce_off_stances`. Hướng nhìn: `_face`.
  - Tung bóng: `_setup_tip_off`, `_toss_tip`, `tip_pending`. Giao bóng cuối sân: `_setup_inbound`.
  - `step_movement` không còn xoay người, để client dự đoán giữ hướng nhìn của server.
  - Snapshot thêm `tip_pending` (bit 8 của byte cờ) và `blocked_by`. Event mới: `brick`, `block_score`, `stun`, `tip`, `wall`.
- **`ShotModel`** viết lại: `apex_z`, `height_penalty`, `distance_penalty`, `spread`, `quality`, `error_for`.
- **`BasketballAI`** viết lại theo phím mới. `AIParams` thêm `release_bias`, `dunk_takeoff`, `steal_wait_ticks`, `contest_range`, `fake_bite_rate`, `stance_rate`, `evade_rate`.
- **View:**
  - Thanh lực của `VersusHud` thành thanh đỉnh nhảy (`in_attack_jump`). Chuông S1 kêu khi tới đỉnh.
  - Thêm chữ "HỤT!" và "CHẶN GHI ĐIỂM!". Tư thế `stance` và `land` dùng khung có sẵn.
  - Dải phím và Cách chơi theo phím mới.

### Chỉnh sau chơi thử (G8T-2, PD-062, 2026-11-18)
- **`AthleteState`:**
  - `SET_SHOT` thành `JUMP_SHOT`: J giữ, có thanh lực; thả hoặc hết `max_hold_ticks` thì ném.
  - Bỏ `take_off_x`; thêm `buffered` và `buffer_left` (bộ đệm phím, có trong snapshot).
- **`ShotModel`:** lại là thanh lực. `green_window(defender, rim_distance)`, `quality(hold, defender, rim_distance)`, `error_radius`.
- **`MatchSim`:**
  - J trên không chỉ để úp rổ; nhảy có bóng thì tiếp đất vẫn giữ bóng.
  - `_try_steal` trao bóng cho người cướp (`_give`).
  - `_try_block` gọi `_drop_towards` (bóng rơi về chỗ người chặn) và khóa người bị chặn (`lock_seat`, `block_lock_ticks`).
  - Bỏ `_pop_ball`.
  - Bộ đệm `BUFFERED` chỉ đếm lùi khi người chơi đang bận.
- **View:**
  - `VersusHud.green_of` (vùng xanh hiện tại) cho thanh lực và chuông.
  - `VersusFeel.ball_scale` 1,5 dùng cho `VersusBall` (vẽ phóng to) và điểm dẫn bóng của `VersusScreen`.
- **Data:**
  - `versus_ball.tres`: `ball_radius` = 9.
  - `match.tres` lấy mặc định mới từ `MatchParams`: `land_ticks` 6, `buffer_ticks` 6, cướp 16/8, choáng 30, `block_lock_ticks` 36, `catch_radius` 20.

### Ném trên không và stamina (G8T-3, PD-063, 2026-11-18)
- **`AthleteState`:** thêm `AIR_SHOT`; thêm `stamina` và `stamina_idle` (có trong snapshot).
- **`MatchSim`:**
  - nhánh `JUMP`: J ngoài vùng úp rổ thì vào `AIR_SHOT`; nhánh `AIR_SHOT` lái, rơi, nhả J hoặc chạm đất thì `_release_shot`;
  - `_rest` hồi stamina;
  - lướt trừ `dash_cost`, thiếu thì phát event `tired`.
- **`ShotModel`:** thêm `air_sweet`, `air_ticks`; `quality` nhận tick ngọt và hệ số vùng xanh.
- **View:**
  - `VersusHud.sweet_of` và `green_of` theo loại cú ném;
  - `AthleteView.stamina_rect`, `stamina_colour`, `tired_ticks` (vạch dưới thẻ tên);
  - `VersusScreen` chuyển event `tired` tới đúng `AthleteView`.
- **AI:** `AIParams.dash_reserve`; AI ném trên không khi nhảy qua người kèm.

### Hệ khắc chế (G8T-4, PD-064, 2026-11-18)
- **`MatchSim`:**
  - `_try_block` chặn úp rổ ở cuối cú lướt (`dunking`, bỏ qua chống goaltending), bóng văng ra sân;
  - `_try_air_steal` (nhảy + J/K); `_try_steal` cướp hụt thì `STUN`;
  - `_stance_ahead` và `_charge` (lướt đâm vào thế thủ);
  - bắt bài trong `_start_jump` và `_land` (`baited`);
  - `_air_super` (siêu úp `dunk_super` hoặc siêu ném trên không); `SUPER` dưới đất lấy đà trên sàn.
  - Event mới: `dunk_block`, `air_steal`, `whiff`, `charge`, `bait`; `super` có b = 1 khi là siêu úp.
- **AI:** `_swipe`, `_stance_ahead`; `_air_super`; `AIParams.air_steal_rate`.
- **View:** chữ mới trong `VersusHud.WORDS`; `VersusFeel.counter_*`; cue mới trong `versus_sounds.tres`.

### Học chơi (G8T-5, PD-065, 2026-11-18)
- **Dữ liệu:** `TutorialLesson` (một bài: chữ, phím, dàn cảnh, kiểu bot, mục tiêu) và `TutorialCourse` (3 chương) trong
  `data/minigames/basketball/tutorial_course.tres`; chỉ đọc khi chạy.
- **Logic (không có node):**
  - `TutorialRules` dàn bài bằng `MatchSim.stage_drill()`, nghe `MatchSim.event`, `watch()` sau mỗi bước, phát
    `progressed`, `passed`, `failed`;
  - `TutorBot` (`input/`) là bot kịch bản, cùng giao diện `intent(sim)` với `LocalInput` và `AIInput`; dùng cho đối thủ
    và cho phần mẫu.
- **`MatchSim.stage_drill()`:** chỉ thêm, chỉ dùng offline; bề mặt dùng ở tầng mạng không đổi.
- **View:**
  - `VersusScreen.start_tutorial()`, tín hiệu `stepped`, `last_intents`;
  - `VersusHud.practice_label` thay đồng hồ;
  - `VersusTutorial` (`versus_tutorial.tscn`, chứa một `versus.tscn`): đổi nguồn input của ghế người chơi giữa phần
    mẫu và phím, bảng bài học, chữ phản hồi, menu tạm dừng, thẻ xong chương;
  - `VersusTutorialMenu`: chọn chương.
- **Luồng:**
  - `VersusModeMenu` có thẻ Học chơi và thẻ hỏi lần đầu; `VersusHowTo` có nút Học chơi;
  - `VersusWiring` nối các màn và giữ tiến độ trong `LocalSettings` mục `basketball`, do `GameShell` đưa vào
    (`versus.settings`).

## Âm thanh và khoảnh khắc lớn của Đối kháng (G8S S1, PD-060, 2026-11-17)

Thiết kế: [BASKETBALL.md](BASKETBALL.md) mục S. Chỉ ở phần nhìn; bề mặt `MatchSim` dùng ở tầng mạng không đổi.

- **Âm thanh:** `tools/audio/make_bb_sfx.py` tổng hợp 18 WAV vào `game/assets/audio/basketball/`; CI kiểm tra bằng `--check` (`assets.yml`). Hai file loop (khán giả, nhạc) có chunk `smpl`, nên Godot tự nhận vòng lặp và `.import` giữ mặc định.
- **`VersusSounds`** (Resource, `data/minigames/basketball/versus_sounds.tres`): tên cue → âm, độ to từng cue, event → cue, hai loop, ngưỡng "căng".
- **`VersusAudio`** (Node con của `VersusScreen`, không phải autoload): pool `AudioStreamPlayer` trên bus SFX, khán giả (SFX) to dần khi trận căng, nhạc trên bus Music. Thanh âm lượng của trang Cài đặt điều khiển hai bus này. Trận offline tạm dừng thì loop cũng dừng.
- **Event mới của sim** (chỉ `emit`): `rim`, `board`, `bounce`, lấy từ `BallSim.contacts`. Đây là bit của bước vừa chạy, không nằm trong snapshot. Một lần chạm sàn chỉ tính là nảy khi tốc độ rơi ≥ 60. Server phát các event này cho client như mọi event khác.
- **`VersusScreen`:**
  - Bíp 3-2-1 theo chữ đếm ngược của HUD; tiếng còi khi bắt đầu và khi vào hiệp phụ.
  - Tiếng đập bóng khi quả bóng được vẽ chạm sàn (`AthleteView.dribble_phase`).
  - Tiếng chuông khi thanh lực của người chơi vào vùng xanh.
  - Người chơi ném trong vùng xanh (event `shot` với chất lượng 100): chữ HOÀN HẢO!, thanh lực sáng lên.
  - Úp rổ đóng băng khung hình.
  - Ghi điểm: số của bên ghi nháy; ghi sau khi hết giờ thì có chữ SÁT GIỜ!.
  - **Slow-motion** chỉ offline (`slow_motion()`): màn đấu bước sim thưa hơn, sim không đổi.
- **`VersusHud`:** thêm `flash_meter`, `flash_score` và các chữ HOÀN HẢO!, SÁT GIỜ!.
- **`VersusFeel`:** thêm nhóm "Big moments".
- **Test:** `versus_audio_test` (đã có trong CI).

## Menu Esc, HUD giờ thật và bạn bè (G10, PD-057, PD-058, 2026-11-17)

- **Menu 5 tab (PD-057).** `GameMenu` (`HUD/GameMenu`) là thanh tab cùng các trang Bạn bè, Sổ tay, Cài đặt. Tab đầu vẫn là
  `WardrobeScreen`, tab Bản đồ là `CampusPixelMap` của level vẽ trong khung `MenuWiring.MAP_PANEL`; cả ba hiện cùng một thanh tab
  ở cùng một chỗ. `MenuWiring` (RefCounted, do `GameShell` tạo) đóng màn đang mở rồi mở màn của tab và giữ mode MENU cho các trang.
  Esc mở tab đầu khi đang EXPLORE, M mở thẳng Bản đồ, I mở tab đầu. `PauseMenu` còn trong cây nhưng không nghe phím
  (`listens = false`): game online không dừng cây.
- **Nội dung trang.** `MenuPages` đổ số liệu khi tab mở: `NotebookPage` (nhiệm vụ và các bước, nơi đã đến, kỷ lục), `SettingsPage`
  (âm lượng, toàn màn hình, độ trễ piano và Hiệu chỉnh, Đăng xuất; lưu ở `LocalSettings`), `MapSide` (cột Khám phá và bạn bè trong phòng).
- **Khám phá.** `GameState.visited` và `mark_visited`; `ExplorationPlaces` (`data/exploration/places.tres`, 9 nơi) tính phần trăm;
  `ServerProgress` ghi sự kiện VISITED của các nơi này nên phần trăm đi theo tài khoản.
- **HUD giờ thật.** `WallClock` (hàm tĩnh: giờ Việt Nam, buổi, dòng ngày) và `ClockPanel` (`HUD/ClockPanel`). Chỉ để hiển thị,
  không đụng tới mô phỏng (PD-020 không đổi).
- **`GameplayRoot` 150 dòng.** `LevelLinks` giữ các kết nối tới level đang gắn và việc giữ mode khi một overlay mở.
- **Bạn bè trên server (PD-058).** `FriendRules` (tĩnh, client và server dùng chung): 50 bạn, 10 lời mời chờ mỗi chiều, các lý do
  từ chối kèm câu tiếng Việt. `AccountStore` có `friendship`, `add_friend_request`, `accept_friend`, `remove_friendship`,
  `friends_of`, `requests_to`, `requests_from` trên bảng `friendships` (mỗi cặp một dòng; index duy nhất theo cặp, không kể chiều).
  `ServerFriends` là bên ghi duy nhất: gửi lời mời theo tên hiển thị của một người **cùng phòng**, chấp nhận, từ chối, hủy lời mời
  đã gửi, xóa bạn. `RateLimit`: 1 lời mời mỗi 3 giây, dồn tối đa 3. Người bị từ chối phải chờ 10 phút mới gửi lại cho cùng một người.
  Mỗi thay đổi gửi lại danh sách cho cả hai bên nếu đang online; khi một người vào phòng hoặc rớt mạng, bạn bè đang online của người đó
  nhận danh sách mới. Mỗi bạn trong danh sách có trạng thái: offline, online, "Phòng UIT" hoặc "Phòng riêng" (không lộ mã phòng),
  và `here` cùng `peer` khi ở cùng phòng. `NetFriends` (node con `Friends` của `NetLobby`) là kênh RPC; `NetClient.friends` trỏ tới nó.
- **Bạn bè trên client.** `FriendsPage` (trang `%Friends` của `GameMenu`, Figma 100:140) chỉ hiển thị và phát tín hiệu.
  `FriendsWiring` (do `GameShell` tạo, `MenuPages.friends`) nối trang với `NetFriends`, đưa lý do từ chối và sự kiện ra `Toast`,
  đưa tên bạn cùng phòng cho cột bản đồ và peer của họ cho `VersusLobby` (bạn bè xếp trước, ghi "Bạn bè · đang rảnh").
  Client không lưu gì về bạn bè.
- **Rủ chơi.** "Mời vào trận" ở tab Bạn bè chỉ bật với bạn cùng phòng: bạn nhận thông báo "… rủ bạn ra sân đấu bóng rổ"
  (1 lần mỗi 5 giây, dồn 2). Nếu người mời đang ngồi trong phòng chờ trận thì bạn nhận lời mời của phòng chờ (có sân và kiểu trận).

## Piano và nội thất dùng chung (G7, PD-050, PD-051, PD-056, 2026-11-17)

Chi tiết đầy đủ ở [PIANO.md](PIANO.md). Tóm tắt những gì đã có trong code:

- **Nội thất dùng chung (PD-050).** `RemotePlayer.level_id` (đồng bộ khi đổi; `""` là campus) thay cờ `away`; `away` còn là
  getter. `SharedLevels` (`data/net/shared_levels.tres`) liệt kê level dùng chung cùng khung và điểm vào: `level_toa_a` và, từ C1 (PD-067), `level_toa_c_classroom`.
  Trong level đó `NetClient` vẫn gửi vị trí (tọa độ level), `NetServer` đặt người chơi ở điểm vào, giữ vị trí trong khung và trả lại
  vị trí campus khi ra. `LevelPresence` (con của `World` trong nội thất, lộ qua `LevelFacade.presence`) vẽ `PlayerProxy` cho các
  thành viên cùng `level_id`, đọc từ node campus đang đỗ (PD-049 không đổi). Level không có trong danh sách vẫn riêng tư.
- **Module piano (PD-051).** Lõi không node trong `scripts/minigames/piano/core/` (`PianoChart`, `PianoJudge`, `PianoRules`,
  `PianoClock`), màn trong `view/`, `PianoWiring` do `GameShell` tạo cạnh `BasketballWiring`; `_on_minigame_requested` chia theo
  `game_id`. Đàn là một `MinigameEntry` trong `toa_a_interior.tscn`. Phím `pn_lane_0…6` chỉ được đọc khi màn chơi đang mở.
- **Module lớp học (PD-067).** Lõi không node trong `scripts/minigames/classroom/core/`:
  - `ClassRules` là hàm tĩnh, theo `ClassParams` (`data/minigames/classroom/classroom.tres`), giống cặp `PianoRules`/`PianoParams`.
  - `ClassSchedule` và `ClassSubject` (`class_schedule.tres`) cho biết thứ nào học môn nào, theo giờ Việt Nam.
  - `QuestionBank` và `ClassQuestion` đọc `data/minigames/classroom/questions/<môn>.json` (format 1), kiểm chặt như `PianoChart`, cùng luật với `tools/check_questions.py`.
  - `ClassBot` là NPC bạn học có seed riêng.
  - `ClassroomPlaces` (`classroom_places.tres`) chứa 36 điểm ngồi của `toa_c_classroom.tscn`; server và client cùng dùng.
- **Lớp học online (PD-067, C3).**
  - **Server:**
    - `ServerClassroom` (`scripts/net/server_classroom.gd`) do `NetServer.start()` tạo, chạy theo `physics_frame` như `ServerMatches`.
    - Nó giữ một `ClassSession` cho mỗi phòng (`scripts/minigames/classroom/net/class_session.gd`).
    - `ClassSession` là RefCounted, gửi mọi thứ qua Callable `send`, dùng máy trạng thái `LOBBY → READ → ANSWER → REVEAL → BOARD` (×5) `→ RESULT`. Nó giữ ghế, NPC, câu hỏi và điểm.
    - `ServerClassroom` chỉ cho ngồi khi người chơi ở level lớp học và đứng gần ghế. Người rời phòng hoặc rời level thì bị cho đứng dậy (`_leave`, `_on_level_submitted`).
  - **RPC:** node `Classroom` (`NetClassroom`) trong `net_room.tscn`.
    - Client gửi lên: `sit`, `stand`, `answer`, `request_state`.
    - Server gửi xuống (một Dictionary dạng JSON): `state`, `question`, `choices`, `progress`, `reveal`, `board`, `result`, `refused`.
  - **Client:**
    - `ClassroomWiring` do `GameShell` tạo, mở ra từ 36 `MinigameEntry` ghế (`game_id` `classroom`, `court_id` `seat_NN`). Nó giữ chế độ `MINIGAME` khi người chơi đang ngồi.
    - Nó dùng `Player.sit_at` / `stand_up` để ngồi và đứng.
    - HUD là `ClassroomScreen`, đặt trong `MinigameHost`.
    - NPC được vẽ bằng `ClassroomCrowd` (`LevelFacade.classroom_crowd`).
    - Người khác đang ngồi có `RemotePlayer.seated`, nên proxy của họ ngồi.
    - Phím trả lời là action `cl_answer_1…4` (phím 1–4); Esc (`pause`) để đứng dậy.
    - `Interactable.show_hint = false` tắt icon gợi ý trên ghế.
- **Điểm theo game (PD-056).** `ServerScores.games` giữ một `ScoreGame` cho mỗi game ID (`ShootoutScoreGame`, `PianoScoreGame`);
  phần mở lượt, kiểm tra thời gian, lưu, BXH dùng chung. `open_round` và `request_board` có thêm `variant` (bài và độ khó của piano);
  `AccountStore` lọc theo `scores.song_id`. Mọi câu trả lời của server có trường `game` để mỗi wiring chỉ nhận phần của mình.
- **Chuyển tiếp tiếng đàn.** `NetRoom` có RPC phiên và nốt piano; `ServerPiano` chuyển cho thành viên cùng phòng cùng level, có
  `RateLimit`; `PianoListener` (con của `NetClient`) phát lại và đánh dấu `RemotePlayer.playing_piano` để proxy ngồi xuống.
- **Âm thanh.** `default_bus_layout.tres` (Music, SFX, Piano); `PianoVoices` giữ 16 `AudioStreamPlayer` và track im lặng làm đồng hồ.

## Minigame scores and the headband (G6b, PD-047, PD-048, 2026-11-16)

- **Store:** `AccountStore` schema 3 adds `scores(id, player_id, game, song_id, score, accuracy, detail_json,
  created_at)` (Unix seconds; the planned table of PD-048 and GDD §4), with `add_score`, `best_score`, `board` (each
  player's best since a time, highest first, ties to the earlier) and `rank_of`. A schema 2 file gains the table.
- **Server:** `ServerScores` (`scripts/net/server_scores.gd`, created by `NetServer.start` beside `ServerProgress`):
  - `open_round(peer, game, court)`: only a logged-in player in a room, not away, standing at the court
    (`CourtAreas`, `data/minigames/basketball/courts.tres`: the courts' boxes from CAMPUS_REFERENCE, grown 32 px).
  - `finish_round(peer, game, summary_json)`: only for an open round of at least 58 s and at most 30 min whose summary
    `ShootoutRules.is_possible` accepts (Arcade, makes ≤ attempts ≤ 60, points between all twos and all Hoàn hảo threes
    in one streak, …). It saves the score (points) and its details, answers {saved, score, best, new_record,
    rank_week, items}, and 20 makes give `item_headband` once (`ServerProgress.grant`: saved and sent as progress).
    Refusals carry a `ServerScores.Refusal` and save nothing. The summary is the client's word: the server checks
    that it fits, not that it was played.
  - `board(peer, game, court)`: this week (from Monday 00:00 Vietnam time, `week_start`) and all time, top 5 with the
    player's rows marked, the player's own rank and score, its best, and "Đang xem" (room members at the court).
  - A `clock` Callable gives the time (tests set it).
- **Protocol:** `NetLobby` `_open_round`, `_finish_round`, `_request_board` (client → server) and `_round_result`,
  `_board` (JSON, server → client); `NetClient.open_round/finish_round/request_board` and the signals `round_result`,
  `board_received`.
- **Client:** `BasketballWiring.bind_net(net)` (from `GameShell`) opens a round when Arcade starts, sends the summary
  when it ends, asks for the board when the menu or the result opens, keeps `best_points` (the server's all-time best
  online, the session's offline) and emits `items_received` (the shell's toast "Nhận: Băng đô"; items the server gives
  arrive silently otherwise). Offline nothing is sent and the screens say "Ngoại tuyến · điểm không lưu".
- **Headband:** `item_headband` (`avatar_option = headband`, in both item lists: `game.tscn` and `server_main.tscn`);
  its sheet is drawn by `make_paperdoll.py` (red-orange with a white stripe).
- Tests: `scores_test.gd`; `basketball_core_test` (`is_possible`), `progress_test` (schema), `avatar_test`.

## Minigame frame and Ném bóng (G6a, PD-044, PD-045, 2026-11-16)

- **Mode:** `ModeController.Mode.MINIGAME` (PD-044). Like every mode other than EXPLORE it freezes the player and the
  detector and hides the quest card; M, I and Tab do nothing. In a Ném bóng round Esc opens the minigame's own pause
  (`ShootoutPause`, handled in `_input` before `PauseMenu`); it stops only the basketball screen, never the tree.
- **Core** (`scripts/minigames/basketball/core/`, RefCounted, headless, PD-045):
  - `ShootoutParams` (`data/minigames/basketball/shootout.tres`): gravity, ball, rim, backboard, aim (swipe length for
    full power, range, arc, how much a swipe's angle turns the throw, the share of the flight the dots show: Arcade
    0.25, Luyện tập 1.0), the grade bonuses (Hoàn hảo inside 35 % of the rim's radius +2, Bóng sạch +1), five spots
    on an arc in front of the hoop, 60 s, the court lines and the stand, the concrete walk's slab size, and the
    first-person camera (focal length, horizon, height, distance behind the ball, glide time).
  - `BallSim`: fixed 60 Hz steps; rim ring, backboard plane and floor collisions; SCORED when falling through the
    rim's plane inside the ring (`score_offset` keeps how far from the centre), MISSED on the floor or after 4 s;
    records rim and board touches.
  - `ShotSolver`: `velocity_for` (target and apex), `aim(from, power, side_angle)` (towards the hoop turned by the
    angle, power = range), `power_for_rim`, `flight_time`, `predict` (runs a BallSim, so the dots match the flight).
  - `ShootoutRules`: Arcade (the clock starts on the first throw) or Luyện tập (`practice`: no clock, no end, the
    player picks the spot with `choose_spot`); `grade()` → PERFECT, SWISH, BANK, RIM_IN, RIM_OUT, MISS;
    `record_result(grade)` → {gained, extra, bonus, streak}: 2/3 points by spot, the grade bonus and the streak bonus
    (streak − 1); `summary()` with mode, makes, attempts, points, accuracy, streak, bonus, clean and perfect makes.
- **Entries:** `MinigameEntry` (extends Interactable: `game_id`, `court_id`, `minigame_requested`) at the centres of
  the two courts behind Tòa C (`World/BasketballCourts`, with `loc_basketball_court_1/2` triggers);
  `LevelFacade.minigame_entries` lists them and `GameShell` connects them.
- **Flow:** `BasketballWiring` (`scripts/minigames/basketball/basketball_wiring.gd`, created by `GameShell`) holds
  MINIGAME from the court menu to Rời sân (`open(court)`) and swaps the screens in `HUD/MinigameHost` (above the room HUD and the
  wardrobe, below the pause menu): `CourtMenu` (Figma 61:49: Arcade · 60 giây, Luyện tập; Đối kháng locked "Sắp
  có") → `ShootoutScreen` → `ShootoutResult` (Figma 59:146, Arcade only: one card, "Kỷ lục mới!", Băng đô progress)
  → Chơi lại or Rời sân. The pause offers Tiếp tục, Chơi lại (Luyện tập: Chơi Arcade) and Rời sân. The wiring keeps
  the best round of the session; `round_finished` (Arcade only) is where G6b sends scores.
- **Play screen** (Figma 17:38, `scenes/minigames/basketball/shootout.tscn`), first person like Basketball FRVR:
  `ShotCamera` (`view/shot_camera.gd`, pure maths) stands behind the held ball and looks level and straight up the
  court (it slides, never turns), so the ball sits at the bottom centre, the hoop moves aside from spot to spot and
  every line parallel to the building stays level; it
  projects court points, gives the scale at a point, clips at the eye and turns a swipe into (power, angle off the
  hoop). `ShootoutScreen` takes the input (press anywhere and swipe towards the hoop; right click, Esc or a short swipe
  cancels; Luyện tập: the arrows or ←/→ change the spot), glides the ball and the camera to the next spot, runs the
  core and emits `shot_released`, `shot_resolved(grade, result)` and `rim_hit` (the hooks for sound later). Its
  components, each drawing in code on whole pixels: `CourtView` twice (the GROUND part: green ground, the concrete walk in
  slabs with stains, leaf shade, joints, hairline cracks and dry leaves, the `CourtBackdrop` picture and the lines; the HOOP part: lattice stand, board, net, rim, with the rim shake and net
  swing; the ball goes between them when it passes behind the board), `BallView` (ball sized by depth, shadow, spin,
  trail, power ring, dots), `ShotFx` (the grade's word, "+N", "xN", confetti, a 2 px shake of the `Stage`),
  `ShootoutHud` (`shootout_hud.tscn`: score and record, combo chip, clock, pause button, Luyện tập arrows),
  `AimHint` (the first ball's hand swiping up) and `ShootoutPause` (`shootout_pause.tscn`, Figma 07b). HUD and hint
  text use `OutlineLabel` (bitmap text with a 1 px ink outline drawn by offsets).
- **Backdrop:** `CourtBackdrop` (`view/court_backdrop.gd`) draws an 800×190 `Image` once in code, after the owner's
  photo (`game/references/basketball/uit_court_1_reference.png`, manifest `uit_basketball_court_reference`): white
  upper floors with windows and air conditioners, a blue ground floor, slim trees with leaf crowns (fixed seed), the
  hedge and bushes and the concrete kerb (the real portable hoop is left out on the owner's request). It is drawn at
  1:1 at the projection of the ground at `backdrop_y`; as the camera never turns, sliding it by its parallax is exact
  and it moves by whole pixels.
- Tests: `basketball_core_test.gd`, `shot_camera_test.gd`, `shootout_test.gd`; `mode_controller_test`, `scene_load_test`.

## Wardrobe and the freshman cap (G5b, PD-048, 2026-11-16)

- **Art:** `make_paperdoll.py` gains an accessory layer (`ACCESSORIES`, label grids per view that move with the head)
  and draws `char_paperdoll_v02_accessory_freshman_cap.png`; the generated catalog gives the cap its texture and the
  hint "Khóa · Nhận ở tòa A".
- **Look:** `accessory` is a look kind (`AvatarCatalog.KINDS`, `OPTIONAL_KINDS`): empty means none, valid even when
  strict; the creator and `random()` leave it empty; `receive_item()` only unlocks it. `Paperdoll` draws an
  `Accessory` sprite over the hair. `Paperdoll.uniform`, `Player.set_uniform()` and `is_wearing_uniform()` are gone
  (the polo is a real top in the look since G5a).
- **`WardrobeScreen`** (`scenes/ui/wardrobe_screen.tscn`, Figma 85:110): the "Thẻ SV & Tủ đồ" tab, a view only.
  `open(look, name, major, has_card, owned_items)`; tops and bottoms offer the choosable options plus owned locked
  ones; owned accessories toggle on and off; Hoàn tác restores the opened look; Lưu emits `look_saved`. I asks to open
  (`open_requested`, in `_unhandled_input`); I or Esc close it in `_input`, before the pause menu. The other four tabs
  are disabled until G10. `ItemDefinition.received_at` names where an item is received ("Tòa A").
- **Shell:** `GameShell` opens it only while exploring (holding MENU), passing the owned items from `GameState`.
  Online Lưu sends `save_profile` with the account's name and major; `profile_saved` applies the look and closes the
  wardrobe (no room screen). Offline the look applies at once. `NetServer` sets a look saved in a room on the
  player's node, so the others see it.
- Tests: `wardrobe_screen_test.gd`; `avatar_test.gd` (accessory kind and layer).

## First quest, Tòa A interior and server progress (G5a, PD-018, PD-048, PD-049, 2026-11-16)

- **Levels and doors (PD-049):**
  - `LevelDefinition` (`scripts/data/level_definition.gd`): `level_id`, `scene`, `keep_loaded`. Data in
    `data/levels/`: `level_campus` (main.tscn, kept loaded), `level_toa_a` (`scenes/levels/toa_a_interior.tscn`) and
    `level_toa_c_classroom` (`scenes/levels/toa_c_classroom.tscn`, C1, PD-067: the CLC classroom greybox, 16x22 tiles, 18
    `scenes/world/classroom_desk.tscn` desks, front and back doors to the campus spawn `toa_c_door`).
  - `LevelHost.levels` lists them (in `game.tscn`). `enter(level_id, spawn_id)` parks a `keep_loaded` level being left
    (in the tree, hidden, `process_mode` disabled so its bodies and areas leave physics, its canvas layers hidden),
    frees any other level, takes the target from the cache or instances it, places the player on the spawn, makes
    the facade's `camera` current and emits `level_loaded`. The campus `World/NetLobby` is pausable on its own, so the
    room keeps running while the campus is parked.
  - `LevelExit` (`scenes/world/level_exit.tscn`, extends `Interactable`): `target_level`, `target_spawn`; E emits
    `exit_requested`. `GameShell` connects every facade's `exits` and calls `LevelHost.enter` deferred.
  - `LevelFacade` adds `spawns` (Marker2D children named by spawn ID, optional `facing` metadata), `exits` and
    `camera`; `place_player()` and `exit_to()`.
  - The campus door is `World/ToaADoor` (−712, −728) with spawn `World/Spawns/toa_a_door`; both are provisional.
- **Tòa A interior** (hand-owned greybox): a 384×208 lobby in `upl_core_v1` colours, a fixed camera, the card desk
  prop as the counter with An and Huy behind it, `loc_toa_a_lobby` and `loc_toa_a_counter`, spawn `entrance`, and
  the `ExitDoor` back to `toa_a_door`. No map and no NetLobby: the player is `away` for the room inside.
- **`GameplayRoot`** undoes the previous level's connections before binding a level (`_link` records each one), since
  the cached campus is bound again. `record_event` now returns whether a quest changed; such events go out as
  `quest_event(kind, id)`. `load_progress(json)` replaces the progress part of `GameState`.
- **Quest** `quest_orientation_day`: gate (letter, unlocks the map) → An in Tòa A (takes the letter, gives
  `item_student_card`) → Huy (gives `item_uit_shirt` and `item_freshman_cap`). `QuestObjective.level_id` (empty =
  campus): in another level `GuidanceWiring` points at that level's door (`LevelFacade.exit_to`).
- **Looks:** `ItemDefinition.avatar_option` (the shirt → `uit_polo`, the cap → `freshman_cap`).
  `AvatarLook.receive_item()`: the card sets the lanyard, an item whose option is a top/bottom/hair is put on (the polo);
  accessories wait for G5b. Lenient `from_json` now keeps locked options (the server gave them); strict still needs
  them owned. `GameShell` applies `receive_item` on `item_added`, so the lanyard and polo show at once offline too.
- **Server (PD-048):**
  - `AccountStore` schema 2 adds `players.progress_json` (migrated in place from schema 1), `set_progress`, `set_avatar`.
  - `GameState.to_progress_json` / `apply_progress_json`: items, story flags, quest status and step.
  - `ServerProgress` (`scripts/net/server_progress.gd`): per logged-in peer a `GameState`, `InventorySystem` and
    `QuestTracker` built from `server_main.tscn`'s `quests` and `items` (the same data as `game.tscn`). It loads or
    starts the progress at login, replays each reported event, saves when its copy moves on, puts received clothes and
    the lanyard into the stored look (`look_changed` → the player's node in its room), and always answers with its
    progress. `ServerLogin.save_profile` allows owned options and takes the lanyard from the card.
  - Protocol: `report_quest_event(kind, id)` (client → server), `progress(progress_json, avatar_json)` (server → client,
    after `logged_in` and after each report), `NetRoom.send_away(bool)`. `RemotePlayer.avatar_json` and `away` are
    replicated on change.
- Tests: `level_swap_test.gd`, `orientation_quest_test.gd`, `progress_test.gd`; `gameplay_loop_test`,
  `game_shell_test`, `quest_tracker_test` (levels), `avatar_test` and `scene_load_test` updated.

## Character creation and the paperdoll (G4, PD-047, PD-048, 2026-11-16)

- **Art:** `char_paperdoll_v02`, code-drawn by `game/art_source/char_paperdoll_v02/make_paperdoll.py` (14 sheets in
  `assets/characters/char_paperdoll_v02/`, 7 × 4 frames of 16x32). The same script writes
  `data/avatar/avatar_catalog.tres` (generated; rebuild it with the script, never by hand) and the
  `upl_avatar_v1` palette.
- **Data:** `AvatarOption` (id, Vietnamese name, sheet or 4-step ramp, `locked`, `unlock_hint`), `AvatarCatalog`
  (skin tones, hair styles and colours, tops, bottoms, locked accessories, key ramps, body and lanyard sheets;
  `choosable()` leaves locked options out), `MajorList` (`data/avatar/majors.tres`, 12 majors from
  tuyensinh.uit.edu.vn, with short names).
- **`AvatarLook`** (RefCounted): one ID per kind plus `lanyard`; `to_json`, `from_json` (lenient for drawing,
  strict for the server, locked options only when owned), `random`.
- **`Paperdoll`** (`scenes/characters/paperdoll.tscn`): body → bottom → top → lanyard → hair Sprite2Ds sharing a
  per-instance ShaderMaterial (`paperdoll_swap.gdshader`: key skin and hair ramps → the look's ramps); nearest
  filtering on the node; `update_motion`/`facing` like PlayerAnimation, `apply(look)`, `set_facing`, `sitting`,
  `uniform` (UIT polo over the look), `HEAD_TOP = 24`. The origin is the ground point; the figure spans y -24…+8.
  Art v03d (`make_paperdoll_v03.py --only paperdoll`): a hat whose `AvatarOption.covers_hair` is set makes the doll
  wear the hair style's `AvatarOption.capped` sheet (the hair above the hat line removed: nothing pokes through or
  above the hat, a bun hides under it); a raised arm (columns 10–11) is never covered by hair, glasses or a hat; hair
  keeps no side outline inside the face. The held prop stays in front facing left (the left row mirrors the right),
  behind the body facing up. The celebrated item draws above the name tags (absolute z 110). A seated student who
  raises a hand stands up beside the chair (the raise pose stands): `ClassroomCrowd` and `PlayerProxy` drop the
  SIT_RAISE lift while the hand is up, and the proxy's name tag follows the lift. `StudentCard.place_portrait()`
  frames both the card's photo and the creator's portrait: the top of the cell 2 px under the box's top, so every
  look shows the whole head (any hat) and the shoulders.
- **Characters:** the local `Player` (`paperdoll()`, `apply_look()`; `set_uniform` shows the polo), `RemotePlayer`
  (`avatar_json`, replicated once with the spawn), and student NPCs whose `NPCDefinition.avatar_json` is set
  (Bình, Chi: the NPC swaps its AnimatedSprite2D for a Paperdoll and raises `marker_height` to 28). Overhead labels
  sit at y -24. `InteractionPrompt` uses `max(target_height, marker_height - 4)`, so it clears taller heads.
- **Server:** `AccountStore.set_profile(name, major, avatar_json)`; `find_or_create` returns `avatar_json`.
  `ServerLogin.save_profile` checks the name (RoomRules), the major (MajorList) and the look (strict AvatarLook,
  no locked options) and keeps the stored lanyard flag (the client never sets it); refusals are `LoginRules`
  (`BAD_MAJOR`, `BAD_LOOK`, `NOT_LOGGED_IN`). `NetServer` spawns each player with its stored look.
- **Protocol:** `logged_in` carries `avatar_json`; `request_save_profile` → `profile_saved` / `profile_refused`.
- **Client:** `CharacterScreen` (Figma 56:85, in the shell HUD after LoginScreen). `GameShell`: an account without a
  look opens the creator after login; saving applies the look to the local player and opens the room screen; an
  account with a look goes straight to the room screen. The look is re-applied when a level loads.
- Tests: `avatar_test.gd`, `character_screen_test.gd` (with the shell flow and a second client seeing the look);
  `auth_test.gd` covers profile saving. The polo/lanyard rewards came in G5a (above); the wardrobe (Tủ đồ) is G5b.

## Accounts and Google sign-in (G3, PD-048, 2026-11-16)

- **Server only:**
  - `GoogleIdToken` (`scripts/net/google_id_token.gd`, pure): checks an ID token (RS256 signature with the key of its
    `kid`, `iss`, `aud` = OAuth client ID, `exp` with 60 s skew, `hd = gm.uit.edu.vn`, a verified `@gm.uit.edu.vn`
    email) and builds a public key from a JWK (`key_from_jwk`: DER SubjectPublicKeyInfo → PEM → `CryptoKey`).
  - `GoogleKeys` (Node under the server): fetches Google's JWKS with `HTTPRequest`, caches it for its `max-age`,
    refetches on an unknown `kid` at most once a minute; tests call `set_keys()` with `fetch_enabled = false`.
  - `AccountStore` (RefCounted, the only class that uses SQLite through `godot-sqlite`, untyped so clients never need
    the extension): `players(id, google_sub, name, major, avatar_json, created_at)` and `meta(schema_version)`;
    `find_or_create`, `set_name`, `player`. File from `--db` (default `user://uiters.db`); tests use `:memory:`.
  - `ServerLogin` (RefCounted, owned by `NetServer`): greets a new peer with `auth_info(dev_login, client_id)`, checks
    `login(kind, value)` (Google token, or a bare name with `--dev-login`, never in a release build), keeps
    peer → account, one peer per account, and saves the name a player joins with.
  - `NetServer` refuses `join`/`create` before login (`RoomRules.Refusal.NOT_LOGGED_IN`); `--dev-login`, `--db` and
    `--google-client-id` come from `NetConfig` when it starts on ready. `LoginRules` holds the login refusals and texts.
- **Protocol** (`NetLobby`): `request_login(kind, value)` → `logged_in(name, major, is_new)` or
  `login_refused(reason)`; `auth_info` comes first. `NetClient` relays them (`auth_info`, `logged_in`,
  `login_refused`, `login_google()`, `login_dev()`).
- **Client:** `LoginScreen` (`scenes/ui/login_screen.tscn`, Figma 56:42 at half scale, in the shell HUD before
  RoomScreen): on the Web build `GoogleSignInWeb` asks the page (`game/web/shell.html`, the Web export's custom HTML
  shell) to draw Google's own button over the "Đăng nhập Google UIT" slot (game coordinates; the page maps them to the
  canvas) and gets the ID token through a `JavaScriptBridge` callback; a desktop build shows a "Tên (dev)" row when the
  server allows dev login. `GameShell`: connect → MENU → `auth_info` opens the login screen → `logged_in` opens the
  room screen with the account's name.
- The Web export excludes `addons/godot-sqlite/*` (no GDExtension on the Web build). The OAuth client ID is the project
  setting `uiters/auth/google_client_id`; no secret is used.
- Tests: `auth_test.gd` (tokens signed with an RSA key generated at run time, JWK conversion, AccountStore in memory
  and on a file, NetConfig, and the server's login flow), `login_screen_test.gd` (layout, modes, refusals, the shell
  flow). The other network suites log in first (`NetTestSupport.login`, `login_shell`).

## Chat, name tags and the bottom HUD (G2c, PD-047, 2026-11-16)

- **`ChatRules`** (`scripts/net/chat_rules.gd`, pure): `clean()` (no control characters, single spaces), `check()`
  (EMPTY, TOO_LONG over 120 characters, TOO_FAST under 1 s since the last accepted message), `filter()` (whole words
  from `data/chat/blocked_words.txt`, case ignored, replaced by `***`), the "Hệ thống" texts.
- **`ServerChat`** (`scripts/net/server_chat.gd`, RefCounted, owned by `NetServer`): checks a message with the server
  clock, remembers each player's last accepted time, filters, and sends the result to the members of the sender's room
  (the sender included); a refusal gets a system line to the sender only. `NetServer` announces "X đã vào phòng" after
  a player's room node is ready and "X đã rời phòng" when a member leaves.
- **`NetRoom`** chat RPCs: `send_chat()` (client → server, reliable), `deliver_chat()` / `deliver_system()` (server →
  one member), signals `chat_submitted`, `chat_received(sender_id, display_name, text)`, `system_received`. They live on
  the room node, so only members (who hold `room_<CODE>`) can receive them.
- **`RemotePlayer.display_name`** is set by the server before the spawn and replicated once with it; the node shows it
  on its `OverheadLabels` and `say()` shows a bubble. The local `Player` has the same `OverheadLabels` (`overhead()`).
- **`NetClient`**: `send_chat()`, `is_me()`, signals `chat_received` and `system_message` (forwarded from the room).
- **UI** (`scenes/ui/`): `ChatPanel` (log + field; `chat_open` = T or Enter opens it while `enabled`; Enter sends,
  Enter on empty or Esc closes; Esc is read in `_input` so the pause menu does not see it), `EmoteBar` (T + 6 empty
  slots), `KeyHints` (M Bản đồ, Esc Menu), `KeyCap` (drawn key cap), `OverheadLabels` (name tag + 2-line bubble,
  4 s). Theme variations `OnlinePanel`, `ChatLog`, `NameTag`, `ChatBubble`, `EmoteSlot`.
- **`GameShell`** wires them: the chat panel's message goes to `NetClient.send_chat`; received messages go to the log
  and to a bubble over the sender (the local player, or the sender's `RemotePlayer`); opening the field requests
  `MENU` (closing releases it only if the chat held it); the chat box and emote bar show only in a room, the key hints
  always, and all three only while exploring or typing. "Bạn" shows over the local player in a room.
- Tests: `chat_test.gd` (rules; three clients: room-only delivery, refusals, filter, names, join and leave lines),
  `chat_panel_test.gd` (panel, layout, overhead labels, the shell flow against a real server). Preview: the HUD half
  of `scenes/tests/gallery/online_preview.tscn` (`docs/art/online_ui/online_preview_g2c_2x.png`); an in-game capture
  with two players in one room: `docs/art/online_ui/hud_g2c_in_game_1x.png`.

## One theme, one font (G2f, 2026-11-16)

- **`assets/ui/ui_theme.tres`** (the project theme) uses Uiters Pixel (BMFont `assets/ui/font/uiters_pixel_*.fnt`):
  Regular 16 for text with an 18 px line pitch (`Label` `line_spacing` 2), Bold 16 for `Button` and `TabBar`, Bold 32
  for `UiTitleLabel`. The online variations and the `ui_kit_wood_v1` styleboxes moved in from the removed
  `ui_theme_online.tres`; the room screen and room panel set no theme of their own. VT323 is no longer referenced.
- Layouts follow the 18 px line ([art/UI_STYLE.md](art/UI_STYLE.md) §4–6): quest card 320×50 (32 for one row, +18 a
  row, chip 90×35), dialogue box 624×50 at (8, 302) and 68 for three lines, speaker tag 19 tall, [E] key 14×19, menu
  buttons 24 tall, title rows 40, the title-screen panel fitted to its content. `CampusPixelMap` draws its title,
  labels, legend and pin tag in the theme font at 16 px (no engine fallback font).
- Centred widgets with a text-dependent width round it up to an even number (`InteractionPrompt._refresh_label`,
  `PhotoView.show_result`), so they stay on whole pixels with the proportional font.
- Copy limits are measured widths: `SceneTreeTest.text_width(text, bold)`, `Toast.MAX_TEXT_WIDTH` (280),
  `quest_tracker_test` (304 for a step), `dialogue_runner_test` (choice room 268, Bold), and `album_test` places the
  real album copy in the Sổ tay. `dialogue_box_test` measures how many sample words fill a line.

## Rooms and the room screen (G2b, PD-047, 2026-11-16)

- **Branch root `NetLobby`** (`scenes/net/net_lobby.tscn`, `World/NetLobby` in the campus level, exposed as
  `LevelFacade.net_lobby`): each room is a `NetRoom` child named `room_<CODE>` (`room_UIT` for the shared room). The
  server holds every room in one process; a client holds only the room it joined. Lobby RPCs: client → server
  `_request_rooms`, `_join(name, code, create, listed)`, `_room_ready(code)`; server → client `_room_info(count, names)`,
  `_joined(code, count)`, `_refused(reason)`, `_member_count(count)`.
- **Join protocol:** the server checks the request (`RoomRules`), records the member and answers `_joined`. The client
  removes any other room node, adds `room_<CODE>` and answers `_room_ready`; only then does the server spawn the
  member's `RemotePlayer` and make the room's players visible to each other (`RemotePlayer.set_visible_to` →
  `MultiplayerSynchronizer.set_visibility_for`; `public_visibility` is off, and the spawner follows it). So spawns
  never reach a client without the room node, and players of other rooms are never sent.
- **`RoomRules`** (`scripts/net/room_rules.gd`, pure): shared code "UIT"; private codes of 6 characters from
  `ABCDEFGHJKLMNPQRSTUVWXYZ23456789` (no I, O, 0, 1); 20 players per room; display names of 2–16 letters (Vietnamese
  included), digits and single spaces; `check_join` → `Refusal` (BAD_NAME, BAD_CODE, NO_SUCH_ROOM, FULL) with the
  Vietnamese message for each.
- **`NetServer`**: opens room UIT at start; `members(code)`, `room_of(peer)`; a private room is freed when its last
  member leaves; `max_players` (export, 20) can be lowered in tests; positions are accepted only from members of the
  room they are sent to. "Riêng tư/Công khai" is stored per private room for the future friends list.
- **`NetClient`**: `request_rooms()`, `join(name, code)`, `create_room(name, listed)`, signals `room_info`,
  `room_joined`, `join_refused`, `member_count_changed`; sends positions only after joining (`room`, `room_code`).
- **UI** (Figma 15:548 and 57:76, half scale; at G2b a separate `ui_theme_online.tres`, merged into the project theme
  by G2f: Uiters Pixel 16 px and the `ui_kit_wood_v1` 9-slice regions; NinePatchRect frames):
  - `RoomScreen` (`HUD/RoomScreen` in the shell, before PauseMenu): greeting, "Chọn phòng", three cards (UIT with
    count, first names and a bar; code boxes fed by an invisible LineEdit; Riêng tư/Công khai and Tạo mã phòng) and a
    "Tên hiển thị" panel with the status line (where Figma has the friends list, which does not exist yet; "Đổi avatar"
    is G4). Checks name and code with `RoomRules` before asking.
  - `RoomPanel` (`HUD/RoomPanel`, top-left): room title, member count, "Sao chép mã" (`DisplayServer.clipboard_set`,
    toast "Đã chép mã phòng"); no copy button for UIT. ObjectivePointer avoids it.
- **`GameShell`** wires them: on `connected` the room screen opens and holds `MENU` (the player cannot walk behind
  it) and asks for the room info; a join saves the name (`LocalSettings`, `user://settings.cfg`); `room_joined` closes
  the screen, releases `MENU`, shows the panel and moves the quest card below it; a lost connection hides the panel
  and puts the card back. Without a server nothing changes (offline, as in G1).
- Tests: `net_rooms_test.gd` (rules; five clients: UIT, private room by code, wrong code and name, full room,
  isolation, counts, a private room freed), `room_screen_test.gd` (screen, layout and text fit, panel, settings, and the
  shell flow against a real server). Capture: `tests/tools/capture_online_preview.gd`
  (`docs/art/online_ui/online_preview_g2b_2x.png`, at the 1280×720 Figma scale).

## Game shell and level host (G2a, PD-018, 2026-11-16)

- **`scenes/main/game.tscn`** (`GameShell`) is what the title screen's Bắt đầu opens (`TitleScreen.GAME_SCENE`); the
  run/main scene is still the title screen. It holds, and never frees while playing:
  - `LevelHost` (`scripts/world/level_host.gd`): `load_level(scene)` frees the current level, instances the new one as
    its only child and emits `level_loaded(facade)`. Since G5a `enter()` moves through doors and caches the campus
    (PD-049, above).
  - `Gameplay` (`GameplayRoot`): `_ready` wires the HUD only; `bind_level(facade)` wires the level each time one is
    loaded (detector → prompt and interactions, locations → VISITED, guidance, map and its toasts, gate state, every
    `readable_signs` entry → `HUD/SignView`). `GuidanceWiring.release()` drops the old wiring's tracker connections; the
    old level's own signals go with the freed level. `quests` and `items` are set here.
  - `Net` (`NetClient`): `bind_level(facade)` takes the player and `net_room`, then connects if the title screen gave
    a URL.
  - `HUD` (CanvasLayer, layer 2, above the level's generated HUD with the campus map): InteractHints, ObjectivePointer,
    QuestHud, Toast, InteractionPrompt, DialogueBox, SignView, PauseMenu (last child). `Net.notice` → `Toast`.
- **`scenes/main/main.tscn`** is the campus level: the generated campus plus World content, `World/NetRoom`, and the
  hand-owned **`LevelFacade`** (`scripts/world/level_facade.gd`): `level_id = level_campus`, player, detector, hint
  sensor, locations, NPCs, gate, campus map, net room, readable signs. Systems reach the level only through it.
- Tests: `game_shell_test.gd` (structure, binding, reloading the level keeps the GameState, rebinding leaves no old
  connections). Suites that need gameplay load `game.tscn` and find the level at `LevelHost/Main`; level-only suites
  still load `main.tscn`.

## Network spike (G1, 2026-11-16)

PD-047. How to run it: [NETWORK_DEV.md](NETWORK_DEV.md).
- **One room branch on both sides.** `scenes/net/net_room.tscn` (`NetRoom`, Node2D, Y-sorted) holds `Players` and a
  `MultiplayerSpawner` for `remote_player.tscn`, plus the RPC `_submit_position` (any peer → server, unreliable
  ordered). The server and each client give *their* room its own `SceneMultiplayer` with
  `SceneTree.set_multiplayer(api, room path)`, so replicated node paths are relative to the room and match whatever
  scene the room sits in (the server scene, `main.tscn`, or a test branch). SceneTree has no way to unregister a
  branch, so stopping closes the peer and leaves an inert API.
- **Server** (`scenes/net/server_main.tscn`, `NetServer`): `WebSocketMultiplayerPeer` server on `-- --port`
  (`NetConfig`, default 9080). On `peer_connected` it spawns a `RemotePlayer` named by the peer id at `NetServer.SPAWN`
  ((-4, 70), `main.tscn`'s SpawnPoint); on `peer_disconnected` it frees it. Each submitted position goes through
  `NetMovementRules.accept()` (120 px/s × elapsed × 1.5 + 4 px, elapsed capped at 0.25 s), measured in server time.
  No campus collision on the server.
- **`RemotePlayer`**: `peer_id` (spawn only) and `net_position` (always, every 0.05 s) through a
  `MultiplayerSynchronizer` owned by the server. Clients keep up to 16 timestamped snapshots and draw the position
  `INTERP_DELAY` (0.1 s) behind, interpolated; the placeholder sprite reuses `PlayerAnimation` with the drawn
  movement. A client hides its own node; the local `Player` (unchanged) draws that player.
- **Client** (`NetClient`, node `Net` in `main.tscn`, not an autoload): `@export player` and `room`
  (`World/NetRoom`). With a `server_url` it connects, sends `room.to_local(player.global_position)` 20 times a second
  while connected, and emits `notice(text)` (wired to `HUD/Toast` in the scene) on connect, failure and loss. Without
  a URL it does nothing. The title screen's Bắt đầu instantiates `main.tscn`, sets `Net.server_url` from
  `NetConfig.server_url()` (command line `--server`, Web page `?server=`, project setting
  `uiters/network/server_url`), then changes scene; so `main.tscn` run directly and the test suites stay offline.
- `GameplayRoot` is unchanged. Rooms, names and chat are G2; prediction and reconciliation are G9.
- Test: `net_test.gd` (in CI): config, rules, interpolation, main-scene wiring, then a real server and two clients in
  one process.

## Chapter 1 removed (G0b, 2026-11-15)

[ONLINE_PLAN.md](ONLINE_PLAN.md) §3, with the owner's choices: the bag leaves the flow, and the map unlocks at the gate.
- **Deleted:** `ChapterWiring`, `ChapterCompleteScreen` (script and scene), `StuckWiring` and the pause menu's "Về bàn
  phát thẻ", `SaveWiring`, `SaveService` (`scripts/save/`), the title screen's "Tiếp tục" and its confirm step, and
  in `GameState` the snapshot code (`to_snapshot`, `restore`, `SCHEMA_VERSION`), `play_seconds`, `player_position` and the
  `chapter_1_completed` flag. Suites `save_test` and `stuck_test` are gone; `SceneTreeTest` no longer redirects a save
  slot.
- **Out of `main.tscn`, files kept:** the card desk (`scenes/world/card_desk.tscn`), An and Huy (`npc_guide_an`,
  `npc_desk_staff`, their dialogues, art and manifests, for G5's Tòa A counter), the `loc_courtyard_a_e` trigger, and
  the HUD overlays `PhotoView`, `JournalScreen` and `BagScreen`. `AlbumWiring`, `PhotoRules`, `JournalSystem`,
  `InventorySystem.wear()` and `Player.set_uniform()` stay with their unit suites (`photo_view_test`, `album_test`,
  `bag_screen_test`, `inventory_system_test`). The C, J and I actions stay in the InputMap and do nothing while their
  overlays are out of the scene (PD-046 reuses the keys).
- **`GameplayRoot`** (115 lines) no longer creates `JournalSystem`, `AlbumWiring` or the three removed wirings and has no
  `camera`, `photo_view`, `journal_screen`, `album`, `bag_screen`, `chapter_screen`, `save_path`, `resume_from_save`
  or `pause_menu` exports. Only the campus map is bound as an overlay.
- **`quest_orientation_day`** is "Trở thành Uiter" with one step: show the admission letter to the gate guard. Its
  reward sets `map_unlocked`, so the map opens after the gate; `giver_id` is `npc_gate_guard` and there is no completed
  dialogue. G5 rewrites the quest. The locked-map toast reads "Qua cổng để có bản đồ".
- Leaving for the title screen starts the next game fresh: there is no local save (PD-048).

## Gameplay layer: interaction, NPCs, dialogue, first quest (2026-11-05)

This implements Phases B–E under the accepted decisions in
[PATTERN_DECISIONS.md](PATTERN_DECISIONS.md). The design rationale and dependency rules are in
[DESIGN_RATIONALE.md](DESIGN_RATIONALE.md), and current status and test results are in
[PROJECT_STATUS.md](PROJECT_STATUS.md). The generated `CampusPixelArt.tscn`, the campus layout and
all art are unchanged.

**Where it lives (PD-017).** Everything is added to the inherited `scenes/main/main.tscn`:
- `World/Locations`: a `CampusLocations` facade with `LocationTrigger` areas.
- `World/NPCs`: three `npc.tscn` instances, Y-sorted with the Player.
- `HUD/QuestHud`, `HUD/InteractionPrompt`, `HUD/DialogueBox` and `HUD/PauseMenu`.
- `Gameplay` (`GameplayRoot`).

Builders never touch `main.tscn`. `scene_load_test.gd` asserts that the inherited paths
(`World`, `World/Player`, `HUD`, `SpawnPoint`, `Camera2D`) still exist.

**Modules.**

| Layer | Files | Role |
|---|---|---|
| Data (read-only `Resource`s) | `scripts/data/{dialogue_line,dialogue_data,npc_definition,quest_objective,quest_definition}.gd`; `data/{dialogue,npcs,quests}/*.tres`; `data/locations/loc_*.tres` (existing `CampusLocation`) | Content with stable IDs (`npc_*`, `quest_*`, `loc_*`) |
| Simulation (`RefCounted`, no nodes) | `scripts/state/game_state.gd`, `scripts/dialogue/dialogue_runner.gd`, `scripts/quest/quest_tracker.gd` | All mutable state lives in `GameState`. Rules live in `QuestTracker`. Conversation progress lives in `DialogueRunner`. |
| World components | `scripts/interaction/{interactable,interaction_detector}.gd`, `scenes/interaction/interactable.tscn`, `scripts/npc/npc.gd`, `scenes/npc/npc.tscn`, `scripts/world/{campus_locations,location_trigger}.gd` | Detection, NPC enum FSM (`IDLE`/`TALKING`, `state_changed`), and the location facade |
| UI (observes only) | `scripts/ui/{dialogue_box,interaction_prompt,quest_hud}.gd`, `scripts/ui/{title_screen,pause_menu,journal_screen,journal_slot}.gd`, `scripts/ui/ui_{menu_button,tab_bar,progress_bar,check_mark,marks}.gd`, `scenes/ui/*.tscn`, `assets/ui/ui_theme.tres` | Renders signals. `DialogueBox` keeps display state only (typing, pages, marker): the first `interact`/`ui_accept` finishes the page, the next turns it, and only the last page calls `advance()`. `InteractionPrompt` follows the focused target on screen. All static styling comes from the project theme (`gui/theme/custom`, spec in `docs/art/UI_STYLE.md`), selected with `theme_type_variation`; UI scenes have no `theme_override` entries (`ui_theme_test.gd` checks this). `UiMenuButton` swaps its own style at runtime to show focus. |
| Composition root | `scripts/gameplay/gameplay_root.gd` | Creates the simulation objects and connects signals. It holds no rules (about 50 lines). |

**Screens.** `PauseMenu` is the last child of `HUD` in `main.tscn`, a full-rect `Control` over everything else. It
needs no `GameplayRoot` wiring: it uses `get_tree().paused`, runs with `PROCESS_MODE_ALWAYS`, and listens in
`_unhandled_input`. Everything else stops with the tree (player, detector, dialogue typing and input, prompt tweens,
camera, debug keys), so a running dialogue simply waits behind the menu. Godot 4.7.2 delivers `_unhandled_key_input`
before `_unhandled_input`, so an open campus map takes Esc first; `pause_flow_test.gd` holds that on the real scene.
`title_screen.tscn` is `run/main_scene`, and Bắt đầu enters `main.tscn`. "Về màn hình chính" returns to it. That
button frees the campus, so with no save yet it discards progress, and Bắt đầu starts a new game. Title and pause report
choices by signal, and their thin scene-change handlers switch off with `handle_navigation` once the PD-018 shell owns
navigation. `journal_screen.tscn` exists and is tested, but no game scene instances it.

**Flow.**
1. `InteractionDetector` (child of Player, layer 0 / mask 4) focuses the nearest `Interactable`
   (layer 4, physics layer 3 "interaction"). On `interact` (E) it emits `interaction_requested`.
2. `GameplayRoot` asks `QuestTracker.dialogue_for(subject_id)` for quest-specific lines and falls
   back to the interactable's default. It starts `DialogueRunner`, then freezes the Player
   (`Player.set_controls_enabled(false)`) and the detector.
3. On `DialogueRunner.finished`, it releases both and calls
   `QuestTracker.record_event(TALKED_TO, id)`.
4. `LocationTrigger.entered` is routed through `CampusLocations.location_entered` to
   `record_event(VISITED, id)`.
5. `QuestHud` observes `quest_started`/`quest_updated`/`quest_completed`.

**Changed existing files:**
- `player.gd`: `class_name Player` and `set_controls_enabled()`; movement is otherwise unchanged.
- `player.tscn`: adds the `InteractionDetector` child.
- `project.godot`: `interact` = E, and physics layer names player/world/interaction.
- `main.tscn`: the additions above.

The NPCs reuse `player_animation.gd` and the existing player frames with a tint. This is placeholder
presentation, not new art (`metadata/art_status = "placeholder"`). No autoload, plugin or network
dependency was added.

## Map key, map lock and notices (PR 1.3, 2026-11-11)

- **`toggle_map`** (InputMap, M) replaces the `KEY_M` literal in `CampusPixelMap._unhandled_key_input` (PD-014). Esc
  closes the map through the `pause` action, still before the pause menu.
- **Map lock.** `CampusPixelMap.locked`, `set_locked()` and the `open_refused` signal. The map is unlocked by
  default, so the review scenes are unchanged. `GuidanceWiring.refresh()` locks it until the `map_unlocked` story
  flag (set by An's step) and emits `map_unlocked` when it opens.
- **`Toast`** (`scenes/ui/toast.tscn`, HUD index 4, top-right corner): queued one-line notices, 2.5 s each, paused
  with the tree, no alpha. `GameplayRoot` wires three of them:
  - `InventorySystem.item_added` → "Nhận: <item>";
  - `map_unlocked` → "Đã có bản đồ: nhấn M";
  - `open_refused` → "Nhận bản đồ ở bàn phát thẻ".
- **Tests:**
  - new `toast_test.gd` (CI): queue, timing, placement, pause, copy length, map lock;
  - `gameplay_loop_test`: M refused at the start, notices for the card and the map;
  - `pause_flow_test`: it pressed M at the start of a game, so it now unlocks the map first.

## Anti-stuck (VS7, 2026-11-11)

- **`StuckWiring`** (`scripts/gameplay/stuck_wiring.gd`, method connections only):
  - "Về bàn phát thẻ" (`PauseMenu.desk_requested`, `set_desk_available()`) unlocks after the gate check
    (talked to the guard, or the card is owned) and only while exploring;
  - it moves the player to the `loc_courtyard_a_e` anchor and requests a save.
  - After `quest_started`/`quest_updated`, and after resuming a save, a current VISIT step whose area already holds
    the player completes. The check waits two physics frames so the overlaps are current.
- **Facade:** `LocationTrigger.contains_player()` and `CampusLocations.is_occupied(id)`.
- **Pause menu:** a third button and a third key row ("C chụp · J sổ tay · I túi"); the panel is 272×308.
- **Tests:** new `stuck_test`; `ui_screens_test` and `pause_flow_test` step over the new button.

## Save, autosave and Tiếp tục (VS6, 2026-11-11)

- **Snapshot:** `GameState.to_snapshot()` and `restore()` (PD-019), plain JSON, `SCHEMA_VERSION` 1.
  - Contents: items, story flags, outfit, play time, quest status and steps, event counts (album progress), player
    position, level `campus`.
  - `restore()` rejects other versions and malformed data without changing the state. It drops unknown flags and
    statuses.
- **`SaveService`** (`scripts/save/save_service.gd`, PD-022) handles file I/O only:
  - `save()` writes a temp file and then renames it; `load()`, `has_save()`, `is_persistent()`;
  - `quarantine()` moves an unreadable or newer save to `.bad.json` so it is never overwritten.
  - `default_path()` is `user://save_slot_1.json`. While a test suite runs, `SceneTreeTest` redirects it to a
    throwaway file.
- **`SaveWiring`** (`scripts/gameplay/save_wiring.gd`, method connections only):
  - autosaves after a quest change, a gate pass and a new album photo, coalesced to one save per frame;
  - saves at once on `PauseMenu.title_requested`;
  - `resume()` restores the state before the quests start, then places the player (deferred, after the level root
    puts the player on the spawn point), shows the uniform, refreshes guidance and shows the quest card.
  - A bad save is quarantined, the game starts fresh and a toast says so. A non-persistent Web store also gets a
    toast.
- **`GameplayRoot`:** exports `save_path` (empty = no saving, the default for `main.tscn` and the tests),
  `resume_from_save` and `pause_menu`.
- **`TitleScreen`:**
  - unlocks Tiếp tục when a save exists and focuses it;
  - Bắt đầu over a save asks for a second press;
  - both buttons instance `main.tscn`, set the save fields and use `change_scene_to_node`.
- **`PauseMenu`:** "Về màn hình chính" no longer asks twice.
- **Tests:**
  - new `save_test` (round trip, rejects, file I/O, quarantine, one save per frame, resume a real game, unreadable
    save);
  - `pause_flow_test` (title → play → leave → Tiếp tục resumes the step and position);
  - `ui_screens_test` (title save states, pause leaves in one press).

## Bag, UIT shirt and the chapter end (VS5, 2026-11-11)

- **Rules:**
  - `ItemDefinition.wearable`; `item_uit_shirt` (wearable).
  - `GameState.outfit`, `GameState.play_seconds`, and the story flag `chapter_1_completed`.
  - `InventorySystem.wear()` and `is_worn()`, signal `outfit_changed`.
  - `QuestObjective.Kind.EQUIP` with `QuestTracker.EQUIPPED`. `GuidanceWiring` shows no target for EQUIP: the
    step happens in the bag.
- **Quest:**
  - step 5 "Quay lại gặp chị An" (TALK_TO An, `an_shirt`, gives the shirt);
  - step 6 "Mặc áo đồng phục (nhấn I)" (EQUIP, sets `chapter_1_completed`).
- **`BagScreen`** (`scenes/ui/bag_screen.tscn`, HUD index 10): a view only.
  - I (`toggle_bag`) and Esc. One `UiMenuButton` per item. The chosen item shows its name and description, and a
    wearable item adds "Mặc" (or a locked "Đang mặc").
  - `set_items(rows)`, signal `wear_requested`.
- **`ChapterCompleteScreen`** (HUD index 11):
  - "Chương 1 hoàn thành", photos x/6, the time as m:ss, a hook line, and "Tiếp tục khám phá".
  - Esc also closes it.
  - The button takes focus only after 0.4 s, so the press that ended the chapter cannot close the screen.
- **`ChapterWiring`** (`scripts/gameplay/chapter_wiring.gd`, method connections only):
  - fills the bag when it opens;
  - `wear_requested` → `wear()` → `EQUIPPED`;
  - `outfit_changed` → `Player.set_uniform()`;
  - `quest_completed` with the chapter flag → closes the bag, then opens the chapter screen.
- **`GameplayRoot`:**
  - exports `bag_screen` and `chapter_screen`, both MENU overlays;
  - the I, J and Esc keys of the Sổ tay, the bag and the chapter screen work only while exploring or while that
    screen is open;
  - `_process` adds to `play_seconds`.
- **Uniform look:** `Player.uniform_material`, a `ShaderMaterial` with `assets/player/player_uniform_swap.gdshader`.
  It swaps only the placeholder's yellow shirt (#efb84f) for #eee5cf; the brown backpack is left alone. It is
  presentation only: what is worn lives in `GameState.outfit`.
- **Tests:**
  - new `bag_screen_test` (bag and chapter screen);
  - `inventory_system_test` (wear, EQUIP);
  - `gameplay_loop_test` (steps 5–6 and the chapter end);
  - `pause_flow_test` (Esc closes the bag first);
  - `quest_tracker_test` (EQUIP targets are items);
  - `ui_theme_test`.

## Step 4, the full album and the side NPCs (VS4, 2026-11-11)

- **Any-of photo step:** `QuestObjective.target_ids` plus `required_count` (default 1; empty `target_ids` means
  just `target_id`).
  - `QuestTracker.progress()`, `pending_targets()` and `is_satisfied()` read the PHOTOGRAPHED counts in `GameState`,
    so there is no new state.
  - A new landmark re-emits `quest_updated` for the same step. A repeat photo or a landmark outside the list emits
    nothing.
  - `QuestHud.step_text()` appends "(x/k)".
- **Guidance:**
  - For a photo step, `GuidanceWiring.target_node()` is the pending landmark nearest the player (the player is
    injected).
  - The map gets every pending landmark through `CampusPixelMap.set_objectives()`. `set_objective()` remains for a
    single target.
- **Album:** the five other `loc_*` resources carry album data (appearance lines from `APPEARANCE_EVIDENCE.md`,
  fictional notes) and an `AtlasTexture` cell of the regenerated `album_places_v01.png`. `album_sheet_cli.gd` now
  also hides the NPCs.
- **NPCs:**
  - Bình moved beside `loc_cafe_voi`, with a one-level choice and photo tips.
  - Chi moved beside `loc_nha_an_door` (ambient).
  - Both keep their placeholder looks.

## Photo mode, JournalSystem and the album (PR 1.4, 2026-11-11)

- **Quest kind `PHOTOGRAPH`** (`QuestObjective.Kind`, target a `loc_*`). `QuestTracker.PHOTOGRAPHED` is a new
  event kind. A photo step that becomes current when its landmark was already photographed completes at once
  (CHAPTER_1 §7). Chapter 1 step 3 photographs `loc_toa_e_door`; the quest completes there until VS4 adds steps 4–6.
- **`CampusLocation` album fields** (PD-035): `album_title`, `album_appearance`, `album_note` (fiction),
  `album_image`, `photo_subject` (offset from the anchor), `photo_radius` (0 = not photographable),
  `fact_source_url`, `fact_verified`. All default to empty, so other locations are unchanged.
- **`PhotoRules`** (`scripts/photo/photo_rules.gd`, static, pure): the nearest photographable landmark. The result is
  `OK` within its radius, `TOO_FAR` within 3 radii and `NOTHING` beyond that. The viewfinder is fixed on the player
  (owner, 2026-11-11), so there is no framing check.
- **`JournalSystem`** (`scripts/journal/journal_system.gd`, `RefCounted`, PD-021): the album slots in order, photo
  count and percentage, `photograph(id)` (records `PHOTOGRAPHED` through the tracker, so quests see it, and emits
  `entry_unlocked` the first time). It has no state of its own: a photo is the event count in `GameState`.
- **`PhotoView`** (`scenes/ui/photo_view.tscn`, HUD index 8): it opens and closes itself with C (`photo`) like the
  map. Esc (`pause`, in `_unhandled_key_input`) closes it before the pause menu. E (`interact`, in
  `_unhandled_input`) emits `shutter_pressed`. `finish_shot()` flashes and closes; `show_result()` shows a reason.
- **`JournalScreen`** (HUD index 9): J (`toggle_journal`) and Esc. The places page is the album: focusable slots and a
  card (`set_place()`, `select_place()`).
- **`AlbumWiring`** (`scripts/gameplay/album_wiring.gd`, split from `GameplayRoot`, PD-002): shutter → `PhotoRules`
  (anchors from `CampusLocations`) → `JournalSystem.photograph()` → toast "Album: <name>" or "Đã có trong Album". It
  refills the album page when it opens and when a photo is added.
- **`GameplayRoot`:** new exports `camera`, `photo_view`, `journal_screen` and `album` (6 `CampusLocation`s,
  CHAPTER_1 §4). The map, photo view and Sổ tay share one helper that holds a mode while the overlay is visible:
  MAP, PHOTO and MENU respectively. `PrototypeCamera.zoom_locked` is on only in PHOTO: 1:1, and the debug zoom keys
  and wheel are ignored.
- **Album picture:** `assets/ui/album/album_places_v01.png` is a 960×96 sheet of 160×96 cells, one per slot. It is a
  crop of the in-game render of existing art, made by `scripts/journal/album_sheet_cli.gd` (needs a renderer).
  The Tòa E art is split into strips, so no single atlas region shows the entrance. The album entries are
  `AtlasTexture`s cut from it. Manifest: `ui_album_places_v01` (`review`).
- **Tests:**
  - new `album_test` (rules, photo step, journal, authored album data);
  - new `photo_view_test` (keys, shutter, flash, layout, zoom lock);
  - `gameplay_loop_test` (step 3, the album);
  - `pause_flow_test` (Esc closes the photo view and the Sổ tay first);
  - `ui_screens_test` (album card).

## Dialogue choices and the gate guard (PR 1.2, 2026-11-11)

- **`DialogueChoice`** (`scripts/data/dialogue_choice.gd`): `text` (≤ 26 characters) and `reply`
  (`PackedStringArray`, spoken by the speaker of the offering line). The reply is plain text on purpose: a typed
  `Array[DialogueLine]` made the two resource scripts reference each other and leaked at exit.
  `DialogueLine.choices` defaults to empty, so existing dialogue is unchanged.
- **`DialogueRunner`**:
  - `current_choices()`; `choose(index) -> bool` inserts the reply lines after the current line, emits
    `choice_made`, then advances;
  - `advance()` waits while a choice is pending; `choices_offered` fires when such a line starts;
  - `index` and `count` count the inserted lines. The `DialogueData` is never changed.
- **`DialogueBox`**:
  - once the last page of a line with choices is read, `Tags/Choices` (a framed list of `UiMenuButton`s, 288×32
    each) opens above the box on the right;
  - the buttons arm after the input lock, so a burst of E picks nothing; ↑/↓ move, E/Enter or a click pick;
  - after a pause the menu re-locks and returns to the same row.
- **Content:** `gate_no_card` line 1 offers three jokes, and `an_card` line 1 offers two. Choices change no state.
- **`NPC.interactive`** (default `true`): `false` turns the Interactable off (layer 0, not monitorable).
  `World/NPCs/GateGuard` (`npc_gate_guard`, at (22, 8) beside the gate check) is display only; the gate check stays
  `World/GateA/Checkpoint`.
- **Art:** `npc_gate_guard_v01` (16×24, 4 directions), made like the desk staff: an Agent Sprite Forge master
  (owner chose take 1), then hand-finished in `game/art_source/npc_gate_guard_v01/handpixel/`. Manifest `review`.
- **Tests:** `dialogue_runner_test` (choice rules, authored choices fit and have replies), `dialogue_box_test`
  (menu, lock, keys, click, pause, layout), `gameplay_loop_test` (the gate joke, An's choice, the guard is display
  only and leaves the way open), and `ui_theme_test`, whose themed gate playback now takes the first choice.

## Card desk art and staff sprites (2026-11-11)

- `scenes/world/card_desk.tscn` now uses `prop_help_desk_v01` (`Table`, StaticBody2D at the origin, 48×6 footprint) and
  `prop_desk_banner_v01` (`Banner`, StaticBody2D at y -24 with two pole footprints), both on one 62×59 canvas
  (`assets/campus/card_desk/`). The staff stand 22 px behind the table front, between the two sorts.
- `World/CardDesk` is at (-220, -840), An at (-232, -862) and Huy at (-208, -862); the talk spot is 30 px in front of
  them (the tests use `Vector2(0, 30)`).
- An and Huy use `assets/npc/npc_guide_an_v01_frames.tres` and `npc_desk_staff_v01_frames.tres` (the player's frame
  layout, 4 directions, idle repeated in the walk columns) and a white tint.
- Sources: Agent Sprite Forge masters (Codex local CLI) and hand-finished pixel maps in
  `game/art_source/npc_staff_uit_v01/handpixel/` and `game/art_source/prop_help_desk_v01/handpixel/`. Manifests are
  `review`; the colours use the UIT brand ramp of `upl_core_v1` (approved 2026-11-11).

## Guidance, interaction hints, map (PD-037, 2026-11-11)

- **`QuestObjective.marker_location_id`** names the anchor the guidance points at. `QuestTracker.active_objective()`
  returns the current objective of the first active quest. New location `loc_gate_a_check` (`World/Locations/GateACheck`
  at the gate check) is step 0's target.
- **`GuidanceWiring`** (`scripts/gameplay/guidance_wiring.gd`, RefCounted, created by `GameplayRoot`): resolves the
  target as the marker location, else the VISIT location, else the TALK_TO NPC under `World/NPCs`. It hands the
  target to the pointer, hints and map on every quest signal, passes the detector focus to the pointer, and is
  switched on only in EXPLORE.
- **`ObjectivePointer`** (`scenes/ui/objective_pointer.tscn`, HUD index 2): "!" above an on-screen target (hidden when
  that target is focused), otherwise an edge arrow in 8 directions inside the 8 px safe margin; whole pixels.
  The arrow slides along its edge out of any visible panel in `avoid` (wired in `main.tscn`: the quest card and the
  toast), keeping its direction (owner playtest 2026-11-12: the card hid the arrow after the gate).
- **`InteractHints`** (`scenes/ui/interact_hints.tscn`, HUD index 1) and **`InteractionHintSensor`** (player child, r 96):
  talk or look icons over nearby interactables. `Interactable.hint` (`TALK`/`LOOK`) and `marker_height`; NPCs set TALK
  and 20 px.
- Marks are bitmaps in `UiMarks` (`EXCLAIM`, `BUBBLE`, `EYE`) drawn in 2 px cells (`draw_bitmap`).
- **`CampusPixelMap`** (script only; the generated scene is unchanged): UI frame, theme-font title "Bản đồ khuôn viên UIT" (VT323 until G2f),
  legend and "M / Esc: đóng", a blinking "Bạn" pin drawn last, and `set_objective()` for the objective diamond.
- **`QuestHud.peek_seconds`** is 4 s.
- Tests: new `guidance_test.gd` (CI); `gameplay_loop_test` (step targets, edge arrow after the gate, hints at the desk,
  no guidance after completion); `quest_tracker_test` (marker locations exist).

## UX pass: quest tracker, ModeController, pause (2026-11-11)

Audit and sources: [UX_AUDIT.md](UX_AUDIT.md).
- **`ModeController`** (PD-033, `scripts/gameplay/mode_controller.gd`, `RefCounted`, owned by `GameplayRoot` as
  `modes`): `Mode { EXPLORE, DIALOGUE, MAP, PHOTO, MENU }`, `request(mode) -> bool` (only from EXPLORE),
  `release(mode)`, signal `mode_changed`. `GameplayRoot` requests DIALOGUE when a conversation starts, MENU while the
  sign close-up is open, and MAP when the campus map becomes visible (the map is hidden again if the request fails). On
  every change it gives the player and the detector the controls only in EXPLORE, hides the quest tracker outside
  EXPLORE, and leaves the map's keys on only in EXPLORE and MAP, so M cannot open the map over a dialogue.
  `_set_exploring()` is gone. `GameplayRoot.campus_map` is a new optional export (`HUD/CampusMap`).
- **`QuestHud`** views `HIDDEN`, `CHIP`, `CARD`: the card is two rows ("<period> · <quest>", step). It peeks for
  `peek_seconds` (6 s) on start, step and completion, then folds to the "[Tab] Nhiệm vụ" chip (or hides when no quest
  is active). `toggle_quest` (Tab, new InputMap action) pins it open or folds it; `set_suppressed()` hides it. `text` still
  takes 1–3 rows for previews.
- **`PauseMenu`**: a key list under the buttons; "Về màn hình chính" needs a second press (`CONFIRM_TEXT`), and closing
  the menu cancels.
- Tests: new `mode_controller_test.gd` (CI); `hud_widgets_test` (two-row card, views, Tab, suppression),
  `gameplay_loop_test` (M blocked during dialogue, the map freezes the player), `ui_screens_test` and `pause_flow_test`
  (confirm step, key list), `quest_tracker_test` (authored steps ≤ 30 characters).

## Chapter 1, PR 1.1: key items, quest rewards, card desk (2026-11-11)

Implements PD-032, PD-034 and the first three steps of PD-036 ([CHAPTER_1.md](archive/CHAPTER_1.md), archived).

- **Items (PD-034).** `ItemDefinition` (`scripts/data/item_definition.gd`; `data/items/item_admission_letter.tres`,
  `item_student_card.tres`): `item_id`, `display_name`, `description`, `icon`. `GameState.items` holds the owned ids; a
  new game owns the letter. `has_admission_letter` and `has_student_card` are now properties derived from `items` (their
  setters add or remove the item), so `GateCheckpoint`, dialogue conditions and existing tests read them unchanged.
  `InventorySystem` (`scripts/inventory/inventory_system.gd`, `RefCounted`, created by `GameplayRoot` from its
  `items` export): `give`, `take`, `has_item`, `definition`; signals `item_added`, `item_removed`. No bag UI yet (VS5).
- **Story flags.** `GameState.STORY_FLAGS` (`map_unlocked`, `letter_processed`) live in `GameState.flags`;
  `set_flag()` accepts only those. `has_flag()` and `GameState.is_known_flag()` know item and story flags, so dialogue
  conditions may use both.
- **Quest rewards (PD-032).** `QuestObjective.take_items`, `give_items`, `set_flags` (empty by default).
  `QuestTracker._advance` applies them through the injected `InventorySystem` before it emits `quest_updated` or
  `quest_completed`.
- **Auto-start.** `QuestDefinition.auto_start`; `QuestTracker.start_auto_quests()` starts those quests. `GameplayRoot`
  calls it right after `QuestHud.bind`, so the HUD shows step 0 from the first frame.
- **Quest data.** `quest_orientation_day` is now "Chương 1: Nhập học" with steps 0–2: talk to `npc_gate_guard` (the
  objective has no dialogue, so the gate's own `gate_no_card` plays), visit `loc_courtyard_a_e`, talk to An (`an_card`;
  rewards: the card, `map_unlocked`, `letter_processed`). The quest completes after step 2 until the later slices add
  steps 3–6. The unused `an_offer`, `an_return` and `binh_quest` dialogues were removed.
- **Card desk.** `scenes/world/card_desk.tscn` (first a placeholder from existing props; replaced by real art the same
  day, see "Card desk art" above) at `World/CardDesk` (-250, -852, later -220, -840), in front of the Tòa A facade that faces the A–E
  courtyard. An (`World/NPCs/GuideAn`, moved from the gate) and the new `DeskStaff` (`npc_desk_staff`, "Huy", a
  provisional name) stand behind it at (-262, -866) and (-238, -866). `World/Locations/CourtyardAE`
  (`loc_courtyard_a_e`, r 40) is the step 1 trigger. `npc_gate_guard.tres` defines the guard for data checks; the
  guard figure comes in PR 1.2.
- **Tests.** New `inventory_system_test.gd` (CI). `quest_tracker_test` (auto-start quests need no offer),
  `dialogue_runner_test` (known flags), `gameplay_loop_test` (Chapter 1 steps 0–2, the card at the gate, and an 8 px
  flood fill that proves the desk is reachable on foot from the gate), `hud_widgets_test` and `pause_flow_test` (An's
  new spot and one-line default) were updated on purpose.

## Gate check and conditional dialogue (MVP step 1, 2026-11-06)

Implements `MVP_CAMPUS_TOUR.md` (now `archive/`) §5 and §10 item 1 without `Outside_Gate` (needs the PD-018 shell)
and without the letter → card exchange (MVP step 2).

- **`GameState` item flags.** `has_admission_letter` (starts `true`) and `has_student_card` (starts
  `false`). Data refers to them by name through `has_flag(name)`; only names in
  `GameState.ITEM_FLAGS` are valid (others log an error and read `false`).
- **Conditional dialogue lines.** `DialogueLine.requires_flags` (all must be true) and
  `blocks_flags` (none may be true), both empty by default, so existing dialogue is unchanged.
  `DialogueRunner.new(state)` filters the lines when a conversation starts
  (`available_lines(data)`); it never modifies the `DialogueData`. No state = every flag reads false.
  If no line applies, `start()` returns `false` and emits nothing. `index`/`count` in `line_started`
  refer to the filtered lines.
- **`Interactable.current_dialogue()`.** The overridable default lines (returns `dialogue`).
  `GameplayRoot` uses it after the quest override. When it returns `null` the interaction is
  instant: `interact()` then `finish_interaction()`, no dialogue, no freeze, no `talked_to` event.
- **`GateCheckpoint`** (`scripts/interaction/gate_checkpoint.gd`, `scenes/interaction/gate_checkpoint.tscn`):
  an `Interactable` (`subject_id = npc_gate_guard`, prompt "Trình giấy tờ") that owns the card-check
  rule. `configure(state)` injects `GameState`; `outcome()` is `PASS` (card), `GUIDED` (letter only)
  or `REFUSED` (neither, also when unconfigured). The outcome is fixed at `interact()`.
  Signals: `card_shown` + `passage_granted` at once on `PASS`; `passage_granted` after the
  `gate_no_card` dialogue on `GUIDED`; `passage_refused` after `gate_refused` on `REFUSED`.
- **`GateBarrier`** (`scripts/world/gate_barrier.gd`, `scenes/world/gate_barrier.tscn`): a
  `StaticBody2D` on the world layer. `open()`/`close()` toggle the shape (deferred) and the child
  `ClosedArt` (the two v04 leaves that span the opening) and `OpenArt` (the same leaves folded against
  the pillars, with small always-on footprints), and emit `opened`/`closed` once per change.
- **`FenceRun`** (`scripts/world/fence_run.gd`, `scenes/world/entrance/fence_run.tscn`): a fence along a
  polyline of ground points. It builds v02 panels and v04 pillars as transient children (like `FenceRow`) and one
  body with overlapping collision shapes, so corners have no gap. It draws flat, 1:10 rising-right and 1:1 segments;
  other shapes keep collision only and warn. `World/GateFrontage` in `main.tscn` holds three runs and the invisible
  `EndStops`. `main.tscn` takes the generated `World/FenceRows` and the two data fence bodies out of physics with
  `process_mode = disabled`, so no generated file changes. `FenceRow` stays in use in the generated demo scene.
- **Ground v02 (PD-031):** `CampusGroundV02` (`scenes/campus/CampusGroundV02.tscn`, generated by
  `scripts/campus/campus_ground_v02_cli.gd`, z −49, display only) draws lawns, paving, courts, parking and roads as
  textured polygons with straight diagonal edges, kerbs and paved verges. The v01 tile `Ground` stays below it as data.
  Surfaces of courts and plazas: `data/campus/ground_v02_surfaces.json`. Rebuild after changing the textures table,
  the surfaces file or the conversion. Guarded by `tests/campus_ground_v02_test.gd` and the CLI `--check`.
- **Landscaping (P3c):** `World/Landscape` (Y-sorted) holds one node per area: `GateA`, `ToaA`, `SanCo`, `ToaC`,
  `North`, `Parking`, `Lawns`. Rows use `PropRow`; props are the scenes in `scenes/campus/gate_demo/props/`
  (new: lettered bench, dolphin bin, round planter, sign post, hedge, palm, flagpole, bike shed, red and blue
  motorbike). The bike shed roof fades with `CanopyFade` (PD-027). `Phase02/Details` (placeholder marks) is hidden.
  Guarded by `tests/landscape_test.gd`.
- **Map edge (P3a):** `CampusBoundaryGround` (`scenes/world/campus_boundary.tscn`, z −51, display only) is a lawn below the
  ground tiles, so cells without tiles never show the clear colour. `World/Boundary` holds the edge `Blocker`
  (StaticBody2D, layer 2, five rotated rectangles along the painted edge) and `Trees` (PropRows). Seven placeholder
  fragments at Gate B are hidden by name. Guarded by `tests/campus_boundary_test.gd`.
- **Gate B (F-07):** `World/GateBArtSet` (`scenes/campus/gate_demo/GateBArtSet.tscn`) is the hand-owned rear-gate set, instanced on the `gate_b` data anchor `(-32, -2741)`; its pieces live in `scenes/world/entrance/gate_b_*.tscn` and follow the usual prop contract (StaticBody2D, layer 2 / mask 0, bottom-centre pivot, separate `Footprint`). The gate is closed and there is **no checkpoint** there: `World/Boundary` still owns the collision that keeps the player inside. `GateBApron` (`scenes/world/entrance/gate_b_apron.tscn`, z −48) paints the concrete apron and the lane out to Xa lộ Hà Nội. Guarded by `tests/gate_b_test.gd`.
- **`GateStreet`** (`scenes/world/entrance/gate_street.tscn`, no script): the road, sidewalks and median in front of
  gate A as `Polygon2D` and `Line2D` nodes at z -48, above `Ground`, so it also hides the stepped ground edge and the
  asphalt pockets in it. Display only: no collision. The near curb is the fence line moved down 48 px, so the corners
  line up without corner pieces.
- **`PropRow`** (`scripts/world/prop_row.gd`, `scenes/world/entrance/prop_row.tscn`): places a scene at even steps along a
  straight line, on whole pixels, as transient children. `World/GateFrontage/Street` uses it for trees, tree pits and
  lamps, `GateStreet` for lane marks, and `World/ToaAForecourt` for benches and trees.
- **Tòa A area** (texture `uit_building_toa_a_v02.png` since the 2026 repaint, C-21): `main.tscn` overrides the texture of the generated `World/BuildingArt/building_07` with the repainted
  art (same size, silhouette and anchor), adds the display-only `ToaAForecourtGround` (`scenes/world/toa_a_forecourt.tscn`,
  no script) and the props in `World/ToaAForecourt`. No generated file changes.
- **Tòa B area (PD-024):** `main.tscn` hides the generated `World/BuildingArt/building_06` and adds the hand-owned,
  Y-sorted `World/ToaB`:
  - `Base` at z -1: the low wall band, always under the player;
  - `UpperB1`…`UpperB6`: one sprite per block, each at that block's ground pivot;
  - the decals `Apron` and `Steps`;
  - curved planters and parked bikes, each a `StaticBody2D` with its own footprint;
  - reused prop scenes.

  All art comes from two atlases (`assets/campus/buildings/uit_building_b_v03.png`,
  `assets/campus/toa_b/uit_building_b_props_v02.png`) through `region_rect`. The building's collision stays the generated
  `Phase02/Buildings/building_06` footprint. `World/Locations` gains `ToaBDoor` and `ToaBLobby`. No generated file changes.
- **Tòa E area (PD-025):** `main.tscn` hides the generated `World/BuildingArt/building_04` and adds the hand-owned,
  Y-sorted `World/ToaE`:
  - `Base` at z -2: the stone podium storey and the column feet, always under the player;
  - `UpperS00`…`UpperS18`: 16 px strips along the long axis, each at the front-most point of the tower footprint in
    the strip; `UpperE02`…`UpperE08`: rows on the south-east face; `UpperSpiral` and `UpperCol1`…`UpperCol6`;
  - the decals `Apron` (z -3) and `Stair` (z -1, over the podium);
  - topiaries, palms, the flagpole and the UIT letters, each a `StaticBody2D` with its own footprint;
  - reused prop scenes (lamps, bench, bin, notice board, shrub beds). The campus's generated trees around E stay.
  All art comes from two atlases (`assets/campus/buildings/uit_building_e_v02.png`,
  `assets/campus/toa_e/uit_building_e_props_v02.png`) through `region_rect`. The building's collision stays the generated
  `Phase02/Buildings/building_04` footprint. `World/Locations` gains `ToaEDoor`. No generated file changes.
- **Tòa C area (PD-026):** `main.tscn` hides the generated `World/BuildingArt/building_02` and adds the hand-owned,
  Y-sorted `World/ToaC`:
  - `Base` at z -2: the ground-floor storey, the lobby pillars and the inner lobby, always under the player;
  - `UpperS00`…`UpperS69`: 16 px strips along the long axis, each at the front-most ground point of the building in the
    strip; `UpperW00`…`UpperW07`: rows on the west end of the west block;
  - the decal `Apron` (z -3);
  - reused prop scenes (benches, bins, lamps, shrub beds, notice board). The campus's generated trees around C stay.
  All art comes from two atlases (`assets/campus/buildings/uit_building_c_v02.png`,
  `assets/campus/toa_c/uit_building_c_props_v02.png`) through `region_rect`. The building's collision stays the generated
  `Phase02/Buildings/building_02` footprint. `World/Locations` gains `ToaCDoor`. No generated file changes.
- **C–E link (PD-027):** `main.tscn` adds the hand-owned, Y-sorted `World/LinkCE` between Tòa C and Tòa E:
  - `Terrace` at z -4: the stone terrace, its paths and two 5-step flights as one flat ground decal (blocks nothing);
  - `Post00`…`Post19`, `Planter*`, `Bed*`, `WallEdge`, `Umbrella0`…`Umbrella5`: `StaticBody2D`s on the world layer,
    each with a `Footprint` polygon and, unless Tòa E hides it from the camera, a `Sprite2D` from the props atlas;
  - `CanopyFade` (`scripts/world/canopy_fade.gd`, `Area2D` on the roof's ground footprint) with `Roof` (`Sprite2D`,
    z 1): the roof always draws above the player and fades to alpha 0.35 while the player stands under it.
  Art: `assets/campus/c_e_link/` (roof, props atlas, terrace decal). No generated file changes.
- **Tòa D area (PD-028):** `main.tscn` hides the generated `World/BuildingArt/building_01` and adds the hand-owned,
  Y-sorted `World/ToaD`:
  - `Base` at z -2 (lower walls), `Apron` at z -3;
  - `UpperPorch` (porch roof and posts at the porch's front edge), `UpperE00`…`UpperE08` (rows on the visible short
    end), `UpperS00`…`UpperS16` (strips along the long axis);
  - reused prop scenes (shrub beds, bench, bin, lamp, notice board).
  Art: `assets/campus/buildings/uit_building_d_v02.png`, `assets/campus/toa_d/uit_building_d_props_v02.png`. Collision
  stays the generated `Phase02/Buildings/building_01` footprint. `World/Locations` gains `ToaDDoor`.
- **Nhà ăn area (PD-029):** `main.tscn` hides the generated `World/BuildingArt/building_05` and adds the hand-owned,
  Y-sorted `World/NhaAn`:
  - `Base` at z -2 (plinth, lower walls, railing), `Apron` at z -3 (ground decal);
  - `UpperC00`…`UpperC28` (16 px screen columns, each at the front-most ground point of its walls);
  - the covered walkway: `CanopyFade` with `Roof` at z 1 (PD-027), `StaticBody2D` props for the arch legs, the easel and
    the step cheeks, `Rail0`…`Rail2` (collision only);
  - two reused tree scenes and `DoorInteract` (an `interactable.tscn` instance, subject `door_nha_an`, dialogue
    `nha_an_preparing`: "Đang chuẩn bị" until the interior exists).
  Art: `assets/campus/buildings/uit_canteen_v02.png`, `assets/campus/nha_an/uit_canteen_props_v02.png`. Collision stays
  the generated `Phase02/Buildings/building_05` footprint. `World/Locations` gains `NhaAnDoor` (`loc_nha_an_door`).
- **Canteen area (PD-030; shown as Café Vối until 2026-11-10, ids keep `cafe_voi`; the map label comes from
  `CampusPixelMap.LABEL_OVERRIDES` because the Phase 01 export is byte-pinned):** `main.tscn` hides the generated `World/BuildingArt/building_03` and adds the hand-owned,
  Y-sorted `World/CafeVoi`:
  - `Base` at z -2, `Apron` at z -3, `UpperC00`…`UpperC16` (16 px screen columns at the front-most wall point);
  - `StaticBody2D` props with small footprints (tables, chairs, umbrella poles, planters, counter, board, tarp posts) and
    two pot sprites;
  - `FadeUmbrella0`…`2` and `FadeTarp` (`CanopyFade` + `Roof` at z 1, PD-027);
  - `CounterInteract` (`counter_cafe_voi`, dialogue `cafe_voi_counter_preparing`: "Đang chuẩn bị") and `BoardInteract`
    (`board_cafe_voi`, dialogue `cafe_voi_board`: the café's public description). Reading the board is recorded as
    `TALKED_TO(board_cafe_voi)` by `GameplayRoot`; the JournalSystem (PD-021) is meant to count it as visited.
  Art: `assets/campus/buildings/uit_cafe_voi_v02.png`, `assets/campus/cafe_voi/uit_cafe_voi_props_v02.png`. Collision
  stays the generated `Phase02/Buildings/building_03` footprint. `World/Locations` gains `CafeVoiDoor` (`loc_cafe_voi`).
- **`ReadableSign`** (`scripts/interaction/readable_sign.gd`, `scenes/interaction/readable_sign.tscn`):
  an `Interactable` with a `closeup` texture. `interact()` emits `read_requested(closeup)`. It has no
  dialogue, so `GameplayRoot` treats it as an instant interaction.
- **`SignView`** (`scripts/ui/sign_view.gd`, `scenes/ui/sign_view.tscn`): the full-screen close-up in
  `HUD`, before `PauseMenu`. `show_sign(texture)` and `close()` emit `opened`/`closed`; `interact` or
  `pause` closes it in `_unhandled_key_input`, so Esc never reaches the pause menu while it is open.
- **Wiring.** `main.tscn` adds `World/GateA/{Barrier,Checkpoint,StoneSignReader}` at gate A
  (provisional placement) and connects `Checkpoint.passage_granted` → `Barrier.open` in the scene
  file (PD-001). `GameplayRoot.gate` (optional export) receives `configure(state)`.
  `StoneSignReader.read_requested` → `SignView.show_sign` is also connected in the scene file;
  `GameplayRoot.sign_view` (optional export) holds the player while the view is open.

Limits: the barrier's open state is per session and not in `GameState` (revisit with the save
and day-change work); a quest objective that targets `npc_gate_guard` would override the gate
dialogue, but the gate rule still runs at `interact()`.

## Campus scene (current world)

`scenes/main/main.tscn` inherits the generated `scenes/campus/CampusPixelArt.tscn` and adds only the
gameplay layer described above. Never hand-edit or editor-save the generated scene; rebuild it with
`res://scripts/campus/campus_pixel_cli.gd` (CI runs it with `-- --check`).

```
Main (inherits CampusPixelArt, script campus_pixel_art.gd)
├─ Ground (TileMapLayer, uit_campus_tileset_v01.tres)
├─ World (Y-sorted)
│  ├─ Player (player.tscn)        ├─ BuildingArt (draft building sprites)
│  ├─ Trees / DataProps            ├─ FenceRows (fence_row.tscn instances)
│  ├─ GateAArtSet (hand-editable; gate, booth, sign, props)
│  ├─ GateFrontage (main.tscn only: fence_run.tscn instances; replaces FenceRows there)
│  ├─ ToaB (main.tscn only, PD-024: base + 6 per-block upper sprites, planters, bikes, props; hides BuildingArt/building_06)
│  ├─ ToaE (main.tscn only, PD-025: base + 19 strips, 7 south-east rows, spiral, 6 columns, stair, props; hides BuildingArt/building_04)
│  ├─ ToaC (main.tscn only, PD-026: base + 70 strips, 8 west-end rows, apron, props; hides BuildingArt/building_02)
│  ├─ LinkCE (main.tscn only, PD-027: terrace decal, posts, beds, umbrellas, CanopyFade + Roof at z 1)
│  ├─ ToaD (main.tscn only, PD-028: base + porch + 17 strips + 9 end rows, apron, props; hides BuildingArt/building_01)
│  ├─ NhaAn (main.tscn only, PD-029: base + 29 columns, apron, walkway CanopyFade + Roof, props, door Interactable; hides BuildingArt/building_05)
│  ├─ CafeVoi (main.tscn only, PD-030: base + 17 columns, apron, tables/chairs/umbrellas, 4 CanopyFade roofs, counter + board Interactables; hides BuildingArt/building_03)
│  ├─ Locations (CampusLocations facade + LocationTrigger areas)   ← gameplay layer
│  └─ NPCs (3 × npc.tscn)                                          ← gameplay layer
├─ Phase02 (Phase 02 placeholder buildings/fences/gates: collision source; P toggles the review layer)
├─ DemoOverlay (missing-fence-art lines), DemoBounds, SpawnPoint
├─ ReferenceOverlay (Phase 01 top-down render; editor/desktop only, absent in Web exports)
├─ Camera2D (PrototypeCamera inspection camera)
├─ HUD: CampusMap (M) + QuestHud, InteractionPrompt, DialogueBox, PauseMenu (Esc)  ← gameplay layer
└─ Gameplay (GameplayRoot composition root)                        ← gameplay layer
```

**Build pipeline (offline, Builder pattern PD-004).** `game/data/campus_3d/` (Phase 01 export,
hash-pinned) → `CampusLayoutImporter` + `CampusCoordinateConverter` → `CampusSceneBuilder` writes
`Campus2DPrototype.tscn` (Phase 02 review scene) → `GateDemoBuilder` writes `GatePixelArtDemo.tscn`
→ `CampusPixelBuilder` writes `CampusPixelArt.tscn`. Each CLI under `scripts/campus/*_cli.gd` is the
director and supports a read-only check. The two review scenes are build inputs and CI-verified, so
they stay. `GateDemoBuilder.CELL` is the single 16 px grid constant.

**Inspection glue.** The root scripts of the three campus scenes (`campus_pixel_art.gd`,
`gate_pixel_art_demo.gd`, `campus_2d_prototype.gd`) share `CampusDebugKeys` (static helpers, no node,
no autoload): inspection-camera setup and the common debug keys O (reference overlay), [ / ]
(opacity), N (missing-fence lines; Phase 03 scenes) and L (gate labels). Scene-specific keys (P, G, H)
stay in each script. Debug keys are physical keycodes; gameplay keys are `InputMap` actions (PD-014).

**Fence.** `FenceRow` (below) is the only fence component in use. It composes `fence_segment.tscn` and
`fence_pillar.tscn`, which draw `uit_fence_fence_v02.png` and `uit_fence_pillar_v02.png` in `game/assets/campus/fence/`
(the approved v01 design remapped onto `upl_core_v1`, audit F-13, 2026-11-10; same size and pivot).

## FenceRow component (2026-11-04)

`scenes/world/entrance/fence_row.tscn` is an opt-in `@tool` composer. Demo:
`scenes/tests/fence_row_demo.tscn` (F6; five segments, six pillars, beside the player).

**Use in the editor.** Instance `fence_row.tscn` under a Y-sorted `Node2D`, then set **Segment Count**
and **Spacing** in the Inspector; the script previews without running the game. Move the row by its
root. Ctrl+D duplicates it with independent settings; Delete removes it and every collider. Settings
rebuild the same arrangement after save and reopen.

**Geometry.** The root is the first pillar's ground anchor and the row extends right. Count N (0–128)
creates N segments and N+1 pillars (one pillar when N = 0). Spacing is the pillar-centre distance,
16–512 px in 2 px steps (odd values round to even; default 104). Pillars are fixed 16x40 canvases with
12x6 ground colliders and never overlap each other. Adjacent pieces overlap slightly at their joins to
avoid visual or collision cracks. Segments use a repeating/cropped `Sprite2D` region of width
`spacing - 8` (never a scaled sprite), so custom spacing can cut the picket pattern under a pillar:
check non-default spacing visually. Every piece is its own `StaticBody2D` (layer 2 / mask 0) with
nearest filtering and a bottom ground anchor, Y-sorted against the player.

**Rules and limits.** Generated children have no scene owner, so they are never saved as duplicates;
they rebuild after Inspector edits and on instancing. Do not hand-edit or delete them. For bespoke
layouts, place `fence_pillar.tscn` and `fence_segment.tscn` individually. Only straight horizontal
rows are supported: no corners, slopes, omitted pillars, or transform scaling/rotation.

**Files.** `scripts/world/fence_row.gd` (deferred assembly), `scripts/world/fence_segment.gd`
(native-pixel region and collision), `scenes/world/entrance/{fence_row,fence_pillar,fence_segment}.tscn`,
`tests/fence_row_test.gd` (lifecycle, geometry, physics, duplicate isolation, pack/reinstantiate,
deletion, zero segments, minimum spacing; `-- --preview` captures with the real renderer).

**Known limit.** Running the test under `--editor --script` passes but reports shutdown leaks from that
custom harness; the normal runtime run is clean. Inspector dragging and undo still need a human review.


## Stack and constraints
Godot 4.7.2 Standard / GDScript, Compatibility renderer, desktop Web target. 640x360 canvas, 16px target grid. Primary test commands documented in AGENTS.md.

## Target modules (future)
Updated 2026-11-15 for the online direction ([GDD.md](GDD.md) §3, [ONLINE_PLAN.md](ONLINE_PLAN.md) §5).
- Shell: `scenes/main/game.tscn` holds `GameplayRoot`, the HUD and a `LevelHost`; the campus and the Tòa A interior
  are levels (PD-018, step G2).
- Net: a headless Godot server over `WebSocketMultiplayerPeer` (`wss`), rooms as child nodes of one process, a client
  `NetClient` and `RemotePlayer` for other players (PD-047; steps G1–G2).
- Accounts: Google sign-in for `@gm.uit.edu.vn`, server-side SQLite for players, scores, first-quest progress, items and
  Elo; the client keeps only local settings (PD-048; step G3).
- Minigames: one module per minigame (scene, scripts, data), entered through `ModeController.MINIGAME` (PD-044);
  basketball in `game/scripts/minigames/basketball/` (PD-045, PD-046); piano in `game/scripts/minigames/piano/` (PD-051, G7).
- World: TileMapLayer outdoor layers, building scenes, region transition and POIs.
- Player: movement, animation, interaction detector; paperdoll avatar layers (step G4).
- NPC: profile data, logic/state, presentation; run locally on each client.
- Dialogue: deterministic content provider first; optional remote LLM adapter later.
- Quest: data-defined triggers and progress tracking ("Trở thành Uiter", step G5).
- Save: progress lives on the server (PD-048); the local `SaveService` flow is removed in G0b.
- UI: HUD, the five-tab Esc menu, dialogue overlay, minigame screens (Figma, step G10).

## Rules
1. Simulation state must not be stored only in visual nodes.
2. NPC schedule and quest content should be data-driven with stable IDs.
3. No direct LLM calls from exported Godot client; backend keeps secrets and rate limits.
4. Offscreen NPCs simulate symbolic state; nearby ones render and pathfind.
5. Avoid adding global autoloads until concrete cross-scene coordination exists.
6. Favor small components, explicitly typed signals, and isolated testable logic.


## Player and presentation (Day 2, current)
- `player.gd` keeps `Input.get_vector()` and `move_and_slide()`. `move_speed` is exported in pixels per second. The 13x14 collision shape and collision layers/masks remain unchanged.
- After physics movement, the typed `motion_updated(direction, actual_velocity)` signal feeds the scene-connected `player_animation.gd` component on `AnimatedSprite2D`. Animation never reads keyboard input or moves the body.
- Facing follows movement intent, defaults to down, and persists on release. Horizontal input wins equal diagonal components. Walk playback uses actual displacement, so a fully blocked player idles facing the obstacle; sliding still walks.
- `assets/player/player_frames.tres` contains all eight idle/walk animations. Idle is a single looping pose; walking cycles three distinct poses at 8 fps. The original 16x24 SVG atlas imports at native size with nearest filtering and no mipmaps. No external art dependency is required.
- `pixel_camera.gd` runs after the controller using physics priority 100. Its top-level transform follows the rounded player position and explicitly updates camera scroll. Physics positions retain full precision. Camera smoothing is disabled to keep the character and scenery on the same pixel grid.
- Configure the existing Camera2D **Zoom** property (default `Vector2(1, 1)`) and native **Limit Left/Top/Right/Bottom** properties in the player scene or a world instance. The standalone player retains unbounded limits. The campus scenes disable this camera and use an inspection camera instead (see "Campus scene" below). Use equal, positive integer zoom values for crisp art. See the [Camera2D reference](https://docs.godotengine.org/en/4.5/classes/class_camera2d.html).
- Project stretch now renders the fixed 640x360 viewport at integer window scales, with pixel transform snapping. Extra window space is letterboxed. This replaces Day 1's fractional `canvas_items` scaling to avoid uneven pixel sizes. Pixel stepping at 60 physics ticks per second is intentional; interpolated/subpixel camera easing is outside Day 2.
- No autoload, NPC, quest, world geometry, or network system was added.

## Validation limits
Headless editor validates script and resource import, and headless runtime performs a limited smoke test. Neither proves that movement and browser export function; playtest and browser smoke checks remain mandatory. The suite list and strategy are in [TESTING_STRATEGY.md](TESTING_STRATEGY.md).

`game/tests/player_day2_test.gd` exercises keyboard events, diagonal displacement, facing, wall blocking/sliding, and camera configuration on an isolated player/rectangle fixture. Its optional `--visual` mode uses the real renderer to check animation playback and screen-space player stability over fractional diagonal movement.
## History

The project grew through Day 1–3 blockouts, a Phase 01 schematic campus (`main_legacy.tscn`,
`CampusWorld`, terrain painter, prop and building shells, `uit_entrance.tscn`, `ModularFence`) and
the Phase 02/03 pixel-art pipeline. The schematic stack and the test-only `ModularFence` were removed in
the 2026-11-05 repository cleanup. They are recoverable from commit `7087b09`
(`git show 7087b09:<path>`). The research layout they were compiled from,
`data/campus/uit_layout.json`, is kept and still validated by `tools/build_uit_campus.py`, which now
only produces `docs/campus/UIT_LANDMARKS.json` and `UIT_BLUEPRINT.png`. Historical design notes and
playtests were removed in the docs consolidation and are recoverable from Git history.
