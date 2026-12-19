# Test triage — first real signal (B04), 2026-12-18

Workflow: `.github/workflows/ios-tests-hosted.yml` (manual + nightly), GitHub-hosted `macos-26`, Debug,
`CODE_SIGNING_ALLOWED=NO`, iPhone 17 simulator on the newest iOS runtime. Branch `crit/ci-baseline`
(= `native/launch-1217` `24e160208` + CI/MetricKit/test-infra commits only; no product change).

| Run | Commit | Jobs |
|---|---|---|
| [50380313350](https://github.com/XXsocietyee/chein-app/actions/runs/50380313350) | `5cb537034` | CheinUI, CoreTests, AppUnit 02, 03. Shard 01 got no runner (GitHub macOS capacity); shard 04 hung 90 min (below) |
| [50402469401](https://github.com/XXsocietyee/chein-app/actions/runs/50402469401) | `669c5de90` | CoreTests, AppUnit 01, 04 (with the new per-test time cap) |
| [50381047310](https://github.com/XXsocietyee/chein-app/actions/runs/50381047310) | `f57fe2834` | `cheinui-compile` (push trigger): **success**. Later commits touch only Tests/, docs, workflows |

## Counts

| Suite | Total | Passed | Failed | Skipped | Run |
|---|---:|---:|---:|---:|---|
| CheinUI package (`CheinUI-Package`) | 132 | 132 | 0 | 0 | 50380313350 |
| CoreTests (`swift test`) | 20,357 | 20,348 | 9 | 0 | 50402469401 (first run: 20,347 / 10 failed) |
| AppUnit shard 01 | 1,868 | 1,863 | 1 | 4 | 50402469401 |
| AppUnit shard 02 | 2,044 | 2,036 | 6 | 2 | 50380313350 |
| AppUnit shard 03 | 2,077 | 2,068 | 4 | 5 | 50380313350 |
| AppUnit shard 04 | 2,066 | 2,053 | 13 | 0 | 50402469401 |
| **AppUnit total** | **8,055** | **8,020** | **24** | **11** | |
| Contract checks (Python, local) | 6,083 | — | 311 (253 fail + 58 error) | 56 | equals the tolerated 311; this lane added 0 |

Every number is a single run. Flakiness is not measured yet; the nightly run is what will separate flakes.

## Failures by cause

### 1. Hosted SwiftUI navigation: `InvalidTransition { phase: idle, targetPhase: failed(deinit) }` / "did not settle" — 13

App-hosted tests push real views and wait for the "original" control. The push never settles on the iOS 26
simulator. Already known in product code (`App/RoamSubpageParityViews.swift:145`). Product/navigation, not
test infra. Owner: roam and social screens (no crit lane). Decision needed: fix the navigation lifetime or retire
tests that drive screens retired on 12-16.

- RoamHomeResumeEntryRecoveryTests: `testOriginalBrowserContinueOpensDormantLiveDestinationAndBackReloadsPendingState`, `testOriginalPendingCheckDestinationRemainsIndependentAndDoesNotAutoRead` (02)
- RoamPlaceDetailReadLifetimeTests: `testHeldExplicitMerchantRetryCannotPaintAfterBackground`, `testManualMerchantRetryStillReadsOnlyMerchantAndRetainedButtonCannotActInBackground` (02)
- RoamAnniversaryHistoryRecoveryTests: `testBothHistoryEntriesForwardOriginalTopicForEmptyAndNonEmptyLocalHistory`, `testTwoPageReturnFailureKeepsOldRowsThenRetriesSameDayAndLoadedDepthAtomically` (03)
- RoamAnniversaryHostRestorationTests: `testBrowserMenuHubForwardsTheSameOriginalTopicDestination`, `testBrowserPassportReadFailureRetryExactTopicAndBack` (04)
- RoamEnrolledTopicsLifetimeTests: `testActualDetailPushBackgroundAndBackKeepOriginalCurrentReaderAuthority` (04)
- RoamOfficialTasksLifetimeTests: `testActualDetailPushAndBackUseOriginalTargetWithoutHiddenParentRead` (04)
- NativeFriendDirectoryNavigationHostingTests: `testHostedDirectoryDetailMetadataBackPreservesFilterAndRereadsMovedStarredRow`, `testHostedIndependentGrantWithdrawalAndExpiryDismissBothKindsOfChildWithoutReads`, `testHostedRealPublicProfileUsesIndependentGrantAndReturnsToSameFriendAndFilter` (04)

### 2. Hangs (killed by the new 2-minute default allowance) — 2

- NearbyMapDiscoveryRecoveryTests `testHostedNearbyMapSurvivesMyTeamsFailureAndExactPOIDetailReturnsToFreshRead`:
  a SwiftUI **AttributeGraph cycle** (5.4 M "cycle detected" lines in the first run; 535,631 in the second).
  Before the cap this one test burned the whole 90-minute shard. Product bug in the nearby map view graph. This
  is also a candidate real-device hang that MetricKit would report.
- OwnMediaModelPreviewHostTests `testDisplayWindowExpiryKeepsCurrentPresentationAndRequiresExplicitRetry`: hang, cause not yet read.

### 3. Hosted read never issued in time (reader count 0 / still `loading`) — 6

Assertions like `XCTAssertGreaterThan(0, 0)` on reader counts, or `loading` ≠ `ready`. Either CI timing or wiring
that moved with the 12-16 CheinUI switch. Re-run to tell them apart before assigning.

- ProfileFavoriteTopicReadTests `testNormalFullDetailAndChapterCoverReturnUseSameReaderUntilRootLeaves` (02)
- ProfileFavoriteDetailTests `testRealAuthorAndCommentAuthorChildNavigationReturnsToSameDetailReader` (03)
- ProfileSavedMediaLifetimeTests `testNativeRootAvatarNeedsCurrentLeaseAndVisibleOwner`, `testNativeRootDropsLateAvatarAfterOwnerDisappears` (04)
- WorkshopPaidInstallNormalFlowTests `testRealHostedInstallModalDismissAndReopenRetiresOldViewCallbacks` (02)
- PlayBranchHistoryFixtureHandshakeTests `testBothConsumedActionsUseNormalReadsAndInvalidateAnAlreadyPresentedSelection` — async wait timeout (03; play area → crit-play)

### 4. Stale expectations after an intentional product change — 8

- CoreTests TopicPricingPageReadyTests (5) + TopicPricingXcxTests `testPreviewCarriesPhaseAndChapterSupplyTerms` (1):
  `456a797f9` ("this page's money body follows the mini program") changed `TopicPricingXcx.moneyText` to
  `"0"`/`"35.3"`/no em dash; the tests still expect `"0.00"`/`"35.30"`/`"—"`. Owner of topic pricing decides
  which is right, then updates the tests.
- AppUnit DesignSystemTokenMappingTests `testMerchantDomainGivesLightTokensAndPlayerGivesDarkTokens`,
  `testDisabledStatesMapToTextDisabledAndButtonDisabledSurface` (04): token RGB/opacity values changed
  (e.g. disabled opacity 0.4 vs 1.0). Design-system owner.

### 5. Product contract drift — 4

- CoreTests ProjectEditChapterAuthoringTests `testDecodeKeepsChapterFieldsTheEditorDoesNotShow` (decode throws
  `invalidDraft`), `testRationPreservesOtherSurvivalFieldsAndBackpackOmitsDefaultDiscard` (`allowDiscard` lost);
  ProjectStoryVariableInsertionTests `testExistingV2PayloadCarriesOnlyTextTokenAndNotTemplateConfiguration`
  (payload now carries `advancedConfigJson`). Came with the 12-10 editor merges (`58883aaa3`, `53ecd6f36`).
  Template editor save/publish → **crit-sample**.
- AppUnit G1ProductionGatesEndToEndTests `testGate1InAppAccountDeletionEndToEndAndErrorRetryThroughReviewedComposition`
  (01): deregistration state is `freshLogin`, test expects `pending` with account 7. Account deletion is an App
  Review gate → release / crit-safety should look first.

### 6. Fixed here (test infra) — 1

- CoreTests WP04OwnerDecisionGuardTests `testNoMinorAgeDerivedFeatureEnablement`: false positive on the SF Symbol
  string `"birthday.cake.fill"` in `App/CityKit/CityMonoRules.swift`. The guard now scans code with string
  literals blanked (its own helper `codeWithoutStrings`), matching its "symbol" intent. Green in 50402469401.

## Test-infra changes made

- `ios-tests-hosted.yml`: `macos-26` default, nightly cron (runs on the default branch `main` only, per GitHub),
  `suites` input, CheinUI + CoreTests jobs, project regeneration before AppUnit, per-test time allowance
  (default 2 min, max 5 min), AttributeGraph log cap, AppUnit job timeout 120 min, provenance summary
  (SHA, xcconfig hash, build number), per-suite summary with failing test list (`tools/ci/xcresult_summary.py`).
- `tools/ci/select_xcode_and_sim.sh`: shared Xcode/simulator pick; "not run" is a warning, never a pass.
- `cheinui-compile.yml`: also on pushes to `crit/**` and `native/launch-*`, and PRs into `native/launch-*`.

## Not done / next

- Nightly only fires on `main` (stale since 12-10). To get nightly signal for the release branch, either make
  `native/launch-1217` the default branch for the launch window or merge this workflow into `main` and add a
  `ref` checkout — owner decision.
- Required checks (cheinui-compile, CheinUI tests, contract ratchet at ≤ 311) need branch protection settings:
  repo admin.
- A contract-check ratchet job in CI (Linux, cheap) that fails above 311 is not written yet.
- macOS minutes: one full run is about 6 macOS jobs × 30–90 min. Watch the private-repo budget.
