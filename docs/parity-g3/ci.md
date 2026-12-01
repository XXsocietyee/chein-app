# Lane G3-ci — CI gates for `Current native checks`

Branch: `parity/g3-ci` (from `origin/ui/combined-r7` @ `f2dec317e6f5`). Workflow: `.github/workflows/native-ios.yml`.
Reference failure: run 46504275224 (workflow_dispatch, mode=full) — `controls` and `secrets` failed, every native/ui/platform job skipped, and `current-checks` then failed downloading the plan artifact that `controls` never produced.

## 1. Why each job failed

| Job | Failing step | Cause | Fix on this branch |
|---|---|---|---|
| `controls` | Current source, declarations, and deletion audit | `python3 -B tools/current_ci.py check` → `ValueError: Current source or test inventory changed without manifest audit`. The manifest snapshot was last true to the tree at `24bc3b297`; four later commits (`077975a4d`, `e0bd7724b`, `b438a2e4d`, `578b833fd`) hand-patched the manifest, and the snapshot no longer matched (≈5,800 source hashes and ≈2,300 test identities differed at `578b833fd` alone). | Ledger refreshed with the tool (section 2). |
| `controls` (next step, latent) | Select changed current groups plus explicit smoke | `current_ci.source_identity` requires `GITHUB_REPOSITORY == 'liboyang42-cpu/chengyin-ios'` in CI. The repo is now `XXsocietyee/chein-app`, so `plan` would raise `Unexpected current CI origin` once `check` passed. A real gate problem. | Pin updated to `XXsocietyee/chein-app`. Event check unchanged. New test `CurrentCIOriginControls` rejects the old name, a fork, an empty value and an unknown event. |
| `secrets` | `gitleaks/gitleaks-action` (`gitleaks detect`, all refs) | 53 `generic-api-key` findings, all false positives (section 3). | 43 exact path+line allowlist entries in `.gitleaks.toml`. |
| `current-checks` | download-artifact | Secondary: there was no plan artifact because `controls` failed. | Clears once `controls` passes. |

## 2. Ledger refresh (task A)

* Base: **`24bc3b297046dda6a6d0d34c3226ac9a69203ebc`**. I recomputed `snapshot(root, rev)` for every commit that touched `tools/current_ci_manifest.json`: `a6871477c` (the recorded `comparison_base`), `5090049b2` and `24bc3b297` MATCH. `077975a4d` and every later manifest commit DIFF. So `24bc3b297` is the newest commit whose snapshot matched its tree. `required_since` stays `2c2b9d7465605e2275ac8f9474262e67b73b08d8`.
* Command: `python3 -B tools/current_ci.py refresh --base 24bc3b297046dda6a6d0d34c3226ac9a69203ebc` → 4,057 added, 179 removed (the added count includes the 2 new control tests on this branch).
* Retirement reviews (`tools/current_ci_retirements.json`): 3 of the 179 already had reviews. I added 176. Each names the **non-merge** commit that deleted the file or the declaration, with its date and subject. Merge commits were skipped when attributing a removal. 171 say "no same-named replacement exists … a coverage reduction, not equivalent coverage". 5 name a same-named method elsewhere as a relocation *candidate only*. None claims equivalent coverage. Largest sources: `943af39ad` (41, contract ratchet 104→54), `94c74f65b` (33), `d30bcfdc6` (11), `d9d0bd767` (8, badge wall), `4f8a3b7c6`, `9270aa999`, `a12ffd853`, `1fafb85c6` (7 each).
* `additional_base_test_reviews` (bases `4e7349186`, `a8d387e20`, `ab2d3905e`) failed with `Replacement test source changed; review required`. I found the originally bound file version by sha256 and compared each replacement method body. 9 bindings had unchanged bodies; only other parts of the file had changed. 8 had changed bodies: a tab rename (Explore→Home, Passport→Me), load-more by scroll instead of tap, save-local moved into the ⋯ menu (still asserted disabled), and apply now sends a required `joinMessage`. Each asserted behaviour is still present. The hashes were re-bound and each affected reason was extended with an explicit "renewed 2026-11-30 by lane G3-ci" note that describes the diff.
* `tools/current_ci.py` checks were **not** weakened. The only change is the repository pin in `source_identity`.
* Results: `python3 -B tools/current_ci.py check` → `PASS_CURRENT_SOURCE_LEDGER`. `python3 -B -m unittest -v tools.tests.test_current_ci tools.tests.test_current_native tools.tests.test_export_current_ui_audit` → OK. `tools/check_scaffold.py` → PASS. A local CI-environment `plan --mode full` → `full-current-regression`, 20,061 core, 8,056 app-unit, 1,465 UI methods in 148 shards.

## 3. Secret scan (task B)

gitleaks v8.24.3 (built from the tagged module source; the prebuilt-binary download was refused in this sandbox). I did not print any secret values: findings were inspected only as masked shapes (UUID, hexN, word structure, JWT header/payload key names).

* The baseline reproduces exactly: 53 findings, all `generic-api-key`. 51 are on `ui/combined-r7` history. 2 commits are only on other refs scanned by the action (`07c636418` mini-program snapshot, `3a88cb8a6` design hand-off).
* **All 53 are class (a), false positive**: test fixtures, UUID idempotency/prepare keys, keys marked dummy/fixture/synthetic, UserDefaults and localization key names, a design-tool file id, a client session-correlation id in an e2e log, and code expressions.
* Mechanism: 43 `[[rules.allowlists]]` entries, one per unique (path, line). Each has `condition = "AND"`, `regexTarget = "line"`, one exact `^…$` path and one exact line regex with string literals hex-escaped. The regex allows the optional leading `\n` that gitleaks 8.24 includes in `Line`. The entries are not commit-bound, so they also cover merge-diff duplicates from the workflow's `--log-opts="--full-history -m HEAD"` step. Any edit to one of those lines is scanned again. A new test `SecretScanAllowlistControls` checks that the entries stay single-path and literal-line.
* Verification: the 53 finding commits were scanned with the old config (53 findings) and the new config (0). The files this branch adds or changes (`.gitleaks.toml`, `tools/tests/test_current_ci.py`, `tools/current_ci.py`, `tools/current_ci_retirements.json`, this doc) scan clean. **No complete full-history scan with the new config finished locally**; the dispatched `secrets` job is the authoritative check.

### e2e log follow-up (lead request, 2026-12-01)

`docs/release/e2e/20261113/requests.03-roam.log:9` has a roam `clientSessionKey` (32 hex) in both the query string and the response body. The log has no auth header or token. The key is a client-generated session correlation id, so it is classified (a). I can't prove the real backend won't accept it as a lookup handle, so it is **redacted in the current tree** (`REDACTED-G3-CI`). History is not rewritten. The exact-line allowlist entry still covers the historical line, and the redacted line no longer matches the rule.

### REAL — owner must rotate

None. No finding was classified as a real credential, so nothing was removed from the tree and no history was rewritten.

### Classification of all 53 findings

| # | Fingerprint (commit:file:rule:line) | Class | Reason | Entry |
|---|---|---|---|---|
| 1 | `d7ace7577bed984671197d049e515102ac73364b:Tests/CoreTests/K60StripePayContractTests.swift:generic-api-key:53` | (a) FP | Dummy Stripe-style client-secret fixture string (literally marked fixture/dummy) | #1 |
| 2 | `6fdeb5ad37f39ef22a846e82527cf6905caabe7e:Tests/CoreTests/K60IMWebhookContractTests.swift:generic-api-key:407` | (a) FP | Dummy IM webhook signing-secret fixture (literally marked dummy) | #2 |
| 3 | `6fdeb5ad37f39ef22a846e82527cf6905caabe7e:Tests/CoreTests/K60IMWebhookContractTests.swift:generic-api-key:521` | (a) FP | Dummy IM webhook signing-secret fixture (literally marked dummy) | #3 |
| 4 | `857af4237f27b3833ae929f8e733a407679dff70:Tests/CoreTests/K60CommunityTrustContractTests.swift:generic-api-key:60` | (a) FP | Synthetic idempotency-key fixture | #4 |
| 5 | `857af4237f27b3833ae929f8e733a407679dff70:Tests/CoreTests/K60CommunityTrustContractTests.swift:generic-api-key:95` | (a) FP | Synthetic idempotency-key fixture | #5 |
| 6 | `00a0612443a8154c6258682dcb127c3ce51ba741:Tests/CoreTests/K60RoamMapContractTests.swift:generic-api-key:197` | (a) FP | Synthetic roam clientSessionKey (client correlation id) fixture | #6 |
| 7 | `00a0612443a8154c6258682dcb127c3ce51ba741:Tests/CoreTests/K60RoamMapContractTests.swift:generic-api-key:205` | (a) FP | Synthetic roam clientSessionKey (client correlation id) fixture | #7 |
| 8 | `00a0612443a8154c6258682dcb127c3ce51ba741:Tests/CoreTests/K60RoamMapContractTests.swift:generic-api-key:514` | (a) FP | Synthetic roam clientSessionKey (client correlation id) fixture | #8 |
| 9 | `91ae64b8151defc81736397043160c4a967c9ee0:Tests/CoreTests/K60GroupPollContractTests.swift:generic-api-key:22` | (a) FP | Fixture UUID poll key | #9 |
| 10 | `a54f06d79820ff3eb41c8a9b923a0ea796a70cdb:Tests/CoreTests/K60OrientScoringContractTests.swift:generic-api-key:145` | (a) FP | Synthetic idempotency-key fixture | #10 |
| 11 | `a54f06d79820ff3eb41c8a9b923a0ea796a70cdb:Tests/CoreTests/K60OrientScoringContractTests.swift:generic-api-key:146` | (a) FP | Synthetic idempotency-key fixture | #11 |
| 12 | `a54f06d79820ff3eb41c8a9b923a0ea796a70cdb:Tests/CoreTests/K60OrientScoringContractTests.swift:generic-api-key:167` | (a) FP | Synthetic idempotency-key fixture | #12 |
| 13 | `a54f06d79820ff3eb41c8a9b923a0ea796a70cdb:Tests/CoreTests/K60OrientScoringContractTests.swift:generic-api-key:167` | (a) FP | Synthetic idempotency-key fixture | #12 |
| 14 | `a54f06d79820ff3eb41c8a9b923a0ea796a70cdb:Tests/CoreTests/K60OrientScoringContractTests.swift:generic-api-key:168` | (a) FP | Synthetic idempotency-key fixture | #11 |
| 15 | `e5f9a1d4e8277bfef6a171043b259b9f4f80a1a8:Tests/CoreTests/K60LiveActivityContractTests.swift:generic-api-key:31` | (a) FP | Readable Live Activity plan-key fixture | #13 |
| 16 | `350bbb1e9a0c1d3aa1563c4cdff0e77007ca7a7a:Tests/CoreTests/G6CapabilitySourceTests.swift:generic-api-key:283` | (a) FP | Fixture UUID AI prepareKey (idempotency id) | #14 |
| 17 | `350bbb1e9a0c1d3aa1563c4cdff0e77007ca7a7a:docs/release/receipts/cursor-k40-ai.md:generic-api-key:302` | (a) FP | Receipt quoting the fixture UUID AI prepareKey from G6CapabilitySourceTests | #15 |
| 18 | `350bbb1e9a0c1d3aa1563c4cdff0e77007ca7a7a:docs/release/receipts/cursor-k40-ai.md:generic-api-key:314` | (a) FP | Receipt quoting the fixture UUID AI prepareKey from G6CapabilitySourceTests | #16 |
| 19 | `1b09f1e2ba02a6f5d911bd118fb157f345665a38:Tests/AppUnitTests/AICreationReleaseCompositionTests.swift:generic-api-key:105` | (a) FP | Fixture UUID AI prepareKey (idempotency id) | #17 |
| 20 | `fcc8f1e33125287b9b083be0dd7c03a283c1104b:Tests/CoreTests/AccountDeregistrationAppleReauthTests.swift:generic-api-key:36` | (a) FP | Synthetic JWT-shaped Apple reauth fixture (RS256 header, sub-only payload, 4-char signature; not a valid token) | #18 |
| 21 | `586dbe4ae9250d4f70ba836966d599c0a774914c:App/MPGap/AccountPublish/ProjectEditD20Sheet.swift:generic-api-key:233` | (a) FP | Localization error-key name, not a credential | #19 |
| 22 | `07c636418ef55deacea4bd9b56fb29171e10e089:chengyinhub-xcx/tests/unit/checkout-in-sheet-profile-1122.test.js:generic-api-key:327` | (a) FP | Analytics event-key assertion in mini-program unit test | #20 |
| 23 | `aff6ae8d52e21e9fd7035194deb900f7767b8c77:App/CityKit/CityLiveOnMap.swift:generic-api-key:23` | (a) FP | UserDefaults preference key name, not a credential | #21 |
| 24 | `3a88cb8a6e31f37b02f5927fadb91c584c66071b:docs/design/handoff-r2/review/r1-build-DEF.json:generic-api-key:2` | (a) FP | Design-tool file identifier (fileKey) in a review hand-off, not an access token | #22 |
| 25 | `3a88cb8a6e31f37b02f5927fadb91c584c66071b:docs/design/handoff-r2/review/r1-build-tg-CEF.json:generic-api-key:2` | (a) FP | Design-tool file identifier (fileKey) in a review hand-off, not an access token | #23 |
| 26 | `3a88cb8a6e31f37b02f5927fadb91c584c66071b:docs/design/handoff-r2/review/r1-build-tg-A2.json:generic-api-key:2` | (a) FP | Design-tool file identifier (fileKey) in a review hand-off, not an access token | #24 |
| 27 | `081c50085d9c07437f71c163383d0168ea136c85:Tests/AppUnitTests/PremergeScreensViewModelTests.swift:generic-api-key:26` | (a) FP | Synthetic stub-server token literally named synthetic-premerge | #25 |
| 28 | `b1c47ecdeabb3e1b619840a1288ea752c2e601bc:Tests/CoreTests/OfflineRetryPackage63Tests.swift:generic-api-key:236` | (a) FP | Synthetic offline-queue idempotency-key fixture | #26 |
| 29 | `b1c47ecdeabb3e1b619840a1288ea752c2e601bc:Tests/CoreTests/OfflineRetryPackage63Tests.swift:generic-api-key:238` | (a) FP | Synthetic offline-queue idempotency-key fixture | #27 |
| 30 | `b1c47ecdeabb3e1b619840a1288ea752c2e601bc:Tests/CoreTests/OfflineRetryPackage63Tests.swift:generic-api-key:251` | (a) FP | Synthetic offline-queue idempotency-key fixture | #28 |
| 31 | `b1c47ecdeabb3e1b619840a1288ea752c2e601bc:Tests/CoreTests/OfflineRetryPackage63Tests.swift:generic-api-key:288` | (a) FP | Synthetic offline-queue idempotency-key fixture | #29 |
| 32 | `d65e36f51d4b1f3fc9e8e7e10005e82531b79c40:Tests/CoreTests/OfflineRetryPackage63Tests.swift:generic-api-key:371` | (a) FP | Synthetic offline-queue idempotency-key fixture | #30 |
| 33 | `46497191b6c87ed571e045f50737a68d588de571:Tests/CoreTests/OfflineRetryPackage63Tests.swift:generic-api-key:236` | (a) FP | Synthetic offline-queue idempotency-key fixture | #26 |
| 34 | `46497191b6c87ed571e045f50737a68d588de571:Tests/CoreTests/OfflineRetryPackage63Tests.swift:generic-api-key:238` | (a) FP | Synthetic offline-queue idempotency-key fixture | #27 |
| 35 | `46497191b6c87ed571e045f50737a68d588de571:Tests/CoreTests/OfflineRetryPackage63Tests.swift:generic-api-key:251` | (a) FP | Synthetic offline-queue idempotency-key fixture | #28 |
| 36 | `46497191b6c87ed571e045f50737a68d588de571:Tests/CoreTests/OfflineRetryPackage63Tests.swift:generic-api-key:288` | (a) FP | Synthetic offline-queue idempotency-key fixture | #29 |
| 37 | `675658532402d03228ddefc520644c79f603a9fa:App/DesignFixtures/CurFixtures2.swift:generic-api-key:141` | (a) FP | Design fixture JSON with fixture UUID prepareKey and synthetic requestId | #31 |
| 38 | `266f91284ce4bfbde883dc659223f2eb073bada0:Core/GameplayPresetClient.swift:generic-api-key:30` | (a) FP | Swift validation expression on presetKey length, not a credential | #32 |
| 39 | `9f3afe083bad626b8b000cc26d8b1fb83cf83a4e:App/DesignFixtures/CurFixtures2.swift:generic-api-key:141` | (a) FP | Design fixture JSON with fixture UUID prepareKey and synthetic requestId | #31 |
| 40 | `a44526611add7f2a7b57244c8fc8d69d53384233:docs/release/e2e/20261113/requests.03-roam.log:generic-api-key:9` | (a) FP | E2E request log line: roam clientSessionKey is a client-generated session correlation id, not an auth credential | #33 |
| 41 | `a44526611add7f2a7b57244c8fc8d69d53384233:docs/release/e2e/20261113/requests.03-roam.log:generic-api-key:9` | (a) FP | E2E request log line: roam clientSessionKey is a client-generated session correlation id, not an auth credential | #33 |
| 42 | `83796dab60d4c66097a1f9bf981d6c8fbe319f9f:Tests/AppUnitTests/G6CapabilityGrantTests.swift:generic-api-key:27` | (a) FP | Fixture UUID AI prepareKey (idempotency id) | #34 |
| 43 | `83796dab60d4c66097a1f9bf981d6c8fbe319f9f:Tests/CoreTests/G6CapabilitySourceTests.swift:generic-api-key:158` | (a) FP | Fixture UUID AI prepareKey (idempotency id) | #35 |
| 44 | `83796dab60d4c66097a1f9bf981d6c8fbe319f9f:Tests/CoreTests/G6CapabilitySourceTests.swift:generic-api-key:262` | (a) FP | Fixture UUID AI prepareKey (idempotency id) | #36 |
| 45 | `83796dab60d4c66097a1f9bf981d6c8fbe319f9f:Tests/CoreTests/G6CapabilitySourceTests.swift:generic-api-key:263` | (a) FP | Fixture UUID AI prepareKey (idempotency id) | #37 |
| 46 | `83796dab60d4c66097a1f9bf981d6c8fbe319f9f:Tests/CoreTests/G6CapabilitySourceTests.swift:generic-api-key:276` | (a) FP | Fixture UUID AI prepareKey (idempotency id) | #38 |
| 47 | `a89f4f84a8090bb8d5fb4bb6f0b93499a6dbfa55:docs/release/ui-strings-roam.json:generic-api-key:13` | (a) FP | Localization key name, not a credential | #39 |
| 48 | `7c998d8eefa739e125afabb9059c13ff3ff2490a:Tests/CoreTests/AccountScopedPersistenceTests.swift:generic-api-key:56` | (a) FP | UserDefaults key names in persistence-scope tests | #40 |
| 49 | `7c998d8eefa739e125afabb9059c13ff3ff2490a:Tests/CoreTests/AccountScopedPersistenceTests.swift:generic-api-key:72` | (a) FP | UserDefaults key names in persistence-scope tests | #41 |
| 50 | `7c998d8eefa739e125afabb9059c13ff3ff2490a:Tests/CoreTests/AccountScopedPersistenceTests.swift:generic-api-key:96` | (a) FP | UserDefaults key names in persistence-scope tests | #40 |
| 51 | `7c998d8eefa739e125afabb9059c13ff3ff2490a:Tests/CoreTests/AccountScopedPersistenceTests.swift:generic-api-key:109` | (a) FP | UserDefaults key names in persistence-scope tests | #41 |
| 52 | `7c998d8eefa739e125afabb9059c13ff3ff2490a:Tests/CoreTests/AccountScopedPersistenceTests.swift:generic-api-key:119` | (a) FP | UserDefaults key names in persistence-scope tests | #42 |
| 53 | `7c998d8eefa739e125afabb9059c13ff3ff2490a:Tests/CoreTests/AccountScopedPersistenceTests.swift:generic-api-key:142` | (a) FP | UserDefaults key names in persistence-scope tests | #43 |

## 4. Workflow (task D)

* `on.push.branches` adds `parity/g1-integration` and `ui/combined-r7`. Nothing else in the workflow changed.
* `strategy.max-parallel: 20` is kept on all three matrices (`native`, `ui`, `platforms`).
* Existing semantics apply to the new branches: a push to a branch other than `integration/wave2-20261019` runs MODE `full`, with base = `github.event.before`.

## 5. Residual risks / not verified here

* No macOS/Xcode in this sandbox. Swift compile and test results come only from the dispatched workflow.
* The `secrets` job has `timeout-minutes: 10`. Its second step (`gitleaks git … -m HEAD`, every merge diffed against each parent over ~13k commits) has never run in this repo: run 46504275224 failed before reaching it. In this sandbox both the `-m` scan and even a plain `--full-history HEAD` scan were stopped at a 30-minute limit before finishing, so full-history results here come only from the targeted check above. The CI runner's own `gitleaks detect` over all refs finished in under a minute in run 46504275224, but the `-m` variant's runtime there is unknown. If CI times out there, that is a timeout and not a finding. I left the job timeout unchanged because the brief allows no other workflow semantics change. The lead should decide whether to raise it.
* gitleaks-action scans **all refs**. New findings pushed by other lanes after this review will still fail the gate. That is intended.

## 6. Commits on `parity/g3-ci`

1. `fix(ci)`: CI origin pin set to `XXsocietyee/chein-app` and origin test added. Push branches `parity/g1-integration` and `ui/combined-r7` added.
2. `chore(ci)`: ledger refreshed against `24bc3b297` with 176 retirement reviews and 17 renewed replacement bindings (8 with changed bodies, 9 unchanged).
3. `fix(ci)`: 43 exact gitleaks false-positive entries, the allowlist guard test, this doc, and the final ledger refresh.

4. `docs(ci)`: e2e log session key redacted in the current tree; ledger refreshed.

STATUS: DONE - tasks A–D are done. Locally: `check` passes, the controls unit tests pass, scaffold passes, and a CI-environment full plan builds. All 53 gitleaks findings are false positives with exact path+line entries; there are no real credentials and nothing to rotate. Still unverified here: Swift build and tests (no macOS), and a complete full-history `-m` gitleaks run (stopped at the sandbox's 30-minute limit). Both depend on the lead's dispatched workflow run.
