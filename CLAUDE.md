# Claude Code instructions

The shared project rules are in `AGENTS.md` and apply to Claude Code unchanged:

@AGENTS.md

## Behavioral guidelines

These guidelines add to the READ → … → DOCUMENT workflow in `AGENTS.md`; they do not replace it. Where
they conflict, `AGENTS.md` wins. They bias toward caution over speed; for trivial tasks, use judgment.

### 1. Think Before Coding

**Don't assume. Don't hide confusion. Surface tradeoffs.**

Before implementing:
- State your assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them - don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop. Name what's confusing. Ask.

### 2. Simplicity First

**Minimum code that solves the problem. Nothing speculative.**

- No features beyond what was asked.
- No abstractions for single-use code.
- No "flexibility" or "configurability" that wasn't requested.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.

Ask yourself: "Would a senior engineer say this is overcomplicated?" If yes, simplify.

### 3. Surgical Changes

**Touch only what you must. Clean up only your own mess.**

When editing existing code:
- Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- If you notice unrelated dead code, mention it - don't delete it.

When your changes create orphans:
- Remove imports/variables/functions that YOUR changes made unused.
- Don't remove pre-existing dead code unless asked.

The test: Every changed line should trace directly to the user's request.

### 4. Goal-Driven Execution

**Define success criteria. Loop until verified.**

Transform tasks into verifiable goals:
- "Add validation" → "Write tests for invalid inputs, then make them pass"
- "Fix the bug" → "Write a test that reproduces it, then make it pass"
- "Refactor X" → "Ensure tests pass before and after"

For multi-step tasks, state a brief plan:
```
1. [Step] → verify: [check]
2. [Step] → verify: [check]
3. [Step] → verify: [check]
```

Strong success criteria let you loop independently. Weak criteria ("make it work") require constant clarification.

**These guidelines are working if:** fewer unnecessary changes in diffs, fewer rewrites due to overcomplication, and clarifying questions come before implementation rather than after mistakes.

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
- **Long runs:** run `python tools/run_godot_suites.py` (the full Godot check list) in the background. Report each
  suite's summary line.
- **Decisions:** implement only `Accepted` entries in `docs/PATTERN_DECISIONS.md`. Propose
  new ones as `Proposed` entries instead of implementing them.
- **Commits:** commit or push only when asked. Never push to `main`.
