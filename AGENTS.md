# University Pixel Life: agent instructions

An online, browser-first, top-down pixel-art game about student life at UIT: players sign in with a Google account, meet
in rooms, chat and play minigames. The public name is **UITERS SIMULATOR**; "University Pixel Life" is only the
internal project name.

- Godot 4.7.2 Standard, typed GDScript, Compatibility renderer. Do not upgrade Godot without approval.
- Ships as a Web export (desktop and mobile browsers), an Android APK and a Linux dedicated server. Development is on
  macOS and Windows.
- 640x360 base viewport, 16x16 tiles, nearest filtering. The project is `game/project.godot`.

## How to work

1. **Read what the task needs**, and every file you will change. Large documents have numbered sections: `grep '^#'`
   first, then read the section. Paths are under `docs/`.

   | Task | Read |
   |---|---|
   | What to build, scope, priorities | `PRODUCT.md`; the matching area, known issues and open items of `PROJECT_STATUS.md` |
   | Gameplay, minigame, progression | The feature spec (`BASKETBALL.md`, `PROGRESSION.md`, …; quests, daily challenges and NPCs: `GDD.md` §2), `ARCHITECTURE.md` §2, §6–8 |
   | UI, HUD, screens | `DESIGN.md`, then the sections of `art/UI_STYLE.md` it names; `ARCHITECTURE.md` §9 |
   | Art, campus | `DESIGN.md`, `art/STYLE_GUIDE.md`, `art/ASSET_PIPELINE.md`, `CAMPUS_REFERENCE.md`; `ARCHITECTURE.md` §4 |
   | Multiplayer, server, RPC, database | `SECURITY.md`, `NETWORK_DEV.md`, `ARCHITECTURE.md` §3 |
   | Deploy, VPS, Android release | `DEPLOYMENT.md` |
   | New system, autoload or pattern | `DESIGN_RATIONALE.md`; grep `PATTERN_DECISIONS.md` for the topic |
   | A bug, or an area new to you | grep `LESSONS.md` for the area |
   | Several agents or sessions, reviews, agent config | `AI_WORKFLOW.md` |

2. **Keep the change small.** Write the acceptance criteria and how you will verify them first. Make the smallest change
   that meets them, in the existing style: no speculative options or abstractions. Remove only what your change left
   unused, and mention other dead code instead of deleting it.
3. **Decide or ask.** Check the repo before asking. Go ahead on small, reversible assumptions and state them in the
   report. Ask first when a change would alter player-facing behaviour beyond the request, the architecture, persistent
   data or the protocol (`NetProtocol.VERSION`, `AccountStore.SCHEMA_VERSION`, saved IDs), or anything in production
   (deploy, VPS, OAuth).
4. **Finish.** Run the checks for the scope (below), review `git diff`, verify the acceptance criteria, update the docs
   whose facts changed. Report: summary, files, checks with their summary lines, what was not tested, risks, and how a
   person can try it.

## Architecture rules

- Rendering, simulation, data and UI stay separate. Simulation state never lives only in visual nodes.
- Systems talk through typed signals, connected in the scene file or a composition root. Dependencies come by `@export`,
  `configure()` or `bind()`, never `get_node("/root/...")` or group lookups. No autoload (PD-018).
- Content is typed `Resource`s with stable IDs (`npc_*`, `quest_*`, `loc_*`), read-only at runtime.
- Gameplay systems and the HUD go in the shell `scenes/main/game.tscn`. Level nodes go in hand-owned level scenes
  (campus: `scenes/main/main.tscn`), reached through the level's `LevelFacade`. Gameplay never addresses the node paths of
  generated scenes.
- **Pattern rule:** add a pattern or abstraction only for a concrete problem in this repo that Godot does not already
  solve, when it is the simplest option. `PATTERN_DECISIONS.md`: `Accepted` is binding, `Proposed` must not be
  implemented. Propose new ones there.

## Code

- Typed GDScript (`var x: T`, typed signals and returns), `class_name` for reusable types, tabs. Do not reformat
  existing files.
- New files and IDs in `snake_case`, in `game/{scenes,scripts,data}/<domain>/`.
- New keys are `InputMap` actions. Debug keys of the campus inspection scenes go through `CampusDebugKeys`.
- Player-facing text is Vietnamese.

## Protect existing work

- Preserve uncommitted work, user assets and unrelated files. Commit or push only when asked. Never push to `main` (open
  a pull request), and never deploy or publish without approval: `deploy/deploy.sh` and `android/publish.sh` reach
  players.
- **Generated files** are listed with their rebuild command in `tools/generated_files.json`. Never edit them by hand or
  save them from the editor; change the source or the tool. A hook refuses such edits.
- Do not commit `*.import` files that a headless import rewrote, or `.godot/`.
- Never commit or print secrets: `.env` files, tokens, webhook URLs, keystores, `.key` or `.p12` files (`SECURITY.md`).
  No model API key in client code. No paid API, new dependency or plugin without permission.
- Do not change the campus layout, extend the 3D-to-2D conversion, import external campus maps or replace approved art.
- No invented campus facts or labels: put unknowns in `CAMPUS_REFERENCE.md`.
- Generate art only when the user asks for it, with the Sprite Forge skills if installed. These rules override the
  skills' own route order: `codeart2d` only when code-drawn art is requested, and ask before any call to a paid API. If
  no permitted route exists, say so.

## Testing requirements

- **One command:** `python tools/test.py` runs what the branch changes; `--list` shows it, `doctor` says what the machine
  lacks, a layer by name (`godot`, `python`, `net`, `e2e`, …) runs only that. Report: `test-results/`. Layers and rules:
  `docs/TESTING_STRATEGY.md`.
- **Python:** `<main checkout>/.venv/bin/python` (3.11+, `tools/requirements-dev.txt`). Worktrees share it:
  `"$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")/.venv/bin"`. Put that folder first on `PATH`,
  because the scripts call `python`. `tools/run_python_checks.sh` is the full list.
- **Godot 4.7.2:** if `godot` is not on `PATH`, locate the binary or ask (on Windows the `_console.exe`); never download
  another version. A new clone or worktree needs one import before anything runs:
  `godot --headless --path game --editor --quit`.
- **Suites:** `python tools/run_godot_suites.py --godot <Godot> --only <text>`. Run it with `--list` first to see that it
  lists the suites you mean; a filter that matches nothing is an error.
- **Discord tools:** `cd tools/discord && npm test`. Without `npm ci` there, the 4 tests of the real REST client are skipped.

Run only what the change can affect; CI runs everything on the pull request.

| Change | Run |
|---|---|
| Markdown | Facts against the code, links, `git diff --check` |
| `docs/art/` | also `tools/validate_repo.py`, `tools/art/build_asset_index.py --check`; for `STYLE_GUIDE.md`, `tests/test_phase03_art.py` |
| `docs/campus/`, `CAMPUS_REFERENCE.md` | also `tools/build_uit_campus.py --check`; `tests/test_web_size.py` |
| Agent files (this one, skills, agents, hooks) | `python tools/check_ai_config.py` |
| Game code or data | the suites of the changed functions, and the Python checks of the touched tools or data |
| Shell, protocol, shared theme | the same, one `--only` run per affected area |

- New logic needs a GDScript test, listed in `game/tests/suites.txt` in the same change.
- A game bug you do not fix gets a `known_bug()` test and an entry in `tests/known_bugs.json`. Never weaken an assertion.
- Do not repeat a check that passed unless its code changed. Run everything (`python tools/test.py all`) or
  `tools/ci_local.sh` (it posts to GitHub) only when the user asks.
- Never claim a check passed unless you ran it, and name the ones you did not run.

## Code review rules

Report only what affects correctness, security, data or a rule here. Always check:

- An `@rpc` or a rule both sides simulate changed: `NetProtocol.VERSION` is raised (skill `network-change`).
- The server checks size, login, room, rate and range of every client value, and a test covers the refusal.
- No generated file was edited by hand, and no secret, `.import` churn or playtest shortcut is in the diff.
- A new suite is in `suites.txt`. A runtime JSON file is in the `include_filter` of each preset
  that reads it; server-only data (answers, word lists) only in `Linux Server`.
- Callers of a changed signature are updated, tests included.

## Documentation

- One fact in one place; `docs/README.md` says what each document holds. Edit the current text; no changelogs, dated
  notes or stacked revisions. History and test results go in the pull request and git.
- Keep section numbers: code cites them.
- `PROJECT_STATUS.md`, `PRODUCT.md`, `GDD.md`, feature specs, `PLAYTEST.md` and `UI_STYLE.md` are in Vietnamese;
  engineering documents are in English. Pull request titles and descriptions are in English.
- A decision goes in `PATTERN_DECISIONS.md`; a mistake that cost time and could happen again goes in `LESSONS.md`.

## Skills and subagents

Skills are in `.claude/skills/<name>/SKILL.md` (Codex: `.agents/skills/`, links to the same files). Use one when it fits:

- `gameplay-feature`: player-facing behaviour. `npc-development`: NPCs and their lines.
- `network-change`: RPCs, server rules, protocol version, database.
- `godot-architecture`: a new system or pattern, or a change to a decision.
- `pixel-art-integration`: put existing art into the game. `godot-testing`: write or fix tests.
- `verify`: prove that a finished change works, before you call it done.

Read-only subagents: `change-reviewer` (a finished change), `docs-auditor` (documents against the code).
