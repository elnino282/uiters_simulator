"""tools/test_report.py: the layer files, and the merged results.json, junit.xml and summary.md.

    python -m unittest discover -s tests -p test_test_report.py -v
"""
from __future__ import annotations

import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

import test_report as report  # noqa: E402


class ReportTest(unittest.TestCase):
    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)

    def layer(self, name: str, *checks: dict, seed: int | None = None) -> None:
        report.write_layer(self.folder, name, list(checks), 12.34, seed)

    def merged(self) -> tuple[bool, str, dict, ET.Element]:
        ok, summary = report.merge(self.folder)
        self.assertEqual((self.folder / "summary.md").read_text(encoding="utf-8"), summary)
        results = json.loads((self.folder / "results.json").read_text(encoding="utf-8"))
        self.assertEqual(results["ok"], ok)
        return ok, summary, results, ET.parse(self.folder / "junit.xml").getroot()

    def test_all_passed(self) -> None:
        self.layer("godot", report.check("Chat", "passed", 1.0, checks=61, failures=0), report.check("Quiz", "passed", checks=4))
        self.layer("net", report.check("Join", "passed"), seed=77)
        ok, summary, results, junit = self.merged()
        self.assertTrue(ok)
        self.assertIn("## Tests: PASSED", summary)
        self.assertIn("| godot | 2 | 0 | 0 | 0 | 65 | 12 s |", summary)
        self.assertIn("Seeds: net 77", summary)
        self.assertEqual([layer["layer"] for layer in results["layers"]], ["godot", "net"])
        self.assertEqual([(suite.get("name"), suite.get("tests"), suite.get("failures")) for suite in junit], [("godot", "2", "0"), ("net", "1", "0")])

    def test_one_bad_check_fails_the_whole(self) -> None:
        for status, tag in (("failed", "failure"), ("error", "error"), ("flaky", "failure")):
            with self.subTest(status):
                self.layer("godot", report.check("Chat", "passed"), report.check("Pool", status, note="1 of 2 | runs"))
                ok, summary, _results, junit = self.merged()
                self.assertFalse(ok)
                self.assertIn("## Tests: FAILED", summary)
                self.assertIn(f"- **godot: Pool** ({status}) 1 of 2 \\| runs", summary)
                found = junit.findall(f"testsuite/testcase[@name='Pool']/{tag}")
                self.assertEqual([(each.get("type"), each.get("message")) for each in found], [(status, "1 of 2 | runs")])

    def test_a_skipped_check_is_not_hidden(self) -> None:
        self.layer("python", report.check("test_a.py", "passed"), report.check("test_b.py", "skipped", note="no zstd"))
        ok, summary, _results, junit = self.merged()
        self.assertTrue(ok)
        self.assertIn("### Skipped (not tested)\n\n- **python: test_b.py** (skipped) no zstd", summary)
        self.assertEqual(len(junit.findall("testsuite/testcase/skipped")), 1)

    def test_nothing_ran_is_not_green(self) -> None:
        self.assertEqual(self.merged()[0], False, "no layer")
        self.layer("godot", report.check("Chat", "passed"))
        self.layer("net")
        ok, summary, _results, _junit = self.merged()
        self.assertFalse(ok, "a layer without a check")
        self.assertIn("## Tests: FAILED", summary)
        self.assertIn("- **net: no check** (error) it reported no check", summary)

    def test_a_layer_file_that_was_cut_off_is_an_error(self) -> None:
        self.layer("godot", report.check("Chat", "passed"))
        self.layer("net", report.check("Join", "passed"))
        whole = (self.folder / "net.json").read_text(encoding="utf-8")
        (self.folder / "net.json").write_text(whole[:len(whole) // 2], encoding="utf-8")
        ok, summary, _results, _junit = self.merged()
        self.assertFalse(ok)
        self.assertIn("- **net: net.json** (error) unreadable", summary)
        self.assertIn("| godot | 1 | 0 |", summary, "the others are still told")

    def test_merging_again_and_other_files(self) -> None:
        self.layer("godot", report.check("Chat", "passed"))
        (self.folder / "package.json").write_text('{"name": "x"}', encoding="utf-8")
        first = self.merged()[2]
        self.assertEqual(self.merged()[2], first, "results.json is no layer")

    def test_the_log_is_quoted_and_the_xml_stays_valid(self) -> None:
        log = self.folder / "godot/001-chat.log"
        log.parent.mkdir()
        log.write_text("first line\n" + "x" * report.LOG_TAIL + "\n\x1b[31mERROR: FAIL: <b> & \x00 đá\x1b[0m\n", encoding="utf-8")
        self.layer("godot", report.check("Chat \x07<1>", "failed", note="a \x1b[1mnote", log="godot/001-chat.log"),
                   report.check("No log", "failed", log="gone.log"))
        case = self.merged()[3].find("testsuite/testcase")
        self.assertEqual(case.get("name"), "Chat <1>")
        text = case.find("failure").text
        self.assertIn("ERROR: FAIL: <b> &  đá", text)
        self.assertTrue(text.startswith("a note\n"), "no colour codes: " + text[:20])
        self.assertNotIn("first line", text, "only the end of a long log")

    def test_known_bugs(self) -> None:
        self.assertEqual(report.known_bugs_in("KNOWN BUG TB-12: a\nx KNOWN BUG TB-03: b\nKNOWN BUG TB-12: a\nKNOWN BUG: c"), ["TB-03", "TB-12"])
        bugs = self.folder / "bugs/known_bugs.json"
        bugs.parent.mkdir()
        bugs.write_text(json.dumps({"bugs": [{"id": "TB-03", "severity": "high", "title": "Lost points"}]}), encoding="utf-8")
        self.layer("godot", report.check("Chat", "passed", known_bugs=["TB-12", "TB-03"]))
        with mock.patch.object(report, "KNOWN_BUGS", bugs):
            ok, summary, _results, _junit = self.merged()
        self.assertTrue(ok)
        self.assertIn("### Known bugs still in the game (2, ", summary)
        self.assertIn("- **TB-03** (high) Lost points\n- **TB-12** (?) not in the file", summary)

    def test_an_unknown_status_is_refused(self) -> None:
        with self.assertRaises(ValueError):
            report.check("Chat", "ok")

    def test_the_command(self) -> None:
        def run() -> subprocess.CompletedProcess:
            return subprocess.run([sys.executable, str(ROOT / "tools/test_report.py"), str(self.folder)], capture_output=True, encoding="utf-8")
        self.layer("godot", report.check("Ném bóng", "skipped"), report.check("Chat", "passed"))
        with mock.patch.dict("os.environ", {"PYTHONIOENCODING": "cp1252"}):  # a pipe on Windows
            done = run()
        self.assertIn("Ném bóng", done.stdout, done.stderr)
        self.assertEqual((done.returncode, "## Tests: PASSED" in done.stdout), (0, True), done.stderr)
        self.layer("net", report.check("Join", "failed"))
        done = run()
        self.assertEqual((done.returncode, "## Tests: FAILED" in done.stdout), (1, True), done.stderr)


if __name__ == "__main__":
    unittest.main()
