# University Pixel Life

Browser-first, top-down pixel-art exploration and student-life simulation of the UIT campus. **Day 1 starter is a playable placeholder, not a verified campus recreation.**

## Requirements
- Godot **4.7.2 Standard** (same editor version on Windows and macOS)
- Git; GitHub CLI and Codex CLI optional for running the starter

## Open and play
1. Extract the zip and open `game/project.godot` from the Godot Project Manager.
2. Press **F6** on the main scene or **F5** to play the project.
3. Move with **WASD** or **arrow keys**. The camera follows. Walls prevent movement.
4. Edit sources in VS Code; use Godot editor for scene and tilemap editing.

## Shell validation
From repository root (replace `godot` with full binary path if needed):

```sh
godot --headless --path game --editor --quit
godot --headless --path game --quit-after 60
```

## Next tasks
- Day 2: walking animation and polished collisions.
- Day 3: use verified campus reference to build a **blockout** of the outdoor map.
- Day 4: NPC interaction and dialogue.
- Day 5: one quest loop.

See `docs/GDD.md`, `docs/ARCHITECTURE.md`, `docs/ROADMAP.md`, `docs/CAMPUS_REFERENCE.md`, `prompts/`.

## Export
Web export templates must match the installed Godot version. Create a `Web` export preset in the editor after first validation. Use Compatibility renderer and test in a desktop browser served over HTTP(S), not by double-clicking `index.html`.
