""".claude/skills/verify: what it tells an agent to run still exists. A filter that matches nothing would "verify" nothing.

    python -B -m unittest tests.test_verify_skill -v
"""
from __future__ import annotations

from pathlib import Path
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

import test as command  # noqa: E402  (tools/test.py)

FOLDER = ROOT / ".claude/skills/verify"
SKILL = (FOLDER / "SKILL.md").read_text(encoding="utf-8")
PAGES = {path.relative_to(FOLDER).as_posix(): path.read_text(encoding="utf-8") for path in sorted(FOLDER.rglob("*.md"))}


class VerifySkillTests(unittest.TestCase):
    def test_the_header_is_one_claude_code_accepts(self) -> None:
        # Broken YAML loads the page without its description, and then it is never chosen.
        header = re.match(r"---\n(.*?)\n---\n", SKILL, re.S)
        self.assertIsNotNone(header)
        fields = dict(line.split(": ", 1) for line in header[1].splitlines())
        self.assertEqual(fields["name"], FOLDER.name)
        self.assertLessEqual(len(fields["description"]), 1024)
        self.assertNotRegex(fields["description"], r": |<|>| #", "YAML would read this differently without quotes")
        self.assertLess(SKILL.count("\n"), 500)

    def test_every_filter_finds_a_suite(self) -> None:
        listed = [line.split("|") for line in (ROOT / "game/tests/suites.txt").read_text(encoding="utf-8").splitlines()
                  if line.startswith("suite")]
        filters = sorted({found for page in PAGES.values() for found in re.findall(r"godot --only ([\w/.]+)", page)})
        self.assertGreater(len(filters), 10)
        for text in filters:
            with self.subTest(filter=text):
                self.assertTrue(any(text in "".join(row[2:4]) for row in listed), "no suite of suites.txt has this text")

    def test_every_layer_of_the_table_exists(self) -> None:
        table = SKILL.split("<!-- areas:")[1].split("## Report")[0]
        for row in re.findall(r"^\| [^|]+ \| (.+?) \| ", table, re.M)[2:]:
            for text in re.findall(r"`([^`]+)`", row):
                with self.subTest(command=text):
                    self.assertIn(text.split()[0], command.LAYERS)

    def test_files_and_scripts_it_names_exist(self) -> None:
        for name, page in PAGES.items():
            for link in re.findall(r"\]\((?!http)([^)#]+)", page):
                self.assertTrue((FOLDER / name).parent.joinpath(link).exists(), f"{name}: {link}")
            for path in re.findall(r"res://([\w/.-]+)", page):
                if "zz_try" not in path:  # the throwaway test it tells to write
                    self.assertTrue((ROOT / "game" / path).exists(), f"{name}: res://{path}")
            for path in re.findall(r"(?<!res://)\b((?:game|tools|tests|docs|deploy)/[\w/.-]+\.(?:py|gd|mjs|md|txt|json|tscn|sh))\b", page):
                if "zz_try" not in path:
                    self.assertTrue((ROOT / path).exists(), f"{name}: {path}")

    def test_helpers_of_its_examples_exist(self) -> None:
        page = PAGES["references/live.md"]
        support = ROOT / "game/tests/support/net_test_support.gd"
        browser = ROOT / "tests/e2e/support"
        for pattern, sources in ((r"\bNetTestSupport\.(\w+)\(", [support]),
                                 (r"\b(?:world(?:\.\w+)?|an)\.(\w+)\(", sorted(browser.glob("*.mjs")))):
            code = "\n".join(path.read_text(encoding="utf-8") for path in sources)
            found = sorted(set(re.findall(pattern, page)))
            self.assertGreater(len(found), 3)
            for name in found:
                with self.subTest(helper=name):
                    self.assertRegex(code, rf"(?m)^(?:static func |\t(?:async )?){name}\(")


if __name__ == "__main__":
    unittest.main()
