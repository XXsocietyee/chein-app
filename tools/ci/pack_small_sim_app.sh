#!/bin/bash
# pack_small_sim_app.sh <ad-hoc signed Questify.app> <output path without extension>
# Packs a copy of the simulator app without debug symbols, for a quicker download (about 220 MB instead of 400).
# Stripping breaks the signature, so the copy is signed again; the entitlements section must stay as it was.
set -euo pipefail
src=$1; out=$2; w=$(mktemp -d)
cp -Rc "$src" "$w/Questify.app"
app="$w/Questify.app"
strip -x -S -T "$app/Questify.debug.dylib" 2>/dev/null
codesign --force --sign - "$app/Questify.debug.dylib"
codesign --force --sign - --preserve-metadata=identifier,entitlements,flags "$app"
codesign --verify --deep --strict "$app"
xcrun segedit "$src/Questify" -extract __TEXT __entitlements "$w/a.plist"
xcrun segedit "$app/Questify" -extract __TEXT __entitlements "$w/b.plist"
cmp "$w/a.plist" "$w/b.plist"
if command -v zstd >/dev/null; then tar -C "$w" -cf - Questify.app | zstd -10 -T0 -q -o "$out.tar.zst"; else ditto -c -k --keepParent "$app" "$out.zip"; fi
ls -l "$out".*
rm -rf "$w"
