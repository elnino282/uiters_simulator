---
name: gameplay-feature
description: Add or change player-facing behaviour in University Pixel Life (UITers Simulator) - a minigame rule or screen, HUD or menu, interaction, dialogue, quest step, daily challenge, reward, sound cue or input action - end to end with tests and docs. For NPCs use npc-development, for online or saved data also network-change, for a new system godot-architecture first.
---

# Gameplay feature

Follow the reading table in `AGENTS.md`. `scenes/main/main.tscn` is over 9,000 lines: grep it for the node you need.

1. **Scope:** write 3 to 6 acceptance criteria and list the files. Anything else is a separate task.
2. **Place it** (paths under `game/`):

   | What | Where |
   |---|---|
   | Content | `scripts/data/*.gd` (type) and `data/<domain>/*.tres` |
   | Pure rules | a `RefCounted` in `scripts/<domain>/` |
   | Minigame | `scripts/minigames/<game>/` (`core/`, `ai/`, `view/`, `net/`), wired by its helper in `MinigamesWiring` |
   | Server rule or saved data | skill `network-change` |
   | Screen or HUD | `scenes/ui/` and `scripts/ui/`; tokens and rules in `docs/DESIGN.md` |
   | Wiring | a `*_wiring.gd` helper made by `GameShell` (shell, online, minigames) or `GameplayRoot` (level guidance) |
   | Level content | the hand-owned level scene, reached through its `LevelFacade` (PD-018) |
   | Sound cue | the generator in `tools/audio/`, then its `--check` |

3. **Contracts first:** typed signals and public methods. Game rules stay out of UI and wiring.
4. **Tests next to the code:** pure logic and signals first (skill `godot-testing`).
5. **Keys** are `InputMap` actions. Check that the feature also works with touch (`docs/art/UI_STYLE.md` §12) and
   that each text fits its frame.
6. **Exported builds differ from the editor:** a JSON file read at runtime goes in the `include_filter` of each
   preset that reads it, and data only the server may read (answers, word lists) in `Linux Server` only; an array default is a typed array, never `= []` on a packed array (`docs/LESSONS.md`).
7. **Docs:** the feature spec, its area in `ARCHITECTURE.md`, and the steps for a person in `docs/PLAYTEST.md` or the
   spec's playtest section.
