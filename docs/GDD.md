# Game Design Document — University Pixel Life

Status: draft v0.1, 2026-11-03. Owner: solo developer.

## Game vision
Explore a recognizable top-down pixel-art reconstruction of the University of Information Technology (UIT), VNU-HCM, while role-playing student life with classes, peers, quests and events.

## Audience and platform
Desktop browser first. Developer uses Windows and macOS. Single-player and keyboard-first. No account or backend required for the prototype.

## Player fantasy
Walk across campus, recognize destinations, meet memorable students, learn about schedules, and complete a short exploration quest.

## Core loop
Explore -> notice NPC / point of interest -> interact -> receive goal -> visit place / take action -> receive feedback -> continue exploring.

## Priority features
- P0 (Day 1): playable scene, player movement, camera, collision and placeholder terrain.
- P0 (Week 1): campus outdoor blockout, 3 NPCs, E interaction, dialogue, one quest, browser build.
- P1 (Weeks 2-4): verified campus layout, more NPCs, in-game clock, schedules, first academic activity, save/load.
- P2 (after first playable): dynamic friendships, deeper academics, AI-powered NPC dialogue using server proxy.

## World scope
Ultimate geography: entire UIT campus. Quality levels: L1 map blockout (all principal outdoor areas), L2 playable areas with interactions, L3 deep simulation. One area should be high fidelity before expanding the entire campus. All real-world placement must be reviewed against references.

## Art direction
Top-down readable pixel art; 16x16 tiles; approximate 16x24 or 16x32 characters; nearest filtering; 640x360 reference resolution. Placeholder geometry is allowed until the art style guide is approved.

## NPC design
- Background NPC: routes / schedule, low-cost offscreen simulation.
- Interactive NPC: stable id, profile, relationship, schedule, canned/contextual dialogue.
- AI-enabled NPC: optional server-based dialogue in a later phase; no AI calls per frame; deterministic game state remains authoritative.

## Day 1 exit criteria
- Project opens in Godot 4.7.2.
- F5 starts a scene with keyboard-controlled character and following camera.
- At least one obstacle blocks movement.
- Headless import and smoke test succeed on developer machine.
- Code and docs are committed to Git; no secrets.

## Explicit non-goals for Day 1
Detailed campus accuracy, advanced NPCs, classes, inventory, save/load, audio, multiplayer, LLM backend, monetization.

## Risks
Campus scale and artwork time; web performance; unverified locations; inconsistent AI art; scope creep; LLM cost/privacy. Mitigations: placeholder blockout, short tasks, human review, measure before optimization, server-side LLM later.
