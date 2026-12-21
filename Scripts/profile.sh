#!/bin/bash
# Record a headless Instruments trace of PaleoRose and print a summary.
# Usage: Scripts/profile.sh [template] [seconds] [path/to/PaleoRose.app]
#   template: "Time Profiler" (default), "Allocations", "Leaks"
set -euo pipefail

TEMPLATE="${1:-Time Profiler}"
SECONDS_TO_RUN="${2:-15}"
APP="${3:-}"
OUT_DIR="${PROFILE_OUT_DIR:-logs/profiles}"
STAMP="$(date +%Y%m%d-%H%M%S)"
TRACE="$OUT_DIR/${TEMPLATE// /_}-$STAMP.trace"

if [ -z "$APP" ]; then
  APP="$(find "$HOME/Library/Developer/Xcode/DerivedData" -path '*PaleoRose-*/Build/Products/Debug/PaleoRose.app' -maxdepth 6 -print -quit 2>/dev/null || true)"
fi
[ -d "$APP" ] || { echo "PaleoRose.app not found; build first or pass the path." >&2; exit 1; }

mkdir -p "$OUT_DIR"
echo "Recording '$TEMPLATE' for ${SECONDS_TO_RUN}s -> $TRACE"
xcrun xctrace record --template "$TEMPLATE" --time-limit "${SECONDS_TO_RUN}s" \
  --output "$TRACE" --launch -- "$APP"

echo "--- trace table of contents ---"
xcrun xctrace export --input "$TRACE" --toc | head -40

if [ "$TEMPLATE" = "Time Profiler" ]; then
  XML="$OUT_DIR/time-profile-$STAMP.xml"
  xcrun xctrace export --input "$TRACE" \
    --xpath '/trace-toc/run[@number="1"]/data/table[@schema="time-profile"]' > "$XML"
  echo "--- top symbols by sample count ---"
  grep -o 'frame name="[^"]*"' "$XML" | sort | uniq -c | sort -rn | head -25
fi
echo "Trace saved: $TRACE"
