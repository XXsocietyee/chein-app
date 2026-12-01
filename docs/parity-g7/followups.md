# G7 follow-ups (lane G7-followups)

Branch `parity/g7-followups`, from `origin/parity/g1-integration` at `c54d3922e`. Brief:
`origin/parity/g1-briefs:docs/parity-g7/briefs/followups.md`. Bar: `docs/parity-g6/ADA-BAR.md` (item 5, "Fast and
stable"; item 3, "Inclusive by default"). Not merged anywhere.

`origin/parity/g6-perf` and `origin/parity/g6-a11y` were already ancestors of the integration head (0 commits ahead),
so `CYAsyncImage` / `CYDecodedBytesMemo` were in place and no merge was needed.

## 1. Performance (docs/parity-g6/perf.md, "For owners")

| file | issue | fix applied | commit |
|---|---|---|---|
| `App/PlayKitCameraPresentation.swift:11` | full-size `AsyncImage` camera frame | `CYAsyncImage(url: frame.imageURL, maxPixel: 2048)` (full-screen frame) | `6bfde6123` |
| `App/PlayKitCameraPresentation.swift:129` | full-size `AsyncImage` scan overlay | `CYAsyncImage(url: overlay.imageURL)` (closure unchanged) | `6bfde6123` |
| `App/PlayKitQuestionForms.swift:128`, `:282` | `AsyncImage` in question options | `CYAsyncImage(url: url, maxPixel: 900)` | `6bfde6123` |
| `App/PlayKitScreen.swift:429` (was `:412`) | `AsyncImage` in `PlayKitArtwork` | `CYAsyncImage(url: url)`; the `.id(attempt)` retry still rebuilds the view | `6bfde6123` |
| `App/JourneyReportViews.swift:679`, `:723` | `AsyncImage` in the report photo grid / viewer | `CYAsyncImage(url: url, maxPixel: 600) {…} placeholder: {…}` and `CYAsyncImage(url: photo.url, maxPixel: 1200)` | `6bfde6123` |
| `App/PlayKitSpatialAssets.swift:24` | 10 MiB stream appended one byte per main-actor hop; 4096 px thumbnail on main | `loadImage` keeps the host check, then runs the whole fetch (`session.bytes(for:)`, byte cap, status/redirect/MIME/size and pixel guards unchanged) and `CGImageSourceCreateThumbnailAtIndex` in a `nonisolated` helper inside `Task.detached(priority: .userInitiated)`. `withTaskCancellationHandler` forwards the caller's `loadTask?.cancel()` to the detached task. `test_playkit_spatial_rendering` tokens kept. | `6bfde6123` |
| `App/PlayKitPersonalForms.swift:277` | `UIImage(data: bytes)` decoded in `body` | `@State private var preview = CYDecodedBytesMemo()`; `preview.image(for: bytes)` | `6bfde6123` |

No plain `AsyncImage(` remains in `App/PlayKit*.swift` or `App/JourneyReportViews.swift`.

## 2. Accessibility leftovers (docs/parity-g6/a11y.md, "For owners")

The integrator applied all of them in `d4c5c0c2f` and `c54d3922e`. I checked each one on the tree:

| row | state on integration | verified | action here |
|---|---|---|---|
| `PlayKitTimedChallengeView` ring ignores Reduce Motion | done (`c54d3922e`): `.animation(reduceMotion ? nil : .linear(duration: 0.05), …)` | yes | none |
| `ProfileOrderTimeRangeText` spoken form | done: `moments(start:end:)` in Core, row label `official.w206.window.range.spoken` (en "%1$@ to %2$@", zh "%1$@至%2$@"), `PageTemplateVoiceOver.monthDay` | yes, keys present | **added Core test** `testSpokenMomentsMatchTheShownRange` (`1ec3ccf90`) |
| `CoopRelationDiscoveryView` openable row drops hours / tags / suitability | done: `CoopRelationCardDetails.accessibilitySummary` used as the row's `accessibilityValue` | yes | none |
| `OfficialEventDetail` "N/M" fact | done: `OfficialDetailFactCount` in Core, label `a11y.value.ofTotal` ("%1$lld of %2$lld" / "%1$lld，共 %2$lld") | yes | **added Core asserts** in `testFactsStripForSignedV2WithNumericTimestamps` (`1ec3ccf90`) |
| `ClubEnrollmentView` double stop | done: chip `.accessibilityHidden(true)`, status as the profile button's `accessibilityValue`; `ClubEnrollmentFlowTests` now taps `club.enroll.profile.121` | yes | none (UI test already updated) |
| `PublishingModesViews` place picker / collaborator (SHA-pinned) | done in `d4c5c0c2f` with `SUFFIX_SHA` re-pinned | yes | none |
| Journey report, unreachable views, colour-token fallback | audited / owner decision in the a11y doc; nothing to apply | — | none |

## 3. Public-repo hygiene (docs/parity-g4/wp11.md)

Current tree only; history was not rewritten. Commit `de704c505` (92 files under `docs/`, including the 3 `8120-…instabox.tech`
short forms):

- TEST backend hostname (`8120-…instabox.tech`): 631 + 3 occurrences → `<TEST_HOST>`. This includes the brief's two files,
  `RM-02-device-test-steps.md` and `E2E-20261113b.md`, and the request logs under `docs/release/e2e/2026111*`.
- 11-digit mainland mobile numbers: 105 → `<TEST_PHONE>`. These are the seeded TEST accounts `1390000000x` and the doc
  fixture numbers.
- Raw IP `47.103.124.64` (the legacy mini-program production server): 27 in Markdown → `<LEGACY_PROD_IP>`.
- Left as they are: `127.0.0.1` (loopback); `0.24.04.4` and `11.0.32.1` (package and Java versions, not IPs); `+14155550132`
  (the reserved fictional 555-01xx US number used to show E.164 format); `instabox exec work` (a CLI name, not a host).
- Kept on purpose: `docs/release/staging-schema-rehearsal.py` `FORBIDDEN_HOSTS` keeps the IP, because it is a fail-closed
  denylist and redacting it would disable the guard.
- Checked: `test_rm02_release_readiness`, `test_app_store_privacy_launch_contracts`,
  `test_club_customer_keyword_debounce` and `test_run130_submission_evidence` pass. `test_g4_closeout_cl01_cl02` fails in
  the same way before and after this change.

**For owner (not changed, because the values do real work):** the same TEST host still appears in 23 files outside `docs/`, and
the TEST phones appear in 24. These are `App/E2ETestHostOverride.swift` (DEBUG-only `testHost`, kept out of Release by the
preflight), the `e2e/maestro/*.yaml` launch arguments and scripts, some unit-test fixtures and `.gitleaks.toml`. The core
denylists (`Core/RegionalEndpointAllowlistAudit.swift` and others) also need the literal legacy IP. To remove them, move
the TEST host into an untracked xcconfig or environment value read by the DEBUG override and the Maestro env, and replace
the fixture phones with synthetic values. That is a behaviour change across E2E tooling, so it needs an owner decision.
All of these values are still in git history.

## 4. `test_release_preflight_passes_on_repo_and_detects_open_switch`

Root cause: commit `7332e1b33` (fix 11-28, audit P1-3) deliberately removed the storefront-market gate from
`App/StripePayBridge.swift`. Stripe and Apple Pay are now chosen per order by `StripePayEligibility.applies(currency:paymentChannels:)`,
because the backend decides USD per topic. `tools/check_release_preflight.py` still required the old token
`RegionalLaunchConfiguration.storefrontMarket == .unitedStates`, so the repo failed. The test's negative case replaced
that missing token, so it did nothing and only passed because the check was already failing. A second, hidden break
appeared once the first was fixed: the isolated repo copy did not include `Config/OwnerValues.xcconfig`, which the L2 config allowlist now reads.

Fix (`937f28a40`) makes the check stricter than before:
- `StripePayBridge.swift` (comments stripped) must not key off any market: no `regionalConfiguration?.market`, no
  `storefrontMarket`, no `.market ==`.
- The Stripe context must stay behind `guard RegistrationPayBridge.paymentsOpen(session) else { return nil }`.
- `StripePayEligibility.applies` must require `ReleaseMoneyWriteSwitch.paymentEnabled` and `isUSDOrder(currency:paymentChannels:)`,
  and must not take a market input.
- `RegistrationPaySection` must choose Stripe through `StripePayEligibility.applies(currency: payCurrency, paymentChannels: payChannels)`.

The test now has five real negatives: a deployment-market gate, a storefront-market gate, a removed `paymentsOpen`
guard, a removed money switch in `applies`, and a pay step keyed by storefront market. It also copies `OwnerValues.xcconfig`.
`python3 -m unittest tools.tests.test_release_prep`: 9/9 OK. `tools/check_release_preflight.py`: PASS.

## Checks run here

- `tools/check_scaffold.py`: PASS (5565 Swift files, 23274 bilingual keys).
- PlayKit / Journey contract checks (15 modules): same results as the base. `test_playkit_camera_presentation` (a
  `childReset` token) and `test_reasoning_feedback_lifecycle` fail before and after, unrelated to this lane.
- Not run: Swift build, unit tests, UI tests (no Apple toolchain in this session). The integrator should build and run
  `ProfileOrderSourcePresentationTests`, `OfficialEventDetailPresentationTests`, `ClubEnrollmentFlowTests` and the
  spatial reveal on a device.

## Counts

- Perf: 6 files / 8 sites fixed. A11y: 7 rows verified already done, 2 Core tests added. Hygiene: 766 redactions in
  92 docs files; out-of-docs occurrences recorded for owner. Release preflight: root cause found and fixed, check made stricter.
- Owner decisions: (1) move the TEST host and fixture phones out of code, Maestro and tests; (2) whether to purge history.

STATUS: DONE - all 4 follow-ups applied: PlayKit/Journey images downsampled and spatial loading moved off the main actor; a11y rows verified (integrator had applied them) and Core tests added; docs/ TEST host, phones and legacy IP redacted; release-preflight Stripe check realigned to P1-3 and made stricter (9/9 green); uncompiled (no Swift toolchain)
