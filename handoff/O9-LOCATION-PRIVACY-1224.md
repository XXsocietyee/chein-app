# O9 · Location privacy (wave-1224)

Lane O9, branch `qa/fix-o9-1224` (from `ui/preview-1220`). Scope: no-location mode, stop-means-stop, team sync
privacy, fog isolation. TEST backend only. Every coordinate in tests and fixtures is a synthetic grid point.

## What changed

| Area | Change | File |
|---|---|---|
| State machine (new) | `LocationAccess` (auth + Precise → one value), `LocationNoLocationMatrix` (a working path per feature × access), `LocationPromptGate` (never re-prompt in a loop; Settings only from a tap), `CoarseArea` (fixed 500 m grid cell centre), `TeamAreaShareSession` (off → awaitingPeer → sharing → ended(reason); every stop reason emits stopSampling + purgeLocal + hidePeers + revokeOnServer in one transition), `RoamProgressWritePolicy`, `TeamShareLatencyFixture` (virtual clock) | `Core/LocationPrivacyControl.swift` |
| Team sync | Uploads **one coarse area** (newest point's cell centre), only when it changes; never the walked route. Two-sided: uploads only when the server's `mutual` flag is true (missing = no); peers show only while I share. A stop is confirmed only when both consent-off and the drop succeed. On load, a server-side `share=true` without a local session is shown off, asked again, and stopped on the server. 30 min expiry (bounded 1 min–2 h). Stop/leave/run end/permission revoke/expiry: local stop before any await, server revoke (`consent false` + `sync finished`) retried by the loop until confirmed. | `Core/PlayerGapRoutes.swift` (`TeamTrailModel`) |
| Team sampler | `kCLLocationAccuracyHundredMeters`, distance filter 100 m, `allowsBackgroundLocationUpdates = false`, works with Precise off; `stop()` purges the buffer. | `App/TeamTrailForegroundRecorder.swift` |
| Team UI | "Sharing your area · ends in N min" indicator (`gap.trail.sharingIndicator`) while anything is recorded/shared; loop no longer skips `tick` when permission is gone (so revoke reaches the server); scene activation with location off stops sharing at once. Copy "route" → "approximate area". | `App/PlayerGapViews.swift`, `Resources/Localizable.xcstrings` |
| Roam no-permission | The existing "Allow" action on roam-start / roam-map / roam-nearby used to fail silently once denied (iOS cannot re-show the prompt). It now opens this app's Settings page (denied / Location Services off), prompts once when not determined, and does nothing for restricted. No visual change. | `App/CheinDataL03RoamLiveLive.swift` |
| Tests | 11 Core unit tests for the state machine, prompt gate, coarse cells, fog policy, latency; 3 existing team-trail tests moved to the coarse contract; 8 Linux contract checks for the manager audit. | `Tests/CoreTests/LocationPrivacyControlTests.swift`, `Tests/ContractChecks/test_o9_location_privacy.py` |

## CLLocationManager / CLLocationUpdate audit

No `CLLocationUpdate`, `CLServiceSession`, `CLBackgroundActivitySession` or `requestAlwaysAuthorization` anywhere.
`UIBackgroundModes = location` (Config/Info.plist). `NSLocationWhenInUseUsageDescription` only.

| Use | Auth request | Accuracy | Background | Stop path | Verdict |
|---|---|---|---|---|---|
| `SessionBackgroundLocationTracker` (roam / play / orient holds) | When-In-Use, only from a hold start | Best | `allows…` + `shows…Indicator` = true **only** while a non-foreground-only hold exists; both cleared on stop | last hold released, account change, revoke (`ledger.revoke`), `.denied` → `driverFailed`; `latest` cleared | OK |
| `TeamTrailForegroundRecorder` (team area) | never | **was Best → now 100 m** | never | scene inactive, auth change, `.denied`, model stop; **now purges buffer** | fixed |
| `PersonalLocationShareCoreLocationDriver` | When-In-Use, once per acquisition | system default | false; cleared on stop | per-acquisition driver, `stop()` nils callbacks | OK |
| `RuntimeNativeLocationProvider` / `WalkingForegroundLocationProvider` / `CloudB3Production` / `PlayNativeDeviceProvider` | When-In-Use (one-shot `requestLocation`) | Best / 10 m | never | manager released after the fix | OK (one-shot) |
| `WelcomeView` onboarding | When-In-Use from the onboarding tap | — | never | — | OK |
| `CityOrientationLocationObserver` | reads status only; fixes from the session tracker listener | — | via tracker hold | listener removed with the hold | OK |
| Heading (`PlayHUD`, `KitNative`, `TemplateMiniGameConfigurationView`, `PlayKitNativeSensorProvider`) | heading needs no location auth; `PlayKitNativeSensorProvider` asks When-In-Use for its compass permission | — | never | stop on disappear | OK |
| Status reads (`CityHomeRail`, `CityLiveOnMap`, `RoamPOIActions`, `RoamExperienceHubView`, `RoamSessionToolsSheetView`, `FreeExplorationViews`, `PlayExperienceView`, `HomeCityLocationConsentHost`) | none | — | — | — | OK |

Not changed, flagged:
- `NSLocationTemporaryUsageDescriptionDictionary` is not declared, so `requestTemporaryFullAccuracyAuthorization`
  must not be called yet. `LocationPromptGate` returns `.temporaryFullAccuracy(purposeKey:)` for roam / arrival /
  stamp with Precise off; until the plist keys `RoamFog`, `PlayArrival`, `CityStamp` are added, callers treat it as
  the fallback (the roam caller does).
- The When-In-Use usage string says location is shared "only if you turn on nearby sharing during a roam". Team
  area sharing during an activity run is not mentioned. Owner / legal copy change, not done in this lane.

## No-location paths (the matrix in code)

| Feature | Precise | Precise off | Denied / off / restricted |
|---|---|---|---|
| Roam | live | roam without trace | roam without trace |
| Play arrival | live | arrive by code / QR | arrive by code / QR |
| City stamp | live | archive without location | archive without location |
| Nearby | live | live (area) | pick place by hand |
| Home city | live | live (area) | pick place by hand |
| Team share | live (still coarse) | live (coarse) | not shared |

Native today: home city and nearby already have a manual area; arrival already has a code path; the roam start
button is disabled without permission (approved `roam-start@no-permission`). "Roam without trace" and a visible
Settings row are visible changes → proposal `review-o9-location-privacy` on `proto/review-o9-1224` (PR into
`proto/studio-1221`). Not built natively until the owner approves.

## Team sync latency (measured, not assumed)

`TeamShareLatencyFixture` runs 2 000 sender/receiver pairs on a virtual clock with the real loop shape (12 s
interval, ×2 backoff to 60 s on failure), random phases, 150 ms one-way network, 50 ms server time, and measures
from the moment the sender's area changes to the moment the teammate's reply arrives. Seeded, deterministic.

| Scenario | p50 | p95 | max | mean |
|---|---|---|---|---|
| All syncs succeed | 12.5 s | 20.5 s | 24.1 s | 12.5 s |
| 20 % of syncs fail | 26.1 s | 112.3 s | 298.4 s | 38.6 s |

(Numbers from a Python port of the same simulation, same seed; the Swift test prints its own line
`O9 latency steady: …` in the Core test log.) A sub-2 s claim is not possible with this design: two independent
polls sit in series. The prototype's "实时 · 每 15 秒更新 / Live · every 15 s" matches the order of magnitude;
anything faster needs a push channel (see checklist). On top of this, the area only changes when the player crosses
a 500 m cell edge, by design.

## Backend checklist (needs server enforcement — the client cannot guarantee these)

- [ ] `api/team/trail/sync`: accept at most one point per call and snap it to the same 500 m grid server-side
      (reject or re-snap finer input from old clients); never store a route for team area sharing.
- [ ] **Blocking:** return `mutual: Bool` from `consent` and `sync` (true when at least one teammate in the same
      activity/team has consented). A missing flag means no consent: until the server sends it, no area uploads.
- [ ] Return teammates' areas only to a caller whose own `share` is on (reciprocity), only for members of the same
      team / activity, only for members whose consent is on.
- [ ] Server TTL: drop a shared area 30 min after the last consent, independent of the client (covers killed apps,
      a revoke that never arrived, `finish()` failing while the page closes).
- [ ] `finished: true` and `consent share=false` delete the stored area immediately; a later read returns nothing
      (no soft delete readable by teammates, director/studio boards or exports).
- [ ] Leaving or being removed from a team, the activity ending, account deletion and logout/session invalidation
      drop the area server-side without waiting for the client.
- [ ] Director / studio live boards read the same coarse area, never a finer source, and show "Location off" for
      members without consent (prototype `club-live-board`).
- [ ] Fog / roam progress: `api/roam/reveal` must only accept tiles from the player's own roam session
      (`clientSessionKey` bound to the account); team / studio area data must never be written into fog tables.
- [ ] Roam history clear: server delete must be hard (or unreadable) — "cleared cannot be read back" includes the
      share-card and recap endpoints.
- [ ] If visibility under ~2 s is required: a push channel (WebSocket / APNs background push) instead of polling.

## Self-check

- Core unit tests: `swift test` (ios-tests-hosted, suite `core`).
- App compile: `cheinui-compile.yml` (workflow_dispatch on this branch).
- Contract checks (Linux): `python3 -m unittest Tests/ContractChecks/test_o9_location_privacy.py` → 8 OK;
  native-rules and default-styling ratchets PASS.
- Host parity shots: no CheinUI / CheinHost file changed.
