#!/bin/bash
# Makes KestrelWidgets.framework for the iPad. Usage: GuestWidgets/build.sh <output folder>
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p "$1"; OUT="$(cd "$1" && pwd)"
FW="$OUT/KestrelWidgets.framework"; rm -rf "$FW"; mkdir -p "$FW"
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"; T=arm64-apple-ios26.0
xcrun --sdk iphoneos clang -target $T -isysroot "$SDK" -O2 -c hooks.c -o "$OUT/hooks.o"
xcrun --sdk iphoneos swiftc -swift-version 5 -O -sdk "$SDK" -target $T -emit-library -module-name KestrelWidgets \
  KestrelWidgets.swift "$OUT/hooks.o" \
  -Xlinker -install_name -Xlinker @rpath/KestrelWidgets.framework/KestrelWidgets -o "$FW/KestrelWidgets"
rm -f "$OUT/hooks.o"
cat > "$FW/Info.plist" <<I
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>app.kestrel.widgets</string>
<key>CFBundleName</key><string>KestrelWidgets</string>
<key>CFBundleExecutable</key><string>KestrelWidgets</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>MinimumOSVersion</key><string>26.0</string>
</dict></plist>
I
strip -x "$FW/KestrelWidgets"; codesign -f -s - "$FW"; ls -l "$FW"
