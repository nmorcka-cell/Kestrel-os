#!/bin/bash
# Builds Kestrel OS for the simulator and takes a picture of each page below.
# Usage: Scripts/simulator/shots.sh <folder for the pictures>
# A line is: name | what KSimulatorTest opens | launch arguments | seconds to wait
set -uo pipefail
cd "$(dirname "$0")/../.."
OUT="$1"; mkdir -p "$OUT"
SHOTS='
home-zcontainer|widgets||9
gallery|gallery||7
home-kestrel|none|-os.homeMenu kestrel|7
home-livecontainer|none|-os.homeMenu livecontainer|7
library|library||6
terminal|run:cat /etc/alpine-release; uname -a; apk --version; ls /; echo done||40
lock|lock:none||6
lock-code|lock:code||6
lock-doodle|lock:doodle||6
lock-pattern|lock:pattern||6
lock-words|lock:words||6
passcode|app:settings,lock||6
home-settings|app:settings,home||6
code|app:code||6
drop|app:drop||6
keys|app:keys||6
pulse|app:pulse||8
credits|app:credits||6
'
python3 Scripts/simulator/seed-home-screen.py "$UDID" > "$OUT/seed.txt" 2>&1 || true
echo "$SHOTS" | while IFS='|' read -r name wish args wait; do
  [ -n "$name" ] || continue
  # shellcheck disable=SC2086
  SIMCTL_CHILD_KESTREL_SHOW="$wish" xcrun simctl launch --terminate-running-process --stdout="$PWD/$OUT/$name.txt" --stderr="$PWD/$OUT/$name.txt" "$UDID" "$BUNDLE_ID" $args < /dev/null
  sleep "$wait"
  xcrun simctl io "$UDID" screenshot --type=jpeg "$OUT/$name.jpg" < /dev/null
  sips -Z 1400 "$OUT/$name.jpg" > /dev/null < /dev/null
  xcrun simctl spawn "$UDID" launchctl list < /dev/null | grep -q "$BUNDLE_ID" || echo "$name: the app ended" >> "$OUT/ended.txt"
done
find ~/Library/Logs/DiagnosticReports -name 'LiveContainer*' -exec cp {} "$OUT/" \; 2>/dev/null || true
