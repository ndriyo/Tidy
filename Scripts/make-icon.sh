#!/usr/bin/env bash
# Build Scripts/AppIcon.icns from the 1024x1024 master Scripts/icon/AppIcon-1024.png.
# Uses only built-in macOS tools (sips, iconutil). Re-run after changing the master.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="${1:-$HERE/icon/AppIcon-1024.png}"
[ -f "$SRC" ] || { echo "!! Missing $SRC" >&2; exit 1; }
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
SET="$WORK/AppIcon.iconset"
mkdir -p "$SET"

for s in 16 32 128 256 512; do
  sips -z $s $s "$SRC" --out "$SET/icon_${s}x${s}.png" >/dev/null
  d=$((s*2))
  sips -z $d $d "$SRC" --out "$SET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$SET" -o "$HERE/AppIcon.icns"
echo "Wrote $HERE/AppIcon.icns"
