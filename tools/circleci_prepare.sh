#!/usr/bin/env bash
# CircleCI, right after the checkout: puts the files to test in the working tree and says whether the check is needed.
#   tools/circleci_prepare.sh headless|assets <dir>
# A commit that is not in main yet is merged into main first, as GitHub does for a pull request (a conflict fails). Writes
# <dir>/tree (the hash of all files: the key of the "these files passed" cache) and, when tools/ci_scope.py finds nothing to
# check, <dir>/skip.
set -euo pipefail
check="${1:?usage: circleci_prepare.sh headless|assets <dir>}"
dir="${2:?usage: circleci_prepare.sh headless|assets <dir>}"
mkdir -p "$dir"

git fetch -q origin +refs/heads/main:refs/remotes/origin/main
head="$(git rev-parse HEAD)"
if git merge-base --is-ancestor "$head" origin/main; then
	event=push
else
	event=pull_request
	git checkout -q --detach origin/main
	git -c user.name=ci -c user.email=ci@localhost merge -q --no-ff --no-edit "$head"
fi
git rev-parse 'HEAD^{tree}' > "$dir/tree"
# ci_scope.py reads an earlier result only from GitHub Actions; here the cache of passed trees does that.
result="$(GITHUB_EVENT_NAME="$event" python3 tools/ci_scope.py "$check")"
if [ "$result" = run=false ]; then touch "$dir/skip"; fi
echo "$check: $event $(git rev-parse --short "$head"), files $(cat "$dir/tree"), $result"
