#!/usr/bin/env bash
# Builds the Android app with Google sign-in (PD-100): the sign-in library, then the "Android Hosted" preset.
#   android/build.sh [debug|release]      -> builds/android/uiters_hosted_<type>.apk
# Needs JDK 17 (JAVA_HOME), the Android SDK (ANDROID_HOME), Godot 4.7.2 with its export templates and, in Godot's editor
# settings, the paths of both SDKs (docs/DEPLOYMENT.md §8). A release build also needs the owner's keystore in
# GODOT_ANDROID_KEYSTORE_RELEASE_{PATH,USER,PASSWORD}; nothing about it is kept in the repository.
set -euo pipefail
cd "$(dirname "$0")/.."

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

# Godot's Gradle project, the same files as Project > Install Android Build Template.
if [[ "$(cat game/android/.build_version 2>/dev/null)" != "$VERSION" ]]; then
	[[ -f "$TEMPLATE" ]] || { echo "missing $TEMPLATE: install the $VERSION export templates" >&2; exit 1; }
	rm -rf game/android/build
	mkdir -p game/android/build
	unzip -q "$TEMPLATE" -d game/android/build
	touch game/android/build/.gdignore
	printf '%s' "$VERSION" > game/android/.build_version
fi

bash game/android/build/gradlew -p android/uiters_signin --quiet assembleRelease
mkdir -p game/addons/uiters_signin/bin builds/android
cp android/uiters_signin/build/outputs/aar/uiters_signin-release.aar game/addons/uiters_signin/bin/uiters_signin.aar

"$GODOT" --headless --path game --editor --quit
"$GODOT" --headless --path game "--export-$TYPE" "Android Hosted" "../$OUT"
[[ -s "$OUT" ]] || { echo "the export produced no $OUT" >&2; exit 1; }
echo "$OUT"
