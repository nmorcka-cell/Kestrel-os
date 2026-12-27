#!/usr/bin/env python3
"""Compares the signing engine in this repo with LiveContainer's own build.

Usage: signer_provenance.py <SideStoreApp.framework> <SideStore.ipa>

The engine is SideStore, built by LiveContainer's public workflow and turned
into a library (which rewrites the Mach-O header and load commands, never the
code). So each section of the two files is compared, and every resource file.
Nothing from either file is run.
"""
import hashlib
import os
import plistlib
import struct
import sys
import zipfile


def sections(data):
    magic, _, _, _, count, _, _, _ = struct.unpack_from('<8I', data, 0)
    if magic != 0xFEEDFACF:
        sys.exit('not a thin 64-bit Mach-O file')
    found, at = {}, 32
    for _ in range(count):
        command, size = struct.unpack_from('<2I', data, at)
        if command == 0x19:  # LC_SEGMENT_64
            for i in range(struct.unpack_from('<I', data, at + 64)[0]):
                head = at + 72 + i * 80
                name = data[head:head + 16].rstrip(b'\0').decode()
                segment = data[head + 16:head + 32].rstrip(b'\0').decode()
                length = struct.unpack_from('<Q', data, head + 40)[0]
                offset, _, _, _, flags = struct.unpack_from('<5I', data, head + 48)
                if flags & 0xFF in (1, 12, 18):  # zero-filled, nothing in the file
                    continue
                found[f'{segment},{name}'] = hashlib.sha256(data[offset:offset + length]).hexdigest()
        at += size
    return found


def main():
    framework, ipa = sys.argv[1:3]
    with zipfile.ZipFile(ipa) as archive:
        root = next(n for n in archive.namelist() if n.count('/') == 2 and n.endswith('.app/Info.plist'))[:-len('Info.plist')]
        theirs = {n[len(root):]: archive.read(n) for n in archive.namelist() if n.startswith(root) and not n.endswith('/')}
    ours = {}
    for folder, _, files in os.walk(framework):
        for name in files:
            path = os.path.join(folder, name)
            with open(path, 'rb') as f:
                ours[os.path.relpath(path, framework)] = f.read()
    mine, original = sections(ours['SideStore']), sections(theirs['SideStore'])
    bad = [k for k in sorted(set(mine) | set(original)) if mine.get(k) != original.get(k)]
    print(f'code and data sections: {len(mine)} here, {len(original)} there, {len(bad)} different')
    for key in bad:
        print('  differs:', key)
    skip = ('_CodeSignature/', 'PlugIns/', 'SC_Info/')
    names = sorted(n for n in set(ours) | set(theirs) if n != 'SideStore' and not any(s in n for s in skip))
    changed = [n for n in names if n in ours and n in theirs and ours[n] != theirs[n]]
    print(f'other files: {len(names)}, changed: {changed}')
    for name in changed:
        if ours[name][:4] == theirs[name][:4] == b'\xcf\xfa\xed\xfe':
            one, two = sections(ours[name]), sections(theirs[name])
            print(f'  {name}: sections that differ:', [k for k in sorted(set(one) | set(two)) if one.get(k) != two.get(k)])
        elif name.endswith('.plist'):
            one, two = plistlib.loads(ours[name]), plistlib.loads(theirs[name])
            for key in sorted(k for k in set(one) | set(two) if one.get(k) != two.get(k)):
                print(f'  {name}: {key}: {two.get(key)!r} -> {one.get(key)!r}'[:600])
    print('only here:', [n for n in names if n not in theirs])
    print('only there:', [n for n in names if n not in ours])
    print('sha256 here:', hashlib.sha256(ours['SideStore']).hexdigest())
    sys.exit(1 if '__TEXT,__text' in bad else 0)


main()
