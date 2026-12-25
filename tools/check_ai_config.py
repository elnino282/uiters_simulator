#!/usr/bin/env python3
"""Checks the instructions and configuration that AI agents load (docs/AI_WORKFLOW.md).

    python tools/check_ai_config.py

- AGENTS.md is short enough and CLAUDE.md imports it;
- each tracked skill has a name, a description and a link in .agents/skills for Codex, and AGENTS.md names it;
- each subagent is read-only and has its Codex counterpart;
- the paths and links named in the agent files and the entry documents exist;
- tools/generated_files.json matches tracked files and existing tools, and the guard hook blocks and lets through what it
  should, for both Claude Code and Codex input.

Standard library only, Python 3.11+ (tomllib).
"""
from __future__ import annotations

from fnmatch import fnmatchcase
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tomllib

ROOT = Path(__file__).resolve().parents[1]
MAX_AGENTS_LINES = 200
PORTABLE_KEYS = {"name", "description", "license", "compatibility", "metadata", "allowed-tools"}  # Agent Skills spec
READ_ONLY_TOOLS = {"Read", "Grep", "Glob"}
ENTRY_DOCS = ("AGENTS.md", "CLAUDE.md", "docs/README.md", "docs/PRODUCT.md", "docs/DESIGN.md", "docs/SECURITY.md",
              "docs/LESSONS.md", "docs/AI_WORKFLOW.md")
LINK = re.compile(r"\]\(([^)#\s]+)(?:#[^)]*)?\)")
CODE = re.compile(r"`([^`\s]+)`")
# Folders a backticked path may be relative to, besides the repository root.
BASES = ("", "docs", "game", "game/scripts/net")
# Named on purpose although they are not tracked files.
NOT_TRACKED = {"game/.godot/exported", ".tmp/review.diff", "test-results", "test-results/summary.md"}


def git_files() -> list[str]:
    out = subprocess.run(["git", "ls-files", "--cached", "--others", "--exclude-standard"], cwd=ROOT, check=True,
                         capture_output=True, encoding="utf-8").stdout
    return out.splitlines()


def frontmatter(path: Path) -> dict[str, str]:
    """The `key: value` lines between the first two ---; the files here use no nested YAML."""
    lines = path.read_text(encoding="utf-8").splitlines()
    if not lines or lines[0] != "---" or "---" not in lines[1:]:
        return {}
    block = lines[1:lines.index("---", 1)]
    return {key.strip(): value.strip() for key, _, value in (line.partition(":") for line in block)}


def check_rules(errors: list[str]) -> None:
    lines = len((ROOT / "AGENTS.md").read_text(encoding="utf-8").splitlines())
    if lines > MAX_AGENTS_LINES:
        errors.append(f"AGENTS.md has {lines} lines, more than {MAX_AGENTS_LINES}: move detail to a skill or document")
    if "@AGENTS.md" not in (ROOT / "CLAUDE.md").read_text(encoding="utf-8").splitlines():
        errors.append("CLAUDE.md does not import @AGENTS.md")


def check_skills(files: list[str], errors: list[str]) -> list[str]:
    rules = (ROOT / "AGENTS.md").read_text(encoding="utf-8")
    names = [name.split("/")[2] for name in files if re.fullmatch(r"\.claude/skills/[^/]+/SKILL\.md", name)]
    for name in names:
        fields = frontmatter(ROOT / ".claude/skills" / name / "SKILL.md")
        if fields.get("name") != name:
            errors.append(f"skill {name}: the name field is {fields.get('name')!r}")
        if not 0 < len(fields.get("description", "")) <= 1024:
            errors.append(f"skill {name}: the description needs 1 to 1024 characters")
        if extra := set(fields) - PORTABLE_KEYS:
            print(f"note: skill {name} uses fields that Codex ignores: {', '.join(sorted(extra))}")
        link = ROOT / ".agents/skills" / name
        if not link.exists() or link.resolve() != (ROOT / ".claude/skills" / name).resolve():
            errors.append(f"skill {name}: no link for Codex (ln -s ../../.claude/skills/{name} .agents/skills/{name})")
        if f"`{name}`" not in rules:
            errors.append(f"skill {name}: not listed in AGENTS.md (Codex shows the model skill names only)")
    for link in sorted((ROOT / ".agents/skills").iterdir()):
        if link.name not in names:
            errors.append(f".agents/skills/{link.name}: no tracked skill of that name")
    return names


def check_agents(files: list[str], errors: list[str]) -> list[str]:
    names = [Path(name).stem for name in files if re.fullmatch(r"\.claude/agents/[^/]+\.md", name)]
    for name in names:
        fields = frontmatter(ROOT / ".claude/agents" / f"{name}.md")
        if fields.get("name") != name or not fields.get("description"):
            errors.append(f"subagent {name}: needs a matching name and a description")
        tools = {tool.strip() for tool in fields.get("tools", "").split(",")}
        if not tools <= READ_ONLY_TOOLS:
            errors.append(f"subagent {name}: tools must be a subset of {', '.join(sorted(READ_ONLY_TOOLS))}")
        twin = ROOT / ".codex/agents" / f"{name}.toml"
        if not twin.is_file():
            errors.append(f"subagent {name}: no .codex/agents/{name}.toml")
            continue
        codex = tomllib.loads(twin.read_text(encoding="utf-8"))
        if codex.get("name") != name or f".claude/agents/{name}.md" not in codex.get("developer_instructions", ""):
            errors.append(f".codex/agents/{name}.toml: must carry the same name and point to .claude/agents/{name}.md")
    return names


def check_paths(files: list[str], skills: list[str], agents: list[str], errors: list[str]) -> int:
    """Links, and backticked words that look like a path (a slash, no placeholder)."""
    known = set(files) | {str(parent) for name in files for parent in Path(name).parents}
    names = {Path(name).name for name in files}
    documents = [*ENTRY_DOCS, *(f".claude/skills/{name}/SKILL.md" for name in skills),
                 *(f".claude/agents/{name}.md" for name in agents)]
    checked = 0
    for document in documents:
        text = (ROOT / document).read_text(encoding="utf-8")
        for target in LINK.findall(text):
            if "://" in target:
                continue
            checked += 1
            if not ((ROOT / document).parent / target).exists():
                errors.append(f"{document}: dead link {target}")
        for word in CODE.findall(text):
            if any(mark in word for mark in "<>*…{}$@=()[]") or word.startswith(("/", "http", "res:", "--", "..")):
                continue
            is_file = re.search(r"\.(?:md|gd|py|json|tscn|tres|txt|sh|toml|html|yml)$", word)
            if re.fullmatch(r"\.\w+|\.?\w+/", word):  # a bare extension or a single folder name
                continue
            if "/" not in word and is_file:
                checked += 1
                if word not in names:
                    errors.append(f"{document}: no file is called {word}")
            elif "/" in word and (is_file or word.endswith("/") or word.split("/")[0] in {"docs", "game", "tools", "deploy"}):
                checked += 1
                path = word.rstrip("/")
                if path not in NOT_TRACKED and not any((f"{base}/{path}" if base else path) in known for base in BASES):
                    errors.append(f"{document}: no such path {word}")
    return checked


def guard(event: dict) -> int:
    return subprocess.run([sys.executable, str(ROOT / "tools/guard_generated_files.py")], input=json.dumps(event),
                          capture_output=True, text=True, cwd="/").returncode


def check_guard(files: list[str], errors: list[str]) -> int:
    entries = json.loads((ROOT / "tools/generated_files.json").read_text(encoding="utf-8"))["generated"]
    globs = 0
    for entry in entries:
        for pattern in entry["paths"]:
            globs += 1
            if not any(fnmatchcase(name, pattern) for name in files):
                errors.append(f"generated_files.json: {pattern} matches no file")
        for tool in re.findall(r"(?:res://|\b(?:tools|game)/)\S+\.(?:gd|py|in)\b", entry["rebuild"]):
            if not (ROOT / tool.replace("res://", "game/")).is_file():
                errors.append(f"generated_files.json: no such tool {tool}")
    generated, plain = "docs/art/ASSET_MANIFEST.json", "docs/README.md"
    patch = "*** Begin Patch\n*** Update File: {}\n@@\n-a\n+b\n*** End Patch"
    cases = (
        ("Claude Edit, generated", 2, {"tool_name": "Edit", "tool_input": {"file_path": str(ROOT / generated)}}),
        ("Claude Write, plain", 0, {"tool_name": "Write", "tool_input": {"file_path": str(ROOT / plain)}}),
        ("Claude Write, new folder", 0, {"tool_name": "Write", "tool_input": {"file_path": str(ROOT / "docs/x/y/z.md")}}),
        ("Claude Edit, outside any repository", 0, {"tool_name": "Edit", "tool_input": {"file_path": "/no/such/file"}}),
        ("Codex patch, generated", 2, {"tool_name": "apply_patch", "cwd": str(ROOT), "tool_input": {"command": patch.format(generated)}}),
        ("Codex patch, plain", 0, {"tool_name": "apply_patch", "cwd": str(ROOT), "tool_input": {"command": patch.format(plain)}}),
    )
    for label, expected, event in cases:
        if (code := guard(event)) != expected:
            errors.append(f"guard hook: {label}: exit {code}, expected {expected}")
    for config in (".claude/settings.json", ".codex/hooks.json"):
        check_hook_command(config, cases[0][2], errors)
    return globs


def check_hook_command(config: str, blocked: dict, errors: list[str]) -> None:
    """Runs the command as registered. In a checkout without the script (an older branch) it must let edits through:
    python's own exit code for a missing file is 2, which would block every edit."""
    hooks = json.loads((ROOT / config).read_text(encoding="utf-8"))["hooks"].get("PreToolUse", [])
    commands = [hook["command"] for group in hooks for hook in group["hooks"] if "guard_generated_files.py" in hook["command"]]
    if len(commands) != 1:
        errors.append(f"{config}: the guard hook is not registered")
        return
    if os.name == "nt":
        return
    for label, folder, expected in (("with the script", str(ROOT), 2), ("without the script", "/", 0)):
        code = subprocess.run(["sh", "-c", commands[0]], input=json.dumps(blocked), capture_output=True, text=True,
                              cwd=folder, env={**os.environ, "CLAUDE_PROJECT_DIR": folder}).returncode
        if code != expected:
            errors.append(f"{config}: the hook command {label} exits {code}, expected {expected}")


def main() -> int:
    files, errors = git_files(), []
    check_rules(errors)
    skills = check_skills(files, errors)
    agents = check_agents(files, errors)
    paths = check_paths(files, skills, agents, errors)
    globs = check_guard(files, errors)
    for error in errors:
        print(f"error: {error}", file=sys.stderr)
    print(f"AI config: {len(skills)} skills, {len(agents)} subagents, {paths} paths, {globs} generated globs, "
          f"{len(errors)} errors")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
