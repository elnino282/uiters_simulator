"""PD-126: the game server's second address (deploy/play) and the client's settings name the same hosts."""
import json
from pathlib import Path
import re
import shutil
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
PLAY = ROOT / "deploy/play"


class PlayProxyTests(unittest.TestCase):
    def test_leads_to_the_public_server(self):
        project = (ROOT / "game/project.godot").read_text(encoding="utf-8")
        own = re.search(r'^network/fast_url_of="wss://([^/"]+)/ws"$', project, re.M).group(1)
        self.assertIn(f'network/server_url.android_hosted="wss://{own}/ws"', project)
        self.assertIn(f"const GAME = 'https://{own}';", (PLAY / "_worker.js").read_text(encoding="utf-8"))
        second = re.search(r'^network/fast_url="wss://([^/"]+)/ws"$', project, re.M).group(1)
        self.assertNotEqual(second, own)

    def test_only_the_socket_runs_the_function(self):
        routes = json.loads((PLAY / "_routes.json").read_text(encoding="utf-8"))
        self.assertEqual((routes["include"], routes["exclude"]), (["/ws"], []))

    @unittest.skipUnless(shutil.which("node"), "Function simulation needs Node.js with fetch")
    def test_function(self):
        result = subprocess.run(["node", str(ROOT / "tests/web_play.mjs"), str(PLAY / "_worker.js")],
                                capture_output=True, text=True, encoding="utf-8", timeout=20)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
