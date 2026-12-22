#!/usr/bin/env bash
# Linux only: puts apple/swift-crypto 5.4.0 at a fixed commit into .build/linux-deps/swift-crypto,
# where the Linux part of Package.swift expects it. (The repository's contract checks allow no
# remote package in Package.swift, so the pin lives here.) Its own dependency swift-asn1 is
# resolved by SwiftPM from swift-crypto's manifest.
set -euo pipefail
want=df01f95c89b1e93435419ed15ffd51c9d98293db  # tag 5.4.0
dir=.build/linux-deps/swift-crypto
if [ "$(git -C "$dir" rev-parse HEAD 2>/dev/null || true)" != "$want" ]; then
  rm -rf "$dir"
  git init -q "$dir"
  git -C "$dir" fetch -q --depth 1 https://github.com/apple/swift-crypto.git "$want"
  git -C "$dir" -c advice.detachedHead=false checkout -q FETCH_HEAD
fi
test "$(git -C "$dir" rev-parse HEAD)" = "$want"
echo "swift-crypto at $want"
