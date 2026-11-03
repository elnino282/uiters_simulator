# University Pixel Life — Agent Instructions

## Mission
Build a browser-first, top-down pixel-art university-life simulation inspired by the UIT campus. Prioritize a playable vertical slice over breadth.

## Fixed stack
- Godot 4.7.2 Standard; GDScript; Compatibility renderer.
- Windows and macOS development; desktop Web export target.
- 640x360 base viewport, 16x16 tile-grid target, nearest-neighbor texture filtering.
- Repo root contains `game/project.godot`. Use placeholder art until licensed art is ready.

## Working agreement
1. Read `docs/GDD.md`, `docs/ARCHITECTURE.md`, and the relevant issue before implementing a substantial feature.
2. Work on one small, verifiable feature at a time. State a plan for architectural changes.
3. Keep rendering, simulation, data, and UI separate. Avoid giant manager scripts and unnecessary autoloads.
4. Use typed GDScript when practical, descriptive scene paths, and stable identifiers for NPCs/quests.
5. No unverified campus claims or invented building data; flag unknowns in `docs/CAMPUS_REFERENCE.md`.
6. Do not add paid APIs, secrets, network dependencies, or plugins without permission.
7. Never put model API keys in Godot client code, HTML5 export, or version control.
8. Keep Web Compatibility and Godot 4.7.2 support. Do not upgrade Godot without approval.
9. Do not overwrite unrelated files, delete user assets, push to main, or deploy without approval.
10. Prefer small PRs and document changed assumptions.

## Commands (run from repository root)
- Import and parse: `godot --headless --path game --editor --quit`
- Launch game: `godot --path game`
- Headless smoke: `godot --headless --path game --quit-after 60`
If `godot` is not available in PATH, use the full path of the editor executable. Run import first on a fresh checkout.

## Definition of Done
- Acceptance criteria are met.
- Import/parse command exits successfully.
- Relevant automatic tests are run and results reported accurately.
- A person can follow the manual playtest instructions.
- Changes are documented if public behavior or architecture changes.
- Report: summary, files changed, tests performed, untested items, risks, next task.

## Day 1 scope
The starter demo is intentionally abstract, not an accurate UIT map. Do not add real-campus labels before verification. Player WASD/arrows, camera, placeholder campus and basic collision are sufficient.
