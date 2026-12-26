"""Checks for the admin page (PD-125): its files, its headers in deploy/Caddyfile, and how the stack serves it."""
from __future__ import annotations

from pathlib import Path
import re
import shutil
import subprocess
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

import admin_dev  # noqa: E402


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


class AdminPageTests(unittest.TestCase):
    def test_the_page_has_nothing_inline(self) -> None:
        html = read("game/web/admin/index.html")
        self.assertNotRegex(html, r"<style|\sstyle=|\son\w+=")
        # A module: as a plain script its open() would replace window.open, and Google's button could not open its popup.
        self.assertEqual(re.findall(r"<script([^>]*)>", html, re.IGNORECASE), [' src="admin.js" type="module"'])
        self.assertIn('name="robots" content="noindex"', html)

    def test_player_text_never_becomes_html(self) -> None:
        scripts = sorted((ROOT / "game/web/admin").glob("*.js"))
        self.assertEqual([path.name for path in scripts], ["admin.js", "charts.js", "dom.js", "lib.js", "numbers.js"])
        for path in scripts:
            script = path.read_text(encoding="utf-8")
            for risky in ("innerHTML", "outerHTML", "insertAdjacentHTML", "document.write", "eval(", "new Function", "localStorage", "document.cookie"):
                self.assertNotIn(risky, script)
            for module in re.findall(r"(?m)from '(.+?)';", script):
                self.assertTrue((path.parent / module).is_file(), f"{path.name} imports {module}")

    @unittest.skipUnless(shutil.which("node"), "the page's functions need Node.js")
    def test_the_functions_of_the_page(self) -> None:
        result = subprocess.run(["node", str(ROOT / "tests/web_admin.mjs"), str(ROOT / "game/web/admin/lib.js")],
                capture_output=True, text=True, encoding="utf-8", timeout=20)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_every_request_of_the_page_exists_on_the_server(self) -> None:
        script = read("game/web/admin/admin.js") + read("game/web/admin/numbers.js")
        server = read("game/scripts/net/server_admin.gd") + read("game/scripts/net/server_analytics.gd")
        paths = set(re.findall(r"(?:api|act|confirmed)\('(\w+)'", script)) | set(re.findall(r"change\('(question_\w+)'", script)) | {"mute", "ban"}
        self.assertGreater(len(paths), 20)
        self.assertLessEqual({"sign_out", "rename", "wipe_scores", "question_hide", "question_revert"}, paths)
        for path in paths:
            self.assertIn(f'"{path}"', server)
        # A lost answer of one of these leaves nothing in doubt.
        reads = re.search(r"const READS = \[(.*?)\]", script).group(1)
        for path in re.findall(r'"(\w+)": _', read("game/scripts/net/server_analytics.gd").split("func routes")[1].split("\n\n")[0]) + ["live"]:
            self.assertIn(f"'{path}'", reads)
            self.assertIn(path, paths)

    def test_every_audited_action_has_a_name(self) -> None:
        script = read("game/web/admin/admin.js")
        names = set(re.findall(r"(\w+): '", script.split("const ACTIONS = {")[1].split("};")[0]))
        server = read("game/scripts/net/server_admin.gd")
        used = set(re.findall(r'audited\(actor, "(\w+)"', server)) | set(re.findall(r'_publish\([^"]*"(\w+)"', server))
        used |= {"mute", "unmute", "ban", "unban", "question_hide", "question_show"}
        self.assertGreater(len(used), 10)
        self.assertEqual(used - names, set())

    def test_the_words_cover_the_game(self) -> None:
        script = read("game/web/admin/admin.js") + read("game/web/admin/dom.js")
        rules = read("game/scripts/net/admin_rules.gd").split("const METRICS := {")[1].split("\n}")[0]
        for word in re.findall(r'"(\w+)":', rules):
            self.assertRegex(script, rf"\b{word}: '")
        subjects = re.search(r"const SUBJECTS.*?= \[(.*?)\]", read("game/scripts/minigames/classroom/core/question_bank.gd")).group(1)
        named = script.split("const SUBJECTS = {")[1].split("};")[0]
        self.assertEqual(re.findall(r'&"(\w+)"', subjects), re.findall(r"(\w+): '", named))
        sources = read("game/scripts/progression/drl_rules.gd").split("const POINTS")[0]
        numbers = read("game/web/admin/numbers.js").split("const SOURCES = {")[1].split("};")[0]
        for source in re.findall(r'(?m)^const \w+ := "(\w+)"', sources):
            self.assertRegex(numbers, rf"\b{source}: '")
        reasons = read("game/scripts/net/account_lock.gd").split("const REASONS")[1].split("\n}")[0]
        shown = read("game/web/admin/lib.js").split("const LOCK_REASONS = {")[1].split("};")[0]
        self.assertEqual(re.findall(r'"(\w+)": "(.+)"', reasons), re.findall(r"(\w+): '(.+)'", shown))
        self.assertGreater(len(re.findall(r'"(\w+)": "(.+)"', reasons)), 3)
        kept = re.search(r"const KEEP_DAYS := (\d+)", read("game/scripts/net/server_activity.gd")).group(1)
        self.assertIn(f"export const KEPT_DAYS = {kept};", read("game/web/admin/lib.js"))


class AdminServingTests(unittest.TestCase):
    def setUp(self) -> None:
        self.site = admin_dev.admin_site(read("deploy/Caddyfile"))
        self.headers = admin_dev.page_headers(read("deploy/Caddyfile"))

    def test_the_policy_opens_only_google_sign_in(self) -> None:
        policy = self.headers["Content-Security-Policy"]
        self.assertTrue(policy.startswith("default-src 'none';"))
        # Only styles may be inline: Google's script writes its button's CSS into the page.
        self.assertEqual(policy.count("unsafe"), 1)
        self.assertIn("style-src 'self' 'unsafe-inline' ", policy)
        self.assertIn("script-src 'self' https://accounts.google.com/gsi/client;", policy)
        self.assertEqual({url for url in re.findall(r"https://\S+?(?=[ ;])", policy)},
                {"https://accounts.google.com/gsi/client", "https://accounts.google.com/gsi/style", "https://accounts.google.com/gsi/"})
        for part in ("frame-ancestors 'none'", "form-action 'none'", "base-uri 'none'"):
            self.assertIn(part, policy)
        self.assertEqual(self.headers["Cache-Control"], "no-store")
        self.assertEqual(self.headers["Cross-Origin-Opener-Policy"], "same-origin-allow-popups")

    def test_the_site_writes_no_access_log(self) -> None:
        self.assertNotRegex(self.site, r"(?m)^\s*log\b")
        self.assertIn("request>headers>Cf-Access-Jwt-Assertion delete", read("deploy/Caddyfile"))

    def test_the_ports_agree_and_none_is_published(self) -> None:
        compose = read("deploy/compose.yaml")
        self.assertIn('"--admin-port", "9083"', compose)
        self.assertIn("reverse_proxy server:9083", self.site)
        self.assertEqual(re.findall(r'- "(127[^"]*)"', compose), ["127.0.0.1:${UITERS_HTTP_PORT:-8080}:80"])
        self.assertIn("./current/admin:/srv-admin:ro", compose)

    def test_the_release_and_the_settings_are_complete(self) -> None:
        build = read("deploy/build.sh")
        for path in sorted((ROOT / "game/web/admin").iterdir()):
            self.assertIn(f"game/web/admin/{path.name}", build)
        for name in ("ADMIN_GOOGLE_CLIENT_ID", "ADMIN_ORIGIN", "ADMIN_GOOGLE_SUB_HASHES"):
            self.assertIn(f"{name}: ${{{name}:-}}", read("deploy/compose.yaml"))
            self.assertRegex(read("deploy/.env.example"), rf"(?m)^{name}=")
            self.assertIn(name, read("game/scripts/net/net_config.gd"))


if __name__ == "__main__":
    unittest.main()
