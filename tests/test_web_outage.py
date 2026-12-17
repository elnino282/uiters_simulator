"""PD-117: the Cloudflare and hosted Web responses must work without the VPS."""
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from deploy.build_outage import ROOT, WEB, build_worker, embed_screen, outage_page


class OutageTests(unittest.TestCase):
    def test_maintenance_copy_and_mobile_rotation(self):
        page = outage_page()
        self.assertIn("Máy chủ UITERS đang bảo trì</span><br>Bạn vui lòng thông cảm nhé!", page)
        shell = (WEB / "shell.html").read_text(encoding="utf-8")
        portrait_rule = next(line for line in shell.splitlines() if line.startswith("@media (orientation: portrait)"))
        self.assertIn(portrait_rule, page)
        self.assertIn("Xoay ngang điện thoại", page)
        self.assertIn("#outage .dialogue { display: none; }", page.split(portrait_rule)[1])

    def test_screen_is_self_contained(self):
        page = outage_page()
        self.assertEqual(page.count("data:image/png;base64,"), 2)
        self.assertNotIn("../assets", page)
        self.assertNotIn("https://", page)
        self.assertNotIn("<button", page)
        self.assertIn("location.reload()", page)

    def test_embed_in_release_before_compression(self):
        build = (ROOT / "deploy/build.sh").read_text(encoding="utf-8")
        step = 'deploy/build_outage.py --embed "$stage/web/index.html"'
        self.assertLess(build.index(step), build.index("== precompress"))
        with tempfile.TemporaryDirectory() as folder:
            index = Path(folder) / "index.html"
            shutil.copyfile(WEB / "shell.html", index)
            embed_screen(index)
            html = index.read_text(encoding="utf-8")
            template = html.split('<template id="uiters-outage">')[1].split("</template>")[0]
            self.assertIn('id="outage-reason"', template)
            self.assertIn("location.reload()", template)
            self.assertNotIn("#outage button", html)
            self.assertEqual(template.count("data:image/png;base64,"), 2)
            self.assertEqual(html.count("<title>"), 1)
            with self.assertRaises(ValueError):
                embed_screen(index)

    @unittest.skipUnless(shutil.which("node"), "Worker simulation needs Node.js with fetch")
    def test_worker(self):
        with tempfile.TemporaryDirectory() as folder:
            worker = Path(folder) / "worker.mjs"
            build_worker(worker)
            result = subprocess.run(["node", str(ROOT / "tests/web_outage.mjs"), str(worker)],
                                    capture_output=True, text=True, encoding="utf-8", timeout=20)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
