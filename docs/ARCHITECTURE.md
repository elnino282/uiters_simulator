# Technical Architecture — v0.1

## Stack and constraints
Godot 4.7.2 Standard / GDScript, Compatibility renderer, desktop Web target. 640x360 canvas, 16px target grid. Primary test commands documented in AGENTS.md.

## Current scene tree
`Main (Node2D)` -> `Player (CharacterBody2D)` -> `CollisionShape2D`, `Polygon2D`, `Camera2D`. Main adds placeholder obstacles at runtime; painted lines are demonstration scaffolding, not a real campus map.

## Target modules (future, do not implement today)
- World: TileMapLayer outdoor layers, building scenes, region transition and POIs.
- Player: movement, animation, interaction detector.
- Time: deterministic in-game clock and day transitions.
- NPC: profile data, schedules, logic/state, presentation and pathfinding.
- Dialogue: deterministic content provider first; optional remote LLM adapter later.
- Quest: data-defined triggers and progress tracking.
- Academic: schedule, class attendance, grading and events.
- Save: versioned schema with migrations as needed.
- UI: HUD, journal, dialogue overlay.

## Rules
1. Simulation state must not be stored only in visual nodes.
2. NPC schedule and quest content should be data-driven with stable IDs.
3. No direct LLM calls from exported Godot client; backend keeps secrets and rate limits.
4. Offscreen NPCs simulate symbolic state; nearby ones render and pathfind.
5. Avoid adding global autoloads until concrete cross-scene coordination exists.
6. Favor small components, explicitly typed signals, and isolated testable logic.

## Day 1 implementation
`game/scenes/main/main.tscn`, `game/scripts/world/main.gd`: main world; placeholder static obstacles with runtime collision.
`game/scenes/player/player.tscn`, `game/scripts/player/player.gd`: input, velocity, collision and camera.
`game/project.godot`: rendering, project entry point, input map.

## Validation limits
Headless editor validates script and resource import, and headless runtime performs a limited smoke test. Neither proves that movement and browser export function; playtest and browser smoke checks remain mandatory.
