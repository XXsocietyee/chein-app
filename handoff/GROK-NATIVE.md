# Grok native lanes (2026-12-17) — compile locally, fix until green

You work in your own checkout (path in your prompt) on the branch already checked out (`native/<lane>`). Commit
there; do not push. End commit messages with `Co-Authored-By: Grok <noreply@x.ai>`.

## Build (fast: shared compile cache, ~1.5–10 min)
`/Volumes/iOS_Dev_Drive/chein-build/xb.sh <your checkout> <your checkout>/../<lane>-app.log`
prints `BUILD SUCCEEDED` / `BUILD FAILED`. Errors:
`grep -oE "(App|CheinUI|Core)/[^ ]*: error: .*" <log> | sort -u`. Extra xcodebuild args go after the log path
(e.g. `-scheme QuestifyAppUnitTests build-for-testing` — see N1). Run builds in the foreground, one at a time per lane.

## Rules
- `CheinUI/Sources/CheinDesign` is FROZEN — never edit it. Use its tokens/components only.
- Lanes own their folders (`CheinUI/Sources/L<nn><Name>`); `CheinRoute.swift` only to add page ids to
  `CheinSessionPage.nativeWhenLive`; `App/` only for `CheinData<Lane>Live.swift` live providers (register in
  `App/CheinDataLiveRegistry.swift`).
- No production writes, no new endpoints; use existing Core services. Keep fixtures when no provider is registered.
- Copy: `CheinCopy(zh:en:)`; zh from the HTML/mini-program, English from `proto/i18n.js`.
- Owner rules: white primary pills, Revolut-style dark pop-ups, haptics not sounds, buttons not swipes.

## Lanes
### N1 — unit-test targets compile
The old Questify screens were retired (commit b5040145e: 139 App files, 79 unit-test files, 423 UI tests removed).
The app target builds; the test targets were never compiled since. Make them compile:
- `xb.sh <checkout> <log> -scheme QuestifyAppUnitTests build-for-testing` (if the scheme name differs, list schemes
  with `xcodebuild -list -project Questify.xcodeproj`), and the UI test target (`NativeShellSmokeUITests`).
- Fix references to deleted App types by removing only the test methods (or whole files when nothing is left) that
  test deleted UI. Never delete Core tests or tests of code that still exists; if a test needs an App type that was
  deleted but its subject still exists, restore the minimal type instead and say so.
- Also `cd CheinUI && swift build` is not possible (iOS-only) — instead build the CheinUI test targets via
  `xcodebuild -scheme CheinUI-Package -destination 'generic/platform=iOS Simulator' build-for-testing` with the
  same flags as xb.sh (copy them).
- Report: what you removed/restored and why, in `handoff/GROK-N1-REPORT.md`.

### N2 — native club roles + 导演台 (from the merged HTML)
Source of truth: `proto/pages/clubs-a/detail.js`, `proto/pages/clubs-b/club-director.js` (and helpers),
`handoff/GROK-CLUB-ROLES-REPORT.md` (role × state table). Port into `CheinUI/Sources/L08Clubs` (club-detail role
states, owner stage card, admin scoped tools, publish topic/event entry with club preselected) and the director
console as a new page `club-director` (in L09ClubOffice or L08 — follow where club-workbench lives) with its states
and sheets. Add the new states to the lanes' `CheinPageSpec` catalogues. The owner has not approved this HTML yet —
keep it easy to adjust (small view structs). Report: `handoff/GROK-N2-REPORT.md` (states ported, gaps).

### N3 — pages wave 3 left on old screens / unfinished
Read `handoff/CLOUD-DATA.md` (Wave 3 section) and the PR bodies of #470–#473 (`gh pr view <n>`), plus
`CheinSessionPage.nativeWhenLive` in `CheinUI/Sources/CheinRoute/CheinRoute.swift` (ids NOT in it still open old
screens when signed in; known: publish-topic, topic-merchant-info, topic-merchant-apply, impact-memory, onb-stamp —
skip impact-memory and onb-stamp, owner decision pending). Finish what those PRs list as not done (club admin pages
club-badges / club-edit / club-roles / club-group-code / club-notify / club-ai-plan, roam-session walk steps,
publish-topic submit, topic-merchant-info / -apply), using existing Core services. Add finished ids to
`nativeWhenLive`. Report: `handoff/GROK-N3-REPORT.md` (page | now native? | what's still missing + why).
