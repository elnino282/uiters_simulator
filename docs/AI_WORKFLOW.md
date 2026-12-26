# Working with AI agents

How Claude Code, Codex and several sessions at once work on this repository. The rules for the code itself are in
[AGENTS.md](../AGENTS.md); this page is only about the agents.

## What is where

| Piece | File | Claude Code | Codex |
|---|---|---|---|
| Rules | `AGENTS.md` | through `@AGENTS.md` in `CLAUDE.md` | read directly |
| Skills | `.claude/skills/<name>/SKILL.md` | read directly | through the links in `.agents/skills/` |
| Subagents | `.claude/agents/*.md` | read directly | `.codex/agents/*.toml` tells the agent to follow the same file |
| Guard for generated files | `tools/guard_generated_files.py`, list in `tools/generated_files.json` | `.claude/settings.json` | `.codex/hooks.json` |
| Check of all of this | `tools/check_ai_config.py` | CI, and by hand | CI, and by hand |

- **Codex** shows the model only the names of skills, so `AGENTS.md` lists them with their use. Its hooks run only after the
  owner has trusted the project and approved the hook in `/hooks`, and again after the hook definition changes.
- **Worktrees:** in a worktree, Codex takes hooks from the main checkout. So does a Claude Code session started from the
  desktop app, together with settings, skills and subagents. A change to those files works everywhere only once the main
  checkout has it. `AGENTS.md` and `CLAUDE.md` come from the worktree.
- **Windows:** without symlink support, Git writes the links in `.agents/skills/` as small text files. Open
  `.claude/skills/<name>/SKILL.md` instead. The guard needs `python3`; without it edits are not blocked, and CI's
  `--check` still finds them.
- **The guard is a reminder, not a wall.** It sees the edit tools, not a shell command that writes a file.
- **MCP: none is configured in the repository,** because a headless session connects a project server without asking and
  no task here needs one: `gh`, Godot's command line and the Python tools cover the work. Personal servers belong in the
  user's own configuration. With a Godot MCP server, do not use the tools that save scenes: generated scenes and unique
  IDs would change.
- **Permissions:** the repository only denies reading `.env` files. It grants nothing; each person decides what to allow.

## One task

1. Say what done looks like and how it will be shown, before editing.
2. Work in small steps, and run the check after each one.
3. Review it with fresh eyes: `change-reviewer` with the acceptance criteria and a saved diff, or `/code-review`. The one
   who wrote a change is a poor judge of it. Confirm each finding in the source before fixing it.
4. Something went wrong that could happen again? Add it to [LESSONS.md](LESSONS.md) in the same pull request.

## Several agents or sessions

- **One writer per file.** Split work by files, not by steps. Sessions that write each have their own worktree and branch.
- **Parallel subagents** pay off for independent reading, noisy output and independent review. Work that depends on the
  previous step, or that touches the same files, stays with one agent.
- **Tell a subagent** the goal, what is already known, the files it may change, what it must not do, and the form of the
  answer. It has not seen the conversation.
- **Before starting,** look at `git worktree list` and `gh pr list` for work on the same files, and start from a fresh
  `origin/main`.
- **Never** use a bare `git stash` (the stash is shared by all worktrees), remove another session's worktree or branch,
  or stop a server you did not start (port 9080 is often the owner's).

**Places where parallel branches collide:**

| Place | What to do |
|---|---|
| PD numbers in `PATTERN_DECISIONS.md` | Next free number after a fetch; the branch that merges second renumbers its own |
| `NetProtocol.VERSION` and `RPC_FINGERPRINT`, `AccountStore.SCHEMA_VERSION` | Second one takes the next number and recomputes the fingerprint; both notes stay |
| `game/tests/suites.txt`, `suite_counts.json`, `tests/known_bugs.json`, `PROJECT_STATUS.md`, `LESSONS.md` | Keep both sides' lines |
| Files in `tools/generated_files.json`, such as `ASSET_MANIFEST.json` | Never merge by hand: merge the sources, then run the rebuild command |
| `main.tscn`, `game.tscn` | One branch at a time; after a merge, run the import and the suites of both changes |

After merging `main` into a branch, run the checks of both sides: a clean merge can still break a call.

## Context and tokens

- Only `AGENTS.md`, `CLAUDE.md` and the skill descriptions load in every session. Everything else is read when needed, so a
  new rule for one kind of task belongs in its skill or document.
- The largest documents (`PATTERN_DECISIONS.md`, `ARCHITECTURE.md`, `UI_STYLE.md`, `CAMPUS_REFERENCE.md`) are read by
  section or grep, never whole.
- Start a new session for an unrelated task. Before a long one is compacted or handed over, write down the goal, what is
  done with its evidence, what is left and which files are being edited.
- Give a noisy job (logs, wide searches) to a subagent that returns only the result.

## Keeping it small

- Add a rule when an agent made the same mistake twice, or when it cannot be found in the code. Say it once, in the place
  that loads at the right moment.
- `AGENTS.md` stays under 200 lines. To add to it, look for something to remove.
- A rule without exceptions that a machine can check becomes a test, a validator or a hook, and its text gets shorter.
- After a change to these files run `python tools/check_ai_config.py`. Every few months, or with a new model, let
  `docs-auditor` compare `AGENTS.md` and the skills with the code, and delete what is no longer needed.
