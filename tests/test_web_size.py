"""PX-47: the size of the first load has a budget, and the loading screen tells the truth about it."""
from __future__ import annotations

import contextlib
import gzip
import io
import json
from pathlib import Path
import random
import shutil
import subprocess
import tempfile
import unittest
from unittest import mock

from deploy import web_size

ROOT = Path(__file__).resolve().parents[1]
SHELL = ROOT / "game/web/shell.html"
# The music and ambience the packs carry as Ogg Vorbis, which nothing on the way makes smaller: two thirds of the Web pack.
# The files of 2026-12-22 (10.01 MB) plus 0.4 MB. New music has to make room, or this number grows on purpose.
OGG_BUDGET = 10_400_000


class WebSizeTests(unittest.TestCase):
    def setUp(self) -> None:
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.web = Path(temp.name)
        # The pack: music that does not shrink, then as much text that does.
        for name, content in (("wasm", bytes(20_000)), ("pck", random.Random(1).randbytes(100_000) + bytes(100_000)), ("js", b"js")):
            (self.web / f"index.v1.{name}").write_bytes(content)
            (self.web / f"index.v1.{name}.br").write_bytes(content[:100])
            (self.web / f"index.v1.{name}.gz").write_bytes(gzip.compress(content, mtime=0))
        self.gzip = sum(path.stat().st_size for path in self.web.glob("*.gz"))
        self.br = sum(path.stat().st_size for path in self.web.glob("*.br"))
        # The engine's other scripts and a pack the game fetches later (PD-121) are not part of the first load.
        (self.web / "index.v1.audio.worklet.js").write_bytes(b"x")
        (self.web / "index.v1.campus_audio.pck").write_bytes(b"x")

    def _run(self, budget: dict[str, int]) -> tuple[int, str]:
        """Exit code and error text of the tool on a freshly exported page."""
        shutil.copyfile(SHELL, self.web / "index.html")
        err = io.StringIO()
        with mock.patch.object(web_size, "BUDGET", budget), contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(err):
            code = web_size.main([str(self.web)])
        return code, err.getvalue()

    def test_the_page_learns_what_the_server_sends(self) -> None:
        self.assertEqual(self._run({"br": self.br, "gzip": self.gzip})[0], 0)
        html = (self.web / "index.html").read_text(encoding="utf-8")
        call = html.split("window.uitersDownload.watch(GODOT_CONFIG.fileSizes, ")[1].split(", showLoadFailure);\n")[0]
        files = json.loads(call)
        self.assertEqual(set(files), {"index.v1.wasm", "index.v1.pck"})
        pack = files["index.v1.pck"]
        self.assertEqual((pack["br"], pack["gzip"]), (100, (self.web / "index.v1.pck.gz").stat().st_size))
        self.assertEqual((len(pack["curve"]), pack["curve"][-1]), (web_size.POINTS, 1.0))
        self.assertEqual(pack["curve"], sorted(pack["curve"]))
        self.assertAlmostEqual(pack["curve"][4], 0.5, delta=0.05, msg="a quarter unpacked is half of the music")
        self.assertGreater(pack["curve"][9], 0.97, "the music is unpacked: nearly all has arrived")
        with self.assertRaises(ValueError):
            web_size.embed(self.web, {})

    def test_a_first_load_over_the_budget_stops_the_build(self) -> None:
        code, err = self._run({"br": self.br - 1, "gzip": self.gzip})
        self.assertEqual(code, 1)
        self.assertIn("(br)", err)

    def test_a_build_without_brotli_is_held_to_gzip(self) -> None:
        # CI's web-export job (UITERS_NO_BROTLI=1).
        for path in self.web.glob("*.br"):
            path.unlink()
        self.assertEqual(self._run({"br": 1, "gzip": self.gzip})[0], 0)
        self.assertEqual(self._run({"br": 1, "gzip": self.gzip - 1})[0], 1)
        # A file that was not compressed cannot be held to anything.
        (self.web / "index.v1.pck.gz").unlink()
        with self.assertRaises(ValueError):
            self._run({"br": 1, "gzip": self.gzip})

    def test_build_measures_every_release_between_its_two_compressions(self) -> None:
        build = (ROOT / "deploy/build.sh").read_text(encoding="utf-8")
        engine = build.index('precompress "$stage"/web/*.{wasm,js} "$stage/web/index.$ver.pck"')
        size = build.index('deploy/web_size.py "$stage/web"')
        self.assertLess(build.index("deploy/version_web.sh \"$stage"), engine, "the sizes are kept under the final names")
        self.assertLess(engine, size)
        self.assertLess(size, build.index('precompress "$stage"/web/*.html'), "the compressed page has the sizes too")

    def test_the_music_the_pack_carries_has_a_budget(self) -> None:
        # Known before an export, in the pull request that adds the file.
        files = list((ROOT / "game/assets").rglob("*.ogg"))
        self.assertGreater(len(files), 10)
        total = sum(path.stat().st_size for path in files)
        self.assertLessEqual(total, OGG_BUDGET, f"{total / 1e6:.2f} MB of Ogg files")

    def test_long_music_is_compressed(self) -> None:
        # The classroom's beds are Ogg; a long loop that stays WAV is a match's, which plays as a browser sample.
        audio = ROOT / "game/assets/audio"
        long_wavs = {path.relative_to(audio).as_posix() for path in audio.rglob("*.wav") if path.stat().st_size > 400_000}
        self.assertEqual(long_wavs, {"basketball/music_loop.wav"})

    def test_web_presets_leave_the_scripts_to_the_server_to_compress(self) -> None:
        # Mode 2 compresses each script by itself, and brotli then gains nothing on them: mode 1 saves 0.9 MB of traffic.
        presets = (ROOT / "game/export_presets.cfg").read_text(encoding="utf-8")
        for name in ("Web", "Web Hosted"):
            block = presets.split(f'\nname="{name}"\n')[1].split("\n[")[0]
            self.assertIn("\nscript_export_mode=1", block, name)

    def test_loading_screen_has_a_verified_line(self) -> None:
        html = SHELL.read_text(encoding="utf-8")
        self.assertIn("sinh viên UIT phải đeo thẻ sinh viên", html.split('id="uiters-opening-fact"')[1].split("</div>")[0])
        self.assertIn("students must wear the student card on campus",
                      (ROOT / "docs/CAMPUS_REFERENCE.md").read_text(encoding="utf-8"))

    @unittest.skipUnless(shutil.which("node"), "The page's script runs in Node.js")
    def test_download_progress(self) -> None:
        result = subprocess.run(["node", str(ROOT / "tests/web_download.mjs"), str(SHELL)],
                                capture_output=True, text=True, encoding="utf-8", timeout=20)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()
