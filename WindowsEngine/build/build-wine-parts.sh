#!/bin/bash
# Builds the Wine side that is linked into the app, into ./wine-parts.
set -euo pipefail
top="$PWD"; m="$top/madeira"
brew list bison >/dev/null 2>&1 || brew install bison
# Homebrew's LLVM where the Mac has one, or else the one from llvm-mingw.
llvm="$(ls -d "$(brew --prefix)"/opt/llvm@* 2>/dev/null | sort -V | tail -n 1)"
[ -x "$llvm/bin/llvm-objcopy" ] || llvm="$m/toolchains/llvm-mingw-20260421-ucrt-macos-universal"
export PATH="$(brew --prefix bison)/bin:$PATH"
"$m/tools/build/setup-llvm-mingw.sh"
"$m/tools/build/build-wine.sh"
"$m/tools/build/build-freetype-ios.sh"
"$m/build/gnutls-ios/build.sh"
"$m/tools/build/sync-gnutls-libs.sh"
"$m/build/ffmpeg/build.sh"
# Only llvm-objcopy is wanted from Homebrew's LLVM, never its clang.
mkdir -p "$top/bin"; ln -sf "$llvm/bin/llvm-objcopy" "$top/bin/llvm-objcopy"
export PATH="$top/bin:$PATH"
"$m/build/wineserver/build.sh"
"$m/build/ntdll-unix/build.sh"
"$m/build/win32u-unix/build.sh"
mkdir -p "$top/wine-parts"
cp "$m"/app/Madeira/lib{wineserver,ntdll_unix,win32u_unix,gmp,nettle,hogweed,gnutls,avformat,avcodec,swresample,avutil}.a "$top/wine-parts/"
cp "$m/wine/nls/icudtl.dat" "$top/wine-parts/"
# Casement's own first program, 64-bit and 32-bit.
cc="$m/toolchains/llvm-mingw-20260421-ucrt-macos-universal/bin"
"$cc/x86_64-w64-mingw32-clang" -O2 -s -o "$top/wine-parts/first-64bit.exe" "$top/WindowsEngine/Test/first.c" -lgdi32 -luser32
"$cc/i686-w64-mingw32-clang" -O2 -s -o "$top/wine-parts/first-32bit.exe" "$top/WindowsEngine/Test/first.c" -lgdi32 -luser32
ls -l "$top/wine-parts"
