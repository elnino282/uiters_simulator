# Gameplay loop playtest: first quest

Covers the Week 1 loop: walk, then interact (E), then dialogue, then quest, then visit, then talk, then return. All
characters and text are fictional, and placements are provisional (see `CAMPUS_REFERENCE.md`).

## Run

Open `game/project.godot` in Godot 4.7.2 and press **F5**, or run `godot --path game`.

| Input | Action |
|---|---|
| WASD / arrows | Walk |
| E | Talk to the NPC in reach, or advance dialogue |
| Enter / Space | Also advance dialogue |
| M | Campus map |

## Steps and expected results

1. **Spawn** just inside Gate A. Two tinted NPCs stand a few steps north (An is the nearer one, to the right).
2. Walk next to **An**. `[E] Nói chuyện với An` appears under the player.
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

The gate A opening (just south of the spawn) now has an invisible barrier and a gate check beside the
guard booth (`World/GateA` in `main.tscn`). There is no barrier art yet, so the closed barrier is an
invisible wall across the opening, and no card visual exists yet. A new game starts with the
admission letter and no student card; there is no way to get the card in game yet.

10. From the spawn, walk south to the opening. You cannot walk out to the street.
11. Stand left of the guard booth, inside the opening. `[E] Trình giấy tờ` appears.
12. Press **E**: the guard ("Bảo vệ") says 3 lines (`gate_no_card`). After the last line the barrier is
    open and you can walk out through the opening and back.
13. Other cases (change the flags while the game runs: Debugger → Remote scene tree → `Gameplay` →
    `state`, or use the automated test):
    - `has_admission_letter = false`, `has_student_card = false`, then close the barrier
      (`World/GateA/Barrier`, call `close()` or restart): **E** plays the 2-line refusal
      (`gate_refused`) and the barrier stays closed.
    - `has_student_card = true`: **E** opens no dialogue box, the barrier opens at once and you keep control.

Check the UI against `docs/art/UI_STYLE.md`: the HUD and dialogue box are cream panels with a wood frame, the
text is sharp and pixel-aligned, stacked marks such as `ệ` and `ờ` are not cut, the speaker tag and `[E]` hint
sit on the top edge of the dialogue box, and the HUD and prompt stay readable over the campus.

## Automated coverage

`gameplay_loop_test.gd` runs steps 2–9 and 11–13 on the real main scene through the `interact` action. It
teleports between targets rather than walking. Reachability of the anchor points was probed
separately with a player-sized grid search. `npc_interaction_test.gd`,
`dialogue_runner_test.gd` (including flag-conditioned lines), `quest_tracker_test.gd` and
`gate_checkpoint_test.gd` (flags, gate rule and signals, a real Player blocked and released by the
barrier) cover the components in isolation.

## Results so far (2026-11-05, Windows, desktop renderer)

- All automated suites pass (see `PROJECT_STATUS.md`).
- Windowed captures confirm that Vietnamese text renders in the dialogue box, prompt and HUD (first with the
  fallback font; re-captured with VT323 and the UI theme on 2026-11-06, see `docs/art/ui_font_test/`).
- **Not yet done:** a hands-on keyboard playtest by a person, and any Web/browser run (export
  templates are not installed).
