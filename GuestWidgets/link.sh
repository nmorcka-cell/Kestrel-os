#!/bin/bash
# Compiles KestrelWidgets. Usage: link.sh <SDK> <target> <work folder> <library to make> <its install name>
set -euo pipefail
cd "$(dirname "$0")"
SW=(xcrun swiftc -swift-version 5 -sdk "$1" -target "$2" -module-name KestrelWidgets)
# Library evolution makes the compiler write a description of the public
# property kestrelFamily, which hooks.c needs by name.
"${SW[@]}" -O -wmo -parse-as-library -enable-library-evolution -emit-object KestrelWidgets.swift -o "$3/KestrelWidgets.o"
FAMILY="$(xcrun nm "$3/KestrelWidgets.o" | awk '$NF ~ /kestrelFamily.*vpMV$/ { print $NF }' | grep -v ToSet | head -n 1)"
test -n "$FAMILY" || { echo "no description of kestrelFamily"; xcrun nm "$3/KestrelWidgets.o" | grep kestrelFamily; exit 1; }
xcrun clang -target "$2" -isysroot "$1" -O2 "-DFAMILY_SYMBOL=\"$FAMILY\"" -c hooks.c -o "$3/hooks.o"
"${SW[@]}" -emit-library "$3/KestrelWidgets.o" "$3/hooks.o" -Xlinker -install_name -Xlinker "$5" -o "$4"
