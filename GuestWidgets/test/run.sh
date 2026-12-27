#!/bin/bash
# Tests KestrelWidgets in an iPad simulator on a Mac. Usage: GuestWidgets/test/run.sh <folder for results>
set -uo pipefail
OUT="$1"; mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
cd "$(dirname "$0")/.."
ARCH="$(uname -m)"; SDK="$(xcrun --sdk iphonesimulator --show-sdk-path)"
A="$(mktemp -d)/Host.app"; mkdir -p "$A"
SW=(xcrun --sdk iphonesimulator swiftc -swift-version 5 -sdk "$SDK" -target "$ARCH-apple-ios26.0-simulator")
{
  grep -ho "_\$s9WidgetKit[0-9A-Za-z_]*ConfigurationV4kind[0-9A-Za-z_]*" "$SDK/System/Library/Frameworks/WidgetKit.framework/WidgetKit.tbd" | sort -u
  grep -ho "_\$s7SwiftUI4View[0-9A-Za-z_]*containerBackground[0-9A-Za-z_]*" "$SDK"/System/Library/Frameworks/SwiftUI*.framework/*.tbd | sort -u
  grep -rho "_\$s[0-9A-Za-z_]*12widgetFamily[0-9A-Za-z_]*" "$SDK"/System/Library/Frameworks/{WidgetKit,SwiftUI,SwiftUICore}.framework/*.tbd | sort -u
  I="$(find "$SDK/System/Library/Frameworks/WidgetKit.framework/Modules/WidgetKit.swiftmodule" -name "*$ARCH*simulator*.swiftinterface" | head -n 1)"
  grep -n -B2 -A3 "widgetFamily\|_ForWidget\|WidgetPreviewContext" "$I"
  sed -n '/struct TimelineProviderContext/,/^}/p; /struct StaticConfiguration/,/^}/p; /struct AppIntentConfiguration/,/^}/p; /struct IntentConfiguration/,/^}/p' "$I"
} > "$OUT/symbols.txt"
xcrun --sdk iphonesimulator clang -target "$ARCH-apple-ios26.0-simulator" -isysroot "$SDK" -c hooks.c -o "$A/../hooks.o" &&
"${SW[@]}" -O -emit-library -module-name KestrelWidgets KestrelWidgets.swift "$A/../hooks.o" -Xlinker -install_name -Xlinker @executable_path/KestrelWidgets.dylib -o "$A/KestrelWidgets.dylib" &&
"${SW[@]}" -O -emit-library -parse-as-library -module-name SampleWidgets test/SampleWidgets.swift -Xlinker -install_name -Xlinker @executable_path/SampleWidgets.dylib -o "$A/SampleWidgets.dylib" &&
"${SW[@]}" -parse-as-library -module-name Host test/Host.swift -o "$A/Host" || { echo "COMPILE FAILED"; exit 1; }
cat > "$A/Info.plist" <<'I'
<?xml version="1.0"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>k.widgets.test</string><key>CFBundleExecutable</key><string>Host</string><key>CFBundleName</key><string>Host</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleVersion</key><string>1</string><key>CFBundleShortVersionString</key><string>1</string><key>MinimumOSVersion</key><string>26.0</string><key>UIDeviceFamily</key><array><integer>1</integer><integer>2</integer></array><key>UILaunchScreen</key><dict/></dict></plist>
I
codesign -f -s - "$A/KestrelWidgets.dylib" "$A/SampleWidgets.dylib"; codesign -f -s - "$A"
ID=$(xcrun simctl list devices available | grep -E "iPad (Pro|Air)" | tail -n 1 | grep -oE "[0-9A-F]{8}-[0-9A-F-]{27}")
xcrun simctl boot "$ID"; xcrun simctl bootstatus "$ID"; xcrun simctl install "$ID" "$A"
xcrun simctl launch --stdout="$OUT/log.txt" --stderr="$OUT/log.txt" "$ID" k.widgets.test
for _ in $(seq 60); do sleep 2; grep -q "DONE" "$OUT/log.txt" && break; done
cat "$OUT/log.txt"
cp -R "$(xcrun simctl get_app_container "$ID" k.widgets.test data)/Documents/out" "$OUT/" 2>/dev/null
sleep 3; find ~/Library/Logs/DiagnosticReports -name 'Host*' -exec cp {} "$OUT/" \; 2>/dev/null
grep -q "DONE [1-9]" "$OUT/log.txt"
