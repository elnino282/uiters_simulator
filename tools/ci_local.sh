#!/usr/bin/env bash
# Runs the Python and Godot checks of CI on the developer's own machine, in about three minutes, and shows the results on the
# pull request. It leaves out the Discord tools tests, net-tests, web-export and web-e2e: only GitHub Actions runs those.
#   tools/ci_local.sh               test HEAD (pushed) merged with main; statuses mac/assets and mac/headless on GitHub
#   tools/ci_local.sh --no-status   the same for a commit that is not pushed, telling nobody
#   --trust                         also run a branch with commits by somebody else, after you have read them
# Works in a temporary worktree, so uncommitted changes are neither tested nor touched. Run it by hand only: this machine
# can reach production, so it must never run other people's code by itself (no CI runner here). A commit counts as yours
# only when it carries a good signature with your address (`git log %G?` is G), or when it has your address and was made
# on this machine (a "commit" entry in a reflog): an author address alone can be written by anybody. The tested tree's
# own scripts run without the SSH agent, the GitHub tokens and gh's sign-in (they could still read files this user can
# read). JOBS=n changes the number of suites at a time (4). Needs the repository's .venv (tools/requirements-dev.txt),
# Godot 4.7.2 and `gh` signed in.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
cd "$here/.."

die() { echo "ci_local: $*" >&2; exit 2; }
status=yes trust=no
for arg in "$@"; do
	case "$arg" in
		--no-status) status=no ;;
		--trust) trust=yes ;;
		*) die "usage: tools/ci_local.sh [--no-status] [--trust]" ;;
	esac
done

godot="${GODOT:-}"
for path in "$(command -v godot || true)" /Applications/Godot.app/Contents/MacOS/Godot "$HOME/Downloads/Godot.app/Contents/MacOS/Godot"; do
	if [ -z "$godot" ] && [ -x "$path" ]; then godot="$path"; fi
done
case "$("${godot:-false}" --version 2>/dev/null || true)" in
	4.7.2.stable*) ;;
	*) die "no Godot 4.7.2 found: set GODOT to its binary" ;;
esac
# The virtual environment is in the main checkout, which every worktree shares.
venv="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")/.venv/bin"
if [ -x "$venv/python" ]; then PATH="$venv:$PATH"; fi
python -c 'import PIL, numpy' 2>/dev/null || die "no Python with tools/requirements-dev.txt installed"

git fetch -q origin
sha="$(git rev-parse HEAD)"
if [ -n "$(git status --porcelain)" ]; then echo "ci_local: uncommitted changes are not tested" >&2; fi
if [ "$status" = yes ] && [ -z "$(git branch -r --contains "$sha")" ]; then die "HEAD is not pushed (or use --no-status)"; fi
me="$(git config user.email || true)"
made_here="$(git reflog --all --format='%H %gs' 2>/dev/null | awk '$2 ~ /^commit/ { print $1 }' | sort -u || true)"
others=""
while read -r commit signature email; do
	if [ -n "$me" ] && [ "$email" = "$me" ] && { [ "$signature" = G ] || grep -qxF "$commit" <<<"$made_here"; }; then continue; fi
	others="$others ${commit:0:8}($email)"
done < <(git log --no-merges --format='%H %G? %ae' origin/main..HEAD)
if [ -n "$others" ] && [ "$trust" = no ]; then
	die "this branch has commits that are neither signed by you nor made by you on this machine:$others; read them, then use --trust"
fi

tell() { # check state description
	echo "== mac/$1: $2, $3"
	if [ "$status" = yes ]; then
		gh api --silent "repos/{owner}/{repo}/statuses/$sha" -f context="mac/$1" -f state="$2" -f description="$3"
	fi
}

tmp="$(mktemp -d)"
# The tested tree's scripts get no key to production or GitHub.
mkdir "$tmp/no-gh"
untrusted() { env -u SSH_AUTH_SOCK -u GH_TOKEN -u GITHUB_TOKEN -u GH_ENTERPRISE_TOKEN GH_CONFIG_DIR="$tmp/no-gh" "$@"; }
waiting=""
finish() {
	code=$?
	trap - EXIT
	for check in $waiting; do tell "$check" error "Stopped before the end" || true; done
	git worktree remove --force "$tmp/tree" 2>/dev/null || true
	rm -rf "$tmp"
	exit "$code"
}
trap finish EXIT
trap 'exit 130' INT TERM
git worktree add -q --detach "$tmp/tree" "$sha"
for check in assets headless; do
	waiting="$waiting $check"
	tell "$check" pending "Running on the Mac"
done

failed=0
run() { # check command...
	local check="$1" start=$SECONDS
	shift
	if (cd "$tmp/tree" && untrusted "$@"); then
		tell "$check" success "Passed on the Mac in $((SECONDS - start)) s"
	else
		tell "$check" failure "Failed on the Mac after $((SECONDS - start)) s"
		failed=1
	fi
	waiting="${waiting/ $check/}"
}

# Merges into main; a conflict fails both checks.
# ci_prepare.sh runs the tested tree's tools/ci_scope.py.
if ! (cd "$tmp/tree" && untrusted bash "$here/ci_prepare.sh" headless "$tmp/scope"); then
	for check in assets headless; do tell "$check" failure "Cannot be merged with main"; done
	waiting=""
	exit 1
fi
run assets bash tools/run_python_checks.sh
if [ -e "$tmp/scope/skip" ]; then
	run headless echo "Only documentation changed"
else
	run headless python tools/run_godot_suites.py --godot "$godot" --jobs "${JOBS:-4}"
fi
exit "$failed"
