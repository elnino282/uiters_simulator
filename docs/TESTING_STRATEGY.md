# Testing and validation strategy

Status: **accepted; layers 1–6 and 8–11 in use.** Layer 7 (local save/load) was dropped with the single-player game;
account data is tested on the server side. The latest baseline is in [PROJECT_STATUS.md](PROJECT_STATUS.md); results of
each run go in the PR. Never report a check as passing unless it was run.

## One command

```bash
python tools/test.py             # what this branch changes, committed or not (against origin/main)
python tools/test.py --list      # only show it; also names changed game files that no suite covers
python tools/test.py doctor      # what this machine can run, and how to get the rest
python tools/test.py godot net --only pool   # by name; a layer where nothing matches is reported as skipped
python tools/test.py all         # everything a pull request must pass; CI does this
```

| Layer | What it proves | Runs | In CI |
|---|---|---|---|
| `python` | Repository, assets, generated data, tools, deploy scripts | `tools/run_python_checks.sh` | Pull request |
| `node` | The Discord tools | `tools/discord/test/` | Pull request |
| `godot` | Rules, scenes, screens, and server with clients in one process | `game/tests/suites.txt` | Pull request, 4 shards |
| `net` | Server and players as separate processes: restart, SIGKILL, bad links, a full room, matches, hostile bytes | `tests/net/run.py` | Pull request (`quick`), nightly (`long`) |
| `e2e` | The release's Web build in Chromium against a real server: sign-in, session, two players, reconnect, a minigame | `tests/e2e/` | Pull request (`@pr`), nightly (all) |
| `fuzz` | The two fuzz suites with new seeds and many more rounds | `tools/test.py fuzz` | Nightly |
| `mutation` | The suites notice planted bugs | `tools/mutation_check.py`, `tests/mutations.json` | Nightly |

The report is `test-results/` (`--report-dir`): `summary.md`, `junit.xml`, `results.json` and the full log of every check. The
run fails when a check failed or was flaky, when a layer could not run or reported nothing. Skipped checks are listed.
`python tools/test.py nightly --seed N` repeats a nightly run; a failure also prints the command for that one case.
(`mutated-packets` of `tests/net` changes packets that it records in the same run: only `--replay-packets` with the `sent.txt` of
the failed run's report repeats it.) Any Python can start the command; its children run in the repository's `.venv` when there is one.

A change that is not pure documentation always selects `python` too. What a run stops, by a time limit, Ctrl+C or SIGTERM, ends
with everything it started (`tools/child_processes.py`), and the checks that had not ended are errors in its report.

**First use of the browser tests:** `cd tests/e2e && npm ci && npx playwright install --only-shell chromium` (a development
dependency only; Node 22 or later, and the Godot Web export template to build the release).

`e2e` builds the release from this checkout, prints which one it tests and puts it in the report. `--web-dir <folder with
index.html>` tests a finished one (with `admin/` beside it); a `UITERS_WEB_DIR` in the shell counts only for a direct
`npx playwright test`. The servers run from the checkout, which must have been imported once.

**To judge a change**, agents use the skill `.claude/skills/verify/`, which also has the recipes to exercise the real game.

### Rules that keep a green result true

- **Errors count.** `SceneTreeTest` fails a suite for every engine or script error printed while it runs, unless the suite says
  `expect_error("…")` (which fails when the error does *not* come) or, for engine noise that depends on timing,
  `allow_error("…", "why")`. A script error is never excused.
- **A wait that ran out counts.** `await _wait(…)` whose answer nobody reads fails the suite when it times out.
- **Checks cannot vanish.** `game/tests/suite_counts.json` holds the number of checks of each suite: fewer is a failure. After
  removing checks on purpose: `python tools/run_godot_suites.py --godot <Godot> --only <suite> --update-counts`, and say why in
  the pull request.
- **A step must say it worked.** Godot exits 0 when it cannot load a script, so a `check` line names the text that it prints on
  success.
- **Flaky is failed.** `--rerun-failed` runs a failed suite once more only to say which it is; one that ran out of time (300 s) is
  not run again. `--repeat N` hunts for one.
- **Processes are watched.** In `net` and `e2e` a server that ends by itself, an engine or script error in a server's or a
  player's log, and a server below 15 frames a second fail the test. `e2e` also fails on a page error, a WebGL error or a request to
  another host. What a scenario causes on purpose it has to name.
- **Limits fit a slow machine.** Real time for real waits, generous where the page's own clock counts (it draws in software), and a
  ping compared with the ping before the disturbance.
- **Known bugs stay visible.** A bug of the game that is not fixed yet gets a test with `known_bug("TB-nn", <what should hold>, "…")`
  and an entry in `tests/known_bugs.json`. It is green while the bug is there, every report lists it, and it turns **red once
  the bug is fixed**: then make it a `check()` and remove the entry. Never for a flaky test or a missing feature.
- **A new test has failed once.** Break the thing it tests, see it red, then put it back.

## Existing infrastructure

| Layer | What exists | Where | In CI |
|---|---|---|---|
| Repository/asset validation | Schema, manifests, paths, PNG rules | `tools/validate_repo.py`, `tests/test_validate_repo.py` | CI `python-tests` |
| Generated data freshness | Canonical layout and asset index `--check` | `tools/build_uit_campus.py`, `tools/art/build_asset_index.py` | CI `python-tests` |
| Python unit tests | Layout, 3D data, phase 03 art | `tests/*.py` (`unittest`) | CI `python-tests` |
| Discord tools | `setup.mjs` and `patch_note.mjs` against an in-memory server (`node:test`; 4 tests need `npm ci`, as CI does) | `tools/discord/test/*.test.mjs` | CI `python-tests` |
| Headless import/parse | `--editor --quit` | AGENTS.md command | CI `godot-tests` |
| Headless smoke | `--quit-after 60` on `run/main_scene` (the boot splash `scenes/boot/splash.tscn`; `scene_load_test` loads `main.tscn`) | AGENTS.md command | CI `godot-tests` |
| GDScript regression | Custom `extends SceneTree` scripts. New suites extend `SceneTreeTest` (`game/tests/support/scene_tree_test.gd`). | `game/tests/*.gd`, listed in `game/tests/suites.txt` (`run_godot_suites.py --list` counts them) | All, through `tools/run_godot_suites.py`, plus the builder freshness checks |
| Generated scene freshness | Builders `--check` / `--dry-run` | `scripts/campus/*_cli.gd` | CI `godot-tests` |
| Visual capture | Screenshot tools (need a window). `capture_ui_gallery.gd` renders the UI gallery (below). | `game/tests/tools/capture_*.gd` | No |
| Web export | `game/export_presets.cfg` (`Web`, `Web Hosted` and `Linux Server` presets). Templates are installed on the dev machine. `deploy/deploy.sh` exports both hosted builds and its health check covers page, `VERSION` and the `/ws` upgrade ([DEPLOYMENT.md](DEPLOYMENT.md)). CI exports the "Web Hosted" and "Linux Server" packs (no templates needed) and `export_overrides_check.gd` compares every scene instanced from each pack, and every data resource (`res://data/**/*.tres`), with the source: a property the export drops or changes fails the step. Known harmless differences are listed in its `ACCEPTED`. | `game/tests/export_overrides_check.gd` | CI `godot-tests` (pack only) |

**Strengths:** deterministic, dependency-free but for the browser tests, pinned Godot download in CI,
real physics walk tests, idempotent builder checks.

**Fuzz.** `fuzz_rules_test.gd` and `fuzz_server_test.gd` run a few seconds of seeded random input, the same in every pull
request. After a change to a parser, a request, a score game or a match state machine run `python tools/test.py fuzz` (about a
minute, new seeds), or one target: `-- --fuzz-rounds=20 --fuzz-seed=7 --fuzz-only=<text>`. An input that once broke something
becomes a named case of its suite, so that every pull request runs it.

**Gaps:**
- The Web build is tested in headless Chromium only, with a software renderer: no Safari, no Firefox, no real phone, no frame
  rate. Real-phone checks are listed in [PLAYTEST.md](PLAYTEST.md).
- The real Google sign-in, Cloudflare, Caddy and the VPS are not tested here; their stand-ins are.
- Visual checks are manual only.

**Windows line endings.** With `core.autocrlf=true`, text files check out as CRLF. Two byte-for-byte
Python checks (`build_uit_campus.py --check` and `test_campus_layout`) then fail locally on
`docs/campus/UIT_LANDMARKS.json`, although the committed (LF) file is current; CI on Linux is
unaffected. Headless import also rewrites `*.import` files with LF, which shows as line-ending-only
churn in `git status`; do not commit it. To reproduce CI locally, export the index with LF endings
(`git -c core.autocrlf=false -c core.eol=lf checkout-index -a -f --prefix=<dir>/`) and run the Python
checks there.

## CI pipeline

- **Required check** (ruleset `protect-main`): `ci`, the GitHub Actions job of `.github/workflows/ci.yml` that sums up
  every other job.
- **Godot checks**: `tools/run_godot_suites.py --jobs 2` runs `game/tests/suites.txt`. The import, the builder checks and the export run alone; then two
  suites at a time, the longest first, each suite with its own `user://`. A suite must not need the machine to itself.
  Every check runs even after one fails.
- **Skipped for documentation** (`tools/ci_scope.py`, decided on merge commits only; any doubt runs the check): the Godot checks
  are skipped when only documentation (`docs/`, `*.md`) changed, as no Godot check reads those files.
- **`--only` filters by substring** of each check's label and arguments and always keeps the import. A filter that
  matches nothing is an error (exit 2).
- **Release build** (`build.yml`): every `v*` tag (or a manual run) builds the release with `deploy/build.sh`
  (the 4.7.2 editor and the Web and Linux templates, downloaded and SHA-512-checked on every run) and keeps it as the
  artifact `uiters-<version>` for 3 days. It deploys nothing ([DEPLOYMENT.md](DEPLOYMENT.md)).
- **GitHub Actions `ci.yml`** (the only CI; it replaced CircleCI): on every pull request
  and push to `main`, and by hand (`Run workflow` in the Actions tab, any branch), on standard `ubuntu-latest` runners.
  `lint` runs first (actionlint, with the runner's shellcheck
  on every `run:` script) and stops the run early; it also decides what the change touches. Then, side by side, `python-tests`,
  `godot-tests` in 4 matrix shards (`run_godot_suites.py --shard k/4 --jobs 2`, balanced by the
  seconds of `suites.txt`: a runner's, or twice a Mac's), `net-tests` (`tests/net/run.py --profile quick`) and `web-export`: `deploy/build.sh` (no brotli), kept as the
  artifact `release` for 3 days (it may exist for a commit whose tests failed: only `ci` says that a commit passed); a first load over its gzip budget (`deploy/web_size.py`) fails it, and the music's own budget
  already fails in `python-tests` (`tests/test_web_size.py`). On a pull request a change to documentation only (`docs/`, `*.md`; the rule of `tools/ci_scope.py`) skips
  `godot-tests`, `net-tests` and `web-export`. After `web-export`, `web-e2e` plays its artifact in Chromium (`tests/e2e`, `@pr`).
  Both run only when the build or its tests can change (`game/`, `tests/e2e/`, `deploy/build.sh` and what it runs or reads,
  `deploy/remote/`, `ci.yml`, `.github/actions/`); on `main` and by hand everything runs. The job `ci` fails
  unless every job passed or was skipped on purpose; it is the check to require. In a run by hand it is named
  `ci (manual)`, which neither the branch rule nor `deploy/ci_gate.sh` accepts: such a run tests the branch without
  `main`. The editor zip and the two release
  templates come from `actions/cache` (`.github/actions/setup-godot`, keyed by the Godot release) and are checked
  against pinned hashes on every run; pip is cached by `setup-python`, keyed by `tools/requirements-dev.txt`. One run
  per branch and event (a newer push cancels the older). No secrets; it deploys nothing. Every third-party action is pinned by commit SHA (Dependabot
  moves the pins weekly) and every job has its own minimal `permissions`.
- **Reports:** each test job puts its summary on the run's page and keeps `report-<job>` (JUnit, logs, and for the browser a
  trace and pictures of what failed) for 7 days (`.github/actions/test-report`). A test step has a shorter limit than its job: GitHub cancels a job at its limit, and
  then nothing is reported.
- **Nightly** (`nightly.yml`, 02:37 in Vietnam, or by hand with a seed): `fuzz` and the long `net` run with new seeds, every
  browser test, the whole suite list three times (`--repeat 3`) and the mutations. It blocks nothing; a red run is a bug or a
  flaky test. GitHub runs it from `main` only and stops after 60 days without activity in the repository.
- **On the owner's Mac** (`tools/ci_local.sh`, by hand): the Python and Godot checks on a pushed commit merged with `main`, in a
  temporary worktree, reported as the statuses `mac/assets` and `mac/headless`. These two pass the deploy gate
  (`deploy/ci_gate.sh`) without `net-tests`, `web-export` and `web-e2e`. The Mac can reach production, so it is
  never a CI runner, and the script refuses a branch with commits it cannot tie to the owner unless told `--trust`: a
  commit counts as the owner's when it has the owner's address and is either signed by the owner or was made on this
  machine (a `commit` entry in a local reflog), since an author address alone can be faked. The tested tree's scripts
  run without the SSH agent, GitHub tokens or the `gh` sign-in. It does not see
  faults that only Linux has.

## UI gallery

`game/scenes/tests/ui_gallery.tscn` shows every UI sample at once on a 1920x1800 page of 640x360 screens, because the
real scenes keep their in-game size. It hosts four preview scenes from `scenes/tests/gallery/` plus its own widget
samples:

| Row or part | Content |
|---|---|
| 1 | `screens_preview.tscn`: title screen, pause menu, journal |
| 2 | `dialogue_preview.tscn`: short line, three-line page, stacked marks (played through a real `DialogueRunner`) |
| 3 | `hud_preview.tscn` (quest HUD, prompts, edge clamp), then four button states, an empty panel and a two-entry tab |
| Online | `online_preview.tscn`: room screen, in-room HUD (room panels, chat, emotes, key hints), login, character and wardrobe screens, Ném bóng screens, court menu |

Each preview lists its `samples` and reveals them itself; its glue script is in `tests/support/`. Everything under
`scenes/tests/` and `tests/` is excluded from the Web preset.

- Automated: `scene_load_test.gd` checks the theme, visibility and layout of the samples, and that the section ran to
  the end (see the note on script errors below).
- Open it: `godot --path game res://scenes/tests/ui_gallery.tscn`.
- Capture it: `godot --path game --script res://tests/tools/capture_ui_gallery.gd -- --out ../docs/art/ui_font_test`,
  then compare `ui_gallery_{1x,2x}.png` and `title_screen_{1x,2x}.png` with `docs/art/UI_STYLE.md`. Re-capture after any
  theme or UI scene change.

**A script error ends an awaited test function silently:** Godot still prints the summary and exits 0. The harness and the runner
both fail on the error, and the check count catches what no error explains; running Godot by hand shows only the first.

## Test framework

The in-repo `SceneTreeTest` harness (PD-005) for GDScript, the Python standard library for processes, and Playwright, pinned
exactly, for the browser. No GUT or GdUnit4 (PD-016). Why, and what was rejected: PD-130.

## Test layers

| # | Layer | Purpose | How | When |
|---|---|---|---|---|
| 1 | Import/parse | All scripts and resources load | Existing command | Every change |
| 2 | **Scene loading** | Every `.tscn` under `scenes/` loads and instantiates without errors. Main-scene inherited paths (`World`, `HUD`) exist. | `tests/scene_load_test.gd` walks `res://scenes` with `DirAccess` | Every change (CI) |
| 3 | GDScript unit tests | Pure logic: `DialogueRunner`, `QuestTracker`, `GameState` | `RefCounted` objects without a tree. Assert return values and state. | With each system |
| 4 | **NPC state transitions** | Allowed transitions only, `state_changed` emitted once per change, no emission on self-transition | Instantiate `npc.tscn` in a bare root and drive it | With NPC |
| 5 | **Signal communication** | Detector focus/request, dialogue line/finished, quest updated/completed | Connect a lambda that appends to an array, then assert order and count | With each system |
| 6 | Integration (gameplay loop) | Walk → focus → E → dialogue → advance → quest progresses → visit → complete | Load `main.tscn`, inject `InputEventAction`, step `physics_frame` (as `player_day2_test.gd` does) | Every change (CI) |
| 7 | ~~Save/load serialization~~ | Dropped: there is no local save. Server data is covered by the account and score suites. | — | — |
| 8 | Data integrity | Unique stable IDs. Every quest target refers to an existing NPC or location. No dangling `.tres` references. | GDScript test over `res://data/{npcs,quests,dialogue}` | With data |
| 9 | Regression | All existing suites stay green, and generated scenes stay fresh | Existing CI. | Every change |
| 10 | **Web export** | The build exports and boots in desktop and mobile browsers. JSON data loads. No console errors. Vietnamese glyphs render. | CI: `export_overrides_check.gd` on the exported pack; `build.yml` builds the Web and server release for `v*` tags. By hand: the deployed site. | Every change (CI), each release (by hand) |
| 11 | Manual playtest | Feel, readability, input | [PLAYTEST.md](PLAYTEST.md) and the playtest section of each feature doc | Each feature |

## Where a new test goes

- A rule, a parser, a screen, a request to the server: a GDScript suite (below). By far the most tests belong here.
- Something only separate processes show (a crash, a restart, a bad link, many players): a scenario in `tests/net/`.
- Something only the browser shows (loading, storage, keyboard, touch, the sign-in button): `tests/e2e/specs/`, tagged `@pr` only
  when every pull request must wait for it, else `@nightly`. Wait with `until()`, never a sleep.
- A new table that can hold a player's data: `account_*_test.gd` fails until its deletion is decided. A new schema version: the
  same suites ask for a database of the previous one (`game/tests/fixtures/db/`).
- A suite that should have noticed a bug: add the bug to `tests/mutations.json`.

## Conventions for new GDScript tests

- File: `game/tests/<feature>_test.gd`, `extends SceneTreeTest`, header comment
  with the exact run command.
- Run: `godot --headless --path game --fixed-fps 60 --script res://tests/<feature>_test.gd`.
- Output: one summary line, `<suite>: N checks, M failures`. The exit code is
  non-zero on failure.
- Tests build their own fixtures (as `player_day2_test.gd` does) unless they
  test the real main scene on purpose.
- Every new suite is added to `game/tests/suites.txt` in the same PR (CI runs that list).
- Report the exact command and its summary line in the PR. Name every suite
  that was not run.
