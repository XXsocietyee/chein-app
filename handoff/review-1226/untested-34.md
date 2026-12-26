# Build 34: new code no test covers (review 1226)

Material: `git diff origin/ui/batch-1222-b32...origin/ui/batch-1222-b34-app` (a28438c00, 1347 commits, 790 source files outside dice) and PR heads 1592 (8bcc3aebd), 1593 (04bbab401), 1596 (c3581095f = 1592 + compile fix), 1601 (3f507c82d). Read with git only. Dice files ignored. "String check" = a Tests/ContractChecks script that only searches the source text; it is not coverage.

Test running, verified: every changed App, Core and AppUnitTests file is in its Xcode target. CheinUI test targets take their whole folder. CoreTests has no exclusions outside Linux.

## Faults found by reading

### Area 1: orders, payment and refunds

None of the four PRs touches this area.

- **O1. A second cancel cuts off the first** (build 34). LIKELY, P2.
  - Where: `CheinUI/Sources/L13Orders/OrderListView.swift:246-262`, `App/CheinDataL13OrdersLive.swift:137` (`runLifecycle`), `Core/OrderLifecycleCoordinator.swift:237-239` and `:290-295`.
  - Case: the list guards each order id with its own entry in a Set, but every cancel goes through the one shared coordinator. While row A's cancel is out, row B's `coordinator.load` calls `invalidateVisible()` and bumps `generation`. A's `stamp == self.generation` check then fails. A shows 结果未知 (outcome unknown), or a refusal, even when the server cancelled it, and the order can stay locked for this launch.
  - Tap path: Me tab → 我的订单 (My orders) → long-press an unpaid order → 取消订单 (Cancel order) → confirm, then the same on a second unpaid order at once.
  - Smallest repair: allow one write at a time per coordinator. Guard the list with `cancelling.isEmpty`, or give `runLifecycle` a single busy flag.
- **O2. A late refund retry reopens on old facts.** CERTAIN, P3.
  - Where: `CheinUI/Sources/L13Orders/RefundView.swift:517`.
  - Case: the "failed" retry reads `order.canRefund` from the copy taken before the reload. `reloadLive` and `quote.offersRefund` catch it right after.
- **O3. A receipt link can wait for the full network timeout.** LIKELY, P3.
  - Where: `App/OrderCenterEntryView.swift:208`, `OrderTradeNumberLink.resolve`.
  - Case: the 4-second clock only calls `read.cancel()`. If the read ignores cancellation, the link waits out the timeout before 我的订单 opens.
  - Repair: race the read against the clock and return the fallback when the clock fires.

Covered by real tests:
- `L13LiveMap.quote`, `receipt` and `completion` (VerificationPresentationAppTests, PlayerTimeZoneLiveTests).
- Core order lifecycle: lock release, refusal, unsettled answers, cancel after an account change (OrderLifecycleProductionTests).
- L13KeptWalletStore (L13TicketAccessTests).
- L12 `redeemOpen` and `recordStateCode` (L12OwnedPassReadTests).
- `seatProductsOpen` (TopicPurchaseCheckoutTests).

String checks only, not coverage: `releaseRefusedRefund`, `keptOwner`, `promoRefusal`, `catalogFailed`, `characterCardTopic`, PlayLiveShopStop.

### Area 2: joining, leaving and tickets

Release wiring: AppSession passes `registrationApproval = nil`, so the coordinator talks straight to RegistrationService. The journal path in RegistrationProduction is dormant in release.

- **J1. After one successful sign-up, every other event's sign-up is blocked until the app restarts.** P1, LIKELY as a fault: the behaviour is certain, the intent is a product question.
  - Where: `Core/RegistrationCoordinator.swift:191-199` (`holdsFocus`), `:201` (`focus`), `:254-262` (`select`).
  - Case: a `.responseReceived` record holds the focus. Nothing removes it on success: the only `records[..] = nil` lines are 358, 400 and 436, all on refusal or recheck paths. The coordinator is one lazy instance per AppSession (`App/AppSession.swift:1195`) and survives `setAccount`. So `focus(B)` returns early, `select(B)` gives `.blocked(.intentAlreadySubmitted)`, and the flow's `retainedForAnotherActivity` is true. Another event's sheet then says the other sign-up is not finished and shows no confirm button.
  - History: build 32 had one record per account, so it blocked the same way. Build 34 rewrote this per event and kept the success hold on purpose (comment: "as before"). `Tests/CoreTests/RegistrationCoordinatorTests.swift:802-803` asserts the block.
  - Tap path: 发现 (Discover) or 首页 (Home) → an event → event detail (`App/ActivityDetailView.swift:342`, `App/CheinDataL11CheckoutLive.swift:163`, the theme sign-up at `App/CheinDataL17TopicsLive.swift:1265`) → 报名 (Sign up) → success. Then open a second event → 报名.
  - Smallest repair: in `holdsFocus`, let only `.submitting` hold the focus, or drop the record once the response has been shown. Then change the test to expect `.applied` for a second event after a success.
- **J2. A refused create can leave the event locked for the session.** LIKELY, P2.
  - Where: `Core/RegistrationService.swift:144-147` (`ownRegistrationID`).
  - Case: after a refusal the app reads the player's own orders. If any row of the same event has no `requestId` (an old mini-program order, or a cancelled one), the read throws `malformedResponse` on purpose. The sign-up stays unknown, and 核对 (Check, `recheckRefusedCreate`) fails the same way every time.
  - Same tap path as J1, with the 报名 refused.
  - Repair: ignore cancelled or closed rows and rows created before this request, or get the server to promise `requestId` on every row.
- **J3. Closing the sheet during the post-refusal read loses the 核对 button.** LIKELY, P3.
  - Where: `Core/RegistrationCoordinator.swift:385-394`.
  - Case: if the sheet closes during that read (`cancelPendingOperations`) or the account changes, the record becomes `.outcomeUnknown(.cancelledLocally)`. `canRecheckRefusedCreate` (:409) needs the `.business` reason, so 核对 never shows and the event stays locked for the session.
  - Repair: set the business-unknown state before the read, and fence on the request id.
- **J4. A failed read after a waitlist join is shown as a refusal.** LIKELY, P3.
  - Where: `Core/RegistrationUIFlow.swift:605` with `Core/RegistrationWaitlistLeaseService.swift:70`.
  - Case: a refusal from the read that follows a successful join lands in the "server refused, nothing changed" branch, so the player may be told they were refused while they are in the queue. `isServerFault` codes are shown as plain refusals too.
  - Repair: take the refusal branch only for the write's own failure, and send server faults to the unknown path.
- **J5. Joining from an invite says "network" when nothing was sent, and the code is gone.** LIKELY, P3.
  - Where: `App/CheinDataL19PlayInviteLive.swift:24-27` (new).
  - Case: when `circle.open`'s guard fails (a stale coordinator after an account switch), the page shows 网络不稳 (unstable network) and the code has already been cleared, so the invite cannot be tried again.
  - Repair: map stale or idle to signedOut/notOpen, and keep the code when nothing was sent.
- **J6. A dismiss while a pushed page covers the sheet skips cleanup.** LIKELY, P3.
  - Where: `App/RegistrationSheetView.swift:2719` (`keptOpen`).
  - Case: if the sheet is dismissed while one of its pushed pages covers it, `flow.leave()` never runs. Pending reads are not invalidated, and the typed name and phone stay in the flow.

Covered by real tests:
- RegistrationResponseFailure decoding and the QA-533 cases (RegistrationCoordinatorTests).
- `ownRegistrationID` form, match and doubt (RegistrationServiceTests, RegistrationProductionTests).
- Waitlist refusal text (RegistrationWaitlistFlowTests).
- ParticipantMutationCoordinator (ParticipantCoordinatorTests).
- JourneySeatsLivePage (JourneySeatsLiveTests).
- `joinInviteOnce` with a fake (L19PlayEntryTests).

String checks only:
- `test_journey_seats_live.py` (`unclearSeat`, `keepRequests`).
- `test_journey_live_account_1226.py` (`keepClaims`, `accountArrived`).
- `test_u3_allin10/11_signup_1226.py` (`keptOpen`).
- `test_games_live_shop_invite_1226.py` (L19PlayInviteLive).
- `test_u3_allin4_signuplock_1226.py`.

### Area 3: play session and offline writes

Most new App glue here has no test that runs it, only string checks (`test_games_live_*_1226.py`, `test_roam_walk_*_1226.py`): PlayLiveTools/Run, PlayLiveRunPage, PlayLiveTeamTools, PlayLiveStopHelp, PlayLiveExchangeTools, PlayLiveStoryTools, PlayLiveTagTools, PlayLiveScoreTool, PlayLiveShopStop, PlayLiveFinish, and the new logic in `App/CheinDataL03RoamWalkLive.swift`.

- **P1. A double tap on GO can start the walk without its route** (build 34). LIKELY, P3: no money or progress lost.
  - Where: `App/CheinDataL03RoamWalkLive.swift:382-410`, `start(presence:route:)`.
  - Case: `start` has no `guard !starting`, and GO (`RoamWalkLiveView.swift:838`) is disabled only by the snapshot's `busy`. On a second tap the recorder refuses the second `owner.start`, but that second call still sets `starting = false` and `lateRoute = nil` while the first start is still waiting. A route handed over by `follow(route:)` in that window is lost.
  - Tap path: Roam tab → roam-start → official route → GO twice.
  - Repair: `guard !starting else { return }` as the first line.
- **P2. A play read refused with a server or auth error shows "can't be opened" for good.** LIKELY, P3.
  - Where: `App/CheinDataL19GamesLive.swift:116`, `refused(_:message:scope:)` (new).
  - Case: every rejected code except 408/429/502/503/504 becomes a final "unavailable" with no retry. That includes 500, and 401/520, which the coordinator handles separately elsewhere.
  - Repair: return `.failed` for code ≥ 500, and pass 401/520 on to the sign-in path.
  - Tap path: Games tab → a play → play-session.
- **P3. Each read of a shared-world team run builds a session journal and throws it away.** LIKELY, P3.
  - Where: `App/PlayLiveExchangeTools.swift:131`.
  - Case: every read calls `session.playSharedPlanLifecycle(...)` only to test for nil. That builds a file-backed journal each time.
- **PR 1601, open question, not a fault.** `Core/RoamPassportTools.swift` (recap decoder) accepts negative route ids but still requires ids to be in order within a page. If the server does not sort the negative "first theme completion" rows by id, the whole month page fails as malformed. The server's ORDER BY is not in this repository; ask its owner.
- **PR 1601, privacy:** ask in private (`App/RoamSummaryCelebration.swift`).

Covered by real tests:
- OfflineReplayPolicy and queue drop/flush (OfflineRetryPackage63Tests).
- SessionOfflineSyncModel bind and nothing-replayed (OfflineBannerPackage63Tests).
- L19Session.playAgain (L19FinishEndTests).
- PlayLiveWalkPlan and PlayLiveWalkFollower (PlayLiveWalkTests).
- PlayCheckAsk and PlayUnsentLine (PlayReadCompositionTests).
- PlayClueDrawer (PlayPlayerTeamStatusTests).
- PlayTeamItemCommand (PlayTeamItemCommandTests).
- L03WalkRouteHandover and the walk rules (CheinUI L03 tests).
- PR 1601: negative recap ids (RoamMonthlyRecapRestoredFlowTests) and RoamWalkShareTrim (RoamWalkShareTests). The trim applied to the history card itself has only a string check (`test_walk_picture_trim_1226.py`).

### Area 4: clubs and deposits

None of the PRs touches this area. Every new App live adapter is unexercised by tests: L08ClubAdminLive, the L08ClubsLive post extensions, L09 check-in scan, director run ops, L09 club numbers, and L10ThemeConsoleLive. `test_games_live_team_1226.py` is a string check.

- **C1. Creating a club can drop the picked cover and logo and still report success** (build 34). CERTAIN, P2.
  - Where: `App/CheinDataL08ClubAdminLive.swift:561-566`, with `CheinUI/Sources/L08Clubs/ClubForms.swift:2858-2867`.
  - Case: if `draft.stageMedia(receipt)` throws (the receipt is no longer current), the code clears `createMedia` and returns `.notSent`. The form still shows the cover and logo. On the next tap `createClubWithPictures` sees empty `createMedia` and returns nil, so the form falls back to `data.createClub(draft)`. The club is created without its pictures and the screen says it worked.
  - Tap path: 俱乐部 (Clubs) → 创建俱乐部 (Create club) → upload a cover → 创建 (Create), refused once, then 创建 again.
  - Smallest repair: on a staging failure, keep `createMedia` and clear the form's tiles. Or return `.notSent` instead of nil whenever the form has pictures.
- **C2. Retrying a lost delete says "not sent" although the post is gone.** LIKELY, P3.
  - Where: `App/CheinDataL08ClubsLive.swift`, `postWrite` for `.delete`.
  - Case: after a delete with no answer, the retry's evidence read no longer finds the post, so the result is `.notSent` (没有发出, not sent).
  - Repair: for a delete, treat "absent on a fresh read" as `.done`.
- **C3. A follow whose answer lands after an account change is shown as not sent.** CERTAIN, P3.
  - Where: `App/CheinDataL08ClubsLive.swift`, `followPostAuthor`.
  - Case: it returns `.notSent` although the request went out. Should be `.unknown`.
- **C4. A busy theme-settings save flips back with no notice.** CERTAIN, P3.
  - Where: `App/CheinDataL10PickupLive.swift`, `saveThemeSettings`.
  - Case: the coordinator's `.busy` maps to `.notSent`, which `ClubThemeConsole` shows with no notice, so the switch silently flips back.
  - Also: `.saved(Self.settings(confirmed) ?? settings)` reports the requested values as confirmed when the ack lacks them.
- **C5. After an unclear director send, the page stays locked.** LIKELY, P3.
  - Where: `CheinUI/Sources/L09ClubOffice/DirectorRunOps.swift`, `send` → `load()`.
  - Case: `load()` returns early while a read runs, so `locked` stays set after `.unclear` until 重新读取 (Read again).

Checked and fine: the deposit refund retry button (`ClubForms.swift:4268`) is gated by the money-write switch and has an in-flight guard.

Covered by real tests:
- L10TeamApplicantsSender (Fix1128bTeamRegCompositionTests).
- NearbyTeam lock and HTTP write (NearbyTeamWithdrawalRaceTests, NearbyTeamHTTPWriteTests).
- ClubCommunityCoordinator lock release (ClubCommunityPendingJournalTests).
- Club role recovery (ClubRoleOriginalDispatchRestoreTests).
- The Core client for `retryDepositRefund` (K60CoopDepositContractTests).
- UI gates: L08PostTalkTests, CheckinScanTests, DirectorRunPlanTests, ThemeConsoleTests.

### Area 5: messages and posts

None of the new App live adapters here is run by a test: `App/CheinDataL06MessagesLive.swift` (L06MessagesLive, U3ChatLiveAdapter, U3SendToChatLive), the post-talk side of `App/CheinDataL08ClubAdminLive.swift`, and the CheinCommunityLive delete and comment paging. The CheinUI tests use fakes. The ContractChecks that name these adapters are string checks.

- **M1. One comment delete with no answer blocks every later delete in the session.** CERTAIN, P2.
  - Where: `App/CheinDataCommunityLive.swift:96`, with `Core/SquareDeletionFlow.swift:116`.
  - Case: on a comment delete with no answer, `deleteComment` returns `.unconfirmed` and leaves the shared `SquarePlayerDeletionHost` coordinator in `.unknown(comment)`. `prepare` refuses any other target while one is unknown (line 116). So every later delete of another comment or of the player's own post ends in `default: .failed(nil)`, with no message, while the 删除 (Delete) buttons still show. If the comment really is gone, the reload hides it, so it can never be retried and the lock lasts until the account changes.
  - New in build 34: post deletes gained a read-back (`settleUnknownDelete`, :118). Comment deletes did not.
  - Tap path: 首页 (Home) → 帖文 (Posts) feed → a post → post-detail → own comment → 删除, with the connection lost; then delete anything else.
  - Smallest repair: after `.unknown`, read the comment back with `findComment` and call `deletion.resolveUnknown(stillPresent:)`.
- **M2. A post delete whose read-back also fails keeps the same lock.** LIKELY, P3.
  - Where: `App/CheinDataCommunityLive.swift:126-138`, `settleUnknownDelete`.
  - Case: when the read-back fails, the post stays `.unknown`, which is the same lock as M1.
- **M3. Repost and follow answers can land on the next account.** LIKELY, P3.
  - Where: `CheinUI/Sources/L01Frame/L01PostFeed.swift:299-333`, `repost()` and `follow()`.
  - Case: a late answer is written into `repostStates` / `followedAuthors` with no account check, so after an account switch the new account sees the old account's 转发 (Repost) state or a hidden 「+」 (Follow).
  - Repair: capture the account id before the Task and drop the answer if it changed.
- **M4. An account change during a post photo upload leaves the slot uploading for good.** LIKELY, P3.
  - Where: `CheinUI/Sources/L08Clubs/L08PostTalk.swift:652`, `pump()`.
  - Case: when the scope changes, the slot stays `.uploading` for good, so 发布 (Publish) keeps waiting for uploads.
- **M5. Publishing while signed out never offers sign-in.** CERTAIN, P3.
  - Where: `CheinUI/Sources/L08Clubs/L08PostTalk.swift:701`, `publish()`.
  - Case: `.signedOut` shows the line but never calls `signIn()`. The comment send path does call it (:340).
- **M6. A cancelled upload is shown as a network failure.** CERTAIN, P3.
  - Where: `App/CheinDataL06MessagesLive.swift:508`, `preparePost`.
  - Case: `CancellationError` returns `.failed(message: "")`, which the editor shows as the network line.

No double send was found: every new write has a busy guard on the UI side.

Covered by real tests:
- L08PostTalkModel and L08PostComposeModel.publish (L08PostTalkTests).
- U3 chat store decideRequest and review (U3ChatLiveTests).
- L06CommentWrites (PostRepliesTests, AllIn1226Tests).
- L01FeedLanes and L01FeedPages (FeedPagesTests).
- `CheinCommunityLive.result` (CheinCommunityLiveResultTests).
- UGCBlockFailureTests, MessagingContractTests, IMConversationSafetyTests.
- SquareReportCoordinator (SquareReportOriginalRequestRecoveryTests).
- UGCContentSafetyService (UGCContentSafetyServiceTests).

### Area 6: themes and publishing

The app-side calls here have no test that runs them: post, list and report reviews, review photos, save as template, submit to the plaza, visit-method read and save, `l18SendCountry`, and PR 1593's two new calls. Most have only string checks (`test_u3_allin5_templates2_1226.py`, `test_u3_allin13_themes_1226.py`).

- **T1. 另存为模板 (Save as template) stays locked on a theme after one lost answer.** CERTAIN, P2.
  - Where: `App/CheinDataL17TopicsLive.swift:1449-1472`, `l17SaveAsTemplate`.
  - Case: on `outcomeUnknown` while the template count read failed or was truncated (`before == nil`), the app stores `pendingSaves[key] = -1`. Every later tap then returns `.unconfirmed` (`guard baseline >= 0, let before`) for the rest of the app run. With `baseline >= 0`, a failed fresh count gives the same result. Authors with many projects get a truncated page and are always caught.
  - Tap path: Me → 我的项目 (My projects) → a theme → 另存为模板 → confirm.
  - Smallest repair: when the baseline is -1 or the fresh count fails, ask the person to confirm a resend, or expire the entry.
- **T2. A theme's like and team facts can come from the previous account.** CERTAIN, P3.
  - Where: `App/CheinDataL17TopicsLive.swift:1178` (`l17FavoriteRead`), `:1284-1305` (`l17TeamsOffered`, `l17Teams`), `:464-467` (`l17SelfPlayOpens`).
  - Case: these read `details[topicID]`, which is not tied to an account. After switching accounts in the same run, the heart, the "join team" link or self-play can reflect the previous account.
  - Repair: use `viewerDetail(_:)`.
  - Privacy for `:316-320` (`l17StopPlace`): ask in private (`App/CheinDataL17TopicsLive.swift`).
- **T3. A review sheet that needs sign-in loses what was typed.** CERTAIN, P3.
  - Where: `CheinUI/Sources/L17Topics/TopicReviews.swift:764-768`.
  - Case: when `l17PostReview` answers `.signIn` (also when the session is gone), the sheet closes. The typed text, stars and uploaded photos are lost, although the sheet's own comment promises they are kept.
- **T4. A first review page where every author is blocked says "no reviews yet".** CERTAIN, P3.
  - Where: `App/CheinDataL17TopicsLive.swift:268`.
  - Case: if every row on page 1 is from a blocked author, the result is `.empty` although more pages exist. The list says no one has reviewed while the header count says N.
- **T5. PR 1593, 开始游玩 (Start playing) can end silently or with a wrong network line.** CERTAIN, P3.
  - Where: `CheinUI/Sources/L17Topics/Topics.swift` `startLive`.
  - Case: with a nil `serverID`/`params` the tap ends silently. With a topic mismatch it shows 网络异常 (network error) although nothing was sent.

Covered by real tests:
- ProjectEditContract (ProjectEditTests).
- TopicTemplateUseService refusal (K60TemplateAuthoringContractTests).
- `l18RetryZone`, `l18StoredTheme` and the local copy (L18TopicSendLiveTests).
- Template branch and minutes (L18TemplateEditTests, L18TemplateSaveTests).
- PlayThemeRecords (PlayThemeRecordsPaginationTests).
- L17ReviewRules and L17TopicActionRules, pure rules only (TopicReviewsTests, TopicPlayerActionsTests).
- PR 1593: L17PrepLive and L17PrepRules (TopicPrepTests).

### Area 7: profile and settings

No unit test runs the App adapters `L15AccountProfileLive` (`App/CheinDataL15AccountProfileLive.swift`) or `L15SettingsLive` (`App/CheinDataL15SettingsLive.swift`). Their new branches have string checks only: `test_allin_account_1226`, `test_allin2_profile_1226`, `test_account_saves_allin3_1226`, `test_settings_live_allin_1226`, `test_member_gone_qa596_1226`, `test_account_deletion_own_sender`. The one exception is `executeAfterText` (PasswordSignInAppTests). The UI screens all have in-flight guards.

- **S1. PR 1596: a failed read of the player's own club posts is shown as "no posts yet".** LIKELY, P3.
  - Where: `Core/MPGap/AccountPublish/AccountPublishGapModels.swift:667` (`ownClubPosts`), used by `App/CheinDataL15AccountProfileLive.swift:181`.
  - Case: an HTTP 200 with a business code other than 200, or a malformed body, returns `[]`, not a failure. UserProfileScreen then wipes the posts already shown and says 还没有帖文 (no posts yet). Only the first 20 posts are ever read.
  - Tap path: 我的 (Me) → own profile → 帖文 (Posts).
  - Repair: return nil on a missing payload.
- **S2. A lost "agree" in the location journal can be closed by an older "revoke".** LIKELY, P3.
  - Where: `App/CheinDataL15SettingsLive.swift:385`, `settleLocationWrite`.
  - Case: it reconciles `.revoke` and then `.agree` without checking which one was pending, so a pending agree can be closed by an older revoke record.
- **S3. Leaving the account-deletion page mid-send cancels the send.** LIKELY, P3: the status lookup repairs it.
  - Where: `CheinUI/Sources/L15Account/DeregisterScreen.swift:175`.
  - Case: the submit runs in `.task(id: phase)`, and `onDisappear` changes `phase`, which cancels the request in flight.
  - Repair: wrap it in an unstructured `Task {}.value`, as `toTheEnd` does.
- **S4. "Sign out of all other devices" can run while a single-device sign-out is still running.** CERTAIN that the race exists, P3.
  - Where: `CheinUI/Sources/L15Account/SignedInDevicesScreen.swift:153`.
  - Repair: disable it while `busy` is not empty.

Covered by real tests:
- Core ProfileEditCoordinator (ProfileEditTests, ProfileEditServiceTests, ProfileAvatarTests, ProfileSavedReturnTests).
- Participants (ParticipantCoordinatorTests, ProfileParticipantOriginalRecoveryTests, ParticipantFormLateActionTests, ProfileParticipantHostRecoveryTests).
- AccountPhoneLinkTests.
- `adoptContractApply` (AccountDeregistrationAppleReauthTests).
- UI helpers: ProfileStagedPicturesTests, NicknameCheckerTests, SignedInDevicesModelTests.

### Area 8: the rest (home, roam nearby, passport, journey, growth, deep links, event organizer)

Nothing here is at P1 or P2.

- **R1. PR 1596: when a later history page fails, the shorter list looks normal.** CERTAIN, P3.
  - Where: `App/CheinDataL04PassportLive.swift:156`, `serverHistory`.
  - Case: if page N>1 fails, the walks read so far come back as success, and HistoryPage shows a shorter list with only 加载更多 (Load more) and no failure note. Export re-reads the failed page and is safe.
  - Tap path: 我 (Me) → 护照 (Passport) → 漫游记录 (Roam history).
- **R2. PR 1596: a Roam tab answer after sign-out can show the old account's numbers.** LIKELY, P3.
  - Where: `CheinUI/Sources/L01Frame/L01Roam.swift:105-125`, `load`.
  - Case: `live` and `livePassport` are written after the awaits with no account check, so an answer after a sign-out can show the old account's passport totals and team count.
- **R3. A failed read of organizer rights looks like "no rights".** LIKELY, P3.
  - Where: `App/CheinDataLiveRegistry.swift:366`, `L11OrganizerLive.canOrganize`.
  - Case: `try?` turns a network failure into `false`, with no retry.
- **R4. PR 1596: a failed medal fetch is never retried during that visit.** CERTAIN, P3, cosmetic.
  - Where: `CheinUI/Sources/L05Journey/JourneySettleLive.swift:908`, `loadMedal`.
- **R5. PR 1596: a team report refused as unauthorized leaves the sheet open.** P3.
  - Where: `App/CheinDataL03RoamLiveLive.swift:381`, `reportTeam`.
  - Case: `.unauthorized` maps to `.signedOut`, and the report sheet stays open with a failure line instead of sending the player to sign in.

Covered by real tests:
- RoamStampSaver (ImageUploadJournalTests).
- Passport server history (RoamPassportServerHistoryHostTests).
- Deep-link waits (MPParityDeepLinkRouteTests).
- L03NearbyPlaces (PlacesLiveTests).
- TeamReportSubmissionTests.
- QA206RoamNearbyTests.
- HomeFeedReadTests.
- L16 timeline (LiveTruthTests, ReportListDueTests).
- L11 `configBody` and `replyFailure` (QA201LiveEventDetailTests).

String checks only: `goalsTurn` and `l04MoreHistory` (`test_passport_live_1226.py`). `CheinUI/Tests/L04PassportTests/ToolsLiveFaultTests.swift` greps the source for the ToolsPages in-flight guards, so it is a string check written in Swift.

## Missing tests, most dangerous first

| # | Function (build 34 unless marked) | Case | Test file | Lead | The test asserts |
|---|---|---|---|---|---|
| 1 | `RegistrationCoordinator.holdsFocus`/`focus`/`select` Core/RegistrationCoordinator.swift:191 | sign-up of event A succeeds, then event B | Tests/CoreTests/RegistrationCoordinatorTests.swift | ui-3 | `select(B)` returns `.applied` and B can be confirmed (replaces the assert at :802-803 once the intent is decided). |
| 2 | `RegistrationService.ownRegistrationID` Core/RegistrationService.swift:144 | an older cancelled row of the same event has no requestId | Tests/CoreTests/RegistrationServiceTests.swift | ui-3 | A cancelled row without a requestId does not make the read throw. |
| 3 | `L13OrdersLive.runLifecycle` App/CheinDataL13OrdersLive.swift:137 with OrderLifecycleCoordinator | two cancels on different orders at once | Tests/CoreTests/OrderLifecycleProductionTests.swift | ui-3 | The first cancel's acknowledged result is not turned into unknown by the second load. |
| 4 | `L13OrdersLive.runLifecycle` :137 | `expecting` differs from the fresh read | Tests/AppUnitTests/VerificationPresentationAppTests.swift | ui-3 | Returns `.refused(quoteChanged)` and no refund request is sent. |
| 5 | `L13OrdersLive.runLifecycle` :137 | refund `.responseReceived` / `.acknowledged` | VerificationPresentationAppTests.swift | ui-3 | Returns `.done` and `refundReceipt(id:)` carries the observed amount; a later run clears it first. |
| 6 | `L08ClubAdminLive.retryDepositRefund` App/CheinDataL08ClubAdminLive.swift:364 | refusal, timeout, 401, money switch off | new Tests/AppUnitTests/L08ClubAdminLiveTests.swift | ui-2 | Refusal → `.rejected`, timeout → `.unknown`, 401 → `.signedOut`, switch off → `.notSent` with no request recorded. |
| 7 | `L08ClubAdminLive.createClubWithPictures` :548 | `stageMedia` throws, then a second submit | L08ClubAdminLiveTests.swift | ui-2 | No create goes out without the picked pictures, and the call never returns nil while pictures are on the form. |
| 8 | `CheinCommunityLive.deleteComment` App/CheinDataCommunityLive.swift:61 | delete with no answer, then delete another comment | Tests/AppUnitTests/CheinCommunityLiveResultTests.swift | ui-3 | The second delete is sent (or the first is settled by a read-back) and does not return `.failed(nil)`. |
| 9 | `CheinCommunityLive.settleUnknownDelete` :126 | read-back fails / 404 / still present | CheinCommunityLiveResultTests.swift | ui-3 | 404 → `.done` and the lock is freed; present → `.unconfirmed` and the lock is freed; failed read → `.unconfirmed`. |
| 10 | `L06MessagesLive.confirmPost` App/CheinDataL06MessagesLive.swift:551 | unknown answer, then confirm again | new Tests/AppUnitTests/L06MessagesLiveTests.swift | ui-3 | The second confirm returns `.stale` and never publishes twice. |
| 11 | `U3ChatLiveAdapter.send`/`retry` App/CheinDataL06MessagesLive.swift (~820) | not-confirmed send, retry with a client id the engine no longer holds | L06MessagesLiveTests.swift | ui-3 | Returns `.notConfirmed` and sends no new message unless `refused` is true. |
| 12 | `U3SendToChatLive.go` App/CheinDataL06MessagesLive.swift (~2020) | not-confirmed, then the same clientID again | L06MessagesLiveTests.swift | ui-3 | The second call uses retry and never `first()`. |
| 13 | `L17TopicsLive.l17SaveAsTemplate` App/CheinDataL17TopicsLive.swift:1449 | lost answer with `before == nil`; lost with `before` known | new Tests/AppUnitTests/L17TopicsLiveTests.swift | ui-2 | After a lost answer, a later tap can still be resolved; a count above the baseline gives `.done` without sending. |
| 14 | `L17TopicsLive.l17PostReview` :272 | lost answer, then tap again | L17TopicsLiveTests.swift | ui-2 | The second call resends with the same request id, never a second `submit`. |
| 15 | `L17TopicsLive.l17MarketSubmit` :1487 | lost answer, then the shelf shows reviewing | L17TopicsLiveTests.swift | ui-2 | Returns `.done` without calling `submitToMarket` again. |
| 16 | `L15AccountProfileLive.sendProfile` App/CheinDataL15AccountProfileLive.swift:255 | locked save retried; readback shows it saved | new Tests/AppUnitTests/L15AccountProfileLiveTests.swift | ui-1 | The second save uploads no photo again and returns `.done`. |
| 17 | `L15AccountProfileLive.sendParticipant` :652 / `settleLostWrite` :701 | create with unknown answer, retry same name and phone | Tests/AppUnitTests/ProfileParticipantHostRecoveryTests.swift | ui-1 | The retry reuses the request id; the server gets exactly one create. |
| 18 | `L15SettingsLive.deregisterSubmit` App/CheinDataL15SettingsLive.swift:567 / `deregisterLookup` :639 | lost answer; status PENDING | new Tests/AppUnitTests/L15SettingsLiveTests.swift | ui-1 | Lost answer → `.failed("applyFailed")`; PENDING → `.pending`. |
| 19 | `L15SettingsLive.settingsSetMarketing` :283 | write returns no error but the reread shows the old value | L15SettingsLiveTests.swift | ui-1 | Result is `.failed`, not `.saved`. |
| 20 | `L09ClubOfficeLive.l09ScanTicket` App/CheinDataL09ClubOfficeCheckinLive.swift:121 | account change mid-request; 5xx; access forbidden | new Tests/AppUnitTests/L09CheckinScanLiveTests.swift | ui-2 | `.stale` after a revision change, 500 → `.unconfirmed`, forbidden → `.refused` with no scan sent. |
| 21 | `L09DirectorLive.l09RunSend`/`l09FallbackSend` App/CheinDataL09ClubOfficeDirectorLive.swift:355/386 | revision changed on fresh read; account switch; QUEUED | Tests/AppUnitTests/L09DirectorLiveTests.swift | ui-2 | `.changed` with no submit, `.unavailable` on account change, QUEUED → `.pending`. |
| 22 | `L08ClubsLive.postWrite` (delete/like/repost/edit) | already at target; base text changed; lost then retry | new Tests/AppUnitTests/L08PostWriteLiveTests.swift | ui-2 | Already → `.done` with no send; edit over changed text → `.notSent` with no send; a delete gone on re-read → `.done`. |
| 23 | `L08ClubAdminLive.talkWrite` (sendComment/publishPost) | lost answer, then again=false / again=true | L08PostWriteLiveTests.swift | ui-2 | Without `again` returns `.unconfirmed` and sends nothing; with `again` sends once. |
| 24 | `L10TeamsLive.handleApplicant` App/CheinDataL10TeamsLive.swift:674 | lost answer, then retry | Tests/AppUnitTests/Fix1128bTeamRegCompositionTests.swift | ui-2 | The retry reuses the request id; the map clears after `.done`. |
| 25 | `RegistrationCoordinator.confirm` receipt read :385 | `cancelPendingOperations` during the own-orders read | RegistrationCoordinatorTests.swift | ui-3 | Afterwards `canRecheckRefusedCreate` is true or the record is freed. |
| 26 | `RegistrationUIFlow.mutateWaitlist` Core/RegistrationUIFlow.swift:605 | refusal raised by the read after the join; INTERNAL_ERROR | Tests/CoreTests/RegistrationWaitlistFlowTests.swift | ui-3 | Not shown as `waitlistRefusal`; `waitlistOutcomeUnknown` is true. |
| 27 | `L19PlayInviteLive.l19JoinInvite` App/CheinDataL19PlayInviteLive.swift:18 | circle stale; open() guard refuses | new Tests/AppUnitTests/L19PlayInviteLiveTests.swift | games | Outcome is not `.failed` 网络不稳 (unstable network), and the code is kept when nothing was sent. |
| 28 | `L05SeatsLobbyLive.l05Transfer` App/CheinDataL05JourneySeatsLive.swift:127 | unclear seat, retry | new Tests/AppUnitTests/L05SeatsLiveTests.swift | ui-1 | The retry goes out under the same request id; `.sent` clears `unclearSeat`. |
| 29 | `L03RoamWalkLive.start` App/CheinDataL03RoamWalkLive.swift:382 | two GO calls back to back with a late route | new Tests/AppUnitTests/RoamWalkLiveAdapterTests.swift | ui-1 | The route given by `follow()` during the first start stays on the walk. |
| 30 | `L03RoamWalkLive.agreeAndResume` :444 | consent save throws; account changes during it | RoamWalkLiveAdapterTests.swift | ui-1 | The walk stays paused and resume is not called on the new recorder. |
| 31 | `L03RoamWalkLive.visit` :498 | recorder busy > 10 s; out-of-range refusal | RoamWalkLiveAdapterTests.swift | ui-1 | Returns `.failed` or `.tooFar`, never `.confirmed`. |
| 32 | `L19GamesLive.refused` App/CheinDataL19GamesLive.swift:116 | 402, 500, 503, 401 | Tests/AppUnitTests/PlayReadCompositionTests.swift | games | 402 → `.ticketRequired`, 503 and 500 → `.failed`, 401 not shown as unavailable. |
| 33 | `L19GamesLive.l19SaveAndExit` | clock running with `canManageRun` false; pause refused | PlayReadCompositionTests.swift | games | Returns false, so the page says not confirmed. |
| 34 | `PlayLiveFinish.ending`/`route` App/PlayLiveFinish.swift:33/83 | previous run's ending kept and re-read fails; account change | new Tests/AppUnitTests/PlayLiveFinishTests.swift | games | The old ending is not shown for the new run; another account's route is never returned. |
| 35 | `L11OrganizerLive.attendanceCommand` App/CheinDataLiveRegistry.swift:461 | lost answer then retry; tap while busy | Tests/AppUnitTests/QA201LiveEventDetailTests.swift | ui-3 | The retry has the same requestId and body; a call while busy sends nothing. |
| 36 | `L04PassportLive.serverHistory` (PR 1596) App/CheinDataL04PassportLive.swift:139-160 | page 3 fails; 401 midway | Tests/AppUnitTests/RoamPassportServerHistoryHostTests.swift | ui-1 | A failed later page is flagged as partial; 401 comes back as failure. |
| 37 | `L04PassportLive.l04PrepareExport`/`passportWalks` :359/:408 | range older than the first 10 pages; an older page fails | RoamPassportServerHistoryHostTests.swift | ui-1 | The export reads to the range start; a failed page gives `.failed`, never a short file. |
| 38 | `AccountPublishGapModels.ownClubPosts` (PR 1596) Core/MPGap/AccountPublish/AccountPublishGapModels.swift:667 | HTTP 200 with code 500 | Tests/CoreTests/AccountPublishMPContractTests.swift | ui-1 | Returns nil, not `[]`. |
| 39 | `TopicPurchaseCheckout.playerRefusal` Core/TopicPurchaseCheckout.swift:339 | 81 characters; English only; contains "error" | Tests/CoreTests/TopicPurchaseCheckoutTests.swift | ui-3 | Each returns nil; a short Chinese sentence passes (today a string check only). |
| 40 | `L12PassesLive.redeemCode` App/CheinDataL12PassesLive.swift:256 | status read times out | Tests/AppUnitTests/L12OwnedPassReadTests.swift | ui-3 | Returns `.unknown` and no redeem POST is sent. |

## Tests that never run

1. **ios-ci.yml AppUnit shards run no real test.** CERTAIN.
   - Where: `.github/workflows/ios-ci.yml:73-91`, the gate on PRs into `rc/**`.
   - Case: it takes the class name with `text.split()[1]`. For `final class X: XCTestCase` that gives the word `class`, and `@MainActor final class X: XCTestCase` lines are skipped. Those two forms are 951 of the 952 declarations.
   - Run against build 34, it prints: shard 0 `-only-testing:QuestifyAppUnitTests/ReviewedHookWiring2Base`, shard 1 `-only-testing:QuestifyAppUnitTests/class`, shards 2 and 3 "shard N is empty" (exit 1).
   - Result: none of the 957 QuestifyAppUnitTests classes runs there, and the Swift Testing files (`Tests/AppUnitTests/L18TopicSendLiveTests.swift`, `PlayerTimeZoneLiveTests.swift` and 2 more) are never named.
   - Repair: take the token after `class` and allow leading attributes, or reuse `tools/check_test_shards.py` `test_classes()`.
   - The nightly/dispatch `ios-tests-hosted.yml` uses the shard test plans and does run every class. `tools/check_test_shards.py` on build 34: 0 errors, 16 warnings (stale plans, so some classes run in all 4 shards).
2. **`testNoLinkRequestLeavesThePhoneWhileTheRoutesAreClosed` is always skipped.** CERTAIN.
   - Where: `Tests/AppUnitTests/AppSessionPhoneLinkTests.swift:169-170`.
   - Case: `XCTSkipUnless(Self.linkRoutesClosed)`, and `linkRoutesClosed` is the constant `false` (:47).
3. **The contract ratchet hides failing checks in files build 34 changed.** CERTAIN.
   - Local run of `Tests/ContractChecks` on build 34: 8853 ran, 184 failures, 49 errors, 56 skipped. That is 233 failing against `RATCHET: '236'` (`.github/workflows/contract-ratchet.yml`), so CI stays green.
   - 20 of the failing tests are in check files that build 34 added or changed, so they fail from the day they land:
     - test_profile_case_picture_removal ×3
     - test_native_presentation_reuse ×2
     - test_global_chrome_domain_contract ×2
     - test_w2_04_orders, test_profile_contact_qr_removal, test_profile_avatar, test_pages_activity_baoming_baoming
     - test_square_report_contracts, test_square_journey_chat_integration, test_search_map_contracts
     - test_club_governance_contracts, test_entity_card_reference, test_accessibility_hardening_wave
     - test_im_conversation_row_actions, test_native_design_motion, test_acceptance_r2_club_chat
   - These are string checks, so they are not coverage either way. They give no signal while they fail.
4. **One CheinUI test can pass without asserting anything.** CERTAIN.
   - Where: `CheinUI/Tests/L05JourneyTests/JourneySeatsLiveTests.swift:91`, `aRefusalShowsTheServersWords`.
   - Case: `guard case .ready … else { return }` passes silently if the fixture is not ready.
   - Repair: `Issue.record` or `#require`.

Checked with nothing found:
- Every changed App, Core and AppUnitTests file is in its Xcode target.
- The other changed test files have no always-on skip, no `#if false`, and no early return before their asserts. The `guard … return` lines found follow `Issue.record`/`XCTFail`.

## Ask in private

- App/CheinDataL17TopicsLive.swift
- App/RoamSummaryCelebration.swift (PR 1601)
- App/AccountComplianceViews.swift
- App/CheinDataL15SettingsLive.swift
- App/DeletedAccountLocalData.swift
- App/CheinDataL10PickupLive.swift
- App/CheinDataL10TeamsLive.swift
- App/CheinDataL08ClubAdminLive.swift
- App/CheinDataL06MessagesLive.swift
- App/CheinDataL01FrameLive.swift
- App/CheinDataL12PassesLive.swift
- App/PlayLiveWalk.swift
- App/PlayLiveTeamTools.swift
- App/CheinDataL03RoamWalkLive.swift
- Core/OfflineIdempotentWriteQueue.swift
- App/PlayLiveShopStop.swift
- CheinUI/Sources/L05Journey/JourneySettleLive.swift (PR 1596)
- App/CheinDataL04PassportLive.swift
- App/NativeSessionLinkIntake.swift
