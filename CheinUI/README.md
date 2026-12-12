# CheinUI

SwiftUI lanes for the 城瘾 prototype at `proto/` (v36). Screens import `CheinDesign` only.

Each lane is one library and one test target. A lane writes files only under `Sources/<Lane>/`. The test contract in `Tests/<Lane>Tests/Contract.swift` is the page list. Fill `Catalog.swift` in the same order, with the states registered on that page in `proto/pages/`.

`swift test --filter L01Frame` from this directory.

Do not edit `Package.swift`, `Sources/CheinDesign`, `proto/`, `handoff/`, `App/`, or `Core/`. Cross-screen navigation uses `CheinLink.to` with a page id. Copy is `CheinCopy` (zh and en). Haptics are `CheinHaptic` only.
