# Round 4 appunit 04: 17 failures, R17 or OLD

Run 51134464431 (old branch `ui/batch-r17-1222` @ `783728bf5`, Intel runners), log `/tmp/claude-501/au04.log`. None of these test files
changed in r17, and the launch line has the same versions.

Method: for each class, the production code it exercises, compared between merge base `595e0c579`, `ui/batch-r17-1222` and
`ui/batch-r17-launch-1222`. r17 changed 145 App / Core / CheinUI files; for each class I checked whether any r17 line is on the
tested code path, not only whether the file appears. The files that do appear are large shared ones (`AppCompositionRoot`,
`AppSession`, `ReviewedPlayerWriteLeases`), and r17's lines in them are:
- `AppCompositionRoot`: the L16 `CityRetentionRoute` branch (city festival / streak / daily question / funnel only).
- `AppSession`: `coordinator.nodesOfflineCache = PlayNodesFileCache.shared` (play runs only).
- `ReviewedPlayerWriteLeases`: added L15 team-social and L13 reactive / companion line routes. Nothing removed; no code checks
  these lists for overlap or exact size, so an added route cannot switch other reads off.
- `CheinDataL04PassportLive`: `session` from `private` to `private(set)`.

| Class (failures) | What fails | Production code under test | r17 lines on that path | Verdict |
|---|---|---|---|---|
| DesignSystemTokenMappingTests (2) | token colour values (merchant light / player dark, disabled surfaces) differ from the expected numbers | `CYDS` / design tokens | none: r17 changed `CYThemeLook` (look palettes), not the domain tokens | **OLD** |
| NativeFriendDirectoryNavigationHostingTests (3) | `InvalidTransition` from the hosted navigation, then "metadata" asserts | friend directory host and its navigation | none (only the shared-file lines above) | **OLD**; same `InvalidTransition` as two other OLD classes |
| ProfileFavoritesReadTests (6) | reader `notConfigured`; rows empty; 401 handling | profile favourites reader and its composition grant | none: no favourites route or reader code changed | **OLD** |
| ProfileSavedMediaLifetimeTests (2) | `NativeSessionAvatar` nil | native root avatar lease | none | **OLD** |
| RoamAnniversaryHostRestorationTests (2) | `InvalidTransition` | roam passport anniversary host | none (the passport adapter's only r17 line is the `private(set)` above, not used by this host) | **OLD** |
| RoamEnrolledTopicsLifetimeTests (1) | `InvalidTransition` | roam enrolled topics host | none | **OLD** |
| RoamOfficialTasksLifetimeTests (1) | "original accepted detail must not lose its snapshot" after a push and back (10 s) | roam official tasks host | none | **OLD** |

Nothing to fix on `ui/batch-r17-launch-1222`; no test was edited.

Not proven, only likely: four classes fail with the same UIKit `InvalidTransition` and the favourites / avatar ones with
`notConfigured`. That pattern fits the runner (first all-Intel run, x86 simulator) or launch-line state, not r17. A run of the
same shard on the launch line itself (b19) would settle it; its runs so far stopped at core-linux, so they give no appunit answer.

## Round 4 appunit 01 (1431 passed, 1 failed, then hung), 02 (14 of 2060) and 03 (22 of 2101)

Logs `/tmp/claude-501/au02.log`, `/tmp/claude-501/au03.log`; shard 01 in `/tmp/claude-501/au01art/logs`. Same two patterns as shard 04; none of these test files changed in r17.

| Pattern | Classes | Verdict |
|---|---|---|
| A. favourites reader `notConfigured` | ProfileSettingsFavorites 10, ProfileFavoriteTopicRead 1 (02); ProfileFavoriteDetail 16 (03); ProfileFavoritesRead 6 (04) | **OLD, cause confirmed** (below) |
| B. screen did not settle / `InvalidTransition` | RoamHomeResumeEntryRecovery 1, RoamPlaceDetailReadLifetime 2 (02); PlayBranchHistoryFixtureHandshake 2, RoamAnniversaryHistoryRecovery 2 (03) | **OLD**, not proven; same as the four shard 04 classes, most likely the Intel x86 simulator |
| A (shard 01) | ProfileFavoriteRemovalCompositionTests 1 (`testSettingsReturnCanRecoverAppliedRemovalMissingFromFreshCollection`) | **OLD**, favourites group, same cause as A |
| Runner hang (shard 01) | At 21:12:19 the simulator's display and input services died (`MTLCommandBufferErrorDomain`, `IOHIDEventSystemServer died`) during `RoamNearbyOwnedStateRecoveryTests.testActualNearbyMapStillLoadsWhilePrivateSourceFails`; the job sat until the 3 h limit and the tests after it never ran | **runner**, not a test result. b23's workflow (Intel input, 175 min limits, `-test-timeouts-enabled YES`) turns such a hang into one failed test; the end run uses it as is |
| Release audit | ReleasePlayerServiceAuditTests 2: `signupDocument` non-nil | **OLD**: launch line `2fdb7f3a1` (QA-059). Tests build with Base.xcconfig; Release.xcconfig leaves `QUESTIFY_SIGNUP_NOTICE_URL` empty, so the store build has nil. The launch-line owner decides; the test is not touched |

**A, the mechanism.** Since launch line `6e3389c38` (QA-119, 12-20) the saved-post list reads
`GET api/v1/community/me/bookmarks` (`Core/AccountCollectionService.swift`), not `api/creativesquare/list`. The
favourites approval (`ProfileFavoritesReadRoute.paths`) still lists only `api/topic/like_list` and
`api/creativesquare/list`. A query-bearing `api/v1/community/*` request passes the composition root's early query
gate only through `admitsPlayerWriteQuery` (`App/AppCompositionRoot.swift`), which requires
`deployment.playerWritesEnabled`. Production builds the deployment with `productionGatesEnabled` and
`playerWritesEnabled` (as `AcceptanceR2GateTests` does); `ProfileFavoritesHarness` builds it with neither, so the
transport refuses the bookmarks read and the reader reports `notConfigured`. Not r17 code.

**A, the harness fix is not made yet.** Turning on `playerWritesEnabled` in the harness is what production has,
but it opens every player write route too. `testTransportDefaultNilAndWrongRequestsDispatchNothing` passes today
and asserts that `api/topic/like` is refused through this harness; with player writes on it may be admitted.
Without a local AppUnit run that cannot be checked, so the change waits for a decision: (1) set
`playerWritesEnabled: true` in the harness and let the next CI run show whether that test still holds, or (2) the
launch-line session adds a community-read approval for the bookmarks route to the favourites grant. No assertion
was changed.

**A, follow-up.** Harness fix made in `268d2e1ef` (owner 12-22, option 1 per test): `ProfileFavoritesHarness(playerWrites: Bool = true)`;
tests that assert a refused or unsent request and need no loaded bookmark pass false. Two tests need both and stay on the default
pending the owner (see that commit).
