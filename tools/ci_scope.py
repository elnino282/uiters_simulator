#!/usr/bin/env python3
"""Says whether CI needs to run a check on the checked-out commit, so that a documentation change costs no Godot run.

    python3 tools/ci_scope.py headless

Prints `run=true` or `run=false` (a line for $GITHUB_OUTPUT) and, on stderr, why. The commit must be checked out with its
parents (fetch-depth: 2). `headless` (the Godot checks) is skipped only on a merge commit that brings in nothing but
documentation (docs/, *.md), which no Godot check reads. Anything else, and any doubt (another event, a squash or rebase
merge, a command that fails), runs it.
Standard library only.
"""
from __future__ import annotations

import os
import re
import subprocess
import sys

CHECKS = ("headless",)
DOCS = re.compile(r"^docs/|\.md$")


def output(*command: str) -> str:
    return subprocess.run(command, check=True, capture_output=True, encoding="utf-8").stdout


def decide(event: str) -> tuple[bool, str]:
    if event not in ("pull_request", "push"):
        return True, f"event {event or 'unknown'}"
    parents = output("git", "rev-list", "--parents", "-n", "1", "HEAD").split()[1:]
    if len(parents) != 2:
        return True, "not a merge commit"
    # --no-renames: a game file moved into docs/ must also count as a game file that went away.
    changed = [f for f in output("git", "diff", "--name-only", "--no-renames", "-z", parents[0], "HEAD").split("\0") if f]
    if all(DOCS.search(f) for f in changed):
        return False, "only documentation changed"
    return True, "new content"


def main() -> int:
    if len(sys.argv) != 2 or sys.argv[1] not in CHECKS:
        raise SystemExit(f"usage: ci_scope.py {'|'.join(CHECKS)}")
    try:
        needed, why = decide(os.environ.get("GITHUB_EVENT_NAME", ""))
    except (OSError, subprocess.CalledProcessError, ValueError) as e:
        needed, why = True, f"could not tell: {e}"
    print(f"{'run' if needed else 'skip'} {sys.argv[1]}: {why}", file=sys.stderr)
    print(f"run={'true' if needed else 'false'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
