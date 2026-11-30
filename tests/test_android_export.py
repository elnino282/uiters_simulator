"""Static checks for native Android project settings and export preset configuration."""
from __future__ import annotations

from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]


def _read_android_preset_sections(text: str) -> tuple[dict[str, str], dict[str, str]]:
    preset: dict[str, str] = {}
    options: dict[str, str] = {}
    section = ""
    for raw in text.splitlines():
        line = raw.strip()
        if not line or line.startswith(";"):
            continue
        if line.startswith("[") and line.endswith("]"):
            section = line[1:-1]
            continue
        if "=" not in line:
            continue
        key, value = line.split("=", 1)
        if section == "preset.4":
            preset[key] = value
        elif section == "preset.4.options":
            options[key] = value
    return preset, options


class AndroidExportTests(unittest.TestCase):
    def test_android_preset_configured_without_secrets(self) -> None:
        text = (ROOT / "game/export_presets.cfg").read_text(encoding="utf-8")
        preset, options = _read_android_preset_sections(text)
        self.assertEqual(preset.get("name"), '"Android"')
        self.assertEqual(preset.get("platform"), '"Android"')
        self.assertEqual(preset.get("script_export_mode"), "2")
        self.assertIn("addons/godot-sqlite/*", preset.get("exclude_filter", ""))
        self.assertIn("assets/ui/font/OFL.txt", preset.get("include_filter", ""))
        self.assertIn("assets/ui/font/BE_VIETNAM_PRO_OFL.txt", preset.get("include_filter", ""))
        self.assertIn("data/campus_3d/*.json", preset.get("include_filter", ""))
        self.assertIn("data/minigames/badminton/*.json", preset.get("include_filter", ""))

        self.assertEqual(options.get("permissions/internet"), "true")
        self.assertEqual(options.get("architectures/arm64-v8a"), "true")
        self.assertEqual(options.get("screen/immersive_mode"), "true")
        self.assertEqual(options.get("gradle_build/use_gradle_build"), "false")
        self.assertEqual(options.get("package/unique_name"), '"com.uiters.simulator"')

        for forbidden in (
            "keystore/debug",
            "keystore/debug_password",
            "keystore/release",
            "keystore/release_password",
        ):
            self.assertNotIn(forbidden, options)

    def test_project_godot_mobile_settings(self) -> None:
        godot = (ROOT / "game/project.godot").read_text(encoding="utf-8")
        self.assertIn("textures/vram_compression/import_etc2_astc=true", godot)
        self.assertIn("window/handheld/orientation=4", godot)
        self.assertIn("window/energy_saving/keep_screen_on.mobile=true", godot)
        self.assertIn('network/server_url="ws://127.0.0.1:9080"', godot)
        self.assertIn('network/server_url.android_hosted="wss://uiters.vinci-048.tech/ws"', godot)


if __name__ == "__main__":
    unittest.main()
