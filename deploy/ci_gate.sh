#!/usr/bin/env bash
# Whether a commit may go to the players: it is in origin/main and CI passed on it. deploy/deploy.sh runs it first.
#   deploy/ci_gate.sh <commit>
# Each check, `assets` and `headless`, counts as passed when CircleCI's status (ci/circleci: <check>) or the Mac's
# (mac/<check>, tools/ci_local.sh) is a success on that very commit. Needs `gh` signed in. Prints why it refuses.
set -euo pipefail
sha="$(git rev-parse --verify "${1:?usage: ci_gate.sh <commit>}^{commit}")"
git fetch -q origin +refs/heads/main:refs/remotes/origin/main
if ! git merge-base --is-ancestor "$sha" origin/main; then
	echo "${sha:0:7} is not in origin/main: merge its pull request first"
	exit 1
fi
if ! passed="$(gh api "repos/{owner}/{repo}/commits/$sha/status" -q '.statuses[] | select(.state == "success") | .context')"; then
	echo "cannot read the checks of ${sha:0:7} from GitHub (is gh signed in?)"
	exit 1
fi
missing=""
for check in assets headless; do
	grep -qxE "ci/circleci: $check|mac/$check" <<< "$passed" || missing="$missing $check"
done
if [ -n "$missing" ]; then
	echo "CI has not passed on ${sha:0:7}:$missing (see its checks on GitHub, or run tools/ci_local.sh on it)"
	exit 1
fi
echo "${sha:0:7} is in main and passed assets and headless"
