---
name: npc-development
description: Create or change an NPC in University Pixel Life — NPCDefinition data, the npc.tscn component scene, enum state machine, placement on a location anchor, dialogue hookup and tests. Use for any request mentioning NPCs, students, characters to talk to, schedules or NPC behaviour. Does not generate art; builds the look from existing Paperdoll parts unless the user asks for art.
---

# NPC development

## Purpose
Add NPCs with stable IDs, data-driven definitions and tested behaviour, following the gameplay layer in
`docs/ARCHITECTURE.md` and the rules in `docs/DESIGN_RATIONALE.md`.

## Trigger conditions
"Add an NPC", "make X talk", "NPC walks/idles/turns", "schedule", "roster", "relationship".

## Required context
`AGENTS.md`; `docs/GDD.md` (§2a, the first quest and its NPCs); the gameplay layer in `docs/ARCHITECTURE.md` and
`docs/DESIGN_RATIONALE.md`; PD-006, PD-010 and PD-011 in `docs/PATTERN_DECISIONS.md`;
the look code in `scripts/npc/npc.gd` (`avatar_json` drawn by a `Paperdoll`); and
`docs/CAMPUS_REFERENCE.md` (placement claims).

## Inputs
- NPC id (`npc_<snake_case>`), display name, role, home location id, dialogue content.
- Desired behaviour states.

## Workflow
1. **Data:** create or extend `game/data/npcs/<npc_id>.tres` (`NPCDefinition`). IDs are unique
   and never renamed once used. Text is fictional unless it is verified; real people are never depicted.
2. **Scene:** instance `scenes/npc/npc.tscn` and set `definition`. Do not fork it per NPC; vary it by data. It
   contains a body (collision layer 2 / mask 0 so the player is blocked), an `AnimatedSprite2D`
   with `player_animation.gd`, and an `Interactable` (interaction layer).
3. **Behaviour:** use the enum FSM in `npc.gd` with `state_changed(from, to)`. Add a state only
   with a transition test. If behaviour needs more than about 4 states or per-state logic, stop
   and use godot-architecture (trigger for PD-006 promotion and PD-010 Strategy).
4. **Placement:** put it under `World/NPCs` of the level where it stands: the campus (`scenes/main/main.tscn`) or an
   interior in `scenes/levels/`, Y-sorted with the Player, at a `World/Locations` anchor. The shell finds the NPCs
   through that level's `LevelFacade` (PD-018). Mark provisional positions in `CAMPUS_REFERENCE.md`.
   Never place NPCs inside the generated `CampusPixelArt.tscn`.
5. **Dialogue:** set `dialogue` (a `DialogueData`) on the `NPCDefinition`; `npc.gd` copies it to the
   `Interactable` and overwrites a value set there. Side effects are routed by the composition root. NPCs never call the quest system directly.
6. **Art:** set `avatar_json` on the definition, using parts the avatar catalog already has. `sprite_frames` and `tint`
   are the legacy fallback for an empty `avatar_json`. New sprites only on explicit user request, through pixel-art-integration and the Sprite Forge rules in `AGENTS.md`.

## Verification
- An NPC state test covers allowed transitions, `state_changed` emitted once per change, and
  no emission on a self-transition.
- An interaction test covers detector focus → `interaction_requested` → dialogue start → controls disabled → re-enabled.
- A data test covers unique NPC IDs and an existing home location and dialogue.
- The player cannot walk through the NPC, and Y-sorting is correct (manual playtest note).
- The import passes. The checks for the change's scope (`AGENTS.md`, "Testing requirements") pass, run and reported.

## Deliverables
`.tres` definition(s), scene placement, tests, a playtest checklist entry and a status update.
