#!/usr/bin/env bash
# Whether a commit may go to the players: it is in origin/main and CI passed on it. deploy/deploy.sh runs it first.
#   deploy/ci_gate.sh <commit>
# Each check, `assets` and `headless`, counts as passed when CircleCI's status (ci/circleci: <check>) or the Mac's
# (mac/<check>, tools/ci_local.sh) is a success on that very commit. Needs `gh` signed in. Prints why it refuses.
# SEC-L11: only statuses the repository's owner created count (CircleCI posts with the owner's token, tools/ci_local.sh
# with the owner's gh), a ci/circleci one only with a CircleCI link, and of each context the newest one decides.
set -euo pipefail
sha="$(git rev-parse --verify "${1:?usage: ci_gate.sh <commit>}^{commit}")"
git fetch -q origin +refs/heads/main:refs/remotes/origin/main
if ! git merge-base --is-ancestor "$sha" origin/main; then
	echo "${sha:0:7} is not in origin/main: merge its pull request first"
	exit 1
fi
if ! owner="$(gh api "repos/{owner}/{repo}" -q .owner.login)" || [[ ! "$owner" =~ ^[A-Za-z0-9-]+$ ]] \
	|| ! rows="$(gh api --paginate "repos/{owner}/{repo}/commits/$sha/statuses?per_page=100" \
		-q '.[] | [.context, .state, (.creator.login // ""), (.target_url // "")] | @tsv')"; then
	echo "cannot read the checks of ${sha:0:7} from GitHub (is gh signed in?)"
	exit 1
fi
# GitHub lists a commit's statuses newest first: the first row of a context that counts is its current state.
passed="$(awk -F'\t' -v owner="$owner" '
	$3 != owner { next }
	$1 ~ /^ci\/circleci: / && index($4, "https://app.circleci.com/") != 1 { next }
	!seen[$1]++ && $2 == "success" { print $1 }' <<< "$rows")"
missing=""
for check in assets headless; do
	grep -qxE "ci/circleci: $check|mac/$check" <<< "$passed" || missing="$missing $check"
done
if [ -n "$missing" ]; then
	echo "CI has not passed on ${sha:0:7}:$missing (see its checks on GitHub, or run tools/ci_local.sh on it)"
	exit 1
fi
echo "${sha:0:7} is in main and passed assets and headless"
