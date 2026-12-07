"""No exported packed array has an array literal as its default.

Godot 4.7.2's export drops the .tres and .tscn values of `@export var x: PackedStringArray = []` (the lecturer's lines
and the dialogue replies were lost that way); `= PackedStringArray()` keeps them. The export check of
tools/run_godot_suites.py compares the packs themselves; this one names the line without exporting.
"""
import re
import unittest
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1] / "game/scripts"
LITERAL = re.compile(r"^@export.*\bvar\s+\w+\s*:\s*Packed\w+Array\s*=\s*\[")


class ExportArraysTest(unittest.TestCase):
    def test_no_array_literal_default(self):
        found = []
        for path in sorted(SCRIPTS.rglob("*.gd")):
            for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                if LITERAL.match(line):
                    found.append(f"{path.relative_to(SCRIPTS.parents[1])}:{number}: {line}")
        self.assertEqual(found, [], "write `= Packed…Array()` instead")

    def test_pattern_sees_the_fault(self):
        self.assertTrue(LITERAL.match("@export var open: PackedStringArray = []"))
        self.assertFalse(LITERAL.match("@export var open: PackedStringArray = PackedStringArray()"))


if __name__ == "__main__":
    unittest.main()
