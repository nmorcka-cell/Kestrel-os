#!/bin/bash
# Builds the Linux engine from iSH's source and Kestrel's glue.
# Usage: Linux/build.sh <iphoneos|iphonesimulator|macosx> <output folder>
#   iphoneos, iphonesimulator: makes <output folder>/KestrelLinux.framework
#   macosx: makes <output folder>/kltest, the engine's test program
# Needs a Mac with Xcode, and: brew install llvm lld meson ninja
set -euo pipefail
PLATFORM="$1"; OUT="$2"
HERE="$(cd "$(dirname "$0")" && pwd)"
pin() { awk -v k="$1" '$1 == k { print $2 }' "$HERE/pins.txt"; }
WORK="${KESTREL_LINUX_WORK:-${TMPDIR:-/tmp}/kestrel-linux}"
SRC="$WORK/ish"
COMMIT="$(pin ish_commit)"
mkdir -p "$WORK" "$OUT"; OUT="$(cd "$OUT" && pwd)"

if [ "$(git -C "$SRC" rev-parse HEAD 2>/dev/null || true)" != "$COMMIT" ]; then
  rm -rf "$SRC"
  git init -q "$SRC"
  git -C "$SRC" remote add origin "$(pin ish_repo)"
  git -C "$SRC" fetch -q --depth 1 origin "$COMMIT"
  git -C "$SRC" checkout -q FETCH_HEAD
  git -C "$SRC" submodule update --init --depth 1 deps/libarchive
fi

# KESTREL_ARCH=x86_64 is for the simulator of an Intel Mac.
ARCH="${KESTREL_ARCH:-arm64}"; CPU=aarch64; [ "$ARCH" = x86_64 ] && CPU=x86_64
SDK="$(xcrun --sdk "$PLATFORM" --show-sdk-path)"
case "$PLATFORM" in
  iphoneos)        TARGET=$ARCH-apple-ios17.5 ;;
  iphonesimulator) TARGET=$ARCH-apple-ios17.5-simulator ;;
  macosx)          TARGET=$ARCH-apple-macos14.0 ;;
  *) echo "Unknown platform $PLATFORM"; exit 2 ;;
esac
FLAGS=(-target "$TARGET" -isysroot "$SDK")
BUILD="$WORK/build-$PLATFORM"
rm -rf "$BUILD"
quoted() { local out=""; for a in "$@"; do out+="'$a', "; done; echo "${out%, }"; }
cat > "$WORK/cross-$PLATFORM.txt" <<EOF
[binaries]
c = ['xcrun', '--sdk', '$PLATFORM', 'clang']
ar = 'ar'
[host_machine]
system = 'darwin'
cpu_family = '$CPU'
cpu = '$CPU'
endian = 'little'
[built-in options]
c_args = [$(quoted "${FLAGS[@]}" -Wno-everything)]
c_link_args = [$(quoted "${FLAGS[@]}")]
[properties]
needs_exe_wrapper = true
EOF
export CC_FOR_BUILD="xcrun --sdk macosx clang"
meson setup "$BUILD" "$SRC" --cross-file "$WORK/cross-$PLATFORM.txt" \
  -Dbuildtype=release -Db_ndebug=false -Dlog_handler=os_log
ninja -C "$BUILD" libish.a libish_emu.a libfakefs.a

DEFS=(-DENGINE_ASBESTOS=1 -DLOG_HANDLER_OS_LOG=1 "-DKL_ENGINE_VERSION=\"${COMMIT:0:7}\"")
INC=(-I"$SRC" -I"$BUILD" -I"$HERE" -I"$SRC/deps/libarchive/libarchive")
CC=(xcrun --sdk "$PLATFORM" clang "${FLAGS[@]}" -std=gnu11 -O2 -fvisibility=hidden "${DEFS[@]}" "${INC[@]}" -Wno-switch)
OBJ="$BUILD/glue"; mkdir -p "$OBJ"
"${CC[@]}" -Wall -c "$HERE/kl.c" -o "$OBJ/kl.o"
"${CC[@]}" -Wall -fobjc-arc -c "$HERE/kl_apple.m" -o "$OBJ/kl_apple.o"
"${CC[@]}" -c "$SRC/tools/fakefs.c" -o "$OBJ/fakefs.o"
LIBS=("$BUILD/libish.a" "$BUILD/libish_emu.a" "$BUILD/libfakefs.a" -lsqlite3 -larchive -lresolv -framework Foundation)

if [ "$PLATFORM" = macosx ]; then
  "${CC[@]}" -c "$HERE/test.c" -o "$OBJ/test.o"
  "${CC[@]}" "$OBJ"/{kl,kl_apple,fakefs,test}.o "${LIBS[@]}" -o "$OUT/kltest"
  exit 0
fi

"${CC[@]}" -fobjc-arc -c "$SRC/app/PasteboardDevice.m" -o "$OBJ/PasteboardDevice.o"
FW="$OUT/KestrelLinux.framework"
rm -rf "$FW"; mkdir -p "$FW"
"${CC[@]}" -dynamiclib -install_name @rpath/KestrelLinux.framework/KestrelLinux \
  -Wl,-exported_symbol,'_kl_*' -Wl,-dead_strip \
  "$OBJ"/{kl,kl_apple,fakefs,PasteboardDevice}.o "${LIBS[@]}" -framework UIKit \
  -o "$FW/KestrelLinux"
cp "$SRC/LICENSE.md" "$FW/iSH-LICENSE.md"
cp "$SRC/LICENSE.IOS" "$FW/iSH-LICENSE.IOS"
cat > "$FW/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>app.kestrel.linux</string>
<key>CFBundleName</key><string>KestrelLinux</string>
<key>CFBundleExecutable</key><string>KestrelLinux</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>MinimumOSVersion</key><string>17.5</string>
</dict></plist>
EOF
strip -x "$FW/KestrelLinux"
codesign -f -s - "$FW"
nm -gU "$FW/KestrelLinux"
ls -l "$FW"
