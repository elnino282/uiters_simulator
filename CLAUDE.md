# Claude Code instructions

The shared project rules are in `AGENTS.md` and apply to Claude Code unchanged:

@AGENTS.md

## Claude Code specifics

- **Skills:** use the project skills in `.claude/skills/` when their trigger matches:
  - `godot-architecture` for structural or pattern decisions
  - `gameplay-feature` for a new gameplay system or feature slice
  - `npc-development` for NPCs
  - `pixel-art-integration` for wiring approved art into scenes
  - `godot-testing` for writing or running tests

  Sprite Forge art skills still need an explicit user request (see `AGENTS.md`).
- **Task list:** track the READ → … → DOCUMENT steps in the task list for every substantial task.
- **Godot binary:** if `godot` is not on PATH, ask for or locate the 4.7.2 editor binary. Use
  the `_console.exe` variant on Windows so headless output is captured. Do not download a
  different Godot version.
- **Long runs:** run the full Godot suite list in the background. Report each suite's summary line.
- **Decisions:** implement only `Accepted` entries in `docs/PATTERN_DECISIONS.md`. Propose
  new ones as `Proposed` entries instead of implementing them.
- **Commits:** commit or push only when asked. Never push to `main`.
