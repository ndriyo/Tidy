#!/usr/bin/env bash
# Copy site/ to an output folder with the download link set to a given release.
# Usage: Scripts/build-site.sh <version> <output-dir>
set -euo pipefail

VERSION="${1:?version, e.g. 0.1.3}"
OUT="${2:?output folder}"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Bad version: $VERSION" >&2; exit 1; }

cd "$(dirname "${BASH_SOURCE[0]}")/.."
mkdir -p "$OUT"
cp -R site/. "$OUT/"
sed -E \
  -e "s#/download/v[0-9.]+/Tidy-[0-9.]+\.dmg#/download/v$VERSION/Tidy-$VERSION.dmg#" \
  -e "s#(id=\"version\">)[0-9.]+#\1$VERSION#" \
  site/index.html > "$OUT/index.html"

grep -q "/v$VERSION/Tidy-$VERSION.dmg" "$OUT/index.html" || { echo "Download link not found in site/index.html" >&2; exit 1; }
