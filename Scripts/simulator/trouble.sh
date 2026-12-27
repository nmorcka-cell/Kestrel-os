#!/bin/bash
set -uo pipefail
cd "$(dirname "$0")/../.."
OUT="$1"; mkdir -p "$OUT"
python3 Scripts/simulator/seed-home-screen.py "$UDID" > "$OUT/seed.txt" 2>&1 || true
# name | wish | seconds
echo '
start|none|12
list|seed-list|9
sheet|seed-sheet|9
alert|alert|8
crash1|crash-signal|10
after1|none|9
crash2|crash-exception|9
after2|none|9
after2list|list|9
crash3|crash-trap|10
crash4|crash-trap|8
safe|none|9
killed|notes|8
afterkill|list|9
' | while IFS='|' read -r name wish wait; do
  [ -n "$name" ] || continue
  SIMCTL_CHILD_KESTREL_SHOW="$wish" xcrun simctl launch --terminate-running-process --stdout="$PWD/$OUT/$name.txt" --stderr="$PWD/$OUT/$name.err.txt" "$UDID" "$BUNDLE_ID" < /dev/null
  sleep "$wait"
  xcrun simctl io "$UDID" screenshot --type=jpeg "$OUT/$name.jpg" < /dev/null
  sips -Z 1300 "$OUT/$name.jpg" > /dev/null < /dev/null
  xcrun simctl spawn "$UDID" launchctl list < /dev/null | grep -q "$BUNDLE_ID" || echo "$name: the app ended" >> "$OUT/ended.txt"
done
