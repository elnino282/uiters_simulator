# Project status

Updated 2026-11-30 (synced `main` PR #92–#115 with Android native APK prep without Google OAuth on `feat/android-touch-ui`; prior: Character sync S1–S8, Web export check, Paperdoll v03, G12 ĐRL/progression/StudentCard/Christmas, UIT Badminton, Sân cờ & BootSplash; Android/Web touch UI conversion A00–A42). Keep this page short and current. The full status up to Chapter 1 VS7, with every test run
and the Web build notes, is archived in [archive/PROJECT_STATUS_CHAPTER1.md](archive/PROJECT_STATUS_CHAPTER1.md).

## Direction (owner, 2026-11-15)

- **The game is online only.** Chapter 1 (single-player) and the idea of chapters are dropped. Players will sign in
  with a UIT Google account, meet in rooms, chat and play minigames (piano, basketball).
- Plan, roadmap G0–G11 and the prompt for each step: [ONLINE_PLAN.md](ONLINE_PLAN.md). Design: [GDD.md](GDD.md).
  Basketball: [BASKETBALL.md](BASKETBALL.md). The old designs are in [archive/](archive/).
- Decisions ([PATTERN_DECISIONS.md](PATTERN_DECISIONS.md)): PD-044…046 accepted (minigame mode, basketball module,
  `bb_*` actions). PD-047 (network), PD-048 (account data) and PD-049 (the campus stays cached in the tree
  while an interior is active) are accepted too, and so are PD-050…058 (G7–G10, accepted at Gate 1 on 2026-11-17).
  PD-036 (Chapter 1) and PD-038…043
  (the PR #55 basketball design) are superseded. The handoff numbered the new decisions PD-038…042; the mapping is in
  ONLINE_PLAN §1.

## Where the code stands

- **Android native APK preparation without Google OAuth (2026-11-27, synced with `main` 2026-11-30, branch `feat/android-touch-ui`):** added `MobilePlatform` (`scripts/ui/touch/mobile_platform.gd`, static helper without autoload per `PD-009`) for `NOTIFICATION_WM_GO_BACK_REQUEST` routing across `BootSplash` (skip intro), `TitleScreen` (quit), and `GameShell` (dismisses `TouchComposeBar` → exits onboarding screens → leaves NPC dialogue intact → dispatches `&"pause"`), `CampusTouchHud.apply_safe_area()` inset adjustment, Android UI adaptation (`SettingsPage` hides `FullscreenRow` on Android; `LoginScreen` shows `ANDROID_OAUTH_PENDING` + `%Offline` fallback inside the `StudentCard` layout when `--dev-login` is off and OAuth plugin is absent), `project.godot` landscape lock / `keep_screen_on.mobile` / `import_etc2_astc` / `android_hosted` URL override, and `[preset.4]` `"Android"` export preset in `game/export_presets.cfg` (synced with `badminton/*.json` and `BE_VIETNAM_PRO_OFL.txt`). Automated suites: `game/tests/android_platform_test.gd` (in `game/tests/suites.txt`) and `tests/test_android_export.py`. Still pending: native Android Google Sign-In plugin, `UIT Badminton` touch HUD, and Play/version checks.
- **Character sync, phase 3: the S1–S8 screens (2026-11-29, branch `feat/character-sync-ui`, not committed):** the
  screens around the minigames now show the player's look (Figma section 218:4224). S1 character creator and S2
  wardrobe: Đi học / Thể thao shows the side-view athlete at x1 (`AthleteFigure`); S3 versus lobby: a 36×40 head per
  seat (`AthleteFace`, the lobby state now carries each seat's `look`), a dotted outline for a free seat; S4 versus
  result (basketball, football, badminton): heading and score on one row with both heads, a star on the winner; S5
  badminton HUD: an 18×20 head on each side of the score; S6 classroom podium: each top-3 paperdoll at x2 on its step
  (board rows carry `look` and `look_seed`), first place with a hand up; S7 shootout: a 20 px player chip on the HUD,
  a portrait on the result; S8 piano: a portrait and name row in the info panel, a portrait on the result. New suite
  `character_sync_ui_test` (117 checks); `football_menus_test` follows the heading into the score row;
  `classroom_events_test` checks the podium rows' looks; `shootout_test` and `piano_test` check that the shell gives
  the look and name. All 118 Godot checks of `suites.txt` pass on macOS with Godot 4.7.2 (192 s, the Web export check
  included); Python checks pass. Captures of every screen were checked by eye. Not run: a phone, two real clients
  online, a manual playtest. Not done: the Figma S3 empty-seat
  wording ("Ghế trống · Máy chơi nếu không ai vào") was not adopted (the existing copy stays); first place raises one
  hand (the paperdoll's raise pose), not the item-overhead pose, because that pose needs an item icon.

- **CI: Web export check (2026-11-29, branch `ci/web-export-check`, not committed):** `validate.yml` now exports the
  "Web Hosted" pack (no templates needed; the pack is byte-identical to the deployed one) and
  `tests/export_overrides_check.gd` instances all 152 shipped scenes from the source and from the pack and compares
  the 66,002 properties they set. It fails on the pre-#108 result scenes (the two `stat_keys`) and passes on `main`.
  Two accepted differences: the export also drops `enabled = false` on the Player camera in Tòa A and the classroom,
  harmless because `LevelHost` makes the room's fixed camera current.
- **Fix: result tables of football and badminton on the Web (2026-11-29, merged in PR #108):** after PR #107 went live the football table was shifted (0/7 under "Phản lưới", "Blocks" in the last
  row). Cause, reproduced with the deployed `index.pck` and with `--export-pack "Web Hosted"`: the Godot 4.7.2 export
  dropped the inherited result scenes' `stat_keys` override (a PackedStringArray of 7 entries like the default, or
  holding ""), so football and badminton read basketball's keys and showed zeros. That, not the own goals alone, was
  the live 0/13: it read `makes` (always 0) over `shots`. `VersusResult.stat_keys`/`stat_rows` are now `Array[String]`
  with constant defaults and the score key is `"score"`, not `""`; the exported pack then shows all three tables right.
  `football_menus_test` checks that the result scenes hold no PackedStringArray override. Not run in CI: an export.
- **Fix: "Phản lưới" row in the football result (2026-11-29, merged in PR #107):** found on the live site, where the
  computer won 12-0 with "Sút trúng / sút" 0/13. Most of those goals were own goals (the computer's kick off target,
  then off the player and into the player's net), and the table had no row for them. `FootballVersusScreen` now counts `own_goals` for the side that put the ball in its own net, and the football
  result shows them as "Phản lưới" under "Bàn thắng" (`VersusResult.stat_rows` lets an inherited result add a row).
  Checked in `football_versus_test` and `football_menus_test`. Also: the owner approved `char_paperdoll_v03` (with the
  lighter face) and `ui_wardrobe_icons_v03` on 2026-11-29.
- **Fix: white head in basketball versus (2026-11-28, branch `fix/versus-headgear-white`, merged in PR #106):** found on the
  live site. `AthleteView` loaded the hat and glasses textures inside `_draw` (`VersusArt.draw_headgear`) and dropped
  them on return, so they were freed before the frame rendered and drew as a white 40×36 box over the head. The view
  now holds `VersusArt.headgear_entries(look)` from `setup()`; `side_view_test` checks it.
- **Wardrobe redesign "Sân khấu nhân vật" (2026-11-28, branch `dev`, not committed):** the Tủ đồ page rebuilt for
  readability: `WardrobeStage` (room, platform, doll ×4 that turns by itself, hop and sparkles when something is worn),
  ten worn icon slots on the stage's sides instead of the "Đang mặc" text column, icon category tabs, a ×2 icon grid
  (50 px cells, conditions in tooltips and the details instead of 6 px text), details with source, description and a
  "Đang mặc" chip; no text under 8 px on the page. Six code-drawn icons `ui_wardrobe_icons_v03` (owner approved 2026-11-29): the
  tee, shirt, hoodie, raincoat and bachelor's gown get their own silhouettes, and a palette for the Màu tab. Not
  changed: the Thẻ SV page, the bag screen (still not wired), the character creator.
- **Lighter paperdoll face (2026-11-28, `dev`, not committed):** the v03 face no longer uses the diagonal `shade4`
  light (its two darkest skin tones covered the lower half of the face): the lightest tone, the next one on the side
  away from the light and along the jaw, the shade tone only at the chin's corners. `make_paperdoll_v03.py` rebuilt
  only `char_paperdoll_v03_body.png` and the six hair icons cut from the head.
- **Character & Item Overhaul v03 (2026-11-28, branch `dev`, PD-078/079/080):** upgraded `Paperdoll` to `char_paperdoll_v03` (`24×32` padded semi-chibi cells in `12×4 = 288×128` sheets: expressive vertical eyes with lid highlight & `blink`, outer-only `#222034` outline, flat side lanyard, 6-frame arm-swinging walk at `120 px/s`, 4-dir `sit`, `raise_hand`, `item_overhead` celebration on receiving items, direction-aware `LAYER_Z`, and high-clarity `glasses_square` / `glasses_round` slot). Unlocked changing `hair_style`, `hair_colour` and `glasses` in `WardrobeScreen`; unified `game.tscn` and `server_main.tscn` on `data/items/item_catalog.tres` (`ItemCatalog`) with dedicated `24×24` 3/4 icons (`ui_g12_wardrobe_icons_v02`) on all 26 items; upgraded `npc_gate_guard` (fixing the 16×24 height mismatch), `npc_guide_an` and `npc_lecturer_bien` with role outfits and `48×48` bust-up portraits (`npc_portraits_v01`) wired into `DialogueBox`; replaced Classroom block hands with real `raise_hand` poses and bridged `glasses` + hats onto the `head` anchor of `64×96` athletes across Basketball Versus, Badminton and Head Football. Old `v02` sheets kept on disk for rollback safety.
- **G12 ĐRL, school years, student card, wardrobe, Christmas (2026-11-28, branch `claude/drl-progression-plan-b5c80a`,
  not committed):** built from [PROGRESSION.md](PROGRESSION.md) with PD-075/076/077 (accepted with the plan); details
  in ARCHITECTURE.md "G12". G12a: the ĐRL ledger (schema 5) fed by minigame rounds, online matches, lessons, the daily
  challenges, the first quest and places, the gate check-in, Thủ khoa and the return bonus, with the day caps and the
  friend bonus; "+N ĐRL" notices. G12b: the milestone road as data, items and titles granted by the server, the year
  badge before every name, the reward box (Figma 28) and graduation told to every room (Figma 29). G12e: seasonal
  events as data, Christmas 15–31/12/2026 (event challenge, Santa hat, Ném bóng ×1.5, trees at Sân cờ and in the Tòa A
  lobby), `--event-now`. G12c: the shared StudentCard (login, Thẻ SV page, mini card), MSSV from the email and Khoá,
  the weekly check-in, the mini card on hover or tap (Figma 27). G12d: the wardrobe rebuilt on Figma 26 with the
  Mũ/Áo/Quần/Balo/Cầm tay/Thẻ/Danh hiệu slots. Art (code-drawn, status `review`): the UIT backpack (navy, red or yellow
  trim) and UIT helmet from UIT's promo images, seven milestone tops, three hats, three held items, the intern card,
  wardrobe icons, year badges, Christmas props. Figma 27–29 drawn by Claude, waiting for the owner. Not deployed
  (schema 5 migrates on the server's first start; the deploy backs up first).
- **Production polish (2026-11-28, branch `feat/production-polish`, not committed):** after the owner's playtest of
  the live build. Bugs: the badminton score strip was thrown to the top-left corner in exported builds (hand-written
  HUD nodes without `layout_mode`, see BADMINTON.md); a move key whose release an IME swallowed while the chat field
  had the keys (Vietnamese Telex) walked the player when the chat closed (`Player.release_move_keys`, also on window
  focus loss); Google's name was shown given name first (`LoginRules.name_from_claims` puts the family name first,
  and an account still carrying the old default is renamed at its next login). Screens: the splash slogan is upper
  case in the pixel display font; the loading page has no "student project" line and the tab is titled UITERS; the
  title has no Toàn màn hình button; the login is a UIT student card in the UIT blue over the Sân cờ key art, with the mascot Đậu Đậu as its photo
  (`ui_portrait_dau_dau_v01`, generated, status `review`); the
  room HUD is thin lines that fold (`HudChip`, UI_STYLE 28/11/2026); the building cutout is a small dithered pixel
  window (PD-073 amended). **Not checked:** a real Telex keyboard, a real Google sign-in, a phone. The Figma frames
  56:42, 57:76, 57:115, 57:145 and 57:184 no longer match the code.
- **Sân cờ flagpoles v02 (2026-11-27, PR 99 `fix/playtest-fixes`):** the five identical red-flag poles are replaced
  by `san_co_flagpole.tscn` (`SanCoFlagpole`): slender code-drawn steel poles with a gold finial, the centre one
  taller, and waving 6-frame flags (national flag in the centre, white UIT and emblem flags beside it, outer poles
  bare) after the owner's photos. The poles now stand behind the UIT sculpture instead of on the letters' edges. New
  flag-cloth palette `upl_flag_v1` (STYLE_GUIDE). Checked in `tests/landscape_test.gd`; art review pending.
  The UIT letters are redrawn too (`uit_sanco_letters_v02`, one sprite instead of ~1,100 per-pixel polygons):
  steel-framed letters with teal glass fins (new palette `upl_glass_v1`), taller and on posts, and the front is laid
  out like the photos (sign over the letters' posts, hedge, six bowl planters, palms between the poles). The hedge is one
  seamless sprite (`uit_sanco_hedge_v02`) instead of five 32 px segments. The welcome sign is one sprite too
  (`uit_sanco_welcome_sign_v02`, gold palette `upl_gold_v1`) instead of ~760 polygons; both lines are now at least 5 px tall.
- **Android / Mobile-Web Touch UI conversion (2026-11-25, branch `feat/android-touch-ui`):** converted Figma section
  `"Android – cảm ứng (A00–A42)"` onto the Web/desktop build with desktop parity intact (`TouchSettings.is_enabled()`):
  Web portrait overlay (`#uiters-rotate`, `"Xoay ngang điện thoại"`) + `html/experimental_virtual_keyboard=true`; shared
  `TouchUi` sizing helpers and floating top `TouchComposeBar` (Character/Room/Friends fields); enlarged 44 px actions across
  Title/Login/Connection, `CampusTouchHud`, tappable `QuestHud` chip, 40 px dialogue choices, tap-scrim/44 px close
  `SignView`, keyboard-safe upper `ChatPanel` with `Gửi`, `"Đóng"` menu chrome + Settings `TouchGuide`; `44×44` pause and
  resume/back adaptation across Shootout, Basketball Versus (`Android` mini diagram tab + card tap), Head Football, and
  Piano (Menu double-tap row + `Đóng`, Piano screen `Đô..Si` 7-key pad, `CHẠM` calibration); and Classroom touch controls
  (bottom-left `Rời lớp`, 290×42 answers, 64×64 `Giơ tay`, prefix-free `Đúng`/`Sai` & `Có!`). **Deferred/skipped by rules:**
  `A01` splash image and `A03` flag yard backdrop (missing art assets, not generated per `AGENTS.md`); `A41` Round 3
  already dropped on 2026-11-24. Verified in `tests/touch_ui_conversion_test.gd` and `tests/test_web_shell.py`.
- **Fonts, building occlusion, white splash (2026-11-25, branch `feat/font-occlusion-integration`, not merged;
  PD-072, PD-073):** the owner's branch `fix_font_building_opacity` is merged in (no conflict): `canvas_items`
  stretch with Be Vietnam Pro for body and UI text, and buildings that open a cutout over the player with a
  silhouette. On top of it: the game's icon is the school's emblem alone on white, and the loading page and the
  boot splash are white with the prompt and the slogan in the new font. Not checked by eye: the campus with the
  cutout, and windows under 1280x720 (fractional scale) with the new stretch mode.

- **Logo loading screen (2026-11-25, branch `feat/logo-loading`, not merged; PD-071 amended, details in
  ARCHITECTURE.md "Boot splash and loading screen"):** the Web page now loads on a light screen with the UIT logo
  resolving from blocks with the progress, and the splash continues it with "Nhấn để bắt đầu" under the logo; the
  photo loading screen and its pixel transition are gone. The slogan voice plays on every start (the shorter intro
  for returning players is removed: the owner took its silence for a fault). The music starts again when it ends.
  Measured in a browser with a Web Audio hook: the voice (2.93 s) and then the music are started on a running
  context. **Waiting on the owner:** a listen on the Web.

- **Boot splash (2026-11-25, branch `feat/boot-splash`, not merged; PD-071, details in ARCHITECTURE.md "Boot
  splash"):** the game opens on a splash: on the Web "Nhấn để bắt đầu", then the UIT logo in pixel blocks, a voice
  reading "Chọn UIT, chọn để dẫn đầu" with the words in time, the song "Khát Vọng 20" coming in, and the unchanged
  title with the music looping. A device that saw it gets a short version; a press, Enter or Esc skips.
  The music is the song's first 48 s (owner's choice). **Waiting on the owner:** approval of the pixel logo
  (status `review`; the word UIT under the mark was redrawn by hand after the owner's review), and a listen: nobody has heard the voice, the music or their levels in the game.

- **Opening Experience, step 1 (2026-11-25, branch `feat/opening-title-art`, not merged; details in ARCHITECTURE.md
  "Title screen"):** the Web page shows a loading screen with the owner's photo of the Sân cờ, the progress and a
  "student project" line; when the engine has started the photo breaks into pixels and settles on the title screen,
  whose backdrop is new key art of the same place (`ui_title_flag_yard_v01`, approved by the owner). The title's
  buttons are one row at the bottom and its UITERS plaque is gone (owner, 2026-11-25). Not done: title music and a sound
  toggle, "reduce motion" in Cài đặt, automatic Google sign-in for returning players (needs a decision), a measured
  Web baseline. Open in [CAMPUS_REFERENCE.md](CAMPUS_REFERENCE.md): whether the planters and the inlaid plaza exist
  together.

- **Classroom C6 (2026-11-24, branch `feat/classroom-c6` on top of C4, not merged; details in ARCHITECTURE.md
  "Lớp học C6"):** the made-up lecturer Thầy Biến stands in the room and says a line at the lesson's moments; a lesson
  may have one golden question (tripled, -500 when wrong) and one surprise roll call (Space within 3 s or -200); the
  top three stand on a podium before the result. The lecturer's lines are a draft for the owner to edit. Left of the
  classroom roadmap: C8 (projector clips) and C9 (the full question bank); C5 was dropped.
- **Classroom C4 (2026-11-24, branch `feat/classroom-c4` on top of C7, not merged; details in ARCHITECTURE.md
  "Lớp học C4"):** a lesson plays both rounds, ten questions. Round 2: hands go up with Space, the first two get a
  turn, the others guess Đúng or Sai, a wrong first answer passes the turn. Next: C6 (lecturer, golden question, roll
  call, podium).
- **Classroom C7 (2026-11-24, branch `feat/classroom-c7`, not merged; details in ARCHITECTURE.md "Lớp học C7"):**
  the owner dropped round 3 (C5): a lesson is two rounds of five questions. The server saves each real player's
  lesson, the week's leaderboard of a subject adds up while all time keeps the best lesson, the lobby shows the grade
  book (Sổ điểm, 5 passed lessons pass a subject), last week's first place wears "Thủ khoa <môn>" on its name tag,
  and the classroom has two daily challenges. Next: C4 (round 2), then C6.
- **Audit Sprint 4 (2026-11-24, merged in PR #88; details in ARCHITECTURE.md):** daily
  challenges (PD-070: three a day from the saved rounds, shown on the quest card once the first quest is done, the
  title "Chăm chỉ" over the name tag for a finished day); matches against the computer are saved on the server
  (`versus_npc`, `football_npc`) and `tools/playtest_report.py` turns the database into a balance table
  ([PLAYTEST.md](PLAYTEST.md)); one throw hint, football's shots on target fixed, Google's button rendered into a fresh
  slot. **Waiting on the owner:** the playtest with five players; the computer's levels are unchanged until then.
- **Audit Sprint 3 (2026-11-24, branch `feat/audit-sprint3`, not merged; details in ARCHITECTURE.md):** the title
  screen shows **UITERS** on a plaque over a render of gate A, with motion (pan, drop-in, typed subtitle, letter glint,
  closing shutter); the login screen drops its block scenery; the classroom lobby has **Vào học ngay** (alone:
  question 1 comes 1.3 s after sitting down, was 60 s), opaque answer tiles, "Hiệp 1" chips and 66 questions (ten a
  subject); An and Huy are 16x32 paperdolls; the Tòa A lobby and the CLC classroom have code-drawn surface art (floor,
  walls, carpet and doorway; in the classroom also windows, door glass, curtains and air conditioners; status
  `review`). Not done: a 16x32 guard; art for the classroom's desks and whiteboard.
- **Audit Sprint 2 (2026-11-24, branch `feat/audit-sprint2`, not merged; details in ARCHITECTURE.md):** the campus
  map reads its layout once and draws it as one mesh (map open 24 ms → 1.4 ms a frame, no hitch coming out of an
  interior); a window smaller than 1280x720 scales by a fraction instead of dropping to 1x (PD-069: 1366x650 shows the
  game at 85 % of the window, was 26 %), and the title screen has Toàn màn hình. Measured and not done: removing the
  4,349 hidden campus nodes (2 ms faster to load, 12 MB less memory). Not done: 1440x900 and 1536x864 windows still
  show 2x (69–71 % of the window) by the owner's choice of whole numbers from 2x up; no Web export was built or
  measured on a 768p laptop.
- **Audit Sprint 1 (2026-11-24, branch `feat/audit-sprint1`, not merged; details in ARCHITECTURE.md):** an
  unreachable server or a lost connection opens the connection screen (Thử lại, or Xem thử trường with "Ngoại tuyến" in
  the room's place); the map marks the play spots and, after the first quest completes, the "!" and the edge arrow lead
  to the ones not seen yet (no second quest: GDD §2 #1); the HUD shows one big panel in the top-left corner at a time,
  hides the empty emote bar and keeps the [E] prompt off the panels (30.6 % → 21–22 % of the screen in a room); the UI
  has synthesised sounds and Ném bóng plays the court's sounds. Not done from that sprint's goals: the HUD is not under
  15 % (the chat box needs the new layout, which was left for an A/B), there is no music or ambience on the campus, the
  quest card can still cover the objective for its 4 s when the objective is in the top-left of the view, and nobody
  has played it by hand.
- **Audit Sprint 0 (2026-11-24, branch `fix/audit-sprint0`, not merged):** five fixes from the quality audit of
  2026-11-24. The inspection zoom and the campus debug keys act only while exploring and only in debug builds (PD-033
  amendment); a toast shows under the clock, not behind it; the campus map draws each name once; the quest card goes
  away when the loaded progress has no quest left, and its period follows the clock; Bình no longer explains the removed
  photo keys. Still open from that audit: the connection-failure screen, what to do after the first quest, map drawing
  cost and integer scaling in the browser (both done in Sprint 2), HUD size, sound, and
  the classroom's lobby and answer tiles. "Fur Elise" stays until the font gets "ü"; "Canteen" stays (owner, 2026-11-10).
- **Classroom C1 (2026-11-23, PD-067):** E in the west opening of the Tòa C lobby goes into the CLC classroom, a shared
  greybox interior (16x22 tiles, 36 seats, screen and whiteboard, front and back doors back to the campus). The chairs are code-drawn pixel art after the owner's photo
  (`prop_class_chair_{back,front}_v01`, approved by the owner 2026-11-23); the desks are still greybox. No quiz in the room yet
  (C3–C9, [CLASSROOM.md](CLASSROOM.md) §14).
- **Classroom C2 (2026-11-23, PD-067):** the quiz core without nodes in `scripts/minigames/classroom/core/`: scoring by
  the approved table (`ClassRules`, `ClassParams`), the weekday subjects in Vietnam time (`ClassSchedule`), the question
  files and lesson draws (`QuestionBank`, format 1, checked by `tools/check_questions.py`) and the NPC classmates
  (`ClassBot`). 30 sample questions; the 6 about UIT wait for the owner's check (C9).
- **Classroom C3 (2026-11-23, PD-067):** E on a seat of the classroom sits the player there (online only). The server's
  `ClassSession` runs a lesson per room: a 60 s lobby from the first sitter, NPC classmates drawn on the seats up to 12,
  then round 1 (five questions, keys 1–4) with the reveal, the board and the result, and a new lobby. Members see each
  other seated. Round 2, Thầy Biến and recording scores come in C4, C6 and C7 (round 3, C5, was dropped on 2026-11-24).
- **UIT Head Football (2026-11-19, PD-066 Proposed):** on the campus, E at the football pitch (between Tòa C and the
  Tòa D plaza) opens a 1v1 against the computer at Dễ / Vừa / Khó (60 s, 3-2-1 kick-off, one Super each, draws allowed).
  The ball flies at 0.75 of the players' clock with air drag, grass grip, a cap on header speed and a ball that rolls off
  a crown; kicks volley, lob and chip over a standing rival. Since 2026-11-20 its screens are the basketball versus frame
  (inherited scenes, shared `VersusHudBase`): Kiểu đấu, Độ khó, Cách chơi, the wood HUD, the pause, a result with
  statistics and draws, Học chơi (2 chapters, 8 lessons) and the basketball music and crowd. The standalone A/B/C prototype and its Web preset stay for
  the six-pair playtest. [How to play and test](HEAD_FOOTBALL_PLAYTEST.md).
- **UIT Badminton on the campus (2026-11-27, PD-074 parts a and b Accepted):** two badminton court areas on the
  west side (the owner named them; three display-only courts painted in each; not surveyed) with a `MinigameEntry`
  each. E opens the shared versus menus with badminton copy, then a match and the shared result; online the round is
  saved as `badminton_npc` (`BadmintonScoreGame`). New rules the same day: stamina (a bar under each athlete), a
  slide on Shift (`bd_dash`) as the only save for a low shuttle out of reach (the automatic lunge is gone), and a
  cost for swinging through the air, so blind pressing loses (measured: 50 points to 86 against the easy level,
  where swinging once in time scores 85 to 28). New draft assets: the `slide` poses and nine synthesised badminton
  sounds. Nobody has played the new rules by hand yet. History of the earlier rounds follows.
- **UIT Badminton, playtest build (2026-11-25):** a standalone scene
  (`scenes/minigames/badminton/prototype.tscn`, feature tag `badminton_playtest`), still there beside the campus
  flow. A 1v1 against the computer at Dễ / Vừa / Khó or a practice mode; first to 7, win by 2, cap 10, with
  lines. One swing key: the shot follows from where the shuttle is around the chest (clear, drive, jump smash, lift,
  lunge save), holding toward the net makes it a drop, and the contact is graded (Perfect, Good, Early, Late). Stars
  and the longest rally are kept on the device. Round of 2026-11-26 (owner's request): the net is a real one (mesh
  below the tape, open under it: a shuttle under the net is a fault), the server stands still and a serve must reach
  the far service line; draft art replaces the placeholders (`bd_side_v01`: court, net in two layers, racket and
  shuttle in 16 directions; `char_athlete_bd_v01`: 38 badminton poses on the v02 rig), manifests at `review`, not
  hand-polished and not yet reviewed by the owner. Still the basketball sounds. Balance is measured between computer
  players only; nobody has played it by hand yet. [Design, numbers and the playtest sheet](BADMINTON.md).

- **Playable today:** title screen (Bắt đầu, Thoát) → outside gate A → show the admission letter to the guard, which
  unlocks the M map → the "!" leads to the Tòa A door → E goes into a greybox lobby where An takes the letter and
  gives the student card (the lanyard shows at once) and Huy gives the UIT polo (worn at once) and unlocks the freshman
  cap → "Trở thành Uiter" is complete → E on the door goes back out → walk the full outdoor pixel-art campus with
  dialogue, NPCs, the quest HUD, guidance markers and the Esc menu. Online, the server keeps the quest step and
  items per account.
- **Menu and friends (G10):** Esc opens one menu with five tabs (Thẻ SV & Tủ đồ, Bản đồ, Bạn bè, Sổ tay, Cài đặt); M opens
  the map tab, I the first tab; nothing pauses the game. The top-right HUD shows Việt Nam's date, time, period and the
  share of the campus explored (9 places, kept on the server). Bạn bè: ask a player of the room by name, accept,
  decline, take back, remove; 50 friends, 10 waiting requests each way; each friend shows online/offline and its room;
  a friend in the room can be invited to play, and comes first in the versus lobby's list
  ([NETWORK_DEV.md](NETWORK_DEV.md) §6).
- **Chapter 1 code removed (G0b):** card desk, quest steps 1–6, `ChapterWiring`, `StuckWiring`, `SaveService` and
  "Tiếp tục" are gone. Photo mode, the album, the Sổ tay and the bag are out of the flow with their files kept. There
  is no local save: leaving for the title screen starts fresh. Details: [ARCHITECTURE.md](ARCHITECTURE.md), "Chapter 1
  removed".
- **Characters (G4):** the player, the other players and the students Bình and Chi are a 16x32 layered paperdoll
  (Asian student look; 3 skin tones, 6 hair styles × 6 colours, tee/shirt/hoodie, jeans/kaki; the UIT polo and the
  lanyard come from the first quest). A new account creates its character after login; the look is stored on the
  server and everyone sees it, including the lanyard and polo received mid-session.
- **First quest (G5a):** levels and doors (`LevelHost.enter`, `LevelExit`), the Tòa A interior, the three-step quest,
  and `ServerProgress` with `players.progress_json` (schema 2).
- **Ném bóng (G6a):** E at one of the two courts behind Tòa C opens "Sân bóng rổ" with Arcade (60 seconds, the clock
  starts on the first throw) and Luyện tập (no clock, arrows or ←/→ change the spot). First person like Basketball
  FRVR: the ball at the bottom centre, the court drawn in code after the owner's photos (building, trees, hedge, the
  concrete walk, the lattice hoop stand), the camera sliding (never turning) to the next spot after every shot. Press anywhere, swipe towards the hoop
  and release (power ring, a few predicted dots); a right click or Esc cancels. Minimal HUD (score, clock, pause
  button); each shot shows its grade (Hoàn hảo +2, Bóng sạch +1, Đập bảng, Chạm vành), "+N", "xN", net and rim
  motion. The game's own pause keeps the campus running; the result is one card with "Kỷ lục mới!" and the Băng đô
  progress. No sound yet. Đối kháng shows "Sắp có".
- **Sports area on the map (2026-11-18):** the two courts behind Tòa C show a concrete surface, painted lines and a
  hoop stand at each end, and a scaled football pitch lies on the lawn between the main road, the spur road and Tòa D (display only; game choice, see
  [CAMPUS_REFERENCE.md](CAMPUS_REFERENCE.md)). `sports_ground_test` checks their place.
- **Scores (G6b):** online, an Arcade round is opened on the server at the court and its summary checked and saved
  (points); the menu shows the record, the week's leader and "Đang xem", the result the leaderboard (Tuần này / Mọi
  lúc). 20 makes in one round unlock the headband (code-drawn, red-orange with a white stripe), with a notice. Offline
  nothing is saved.
- **Wardrobe (G5b):** I opens "Thẻ SV & Tủ đồ" (Figma 85:110): change the top (the UIT polo once owned) and bottom, put
  the freshman cap on or off; the server allows only owned items and the room sees the new look. The cap is code-drawn
  in `make_paperdoll.py`. Since G10 it is the first tab of the Esc menu.
- **Network (G1–G3):** a headless Godot server and WebSocket clients. After Bắt đầu the login screen signs in with a
  Google `@gm.uit.edu.vn` account on the Web build (a name on a `--dev-login` server for desktop); accounts are stored
  on the server in SQLite. Then the room screen asks for a display name and a room (the shared room UIT, a private room by its 6-character code, or a new one); players see the
  others of their room walk on the campus with their names above their heads, and chat (T or Enter; messages in the
  bottom-left box and in bubbles, room only, 120 characters, one a second, basic word filter)
  ([NETWORK_DEV.md](NETWORK_DEV.md)). No emotes or minigames yet.
- **Shell (G2a, PD-018):** Bắt đầu opens `game.tscn`, which keeps `Gameplay`, `Net` and the gameplay HUD and loads the
  campus level under `LevelHost`; systems reach the level through its `LevelFacade`.
- Architecture of what exists: [ARCHITECTURE.md](ARCHITECTURE.md).

## Roadmap

| Step | Content | Status |
|---|---|---|
| G0 | Online docs in the repo, Chapter 1 docs archived, decisions recorded, basketball court IDs | Done 2026-11-15 (PR #57) |
| G0b | Remove the Chapter 1 code, keep the tests green | Done 2026-11-15 (PR #58) |
| G1 | Network spike: headless server, two clients see each other | Done 2026-11-16 (PR #59) |
| G2a | Shell `game.tscn` with `LevelHost` and `LevelFacade` (PD-018) | Done 2026-11-16 (PR #60) |
| G2b | Rooms (UIT + 6-character code, 20 max) and the room screen (Figma 15:548) | Done 2026-11-16 (PR #61) |
| G2f | Font sync: Uiters Pixel replaces VT323 everywhere (theme, sizes 16/32, layouts and text-measuring tests, UI_STYLE) | Done 2026-11-16 (PR #62) |
| G2c | Names above heads, chat, bubbles, HUD parts (Figma 57:76) | Done 2026-11-16 (PR #63) |
| G3 | Google sign-in (UIT accounts), server token check, SQLite `players`, login screen (Figma 56:42) | Done 2026-11-16 (PR #64) |
| G4 | Character creation (16x32 paperdoll, Figma 56:85), lanyard layer, appearance sync; wardrobe moved to G5 | Done 2026-11-16 (PR #65) |
| G5a | First quest: Tòa A interior (greybox), doors and level cache (PD-049), card + lanyard, UIT polo, cap unlock, progress on the server | Done 2026-11-16 (PR #66) |
| G5b | Wardrobe "Thẻ SV & Tủ đồ" (Figma 85:110, key I), freshman cap art in `make_paperdoll.py` | Done 2026-11-16 (PR #67) |
| G6a | MINIGAME mode, ball core (`BallSim`, `ShotSolver`, `ShootoutRules`), Ném bóng playable on the machine at the 2 courts behind Tòa C, first-person view after the court photo, minimal arcade HUD, Luyện tập, own pause, shot feedback (Figma 61:49, 17:38, 07b, 59:146) | Done 2026-11-16 (PR #68) |
| G6b | Scores on the server (schema 3, `ServerScores`), records, leaderboard (Tuần này / Mọi lúc), "Đang xem", headband unlock at 20 makes (art by script) | Done 2026-11-16 (PR #69) |
| G7 | Piano in Tòa A (7 lanes, 3 songs from Mutopia MIDI, 3 difficulties, synthesised samples, audio-steered clock, calibration, scores and leaderboard per song, relay to listeners), shared Tòa A interior (PD-050), `ScoreGame` registry (PD-056), piano corner art and headphones by script ([PIANO.md](PIANO.md)) | Done, merged (PR #70) |
| G8 | Versus offline: `MatchSim` (deterministic, 60 Hz), rules, `Intent`, AI with three levels, 1v1 and 2v2 against the computer, match screen and five menu screens (Figma 61:150, 61:292, 62:200, 63:75, 64:81, 64:161), athlete and court art by script ([BASKETBALL.md](BASKETBALL.md) §4.7) | Done, merged (PR #71) |
| G9 | Versus online: server-run `MatchSim`, lobby (Figma 62:58), prediction and 100 ms interpolation, lag compensation ≤150 ms, drop-out and return in 30 s, spectators, 6-minute clock, room chat in the match, Elo and schema 4 ([BASKETBALL.md](BASKETBALL.md) §4.8) | Done, merged (PR #72) |
| G10 | Esc menu with five tabs replacing the pause flow (PD-057: wardrobe, map under the bar, Bạn bè, Sổ tay, Cài đặt), real-time clock HUD, exploration share on the server, `GameplayRoot` back to 150 lines (`LevelLinks`); friends (PD-058: `FriendRules`, `ServerFriends`, `NetFriends`, the Bạn bè tab after Figma 100:140, friends first in the versus lobby) | Done, merged (PR #73) |
| G8R | Đối kháng làm lại nhìn ngang 1v1 (PD-059): trận 60 giây + hiệp phụ, năng lượng và Siêu ném, art v02 (sân, Athlete 64×96 mặc look người chơi), màn đấu và HUD theo Figma 16 v2, cảm giác chỉ ở phần nhìn, menu theo Figma v2 ([BASKETBALL.md](BASKETBALL.md) mục R) | Done, merged (PR #74) |
| G8S | Đối kháng thêm âm thanh, kiểu cầu thủ, Đang nóng, vật phẩm (PD-060, [BASKETBALL.md](BASKETBALL.md) mục S). **S1** (âm thanh tự tổng hợp, `VersusAudio`, event va chạm của bóng, chuông vùng xanh, HOÀN HẢO!, SÁT GIỜ!, slow-motion offline) | S1 done, merged (PR #75); S2–S4 not started |
| G8T | Đối kháng chơi theo cơ chế thể loại (PD-061, [BASKETBALL.md](BASKETBALL.md) mục T): J là phím Hành động theo ngữ cảnh, ném theo độ cao lúc thả (bỏ thanh lực), úp rổ bằng nhảy + J, chặn suốt cú nhảy và chặn ghi điểm, cướp gây choáng, giả ném và thế thủ bằng S/↓, chạm đúp để lướt, tung bóng mở màn, giao bóng ở cuối sân, AI viết lại | Done, merged (PR #75) |
| G8T-2 | Chỉnh sau chơi thử (PD-062, [BASKETBALL.md](BASKETBALL.md) T.9): ném bằng thanh lực (vùng xanh hẹp theo khoảng cách), nhảy không tự ném, cướp lấy được bóng, bóng sau khi chặn rơi về phía người chặn, bóng to gấp 1,5, bộ đệm phím | Done, merged (PR #75) |
| G8T-3 | Ném trên không bằng thanh lực theo cú nhảy, stamina cho lướt kèm vạch dưới thẻ tên (PD-063, [BASKETBALL.md](BASKETBALL.md) T.10) | Done, merged (PR #75) |
| G8T-4 | Hệ khắc chế: chặn úp rổ, cướp trên không, cướp hụt bị hớ, lướt đâm vào thế thủ, bắt bài giả ném, siêu úp và siêu ném trên không (PD-064, [BASKETBALL.md](BASKETBALL.md) T.11) | Done, merged (PR #75) |
| G8T-5 | Học chơi: 3 chương, 12 bài tương tác, mỗi bài máy làm mẫu trên chính trận đấu rồi người chơi làm theo; thẻ Học chơi, hỏi một lần ở lần đầu, chương đã xong lưu trên máy (PD-065, [BASKETBALL.md](BASKETBALL.md) T.12) | Done, merged (PR #75) |
| HF | UIT Head Football: prototype A/B/C, vô-lê và hất bóng, bóng chậm 25% và vật lí đầy đủ, AI ba mức, vào từ sân bóng đá campus; UI theo khung đối kháng bóng rổ, thống kê, Học chơi, nhạc nền; vòng 7: sút là chính, chuyển động mượt, khung thành pixel (PD-066, [HEAD_FOOTBALL_PLAYTEST.md](HEAD_FOOTBALL_PLAYTEST.md)) | Done, merged (PR #78); PD-066 still Proposed, waiting for the six-pair playtest |
| BD | UIT Badminton: lõi 60 Hz một nút đánh (cú đánh theo vị trí cầu, bỏ nhỏ, xếp loại Perfect / Tốt / Sớm / Muộn, biên sân, chạm 7 cách 2 trần 10), máy ba mức, scene chơi thử có feel, sao và kỷ lục lưu trên máy (PD-074, [BADMINTON.md](BADMINTON.md)) | Bản thử xong, chưa commit; chờ chủ dự án chơi thử. Chưa làm: campus, khung menu đối kháng, lưu server, cảm ứng, art (PD-074 phần b) |
| C1–C9 | Lớp học ở phòng CLC Tòa C: phòng dùng chung, phiên quiz do server chạy (2 hiệp từ 24/11: chủ dự án bỏ hiệp 3, C5), NPC bạn học, điểm và sổ điểm, màn chiếu chiếu clip ([CLASSROOM.md](CLASSROOM.md), lộ trình ở mục 14) | Thiết kế đã merge (PR #79); PD-067 Accepted 2026-11-23. **C1 đã merge** (PR #80: phòng greybox dùng chung, cửa từ campus, ghế pixel art), chờ chơi thử. **C2 đã merge** (PR #81: lõi thuần, định dạng câu hỏi, 30 câu mẫu). **C3 xong 2026-11-23** trên `feat/classroom-c3` (buổi học hiệp 1 online, NPC ngồi trên ghế, HUD màn 25/26/29), chờ chơi thử. C4–C9 chưa làm |
| Touch | Giao diện cảm ứng Web mobile / Android / iOS (PD-068, [ANDROID_UI_PLAN.md](ANDROID_UI_PLAN.md)): widget đa chạm dùng chung (`VirtualStick`, `TouchActionButton`), `TouchUi`/`TouchComposeBar`, `TouchSettings` trong Cài đặt, `CampusTouchHud`, `VersusTouchHud`, `FootballTouchHud`, `PianoTouchHud` và chuyển đổi Figma `A00–A42` (trừ `A01`/`A03` & `A41`) | **Hoàn tất Pha 1–4 + A00–A42 (2026-11-25)** (`touch_ui_conversion_test` 76, `touch_controls_test` 23, `versus_touch_test` 19, `football_touch_test` 20, `piano_touch_test` 9) |
| G11 | Release: server container, Web export, Android | In progress: VPS staging live 2026-11-24 (Docker Compose, Caddy, exported dedicated server, backups, rollback; [DEPLOYMENT.md](DEPLOYMENT.md)). Not public yet; Android not started ([G7_G10_PROGRESS.md](G7_G10_PROGRESS.md) lists what G7–G10 left for it) |

## Test baseline

- **2026-11-29, CI/CD (branch `ci/faster-pipeline`):** the Godot checks live in `game/tests/suites.txt` (117: import,
  smoke, Web export check, 110 suites, 4 builder checks) and run through `tools/run_godot_suites.py`, locally and in
  CI (three balanced shards). One local run of all 117 on macOS with Godot 4.7.2: all pass in 192 s; the runner fails a
  check on a non-zero exit, a `SCRIPT ERROR`, a missing summary line or failures in it (checked with a deliberately
  broken suite, not committed). `toast_test` no longer hits a `SCRIPT ERROR` (it skipped the item catalog) and now
  runs all 56 checks. `deploy/build.sh` (split from `deploy.sh`) built the Web and server release on the Mac.
  Not checked here: the new workflows on GitHub (measured in the PR), a documentation-only PR skipping the shards.

- **2026-11-29, character polish (branch `fix/athlete-headgear-v02`, on top of `fix/character-sync`, not committed):**
  athlete headgear v02 (glasses on the eyes and under the hair, hats over every hair style and following `head_tilt`;
  new suite `headgear_fit_test` 44 checks), scoreboard heads from `AthleteHead` (18×20, size-made glasses), paperdoll
  v03d (raised arm never covered, no hair outline by the eyes, `_capped` hair under hats, held prop in front facing
  left, the celebrated item above the name tag, a student stands up to raise a hand, one portrait framing for the card
  and the creator). `validate.yml` has 116 Godot commands; all exit 0 with 0 failures on macOS with Godot 4.7.2
  (`avatar_test` 265, `student_card_test` 64, `classroom_round2_test` 50, `character_sync_test` 22); `toast_test`
  still prints its old `SCRIPT ERROR`. Python checks pass (`unittest` 64). Review sheets:
  `game/art_source/char_paperdoll_v03/review/headgear_v02/`. Not run: Web export, a phone, two real clients. Merged
  to `main` (PR #112); the owner approved the new art (headgear v02, paperdoll v03d) in chat on 2026-11-29.
- **2026-11-29, character sync (branch `fix/character-sync`, not committed):** online basketball sends each seat's
  `avatar_json` in `started`, the football and badminton computers wear one seeded look on the field and the
  scoreboard, and the scoreboard heads show glasses and hats. `validate.yml` has 115 Godot commands (new:
  `character_sync_test` 22 checks); all exit 0 with 0 failures, run locally on macOS with Godot 4.7.2.
  `toast_test` (31 checks, 0 failures) prints one `SCRIPT ERROR` from a `data/items` resource that is not an
  `ItemDefinition`; this change does not touch either. Python: `validate_repo`, `build_uit_campus --check`,
  `build_asset_index --check`, `unittest` (64 tests) pass. Not run: Web export (`--export-pack`), two real clients
  online, a manual playtest.
- **2026-11-28, G12 (branch `claude/drl-progression-plan-b5c80a`, not committed):** `validate.yml` now has 114 Godot
  commands (five new suites: `drl`, `progression`, `seasonal`, `student_card`, and `wardrobe_screen` rewritten); all
  exit 0 with 0 failures, run locally on macOS with Godot 4.7.2. Python: `validate_repo`, `build_uit_campus --check`,
  `build_asset_index --check`, `unittest` (64 tests) pass. Not run: Web export, a real Google sign-in, a phone, the
  manual playtest of PROGRESSION.md §7.1.
- Merge of `main` into `feat/uit-badminton` (2026-11-28, macOS, Godot 4.7.2; conflicts in `validate.yml`,
  `ANDROID_UI_PLAN.md` and the generated `ASSET_MANIFEST.json`, which was rebuilt): `validate.yml` has 110 Godot
  commands (the badminton suites plus the touch suites from `main`). One run of all 110: all exit 0 with 0 failures
  and no script error; `room_screen_test` again printed one "FAIL" line in the batch (130 checks, 0 failures, exit
  0) and none when run alone. The 10 Python checks of `assets.yml` and the import pass. Not run: Web export, a real
  server round, badminton with the touch controls (it has no touch HUD yet).
- UIT Badminton campus, stamina and slide round (2026-11-27, macOS, Godot 4.7.2, branch `feat/uit-badminton`,
  uncommitted): `validate.yml` has 106 Godot commands (new: `badminton_campus_test` 67). One run of all 106: 105 exit
  0 with 0 failures; `guidance_test` failed 2 checks that counted four play spots on the campus (now five with a
  badminton court), was corrected and passes alone (77). `room_screen_test` printed one "FAIL" line in that run while
  reporting 130 checks, 0 failures and exit 0; run again alone it is clean (not investigated further). Badminton:
  core 188, ai 32, balance 26, prototype 109; neighbours `scene_load_test` 377, `football_versus_test` 55,
  `sports_ground_test` 31, `orientation_quest_test` 42. Python: all ten `assets.yml` commands pass (new:
  `make_bd_sfx.py --check`), `unittest` 62 tests. The campus flow was run in a window and checked from screenshots
  (painted courts, menus, slide, stamina bars, result). Not run: a person playing, Web export, a touch device, a
  real server round (the server's rules are tested on their own).
- UIT Badminton rules and art round (2026-11-26, macOS, Godot 4.7.2, branch `feat/font-occlusion-integration`,
  uncommitted): all 105 Godot commands of `validate.yml` exit 0 with 0 failures and no script error, run in place
  with nothing listening on port 9080 (`badminton_core_test` 146, `badminton_ai_test` 32, `badminton_balance_test` 20,
  `badminton_prototype_test` 93; unchanged neighbours `scene_load_test` 365, `head_football_test` 231,
  `ui_theme_test` 2311). After that run the athlete's run poses were re-exported (pixels and hand anchors only); the
  import, `badminton_prototype_test` and every Python check were run again and pass. Python, with the repository's
  `.venv` (the 2026-11-25 note below that seven checks could not run was wrong: only the system interpreters lack
  the modules): all nine `assets.yml` commands pass, `unittest` 62 tests. The scene was run in a window with computer
  players on both seats and its strokes checked from screenshots. Not run: a match played by a person, Web export, a
  touch device.
- UIT Badminton playtest build (2026-11-25, macOS, Godot 4.7.2, branch `feat/font-occlusion-integration`, uncommitted):
  `validate.yml` has 105 Godot commands (new: `badminton_core_test` 129, `badminton_ai_test` 32,
  `badminton_balance_test` 20, `badminton_prototype_test` 51). All 105 exit 0 with 0 failures and no script error, run
  in place with nothing listening on port 9080; unchanged neighbours: `scene_load_test` 365, `head_football_test` 231,
  `ui_theme_test` 2311. Python: `build_asset_index.py --check` and `check_questions.py --check` pass; the other seven
  `assets.yml` commands were **not run** (the Python interpreters on this machine lack Pillow, numpy and mido). The
  playtest scene was run in a window with computer players on both seats and its screens checked from screenshots
  (setup, 3-2-1, serve, rally, Perfect smash, point, result). Not run: a match played by a person, Web export, a
  touch device.
- Font and occlusion integration (2026-11-25, macOS, Godot 4.7.2, branch `feat/font-occlusion-integration`): right
  after the merge all 101 Godot commands of `validate.yml` exit 0 with 0 failures (new from the branch:
  `building_occlusion_test`); `room_screen_test` prints one error line and still reports 0 failures. After the icon
  and white-splash changes: `boot_splash_test` 88, `ui_theme_test`, `scene_load_test`, `pixel_scale_test` again, and
  the Python checks. The "Web" export in a browser: white loading page and splash, slogan in the new font, title,
  login screen with Google's button in its slot, no console error but the known "rpc node checksum" against the
  local development server. Not run: Firefox and Safari; nobody walked the campus.
- Logo loading screen (2026-11-25, macOS, Godot 4.7.2, branch `feat/logo-loading`): `boot_splash_test` 88 checks, 0
  failures (rewritten for the new flow). The "Web" export in a browser from a local server: the loading screen at 20,
  70 and 100 % on a copy of the page without the engine, then the real page: "Nhấn để bắt đầu" under the logo, click,
  slogan, title; no console error. Other suites and checks run: see the report of this change.
- Boot splash (2026-11-25, macOS, Godot 4.7.2, branch `feat/boot-splash`): `validate.yml` has one more command
  (`boot_splash_test` 74 checks, 0 failures). Also run, 0 failures: import, smoke, `scene_load_test` 363,
  `ui_theme_test` 2151, `ui_screens_test` 1055 (with the known flake while a server listens on 9080),
  `pixel_scale_test` 20, `campus_pixel_art_test` 154, `game_shell_test` 30, `login_screen_test` 45, `game_menu_test`
  90; Python: `validate_repo`, the two `--check`, `unittest` 60. The "Web" export in a browser: loading screen →
  "Nhấn để bắt đầu" → click → logo → slogan → title, no console error; frames of the same run on the desktop were
  looked at. Not run: the other suites of `validate.yml`, the short intro and the return from the game in a browser,
  Firefox and Safari, and no one has listened to the audio.
- Opening Experience step 1 (2026-11-25, macOS, Godot 4.7.2, branch `feat/opening-title-art`): import exits 0;
  `ui_screens_test` 1060 checks, 0 failures (title checks rewritten for the row of buttons, the new backdrop and no
  plaque; two new ones for the intro waiting on the page); in some runs it shows the known two "Về màn hình chính" failures with
  "rpc node checksum failed" while a development server listens on 9080. Also run, 0 failures: `scene_load_test` 361,
  `ui_theme_test` 2151, `login_screen_test` 45, `game_shell_test` 30; the smoke run printed no script error. Python: `validate_repo`,
  `build_asset_index --check`, `unittest` 60 pass. The "Web" export was built and opened in a browser from a local
  HTTP server: the title appears with no console error; the loading screen's states were looked at on a slowed copy
  of the page (progress, block steps, key art). Not run: the other Godot suites of `validate.yml`,
  Firefox and Safari, a slow network, the "Web Hosted" export and the deploy, Google's blocked-script notice.
- Classroom C6 (2026-11-24, macOS, Godot 4.7.2, branch `feat/classroom-c6`): `validate.yml` has 99 Godot commands (new:
  `classroom_events_test` 131). On the copy: 98 exit 0 and `net_test` fails only its check of the 9080 setting. Python:
  the nine `assets.yml` commands pass. Played in the real shell against a separate server, with the two events forced
  on in the copy only: the lecturer in the room, his lines, the golden chip, the roll call answered with Space, the
  podium and the saved result. Not run: Web export, two real players, a touch device, a missed roll call in the shell
  (covered by `classroom_events_test`).
- Classroom C4 (2026-11-24, macOS, Godot 4.7.2, branch `feat/classroom-c4`): `validate.yml` has 98 Godot commands (new:
  `classroom_round2_test` 49). On the copy: 97 exit 0 and `net_test` fails only its check of the 9080 setting. Changed:
  `classroom_session_test` 152 (round 2 on a hand clock). Python: the nine `assets.yml` commands pass. Played in the
  real shell against a separate server: a ten-question lesson with NPC classmates (hands, the player's turn, guesses,
  a passed turn, the reveal, the saved result). Not run: Web export, two real players, a touch device.
- Classroom C7 (2026-11-24, macOS, Godot 4.7.2, branch `feat/classroom-c7`): `validate.yml` has 97 Godot commands (new:
  `classroom_scores_test` 61; `touch_controls_test` came with main). Run on a copy of `game/` pointed at another server
  port: 96 exit 0 and `net_test` fails only its check of the 9080 setting. Changed suites: `classroom_core_test` 95
  (two rounds, 7 + 3), `classroom_online_test` 47, `daily_test` 156. Python: the nine `assets.yml` commands pass
  (`unittest` 60 tests). Played in the real shell against a separate server: two lessons saved, Sổ điểm 2/5, the week
  summed, and "Thủ khoa Giải thuật" on the name tag for last week's first place. Not run: Web export, two real players.
- Audit Sprint 4 (2026-11-24, macOS, Godot 4.7.2, branch `feat/audit-sprint4`): `validate.yml` has 95 Godot commands
  (new: `daily_test` 148). Run on a copy of `game/` pointed at another server port: 94 exit 0 and `net_test` fails only
  its check of the 9080 setting, so it was not run against the unchanged setting. Changed suites:
  `football_versus_test` 55 (a scoring kick is on target), `shootout_test` 194 (the one throw hint). Unchanged counts
  that cover the changed code: `scores_test` 59, `hud_widgets_test` 196, `net_rooms_test` 66, `game_shell_test` 30,
  `versus_test` 55, `interior_presence_test` 31. Python: the nine `assets.yml` commands pass; `unittest` has 59 tests
  (new: `test_playtest_report` 5). Played by hand-off script in the real shell against a separate server: one football
  and one basketball match against the easy computer, both saved (`football_npc`, `versus_npc`) and the daily list
  sent again after each. Not run: Web export and Google's button in a browser, the playtest with real players.
- Audit Sprint 3 (2026-11-24, macOS, Godot 4.7.2, branch `feat/audit-sprint3`): `validate.yml` still has 94 Godot
  commands (no new suite; the new checks went into existing ones). Run on a copy of `game/` pointed at another server
  port: 93 exit 0 and `net_test` fails only its check of the 9080 setting, so it was not run against the unchanged
  setting. Changed suites: `classroom_session_test` 99, `classroom_online_test` 42, `classroom_core_test` 101,
  `ui_screens_test` 1145 (title motion, UITERS, backdrop). Unchanged counts that cover the changed scenes:
  `ui_theme_test` 2091, `login_screen_test` 45, `scene_load_test` 359, `interior_presence_test` 31,
  `classroom_room_test` 58. Python: the nine `assets.yml` commands pass (`check_questions` 66 questions in 7 subjects).
  Not run: Web export, a hearing check of the sounds, two real players pressing Vào học ngay in two windows (covered
  by `classroom_session_test` only).
- Audit Sprint 2 (2026-11-24, macOS, Godot 4.7.2, branch `feat/audit-sprint2`): `validate.yml` has 94 Godot commands
  (new: `pixel_scale_test` 18). Run on a copy of `game/` pointed at another server port: 93 exit 0 and `net_test` fails
  only its check of the 9080 setting, so it was not run against the unchanged setting. Changed suites:
  `campus_pixel_art_test` 152 → 154, `ui_screens_test` 1063. Python checks and unittest 54 pass. Frame times and
  window sizes were measured in a windowed run. Not run: a Web export (so Google's button under fractional scaling is
  unchecked), a manual keyboard playtest.
- Audit Sprint 1 (2026-11-24, macOS, Godot 4.7.2, branch `feat/audit-sprint1`): `validate.yml` now has 93 Godot
  commands (new: `connection_screen_test` 37, `ui_audio_test` 35). Run on a copy of `game/` pointed at another server
  port, as for Sprint 0: 92 exit 0 and `net_test` fails only its check of the 9080 setting (44 of 45), so it was not run
  against the unchanged setting. Changed suites: `guidance_test` 77, `orientation_quest_test` 42, `hud_widgets_test`
  190 → 196, `room_screen_test` 130, `chat_panel_test` 72, `login_screen_test` 46, `toast_test` 36, `shootout_test`
  194. Three older assertions changed with the behaviour they described: a lost connection now asks before the player
  walks on (`chat_panel_test`, `login_screen_test`), the emote bar is hidden, and after the quest the guidance points
  at the piano instead of nothing (`orientation_quest_test`). Python: `validate_repo`, the `--check` commands (new:
  `make_ui_sfx.py --check`) and unittest 54 pass. Checked on screenshots from the real shell with a dev-login server.
  Not run: a Web export, a manual keyboard playtest, listening to the sounds.
- Audit Sprint 0 (2026-11-24, macOS, Godot 4.7.2, branch `fix/audit-sprint0`): the 91 Godot commands of `validate.yml`
  were run on a copy of `game/` whose `uiters/network/server_url` pointed at another port (a development server was
  running on 9080). 90 exit 0; `net_test` fails only its check that the setting is `ws://127.0.0.1:9080` (44 of 45
  checks pass), which is the copy's change, so `net_test` was not run against the unchanged setting. New checks:
  `gameplay_loop_test` 102 → 111, `toast_test` 23 → 35, `campus_pixel_art_test` 150 → 152, `hud_widgets_test`
  186 → 190, `game_menu_test` 89 → 90, `campus_debug_keys_test` 24 → 28. Run against the old code, the new checks fail (zoom 0.107
  under a minigame, 27 names instead of 9 on the map, the stale quest card). Python (`validate_repo`, the two
  `--check`, `check_questions.py --check`, unittest 54) passes. Not run: a Web export, a manual keyboard playtest.
- Lớp học C3 (2026-11-23, macOS, Godot 4.7.2): cả 91 lệnh Godot trong `validate.yml` (thêm `classroom_session_test` 90 và
  `classroom_online_test` 38; `classroom_room_test` 53 → 58, `scene_load_test` 355 → 357) thoát 0 với cờ CI, không có
  dòng FAIL hay SCRIPT ERROR. Python (`validate_repo`, hai `--check`, `check_questions.py --check`, unittest 54) đạt;
  không file `.import` nào đổi. Chưa chơi thử bằng người.
- Lớp học C2 (2026-11-23, macOS, Godot 4.7.2): cả 89 lệnh Godot trong `validate.yml` (thêm `classroom_core_test` 101)
  thoát 0 với cờ CI, không có dòng FAIL hay SCRIPT ERROR; các suite khác giữ nguyên số kiểm. Python (`validate_repo`,
  hai `--check`, `check_questions.py --check`, unittest 54 test gồm `test_check_questions`) đạt; không file `.import` nào đổi.
- Lớp học C1 (2026-11-23, macOS, Godot 4.7.2): cả 88 lệnh Godot trong `validate.yml` (thêm `classroom_room_test` 53, gồm kiểm tra thứ tự vẽ ghế và sprite ghế sau lần chơi thử đầu)
  thoát 0 với cờ CI, không có dòng FAIL hay SCRIPT ERROR; các suite khác giữ nguyên số kiểm. Python (`validate_repo`,
  hai `--check`, unittest) đạt; không file `.import` nào đổi. Chưa chơi thử bằng người.
- HF vòng 7 (2026-11-21, macOS, Godot 4.7.2): cả 87 lệnh Godot trong `validate.yml` (thêm `football_balance_test` 13)
  thoát 0 với cờ CI, không có dòng FAIL hay SCRIPT ERROR. Python (`validate_repo`, hai `--check`, unittest,
  `make_fb_goal_v01.py --check`) đạt. Các thay đổi có chủ đích:
  - `football_versus_test` 53: chạy theo quãng đường, nhảy không lặp, nội suy, hit-stop, khung thành, slow motion chỉ lúc
    quyết định;
  - `head_football_test` 231 không đổi số kiểm.
  Các suite bóng rổ giữ nguyên số kiểm. Chưa chơi tay trên màn 120/144 Hz.

- HF vòng 6 (2026-11-20, macOS, Godot 4.7.2): cả 86 lệnh Godot trong `validate.yml` (thêm `football_menus_test` 499 và
  `football_tutorial_test` 108) thoát 0 với cờ CI, không có dòng FAIL hay SCRIPT ERROR. Python (`validate_repo`, hai
  `--check`, unittest) đạt; không file `.import` nào đổi. Đổi có chủ đích: `football_versus_test` 43 (luồng Kiểu đấu → Độ
  khó → Cách chơi, HUD gỗ, thống kê, âm thanh). Các suite bóng rổ giữ nguyên số kiểm (`versus_menus_test` 1634,
  `versus_test` 55, `side_view_test` 144, `versus_audio_test` 40, `tutorial_test` 181). Chưa chơi tay.

- G8T-5 (2026-11-18, macOS, Godot 4.7.2): 74 suite Godot trong `validate.yml` (thêm `tutorial_test` 181) chạy với cờ CI.
  73 suite 0 failures; `ui_screens_test` có 2 failures trong lần chạy cả bộ (lỗi chập chờn đã biết từ trước, có cả trên
  ff3db70), chạy lại 2 lần đều 0 failures. 5 suite campus in kết quả theo định dạng riêng: không có dòng FAIL hay SCRIPT
  ERROR. Import, smoke, 3 lệnh `--check` của builder và Python đều đạt; không file `.import` nào đổi. Đổi có chủ đích:
  `versus_menus_test` 1634 (thẻ Học chơi, thẻ hỏi lần đầu, màn chọn chương, bảng bài học của 12 bài),
  `versus_test` 55 (hỏi một lần; suite giờ dùng file cài đặt riêng thay cho `user://settings.cfg`). Chưa chơi tay.

- G8T-4 (2026-11-18, macOS, Godot 4.7.2): cả 73 suite Godot trong `validate.yml` đều 0 failures với cờ CI. Import, smoke và
  Python đều đạt; không file `.import` đang theo dõi nào đổi. Đổi có chủ đích: `match_sim_test` 186 (thêm counter và siêu
  ném trên không; sửa "úp rổ không chặn được", "cướp hụt không bị phạt"), `basketball_ai_test` 50, `versus_menus_test`
  (dòng mẹo mới). Chưa chơi tay.

- G8T-3 (2026-11-18, macOS, Godot 4.7.2): cả 73 suite Godot trong `validate.yml` đều 0 failures với cờ CI. Import, smoke và
  Python đều đạt; không file `.import` đang theo dõi nào đổi. Suite đổi có chủ đích: `match_sim_test` 167 (thêm ném trên
  không và stamina), `side_view_test` 144 (vạch stamina, thanh lực trên không), `versus_menus_test` (dòng mẹo mới).
  Chưa chơi tay.

- G8T-2 (2026-11-18, macOS, Godot 4.7.2, nhánh `feat/g8s-versus-hype`): cả 73 suite Godot trong `validate.yml` đều 0
  failures với cờ CI. Import, smoke, 3 lệnh `--check` của builder và các kiểm tra Python (`unittest` 47 OK) đều đạt;
  không file `.import` đang theo dõi nào đổi.
  - Đổi có chủ đích: `match_sim_test` 151, `match_rules_test` 65; `side_view_test`, `versus_test`, `versus_audio_test`,
    `versus_netcode_test` (thanh lực, cướp lấy bóng, bóng to).
  - **Lỗi chập chờn có sẵn, không do thay đổi này:** `ui_screens_test` thỉnh thoảng có 2 FAIL ("Về màn hình chính opens the
    title screen") và 3 dòng `SCRIPT ERROR: gui_get_focus_owner on a null value`. Đã tái hiện y hệt trên commit gốc
    `ff3db70` (2 trong 6 lần chạy).
  - Chưa chơi tay luật mới; chưa thử online hai cửa sổ.

- G8T (2026-11-17, macOS, Godot 4.7.2, nhánh `feat/g8s-versus-hype`): cả 73 suite Godot trong `validate.yml` thoát 0
  với cờ CI, không có `SCRIPT ERROR` hay `FAIL`. Import, smoke và 3 lệnh `--check` của builder đều đạt; không file `.import`
  đang theo dõi nào đổi. Đổi có chủ đích theo luật mới:
  - `match_sim_test` 149 (viết lại);
  - `match_rules_test` 68 (ShotModel mới, bit DOWN);
  - `basketball_ai_test` 48 (thêm kiểm tra AI dùng úp rổ, giả ném, cướp, chặn);
  - `side_view_test` 139, `versus_test` 51, `versus_menus_test` 1187 (phím và Cách chơi mới);
  - `versus_netcode_test` 82 (cướp làm bóng văng ra; giao bóng ở cuối sân), `versus_audio_test` 40.
  Python đạt (`unittest` 47 OK). Chưa chạy tay: chưa ai chơi luật mới bằng bàn phím; chưa thử online hai cửa sổ.

- G8S S1 (2026-11-17, macOS, Godot 4.7.2, nhánh `feat/g8s-versus-hype`): cả 73 suite Godot trong `validate.yml` thoát 0
  với cờ CI, không có `SCRIPT ERROR` hay `FAIL`. Import, smoke (`--quit-after 60`) và 4 lệnh kiểm tra builder đều đạt;
  không file `.import` đang theo dõi nào đổi. Suite mới: `versus_audio_test` 40 check. Các suite đối kháng cũ giữ nguyên
  số check: `side_view_test` 131, `versus_test` 50, `match_sim_test` 132, `versus_netcode_test` 82, `versus_online_test` 76.
  Python đạt: `validate_repo`, các lệnh `--check` (thêm `make_bb_sfx --check`), `unittest` 47 OK.
  Chưa kiểm tra: chưa ai **nghe** âm thanh trong game (máy chạy test không phát tiếng) và chưa chơi tay bằng bàn phím.

- G8R (2026-11-17, macOS, Godot 4.7.2, nhánh `feat/g8r-side-view`, sau lượt chỉnh màn đấu): cả 78 bước Godot của
  `validate.yml` thoát 0 với cờ CI, không có `SCRIPT ERROR` hay `FAIL`, không file `.import` nào đổi. Suite mới:
  `side_view_test` 131 check. Đổi có chủ đích cho HUD và chữ menu v2: `versus_test` 50, `versus_menus_test` 1149,
  `shootout_test` 192; `versus_online_test` 76 (đổi đường dẫn `%Hints`). Python đạt (`unittest` 47 OK). Chưa chạy tay:
  chưa ai chơi màn đấu mới bằng bàn phím trong cửa sổ; ảnh chụp lấy từ trận máy đấu máy có kịch bản.
- G10 (2026-11-17, macOS, Godot 4.7.2): all 77 Godot steps of `validate.yml` exit 0 with the CI flags, with no
  `SCRIPT ERROR` or `FAIL` in any log, and no tracked `.import` file changed. New suites: `game_menu_test` 89 checks
  (replaces `pause_flow_test`, PD-057), `friends_test` 164 (rules, storage, a real server: every state, both
  directions, limits, rate limit, presence, invitations), `friends_page_test` 92 (the page, the lobby's order, notice
  widths, the shell against a real server). Changed on purpose for PD-057: `readable_sign_test` 44,
  `wardrobe_screen_test` 174. `scene_load_test` 327. Python checks pass (`unittest` 42 OK). Not run by hand: nobody
  has clicked through the menu or the Bạn bè tab in a window; two real players; the Web build of this branch.

- G9 (2026-11-17, macOS, Godot 4.7.2): all 75 Godot steps of `validate.yml` exit 0 with the CI flags, with no
  `SCRIPT ERROR` or `FAIL` in any log. New suites: `elo_test` 26 checks, `versus_netcode_test` 77,
  `versus_online_test` 75. Changed on purpose: `scores_test` compares the schema with `AccountStore.SCHEMA_VERSION`
  (now 4) instead of the number 3; `match_sim_test` 79 (lag compensation). Python checks pass (`unittest` 42 OK). Not
  run by hand: two windows on one machine, a real slow network, the Web build of an online match.

- G8 (2026-11-17, macOS, Godot 4.7.2): all 72 Godot steps of `validate.yml` exit 0 with the CI flags, with no
  `SCRIPT ERROR` or `FAIL` in any log. New suites: `match_rules_test` 43 checks, `match_sim_test` 76,
  `basketball_ai_test` 56, `versus_menus_test` 1200, `versus_test` 53. Changed on purpose: `shootout_test` (192; the
  check "Đối kháng is locked until G8" now expects it open). Python checks pass (`unittest` 42 OK). Not run by hand:
  a person playing a match (balance and feel are untested), the Web build of the match.

- G7 (2026-11-17, macOS, Godot 4.7.2): all 67 Godot steps of `validate.yml` exit 0 with the CI flags, with no
  `SCRIPT ERROR` or `FAIL` in any log, and no tracked `.import` file changed. New suites: `interior_presence_test` 31
  checks, `piano_core_test` 91, `piano_test` 109, `piano_relay_test` 61. Unchanged counts in the suites the change
  touches: `scores_test` 59, `shootout_test` 192, `progress_test` 56, `avatar_test` 129, `level_swap_test` 37;
  `scene_load_test` 309 (new scenes). Python: `validate_repo`, `build_uit_campus --check`, `build_asset_index --check`,
  `midi_to_beatmap --check`, `make_piano_samples --check` pass; `unittest` 42 OK. The Web export builds and reaches the
  title screen with no console error; two Web spikes checked the audio clock and sample playback (PD-051). Not run by
  hand: a person playing a song, two players in Tòa A, the piano inside the Web build, and nobody has listened to the
  synthesised samples.

- G6b (2026-11-16, macOS, Godot 4.7.2): all 63 Godot steps of `validate.yml` exit 0 with the CI flags, with no
  `SCRIPT ERROR` or `FAIL` in any log, in this checkout and in a fresh clone whose import rewrote no tracked file. New
  suite: `scores_test` 59 checks (the Vietnam week, schema 3 and its migration from schema 2, best scores and ranks,
  the server refusing no round / away from the court / too early / impossible numbers / Luyện tập, an accepted round
  with its record and rank, the leaderboard with "Đang xem", the headband once and then wearable, the shell online:
  menu, result, both tabs, the notice). Changed: `basketball_core_test` 81 (`is_possible`), `shootout_test` 192
  (records in points, offline lines, two-column result), `progress_test` 56 (schema), `avatar_test` 129 (headband
  sheet). Python checks pass (`unittest` 35 OK). Not run by hand: two real players on one court, the Web build.
- G6a (2026-11-16, macOS, Godot 4.7.2, after the first-person redesign): all 62 Godot steps of `validate.yml` exit 0
  with the CI flags, with no `SCRIPT ERROR` or `FAIL` in any log, in this checkout and in a fresh clone whose import
  rewrote no tracked file. New suites: `basketball_core_test` 68 checks (ball, solver from every spot, the six grades,
  rules, the Arcade clock from the first throw, Luyện tập), `shot_camera_test` 68 (ball at the bottom centre, hoop on
  screen and moving aside, level lines and the backdrop's parallax at every spot, depth scale, eye clipping, swipe
  to aim, the rim swipe scores from every spot),
  `shootout_test` 180 (entries, MINIGAME, menu, no player sprite, the backdrop on whole pixels covering every spot, the minimal HUD,
  the hand hint, press-anywhere swipes and their cancels, a swipe that scores with "+N" and the grade's word, x2, the
  camera gliding to the next spot, the own pause, the last-10-second warning, result and "Kỷ lục mới!", Chơi lại,
  Rời sân, Luyện tập arrows and ←/→, Chơi Arcade). Changed: `mode_controller_test` 17, `scene_load_test` 295. Python
  checks pass (`unittest` 35 OK). Scripted 60-second Arcade rounds that swipe at the rim with noise (sliding camera):
  ±4 px 33 of 34 in, ±8 px 22 of 33. Not run by hand: a person playing with a mouse or a touch screen; no sound yet.
- G5b (2026-11-16, macOS, Godot 4.7.2): all 59 Godot steps of `validate.yml` exit 0 with the CI flags, with no
  `SCRIPT ERROR` or `FAIL` in any log, in a fresh clone whose import rewrote no tracked file (in this checkout the
  first run caught the old "I opens nothing" check in `pause_flow_test`, updated and rerun). New suite:
  `wardrobe_screen_test` 173 checks (copy and layout against Figma 85:110, offered clothes, the cap, Hoàn tác and Lưu,
  the offline shell, a real server refusing an unowned cap and a second client seeing the cap). Changed:
  `avatar_test` 127, `pause_flow_test` 65 (I opens the wardrobe; Esc closes it without pausing), `scene_load_test` 273.
  Python checks pass (`unittest` 35 OK). The cap sheet was checked in Pixelorama (28 frames, no stray pixels or holes)
  and approved by the owner. Not run by hand: two desktop windows, the Web build.
- G5a (2026-11-16, macOS, Godot 4.7.2): all 58 Godot steps of `validate.yml` exit 0 with the CI flags, with no
  `SCRIPT ERROR` or `FAIL` in any log, in this checkout and in a fresh clone (whose import rewrote no tracked file).
  New suites: `level_swap_test` 37 checks, `orientation_quest_test` 38 (the whole quest offline through E),
  `progress_test` 56 (schema 2 migration, replayed events, a second client seeing the lanyard and polo, `away`,
  logging in again, the shell's reports). Changed: `gameplay_loop_test` 102, `game_shell_test` 30,
  `quest_tracker_test` 76 (levels), `avatar_test` 119, `scene_load_test` 269. Python checks pass (`unittest` 35 OK).
  Scripted captures: `docs/art/online_ui/g5a_*_1x.png`. Not run by hand: two desktop windows against a dev server
  (covered by `progress_test` with a real server and two clients), the Web build with a real Google account.
- G4 (2026-11-16, macOS, Godot 4.7.2): all 55 Godot steps of `validate.yml` exit 0 with the CI flags, with no
  `SCRIPT ERROR` or `FAIL` in any log. New suites: `avatar_test` 115 checks, `character_screen_test` 185 (with the
  shell flow and a second client seeing the look). Changed: `auth_test` 85 (profiles), `player_day2_test` 63,
  `gate_pixel_art_demo_test` 118 (16x32 frames), `hud_widgets_test` 186 (prompt over Chi's taller head),
  `scene_load_test` 256. A fresh clone imports without rewriting tracked files and the new suites pass there. Python
  checks pass (`unittest` 35 OK). Art reviewed in Pixelorama (no stray pixels or holes) and approved by the owner.
  Not run by hand: the creator on the Web build with a real Google account, two desktop windows.
- G2c (2026-11-16, macOS, Godot 4.7.2): all 51 Godot steps of `validate.yml` exit 0 with the CI flags, with no
  `SCRIPT ERROR` or `FAIL` in any log. New suites: `chat_test` 34 checks (rules; three clients and a real server),
  `chat_panel_test` 71 (panel, layout, name tags and bubbles, the shell flow against a real server). `scene_load_test`
  246 (the online preview gained the HUD samples). A fresh clone with these changes imports without rewriting any
  tracked file, and the chat and theme suites pass there. Python checks pass (`unittest` 35 OK). A scripted capture
  with a server, the game shell and a second client in one room (`docs/art/online_ui/hud_g2c_in_game_1x.png`) shows
  "Bạn", the other player's name, both bubbles and the log. Not run: two or three separate game windows by hand, the
  Web build.
- G2f (2026-11-16, macOS, Godot 4.7.2): all 49 Godot steps of `validate.yml` exit 0 with the CI flags, with no
  `SCRIPT ERROR` or `FAIL` in any log. Changed suites: `ui_theme_test` 2068 checks, `dialogue_box_test` 335,
  `hud_widgets_test` 185, `ui_screens_test` 1046, `scene_load_test` 232, `album_test` 89 (new: the real album copy fits
  the Sổ tay), `dialogue_runner_test` 157, `quest_tracker_test` 59, `toast_test` 20, `photo_view_test` 75,
  `room_screen_test` 126. The builder freshness checks report no changes; the Python checks pass (`unittest` 35 OK).
  Captures: `docs/art/ui_font_test/ui_gallery_*.png`, `title_screen_*.png`, `docs/campus/full_pixel/campus_map.png`.
- G1 (2026-11-16, macOS, Godot 4.7.2): all 46 Godot steps of `validate.yml` exit 0 with the CI flags, including the new
  `net_test` (43 checks: real WebSocket server and two clients in one process). The other suites have the same counts
  as G0b; the engine `ERROR` lines are the known ones (deliberate checks, exit-time leaks after loading `main.tscn`).
  Python checks pass. Manual: a server on port 9090, two desktop windows and the Web build (local HTTP,
  `?server=ws://127.0.0.1:9090`, built-in browser) all saw each other at the right relative positions, with no
  console errors. Through a Cloudflare quick tunnel (`cloudflared` 2026.11.0, server on 9080): the Web build
  (`?server=wss://….trycloudflare.com`) and a desktop window (`-- --server wss://…`) connected, showed "Đã kết nối máy
  chủ" and saw each other at the right relative positions, with no console errors. Not run: a hosted server, other
  browsers, a second machine.
- G0b (2026-11-15, macOS, Godot 4.7.2): all 45 Godot steps of `validate.yml` exit 0 with the CI flags, with no
  `SCRIPT ERROR` or `FAIL` in any log. Two steps were removed with their suites (`save_test`, `stuck_test`). Changed
  suites: `gameplay_loop_test` 99 checks, `pause_flow_test` 63, `ui_screens_test` 1046, `hud_widgets_test` 185,
  `inventory_system_test` 58, `album_test` 71, `bag_screen_test` 79, `ui_theme_test` 2061. The builder freshness checks
  report no changes; the Python checks pass (`unittest` 35 OK). No `.import` churn.
- Not done: a manual keyboard playtest of the new flow, and a Web build.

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

## Risks

| Risk | Mitigation |
|---|---|
| Chat bubbles of players standing close together overlap each other and the name tags | Accept for now; revisit with more players in a room |
| Network: latency and bandwidth with 20 players per room on the Web are not measured yet (G1 ran on one machine) | Measure in G2 with rooms; test through the tunnel |
| `godot-sqlite` is a GDExtension plugin (v4.9, binaries in the repository, about 13 MB) | Checked on Godot 4.7.2 (macOS editor, headless tests); the Linux server library runs in CI. Excluded from the Web export |
| The OAuth app is in Google's "Testing" mode: only listed test users can sign in | Complete Branding and publish before players test (G11), or add testers to the list |
| Guard, An and the desk staff are still 16x24 next to 16x32 players and students | Redraw them as 16x32 (art request) |
| `NetServer` is 266 lines (login, chat and progress split out; G5a added the away and look handlers) | Split the join logic into its own helper before G6 adds scores |
| Tòa A is private: players inside do not see each other; the door and counter places are provisional | Shared interiors later; verify the counter (GDD §2a [MỞ]) |
| The server trusts that a reported quest event happened (it checks only the order) | Acceptable for the first quest; minigame scores get server checks (PD-047) |
| Web performance on slower machines (about 12,000 nodes in the campus, 4,349 of them hidden; on the development Mac the campus costs 1.3 ms a frame and the hidden nodes 2 ms of loading, measured 2026-11-24) | Measure a Web export on a slower laptop before optimizing |
| `GameShell` is 277 lines (online screens, chat, doors, progress, wardrobe) | Split the online screen flow into a `*_wiring.gd` helper before G6 adds the minigame frame |
| `GameplayRoot` grows into a god object (171 lines after G5a, PD-002 limit about 150) | Split the level binding out as a `*_wiring.gd` before it grows again |
| Basketball paperdoll animation volume (about 18 frames × 4 directions × layers) | Greybox first; art only on request |
| Placements read as campus claims | Provisional flags in data and `CAMPUS_REFERENCE.md` |

## Open items for the owner

1. Confirm the two basketball courts behind Tòa C and their order (`court_or_plaza_f087a84d` = court 1,
   `court_or_plaza_ea31bca0` = court 2) in [CAMPUS_REFERENCE.md](CAMPUS_REFERENCE.md).
2. PD-023 (NPC roster spawning) is still `Proposed`.
3. The open questions marked [MỞ] in [GDD.md](GDD.md) §8, for example the server host and domain.
4. PD-066 (Head Football) is `Proposed`. PD-067 (classroom) was accepted on 2026-11-23; playtest C1
   ([CLASSROOM.md](CLASSROOM.md) §14.1) and C3 (§14.2), and check the 6 sample UIT questions
   (`data/minigames/classroom/questions/uit.json`).
5. UIT Badminton (PD-074): play it on the campus and fill in the sheet in [BADMINTON.md](BADMINTON.md) §8 (stamina,
   the slide and the missing automatic save are the new questions); review the draft art and sounds; survey where
   the badminton courts really are and how many (`CAMPUS_REFERENCE.md`).
