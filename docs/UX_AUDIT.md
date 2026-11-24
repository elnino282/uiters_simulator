# UX audit — HUD, overlays and menus (2026-11-11)

Scope: what a player sees and controls in Chapter 1, steps 0–2 (title, gate, quest tracker, prompt, dialogue, map,
pause). Method:
1. Read the UI code.
2. Take windowed captures of each state at 640×360.
3. Compare them with published game-UX guidance (sources at the end).

Findings are marked **fixed** (done in this pass), **planned** (in a later Chapter 1 slice) or **open**.

## Principles used

| Principle | What it means here | Source |
|---|---|---|
| Tiered HUD / progressive disclosure | Keep only what the player needs right now on screen; tactical info can fold away; the full log is on demand | Game UI design-pattern guides (tiered HUD) |
| Don't remove information outright | Removing the HUD completely raises cognitive load; leave a small, findable way back | Celia Hodent, *The Gamer's Brain* (via interviews and summaries) |
| Signs and feedback | Tell the player when something changes, then get out of the way | Hodent's usability pillars |
| One focus at a time | Overlays should not stack; the player should know which layer owns the keys | Common HUD layering practice; PD-033 |
| Toggle rather than hold | Prefer a toggle for anything the player may keep open | Game Accessibility Guidelines, Xbox Accessibility Guidelines |
| Legible text, no colour-only cues | Keep Uiters Pixel at 16 px (VT323 25 px until G2f); shorten copy instead of shrinking type | Xbox Accessibility Guidelines (text display), UI_STYLE.md |
| Confirm destructive actions | Ask before discarding progress | General usability practice |

## Findings

| # | Finding (verified on captures) | Severity | Status |
|---|---|---|---|
| 1 | The quest card was 320×140 px (about 20 % of the 640×360 screen), always on, and covered the gate and fence | High | **Fixed**: two rows (period · quest, step), so a one-line step makes a 320×76 card. It shows for 6 s when a quest starts, a step changes or a quest completes, then folds to a 136×44 "Tab Nhiệm vụ" chip. With no active quest it hides. |
| 2 | No way to open or close the tracker | High | **Fixed**: `toggle_quest` = **Tab** (InputMap). A card opened with Tab stays open (toggle, not hold). |
| 3 | The tracker stayed on during dialogue, the sign close-up and the map | Medium | **Fixed**: it hides while any overlay holds the controls (PD-033). |
| 4 | **M** opened the map over a running dialogue; the HUD drew over the map; the player could walk and talk under the map | High | **Fixed** with `ModeController` (PD-033): one mode at a time; the map only opens while exploring, and an open map freezes the player and hides the tracker and the prompt. |
| 5 | Step text wrapped to two lines | Low | **Fixed**: Chapter 1 steps rewritten to ≤ 30 characters. `quest_tracker_test` now fails on longer authored steps. |
| 6 | "Về màn hình chính" discarded progress on one press | Medium | **Fixed**: the first press turns the button into "Chưa lưu! Bấm lần nữa"; closing the menu cancels. Becomes unnecessary once autosave lands (VS6). |
| 7 | No list of keys anywhere in the game (Tab and M were undiscoverable) | Medium | **Fixed**: the pause menu lists "E tương tác · M bản đồ / Tab nhiệm vụ · Esc đóng". The chip itself also shows the Tab key. |
| 8 | The map uses the engine fallback font and a translucent fill, unlike the UI style | Medium | **Fixed** 2026-11-11 for the frame, title and legend (UI frame, opaque, VT323). Building labels keep a small font. |
| 9 | Inspection keys (wheel/+/−/F/1, P/N/L/O) work in the shipped game | Low | **Changed** 2026-11-24 (owner, audit Sprint 0): they act only while exploring and only in debug builds, because the wheel and keys of a minigame reached the campus under it (PD-033 amendment). Before: kept by owner decision; locked while photo mode is open (PR 1.4) |
| 10 | The [E] prompt has one height for every target, so over the gate check it floats low | Low | **Open** (known issue; per-target height on `Interactable`) |
| 11 | The map is not locked before the student card, and has no objective markers | Medium | **Fixed**: markers (PD-037) and the lock with an explanation (PR 1.3) |
| 12 | No toast when an item is received (the card) | Medium | **Fixed** (PR 1.3): top-right notices |
| 13 | No settings: text speed, tracker auto-hide time, hold vs toggle, volume | Low | **Open**: `peek_seconds` and `chars_per_second` are exports, but there is no settings screen yet |
| 14 | No audio feedback | Low | **Partly fixed** 2026-11-24 (audit Sprint 1): synthesised UI cues (`UiAudio`: focus, press, notice, item, quest, door) and the court's sounds in Ném bóng. Still open: music or ambience on the campus, the classroom |
| 15 | After the gate the player did not know where to go (owner playtest) | High | **Fixed** (PD-037): "!" over the target, edge arrow when it is off screen, objective marker on the map |
| 16 | Nothing showed what is interactable until the player stood next to it | High | **Fixed**: talk/look icons within 96 px; [E] when in reach |
| 17 | The player's dot on the map was 3.5 px and easy to miss; the title still said "north unverified" | Medium | **Fixed**: blinking "Bạn" pin drawn last, legend, new title |
| 18 | The quest card stayed 6 s | Low | **Changed** to 4 s (owner) |

## Quest tracker behaviour (after this pass)

| Event | View |
|---|---|
| Quest starts, step changes | Card for `peek_seconds` (4 s), then chip. A step change also flashes the step row. |
| Quest completes | "Hoàn thành: …" card for 4 s, then hidden (no active quest) |
| Tab while exploring | Chip → card (stays open); card → chip |
| Dialogue, sign, map open | Hidden; the view comes back afterwards |
| Pause | Tree paused: no change, Tab ignored |

## Sources
- Game UI pattern guides on tiered HUDs and on-demand layers (for example [Game UI Design: Principles, Process, and
  Best Practices](https://pixune.com/blog/game-ui-design/) and the
  [Roblox UI/UX design guide](https://create.roblox.com/docs/production/game-design/ui-ux-design)).
- Celia Hodent on HUD removal, cognitive load, signs and feedback:
  [Creative Bloq interview](https://www.creativebloq.com/features/how-neuroscience-and-ux-impacts-video-game-design),
  [The UX of Fortnite](https://www.designative.info/2019/03/28/the-ux-of-fortnite-celia-hodent/).
- Accessibility (text size, toggle vs hold, HUD customisation):
  [Xbox Accessibility Guideline 101](https://learn.microsoft.com/da-dk/gaming/accessibility/xbox-accessibility-guidelines/101),
  [Game Accessibility Guidelines](https://gameaccessibilityguidelines.com/),
  [AbleGamers APX: Clear Text](https://accessible.games/accessible-player-experiences/access-patterns/clear-text/).
- [A UX analysis of Cyberpunk 2077's HUD](https://medium.com/super-jump/a-ux-analysis-of-cyberpunk-2077s-hud-f74afe6b9961)
  (floating objective markers; relevant to PR 1.3 map markers).

Most sources are secondary summaries; the exact numbers (for example a 6 s peek) are game choices to be checked in a
playtest, not values from a source.
