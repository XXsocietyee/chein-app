# core-green r3 receipt: Core test suite to green

Branch `mp/r3-core-green` from `origin/ui/combined-r7` (`fe911ad13`). Source list: `docs/release/core-test-failures-1129.md` (coordinator Mac run 11-29 04:03 UTC, 31 cases).
No compiler on this lane: every edit is small and checked by hand for types and labels. Needs a Mac `swift test --filter QuestifyCoreTests` to confirm.
Money switches, merchant gating, virtual goods (off) and production refusal of unreviewed routes are unchanged.

## Run 1 (11-29)

The coordinator had already fixed or updated 24 of the 31 cases (see "Fixed by the coordinator" and the notes in the failure list, commits `a8016897d`..`fe911ad13`). This run closes the remaining 7.

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| PrivacyProtectionPageModelTests.testDeviceGrantWithoutAServerRowIsReady | `/api/compliance/usage-records` was marked `.liveInProduction` and was in `playGapOwnerGrant`, so the page dropped `usageRecordHistoryHidden`. The deployed backend does not serve the route: `Tests/ContractChecks/fixtures/backend_route_status.csv` says NO-BACKEND, the backend lane's 20:40 contract cleanup (brief round3-1127 §"Contract cleanup", row usage-records → repoint) says the same, and mp-nav-r3 removed the Settings row for that reason | (a) route marked `.missing` and removed from the grant; history stays hidden | `Core/ChinaReviewedRouteCapability.swift` |
| PrivacyProtectionPageModelTests.testUnknownEventIsNotZeroAndLiteralZeroStaysZero | same cause: `usageRecordCountText` returned "—" / "0" for an unserved route | (a) same fix | `Core/ChinaReviewedRouteCapability.swift` |
| PrivacyProtectionPageModelTests.testMoneyWritesAndUsageRecordRouteStayOff | same cause | (a) same fix. The contract check `test_pages_privacy_index_page_ready.py` had pinned the mistake (h-ratchet row 21); it now pins `.missing` | `Core/ChinaReviewedRouteCapability.swift`, `Tests/ContractChecks/test_pages_privacy_index_page_ready.py` |
| PlayModeLifecycleTests.testFreeEvidenceRejectsOrientationAnswerGPSAndSensorCommands | free mode `review()` accepted a GPS fix (`.merchantScan` + `.location`) for any store not set to SCAN/ONLINE. The only GPS path, `PlayArrivalService.offer` → `.freeVisit`, also requires `snapshot.isStoryLocked(node)`, so an unlocked store could be "arrived" by location without the 我已到达 control ever showing | (a) review requires `isStoryLocked`, matching the offer | `Core/PlayExperienceCoordinator.swift` |
| PublicPlayTemplateReadRouteTests.testInfoListAndHomeDataMatchTheDiscoveryServiceBodies | the multipart parser did `afterName.dropFirst(4)`, but `"\r\n"` is one Swift Character, so it also dropped the first two characters of every value (`id=8` → ""). Every `api/template/info` / `api/template/list` read was refused by the route gate. Same bug as `db3a2af14` in the ticket-wallet parser | (a) drop `"\r\n\r\n".count` Characters | `Core/PublicPlayTemplateReadRoute.swift` |
| SignedInContentDetailTests.testGuestTopicDetailDoesNotDispatchAndRoleABADropsLate401 | topic detail is the public MP read `api/topic/info-to-user`; `TopicSessionReader.topicDetailDocument` sends a guest's request with no token (deliberate, `Core/TopicReading.swift`) | (b) the guest now dispatches. The test still asserts there is no Authorization header, no session expiry, and that the role A-B-A late 401 is dropped | `Tests/CoreTests/SignedInContentDetailTests.swift` |
| SignedInContentDetailTests.testActivityMalformedAndUnauthorizedEnvelopeStayErrors | `api/activity/info` decodes `code` as an Int or a numeric string (`ActivityService.DetailEnvelope`, with R7-PC-C1-1; the MP compares `res.code == 200` loosely), so `{"code":"200","data":{"id":21}}` is a valid answer | (b) the string-code case uses a wrong id (22) and still has to fail; the other malformed and 401 cases are unchanged | `Tests/CoreTests/SignedInContentDetailTests.swift` |
| MerchantOfferWithdrawalUnifiedStoreTests.testKnownHistoricalRootReadsExactScopeAndNeverAcknowledgesOrRewrites | fixture: on macOS `URL.resolvingSymlinksInPath()` strips `/private`, which leaves `/var/...`; `/var` is a symlink, so the journal's `O_NOFOLLOW` walk refused the root with `persistence`. That refusal is correct production behaviour | (b) fixture uses `realpath` for a canonical, symlink-free temp directory; the journal's no-symlink rule is unchanged | `Tests/CoreTests/MerchantOfferWithdrawalUnifiedStoreTests.swift` |

Gates before push: `check_design_consistency.py` pass, `check_a11y_lint.py` pass, `contract_ratchet.py --check` 46 failing, baseline 46, new 0.

## Run 2 (11-29)

No newer failure list: `docs/release/core-test-failures-1129.md` is still the 04:03 UTC run, and run 1 closed all 31 of its cases. Merged `origin/ui/combined-r7` (`452279df3`). Since run 1 it changes nothing in `Core/`. It only adds 16 new `Tests/CoreTests/K60*` files from the k60-contracts lane. I checked those files by hand for the four compile traps in the brief (03:10 UTC section) and found none: no `await` inside an `XCTAssert`/`XCTUnwrap` call, no `hash`/`description`/`name` properties, every `OperationEndpointApproval(...)` is called with `try` inside a throwing function, and no `[Any]` equality. Whether they pass needs the next Mac run. No test or production edits this run.

## Run 3 (11-29)

The failure list is still the 04:03 UTC run. The coordinator added one note since run 2 (`0b449b080`): they decided that `/api/compliance/usage-records` going `.liveInProduction` in 5f15cb741 was deliberate, and they updated the three privacy tests on `ui/combined-r7` so the page shows the history. ('—' for unknown and '0' for a literal zero; money switches are still asserted off.) That contradicts my run-1 fix, which marked the route `.missing`. After merging, this branch had the coordinator's tests against my `.missing` code, so all three would fail again.

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| PrivacyProtectionPageModelTests (3: DeviceGrantWithoutAServerRow, UnknownEventIsNotZero, MoneyWritesAndUsageRecordRouteStayOff) | coordinator decision `0b449b080`: usage-records is live on purpose (5f15cb741) | run-1 route change reverted to the `ui/combined-r7` version, and the contract check `test_pages_privacy_index_page_ready.py` too (it pins `.liveInProduction` again). Tests are the coordinator's. The privacy tests still assert money, payout, withdrawal and virtual goods off, and that unknown never reads as 0 | `Core/ChinaReviewedRouteCapability.swift`, `Tests/ContractChecks/test_pages_privacy_index_page_ready.py` |

Gates: design consistency pass, a11y lint pass, contract ratchet 46 failing, baseline 46, new 0.

Open for the owner/backend: `Tests/ContractChecks/fixtures/backend_route_status.csv` still lists usage-records as NO-BACKEND. If the deployed backend really doesn't serve it, the history read fails and shows the unknown state ('—'), not a false 0.

This branch's other run-1 fixes still hold and don't overlap the coordinator's: PlayModeLifecycle (free GPS arrival needs a story lock), PublicPlayTemplateReadRoute (multipart `\r\n` Character drop), SignedInContentDetail (2, stale), MerchantOfferWithdrawal (fixture realpath). `ui/combined-r7` doesn't have them yet.

## Run 4 (11-29)

No failing tests left to work on. The coordinator's Mac run on `ui/combined-r7` at `6c9ac7e80` (11:44 UTC) reports the **full Core suite green: 19191 passed, 0 failed** (commit message). That run already includes this branch's run 1–3 fixes (merged at `bbc8fe5cb` / `8c22d3c9d`). The coordinator also tightened the PlayModeLifecycle free-GPS case on top of my story-lock fix. `docs/release/core-test-failures-1129.md` is still the 04:03 UTC list and every case on it is closed.

I merged `origin/ui/combined-r7` (`6c9ac7e80`) cleanly. After the merge this branch has the same tree as `ui/combined-r7`, apart from this receipt. No test or production edits. Money switches, merchant gating, virtual goods (off) and production refusal of unreviewed routes are unchanged.

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| — | no failures in the newest run (19191/0) | — | — |

## Run 5 (11-29)

No failing tests left to work on. The newest result is the coordinator's brief note (12:40 UTC, `design/handoff-r2`): **full Core suite green on `ui/combined-r7` `e1e314682`, 19297 passed, 0 failed**. `docs/release/core-test-failures-1129.md` is still the 04:03 UTC list, and every case on it was closed in runs 1–3.

I merged `origin/ui/combined-r7` (`e1e314682`) cleanly, including the new K60TemplateDiscoveryContractTests and NearbyTeamJoinedFacesTests that the green run covered. Apart from this receipt, the branch tree matches `ui/combined-r7`. No test or production edits. Money switches, merchant gating, virtual goods (off) and production refusal of unreviewed routes are unchanged.

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| — | no failures in the newest run (19297/0) | — | — |

## Run 6 (11-29)

No failing tests to work on. The newest result is still the coordinator's 12:40 UTC note: full Core suite green on `ui/combined-r7` `e1e314682` (19297 passed, 0 failed). `docs/release/core-test-failures-1129.md` is still the 04:03 UTC list, and every case on it was closed in runs 1–3.

I merged `origin/ui/combined-r7` (`8c48379c3`, 241 commits after the green run). Since `e1e314682` it changes Core in four places: `OfficialAttendanceService` gained role, duty and receiving fields; `OwnMediaReview`/`OwnMediaStatus` gained `uploadDate` from `createdAt`; and `InFlightReadCoalescer.waiterCount` was added with a deterministic join in `InFlightReadCoalescerTests`. It also adds 11 new `Tests/CoreTests/K60*` files that no Mac run has covered yet. I checked all 11 by hand, without a compiler:
- **Compile:** every Core symbol they call exists with matching labels, `throws`/`async` and optionality, and none of the four compile traps (03:10 UTC) or the 12:40 UTC rules is present.
- **Runtime:** I traced the expected values against the code and found them right. Examples: the own-media upload dates in Beijing time (`1764000000000` ms → `2025-11-25`, `2026-11-20T01:30:00Z` → `2026-11-20`), the multipart and form bodies, the money-switch results (`testDerivation` nil in CoreTests), and the request counts.
- **Existing tests:** none of them compare an `OwnMediaAsset` or attendance snapshot whose JSON carries the new fields, so the additive defaults don't break them.
- **Non-blocking:** two `try await` calls on non-throwing async methods in `K60TemplateAuthoringContractTests` only produce a warning.

No test or production edits. Money switches, merchant gating, virtual goods (off) and production refusal of unreviewed routes are unchanged. Needs the next Mac `swift test` run to confirm the 11 new files.

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| — | no failures in the newest run (19297/0); 11 new K60 files reviewed, no problems found | — | — |

Gates: design consistency pass, a11y lint pass, contract ratchet 46 failing, baseline 46, new 0.

## Run 7 (11-29)

No failing tests to work on. The newest result is still the coordinator's 12:40 UTC note: full Core suite green on `ui/combined-r7` `e1e314682` (19297 passed, 0 failed). `docs/release/core-test-failures-1129.md` is still the 04:03 UTC list, and runs 1–3 closed every case on it.

I merged `origin/ui/combined-r7` (`25d588df8`) cleanly. Since run 6 it changes Core in one place:
- **New `Core/PhoneDialLink.swift`:** keeps ASCII digits and one leading "+", so `tel:` URLs work for numbers typed with spaces or dashes. Three App call sites use it, and it declares no type that already exists.

It also adds 7 new `Tests/CoreTests/K60*` files that no Mac run has covered yet: ContentDraft, CoopFlowRead, FEReferenceSettlement, IMMessaging, IMModeration, TopicContent and TopicCreatorEditor (1697 lines). I checked all 7 by hand, without a compiler:
- **Compile:** every Core symbol they call exists with matching labels, `throws`/`async`, optionality and access. None of the four 03:10 UTC traps or the 12:40 UTC rules is present. Helper types are private or nested, so they don't clash with other files.
- **Runtime:** I traced the expected values against the code and found them right. That covers:
  - the multipart and form bodies, and the sorted-key JSON bodies
  - GET reads with no body
  - the draft journal phases
  - the moderation request bodies and their settle/revoke steps
  - the topic editor `configVersion` staleness check
  - the coop settlement status mapping
- **Safety gates:** with `ReleaseMoneyWriteSwitch.testDerivation` nil, the FE reference settlement still withholds the payout write and sends nothing.
- **Portability (non-blocking):** `K60TopicContentContractTests` sends an unescaped CJK search keyword (钟楼), and `URLComponents` parses it on macOS. Only the macOS runner runs Core tests.

No test or production edits. Money switches, merchant gating, virtual goods (off) and production refusal of unreviewed routes are unchanged. Needs the next Mac `swift test` run to confirm the 7 new files.

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| — | no failures in the newest run (19297/0); 7 new K60 files reviewed, no problems found | — | — |

Gates: design consistency pass, a11y lint pass, contract ratchet 46 failing, baseline 46, new 0.

## Run 8 (11-29)

No failing tests to work on. `docs/release/core-test-failures-1129.md` is still the 04:03 UTC list, which runs 1–3 closed, and the newest Mac result is still the 12:40 UTC note (19297 passed, 0 failed on `e1e314682`).

I merged `origin/ui/combined-r7` (`80f23f52d`) cleanly. Since run 7 it changes Core in one place:
- **`OrientSessionTeam.leaderAvatar`:** an additive optional; a blank value decodes as nil. Its test in `K60OrientTeamContractTests` traces correctly.

It also adds 7 new `Tests/CoreTests/K60*` files that no Mac run has covered yet: ActivityMyProject, ApprovedTopicRelease, CircleThemeCityNode, IMAppeal, IMChannelTools, IMRole and IMWebhook (2102 lines). I checked all 7 by hand, without a compiler:
- **Compile:** every Core symbol they call exists with matching labels, `throws`/`async`, optionality and access. That includes:
  - `AnalyticsQueuedEvent`'s internal memberwise init, reachable through `@testable`
  - `OperationEndpointApproval` and `APIConfiguration`, both called with `try`
  - every `NativeWebhook*` signature
  
  None of the 03:10 or 12:40 UTC traps is present.
- **Raw strings:** I scanned all of `Tests/CoreTests` for a `#"…"#` literal that contains `"#` (the 15:00 UTC trap) and found none left after the coordinator's `5afaa0689` fix. Run 7 missed that case in K60TopicCreatorEditor; the scan now covers it.
- **Runtime:** I traced the expected values against the production code and found them right. That covers:
  - the webhook context, list, detail, logs and deliveries GETs, with their query order and headers
  - the create, update, delete, rotate, test and retry bodies, including `validateOriginal` and the receipt and one-time credential checks
  - the approved-topic review, prepare and publish selectors and receipts
  - the circle open, join, record and answer bodies
  - the analytics `accepted` count
  - city-node decoding
  - the activity multipart form and the publish-precheck 403 classification
  - IM roles, appeals, audit paging, check-in recovery, pin and attachment preview
- **Safety gates:** the activity cancel/refund route isn't touched, and its money switch is unchanged.

No test or production edits. Merchant gating, virtual goods (off) and production refusal of unreviewed routes are unchanged. Needs the next Mac `swift test` run to confirm the 7 new files.

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| — | no failures in the newest run (19297/0); 7 new K60 files plus 1 new OrientTeam test reviewed, no problems found | — | — |

Gates: design consistency pass, a11y lint pass, contract ratchet 46 failing, baseline 46, new 0.

## Run 9 (11-29)

No failing tests to work on. `docs/release/core-test-failures-1129.md` is still the 04:03 UTC list, which runs 1–3 closed, and the newest Mac result is still the 12:40 UTC note (19297 passed, 0 failed on `e1e314682`).

I merged `origin/ui/combined-r7` (`346d9d83c`) cleanly and pushed. Since run 8 it changes Core in three places, each checked by hand against its test:
- **`AppUniversalLinkRouter.withoutShareTracking`:** drops WeChat `from=singlemessage|groupmessage|timeline`, `isappinstalled` and `utm_*` before routing; `from=fabu` stays, and `/app/topic/7?from=elsewhere` still falls through to `CheinDeepLink`, which refuses a query (nil). `testWeChatAndCampaignTrackingItemsDoNotBreakAShareLink` traces correctly.
- **`ChannelMessageBurstGrouper` day dividers (owner 11-29 Discord rule):** a divider only where the China-time day changes. The updated `testBurstGrouping…` (6-minute gap: new group, no divider) and the new `testDayDividerOnlyWhereTheDayChanges` (["昨天", "今天", nil]) both trace correctly; no other test reads `precedingDividerText`.
- **`OfficialAttendanceDirections`:** WGS-84 → GCJ-02 once. I re-ran the projection formula: (30.2590, 120.1300) → (30.256708299537063, 120.13475875574993), exactly the test's values; outside China is unchanged.

It also adds 9 new or extended Core test files that no Mac run has covered yet: K60 Registration, ClubPost, TopicCover (diff), PlatformPass, Onboarding, GuildChannel, TopicLifecycle, NativeHome and Pay (about 1850 lines). All were read against Core without a compiler: signatures, `try`/`await`, access, the 03:10/12:40/15:00 UTC traps, top-level type clashes (all helpers private or nested), and every expected value (form-field order, multipart framing, body keys, decoders, money-switch gating with `testDerivation` nil and reset in `defer`). No problems found.

No test or production edits. Money switches, merchant gating, virtual goods (off) and production refusal of unreviewed routes are unchanged. Needs the next Mac `swift test` run to confirm the new files.

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| — | no failures in the newest run (19297/0); 3 Core changes and 9 new/extended test files reviewed, no problems found | — | — |

Gates: design consistency pass, a11y lint pass, contract ratchet 46 failing, baseline 46, new 0.

## Run 10 (11-29)

No failing tests to work on. `docs/release/core-test-failures-1129.md` is still the 04:03 UTC list, which runs 1–3 closed, and the newest Mac result is still the 12:40 UTC note (19297 passed, 0 failed on `e1e314682`).

I merged `origin/ui/combined-r7` (`9e51ea661`) cleanly and pushed. Since run 9 it changes Core in two places, each checked against its test:
- **`PublicContentShareLink.roamSession(shareToken:)` (mp-nav r3 23):** returns `https://www.chengyinhub.com/subpackageRoam/session/index?shareToken=<32 lowercase hex>`, or nil for any other token. It reuses `reviewedPage`, which keeps the URL only when `UniversalLinkParser` reads back the same `MiniProgramPageLink`. The `subpackageRoam/session/index` rule allows `shareToken` (MiniProgramPageLink.swift:110).
- **`RoamShareSnapshotPublisher.link(token:)`:** now tries the https link first and falls back to `chein://mp/…` only when that returns nil. No Core or App unit test pins the old `chein://` form; `App/RoamShareLinkRow.swift` is the only caller.

The new `testRoamFootprintShareIsTheMiniProgramSessionLinkThatRoutesBack` traces correctly. It also adds 3 new Core test files that no Mac run has covered yet: K60 ClubGovernance (22 tests), OrientSession (6) and PlayExperience (19). I read all 47 tests against Core without a compiler and found no problems. That covered:
- **Compile:** protocol conformance of the recorders (`HTTPTransport`, `ClubGovernanceOfflineTransport`), labels, `try`/`await`, `@MainActor` and internal access, and the 03:10, 12:40 and 15:00 UTC traps. The raw-string splices at OrientSession:55 and PlayExperience:228 are correct.
- **Runtime:** expected values traced against the production code, including:
  - the governance read and write bodies (ban days 7/30/90 only, a 14-day ban throws, a `likes` sort throws)
  - the orient session GET and form posts, plus the `.currentC6` gate
  - the play multipart and JSON bodies
  - the manifest REVISION checks, the 520 → `.pending` receipt and the 409 help refusal

No test or production edits. Money switches, merchant gating, virtual goods (off) and production refusal of unreviewed routes are unchanged. Needs the next Mac `swift test` run to confirm the new files.

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| — | no failures in the newest run (19297/0); 2 Core changes, 1 extended test file and 3 new K60 test files reviewed, no problems found | — | — |

Gates: design consistency pass, a11y lint pass, contract ratchet 46 failing, baseline 46, new 0.

## Run 11 (11-29)

No failing tests to work on. `docs/release/core-test-failures-1129.md` is still the 04:03 UTC list, which runs 1–3 closed, and the newest Mac result is still the 12:40 UTC note (19297 passed, 0 failed on `e1e314682`).

I merged `origin/ui/combined-r7` (`0d9b46e99`) cleanly and pushed. Since run 10 it changes Core in three places, each checked by hand:
- **`AppUniversalLinkRouter.fallback(_:)` (mp-nav r3 25, MP `handlePageNotFound`):** the retired `pages/topic/catalog/detail?id=N` opens topic N, and any other unroutable link on a verified https host opens home. Foreign hosts, `http`, the WeChat SDK `/app/wx…` callback and an empty origin set stay nil. `testUnroutableLinksFollowTheMiniProgramPageNotFoundFallback` traces correctly. `route` still returns nil for all three retired forms, because `pages/topic/catalog/detail` has no `reviewedPages` rule. `/app/activity/012` is refused by both `content` (`String(12) != "012"`) and `CheinDeepLink`, which has no `activity` host.
- **`MiniProgramPage.topicCatalogDetail`:** a generated table entry (`build_page_route_table.py --check` passes, 269 pages). It isn't a merchant page, it maps to `.unsupported` through `default`, and no switch over `MiniProgramPage` is exhaustive without `default`.
- **`BackendErrorCatalog` `OUTCOME_UNKNOWN` / `REQUEST_OUTCOME_UNKNOWN` English copy:** the Python catalog source was changed to match, and no test pins the old sentence.

It also adds 4 new Core test files that no Mac run has covered yet: K60 ClubOpsConsole (28 tests), JourneyNarrative, PlayPreference and SeatInvitation, 1054 lines in all. I read them against Core without a compiler and found no problems:
- **Compile:** labels, `try`/`await`, optionality and access all match (internal members are reached through `@testable`). The recorders conform to `HTTPTransport`, which needs only `send(_:)`, and they're private nested types. None of the 03:10, 12:40 or 15:00 UTC traps is present, and no raw-string fixture contains `"#`.
- **Runtime:** I traced the expected values against the production code and found them right. That covers:
  - the club ops access-then-operation reads, which fill in `pageNum`/`pageSize` 50 and `channel: IN_APP`, and strip `phone`/`phoneText`
  - the series, cancel, attendance and notify writes, plus their receipt checks and the negative commands that should throw
  - the narrative query keys and scope bodies
  - the preference submit and tag confirm/correct bodies
  - the seat request ids and phone normalisation (`<TEST_PHONE>`)
  - the report's elapsed time of 5400 s and its rank of 3
  - the seats gate returning `.ready`

No test or production edits. Money switches, merchant gating, virtual goods (off) and production refusal of unreviewed routes are unchanged. Needs the next Mac `swift test` run to confirm the new files.

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| — | no failures in the newest run (19297/0); 3 Core changes, 1 extended test file and 4 new K60 test files reviewed, no problems found | — | — |

Gates: design consistency pass, a11y lint pass, contract ratchet 46 failing, baseline 46, new 0.

## Run 12 (11-29)

No failing tests to work on. `docs/release/core-test-failures-1129.md` is still the 04:03 UTC list, which runs 1–3 closed, and the newest Mac result is still the 12:40 UTC note (19297 passed, 0 failed on `e1e314682`).

I merged `origin/ui/combined-r7` cleanly and pushed. Since run 11 it changes Core in two places, each checked by hand:
- **`PushTapRouter.pageNotFoundIntent(page:)` (mp-nav r3 26, MP `onPageNotFound`):** a push page that no rule routes opens topic N for the retired `pages/topic/catalog/detail?id=N`, and home for anything else. It goes through `AppUniversalLinkRouter.retiredCatalogTopicID`, which is internal and in the same module, so the call is allowed. An empty page, `//host`, a scheme (`https:`, `weixin:`) or a backslash routes nothing. `testPushPageNotFoundFollowsTheMiniProgramFallback` traces correctly.
- **`BackendErrorCatalog` `520` / `参数错误` English copy:** the Python catalog test was updated to match, and no Swift test pins the old sentences.

It also adds 7 new Core test files that no Mac run has covered yet: K60 ClubBadge, ClubEventOps, ClubMembership, ClubOperations, PlayAdvancedTheme, PlayGrowthCast and PlayRuntimeCheck. I read them against Core without a compiler:
- **Compile:** every call matches its Core declaration in labels, `try`/`await`, optionality and access. None of the 03:10, 12:40 or 15:00 UTC traps is present. The helper types are private or nested, so no names clash.
- **Runtime:** I traced the expected values against the production code and found them right. That covers:
  - the waitlist offer deadline in Asia/Shanghai
  - the series occurrence epochs 1796556600000 / 1797161400000
  - the check receipt `过线 1 点`
  - the role assign/revoke receipt versions
  - the club create/update body key sets (10 / 15)

No test or production edits. Money switches, merchant gating, virtual goods (off) and production refusal of unreviewed routes are unchanged. Needs the next Mac `swift test` run to confirm the new files.

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| — | no failures in the newest run (19297/0); 2 Core changes, 1 extended test file and 7 new K60 test files reviewed, no problems found | — | — |

Gates: design consistency pass, a11y lint pass, contract ratchet 46 failing, baseline 46, new 0.

## Run 13 (11-29)

`docs/release/core-test-failures-1129.md` is still the 04:03 UTC list, which runs 1–3 closed, and the newest Mac result is still the 12:40 UTC note (19297 passed, 0 failed on `e1e314682`).

I merged `origin/ui/combined-r7` (`15b76d486`) cleanly and pushed. Since run 12 it changes Core in one place:
- **Event Live Activity ticket link (mp-nav r3 29):** `QuestWidgetLinks.liveActivity(_:ticketID:)` / `eventTicket(_:)`, plus `ticketID` on `QuestLiveActivityAttributes` and `QuestLiveActivityDescriptor`, and the per-ticket key `event.<id>`. The new parameters all default, so existing callers still compile. `.end(.event, key: nil, …)` matches `case end(_, key: String?, …)`. No Core test pins `eventKey`; the App test was updated in the same change.

It also adds 7 new Core test files that no Mac run has covered yet: K60 CommunityAction, CommunityFeed, CommunityGovernance, CommunityReport, PlayProof, PlayRuntimeExtras and TopicDetailRead. I read them against Core without a compiler, checking labels, `try`/`await`, access, test-transport conformance, the 03:10, 12:40 and 15:00 UTC traps, and name clashes, and traced each expected value. Six pass. One assertion would fail:

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| K60TopicDetailReadContractTests.testInfoToUserIsMultipartPostWithIDOnlyAndDecodesTopicPageFields | `TopicDetail` dropped only empty category names, so `{"categoryName":" "}` became a blank category chip on the topic page (`["城市解谜", " "]`). `TopicSummary` (list rows, same file, line 88) already drops whitespace-only names | (a) `TopicDetail` uses the same trimmed-empty rule; the name itself isn't rewritten. No other test reads `TopicDetail.categoryNames` with blank input | `Core/TopicContracts.swift` |

Money switches, merchant gating, virtual goods (off) and production refusal of unreviewed routes are unchanged. Needs the next Mac `swift test` run to confirm.

Gates: design consistency pass, a11y lint pass, contract ratchet 46 failing, baseline 46, new 0.

## Run 14 (11-29)

No failing tests to work on. `docs/release/core-test-failures-1129.md` is still the 04:03 UTC list, which runs 1–3 closed, and the newest Mac result is still the 12:40 UTC note (19297 passed, 0 failed on `e1e314682`). `ui/combined-r7` now carries the run-13 `TopicDetail` fix (merged at `248e649f3`).

I merged `origin/ui/combined-r7` (`a0ed12c5c`) cleanly. Since run 13 it changes Core in one place:
- **`ClubHostNodeAnswer.hints` / `feedbackText` (K60-B, MP answer sheet):** additive optionals with defaulted init parameters, so existing callers and the synthesized `Decodable` still work when the keys are absent.

It also adds or extends 4 Core test files that no Mac run has covered yet: K60 ChannelBoard (12 tests), ChannelPlatformAdmission (4), TopicAuthorOps (10) and PlayGrowthCast (+2 cast-voice tests, `.castVoice` added to the fixture's enabled set). I read them against Core without a compiler:
- **Compile:** every call matches its Core declaration in labels, `try`/`await`, optionality and access (`ClubGovernanceService.dispatch` and `PublisherCancelRoute`/`PublisherCancelFields` are internal, reached through `@testable`; `NativeChannelProgressFixtures` is a same-module test helper). The recorders conform to `HTTPTransport` / `ClubGovernanceOfflineTransport` / the `@MainActor` `ProjectEditDataStorage`. None of the 03:10, 12:40 or 15:00 UTC traps is present; a scan of the four files finds no raw string containing `"#`.
- **Runtime:** I traced the expected values against the production code and found them right. That covers:
  - the channel board GETs: sorted query keys (`cursor`, `filter[completed]`, `filter[team_id]`, `limit`, `period`), filters only on `/detail`, `/me/best` with `period` only, the `has_more == (next_cursor != nil)` page check, the `NO_COMPLETED_EFFORT` row, and a bad board key refused before sending. `filter_schema_json` keeps its inner `team_id` key under `convertFromSnakeCase`; the green `NativeChannelProgressTests` teamID query already proves that on macOS
  - the overview channel-id check and the hidden board list → `.malformed`
  - the CHANNEL privacy read validation and the POST body `{request_id, aggregate_scope, expected_revision}` that the transport policy accepts
  - the admission receipt GET, the request-id echo, `UNKNOWN` without operation/result, and a `/` id never sent
  - the chapter recruit/finish multipart bodies (empty `scope`, `enabled` 0/1 only), the my-project toggle/delete forms and the trimmed server refusal, the topic report `{id, reason}`, the host-node-answer JSON, the edit-detail form, and the publish-check/status GETs (`topicId=4012&scope=MERCHANT`, personal scope empty) with headline `.live`
  - the topic cancel field shape (no request sent, no money switch touched) and the cast voice GET with plain-http URLs dropped

No test or production edits. Money switches, merchant gating, virtual goods (off) and production refusal of unreviewed routes are unchanged. Needs the next Mac `swift test` run to confirm the new files.

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| — | no failures in the newest run (19297/0); 1 Core change and 4 new/extended K60 test files reviewed, no problems found | — | — |

Gates: design consistency pass, a11y lint pass, contract ratchet 46 failing, baseline 46, new 0.

## Run 15 (11-29)

No failing tests to work on. `docs/release/core-test-failures-1129.md` is still the 04:03 UTC list, which runs 1–3 closed. The newest Mac result is still the 12:40 UTC note: 19297 passed, 0 failed on `e1e314682`.

I merged `origin/ui/combined-r7` (`1748c70aa`) cleanly. Since run 14 it changes Core in one place:
- **`FreeExploreLaunchOrder.Bundle.fulfilledMerchants` (MP 已使用的商家 → 商家评价):** a new field read with `decodeIfPresent ?? []` in the existing custom `init(from:)`. A missing key stays empty. The type has no memberwise init, so no caller has to change.

It also adds 6 Core test files that no Mac run has covered yet: K60 CouponUsability (2 tests), Verify (3), StripePay (3), FreeExploreBundle, TopicWrite and ExternalGamePlay. I read them against Core without a compiler:
- **Compile:** every call matches its Core declaration in labels, `try`/`await`, optionality, actor isolation and access. That includes:
  - the throwing `APIConfiguration`, `OperationEndpointApproval`, `PlayExperienceSession`, `StripeIntentRequest` and `ProjectEditSession` inits
  - the `@MainActor` `VerificationCodeHTTPService` and `PlayerGapService` called from `@MainActor` test classes
  - `validatedCode` (internal), reached through `@testable`
  - the `#if DEBUG` ProjectEdit fixtures, which exist because `swift test` builds debug

  None of the 03:10, 12:40 or 15:00 UTC traps is present, and none of the raw strings contains `"#`.
- **Runtime:** I traced the expected values against the production code and found them right. That covers:
  - **Coupon usability:** a bodyless POST with no Content-Type. Rows are trimmed, the `historyId: 0` row is dropped, face values read `10` and `5.5`, `couponDeductYuan` is 0, and the `401001` business code is thrown.
  - **Verify:** the multipart `registrationId` and `poiId` fields. The ticket and city codes validate at `requestedAt == serverIssuedAt`, and a city code shown to another account is refused. The seat-receipt form is `activityId=5&registrationId=88&seatNo=2`, and only a replayed receipt for the same registration counts as recovered.
  - **Stripe:** with the switch closed, `makeRequest` throws (`notConfigured`) before building a request. The switch opens only through `testDerivation` and is restored in `defer`. The form fields are sorted and percent-encoded, and no `tokenId` is sent. `2450` cents shows as 24.5 USD, a CNY intent is refused, and a checkout URL off `checkout.stripe.com` is refused.
  - **Free-explore bundle:** paths, bodies, receipt matching and the empty `fulfilledMerchants`. With the gate closed, reserve sends nothing, and refund apply sends nothing because `allowsRefundApply` is hard-coded false.
  - **Topic write:** the create, v2 create, update and edit-request submit/read routes, and the committed receipt.
  - **External game:** the catalog and package GETs, `../etc` and foreign URLs never sent, and the signed result POST.

No test or production edits. Money switches, merchant gating, virtual goods (off) and production refusal of unreviewed routes are unchanged. Needs the next Mac `swift test` run to confirm the new files.

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| — | no failures in the newest run (19297/0); 1 Core change and 6 new K60 test files reviewed, no problems found | — | — |

Gates: design consistency pass, a11y lint pass, contract ratchet 46 failing, baseline 46, new 0.

## Run 16 (11-29)

`docs/release/core-test-failures-1129.md` has no new failure list: it is still the 04:03 UTC list, which runs 1–3 closed. The newest Mac result is still the 12:40 UTC note: 19297 passed, 0 failed on `e1e314682`.

I merged `origin/ui/combined-r7` (`02224f2da`) cleanly. It changes no Core production code since run 15. It adds 7 Core test files and extends 3 more, and no Mac run has covered any of them yet:
- New: K60 ChannelManagement, ChannelMemberState, CityAcquisitionQuote, CityOriginalReceipt, FundPreflight, SupportTicket, TopicAttributeAuthor.
- Extended: K60 Play (check bargain/momentum/rest catalog pin), TopicWrite (v2 update) and Workshop (legacy purchased v1 pin).

I read them against Core without a compiler.
- **Compile:** labels, `try`/`await` (including the throwing `APIConfiguration`, `OperationEndpointApproval`, `PlayExperienceSession`, `NativeChannelManagement*` and `CityAcquisitionApproval` inits), `@MainActor` isolation, access level and protocol conformance all check out. None of the 03:10, 12:40 or 15:00 UTC traps is present, and no helper name collides.
- **Runtime:** every expected path, query, body, version step, receipt and route mark traces right, except for one test, which would have failed:

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| K60FundPreflightContractTests.testPreflightIsPostJSONWithAmountAndBankFieldsAndDecodesTheChallenge | The test expected the server's raw masks `****1234` / `***5678`. The app deliberately re-masks them through `BankWithdrawalDraft.mask` (`Core/BankWithdrawalContracts.swift:30-33, 107-108`), so a player sees only the last 4 digits in the app's own `•••• 1234` form, the same form `WalletCommerceTests:192` already pins | (b) test updated to `•••• 1234` / `•••• 5678`. It still asserts that only the last 4 digits show (`10ed6e0d0`) | `Tests/CoreTests/K60FundPreflightContractTests.swift` |

Money switches, merchant gating, virtual goods (off) and production refusal of unreviewed routes are unchanged. Needs the next Mac `swift test` run to confirm the new files.
Gates: design consistency pass, a11y lint pass, contract ratchet 46 failing, baseline 46, new 0.

## Run 17 (11-30)

`docs/release/core-test-failures-1129.md` is still the 04:03 UTC list, which runs 1–3 closed. No newer Mac failure list exists: the brief's newest result is still 19297 passed, 0 failed on `e1e314682` (12:40 UTC).

I merged `origin/ui/combined-r7` (`c1a3890ab`) cleanly. It changes no Core production code since run 16. It adds 4 Core test files and extends 2 more, and no Mac run has covered any of them yet:
- New: K60 ChannelGovernanceReceipt, CircleThemeOfferCard, PlayDepth, RoamNodeWalking.
- Extended: K60 CityAcquisitionQuote (titles, QUOTE/CONFIRM command, `allowsWrite` approval) and CityGameLoop (action receipt GET).

I read each test against the Core code it drives, without a compiler.
- **Compile:** labels, `try`/`await`, `@MainActor` isolation, access level (internal `submit`/`original`/`payloadHash` through `@testable`), throwing inits and protocol conformance all check out. None of the 03:10, 12:40 or 15:00 UTC traps is present.
- **Runtime:** every expected path, query, body key set, receipt state and error traces right. The cases I checked closely:
  - Moderation receipt: only `NOT_FOUND` + `retry_with_original_request: true` re-sends the journaled bytes. `PENDING` and a false flag stay `unknown` and send no second POST.
  - Report receipt: a different `body_digest` stays `unknown`.
  - Circle card: `recordedMerchantCount: 2` leaves only the `NEXT_PICK` stage.
  - City acquisition: a read-only approval refuses the CONFIRM in the transport before any send. In the titles ledger, `pointsBefore - pointsAfter` must equal `pointCost`.
  - Node detail: `RoamNodeDetail` turns the half-width `?` into `？`, as the test expects. A 410 maps to `nodeUnavailable` and `节点不存在` to `nodeNotFound`.
  - Walking target: only WGS84 is accepted, the revision must name the node, `monotonicDeadline` is 4000 + 120, and a merchant reference sends nothing.
  - Video-bounty accrual: it is in `moneyOrCashSensitiveMarkers`, so it is never auto-replayed.

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| — | No failures in the newest run (19297/0). No Core production change. 4 new and 2 extended K60 test files reviewed, no problems found | — | — |

No test or production edits. Money switches, merchant gating, virtual goods (off) and production refusal of unreviewed routes are unchanged. Needs the next Mac `swift test` run to confirm the new files.
Gates: design consistency pass, a11y lint pass, contract ratchet 46 failing, baseline 46, new 0.

## Run 18 (11-30)

`docs/release/core-test-failures-1129.md` is still the 04:03 UTC list, which runs 1–3 closed. No newer Mac failure list exists, and the brief's newest result is still 19297 passed, 0 failed on `e1e314682`.

I merged `origin/ui/combined-r7` (`a55a84742`) cleanly. It changes no Core production code since run 17; the rest of the merge is App/Resources UI work. It adds 8 new Core test files from K60-B slice 23 (`2c0096870`), and no Mac run has covered any of them yet: K60 ActivityCreateRequest (7 tests), Cart (6), ClubSettlementReceiver (8), ClubWelcomeNote (3), CoopDeposit (5), CouponPass (7), ShopNPCChat (4) and UploadReceipt (2).

I read each test against the Core code it drives, without a compiler.
- **Compile:** labels, `try`/`await`, `@MainActor` isolation, internal members reached through `@testable` (`WalletCheckoutSnapshot` memberwise init, `CouponCodeReceipt.token`/`imageURL`), protocol conformance (`HTTPTransport`, `OperationPendingJournal`, `ProjectEditDataStorage`, `ClubWelcomeNoteDispatching`, `ClubOperationsAccess`) and throwing inits all check out. None of the 03:10, 12:40 or 15:00 UTC traps is present: no raw string has a `"#` inside it, and every test and recorder class name is unique.
- **Runtime:** every expected path, method, header, body key set, receipt field and error traces right. The cases I checked closely:
  - Cart: the multipart field names are what `WalletCommerceCommand.fields()` sends. The redemption snapshot passes `review` (address 8, 500 ≥ 300 points). A `"9031"` string receipt decodes to 9031. With no approval, nothing is sent and the call throws `notConfigured`.
  - Coop deposit: `/app` from an invite is a form POST and from a coop is a JSON `{"id"}` POST. Both send nothing while `allowsMoneyWrite` is false.
  - Coupon pass: the issue and status reads are multipart with `couponHistoryId` only. A missing `expiresIn` shows `—`. Code 500 with `无权查看该券` maps to `notMine`. The disabled service sends nothing.
  - Shop NPC: the JSON body keys are exactly `requestId`/`nodeId`/`message`. The voice multipart has `file`/`nodeId`/`requestId`. Voice under text-only grants is `disabled` before any send.
  - Welcome note: the receipt read is a JSON POST with `clubId`/`requestId`/`sourceSHA256`. The data key sets for APPLIED and REJECTED match the strict decoder. The history entry stays `UNKNOWN` and the journal settles. Without read approval, nothing is sent.
  - Settlement receiver: bind and unbind go only through the test's own `payoutEnabled` closure. `/api/club/settlement/withdraw` has no route, stays `.payout`, stays forced off as `bank-withdrawal`, and is refused on China production.
  - Activity create: the request order is home, home, submit, as `PublishingModesTests` pins. Receipt `matches` holds with `processing` (v1 postprocess, same id and digest). A terminal read clears the journal lock. Resume needs a committed receipt with `canResume`. The quota read is a bodyless POST.
  - Upload receipt: `recoverImageUpload` always throws `notConfigured` and sends nothing.

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| — | No failures in the newest run (19297/0). No Core production change. 8 new K60-B slice-23 test files reviewed, no problems found | — | — |

No test or production edits. Money switches, merchant gating, virtual goods (off) and production refusal of unreviewed routes are unchanged. Needs the next Mac `swift test` run to confirm the new files.
Gates: design consistency pass, a11y lint pass, contract ratchet 46 failing, baseline 46, new 0.

## Run 19 (11-30)

`docs/release/core-test-failures-1129.md` is still the 04:03 UTC list, which runs 1–3 closed. No newer Mac failure list exists, and the brief's newest result is still 19297 passed, 0 failed on `e1e314682`.

I merged `origin/ui/combined-r7` (`fbdc2f827`) cleanly. It changes no Core production code since run 18. It adds 2 new Core test files and extends 1, all from K60-B slice 24. No Mac run has covered them yet: K60 CoopContactTerms (8 tests), ExternalGameOrder (4), and CommunityTrust (+3 merchant-safety tests).

I read each test against the Core code it drives, without a compiler.
- **Compile:** labels, `try`/`await` and isolation check out. `purchaseGame` is non-throwing, so `try await` only warns. `ExternalGameReviewClient` is a non-isolated struct, so the non-`@MainActor` test class can build it synchronously. `dailyCapacity.map(Wire.int)` is valid. `ReleaseMoneyWriteSwitch.testDerivation` takes `{ $0 == .payment }`. None of the 03:10, 12:40 or 15:00 UTC traps is present: no raw strings, and no duplicate test class names.
- **Runtime:** the cases I checked closely:
  - Merchant safety: GET `/api/community-trust/safety/merchants/{id}` has no query and no body. `"9"` reads as count 9 through `positiveID`. A missing `windowDays` drops the 「近 N 天」 scope. INSUFFICIENT, an unknown level, id 0 (nothing sent) and code 500 all give nil.
  - Coop contact: a JSON POST whose body is `{"id"}` only. A 403 with a server message is `.refused` and `offersRetry` is true. With no token, the reply is `.unauthorized` and nothing is sent.
  - Display terms and settlement note: these builders set `parts.path = "/" + path`. A GET carries only its query and no body. `dailyCapacity: nil` encodes as JSON `null`.
  - External game order: with the payment switch off (`testDerivation = nil`), `blocks("/api/external-game/orders")` is true and `purchaseGame` returns nil before any send. Missing split fields default to 0/7000/TEST_WALLET/PENDING. A code 400 reply gives nil after one send. `orders/{}` classifies as no money kind and `confirm-test` as `.payment`. Only one path is ever sent.

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| — | No failures in the newest run (19297/0). No Core production change. 2 new and 1 extended K60-B slice-24 test files reviewed, no problems found | — | — |

No test or production edits. Money switches, merchant gating, virtual goods (off) and production refusal of unreviewed routes are unchanged. Needs the next Mac `swift test` run to confirm the new files.
Gates: design consistency pass, a11y lint pass, contract ratchet 46 failing, baseline 46, new 0.

## Run 20 (11-30)

`docs/release/core-test-failures-1129.md` is still the 04:03 UTC list, which runs 1–3 closed. No newer Mac failure list exists, and the brief's newest result is still 19297 passed, 0 failed on `e1e314682`.

I merged `origin/ui/combined-r7` (`9c68ef743`) cleanly. It changes 4 Core production files, edits 3 Core test files to match, and adds 3 new Core test files from K60-B slice 25. No Mac run has covered any of this yet.

Core changes, each checked against every Core test that touches it:
- **Coupon-wallet card:** `IMSystemCardTarget.Open.blockedCouponWallet` is renamed `couponWallet`, and `IMCardDestination` gains `.couponWallet`. No reference to the old name is left in Core, App or Tests. Every exhaustive switch over `IMCardDestination` handles the new case (`MessagingHistoryView`). `CloudL5IMSquareTests` and `IMExpandedTests` are updated with the change. A non-system sender (7) still gets `.unsupported`, because `destination(system: false)` never reads `openURL`.
- **Member-gap join:** `MemberRound2Service.joinClub` now sends JSON `{id, joinMessage}`, matching the MP `doJoin` body. `joinMessage` defaults to `""`, so existing callers still compile. `MPGapG1Round2Tests` pins only the path. No test pinned the old form `clubId` body.
- **Draft names:** `OwnerDraftSummary.displayName` is set in the only init, from `payloadJson`. `name(in:)` is internal, so the test reaches it through `@testable`. The test uses `##"…"##` raw strings, which avoids the 03:10 UTC raw-string trap.

New test files, read against the Core code they drive, without a compiler:
- **ClubJoinCoop (11 tests):** `ClubActionService.perform` builds `.join` as `{"id"}` and `.apply` as `{"id","joinMessage"}`. It sends no admission headers when there is no `original`, and it throws before sending for club id 0. `CoopFlowRead.merchants` sends `{}` or `{"name"}` as a JSON POST and expects an array. `ClubGapSurface.merchantInvite` sends the six pinned keys and is `.withheld` without `allowsMerchantWrite`. `ClubCoopPoolApplyClient` trims the message, and a code 409 throws `MPGapServerRefusal(409, msg)`.
- **ActivityEditPublish (5 tests):** this mirrors the `ActivityEditingTests` harness. All 12 `ActivityEditingField` keys are in the fixture, so the body is exactly those keys plus `id`, with no `scope` for role `club`. The info read is multipart. A code 409 is `.rejected(msg)`. Without grants, `load` throws `unavailable` before any send. `ActivityPublishDraft.wire()` normalises `HH:mm` to `HH:mm:00`. The ticket keys are exactly `name/price/totalStock/startTime/endTime`. With no template or no tickets, it throws.
- **CreatorApplyReportAudit (9 tests):** the center reads go in order prepare, confirm, refresh, which matches the 3 queued replies. `data: 0` gives `.notSaved`. Code 400 gives `.rejected`. A dormant grant gives `.notSent` with nothing sent. `SquareReportService.receipt` is a bare GET with no body. Reads off gives `.disabled`, id 0 gives `.invalid`, and a missing `stage` gives `.malformed`. The audit and external-game path helpers match.

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| — | No failures in the newest run (19297/0). 4 Core production changes and their 3 test edits checked for compile and runtime fallout. 3 new K60-B slice-25 test files reviewed, no problems found | — | — |

No test or production edits. Money switches, merchant gating (the coop invite stays behind `allowsMerchantWrite`), virtual goods (off) and production refusal of unreviewed routes are unchanged. Needs the next Mac `swift test` run to confirm.
Gates: design consistency pass, a11y lint pass, contract ratchet 46 failing, baseline 46, new 0.

## Run 21 (11-30)

`docs/release/core-test-failures-1129.md` is still the 04:03 UTC list, which runs 1–3 closed. No newer Mac failure list exists, and the brief's newest result is still 19297 passed, 0 failed on `e1e314682`.

I merged `origin/ui/combined-r7` (`f7a25b543`) as a fast-forward. It changes 2 Core production files, extends 1 Core test file and adds 2 new K60-B slice-26 Core test files. No Mac run has covered any of this yet.

- **`OrderLifecycleDetail.teamStarted(nowMilliseconds:)`** (MP `teamOpen && !(startMs > now)`): `MoneyParityTime.timestamp` reads `2099-10-02 10:00:00` as China time. With no start it returns true, and when the team is closed (status 3) it returns false. The new `OrderLifecycleTests` case passes as written.
- **`PaymentChannelNote`:** only the English WeChat sentence changed, and no test pins it. The English text no longer says "not an in-app purchase or a store-policy approval", though the Chinese text still does. This is a copy decision for the en-layout lane, not a test failure. I'm flagging it for review.
- **K60CoopMerchantWriteContractTests (25 tests):** I traced each test against `CooperationFlowService` and `CooperationFlowContracts`, and all 25 should pass.
  - Bodies are JSON POSTs with sorted keys.
  - A non-positive id, empty or duplicate templates, a rating out of range or a blank reason throws before anything is sent.
  - A code 409 reply is `.server(409, msg)`.
  - The shipped writer (`dormantWritesEnabled: false`) returns `.disabled` and sends nothing.
- **K60MerchantLedgerExportContractTests (13 tests):** the direct ledger, reference-settlement list and exports, and bundle no-show all match Core. One test failed at runtime, listed below.

| test | cause | (a) bug fixed / (b) test updated | file |
|---|---|---|---|
| `K60MerchantLedgerExportContractTests.testBundleReservationsIsGetWithMillisecondWindowAndDecodesRows` | The BOOKED fixture starts `2026-11-30 10:30`, a year after the test's `now` (`1_764_500_000`, 2025-11-30 18:53 China time). So `canMarkNoShow(now:)` was correctly false, and the `XCTAssertTrue` would fail. The production rule (BOOKED and already started) is right. | (b) test updated: the fixture now starts `2025-11-30 10:30`, with a comment (`c3de3c3e8`) | `Tests/CoreTests/K60MerchantLedgerExportContractTests.swift` |

No production edits. Money switches, merchant gating (coop writes stay behind `dormantWritesEnabled`), virtual goods (off) and production refusal of unreviewed routes are unchanged. Needs the next Mac `swift test` run to confirm.
