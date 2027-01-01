#!/usr/bin/env bash
# Run from the app repository root with the chengyinhub-xcx directory as the argument.
set -euo pipefail
swift build -j 4 --target QuestifyCore
build=$(swift build --show-bin-path)
objects=()
for module in QuestifyCore LinuxPrelude CryptoKit Combine os Crypto CryptoBoringWrapper CCryptoBoringSSL CXKCP CXKCPShims SwiftASN1; do
    if [[ -d "$build/$module.build" ]]; then
        while IFS= read -r -d '' object; do objects+=("$object"); done < <(find "$build/$module.build" -name '*.o' -print0)
    fi
done
swiftc -I "$build/Modules" -I Tests/LinuxShims/zlib scripts/playkit-a3/compare.swift "${objects[@]}" -lz -Xlinker -lstdc++ -o "$build/playkit-a3"
node scripts/playkit-a3/reference.cjs "${1:?Pass chengyinhub-xcx}" | "$build/playkit-a3"
