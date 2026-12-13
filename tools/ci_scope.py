#!/usr/bin/env python3
"""Says whether CI needs to run a check on the checked-out commit, so that no minute goes to a repeat.

    python3 tools/ci_scope.py headless|assets

Prints `run=true` or `run=false` (a line for $GITHUB_OUTPUT) and, on stderr, why. The commit must be checked out with its
parents (fetch-depth: 2). A check is skipped, only on a merge commit, when:
- `headless`: everything the merge brings in is documentation (docs/, *.md), which no Godot check reads;
- a push to main: the merge has exactly the files of the pull request's last commit, on which GitHub says the check passed.
Anything else, and any doubt (another event, a squash or rebase merge, a command that fails), runs it.
Standard library only; GitHub's `gh` reads the earlier result (GH_TOKEN, checks: read).
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys

CHECKS = ("headless", "assets")
DOCS = re.compile(r"^docs/|\.md$")


def output(*command: str) -> str:
    return subprocess.run(command, check=True, capture_output=True, encoding="utf-8").stdout


def passed(check: str, sha: str) -> bool:
    """GitHub Actions ran this check on this commit, and every latest run of it succeeded."""
    answer = json.loads(output("gh", "api", f"repos/{os.environ['GITHUB_REPOSITORY']}/commits/{sha}/check-runs?check_name={check}"))
    runs = [r for r in answer["check_runs"] if r["app"]["slug"] == "github-actions"]
    return bool(runs) and all(r["conclusion"] == "success" for r in runs)


def decide(check: str, event: str) -> tuple[bool, str]:
    if event not in ("pull_request", "push"):
        return True, f"event {event or 'unknown'}"
    parents = output("git", "rev-list", "--parents", "-n", "1", "HEAD").split()[1:]
    if len(parents) != 2:
        return True, "not a merge commit"
    if check == "headless":
        # --no-renames: a game file moved into docs/ must also count as a game file that went away.
        changed = [f for f in output("git", "diff", "--name-only", "--no-renames", "-z", parents[0], "HEAD").split("\0") if f]
        if all(DOCS.search(f) for f in changed):
            return False, "only documentation changed"
    if event == "push" and output("git", "rev-parse", "HEAD^{tree}") == output("git", "rev-parse", f"{parents[1]}^{{tree}}"):
        if passed(check, parents[1]):
            return False, f"the same files passed on {parents[1][:7]}"
        return True, f"{parents[1][:7]} has the same files but did not pass"
    return True, "new content"


def main() -> int:
    if len(sys.argv) != 2 or sys.argv[1] not in CHECKS:
        raise SystemExit(f"usage: ci_scope.py {'|'.join(CHECKS)}")
    try:
        needed, why = decide(sys.argv[1], os.environ.get("GITHUB_EVENT_NAME", ""))
    except (OSError, subprocess.CalledProcessError, ValueError, KeyError) as e:
        needed, why = True, f"could not tell: {e}"
    print(f"{'run' if needed else 'skip'} {sys.argv[1]}: {why}", file=sys.stderr)
    print(f"run={'true' if needed else 'false'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
# temporary: CI paths filter test, never merged
