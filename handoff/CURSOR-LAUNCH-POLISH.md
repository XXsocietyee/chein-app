# Cursor lane: launch polish (small native fixes before build 24)

Worktree `~/chein-cur-polish`, branch `cursor/launch-polish` (from `origin/native/launch-1217`). Push after every commit.
Never use `/Volumes/iOS_Dev_Drive`. **Do not run xcodebuild locally.** Compile check: push, then
`gh workflow run cheinui-compile.yml --ref cursor/launch-polish`, read failures with `gh run view --log-failed`,
fix until green. The launch lane merges this branch before archiving build 24 — keep every change small and safe.

Read `docs/release/LAUNCH-STATUS.md` ("Still open") first.

## Work
1. **onb-stamp:** update `NSPhotoLibraryAddUsageDescription` (and its zh/en InfoPlist strings) to also cover the
   first-stamp photo, and update the contract check that pins it. Wire `OnbStampStore.standard.load()` so the
   passport stamp shows the photo the player took at onboarding (only where the passport already shows the
   first stamp; no new UI).
2. **ICP:** `App/SettingsAboutView.swift` (or the CheinUI About page that is live) gets an ICP 备案号 row read from
   a config key (`QUESTIFY_ICP_FILING`, empty by default → row hidden). Do not invent a number.
3. **Release entitlements:** remove `com.apple.developer.in-app-payments` from the Release entitlements (this
   version takes no payment; matches `docs/release/app-review-notes.md`). Keep SIWA, push, app group. Coordinate:
   the launch lane may already have done this — `git fetch` and check `origin/native/launch-1217` first.
4. **Release readiness grep** (report only, don't fix big things): placeholder strings shipping in Release
   (`PLACEHOLDER`, `TODO`, `lorem`, `测试`, `invalid.example`), debug menus reachable in Release, any production
   URL other than `https://www.chengyinhub.com/prod-api/`. List them in the report with file:line.
5. Report `handoff/CURSOR-LAUNCH-POLISH-REPORT.md`.
