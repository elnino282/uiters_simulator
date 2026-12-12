"""Offline repository/asset checks. Run with Python 3.11+ from any directory."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import sys
import xml.etree.ElementTree as ET

from PIL import Image
from jsonschema import Draft202012Validator

NAME = re.compile(r"[a-z][a-z0-9]*(?:_[a-z0-9]+)*")
LEGACY = {
    "game/assets/player/player_placeholder.svg": (64, 96),
}
REQUIRED = (
    "AGENTS.md", "README.md", "game/project.godot", "docs/GDD.md",
    "docs/ARCHITECTURE.md", "docs/art/STYLE_GUIDE.md", "docs/art/ASSET_PIPELINE.md",
    "docs/art/asset_manifest.schema.json", "docs/art/manifests/uit_gate.json",
    "game/references/.gdignore", "game/art_source/.gdignore",
    "tools/requirements-dev.in", "tools/requirements-dev.txt", "tools/godot_sqlite_bin.sha256",
    "tests/test_validate_repo.py",
    ".github/workflows/assets.yml", "game/export_presets.cfg",
)
# Both Web presets ship the same licence texts (audit LEGAL-01): "Web Hosted" once missed Be Vietnam Pro's.
WEB_PRESETS = ("Web", "Web Hosted")
LICENSE_FILE = re.compile(r"LICEN[CS]E|OFL|COPYING|NOTICE", re.IGNORECASE)
# SEC-L10: the godot-sqlite binaries (no build in the repository) must match their recorded SHA-256.
SQLITE_BIN = "game/addons/godot-sqlite/bin"
SQLITE_SUMS = "tools/godot_sqlite_bin.sha256"
SUM_LINE = re.compile(r"([0-9a-f]{64})  (\S.*)")
DIRECTORIES = ("game/assets", "game/scenes", "game/scripts", "game/data", "game/tests",
               "game/references", "game/art_source", "docs/art/manifests", "tools", "tests")


def checked_path(root: Path, value: str) -> Path:
    """Reject escapes, symlinks outside root and case mismatches on Windows too."""
    parts = PurePosixPath(value).parts
    if not parts or "\\" in value or ":" in value or value.startswith("/"):
        raise ValueError(f"invalid repository path: {value}")
    if any(part in (".", "..") for part in value.split("/")) or "/".join(parts) != value:
        raise ValueError(f"noncanonical repository path: {value}")
    path = root.joinpath(*parts)
    if not path.resolve().is_relative_to(root.resolve()):
        raise ValueError(f"path escapes repository: {value}")
    current = root
    for part in parts:
        if not current.is_dir() or part not in {entry.name for entry in current.iterdir()}:
            raise ValueError(f"missing file or wrong case: {value}")
        current /= part
    if not path.is_file():
        raise ValueError(f"not a file: {value}")
    return path


def preset_licenses(presets_text: str) -> dict[str, set[str]]:
    """The licence files in the include_filter of each export preset, by preset name."""
    found: dict[str, set[str]] = {}
    for block in re.split(r"^\[preset\.\d+\]$", presets_text, flags=re.MULTILINE)[1:]:
        name = re.search(r'^name="(.*)"$', block, re.MULTILINE)
        include = re.search(r'^include_filter="(.*)"$', block, re.MULTILINE)
        if name:
            entries = include.group(1).split(",") if include else []
            found[name.group(1)] = {entry.strip() for entry in entries if LICENSE_FILE.search(PurePosixPath(entry.strip()).name)}
    return found


def web_license_errors(root: Path) -> list[str]:
    licenses = preset_licenses((root / "game/export_presets.cfg").read_text(encoding="utf-8"))
    missing = [name for name in WEB_PRESETS if name not in licenses]
    if missing:
        return [f"game/export_presets.cfg: missing export preset {', '.join(missing)}"]
    first, *others = WEB_PRESETS
    errors = []
    for name in others:
        if licenses[name] != licenses[first]:
            differ = sorted(licenses[name] ^ licenses[first])
            errors.append(f"game/export_presets.cfg: licence files differ between {first!r} and {name!r}: {', '.join(differ)}")
    if not licenses[first]:
        errors.append(f"game/export_presets.cfg: {first!r} ships no licence file")
    return errors


def file_sha256(path: Path) -> str:
    """SHA-256 of a file as git stores it: a text file (no NUL byte) checked out with CRLF (Windows) counts as LF."""
    data = path.read_bytes()
    if b"\0" not in data:
        data = data.replace(b"\r\n", b"\n")
    return hashlib.sha256(data).hexdigest()


def sqlite_binary_errors(root: Path) -> list[str]:
    """Every file under SQLITE_BIN is listed in SQLITE_SUMS with its SHA-256, and every listed file is there."""
    try:
        lines = (root / SQLITE_SUMS).read_text(encoding="utf-8").splitlines()
    except OSError:
        return []  # Reported as a missing REQUIRED file.
    errors: list[str] = []
    listed: dict[str, str] = {}
    for number, line in enumerate(lines, 1):
        if not line.strip() or line.startswith("#"):
            continue
        match = SUM_LINE.fullmatch(line)
        if not match or not match.group(2).startswith(f"{SQLITE_BIN}/"):
            errors.append(f"{SQLITE_SUMS}:{number}: expected '<sha256>  {SQLITE_BIN}/<file>'")
            continue
        listed[match.group(2)] = match.group(1)
    folder = root / SQLITE_BIN
    present = {p.relative_to(root).as_posix() for p in folder.rglob("*") if p.is_file() and p.name != ".DS_Store"}
    errors.extend(f"{name}: not listed in {SQLITE_SUMS}" for name in sorted(present - listed.keys()))
    errors.extend(f"{name}: listed in {SQLITE_SUMS} but missing" for name in sorted(listed.keys() - present))
    errors.extend(f"{name}: SHA-256 differs from {SQLITE_SUMS}" for name in sorted(present & listed.keys())
                  if file_sha256(root / name) != listed[name])
    return errors


def check_dimensions(dim: dict) -> None:
    if dim["width"] % dim["frame_width"] or dim["height"] % dim["frame_height"]:
        raise ValueError("image dimensions must be divisible by frame dimensions")


def check_image(path: Path, dim: dict, transparency: bool, production: bool) -> None:
    check_dimensions(dim)
    if path.suffix == ".svg":
        if production:
            raise ValueError("new production exports must be PNG")
        element = ET.parse(path).getroot()
        size = (int(element.attrib["width"]), int(element.attrib["height"]))
        # SVG alpha requires rendering; intentionally not claimed by this utility.
    else:
        with Image.open(path) as image:
            if image.format != "PNG":
                raise ValueError("file content is not PNG")
            image.load()  # Decode all pixels, not only the header.
            size = image.size
            alpha = image.convert("RGBA").getchannel("A")
            has_alpha = "A" in image.getbands() or "transparency" in image.info
            has_transparent_pixels = alpha.getextrema()[0] < 255
            if transparency and not (has_alpha and has_transparent_pixels):
                raise ValueError("expected alpha with transparent pixels")
            if not transparency and has_transparent_pixels:
                raise ValueError("expected fully opaque image")
            if production and any(alpha.histogram()[1:255]):
                raise ValueError("production pixel art must use binary alpha (0/255)")
    if size != (dim["width"], dim["height"]):
        raise ValueError(f"dimensions {size} differ from manifest {(dim['width'], dim['height'])}")


def validate(root: Path) -> list[str]:
    errors: list[str] = []
    for name in REQUIRED:
        try:
            checked_path(root, name)
        except ValueError as error:
            errors.append(str(error))
    for name in DIRECTORIES:
        if not (root / name).is_dir():
            errors.append(f"missing directory: {name}")
    if (root / "game/export_presets.cfg").is_file():
        errors.extend(web_license_errors(root))
    errors.extend(sqlite_binary_errors(root))
    try:
        schema = json.loads((root / "docs/art/asset_manifest.schema.json").read_text(encoding="utf-8"))
        Draft202012Validator.check_schema(schema)
        validator = Draft202012Validator(schema)
    except Exception as error:
        return errors + [f"cannot load schema: {error}"]

    manifests: dict[str, dict] = {}
    registered: set[str] = set()
    for path in sorted((root / "docs/art/manifests").glob("*.json")):
        label = path.name
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
            issues = sorted(validator.iter_errors(data), key=lambda item: str(list(item.path)))
            if issues:
                errors.extend(f"{label}: {list(item.path)}: {item.message}" for item in issues)
                continue
            asset_id = data["asset_id"]
            if path.stem != asset_id or asset_id in manifests:
                raise ValueError("manifest filename must match unique asset_id")
            manifests[asset_id] = data
            check_dimensions(data["target"])
            for record in data["files"]:
                value = record["path"]
                image_path = checked_path(root, value)
                if not NAME.fullmatch(image_path.stem):
                    raise ValueError(f"image filename must be snake_case: {value}")
                production = record["role"] == "production"
                expected_dir = {"production": "game/assets/", "concept": "game/art_source/",
                                "reference": "game/references/"}[record["role"]]
                if not value.startswith(expected_dir):
                    raise ValueError(f"{record['role']} file must be under {expected_dir}")
                if value in registered:
                    raise ValueError(f"duplicate file registration: {value}; use depends_on for sharing")
                registered.add(value)
                check_image(image_path, record["dimensions"], record["transparency"], production)
                if production and record["dimensions"] != data["target"]:
                    raise ValueError(f"production dimensions differ from target: {value}")
            for value in data["integration"]:
                checked_path(root, value)
        except (ValueError, OSError, KeyError, ET.ParseError) as error:
            errors.append(f"{label}: {error}")

    # Check IDs and cycles independently of the file-processing order.
    visited: set[str] = set()
    active: set[str] = set()

    def visit(asset_id: str) -> None:
        if asset_id in active:
            errors.append(f"dependency cycle at {asset_id}")
            return
        if asset_id in visited:
            return
        active.add(asset_id)
        for dependency in manifests[asset_id]["depends_on"]:
            if dependency not in manifests:
                errors.append(f"{asset_id}: missing manifest dependency {dependency}")
            else:
                visit(dependency)
        active.remove(asset_id)
        visited.add(asset_id)

    for asset_id in manifests:
        visit(asset_id)
    for value, size in LEGACY.items():
        try:
            dim = dict(width=size[0], height=size[1], frame_width=16,
                       frame_height=24 if "player" in value else 16)
            check_image(checked_path(root, value), dim, False, False)
        except (ValueError, OSError, KeyError, ET.ParseError) as error:
            errors.append(f"{value}: {error}")
    for path in sorted((root / "game/assets").rglob("*")):
        if not path.is_file():
            continue
        if path.suffix.lower() in {".png", ".svg", ".jpg", ".jpeg", ".webp", ".gif", ".bmp"}:
            value = path.relative_to(root).as_posix()
            if value not in registered and value not in LEGACY:
                errors.append(f"unregistered runtime image: {value}")
    return errors


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    errors = validate(args.root.resolve())
    if errors:
        for error in errors:
            print(f"ERROR: {error}", file=sys.stderr)
        return 1
    print("Repository and assets valid (planned assets may have no artwork).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
