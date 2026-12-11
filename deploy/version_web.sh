#!/usr/bin/env bash
# Gives the files a Web export's page loads the release in their names (OPS-01): index.wasm -> index.<ver>.wasm,
# index.pck -> index.<ver>.pck, index.js -> index.<ver>.js and the rest, and rewrites index.html to load them (the
# engine's "executable", "fileSizes" and the page's own links). A reload of index.html (never cached) then gets the new
# client from any browser or Cloudflare cache, whether or not the purge worked. Called by deploy/build.sh before the
# precompression; tests/test_deploy_activate.py runs it on a stand-in export.
#   deploy/version_web.sh <web_dir> <version>
set -euo pipefail

web="${1:?usage: deploy/version_web.sh <web_dir> <version>}"
ver="${2:?usage: deploy/version_web.sh <web_dir> <version>}"
[[ "$ver" =~ ^[A-Za-z0-9._-]+$ ]] || { echo "version is not a file-name-safe string: $ver" >&2; exit 1; }
html="$web/index.html"
grep -q '"executable":"index"' "$html" || { echo "index.html does not name the engine \"index\"" >&2; exit 1; }

# Every name appears in index.html in double quotes ("index.pck", src="index.js"), so a quoted match never touches
# a longer name.
script=('s|"executable":"index"|"executable":"index.'"$ver"'"|')
for path in "$web"/index.*; do
	name="$(basename "$path")"
	[[ "$name" == index.html ]] && continue
	rest="${name#index.}"
	mv "$path" "$web/index.$ver.$rest"
	script+=("s|\"index\\.${rest//./\\.}\"|\"index.$ver.$rest\"|g")
done
sed_args=()
for expr in "${script[@]}"; do sed_args+=(-e "$expr"); done
sed "${sed_args[@]}" "$html" > "$html.tmp"
mv "$html.tmp" "$html"

grep -q "\"executable\":\"index.$ver\"" "$html" && grep -q "\"index.$ver.wasm\"" "$html" && grep -q "\"index.$ver.pck\"" "$html" \
	|| { echo "index.html does not load the versioned files" >&2; exit 1; }
