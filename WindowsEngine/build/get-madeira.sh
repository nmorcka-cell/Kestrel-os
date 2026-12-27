#!/bin/bash
# Gets Madeira at the pinned commit into ./madeira, with the named submodules.
set -euo pipefail
: "${MADEIRA_COMMIT:?}"
if [ ! -d madeira/.git ]; then
  mkdir -p madeira
  git -C madeira init -q
  git -C madeira remote add origin https://github.com/willfaust/Madeira.git
fi
git -C madeira fetch -q --depth 1 origin "$MADEIRA_COMMIT"
git -C madeira checkout -q -f "$MADEIRA_COMMIT"
for m in "$@"; do
  git -C madeira submodule update --init --recursive --depth 1 "$m"
done
git -C madeira log -1 --format='Madeira %H'
