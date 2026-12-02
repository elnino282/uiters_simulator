# Claude Code instructions

The project rules are in `AGENTS.md` and apply to Claude Code unchanged:

@AGENTS.md

## Claude Code specifics

- **Skills:** use the project skills in `.claude/skills/` (listed in `AGENTS.md`) when their trigger matches.
- **Task list:** track the steps of every multi-step task in the task list.
- **Long runs:** run a full or long `python tools/run_godot_suites.py` in the background and report each check's
  summary line.
