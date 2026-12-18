# Native onb-stamp (onboarding stamp) — local-only (option A), 2026-12-17

Goal: the onboarding step `onb-stamp` (today routed to the mini-program page `subpackageP3/pages/stamp-camera/index/index`
through CheinSessionPage — see CheinUI/Sources/CheinRoute/CheinRoute.swift line ~116) becomes a native SwiftUI screen that
works with NO server call: take/choose a photo, apply the stamp frame, save locally (and to Photos if the user allows),
then continue onboarding. Then add "onb-stamp" to `CheinSessionPage.nativeWhenLive` so it no longer opens the old page.

Design = the existing HTML prototype page `onb-stamp` (proto/pages/onboarding/onboarding.js) and the mini-program
`/Users/fanning/chengyin-promo/chengyinhub-xcx/subpackageP3/pages/stamp-camera/index/*` — copy them, invent nothing.
Code lives in CheinUI/Sources/L01Frame (Onboarding.swift, Catalog.swift). Use CheinDesign components (frozen; additive
kit components only), white primary pill, no UI sounds, haptics via the existing helpers, zh-Hans + en strings.
Camera/photo purpose strings already exist in Config/Info.plist — reuse them.

Build: ONLY via `/usr/bin/lockf -k /Volumes/iOS_Dev_Drive/chein-build/.build.lock` around xcodebuild (see ../xb.sh for
flags; DerivedData /Volumes/iOS_Dev_Drive/chein-build/dd-onb). Run the unit tests for L01Frame (CheinUI/Tests/L01FrameTests).
Check it on simulator 2337B386-AC5F-4417-B8B8-012A8DB888BD (use the photo library; the sim has no camera).
Commit on this branch (native/onb-stamp), don't push. Report: handoff/LANE-ONB-STAMP-REPORT.md.
