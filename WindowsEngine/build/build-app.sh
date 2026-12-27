#!/bin/bash
# Builds Casement.ipa from a patched Madeira checkout and the built parts.
# CHECK_ONLY=1 stops before the parts are needed: it only compiles the code.
set -euo pipefail
top="$PWD"; m="$top/madeira"; app="$m/app/Madeira"; own="$top/WindowsEngine"
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"

# Madeira's own release carries the Windows-side files (Wine, FEX and DXMT DLLs)
# built from this same commit. They are taken from there.
rel="$top/release"
if [ "${CHECK_ONLY:-0}" != 1 ]; then
  if [ ! -f "$rel/ok" ]; then
    mkdir -p "$rel"
    curl -sSfL https://github.com/willfaust/Madeira/releases/download/v0.3.23/Madeira-0.3.23.ipa -o "$rel/m.ipa"
    echo "5f00b818f52b98952b84dd5f21f05fa627799818d594160f9695f1e14306364a  $rel/m.ipa" | shasum -a 256 -c -
    unzip -qo "$rel/m.ipa" 'Payload/Madeira.app/arm64ec-windows/*' 'Payload/Madeira.app/aarch64-windows/*' \
      'Payload/Madeira.app/i386-windows/*' 'Payload/Madeira.app/openal/*' 'Payload/Madeira.app/x86_64-opengl/*' \
      'Payload/Madeira.app/webwindow/*' -d "$rel"
    touch "$rel/ok"
  fi
  for farm in arm64ec-windows aarch64-windows i386-windows openal x86_64-opengl webwindow; do
    mkdir -p "$app/$farm"; cp -R "$rel/Payload/Madeira.app/$farm/" "$app/$farm/"
  done
else
  for farm in i386-windows openal x86_64-opengl webwindow; do mkdir -p "$app/$farm"; [ -n "$(ls "$app/$farm")" ] || echo check > "$app/$farm/README"; done
fi

python3 -I "$own/build/apply.py" "$m" "$own"
bash "$m/build/stage-licenses.sh"

# The two parts that are left out.
xcrun -sdk iphoneos clang -arch arm64 -isysroot "$sdk" -miphoneos-version-min=17.0 -O2 -w -I"$app" -c "$own/build/stubs.c" -o "$top/stubs.o"
xcrun -sdk iphoneos ar rcs "$app/libmadeira_rppairing.a" "$top/stubs.o"
printf 'static int casement_unused __attribute__((unused));\n' > "$top/empty.c"
xcrun -sdk iphoneos clang -arch arm64 -isysroot "$sdk" -miphoneos-version-min=17.0 -c "$top/empty.c" -o "$top/empty.o"
xcrun -sdk iphoneos ar rcs "$app/libmadeira_xodus.a" "$top/empty.o"

if [ "${CHECK_ONLY:-0}" != 1 ]; then
  cp "$top"/wine-parts/*.a "$top"/graphics-parts/libdxmt_combined.a "$app/"
  cp "$top/wine-parts/icudtl.dat" "$app/nls/"
fi

set +e
xcodebuild -project "$m/app/Madeira.xcodeproj" -target Madeira -configuration Debug -sdk iphoneos \
  SYMROOT="$top/out" OBJROOT="$top/obj" IPHONEOS_DEPLOYMENT_TARGET=18.0 \
  MADEIRA_BUNDLE_IDENTIFIER=org.kestrelos.casement MARKETING_VERSION=1.0 CURRENT_PROJECT_VERSION="${GITHUB_RUN_NUMBER:-1}" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY='' -IDEBuildingContinueBuildingAfterErrors=YES build > "$top/xcodebuild.log" 2>&1
status=$?
set -e
grep -E '(error|fatal error):|^ld: |Undefined symbols|"_[A-Za-z0-9_$]+", referenced|BUILD ' "$top/xcodebuild.log" | sort -u | head -80 || true
if [ "${CHECK_ONLY:-0}" = 1 ]; then
  # FEX's own settings file exists only after FEX is built, which this check doesn't need.
  if grep -E '\.(swift|m|mm|c|cpp|h):[0-9]+:[0-9]+: (fatal )?error:' "$top/xcodebuild.log" | grep -qv ConfigValues.inl; then exit 1; fi
  grep -cE '^SwiftCompile |^CompileSwift ' "$top/xcodebuild.log" || true
  # It can only be the missing libraries that stop it.
  grep -qE '^Ld .*Madeira|library .* not found|Undefined symbols' "$top/xcodebuild.log" || { tail -30 "$top/xcodebuild.log"; exit 1; }
  echo "The code compiles."; exit 0
fi
[ "$status" = 0 ] || exit "$status"

out="$top/out/Debug-iphoneos/Madeira.app"
mkdir -p "$out/first-program"
cp "$top"/wine-parts/first-*.exe "$own/Test/first.c" "$out/first-program/"
rm -rf "$out/PlugIns" "$out/Extensions" "$out/Frameworks/StikJIT.framework"
# Debug information in the Windows files is not needed on the iPad.
strip="$(ls "$(brew --prefix)"/opt/llvm@*/bin/llvm-strip 2>/dev/null | sort -V | tail -n 1)"
[ -x "$strip" ] || { "$m/tools/build/setup-llvm-mingw.sh"; strip="$m/toolchains/llvm-mingw-20260421-ucrt-macos-universal/bin/llvm-strip"; }
find "$out"/{arm64ec,aarch64,i386}-windows "$out/x86_64-opengl" "$out/openal" -type f \( -name '*.dll' -o -name '*.exe' -o -name '*.drv' -o -name '*.sys' -o -name '*.ocx' -o -name '*.cpl' -o -name '*.acm' -o -name '*.ax' \) \
  -exec "$strip" --strip-debug {} \; 2>/dev/null || true
xcrun strip -S -x "$out/Madeira" 2>/dev/null || true
# No closed Apple or Microsoft files.
bad="$(find "$out" -iname 'libmetalirconverter*' -o -iname 'dxil.dll' -o -iname 'vcruntime140*.dll' -path '*x86_64-vcruntime*')"
[ -z "$bad" ] || { echo "Closed files are still inside:"; echo "$bad"; exit 1; }
find "$out" -name '*.dylib' -exec codesign --force --sign - {} \;
codesign --force --sign - --entitlements "$own/Casement.entitlements" "$out"
for f in Madeira prefix-template.tar.gz madeira-jit.js aarch64-windows/cmd.exe aarch64-windows/conhost.exe aarch64-windows/start.exe aarch64-windows/msiexec.exe \
         aarch64-windows/explorer.exe aarch64-windows/services.exe arm64ec-windows/xtajit64.dll i386-windows/msiexec.exe i386-windows/msi.dll nls/icudtl.dat; do
  [ -s "$out/$f" ] || { echo "Missing in the app: $f"; exit 1; }
done
du -sh "$out"/* | sort -h | tail -25
rm -rf "$top/dist"; mkdir -p "$top/dist/Payload"
ditto "$out" "$top/dist/Payload/Casement.app"
(cd "$top/dist" && /usr/bin/zip -qry -9 Casement.ipa Payload && rm -rf Payload)
ls -l "$top/dist"; shasum -a 256 "$top/dist/Casement.ipa"
