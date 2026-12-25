#!/usr/bin/env bash
# Builds one release into a folder: the "Web Hosted" export (precompressed) and the "Linux Server" export.
#   deploy/build.sh <stage_dir> <version>
# deploy/deploy.sh calls it on the Mac before uploading; .github/workflows/build.yml calls it for every v* tag and
# keeps the folder as a CI artifact. Env: GODOT (the Godot 4.7.2 editor with its 4.7.2 export templates installed),
# UITERS_NO_BROTLI=1 (no .br files).
# Writes <stage>/web (index.html and index.<version>.wasm/.pck/.js…, deploy/version_web.sh; their .gz and, with brotli
# installed, .br; index.<version>.campus_audio.pck, the "Web Campus Audio" export (PD-121); opening/logo.png; privacy.html, credits.html; manifest.webmanifest and icons/; VERSION),
# <stage>/admin (the admin page, PD-125), <stage>/server (uiters_server.x86_64 and .pck) and <stage>/VERSION. See docs/DEPLOYMENT.md.
set -euo pipefail

stage="${1:?usage: deploy/build.sh <stage_dir> <version>}"
ver="${2:?usage: deploy/build.sh <stage_dir> <version>}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:?set GODOT to the Godot 4.7.2 editor}"

cd "$ROOT"
# No release with a piano song whose rights are not verified (docs/PIANO.md §3).
"$(command -v python3 || command -v python)" tools/music_rights.py
mkdir -p "$stage/web" "$stage/server" "$stage/admin"
# The export cache follows a .tres file, not its script: a fix in a script alone would ship the old copy.
rm -rf game/.godot/exported

echo "== export Web Hosted"
"$GODOT" --headless --path game --export-release "Web Hosted" "$stage/web/index.html" >"$stage/export-web.log" 2>&1 \
	|| { tail -20 "$stage/export-web.log"; exit 1; }
# PD-121: the campus's music, ambience and footsteps, which the page fetches once the game runs (scripts/main/web_pack.gd).
echo "== export Web Campus Audio"
"$GODOT" --headless --path game --export-pack "Web Campus Audio" "$stage/web/index.campus_audio.pck" >"$stage/export-audio.log" 2>&1 \
	|| { tail -20 "$stage/export-audio.log"; exit 1; }
echo "== export Linux Server"
"$GODOT" --headless --path game --export-release "Linux Server" "$stage/server/uiters_server.x86_64" >"$stage/export-server.log" 2>&1 \
	|| { tail -20 "$stage/export-server.log"; exit 1; }
for f in index.html index.wasm index.pck index.campus_audio.pck index.js; do [[ -s "$stage/web/$f" ]] || { echo "missing web/$f" >&2; exit 1; }; done
[[ -s "$stage/server/uiters_server.pck" ]] || { echo "missing server pck" >&2; exit 1; }
rm -f "$stage"/export-*.log
# The loading screen of web/shell.html shows the boot splash's own logo.
mkdir -p "$stage/web/opening"
cp game/assets/ui/boot/ui_logo_uit_mark_v02.png "$stage/web/opening/logo.png"
# The privacy page (PD-100): linked from the loading screen, the login screen and Cài đặt.
cp game/web/privacy.html "$stage/web/privacy.html"
# The credits and licences (audit LEGAL-01): linked from the loading screen and Cài đặt → Quyền riêng tư.
cp game/web/credits.html "$stage/web/credits.html"
# The admin page (PD-125), outside web/: Caddy serves it on a port of its own.
cp game/web/admin/index.html game/web/admin/admin.css game/web/admin/admin.js game/web/admin/charts.js game/web/admin/dom.js \
	game/web/admin/lib.js game/web/admin/numbers.js "$stage/admin/"
# A phone's home screen: web/shell.html links this manifest, which names the app icon at the sizes a launcher asks for.
cp game/web/manifest.webmanifest "$stage/web/manifest.webmanifest"
mkdir -p "$stage/web/icons"
cp game/assets/ui/icon/app_icon_uit_web_192_v01.png "$stage/web/icons/icon-192.png"
cp game/assets/ui/icon/app_icon_uit_web_512_v01.png "$stage/web/icons/icon-512.png"
cp game/assets/ui/icon/app_icon_uit_web_maskable_512_v01.png "$stage/web/icons/icon-maskable-512.png"
# OPS-01: the files index.html loads carry the version in their names.
bash deploy/version_web.sh "$stage/web" "$ver"
# A failed engine download must not require another request to the failed origin.
"$(command -v python3 || command -v python)" deploy/build_outage.py --embed "$stage/web/index.html"

# brotli -q 11 is slow (the .wasm alone takes most of a minute), so each file gets its own process. UITERS_NO_BROTLI=1
# leaves the .br files out (CI's builds, which are never deployed; Caddy then serves the .gz).
echo "== precompress (brotli + gzip)"
precompress() {
	local f pid brotli_pids=()
	for f in "$@"; do
		gzip -9 -k -n "$f"
		if [[ -z "${UITERS_NO_BROTLI:-}" ]] && command -v brotli >/dev/null; then
			brotli -q 11 -k "$f" &
			brotli_pids+=($!)
		fi
	done
	for pid in ${brotli_pids[@]+"${brotli_pids[@]}"}; do wait "$pid"; done
}
# The second pack is Ogg, which does not shrink: it is served as it is.
precompress "$stage"/web/*.{wasm,js} "$stage/web/index.$ver.pck"
# PX-47: the loading screen says how many MB the download is, and a release over the budget of the first load stops here.
"$(command -v python3 || command -v python)" deploy/web_size.py "$stage/web"
precompress "$stage"/web/*.html
echo "$ver" > "$stage/web/VERSION"
echo "$ver" > "$stage/VERSION"
du -sh "$stage/web" "$stage/server"
