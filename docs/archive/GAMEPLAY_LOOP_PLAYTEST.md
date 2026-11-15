> Đã thay thế 15/11/2026 – xem [ONLINE_PLAN.md](../ONLINE_PLAN.md)

# Gameplay loop playtest: first quest

Covers the Week 1 loop: walk, then interact (E), then dialogue, then quest, then visit, then talk, then return. All
characters and text are fictional, and placements are provisional (see `CAMPUS_REFERENCE.md`).

## Run

Open `game/project.godot` in Godot 4.7.2 and press **F5**, or run `godot --path game`.

| Input | Action |
|---|---|
| WASD / arrows | Walk |
| E | Talk to the NPC in reach. In dialogue: the first press shows the whole page, the next moves on |
| Enter / Space | Same as E in dialogue |
| M | Campus map |
| C | Photo mode (E takes the photo, C / Esc closes) |
| J | Sổ tay (album) |
| I | Túi đồ (bag) |

## Chapter 1, steps 0–2 (2026-11-11, replaces steps 1–9 below)

Since PR 1.1 the old quest (An at the gate → Tòa A → Bình → An) is gone. Steps 1–9 below are kept as history; the gate
check (10–13) and UI checks still apply.

1. Title → **Bắt đầu**. You spawn outside gate A. The quest card shows `Sáng · Chương 1: Nhập học` / `Trình giấy báo ở
   cổng A` at once. After about 4 s it folds to a small `Tab Nhiệm vụ` chip. **Tab** opens the card and keeps it open;
   **Tab** again folds it.
2. Walk to the gate. A guard in a cap stands beside the gate check (you cannot talk to him directly). Press **E** at
   `[E] Trình giấy tờ`. After his first line a menu of three answers opens above the box. Pick one with ↑/↓ and
   E/Enter, or click it; mashing E while it opens picks nothing. He answers that joke, then the two usual lines
   (`gate_no_card`) play, the barrier opens and
   the card opens by itself with `Đến bàn phát thẻ ở sân A - E` (the step row flashes), then folds again. During the
   dialogue the tracker is hidden, and **M** does nothing.
3. Walk north-west to the paved courtyard in front of the Tòa A facade that faces Tòa E (open **M** if needed). A desk
   of two lettered benches with a notice board stands there; An and Huy stand behind it. Reaching the desk changes the
   HUD to `Gặp chị An ở bàn phát thẻ`.
4. Talk to **An** (4 lines, `an_card`). The HUD shows `Chụp lối vào Tòa E (nhấn C)` and the ! / arrow points
   at the Tòa E entrance stair. Talk to **Huy**: 2 lines, no quest change.
4b. (PR 1.4) Press **C** at the desk: the viewfinder corners and the hint row appear, the player cannot move, and
   the zoom keys do nothing. Press **E**: "Không có gì để chụp ở đây". Press **C** to close. Walk to the foot of
   the Tòa E stair, press **C**, then **E**: a short white flash, the view closes, and the notice "Album: Lối vào
   Tòa E" appears. The HUD shows `Chụp ảnh 3 địa điểm (0/3)`. A bit farther away the view says "Lại gần hơn: Lối vào
   Tòa E" instead.
4a. (VS4) The map (M) marks Cổng A, Tòa B, Sảnh C, Nhà ăn and Canteen with ◆; the ! / arrow points at the nearest
   one. Photograph three of them (stand at each, C, E). The HUD goes 1/3, 2/3; a second photo of the same place says
   "Đã có trong Album" and does not count. After the third, the HUD shows `Quay lại gặp chị An` and the ! is over An.
4c. (VS5) Talk to An: 2 lines, a notice "Nhận: Áo đồng phục UIT", and the HUD shows `Mặc áo đồng phục (nhấn I)` with
   no ! or map marker. Press **I**: the bag lists the letter, the card and the shirt. Choose the shirt (↑/↓ and E,
   or click), then **Mặc**. The bag closes, the player's yellow shirt turns white (the backpack stays brown), and
   "Chương 1 hoàn thành" opens with `Ảnh: 4/6`, the play time and a line about tomorrow's timetable. Pressing E right
   away does nothing; after a moment **Tiếp tục khám phá** (or Esc) returns to the campus. **I** again shows the
   shirt as "Đang mặc".
   Bình waits in front of the Canteen: three lines with a choice after the first. Chi stands by the Nhà ăn steps.
   Press **J**: the "Địa điểm" page shows `Lối vào Tòa E` ✓ in the first slot, with the picture, the appearance
   line and a "(Hư cấu)" note, and 17% (67% after step 4a). Arrow keys move between slots; the other slots show ??? and "Chưa chụp".
   **Esc** or **J** closes it. Talk to An again: one closing line.
5. Walk back out through the gate and press **E** again: the card opens the barrier at once, with no dialogue.

Guidance (PD-037): a gold **!** floats over the gate check (it can sit under the card for the first 4 s). After the
gate a gold arrow at the screen edge points towards the A–E courtyard; at the desk the ! is over An until you are close
enough for [E], and Huy shows a speech-bubble icon. Signs, the canteen board and doors show an eye icon within about
6 tiles. The map shows a blinking "Bạn" pin and a ◆ on the current target.

Before An gives you the card, **M** does not open the map: a notice in the top-right corner says "Nhận bản đồ ở bàn
phát thẻ". After her lines two notices follow: "Nhận: Thẻ sinh viên", then "Đã có bản đồ: nhấn M".

Also check: **M** opens the map only while walking; with the map open you cannot move or talk and the tracker is hidden;
**M** or **Esc** closes it. **Esc** opens the pause menu with the key list (now also C, J and I); "Về màn hình chính"
saves and leaves at once. "Về bàn phát thẻ" is locked (grey) until you have shown the letter at the gate; after that
it puts you in front of An's desk and saves. Standing in the A–E courtyard when the desk step starts completes it at
once.

## Chương 1 bấm giờ (VS7: owner fills this in)

Play from the title with a stopwatch. Note the time when each step starts and anything that made you stop or search.

| Step | Target | Your time | Notes (lost? dialogue too long/short?) |
|---|---|---|---|
| 0 Gate check | ~1 min | | |
| 1 To the card desk | ~1 min | | |
| 2 Talk to An | ~1 min | | |
| 3 Photo of the Tòa E entrance | ~1 min | | |
| 4 Three landmarks | ~3 min | | |
| 5 Back to An | ~1 min | | |
| 6 Wear the shirt (I) | < 1 min | | |
| **Main path** | **~8 min** | | |
| **With optional talks and photos** | **10–15 min** | | |

Also note: where the ! / arrow was unclear, any text that did not fit, and whether the album and the chapter screen
felt rewarding.

Save (VS6): start from the title (not from `main.tscn` directly, which never saves). The game autosaves after each
quest step, a gate pass and a new album photo. Leave with Esc → "Về màn hình chính": the title now offers **Tiếp
tục** (focused). It loads the same step, items, album and position, with no "Nhận:" notices. **Bắt đầu** over a save
first changes to "Xoá bản lưu? Bấm lại"; a second press starts fresh, and the new game's first save replaces the old
one. The save is `user://save_slot_1.json`; on macOS this is `~/Library/Application Support/Godot/app_userdata/
University Pixel Life/`.

Expected while doing it: An and Huy are drawn behind the desk and in front of the Tòa A wall; you cannot walk through the
desk, chairs or board; talking to An before the gate check gives one waiting line and changes nothing.

## Steps and expected results (Week 1 loop, history)

1. **Spawn** outside Gate A, facing it. Walk up and pass the gate check (steps 10–12 below). Two tinted NPCs stand a few
   steps north of the gate (An is the nearer one, to the right).
2. Walk next to **An**. The [E] key and `Nói chuyện với An` appear above An.
3. Press **E**. A dialogue box opens with An's first line, An turns to face you, and WASD no longer moves you.
4. Press **E** three times. The box closes, movement returns, and the top-left HUD shows
   `Nhiệm vụ: Ngày đầu đến trường` / `• Đi tới trước Tòa A`.
5. Walk north-west along the paving toward Tòa A (open **M** if needed). On the way, **Chi** offers an
   ambient conversation that does not affect the quest.
6. Reach the front corner of Tòa A. The HUD changes to `• Nói chuyện với Bình`.
   Talking to Bình *before* this step gives a waiting line and does not advance the quest.
7. Talk to **Bình** (2 lines). The HUD changes to `• Quay lại cổng gặp An`.
8. Walk back to **An** and talk (2 lines). The HUD shows `Hoàn thành: Ngày đầu đến trường`.
9. Talk to An again for a single closing line. The quest stays completed.

Also check that you cannot walk through NPCs, that they sort in front of and behind you correctly,
and that the existing debug keys (O, [ / ], P, N, L, F, wheel) still work (shared through `CampusDebugKeys`).

## Gate check (MVP step 1, 2026-11-06)

The gate A opening (just north of the spawn) has a barrier and a gate check in front of it
(`World/GateA` in `main.tscn`). The closed barrier shows the v04 gate leaves, which disappear
when it opens. No card visual exists yet. A new game starts with the
admission letter and no student card; there is no way to get the card in game yet.

10. From the spawn, walk north to the gate. The closed gate stops you.
11. `[E] Trình giấy tờ` appears a few steps before the gate.
12. Press **E**: the guard ("Bảo vệ") says 3 lines (`gate_no_card`). After the last line the barrier is
    open and you can walk through the opening into the campus and back.
13. Other cases (change the flags while the game runs: Debugger → Remote scene tree → `Gameplay` →
    `state`, or use the automated test):
    - `has_admission_letter = false`, `has_student_card = false`, then close the barrier
      (`World/GateA/Barrier`, call `close()` or restart): **E** plays the 2-line refusal
      (`gate_refused`) and the barrier stays closed.
    - `has_student_card = true`: **E** opens no dialogue box, the barrier opens at once and you keep control.

Check the UI against `docs/art/UI_STYLE.md`: the HUD and dialogue box are cream panels with a wood frame, the
text is sharp and pixel-aligned, stacked marks such as `ệ` and `ờ` are not cut, the speaker tag and `[E]` hint
sit on the top edge of the dialogue box, and the HUD and prompt stay readable over the campus.

## UI wave 2 (UI-4, UI-5, UI-6; added 2026-11-06)

Dialogue and HUD, in the game (F5):

1. Talk to An. The text types out, ▼ is hidden while it runs, and the name tag sits on the frame.
2. Press E while it types: the page finishes and ▼ blinks. Press E again: the next line starts.
3. Hold or mash E through a conversation: no line is skipped unseen, and the dialogue closes only at the end.
4. Finish the gate dialogues `gate_no_card` and `gate_refused` (see the gate check above) in the same way.
5. Walk near a target at a screen edge: the [E] prompt stays 8 px inside the screen and follows the target.
6. Complete a quest step: the step row flashes briefly. It does not flash when the quest starts.

The game starts on the title screen (`run/main_scene`), and Bắt đầu enters the campus. To open it directly:

```
godot --path game res://scenes/ui/title_screen.tscn
```

7. Title: arrow keys move the ▸ cursor, including onto the locked Tiếp tục, which shows its reason and cannot be
   pressed. Enter on Bắt đầu loads the campus. Thoát closes the game.
8. Pause: run the game. Esc opens the menu and stops the game behind the overlay, even while a move key is held; Esc or
   Tiếp tục closes it and the game resumes.
   - During a dialogue: Esc freezes the typing and E does nothing. After resuming, the same line continues, and the key
     that pressed Tiếp tục does not turn the page.
   - With the campus map open (M): Esc closes the map and does not pause; the next Esc pauses. M does nothing while paused.
   - Về màn hình chính saves and opens the title screen; Tiếp tục resumes, Bắt đầu (pressed twice) starts over.
9. Journal: it hides itself until `open()` is called and no key opens it yet, so a person can only see the static frame
   on the UI gallery. Tab and focus navigation is covered by `ui_screens_test.gd` only.

## Automated coverage

`gameplay_loop_test.gd` runs steps 2–9 and 11–13 on the real main scene through the `interact` action. It
teleports between targets rather than walking. Reachability of the anchor points was probed
separately with a player-sized grid search. `pause_flow_test.gd` runs step 8 of the UI list on the real main scene
through real key events, including the way to the title screen and back. `npc_interaction_test.gd`,
`dialogue_runner_test.gd` (including flag-conditioned lines), `quest_tracker_test.gd` and
`gate_checkpoint_test.gd` (flags, gate rule and signals, a real Player blocked and released by the
barrier) cover the components in isolation.

## Stone sign close-up (2026-11-06)

1. Pass the gate and walk to the stone sign, right of the opening on the street side. `[E] Xem biển` appears.
2. Press **E**: the close-up shows all five lines, and the player cannot move.
3. Press **E** again: the close-up closes and the player can move.
4. Open it again and press **Esc**: it closes and the pause menu does not open. The next **Esc** pauses.

`readable_sign_test.gd` drives these steps with synthetic key events.

## Results so far (2026-11-05, Windows, desktop renderer)

- All automated suites pass (see `PROJECT_STATUS.md`).
- Windowed captures confirm that Vietnamese text renders in the dialogue box, prompt and HUD (first with the
  fallback font; re-captured with VT323 and the UI theme on 2026-11-06, see `docs/art/ui_font_test/`).
- **Not yet done:** a hands-on keyboard playtest by a person, and any Web/browser run (export
  templates are not installed).
