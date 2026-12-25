"""tests/known_bugs.json and the tests agree: every bug in the file has a test that proves it is still there
(SceneTreeTest.known_bug, tests/net/case.py, tests/e2e/support/fixtures.mjs), and every such test has its entry.

    python -m unittest discover -s tests -p test_known_bugs.py -v
"""
from __future__ import annotations

import json
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
FOLDERS = ("game/tests", "tests/net", "tests/e2e")
SOURCES = (".gd", ".py", ".js", ".mjs", ".ts")
FIELDS = {"id", "title", "severity", "source", "evidence", "test", "fix_hint"}
SEVERITIES = ("critical", "high", "medium", "low")
## A call, not the definition of the function.
CALL = re.compile(r"(?<!func )(?<!def )(?<!function )\bknown_?[bB]ug\(\s*([^,)]*)")
LINE = re.compile(r"KNOWN BUG (TB-\d+)")
## What harness_test.gd calls the bug it makes up to test known_bug() itself.
SAMPLE = "TB-00"


def ids_in(text: str) -> set[str]:
    """The bugs that a test names: the first argument of each call, as written, and the lines it prints itself."""
    return {argument.strip().strip("&\\\"'") for argument in CALL.findall(text)} | set(LINE.findall(text))


def used() -> dict[str, set[str]]:
    """Every bug the tests name, with the files that name it."""
    found: dict[str, set[str]] = {}
    for folder in FOLDERS:
        for path in sorted((ROOT / folder).rglob("*")):
            if path.suffix in SOURCES and "node_modules" not in path.parts:
                for bug in ids_in(path.read_text(encoding="utf-8")) - {SAMPLE}:
                    found.setdefault(bug, set()).add(path.relative_to(ROOT).as_posix())
    return found


class KnownBugsTest(unittest.TestCase):
    BUGS = json.loads((ROOT / "tests/known_bugs.json").read_text(encoding="utf-8"))["bugs"]
    USED = used()

    def test_how_the_tests_name_a_bug(self) -> None:
        self.assertEqual(ids_in('\tknown_bug("TB-01", ok, "x")\n\tknown_bug(\n\t\t&"TB-02", ok, "x")'), {"TB-01", "TB-02"})
        self.assertEqual(ids_in("case.known_bug('TB-03', ok, f'{x}')\nawait knownBug('TB-04', holds, 'x');"), {"TB-03", "TB-04"})
        self.assertEqual(ids_in('print("KNOWN BUG TB-05: x")'), {"TB-05"})
        self.assertEqual(ids_in("func known_bug(id: String)\ndef known_bug(self, bug)\nfunction knownBug(id, holds)"), set())
        self.assertEqual(ids_in("known_bug(which, ok, x)"), {"which"}, "an ID that is not written out matches no entry")

    def test_every_entry_is_complete(self) -> None:
        for bug in self.BUGS:
            with self.subTest(bug.get("id")):
                self.assertEqual(set(bug), FIELDS)
                self.assertEqual([key for key in FIELDS if not isinstance(bug[key], str) or not bug[key].strip()], [])
                self.assertRegex(bug["id"], r"^TB-\d{2,}$")
                self.assertIn(bug["severity"], SEVERITIES)
                self.assertRegex(bug["source"], r"^\S+:\d+")
                self.assertTrue((ROOT / bug["source"].split(":")[0]).is_file(), bug["source"])

    def test_the_ids_are_unique(self) -> None:
        ids = [bug["id"] for bug in self.BUGS]
        self.assertEqual(sorted(ids), sorted(set(ids)))

    def test_the_file_and_the_tests_name_the_same_bugs(self) -> None:
        ids = {bug["id"] for bug in self.BUGS}
        self.assertNotIn(SAMPLE, ids)
        self.assertEqual({bug: files for bug, files in self.USED.items() if bug not in ids}, {}, "add these to tests/known_bugs.json")
        self.assertEqual(ids - set(self.USED), set(), "no test proves these: remove them, or write the test")

    def test_the_named_test_proves_it(self) -> None:
        for bug in self.BUGS:
            with self.subTest(bug["id"]):
                self.assertIn(bug["test"], self.USED.get(bug["id"], set()))


if __name__ == "__main__":
    unittest.main()
