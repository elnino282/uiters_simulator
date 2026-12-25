"""The workflows of .github/: `ci` sums up every job, no job can skip or soften its tests unseen, every test job keeps its
report, also when a test hangs, and what is pinned is the same everywhere and kept up to date.

    python -B -m unittest tests.test_ci_workflows -v
"""
from __future__ import annotations

import fnmatch
from pathlib import Path
import math
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

import test as command  # noqa: E402  (tools/test.py)

FOLDER = ROOT / ".github"
CI = (FOLDER / "workflows/ci.yml").read_text(encoding="utf-8")
NIGHTLY = (FOLDER / "workflows/nightly.yml").read_text(encoding="utf-8")


def jobs(text: str) -> dict[str, str]:
    """The text of each job, by its key (no YAML module in the standard library; these files are ours and regular)."""
    parts = re.split(r"^  ([\w-]+):\n", text.split("\njobs:\n", 1)[1], flags=re.M)
    return dict(zip(parts[1::2], parts[2::2]))


def testing_jobs(text: str) -> dict[str, str]:
    """The jobs that run tests: all but those that only check, build or sum up."""
    return {name: body for name, body in jobs(text).items() if name not in ("lint", "web-export", "ci")}


class WorkflowTests(unittest.TestCase):
    def test_ci_sums_up_every_other_job(self) -> None:
        every = jobs(CI)
        last = every.pop("ci")
        needs = re.search(r"needs: \[(.*?)\]", last)
        self.assertEqual(set(needs[1].split(", ")), set(every))
        self.assertEqual(set(re.findall(r"([\w-]+)=\$\{\{ needs\.\1\.result \}\}", last)), set(every))
        self.assertIn("if: always()", last)

    def test_every_test_job_reports_even_when_it_failed(self) -> None:
        for workflow in (CI, NIGHTLY):
            names = []
            for name, body in testing_jobs(workflow).items():
                with self.subTest(job=name):
                    self.assertRegex(body, r"if: \$\{\{ !cancelled\(\) \}\}\n +uses: \./\.github/actions/test-report\n")
                    names.append(re.search(r"name: (report-\S+)", body)[1])
            self.assertEqual(len(names), len(set(names)), "two jobs would write the same artifact")

    def test_actions_have_expressions_only_where_they_are_evaluated(self) -> None:
        """GitHub evaluates `${{ }}` in the descriptions of an action too, and one it cannot evaluate there keeps the whole
        action from loading. actionlint does not read the metadata of an action."""
        for path in FOLDER.glob("actions/*/action.yml"):
            with self.subTest(action=path.parent.name):
                head, _, steps = path.read_text(encoding="utf-8").partition("\nruns:\n")
                self.assertTrue(steps, "no `runs:`")
                found = [line.strip() for line in head.splitlines() if "${{" in line and not re.match(r" +value: ", line)]
                self.assertEqual(found, [], "only `value:` of an output may hold an expression above `runs:`")

    def test_a_hanging_test_leaves_time_for_the_report(self) -> None:
        """A job that reaches its own limit is cancelled, and a cancelled job reports nothing: the test step must end first."""
        browser = re.search(r"globalTimeout: CI \? (\d+) \* 60_000", (ROOT / "tests/e2e/playwright.config.mjs").read_text(encoding="utf-8"))
        self.assertIsNotNone(browser, "playwright.config.mjs has no limit for a whole run on CI")
        for workflow in (CI, NIGHTLY):
            for name, body in testing_jobs(workflow).items():
                with self.subTest(job=name):
                    job = int(re.search(r"^    timeout-minutes: (\d+)", body, re.M)[1])
                    tests = body.split("\n      - ")[-2]  # the step before Report
                    limit = re.search(r"^        timeout-minutes: (\d+)", tests, re.M)
                    self.assertIsNotNone(limit, "the test step has no limit of its own")
                    self.assertLessEqual(int(limit[1]) + 5, job)
                    if "playwright test" in tests:
                        self.assertLess(int(browser[1]), int(limit[1]))
                    if "tools/test.py fuzz" in tests:
                        # Every run hangs, --jobs at a time.
                        turns = math.ceil(len(command.fuzz_cases(1)) / int(re.search(r"--jobs (\d+)", tests)[1]))
                        self.assertLess(turns * command.FUZZ_TIMEOUT / 60, int(limit[1]))
                    if "tools/test.py python node" in tests:
                        self.assertLess(command.NODE_TIMEOUT / 60 * 2, int(limit[1]))
                    if "run_godot_suites.py" in tests:
                        # One suite hangs in every repetition, and a repetition takes up to ten minutes without it.
                        repeat = int((re.search(r"--repeat (\d+)", tests) or [0, 1])[1])
                        hang = int(re.search(r"--timeout (\d+)", tests)[1])
                        self.assertLessEqual(repeat * (hang / 60 + 10), int(limit[1]))

    def test_the_browser_tests_run_for_everything_the_build_reads(self) -> None:
        """What deploy/build.sh runs and tests/e2e reads outside its own folder: ci.yml and tools/test.py must both know it."""
        pattern = re.search(r"grep -qE '([^']+)'", CI)[1]
        read: set[str] = set()
        for path in [ROOT / "deploy/build.sh", *sorted((ROOT / "tests/e2e").glob("*.mjs")), *sorted((ROOT / "tests/e2e/support").glob("*.mjs"))]:
            code = [line for line in path.read_text(encoding="utf-8").splitlines() if not line.lstrip().startswith(("#", "//"))]
            read |= {name for name in re.findall(r"\b(?:deploy|tools)/[\w./-]*\w", "\n".join(code)) if (ROOT / name).is_file()}
        self.assertLessEqual({"deploy/build.sh", "deploy/web_size.py", "deploy/Caddyfile", "tools/music_rights.py"}, read)
        for name in sorted(read):
            with self.subTest(file=name):
                self.assertRegex(name, pattern)
                self.assertIn("e2e", command.plan_changed([name])[0])

    def test_the_discord_tests_have_their_package(self) -> None:
        body = jobs(CI)["python-tests"]
        self.assertIn("working-directory: tools/discord\n        run: npm ci --ignore-scripts\n", body)
        self.assertLess(body.index("working-directory: tools/discord"), body.index("tools/test.py python node "))

    def test_nothing_softens_a_failure(self) -> None:
        for path in sorted(FOLDER.rglob("*.yml")):
            text = "\n".join(line for line in path.read_text(encoding="utf-8").splitlines() if not line.lstrip().startswith("#"))
            with self.subTest(file=path.name):
                self.assertNotIn("continue-on-error", text)
                self.assertNotIn("pull_request_target", text)
                self.assertNotRegex(text, r"\$\{\{ secrets\.")

    def test_a_crashed_scope_script_runs_everything(self) -> None:
        self.assertIn('godot=true\n          [ "$(python3 tools/ci_scope.py headless)" != run=false ] || godot=false', CI)

    def test_the_pins_are_the_same_everywhere(self) -> None:
        pins: dict[str, set[str]] = {}
        for path in sorted(FOLDER.rglob("*.yml")):
            text = path.read_text(encoding="utf-8")
            for action, version in re.findall(r"uses: ([\w/-]+)@(\S+)", text):
                self.assertRegex(version, r"^[0-9a-f]{40}$", f"{path.name}: {action} is not pinned by commit")
                pins.setdefault(action, set()).add(version)
            for name, value in re.findall(r"^  (\w*(?:SHA\d+|GODOT_\w+)): (\S+)$", text, re.M):
                pins.setdefault(name, set()).add(value)
        self.assertIn("GODOT_SHA512", pins)
        self.assertEqual({name: values for name, values in pins.items() if len(values) > 1}, {})

    def test_dependabot_knows_every_place_with_a_pin(self) -> None:
        entries = (FOLDER / "dependabot.yml").read_text(encoding="utf-8").split("  - package-ecosystem: ")[1:]
        listed = {entry.split('"')[1]: re.findall(r'^      - "(/.*)"$', entry, re.M) for entry in entries}
        places = {"github-actions": [path.parent for path in FOLDER.glob("actions/*/action.yml")],
                  "npm": [path.parent for top in ("tools", "tests") for path in (ROOT / top).glob("*/package-lock.json")]}
        for ecosystem, folders in places.items():
            self.assertTrue(folders)
            for folder in folders:
                name = f"/{folder.relative_to(ROOT).as_posix()}"
                with self.subTest(folder=name):
                    self.assertTrue(any(fnmatch.fnmatch(name, one) for one in listed[ecosystem]), f"dependabot.yml does not list {name}")


if __name__ == "__main__":
    unittest.main()
