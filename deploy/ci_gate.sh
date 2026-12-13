#!/usr/bin/env bash
# Whether a commit may go to the players: it is in origin/main and CI passed on it. deploy/deploy.sh runs it first.
#   deploy/ci_gate.sh <commit>
# CI passed when GitHub Actions' `ci` check (.github/workflows/ci.yml, which needs every other job) succeeded on that
# very commit, or when the Mac's statuses mac/assets and mac/headless (tools/ci_local.sh) both did. Needs `gh` signed in.
# Prints why it refuses.
# SEC-L11: only a `ci` check run made by the GitHub Actions app counts, and only its newest run; only statuses the
# repository's owner created count (tools/ci_local.sh posts with the owner's gh), and of each context the newest decides.
set -euo pipefail
sha="$(git rev-parse --verify "${1:?usage: ci_gate.sh <commit>}^{commit}")"
git fetch -q origin +refs/heads/main:refs/remotes/origin/main
if ! git merge-base --is-ancestor "$sha" origin/main; then
	echo "${sha:0:7} is not in origin/main: merge its pull request first"
	exit 1
fi
# filter=latest: of each check name, only its newest run.
if ! actions="$(gh api "repos/{owner}/{repo}/commits/$sha/check-runs?check_name=ci&filter=latest&per_page=100" \
		-q '.check_runs[] | [(.app.slug // ""), .status, (.conclusion // "")] | @tsv')"; then
	echo "cannot read the checks of ${sha:0:7} from GitHub (is gh signed in?)"
	exit 1
fi
if grep -qxF "$(printf 'github-actions\tcompleted\tsuccess')" <<< "$actions"; then
	echo "${sha:0:7} is in main and passed CI (GitHub Actions)"
	exit 0
fi
if ! owner="$(gh api "repos/{owner}/{repo}" -q .owner.login)" || [[ ! "$owner" =~ ^[A-Za-z0-9-]+$ ]] \
	|| ! rows="$(gh api --paginate "repos/{owner}/{repo}/commits/$sha/statuses?per_page=100" \
		-q '.[] | [.context, .state, (.creator.login // "")] | @tsv')"; then
	echo "cannot read the checks of ${sha:0:7} from GitHub (is gh signed in?)"
	exit 1
fi
# GitHub lists a commit's statuses newest first: the first row of a context that counts is its current state.
passed="$(awk -F'\t' -v owner="$owner" '$3 == owner && !seen[$1]++ && $2 == "success" { print $1 }' <<< "$rows")"
missing=""
for check in assets headless; do
	grep -qxF "mac/$check" <<< "$passed" || missing="$missing mac/$check"
done
if [ -n "$missing" ]; then
	echo "CI has not passed on ${sha:0:7}: no successful GitHub Actions 'ci' check, and missing$missing" \
		"(see its checks on GitHub, or run tools/ci_local.sh on it)"
	exit 1
fi
echo "${sha:0:7} is in main and passed mac/assets and mac/headless (tools/ci_local.sh)"
