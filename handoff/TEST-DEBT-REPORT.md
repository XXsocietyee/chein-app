# TEST-DEBT — stale tests refreshed, Linux contract ratchet at 309

Branch `crit/test-debt`, cut from `origin/native/launch-1217` (`24e160208`); the lane's commits were made locally on
2026-12-18 and this report was written in the cloud on 2026-12-19 after the owner's Mac froze. The branch now also
contains a merge of the current `origin/native/launch-1217` (`51d7d7ef1`, with the 12-18 crit lanes), merge commit
`9c67fabb8`, no conflicts. Input: the triage in `docs/questify-2026/TEST-TRIAGE.md` (crit/ci-baseline, B04).

## What was fixed

| Commit | What | Kind |
|---|---|---|
| `f19804bf2` | 3 contract checks refreshed to the current, intended code: `test_roam_audit_p1_location_maps` (2 checks: the official-routes empty state follows MP `cy-empty` after PR #175 `c9de58a48`; another player's profile has no location-share entry after `462e09b2d`), `test_g4_closeout_cl01_cl02` (OWN-EXT-07 cites `OwnerDecisionGuardTests.swift:287`, the line moved), `test_c02_world_party_character` (sha256 manifest re-pinned for `Core/CharacterCardReadback.swift` and `App/CharacterCardReadbackView.swift`) | stale test / evidence |
| `977992339` | **Product fix**: `ProjectEditUnknownFields.applyNode` no longer copies the joined `templateInfo` read (with its `advancedConfigJson`) into the topic save payload — it belongs to the template. Plus 2 ProjectEdit and 6 TopicPricing CoreTests updated to the current contract (`TopicPricingXcx.moneyText` follows the mini program since `456a797f9`: `"0"` / `"35.3"`, no em dash) | product + stale test |
| `b254736ad` | `ios-tests-hosted.yml` / `cheinui-compile.yml` taken verbatim from crit/ci-baseline so this lane could run CoreTests (identical to the base now that ci-baseline is merged) | CI |
| `430641df5` | New `contract-check ratchet` workflow (`.github/workflows/contract-ratchet.yml`, Linux, `tools/ci/contract_ratchet.py`): runs `Tests/ContractChecks` with unittest, fails when failures + errors exceed `RATCHET`, uploads the failing list. Push to `main`, `native/launch-*`, `crit/**` and PRs into `main` / `native/launch-*` | CI |
| `bbb2b60fa` | Ratchet lowered 311 → **309**, the real Linux count after the 4 contract fixes | CI |

Triage items closed (from TEST-TRIAGE §4/§5): TopicPricingPageReadyTests (5), TopicPricingXcxTests
`testPreviewCarriesPhaseAndChapterSupplyTerms` (1), ProjectEditChapterAuthoringTests (2) and
ProjectStoryVariableInsertionTests `testExistingV2PayloadCarriesOnlyTextTokenAndNotTemplateConfiguration` (1, through
the `templateInfo` product fix) — the 9 CoreTests failures of run 50402469401. WP04 `testNoMinorAgeDerivedFeatureEnablement`
was fixed on the base by crit/ci-baseline (`ae410af13`).

## Evidence

**Contract checks** (`python3 tools/ci/contract_ratchet.py 309`, Python 3, Linux, this cloud run):

| Tree | Ran | Failures | Errors | Failing | vs 309 |
|---|---:|---:|---:|---:|---|
| base `origin/native/launch-1217` `51d7d7ef1` | 6062 | 249 | 64 | 313 | above |
| `crit/test-debt` merged `9c67fabb8` | 6062 | 245 | 64 | **309** | at the ratchet |

The failing-id diff base → test-debt is exactly the 4 checks above, and test-debt has **no** failing id that the base
does not have. GitHub run of the ratchet job on `9c67fabb8`:
[50444164989](https://github.com/XXsocietyee/chein-app/actions/runs/50444164989) — success, "failing 309 vs ratchet 309".

Why 309 and not the 311/319 seen elsewhere: 311 was crit-ci's local machine and 319 the integrate run's pytest
collection; the ratchet uses `unittest` discovery (6062 tests here), which is what CI runs. The number to compare is
always the ratchet script on the same runner.

**CoreTests** (`ios-tests-hosted.yml` suite `core`, GitHub-hosted macOS):

- Before merge, `bbb2b60fa`: [50428662133](https://github.com/XXsocietyee/chein-app/actions/runs/50428662133) —
  3 failures: WP04 (fixed on the base since), `NativeFriendRequestReviewClosureTests.testSilentExpiryAndWithdrawalHidePrivateSnapshotsAndRetireWithoutNetworkReads`
  (timing: `Task.sleep(350 ms)` then exact read count under `--parallel`) and
  `NativeVerificationTests.testLegacyStationChoiceUsesDedicatedRegistrationMerchantID`. Neither was in the B04 triage
  (both passed in 50402469401), and neither file is touched by this lane.
- After merge, `9c67fabb8`: [50444177973](https://github.com/XXsocietyee/chein-app/actions/runs/50444177973) — core job **success**, 0 failing tests. The two timing/verification failures of the earlier run did not recur; the 9 triage failures stay fixed (the same 9 still fail on branches without this lane, e.g. data/passport-recaps run 50444165645).

**Compile**: `cheinui-compile.yml` on `9c67fabb8`: **success**, [50444175944](https://github.com/XXsocietyee/chein-app/actions/runs/50444175944).

## Not done / for the owner

- Ratchet in branch protection (required check) needs a repo admin.
- When this branch lands, other branches' PRs into `native/launch-*` start running the ratchet; branches cut before it
  carry the base's 313 and will fail until they merge this (that is the point: the 4 fixes must not regress).
- AppUnit failures from the triage (§1 hosted navigation `InvalidTransition` 13, §2 hangs 2, §3 reads 6, §4 design tokens 2,
  §5 G1 account deletion 1) are product/area owners' items, not test debt; untouched.
