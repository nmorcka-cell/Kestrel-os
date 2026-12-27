# Casement: Windows programs in Kestrel OS

Casement runs real Windows programs (`.exe`, `.msi`) on an iPad, inside Kestrel OS. It has no
copy of Windows in it: Wine provides the Windows parts, FEX translates x86 code, and DXMT turns
Direct3D 9 to 11 into Metal.

Its engine is [Madeira](https://github.com/willfaust/Madeira) 0.3.23 by Will Faust and
contributors (GPL v3.0 or later), at commit `8416072d9d65e5169fd330f4893a329d017474bc`, changed
for Kestrel OS on December 27, 2026. The result is a separate app that Kestrel OS downloads and
runs, so the Kestrel OS `.ipa` stays small.

## What is changed

`build/apply.py` makes every change to the Madeira checkout, and stops if the source is not what
it expects:

- Kestrel's own screens (`Sources/`) replace Madeira's library, stores and settings.
- Nothing is sent to or fetched from Madeira's servers: crash reports, logs, Get Help, shared
  settings, game lists and the Discord link are not started, and their address is blanked.
- The app extensions are left out. JIT comes from Kestrel OS's own StikJIT module.
- Pairing on the device and Xbox sign-in (two Rust parts) are replaced by `build/stubs.c`, which
  says that they are not available.

## What is left out, because it is not open

- Apple's Metal Shader Converter (`libmetalirconverter.dylib`), so there is no Direct3D 12.
- Microsoft's `dxil.dll` and Visual C++ runtime. The person can get the runtime from Microsoft's
  own site on the Extra parts page and accepts Microsoft's terms there.

## How it is built

`.github/workflows/windows-engine.yml` builds it on GitHub's Macs:

1. LLVM 15.0.7, FEX, Wine's iPad side and DXMT are compiled from source, and kept between builds.
2. The Windows-side DLL folders (Wine, FEX and DXMT, built from the same commit) come from
   Madeira's own 0.3.23 release, checked by SHA-256.
3. `build/build-app.sh` applies the changes, compiles the app and packs `Casement.ipa`.

Tools: Madeira, LLVM, llvm-mingw, FreeType and Bison. The Mac already has the rest.

## License and source

Casement as a whole is under the GNU General Public License, version 3 (`madeira/COPYING` in the
checkout); parts keep their own licenses, which are all in the app under About. Madeira's source
is at the commit above with its submodules, and Kestrel's changes are in this folder.
Includes work from BCD by thebcd69 (https://github.com/thebcd69/bcd-games).
Kestrel OS is under the GNU AGPL v3.0; Casement is a separate program that it starts.

## Trying it

`Test/first.c` is a small program that prints a line, writes a file and opens a window. Casement
puts it in `C:\Installers\First program`, in a 64-bit and a 32-bit version. Try it before
anything large.
