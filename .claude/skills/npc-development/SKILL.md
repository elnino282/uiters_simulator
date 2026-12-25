---
name: npc-development
description: Create or change an NPC in University Pixel Life (UITers Simulator) - its NPCDefinition data, dialogue lines and conditions, look, portraits, place in a level, or states. Use for any request about NPCs, characters to talk to or what they say. Generates no art; the look uses existing Paperdoll parts.
---

# NPC development

Read: `docs/GDD.md` §2a (quest NPCs) and §2g (NPCs that know you), and `game/scripts/npc/npc.gd`.
Decisions: PD-006 (states), PD-078 (look), PD-080 (portraits). Not to be built: PD-010 (movement, `Deferred`) and PD-023
(spawning from a roster, `Proposed`).

1. **Data:** `game/data/npcs/<npc_id>.tres` (`NPCDefinition`: `npc_id`, `display_name`, `role`, `dialogue`, `tint`,
   `avatar_json`, `facing`, `portraits`). IDs are `npc_<snake_case>`, unique, and never renamed. People are fictional.
2. **Scene:** instance `scenes/npc/npc.tscn` and set `definition`; never fork it. `interactive = false` makes a
   display-only figure (the gate guard).
3. **Place:** under `World/NPCs` of the level (the campus `scenes/main/main.tscn` or an interior in `scenes/levels/`),
   positioned by hand and Y-sorted with the player. Record provisional positions in `docs/CAMPUS_REFERENCE.md`.
4. **Dialogue:** set `dialogue` on the definition; `npc.gd` copies it to the `Interactable` and overwrites a value set
   there. Quest NPCs use ordered lines. The others use `one_at_a_time` lines with `DialogueCondition`s, the narrowest
   first, and enough always-true lines (§2g). A line may say only what is true for that player. NPCs never call the
   quest system.
5. **States:** the enum in `npc.gd` with `state_changed(from, to)`. More than about 4 states, or logic per state, needs
   `godot-architecture`.
6. **Look:** `avatar_json` with parts from the avatar catalog; `tint` colours only the fallback sprite.

Verify: `quest_tracker_test` picks up every definition by itself (ID, name, dialogue). For lines: `ui_theme_test` (fit
and glyphs of every dialogue file), `dialogue_runner_test` (IDs, flags, choices), `dialogue_box_test` (`one_at_a_time`
lines). A new state needs a transition test. By hand: the player cannot walk through the NPC, and the draw order
is right on every side.
