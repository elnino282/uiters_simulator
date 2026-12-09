"""deploy/remote/activate.sh and rollback.sh with stand-ins for docker, curl and crontab: a release that fails goes back to
the one that was live.

The VPS scripts need GNU tools (flock, mv -T, find -printf) and bash 4, so this runs on Linux only (CI). On a Mac:
  docker run --rm -v "$PWD":/repo:ro -w /repo python:3.12-slim-bookworm python -B -m unittest tests.test_deploy_activate -v
"""
from __future__ import annotations

import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
OLD = "20260101T000000Z-old"
NEW = "20260102T000000Z-new"

# BAD_UP: releases whose `docker compose up` fails. BAD_HEALTH: releases whose containers never get healthy.
DOCKER = """#!/usr/bin/env bash
live="$(basename "$(readlink "$UITERS_APP_DIR/current")")"
case "$*" in
	*" up "*)
		echo "up $live" >> "$CALLS"
		[[ " $BAD_UP " != *" $live "* ]] || { echo "compose error" >&2; exit 1; } ;;
	*" ps "*) echo container ;;
	inspect*) if [[ " $BAD_HEALTH " == *" $live "* ]]; then echo unhealthy; else echo healthy; fi ;;
esac
"""
CURL = """#!/usr/bin/env bash
for arg in "$@"; do
	case "$arg" in
		*/VERSION) basename "$(readlink "$UITERS_APP_DIR/current")" ;;
		*/ws) printf 101 ;;
		*/) echo '<canvas id="canvas">' ;;
	esac
done
"""
CRONTAB = '#!/usr/bin/env bash\n[[ "$1" != - ]] || cat > /dev/null\n'
SLEEP = "#!/usr/bin/env bash\n"


@unittest.skipUnless(sys.platform.startswith("linux"), "the VPS scripts need GNU tools")
class ActivateTests(unittest.TestCase):
    def setUp(self) -> None:
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.app = Path(temp.name) / "app"
        self.bin = Path(temp.name) / "bin"
        self.calls = Path(temp.name) / "calls"
        for release in (OLD, NEW):
            (self.app / "releases" / release / "deploy").mkdir(parents=True)
        (self.app / "current").symlink_to(f"releases/{OLD}")
        self.bin.mkdir()
        for name, body in {"docker": DOCKER, "curl": CURL, "crontab": CRONTAB, "sleep": SLEEP}.items():
            script = self.bin / name
            script.write_text(body, encoding="utf-8")
            script.chmod(0o755)

    def _activate(self, bad_up: str = "", bad_health: str = "") -> subprocess.CompletedProcess[str]:
        return self._run("activate.sh", NEW, bad_up=bad_up, bad_health=bad_health)

    def _run(self, script: str, *args: str, bad_up: str = "", bad_health: str = "") -> subprocess.CompletedProcess[str]:
        env = os.environ | {"PATH": f"{self.bin}:{os.environ['PATH']}", "UITERS_APP_DIR": str(self.app),
                            "CALLS": str(self.calls), "BAD_UP": bad_up, "BAD_HEALTH": bad_health}
        return subprocess.run(["bash", str(ROOT / "deploy/remote" / script), *args], env=env, text=True,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60, check=False)

    def _live(self) -> str:
        return os.path.basename(os.readlink(self.app / "current"))

    def _ups(self) -> list[str]:
        return self.calls.read_text(encoding="utf-8").split("\n")[:-1]

    def test_a_good_release_goes_live(self) -> None:
        result = self._activate()
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertEqual(self._live(), NEW)
        self.assertEqual(self._ups(), [f"up {NEW}"])

    def test_a_compose_error_rolls_back(self) -> None:
        result = self._activate(bad_up=NEW)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self._live(), OLD, result.stdout)
        self.assertEqual(self._ups(), [f"up {NEW}", f"up {OLD}"])
        self.assertIn(f"healthy: {OLD}", result.stdout)

    def test_a_failed_health_check_rolls_back(self) -> None:
        result = self._activate(bad_health=NEW)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self._live(), OLD, result.stdout)

    def test_a_rollback_that_fails_too_still_reports(self) -> None:
        result = self._activate(bad_up=f"{NEW} {OLD}")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self._live(), OLD)
        self.assertIn(f"previous release {OLD} is not healthy either", result.stdout)
        self.assertIn(f"release {NEW} did not start", result.stdout)


    def _rollback(self, bad_up: str = "", bad_health: str = "") -> subprocess.CompletedProcess[str]:
        (self.app / "current").unlink()
        (self.app / "current").symlink_to(f"releases/{NEW}")
        return self._run("rollback.sh", bad_up=bad_up, bad_health=bad_health)

    def test_a_rollback_goes_to_the_release_before(self) -> None:
        result = self._rollback()
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertEqual(self._live(), OLD)
        self.assertEqual(self._ups(), [f"up {OLD}"])

    def test_a_rollback_that_fails_its_health_check_comes_back(self) -> None:
        result = self._rollback(bad_health=OLD)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self._live(), NEW, result.stdout)
        self.assertEqual(self._ups(), [f"up {OLD}", f"up {NEW}"])
        self.assertIn(f"healthy: {NEW}", result.stdout)

    def test_a_rollback_with_a_compose_error_comes_back(self) -> None:
        result = self._rollback(bad_up=OLD)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self._live(), NEW, result.stdout)


if __name__ == "__main__":
    unittest.main()
