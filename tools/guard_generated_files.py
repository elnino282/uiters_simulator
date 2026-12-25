#!/usr/bin/env python3
"""PreToolUse hook for Claude Code (.claude/settings.json) and Codex (.codex/hooks.json): refuses an edit of a file that
a tool generates (tools/generated_files.json) and names the command that rebuilds it.

    echo '{"tool_name":"Edit","tool_input":{"file_path":"<path>"}}' | python3 tools/guard_generated_files.py

Reads the hook's JSON on stdin. Claude Code sends the path in tool_input.file_path; Codex sends a patch in
tool_input.command. Exit 2 with the reason on stderr blocks the edit; anything else lets it through. It sees edits made
with the edit tools only, not files written by a shell command, so the generators keep working and CI's --check stays
the real test. Standard library only, Python 3.9+.
"""
from __future__ import annotations

from fnmatch import fnmatchcase
import json
from pathlib import Path
import re
import subprocess
import sys

LIST = "tools/generated_files.json"
PATCH_PATH = re.compile(r"^\*\*\* (?:Add File|Update File|Delete File|Move to): (.+?)\s*$", re.MULTILINE)


def edited_paths(event: dict) -> list[Path]:
    """The absolute paths an edit tool call touches."""
    tool_input = event.get("tool_input") or {}
    names = [tool_input[key] for key in ("file_path", "notebook_path") if tool_input.get(key)]
    if not names:
        names = PATCH_PATH.findall(str(tool_input.get("command") or ""))
    base = Path(event.get("cwd") or ".")
    return [(base / name.replace("\\", "/")).resolve() for name in names]


def repository_of(path: Path) -> Path | None:
    """The root of the checkout or worktree that holds the file: a session may edit another worktree than its own."""
    folder = path.parent
    while not folder.is_dir():
        folder = folder.parent
    found = subprocess.run(["git", "-C", str(folder), "rev-parse", "--show-toplevel"], capture_output=True, text=True)
    return Path(found.stdout.strip()).resolve() if found.returncode == 0 else None


def rebuild_command(root: Path, path: Path) -> str | None:
    """How to rebuild the file, or None when it is not generated."""
    listing = root / LIST
    if not listing.is_file():
        return None
    name = path.relative_to(root).as_posix()
    for entry in json.loads(listing.read_text(encoding="utf-8"))["generated"]:
        if any(fnmatchcase(name, pattern) for pattern in entry["paths"]):
            return entry["rebuild"]
    return None


def main() -> int:
    blocked = []
    for path in edited_paths(json.load(sys.stdin)):
        root = repository_of(path)
        command = rebuild_command(root, path) if root else None
        if command:
            blocked.append(f"{path.relative_to(root).as_posix()} is generated: change its source or tool, then run: {command}")
    if blocked:
        print("\n".join(blocked), file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
