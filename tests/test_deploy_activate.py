"""deploy/remote/activate.sh and rollback.sh with stand-ins for docker, curl, crontab and sleep: a release that fails goes
back to the one that was live; players online are told a minute ahead and matches under way may end (OPS-03); a failed
Cloudflare purge still goes live; only the server and Caddy are recreated, cloudflared keeps running, and the outage is
logged (NET-08). deploy/version_web.sh: the Web files carry the version in their names (OPS-01).

The VPS scripts need GNU tools (flock, mv -T, find -printf) and bash 4, so ActivateTests runs on Linux only (CI). On a Mac:
  docker run --rm -v "$PWD":/repo:ro -w /repo python:3.12-slim-bookworm python -B -m unittest tests.test_deploy_activate -v
"""
from __future__ import annotations

import json
import os
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile
import time
import unittest

ROOT = Path(__file__).resolve().parents[1]
# Named as deploy/deploy.sh names a release (<UTC timestamp>-<short commit>[-dirty]); the scripts refuse other names.
OLD = "20260101T000000Z-0123abc"
NEW = "20260102T000000Z-4567def-dirty"

# BAD_UP: releases whose `docker compose up` fails. BAD_HEALTH: releases whose containers never get healthy.
# Every `up` is kept in "$CALLS.compose" as "<live release> <arguments>"; the one that recreates the server adds
# "up <release>" to "$CALLS".
# A notice to the players still there when the stack is recreated is kept as "$CALLS.notice".
DOCKER = """#!/usr/bin/env bash
live="$(basename "$(readlink "$UITERS_APP_DIR/current")")"
case "$*" in
	*" up "*)
		echo "$live $*" >> "$CALLS.compose"
		[[ "$*" == *"--force-recreate --no-deps server" ]] || exit 0
		echo "up $live" >> "$CALLS"
		cp "$UITERS_APP_DIR/data/maintenance.json" "$CALLS.notice" 2>/dev/null || true
		[[ " $BAD_UP " != *" $live "* ]] || { echo "compose error" >&2; exit 1; } ;;
	*" ps "*) echo container ;;
	inspect*) if [[ " $BAD_HEALTH " == *" $live "* ]]; then echo unhealthy; else echo healthy; fi ;;
esac
"""
# Every call's arguments go to "$CALLS.curl"; what a `-H @-` call reads on stdin goes to "$CALLS.curl_stdin".
CURL = """#!/usr/bin/env bash
echo "$*" >> "$CALLS.curl"
[[ " $* " != *" @- "* ]] || cat >> "$CALLS.curl_stdin"
for arg in "$@"; do
	case "$arg" in
		*/VERSION) basename "$(readlink "$UITERS_APP_DIR/current")" ;;
		*/ws) printf 101 ;;
		*/purge_cache) echo '{"success":false,"errors":[{"code":10000,"message":"Authentication error"}]}' ;;
		*/) echo '<canvas id="canvas">' ;;
	esac
done
"""
# ZSTD_FAILS: compression fails after writing part of the archive.
ZSTD = """#!/usr/bin/env bash
[[ -z "$ZSTD_FAILS" ]] || { echo partial > "${@: -1}.zst"; exit 1; }
"""
CRONTAB = '#!/usr/bin/env bash\n[[ "$1" != - ]] || cat > /dev/null\n'
SLEEP = '#!/usr/bin/env bash\necho "$1" >> "$CALLS.sleeps"\n'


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
        for name, body in {"docker": DOCKER, "curl": CURL, "crontab": CRONTAB, "sleep": SLEEP, "zstd": ZSTD}.items():
            script = self.bin / name
            script.write_text(body, encoding="utf-8")
            script.chmod(0o755)

    def _activate(self, bad_up: str = "", bad_health: str = "") -> subprocess.CompletedProcess[str]:
        return self._run("activate.sh", NEW, bad_up=bad_up, bad_health=bad_health)

    def _run(self, script: str, *args: str, bad_up: str = "", bad_health: str = "",
             extra_env: dict[str, str] | None = None) -> subprocess.CompletedProcess[str]:
        env = os.environ | {"PATH": f"{self.bin}:{os.environ['PATH']}", "UITERS_APP_DIR": str(self.app),
                            "CALLS": str(self.calls), "BAD_UP": bad_up, "BAD_HEALTH": bad_health} | (extra_env or {})
        return subprocess.run(["bash", str(ROOT / "deploy/remote" / script), *args], env=env, text=True,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60, check=False)

    def _live(self) -> str:
        return os.path.basename(os.readlink(self.app / "current"))

    def _ups(self) -> list[str]:
        return self.calls.read_text(encoding="utf-8").split("\n")[:-1]

    def _status(self, online: int, matches: int = 0, lessons: int = 0, age: int = 0) -> None:
        """data/status.json as the server writes it (ServerMaintenance), `age` seconds old."""
        (self.app / "data").mkdir(exist_ok=True)
        (self.app / "data" / "status.json").write_text(json.dumps(
            {"at": int(time.time()) - age, "lessons": lessons, "matches": matches, "online": online},
            separators=(",", ":")), encoding="utf-8")

    def _sleeps(self) -> list[str]:
        path = Path(f"{self.calls}.sleeps")
        return path.read_text(encoding="utf-8").split() if path.exists() else []

    def _notice_at_up(self) -> dict | None:
        path = Path(f"{self.calls}.notice")
        return json.loads(path.read_text(encoding="utf-8")) if path.exists() else None

    def test_a_good_release_goes_live(self) -> None:
        result = self._activate()
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertEqual(self._live(), NEW)
        self.assertEqual(self._ups(), [f"up {NEW}"])
        self.assertIn("no recent status from a live server", result.stdout)
        self.assertEqual(self._sleeps(), [])

    def test_players_online_are_told_a_minute_ahead(self) -> None:
        self._status(online=2)
        before = int(time.time())
        result = self._activate()
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertEqual(self._live(), NEW)
        notice = self._notice_at_up()
        self.assertIsNotNone(notice, "the notice is written before the stack is recreated")
        # The server reads the file every 5 s, so the wait is 5 s longer than the minute each player is told ahead.
        self.assertTrue(before + 65 <= notice["at"] <= int(time.time()) + 65, notice)
        self.assertIn("tải lại trang", notice["text"])
        self.assertEqual(self._sleeps(), ["65"])
        self.assertFalse((self.app / "data" / "maintenance.json").exists(), "the notice is removed afterwards")

    def test_matches_under_way_may_end_first(self) -> None:
        self._status(online=2, matches=1, lessons=1)
        result = self._run("activate.sh", NEW, extra_env={"UITERS_MATCH_WAIT": "15"})
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertEqual(self._sleeps(), ["65", "5", "5", "5"])
        self.assertIn("waiting for 1 match(es) and 1 lesson(s) to end", result.stdout)
        self.assertIn("still under way after 15s: going on", result.stdout)
        self.assertEqual(self._live(), NEW)

    def test_nobody_online_or_an_old_status_means_no_notice(self) -> None:
        for status in ({"online": 0}, {"online": 3, "age": 600}):
            with self.subTest(**status):
                self._status(**status)
                Path(f"{self.calls}.sleeps").unlink(missing_ok=True)
                result = self._activate()
                self.assertEqual(result.returncode, 0, result.stdout)
                self.assertEqual(self._sleeps(), [])
                self.assertIsNone(self._notice_at_up())

    def test_a_failed_cache_purge_still_goes_live(self) -> None:
        (self.app / ".env").write_text("CF_ZONE_ID=zone\nCF_PURGE_TOKEN=wrong\n", encoding="utf-8")
        result = self._activate()
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertEqual(self._live(), NEW)
        self.assertIn("WARNING: Cloudflare cache purge FAILED", result.stdout)
        self.assertIn("Authentication error", result.stdout)
        self.assertNotIn("wrong", result.stdout, "the token is never logged")
        self.assertNotIn("wrong", Path(f"{self.calls}.curl").read_text(encoding="utf-8"), "nor in curl's arguments")
        self.assertEqual(Path(f"{self.calls}.curl_stdin").read_text(encoding="utf-8"), "Authorization: Bearer wrong\n")

    def test_data_and_backups_are_private(self) -> None:
        (self.app / "data").mkdir()
        (self.app / "data").chmod(0o755)
        result = self._activate()
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertEqual((self.app / "backups").stat().st_mode & 0o777, 0o700)
        if os.getuid() == 1000:
            self.assertEqual((self.app / "data").stat().st_mode & 0o777, 0o700)
        else:
            # The server (UID 1000) could not write a data/ it does not own: its permissions stay.
            self.assertEqual((self.app / "data").stat().st_mode & 0o777, 0o755)
            self.assertIn("not the server's 1000", result.stdout)

    def test_only_a_release_name_is_accepted(self) -> None:
        for name in ("../../etc", "20260101T000000Z-0123abc/../x", "old", "-h"):
            with self.subTest(name=name):
                result = self._run("rollback.sh", name)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("not a release name", result.stdout)
                result = self._run("activate.sh", name)
                self.assertIn("not a release name", result.stdout)
        self.assertFalse(self.calls.exists(), "nothing was recreated")
        self.assertEqual(self._live(), OLD)

    def test_a_restore_takes_only_a_backup_in_backups(self) -> None:
        (self.app / "backups").mkdir()
        (self.app / "data").mkdir()
        (self.app / "data" / "uiters-20260101T000000Z-x.db.zst").write_text("x", encoding="utf-8")
        (self.app / "backups" / "uiters-20260101T000000Z-link.db.zst").symlink_to("../data/uiters.db")
        for arg, why in (("../data/uiters.db", "not a backup name"),
                         (str(self.app / "data" / "uiters-20260101T000000Z-x.db.zst"), "is not in"),
                         ("../data/uiters-20260101T000000Z-x.db.zst", "is not in"),
                         ("uiters-20260101T000000Z-missing.db.zst", "no backup"),
                         ("uiters-20260101T000000Z-link.db.zst", "no backup")):
            with self.subTest(arg=arg):
                result = self._run("restore.sh", arg)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn(why, result.stdout)
        self.assertFalse(Path(f"{self.calls}.compose").exists())

    def test_a_failed_backup_leaves_no_copy_behind(self) -> None:
        (self.app / "data").mkdir()
        sqlite3.connect(self.app / "data" / "uiters.db").execute("create table t (x)").connection.commit()
        result = self._run("backup.sh", "manual", extra_env={"ZSTD_FAILS": "1"})
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(list((self.app / "backups").iterdir()), [], result.stdout)
        self.assertNotEqual(self._run("backup.sh", "../x").returncode, 0, "a label is a plain word")

    def test_only_the_server_and_caddy_are_recreated(self) -> None:
        result = self._activate()
        self.assertEqual(result.returncode, 0, result.stdout)
        ups = Path(f"{self.calls}.compose").read_text(encoding="utf-8").splitlines()
        recreated = [up for up in ups if "--force-recreate" in up]
        self.assertEqual(len(recreated), 2, ups)
        self.assertTrue(recreated[0].endswith(" up -d --force-recreate --no-deps server"), recreated)
        self.assertTrue(recreated[1].endswith(" up -d --force-recreate --no-deps caddy"), "the Web build comes second")
        self.assertTrue(any(up.endswith(" up -d --remove-orphans") for up in ups), "what is not running is started")
        self.assertNotIn("cloudflared", "\n".join(ups), "the tunnel keeps running")
        self.assertRegex(result.stdout, rf"outage: \d+s from stopping the server to {NEW} healthy")

    def test_the_web_build_waits_for_a_healthy_server(self) -> None:
        result = self._activate(bad_health=NEW)
        self.assertNotEqual(result.returncode, 0)
        ups = Path(f"{self.calls}.compose").read_text(encoding="utf-8").splitlines()
        caddy = [up.split(" ", 1)[0] for up in ups if up.endswith(" --force-recreate --no-deps caddy")]
        self.assertEqual(caddy, [OLD], "Caddy is not recreated for a server that never gets healthy")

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


class ComposeFileTests(unittest.TestCase):
    def test_health_is_checked_every_second_while_starting(self) -> None:
        compose = (ROOT / "deploy/compose.yaml").read_text(encoding="utf-8")
        for service in ("server", "caddy"):
            block = compose.split(f"\n  {service}:\n", 1)[1].split("\n\n", 1)[0]
            self.assertIn("start_interval: 1s", block, service)


# The parts of a "Web Hosted" export that matter here (Godot 4.7.2's page and file names).
EXPORT_HTML = """<link id="-gd-engine-icon" rel="icon" type="image/png" href="index.icon.png" />
<link rel="apple-touch-icon" href="index.apple-touch-icon.png"/>
<img id="status-splash" src="index.png" alt="">
<script src="index.js"></script>
<script>
const GODOT_CONFIG = {"args":[],"executable":"index","fileSizes":{"index.pck":11,"index.wasm":22},"godotPoolSize":4};
// The engine's loader script (index.js) did not arrive
</script>
"""
EXPORT_FILES = ["index.wasm", "index.pck", "index.js", "index.audio.worklet.js", "index.audio.position.worklet.js",
                "index.png", "index.icon.png", "index.apple-touch-icon.png"]


class VersionWebTests(unittest.TestCase):
    def setUp(self) -> None:
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.web = Path(temp.name)
        (self.web / "index.html").write_text(EXPORT_HTML, encoding="utf-8")
        for name in EXPORT_FILES:
            (self.web / name).write_text(name, encoding="utf-8")

    def _run(self, ver: str) -> subprocess.CompletedProcess[str]:
        return subprocess.run(["bash", str(ROOT / "deploy/version_web.sh"), str(self.web), ver], text=True,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=30, check=False)

    def test_the_page_loads_files_named_by_version(self) -> None:
        ver = "20261211T120000Z-abc1234"
        result = self._run(ver)
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertEqual(sorted(p.name for p in self.web.iterdir()),
                         sorted(["index.html"] + [f"index.{ver}.{name[len('index.'):]}" for name in EXPORT_FILES]))
        self.assertEqual((self.web / f"index.{ver}.wasm").read_text(encoding="utf-8"), "index.wasm")
        html = (self.web / "index.html").read_text(encoding="utf-8")
        self.assertIn(f'"executable":"index.{ver}"', html)
        self.assertIn(f'"fileSizes":{{"index.{ver}.pck":11,"index.{ver}.wasm":22}}', html)
        self.assertIn(f'<script src="index.{ver}.js"></script>', html)
        self.assertIn(f'href="index.{ver}.icon.png"', html)
        self.assertIn(f'href="index.{ver}.apple-touch-icon.png"', html)
        self.assertIn(f'src="index.{ver}.png"', html)
        self.assertIn("loader script (index.js) did not arrive", html, "only quoted file names change")

    def test_an_unsafe_version_or_an_unknown_page_stops_the_build(self) -> None:
        self.assertNotEqual(self._run("1.0/../x").returncode, 0)
        self.assertNotEqual(self._run("a b").returncode, 0)
        (self.web / "index.html").write_text("<html></html>", encoding="utf-8")
        self.assertNotEqual(self._run("v1").returncode, 0)

    def test_build_versions_the_files_before_compressing_them(self) -> None:
        build = (ROOT / "deploy/build.sh").read_text(encoding="utf-8")
        self.assertIn('bash deploy/version_web.sh "$stage/web" "$ver"', build)
        self.assertLess(build.index("deploy/version_web.sh \"$stage"), build.index("== precompress"))


if __name__ == "__main__":
    unittest.main()
