#!/bin/bash
# Downloads the pinned Alpine Linux root filesystem and checks it.
# Usage: Linux/rootfs.sh <output file>
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
pin() { awk -v k="$1" '$1 == k { print $2 }' "$HERE/pins.txt"; }
curl -sSfL --retry 4 "$(pin alpine_url)" -o "$1"
GOT="$( (shasum -a 256 "$1" 2>/dev/null || sha256sum "$1") | cut -d' ' -f1)"
WANT="$(pin alpine_sha256)"
if [ "$GOT" != "$WANT" ]; then echo "Alpine checksum mismatch: got $GOT, want $WANT"; exit 1; fi
