#!/usr/bin/env bash
# Builds the Android app with Google sign-in (PD-100): the sign-in library, then the "Android Hosted" preset.
#   android/build.sh [debug|release]      -> builds/android/uiters_hosted_<type>.apk and <apk>.build (what it is)
# Needs JDK 17 (JAVA_HOME; Homebrew's openjdk@17 is found by itself), the Android SDK (ANDROID_HOME), Godot 4.7.2 with
# its export templates and, in Godot's editor settings, the paths of both SDKs (docs/DEPLOYMENT.md §8). A release build
# signs with the owner's keystore: GODOT_ANDROID_KEYSTORE_RELEASE_PATH (default ~/uiters-release.keystore), _USER (the
# alias, default uiters) and _PASSWORD, asked for here when unset. Nothing about the key is kept in the repository.
# Everything that can be wrong is checked before the build, which takes minutes; the APK's signature, version and
# SHA-256 are read back after it (android/publish.sh publishes a release build from <apk>.build).
set -euo pipefail
cd "$(dirname "$0")/.."

die() { echo "$*" >&2; exit 1; }

TYPE="${1:-debug}"
[[ "$TYPE" == debug || "$TYPE" == release ]] || { echo "usage: android/build.sh [debug|release]" >&2; exit 2; }
GODOT="${GODOT:-godot}"
VERSION="4.7.2.stable"
case "$(uname -s)" in
	Darwin) DATA="$HOME/Library/Application Support/Godot" ;;
	*) DATA="${XDG_DATA_HOME:-$HOME/.local/share}/godot" ;;
esac
TEMPLATE="$DATA/export_templates/$VERSION/android_source.zip"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
OUT="builds/android/uiters_hosted_$TYPE.apk"

# --- Before the build ---
command -v "$GODOT" >/dev/null || die "Godot not found at $GODOT (set GODOT=...)"
godot_version="$("$GODOT" --version)"
[[ "$godot_version" == "$VERSION"* ]] || die "Godot must be $VERSION (found $godot_version)"
if [[ -z "${JAVA_HOME:-}" ]]; then
	for home in /opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home /usr/local/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home; do
		[[ -x "$home/bin/java" ]] && { JAVA_HOME="$home"; break; }
	done
fi
[[ -x "${JAVA_HOME:-}/bin/java" ]] || die "JDK 17 not found: set JAVA_HOME (brew install openjdk@17)"
export JAVA_HOME
[[ -d "$ANDROID_HOME/build-tools" ]] || die "Android SDK not found at $ANDROID_HOME (set ANDROID_HOME)"
BUILD_TOOLS="$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)"
[[ -x "$BUILD_TOOLS/apksigner" && -x "$BUILD_TOOLS/aapt2" ]] || die "no apksigner and aapt2 in $ANDROID_HOME/build-tools"
# git ignores game/override.cfg, but Godot applies it over every project setting, in the export too (SEC-L10).
[[ "$TYPE" != release || ! -e game/override.cfg ]] || die "game/override.cfg exists and the export would apply it: remove it"

if [[ "$TYPE" == release ]]; then
	export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-$HOME/uiters-release.keystore}"
	export GODOT_ANDROID_KEYSTORE_RELEASE_USER="${GODOT_ANDROID_KEYSTORE_RELEASE_USER:-uiters}"
	[[ -f "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH" ]] || die "no keystore at $GODOT_ANDROID_KEYSTORE_RELEASE_PATH (set GODOT_ANDROID_KEYSTORE_RELEASE_PATH)"
	if [[ -z "${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:-}" ]]; then
		[[ -t 0 ]] || die "set GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD, or run this in a terminal to be asked for it"
		# Not echoed and never in the shell's history.
		read -rsp "Password of $GODOT_ANDROID_KEYSTORE_RELEASE_PATH: " GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
		echo
		export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
	fi
	# A wrong password or alias fails here, not after the build. keytool reads the password from the environment.
	"$JAVA_HOME/bin/keytool" -list -keystore "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH" -alias "$GODOT_ANDROID_KEYSTORE_RELEASE_USER" \
		-storepass:env GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD >/dev/null 2>&1 \
		|| die "the keystore refused the password, or has no key \"$GODOT_ANDROID_KEYSTORE_RELEASE_USER\""
fi

# What is being built, noted now: the import below may rewrite *.import files.
commit="$(git rev-parse HEAD)"
dirty=0
[[ -z "$(git status --porcelain)" ]] || dirty=1
protocol="$(sed -n 's/^const VERSION := \([0-9][0-9]*\).*/\1/p' game/scripts/net/net_protocol.gd)"
[[ -n "$protocol" ]] || die "NetProtocol.VERSION not found in game/scripts/net/net_protocol.gd"

# --- The build ---
# Godot's Gradle project, the same files as Project > Install Android Build Template.
if [[ "$(cat game/android/.build_version 2>/dev/null)" != "$VERSION" ]]; then
	[[ -f "$TEMPLATE" ]] || die "missing $TEMPLATE: install the $VERSION export templates"
	rm -rf game/android/build
	mkdir -p game/android/build
	unzip -q "$TEMPLATE" -d game/android/build
	touch game/android/build/.gdignore
	printf '%s' "$VERSION" > game/android/.build_version
fi

bash game/android/build/gradlew -p android/uiters_signin --quiet assembleRelease
mkdir -p game/addons/uiters_signin/bin builds/android
cp android/uiters_signin/build/outputs/aar/uiters_signin-release.aar game/addons/uiters_signin/bin/uiters_signin.aar

# An APK of an earlier run must not pass for this one.
rm -f "$OUT" "$OUT.build"
"$GODOT" --headless --path game --editor --quit
"$GODOT" --headless --path game "--export-$TYPE" "Android Hosted" "../$OUT"
[[ -s "$OUT" ]] || die "the export produced no $OUT"

# --- After the build ---
certs="$("$BUILD_TOOLS/apksigner" verify --print-certs "$OUT")" || die "$OUT is not signed"
cert_dn="$(sed -n 's/^Signer #1 certificate DN: //p' <<<"$certs")"
cert_sha256="$(sed -n 's/^Signer #1 certificate SHA-256 digest: //p' <<<"$certs")"
[[ -n "$cert_sha256" ]] || die "no signing certificate read from $OUT"
[[ "$TYPE" != release || "$cert_dn" != *"Android Debug"* ]] || die "the release APK is signed with the debug key ($cert_dn)"
badging="$("$BUILD_TOOLS/aapt2" dump badging "$OUT" | sed -n '1p')"
version_code="$(sed -n "s/.*versionCode='\([^']*\)'.*/\1/p" <<<"$badging")"
version_name="$(sed -n "s/.*versionName='\([^']*\)'.*/\1/p" <<<"$badging")"
[[ -n "$version_code" && -n "$version_name" ]] || die "no version read from $OUT"
apk_sha256="$(shasum -a 256 "$OUT" | cut -d' ' -f1)"

{
	echo "type=$TYPE"
	echo "commit=$commit"
	echo "dirty=$dirty"
	echo "protocol=$protocol"
	echo "version_name=$version_name"
	echo "version_code=$version_code"
	echo "cert_sha256=$cert_sha256"
	echo "apk_sha256=$apk_sha256"
} > "$OUT.build"

size_mb=$(( ($(wc -c < "$OUT") + 524288) / 1048576 ))
echo "== $OUT: $version_name ($version_code), protocol $protocol, commit ${commit:0:8}$([[ $dirty == 0 ]] || echo ' + local changes'), $size_mb MB"
echo "== signed by: $cert_dn"
echo "== certificate SHA-256: $cert_sha256"
echo "$OUT"
