# LAUNCH-INTEGRATE-1219 report

Staging branch `integrate/launch-1219`, cut from `origin/native/launch-1217` at `24e160208`. It merged the six 12-18 critical-path lanes with `--no-ff` and pushed after each merge. Run on 2026-12-19 (scheduled cloud agent acting for the coordinator).

## Merges

| # | Branch | Merge commit | Conflicts |
|---|---|---|---|
| 1 | `origin/crit/ci-baseline` | `fa5533f68` | none |
| 2 | `origin/crit/play-server` | `16aa2bbb6` | none |
| 3 | `origin/crit/release-sample` | `18a39c79f` | none |
| 4 | `origin/crit/safety` | `e53f942ed` | none |
| 5 | `origin/crit/result-share` | `f94760fe5` | 2 files (below) |
| 6 | `origin/cursor/ar-creator` | `7996e905b` | 1 file (below) |

Follow-up commits:
- `abbc6acee`: regenerated `Questify.xcodeproj` and the app-unit shard plans with `tools/generate_project.py`. AR's new `Tests/AppUnitTests/TemplateScanModelPipelineTests.swift` was in no shard, and `tools/check_test_shards.py` reported 1 error. It now reports 0 errors and 0 warnings.
- `4c850ad54`: fixed the 3 contract-check regressions the merges introduced (see Tests).

**`cursor/ar-creator` base check.** Its merge-base with `native/launch-1217` is `de3d9abf2`, which is 2 commits behind the tip (`c983f89c4` and `24e160208`, both signing notes). It is on the same history, with no unrelated lineage. Its diff is limited to AR, model import and PlayKit spatial files, plus their tests, Localizable strings, the Info.plist document types for usdz/glb/reality, one Maestro flow and handoff files. So it was merged and not skipped. It brings no signing, secrets or endpoint changes.

## Conflicts and resolutions

1. **`App/CheinDataLiveRegistry.swift`** (safety vs result). Both lanes added a registration line. I kept both: `CheinSafetyLiveRegistration.register` and `L19FinishLiveRegistration.register`.
2. **`CheinUI/Sources/L06Messages/PostViews.swift`**, 3 menus (safety owns report/block, result owns share/copy link):
   - From crit-safety: `session.report(target: …)` and `blockAuthor()`, which is the real server block.
   - From crit-result: `session.copyLinkItem`, which is hidden while `QUESTIFY_SHARE_BASE_URL` is unset, and the `.compactMap { $0 }` that it requires.
   - Result-share's old toast-only `屏蔽` and target-less `report()` were dropped.
3. **`App/NativeSessionServices.swift`** (result vs AR):
   - crit-result moved `onOpenURL` / `onContinueUserActivity` into the new `App/NativeSessionLinkIntake.swift`. AR had added its own `onOpenURL` in the old place.
   - Resolution: I removed AR's duplicate modifiers. AR's "Open in 城瘾" hook (`TemplateScanIncomingModel.shared.receive(url)`, which returns early) now sits at the top of `NativeSessionLinkIntake`'s `onOpenURL`.
   - This keeps a single URL intake, so model files never reach the deep-link parser.

## Tests and compile evidence

**Contract checks** (`python3 -m pytest Tests/ContractChecks -q`, pytest 9.1.1, Linux):

| Tree | Failed | Passed | Skipped |
|---|---|---|---|
| Base `origin/native/launch-1217` (`24e160208`) | 319 | 5722 | 61 |
| After the 6 merges (`abbc6acee`) | 322 | 5731 | 61 |
| Final (`4c850ad54`) | **319** | 5734 | 61 |

**The failing test ids at the final commit are the same as on the base**: no new failures and none fixed.

**About 311 vs 319.** On this Linux runner the base itself fails 319. crit-sample saw the same 319 on the base. The 311 figure came from crit-ci's machine. The integration adds nothing above whatever the base fails in a given environment.

The 3 regressions fixed in `4c850ad54`:
- `test_appsec_review…test_5_local_data_protection_and_client_data_catalog` and `test_ops_safety_contracts…test_audit_tool_catalog_is_complete`. Two new local stores were not in the catalog:
  - `App/CheinDataSafetyLive.swift`: UserDefaults blocked-member names.
  - `App/PlayKitRealityModel.swift`: Caches `ar-models` staging.
  - Fix: both added to `docs/ops-safety/client-data-catalog.json`.
- `test_template_authoring_contracts…test_production_hard_off_and_no_live_transport`. `Core/TemplateScanAR.swift` (AR's `TemplateScanMediaUploader`, which calls `api/common/uploadOSS`) matched the `*Template*.swift` "no URLRequest" guard.
  - Fix: I added it to the existing allowlist next to the other non-authoring wire files.
  - I also added a new assertion that this file never contains `/api/template/`, `TemplateAuthoringHTTPTransport` or `URLSession`, so the guard's intent still holds.
  - **For owner/AR review**: if you would rather move the uploader into a file without "Template" in its name, revert the allowlist entry.

**Generated files:**
- `proto/build_manifest.py`: no change (116 page modules).
- `tools/check_privacy_manifest.py`: PASS.
- `proto/dist` was **not** rebuilt. No CI or contract check reads it, and rebuilding it would add a large diff unrelated to this integration.

**CI compile:**
- `cheinui-compile.yml`, workflow_dispatch on `integrate/launch-1219` at `abbc6acee`: **success**. https://github.com/XXsocietyee/chein-app/actions/runs/50426817167
- `4c850ad54` and this report change only `docs/`, `handoff/` and `Tests/ContractChecks/`. The workflow's path filter excludes those, so the green run covers all compiled code.
- No compile fixes were needed.

**Fast-forward:**
- `native/launch-1217` was fast-forwarded to the `integrate/launch-1219` commit that adds this report.
- Command: `git push origin integrate/launch-1219:native/launch-1217`, without force.

No secrets, signing settings or production endpoints were touched.

## What each lane left NOT done (from their reports)

**CRIT-CI**
- Backend: `POST api/app/diagnostics/metrickit` plus its migration. Then flip `QuestifyMetricKitUpload` in a TEST build and update the App Privacy answers.
- L09 p50/p95 numbers: NOT_RUN. They need a signed device build running for at least a day, or an Instruments trace.
- Owner:
  - the deployed backend jar commit and `cy_migration_history` max (UNKNOWN in BASELINE.md)
  - the developer-portal app group for build 24
  - branch protection and required checks
  - whether nightly should target `native/launch-1217`
- Test triage owners:
  - crit-sample: 3 ProjectEdit CoreTests
  - topic pricing: 6 TopicPricing tests
  - design system: 2 token tests
  - release/crit-safety: G1 account-deletion e2e
  - roam/social: 13 `InvalidTransition` failures and the NearbyMap hang
- No Linux contract-check ratchet job (fail above the base count).

**CRIT-PLAY**
- No device retest (offline, kill during submit, replay). The evidence is SOURCE_EXISTS only.
- Maestro `play-server-loop.yaml` has not been run. It needs a TEST player with a topic registration.
- Backend must read `isSimulatedBySoftware` and `coordSystem` on `/api/play/arrive`.
- Owner must confirm the decision-22 conflict: the native server-driven run for real plays, with the WebView game kept only for 本地试玩 and DEBUG.
- Owner review is needed for the HTML states `submit-pending` and `submit-confirmed`.
- `installMyProjectMutator` (host cancel = refund) is not installed. That is the L17 lane's call.

**CRIT-SAMPLE**
- No item reached RUNTIME.
- Team ready is not shown: there is no endpoint.
- L11 owner: native checkout and activity detail without a session path. Free tickets still reach `showSuccessPreview`.
- The items it left for crit-play, crit-safety and crit-result are covered by those lanes in this merge.

**CRIT-SAFETY**
- Nothing is RUNTIME_VERIFIED.
- Server blocked list: the backend `GET /api/im/blocks` is missing, so the list covers this device only.
- The `agePolicy` server flag is missing.
- Owner review of the age gate is still needed:
  - re-ask after reinstall
  - per-market flag
  - old `LoginView(intent:)` paths are not gated
- Profile report/block is SOURCE_EXISTS only: there is no live profile of another member.
- Club post comment report has no live comments to report.
- Findings outside the lane:
  - the fake share and SOS in the `RoamSessionView` previews
  - the Analytics purpose in the privacy manifest
  - the unused `WorkshopStoreKitLauncher`

**CRIT-RESULT**
- Nothing is DEVICE_VERIFIED.
- Backend: add `earnedXp` to `PlayerRunReportVO`. The XP row stays hidden until then.
- Owner: `QUESTIFY_SHARE_BASE_URL` is empty, so share links are hidden in every build.
- The AASA deploy waits on the owner. `QUESTIFY_ASSOCIATED_DOMAINS` stays NO.
- Single-run recap: BLOCKED on HTML review.
- Funnel analytics events: NOT DONE.
- App Clip and NFC are deferred.
- Push-notification taps (`nativeEntry`) are not shown in the native UI.

**CURSOR-AR-CREATOR**
- The backend accepts only GLB. USDZ, .reality and Object Capture results stay on the device.
- `markerWidthCm` and `modelSizeCm` do not reach players (the three-part backend change is proposed, not made).
- Owner questions:
  - whether to ship the USDZ change on the backend
  - player approval for plane and marker, which uses API-host origins
  - marker scale estimation versus requiring a width
- Device-only Maestro steps (`LOCAL_DEVICE=1`) have not been run.
- iOS 27 next steps are listed in `AR-REFERENCES.md`.

## Skipped

- Nothing was skipped. All six branches were merged.
- `proto/dist` was not rebuilt (see above).
- The `ios-tests-hosted.yml` hosted test run was not triggered. The task asked only for the compile workflow.
