# CRIT-RESULT report: L07 result/share and P07 deep links

Branch `crit/result-share`, created from `origin/native/launch-1217`.

Evidence levels:
- SOURCE_EXISTS: the code is written.
- COMPILED: the CheinUI package builds for the iOS simulator triple, plus the CI `cheinui-compile.yml` run named in the CI section.
- DEVICE_VERIFIED: tested on a device. Nothing in this lane has reached that level.

## Commits

| Commit | What |
|---|---|
| `e41d72ba5` | Cherry-pick of `e322fe937` from `cursor/launch-polish`: `CheinShareLink` and `QUESTIFY_SHARE_BASE_URL` |
| `1fd87fb2b` | Deep links consumed at the native root |
| `6baaecb90` | `docs/release/AASA.md` |
| `da624164f` | Play share sheet: real ShareLink plus 3:4 / 9:16 image export |
| `7ad84854b` | Result page reads the server run report |

## L07: result and share

1. **The result page reads the server completion record. Status: COMPILED.**
   - The live-play success and ended states now show `L19FinishRecordView`.
   - That view loads `L19FinishRecordData` for the run's `L19PlayScope`.
   - It is backed by `App/CheinDataL19FinishLive.swift`, which calls `GET /api/play/player-journey/report` through `playerJourneySource()` and `PlayerJourneyProjection.report`.
   - It shows outcome, date, stations, elapsed time, score, rank, medal, ending quote and stamps. There is a skeleton while loading and a mask with retry or back on failure.
   - Nothing is taken from local state, so the same run reopens unchanged on any device.
   - Offline or demo sessions with no `livePlay` keep the old local finish view.
   - **Backend gap:** `PlayerRunReportVO` does not carry completion XP. XP lives only in `topic_completion_xp_award`, which is exposed through `/api/registration/explore-completion` and needs a registration and a lease.
     - The client already reads an optional `earnedXp` key and shows it when present.
     - The backend should add `earnedXp` to the report. Until it does, the XP row stays hidden.
2. **The share panel uses a real ShareLink, and its link is configurable and hidden when unset. Status: COMPILED.**
   - `L20Play/L20Share.swift` contains:
     - `L20ShareCard`, a fixed-size card with no map, phone number or position, so nothing private leaks.
     - `L20ShareExport`, which renders with `ImageRenderer` at scale 3 and saves to Photos in add-only mode.
     - `L20ShareActions`, with a preview, 3:4 / 9:16 chips, a `ShareLink` for the image (the link is the message), save, and copy link.
   - The copy-link button and the link text are hidden while `QUESTIFY_SHARE_BASE_URL` is empty.
   - The success toasts were replaced in four places: the Chrome.swift `ShareSheet` and poster save, the Explore.swift lane share and poster save, and the FidDReplay save.
   - The share preview needs no sign-in on the app side. Whether the web page opens without sign-in depends on what the backend serves at the share URL.
   - **Owner value:** `QUESTIFY_SHARE_BASE_URL` in `Config/OwnerValues.xcconfig` is still empty, so share links stay hidden in every build.
3. **Single-run recap (`proto/bets-passport-recaps`). Status: BLOCKED.** It waits on the owner's HTML review, and no native work has started.

## P07: deep links

1. **AASA and Associated Domains. Status: SOURCE_EXISTS for the docs; the deploy is BLOCKED on the owner.**
   - `docs/release/AASA.md` embeds the exact JSON from `docs/release/aasa.json` (team `9VHY8N755R`). It also covers the hosting rules, curl checks, the Apple capability step, and the switch order.
   - `QUESTIFY_ASSOCIATED_DOMAINS` stays `NO` until the backend serves the file.
2. **Consume `pendingDeepLink` at the root. Status: COMPILED. Device check of link to topic detail: not done** (no device in this lane).
   - Flow: `App/NativeSessionLinkIntake.swift` receives `onOpenURL` / `onContinueUserActivity` → `AppSession` → a `CheinOpenRequest` passed through `CheinAppRoot(open:)` → `L01OpenIntake` closes any sheets and calls `session.open(page, params:)`.
   - These links open native pages: topic, activity, club, ticket, roam and club-join.
   - Referral, gift, seat, template and POI links use the existing `NativeEntryLandingView` sheet. The template-detail and poi-detail lanes drop the `id` param, so a native route would land on the wrong content.
   - The `--debug-open-url <url>` launch argument (optional `--debug-open-url-delay <seconds>`, default 0.8) now goes through the same path, which makes it usable for the device check.
3. **Funnel events (link opened → detail visible → run started). Status: NOT DONE.** Core `AnalyticsEventClient.track` exists but is not wired to these steps.
4. **App Clip / NFC.** Deferred, as the work package says.

**Known gap:** push-notification taps that set `nativeEntry` are still not shown in the native UI. Only URL and universal-link entries are taken today.

## Files in other lanes (minimal edits)

- crit-play:
  - `L19Games/L19LivePlayGate.swift`, `L19Games/L19PlaySession.swift`: the finish states use `L19FinishRecordView`.
  - New `L19Games/L19FinishRecord.swift`.
  - `L20Play/Explore.swift`, `L20Play/FidDReplay.swift`: the share and save buttons.
- L01: `L01Frame/Catalog.swift` gains one modifier line.
- CheinApp: `CheinAppRoot.swift` gains the `open:` parameter.

Each of these is noted in its commit message.

## Checks

- Contract checks: I ran the 41 `Tests/ContractChecks` files that mention the touched files on this branch and on `origin/native/launch-1217`. Both give identical results (27 failing files in each), so this branch adds no new failures.
- Local `swift build` of CheinUI for `arm64-apple-ios17.0-simulator` passes. No xcodebuild or simulator was used.
- CI: `cheinui-compile.yml` passed on `7ad84854b`, the last code commit (the app target builds for the iOS Simulator with no signing): https://github.com/XXsocietyee/chein-app/actions/runs/50383307913
