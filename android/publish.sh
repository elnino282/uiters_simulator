#!/usr/bin/env bash
# Publishes the APK of `android/build.sh release` as a GitHub Release (docs/DEPLOYMENT.md §8):
#   android/publish.sh [--dry-run] [--skip-server-check]
# The tag is android-v<version/name of the preset>; the assets are always named uiters-simulator.apk and
# uiters-simulator.apk.sha256, so that releases/latest/download/uiters-simulator.apk is the newest app (the game's
# "Tải bản mới" opens it: ConnectionWiring.ANDROID_UPDATE_URL). Needs gh, signed in; no key and no password.
# It refuses an APK that is not the release build of this commit, a commit outside origin/main, another signing key
# (the installed app could not be updated and Google would refuse the sign-in), a protocol version the public server
# does not speak (the app would only say "Game vừa có bản mới"), and a version that was already published.
# --dry-run checks everything and publishes nothing.
set -euo pipefail
cd "$(dirname "$0")/.."

die() { echo "$*" >&2; exit 1; }

# The owner's release key: the SHA-256 of its certificate, which every released APK carries (not a secret).
RELEASE_CERT_SHA256="3c352af14a8b2d7a2d66500cd58c51da8d92ab97c7309b28ec6777e701c36821"
SITE="https://uiters.vinci-048.tech"
APK="builds/android/uiters_hosted_release.apk"
ASSET="uiters-simulator.apk"

dry_run=0
server_check=1
for arg in "$@"; do
	case "$arg" in
		--dry-run) dry_run=1 ;;
		--skip-server-check) server_check=0 ;;
		*) echo "usage: android/publish.sh [--dry-run] [--skip-server-check]" >&2; exit 2 ;;
	esac
done

[[ -s "$APK" && -s "$APK.build" ]] || die "no $APK from this checkout: run android/build.sh release first"
field() { sed -n "s/^$1=//p" "$APK.build"; }
commit="$(field commit)"
protocol="$(field protocol)"
version_name="$(field version_name)"
version_code="$(field version_code)"
tag="android-v$version_name"

[[ "$(field type)" == release ]] || die "$APK is not a release build"
[[ "$(field dirty)" == 0 ]] || die "$APK was built with local changes: commit them, merge, and build again"
[[ "$commit" == "$(git rev-parse HEAD)" ]] || die "$APK was built from ${commit:0:8}, not from this commit: build again"
[[ "$(shasum -a 256 "$APK" | cut -d' ' -f1)" == "$(field apk_sha256)" ]] || die "$APK changed after the build: build again"
[[ "$(field cert_sha256)" == "$RELEASE_CERT_SHA256" ]] || die "$APK is not signed with the release key"
[[ "$version_name" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "version/name \"$version_name\" is not x.y.z"
git fetch --quiet origin main
git merge-base --is-ancestor "$commit" origin/main || die "commit ${commit:0:8} is not in origin/main: merge the pull request first"

if [[ $server_check == 1 ]]; then
	# The Web files carry the release in their names (deploy/version_web.sh): index.<UTC timestamp>-<commit>.js.
	live="$(curl -fsS -m 20 "$SITE/" | grep -o 'index\.[0-9TZ]*-[0-9a-f]*\.js' | sed -n '1s/^index\.[0-9TZ]*-\([0-9a-f]*\)\.js$/\1/p')" || true
	[[ -n "$live" ]] || die "the release $SITE runs could not be read (--skip-server-check to publish anyway)"
	git cat-file -e "$live^{commit}" 2>/dev/null || die "commit $live, which $SITE runs, is not in this repository"
	live_protocol="$(git show "$live:game/scripts/net/net_protocol.gd" | sed -n 's/^const VERSION := \([0-9][0-9]*\).*/\1/p')"
	[[ "$live_protocol" == "$protocol" ]] || die "the APK speaks protocol $protocol, $SITE speaks $live_protocol: deploy first, or build the commit the site runs"
fi

! git ls-remote --exit-code --tags origin "refs/tags/$tag" >/dev/null || die "tag $tag exists: raise version/code and version/name in game/export_presets.cfg"

stage="builds/android/release/$tag"
rm -rf "$stage"
mkdir -p "$stage"
cp "$APK" "$stage/$ASSET"
(cd "$stage" && shasum -a 256 "$ASSET" > "$ASSET.sha256")
cat > "$stage/notes.md" <<EOF
Bản Android của UITERS SIMULATOR, cài thẳng bằng tệp APK (không qua Google Play).

**Cách cài**
1. Tải \`$ASSET\` ở mục Assets bên dưới.
2. Mở tệp vừa tải và cho phép cài ứng dụng từ nguồn này khi máy hỏi.
3. Mở game và đăng nhập bằng tài khoản Google.

Cần Android 7.0 trở lên, máy 64-bit (arm64). Đã cài bản cũ thì cứ cài đè lên: tài khoản và tiến độ nằm trên máy chủ.

Khi game báo "Game vừa có bản mới", bấm **Tải bản mới** trong game hoặc tải lại ở trang này.

<sub>Phiên bản $version_name ($version_code) · giao thức $protocol · commit ${commit:0:8} · SHA-256 \`$(cut -d' ' -f1 "$stage/$ASSET.sha256")\`</sub>
EOF

echo "== $tag: $version_name ($version_code), protocol $protocol, commit ${commit:0:8}, $(( ($(wc -c < "$APK") + 524288) / 1048576 )) MB"
if [[ $dry_run == 1 ]]; then
	echo "== dry run: nothing published ($stage)"
	exit 0
fi
gh release create "$tag" --target "$commit" --latest --title "UITERS SIMULATOR cho Android $version_name" \
	--notes-file "$stage/notes.md" "$stage/$ASSET" "$stage/$ASSET.sha256"
gh release view "$tag" --json url --jq .url
