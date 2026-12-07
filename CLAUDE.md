# Claude Code instructions

The project rules are in `AGENTS.md` and apply to Claude Code unchanged:

@AGENTS.md

## Claude Code specifics

- **Skills:** use the project skills in `.claude/skills/` (listed in `AGENTS.md`) when their trigger matches.
- **Task list:** track the steps of every multi-step task in the task list.
- **Tests:** run only the checks of the new or changed functions (`python tools/run_godot_suites.py --only <text>`),
  never the whole suite unless the user asks; CI runs it on the pull request (`AGENTS.md`, Testing requirements). Run a
  long check in the background and report its summary line.
