# QA-1226 F: the unread write owners and the rest of the writes

Branch `qa/1226-server-answers-2` (from `qa/1226-server-answers` at `6e4b8b8b9`). Backend read: chengyin `master` at
`dd23c16e` (read only; four commits after the first report's `58136441`, none in the services read here except
`ImServiceImpl`, see below). Everything comes from reading code. No server was called and no page changed.

Read this after `docs/qa/qa-1226-server-answers.md` (how the backend answers a refusal: HTTP 200, body `code` 500 or
the exception's code, plus `errorCode`). Finding numbers go on from F6.

## Refresh on batch 34 (2026-12-26, `c2c59fb381`)

Repaired: F1, F2 and F10. Open: F9 (P3) and the three old-screen findings F6, F7 and F8 (P3). `KNOWN_OPEN` holds only
those last three (four sites). The marketing consent suspicion is settled: the page is read only until the server has
the route (`App/CheinDataL15SettingsLive.swift`, `settingsMarketingWritable`), so no write can lock it. No new finding.

## 1. F1 and F2 on the native pages (answer first)

### F1 (refused sign-up): yes, the native sign-up page uses the faulty coordinator

Status on batch 34: **repaired** (#1465), see the first report.

* Tap path: 首页 tab → 发现 feed → an event card (`L02DiscoverData.swift:413`, page `activity-detail`) → native
  活动详情 (`L11Checkout/Catalog.swift:113`, `L11LiveDetailRoute.pageIDs`, `L11LiveDetail.swift`) → 报名
  (`L11LiveDetail.swift:390` / `:399` push `l11-live-registration`) → the sign-up sheet → 确认报名.
* The native page does not have its own sign-up: `L11LiveDetailRoot.destination` (`L11LiveDetail.swift:85`) asks
  `L11CheckoutLive.registration(activityID:)` (`App/CheinDataL11CheckoutLive.swift:108-114`), which returns the old
  `SessionRegistrationSheet` → `RegistrationSheetView(coordinator: session.registrationCoordinator)`
  (`App/SessionRegistrationSheet.swift:10`), and that is the single `retainedRegistration`
  (`App/AppSession.swift:1195-1196`). So `RegistrationCoordinator.confirm` (`Core/RegistrationCoordinator.swift:290-305`)
  runs unchanged from the native page, and F1 holds there: a refused sign-up shows 「可能已报名…勿重复提交」, the
  button stays 已提交报名, and every other event's sheet says 「另一场活动的报名还没完成」
  (`App/RegistrationSheetView.swift:2251`) until the app is restarted.
* The 官方活动 page (`official-detail`) does **not** use it: it runs `OfficialSignupCommandFlow`
  (`App/CheinDataL11CheckoutLive.swift:124` and `L11OfficialSignup`), which the contract test does not flag.

### F2 (refused cancel): yes, the native order pages use the faulty coordinator

Status on batch 34: **repaired** (#1465, #1516), see the first report. The native page shows the server's sentence
(`L13OrdersLive.outcome`, `App/CheinDataL13OrdersLive.swift:177`).

* Tap path: 主页 tab → 订单 · 全部 (`L01Frame/L01MeLive.swift:226`) → native 我的订单 (`order-list`, in
  `CheinRoute.nativeWhenLive`) → an order → native 订单详情 (`order-detail`) → 取消报名
  (`L13Orders/OrderDetailView.swift:932`, `cancelFree`, `:1102-1116`) → confirm. Second path: 订单详情 → 退款 page
  (`refund`, `L13Orders/RefundView.swift:164`).
* Both call `L13OrdersData.refundOrder` → `L13OrdersLive.runLifecycle` (`App/CheinDataL13OrdersLive.swift:94-111`),
  which builds an `OrderLifecycleCoordinator` (`:114-125`) with `session.makeOrderLifecycleDispatcher()`
  (`App/AppSession.swift:5237-5247`): the same `OrderLifecycleFileJournal`. So `OrderLifecycleCoordinator.confirm`
  (`Core/OrderLifecycleCoordinator.swift:306-315`) keeps the reservation for a body refusal, exactly as in F2.
* What the player sees on the native page, which is **worse than on the old screen**:
  * first tap: `OrderLifecycleCoordinatorIssue(.response)` is `.failure` (`Core/OrderLifecycleCoordinator.swift:97`),
    and `storedServerMessage` is not set on a failed confirm (it is set only at `:225` on a read and `:297` on
    success, and cleared by `prepare` at `:230`). `L13LiveText.result` (`App/CheinDataL13OrdersLive.swift:613-627`)
    therefore shows the toast 「暂时无法读取，请稍后重试」. The server's sentence (for example 已核销的报名不能取消,
    `CmsRegistrationServiceImpl.java:3912`) is lost and the toast invites a retry;
  * every later tap: `prepare` finds the journal entry (`isAttemptBlocking`, `:234`) → `.alreadyAttempted` →
    `.unknown` → 「提交结果未知，请稍后刷新订单查看」 (`L13Orders/L13OrdersData.swift:213`). Refreshing never
    helps: the reservation is in `orders-v1.json` for good, also after a restart.
* The repair stays the one in F2 (`release(_:)` on `OrderLifecycleJournaling` for a refusal `errorCode`), plus: set
  `storedServerMessage` from `OrderLifecycleFailure.response(_, message)` in the confirm catch so the native toast
  shows the server's reason.

## Findings by severity (new ones, F6 on)

P1 = the player is locked out or data is lost; P2 = wrong but there is a way round; P3 = minor, or a write that only an
old screen uses ('old screen': no tap path from the tab bar found). F1 and F2 above stay **P1** with a native tap path.

### F10 (P2, ui-3 posts): a refused post loses the server's reason; a second 发布 of an edited post fails until the editor is reopened

Status on batch 34: **repaired** by `25a0699344` (#1465, QA-541): the sentence is shown, the entry is no longer pending, and a refused edit
gets a fresh draft, so 重试 works in the open editor.

* Tap path: 帖文 tab → 发帖 (`L01Frame/L01PostFeed.swift:240`, `:349` open `post-compose`, native `PostComposeSheet`) → 发布;
  for the edit case, the editor opened with `edit=<post id>` (`PostComposeSheet.swift:774`, entry not traced).
* App: `Core/SquareWorkspaceService.swift:34` throws `SquareWorkspaceFailure.rejected(code)` for a body code ≠ 200 and
  drops `msg`. `App/CheinDataL06MessagesLive.swift:287` (`confirmPost`) and `:259` (`preparePost`) turn it into
  `.failed(message: "")`, so the page shows only 发布失败 · 重试. Before sending, `SquareWorkspaceCoordinator.confirm`
  marks the draft `pending: true` in the local store (`Core/SquareWorkspaceCoordinator.swift:274`, `:263-265`), and
  the catch (`:296`) never clears it. `prepare` refuses any draft whose id is pending (`:248`, `.pending`), and
  `preparePost` maps that to 发布失败 again (`:259`). A new post gets a fresh `workflowID` every time
  (`SquareWorkspaceDraft(body:)`, `Core/SquareWorkspaceContracts.swift:61`), but an edit reuses `editDrafts[id]`
  (`App/CheinDataL06MessagesLive.swift:189-193`), so after one refusal every 重试 of that edit fails without a reason
  until the editor is closed and the post is opened again (`editableDraft` makes a new id, `:152`).
* Backend: `ApiCommunityPostController.java:256-261` (`withWritePrincipal`) catches `ServiceException` and returns
  `serviceError` (`:289-291`): HTTP 200 with the exception's code, for example `CommunityPostServiceImpl.java:215`
  旧草稿缺少完整幂等回执，请从草稿箱继续 (409), `:166` 媒体上传回执无效或已过期 (403). Nothing is stored for a refusal.
* What the player sees: 发布失败 and a 重试 that keeps failing on an edited post. The typed text and photos stay in the
  editor (`CheinUI/Sources/L06Messages/PostComposeSheet.swift:924-931`, `:965-971`), so nothing is lost. Stored twice:
  no (new posts use a new id; the server keeps no row for a refusal).
* Smallest repair (app): carry `msg` in `SquareWorkspaceFailure.rejected(code, message)` and pass it to
  `.failed(message:)`; in the `confirm` catch, rewrite the store entry with `pending: false` when the error is
  `.rejected`.

### F9 (P3, ui-3 clubs): a refused club-chat entry shows a generic sentence; entering again is possible

Status on batch 34: **open**. `Core/ClubChatService.swift` is unchanged; the sentence is now at
`CheinUI/Sources/L08Clubs/ClubDetail.swift:214`.

* Tap path: 俱乐部 tab → a club (native `L08LiveClubDetail`, `CheinUI/Sources/L08Clubs/Chrome.swift:627-629`) → 进入频道
  (`CheinUI/Sources/L08Clubs/ClubDetail.swift:209`).
* App: `Core/ClubChatService.swift:40` throws `MessagingReadFailure(code:message:)` for a body code ≠ 200;
  `ClubChatCoordinator.enter` sets `.unknown` for any error after dispatch (`:96`). `canEnter` (`:63`) lets the player
  try again, so there is no lock. `App/CheinDataL08ClubsLive.swift:34-39` returns nil and the page says
  「群聊暂时无法打开」 (`ClubDetail.swift:212`).
* Backend: `ApiClubController.java:1673-1692`: HTTP 200 with code 403 加入俱乐部后才能进群聊, or the code and message of
  `clubParticipationGuard.requireAllowed` (`:1679-1682`). Nothing is created for a refusal.
* Smallest repair (app): on `MessagingReadFailure.isServerAnswer`, set `.rejected` and keep the message; show it on the
  page. This proves the first report's suspicion, at P3.

### F6 (P3 'old screen', ui-3 clubs): a refused owner refund locks that registration (and its parent order) for good

Status on batch 34: **open**, unchanged.

* No native path: the native 签到详情 page is read only (`App/CheinDataL09ClubOfficeCheckinLive.swift:5-11`); the refund
  panel lives only on the old `ClubGovernanceReadView` (`App/ClubGovernanceViews.swift:2503`), reached from the old
  club workbench (`club-workbench` is in `CheinRoute.nativeWhenLive`). It would be **P1** if that screen is mounted again.
* App: `Core/ClubOwnerRefundApprovedAccess.swift:96-97` throws `ClubOwnerRefundFailure.unconfirmed(message:)` for any
  body code ≠ 200, and `ClubOwnerRefundCoordinator.confirm` (`Core/ClubOwnerRefundCoordinator.swift:134-145`) sets
  `.outcomeUnknown` and keeps both file locks (`ClubOwnerRefundFileLocks`, `Core/ClubOwnerRefundLocks.swift:10-30`,
  kept across restarts). Nothing removes a lock; `reconcile` only changes the phase when the row reads `REFUNDED`
  (`:173`). The write is live when the owner-refund grant is set (`App/ReviewedPlayerWriteLeases.swift:1851`) and the
  refund money switch is on.
* Backend: `ApiRegistrationController.java:427-442` catches everything and answers `AjaxResult.error` (HTTP 200, code
  500). `TeamGroupServiceImpl.java:341-405` (`@Transactional`, rolled back) refuses with for example `:382`
  无权操作:只有主题作者或承接俱乐部主理人可以清退 and 仅已支付报名可退款 just below it.
* Smallest repair (app): add a `release` to `ClubOwnerRefundLocking`; release both keys when the body carries a
  refusal `errorCode` (see F1), show the message.

### F7 (P3 'old screen', ui-3 messages): a refused new direct chat (`im/start`) reads as 'result unknown'

Status on batch 34: **open**, unchanged (the catch is now at `Core/IMExpandedCoordinator.swift:914`).

* No native path: `IMStartConversationView` (`App/IMExpandedViews.swift:540`) has no caller; the native member profile
  starts a chat through `SocialActionCoordinator` (`App/CheinDataL15AccountProfileLive.swift:629-651`), which was checked
  ok in the first report.
* App: `IMConversationStarter.confirm` (`Core/IMExpandedCoordinator.swift:870-892`, catch at `:891`) sets
  `.outcomeUnknown` for every error, although `IMExpandedService.response` decodes the body into
  `MessagingReadFailure(code:errorCode:message:)` (`Core/IMExpandedService.swift:356-358`).
* Backend: `ApiImController.java:249-266` answers a `ServiceException` with `bizError` (`:470-479`, HTTP 200, code 500
  and `errorCode`), for example `ImServiceImpl.java:589` 不能和自己聊天.
* Smallest repair (app): `catch let failure as MessagingReadFailure where failure.isServerAnswer` → `.rejected`.

### F8 (P3 'old screen', ui-3 messages): a refused channel message blocks every new message in that channel for good

Status on batch 34: **open**, unchanged.

* No native path: `NativeChannelMessageHostDestination` is reached only from `NativeChannelManagementClubEntry`
  (`App/NativeChannelManagementClubEntry.swift:15`), which only the old `ClubDetailView` mounts (`App/ClubDetailView.swift:763`);
  the native club page replaces it. It would be **P1** if mounted: the player loses the channel.
* App: `NativeChannelTextCoordinator.dispatch` (`Core/NativeChannelTextCoordinator.swift:186-200`) sets `.outcomeUnknown`
  for every error except a closed channel (`closesAccess`, `:235-244`), then only reads the receipt. The journal entry
  (`ProjectEditSecureStorage`, kept across restarts) is removed only on success (`acknowledge`, `:231`), and
  `canSendNew` needs `intent == nil` (`:87-91`). The receipt answers NOT_FOUND, so 重试 sends the same text again and
  is refused again; the text is kept, but no other message can be sent in that channel.
* Backend: `ImServiceImpl.java:1125` (`sendPolicy.checkSend`: private-message rules, slow mode) and `:1131-1136`
  (`textRefused`, new in `afc40ede`: `errorCode` `IM_TEXT_REJECTED` or `IM_TEXT_CHECK_UNAVAILABLE`, thrown before the
  message is stored) reach the app as HTTP 200, code 500 via `ApiImController.bizError`.
* `NativeChannelNotificationCoordinator.handle` (`Core/NativeChannelNotificationCoordinator.swift:325-349`) has the same
  shape for notification saves (`uncertain: true` → `.outcomeUnknown`), same old screen. Only the app side is read;
  the backend of `api/im/notify-pref` was not traced, so that half is a suspicion kept in the test under F8.
* Smallest repair (app): treat `IM_TEXT_REJECTED` and any refusal `errorCode` as definite: settle the journal, keep the
  text in the field, show the message.

## 2. The 25 `UNCHECKED` owners

The first report counted 29 sites; the list held 25 keys (32 catch sites). All are read. `UNCHECKED` is now empty.

| Owner (`func`) | Verdict | Why |
|---|---|---|
| `ClubActionCoordinator.confirm` | ALLOW | `ClubActionService.swift:57-60`: body code ≠ 200 → `.rejected(failure)` with msg; journal retired (`:173-176`) |
| `ClubActionCoordinator.restoreFence` | ALLOW | reads the local admission journal |
| `ClubManagementCoordinator.confirm` | ALLOW | `ClubManagementService.swift:59-62` → `.rejected` |
| `ClubOperationsCoordinator.confirm` | ALLOW | `ClubOperationsService.swift:76-79` → `.rejected`, journal cleared (`:289-292`) |
| `ClubOwnerRefundCoordinator.prepare` | ALLOW | only the local `.locked` sets unknown; nothing sent |
| `ClubOwnerRefundCoordinator.confirm` | KNOWN_OPEN **F6** | see above |
| `FreeExploreLaunchCoordinator.finish`, `reserve`, `retryOriginalReservation` | ALLOW | `FreeExploreBundleReadHost.swift:91-93` builds the service without `reservationAllowed` (default false, `FreeExploreLaunchService.swift:51-54`): nothing is sent |
| `IMExpandedCoordinator.confirm` | KNOWN_OPEN **F7** | the key is `IMConversationStarter.confirm` |
| `IMExpandedCoordinator.current` | ALLOW | the reviewed mark-read (`dispatchOrdinaryRead`) needs `api/im/read-receipt` and `read-state`, which have no backend controller (`ChinaReviewedRouteCapability.swift:1476-1477`); `canReviewOrdinaryRead` is false and the app uses the plain read (`App/CheinDataL06MessagesLive.swift:606-610`) |
| `IMExpandedCoordinator.recoverFile/Route/StaticLocation/Video/Voice`, `retryLegacyUnchanged` | ALLOW | reads of `api/im/send-receipt` for a send that is already unknown (`IMExpandedService.swift:180-246`) |
| `InvoiceLaunchCoordinator.readback` | ALLOW | a read after the write; the write (`dispatch`, `:188-198`) clears its journal for the backend's rollback codes (`InvoiceLaunchService.swift:204`, `:221-225`) |
| `MerchantOnboardingCoordinator.confirm` | OUT_OF_SCOPE | merchant pages are switched off |
| `MessageActionCoordinator.retry` | ALLOW | the failed step is `readSent`, a read |
| `NativeChannelNotificationCoordinator.handle` | KNOWN_OPEN **F8** (app side) | see F8 |
| `NativeChannelTextCoordinator.dispatch` | KNOWN_OPEN **F8** | see F8 |
| `ParticipantCoordinator.retryOriginalCreate` | ALLOW | re-sends the original `requestId` of a lost create; the backend replays it (`ApiUmsMemberController` `insertOwnedAddressIdempotent`); a refusal on the first send is already `.rejected` |
| `RegistrationPayFlow.submit` | OUT_OF_SCOPE | payment is skipped by rule |
| `TeamMeetingFlow.submitDurable` | ALLOW | no app `TeamMeetingServing` exists (`App/TeamReformFlowViews.swift:5-6`: hooks are nil outside DEBUG fixtures) |

## 3 and 4. The writes under 'Not checked'

For each: lockout after a refusal / server reason shown / typed text kept / stored twice. Rows marked ok are not
findings, so an untraced entry path does not change a severity.

| Area | Write (owner) | Tap path | Result |
|---|---|---|---|
| publishing | `api/activity/publish` (`PublishModesService.publishActivity`, `Core/PublishModesService.swift:347-385`) | native page `publish-activity` (entry from the tab bar not traced) | ok: a body refusal → `.rejected(msg)` → `.failed(message:)` (`App/CheinDataL18PublishLive.swift:243-244`). No lock; the open `requestId` is reused, which is safe because `AuthorWriteReceiptService.java:36-58` rolls the receipt row back for a refusal. Not stored twice. |
| theme editor | topic save / send (`CheinDataL18TopicSendLive`, `ProjectEditCoordinator.apply`, `Core/ProjectEditCoordinator.swift:508-514`) | native page `publish-topic` (entry not traced) | ok: `.rejected` clears the pending lock and the page shows `rejectionMessage` (`App/CheinDataL18TopicSendLive.swift:272`, `:369`). `L18PublishLive.l18SubmitTopic` (which shows only the local key) has no caller. |
| theme editor | template save / publish (`L18TemplateSaver.run`, `App/CheinDataL18PublishLive.swift:1621-1656`) | 我的模板 (`L17Topics/MyTemplates.swift:550`, `:566`) → native `template-editor` | ok: `.refused(message)` → `.rejected(message:)`, the form stays. |
| check-in | `api/city/nodes/{id}/complete` (`RoamPOIActionModel.checkIn`, `App/RoamPOIActions.swift:124-220`) | 漫游 tab → a place (native place detail, `App/CheinDataL03PlaceDetailPartsLive.swift:165`) → 打卡 | ok: `RoamService.swift:99-101` → `.rejected(msg)` shown; the pending journal is cleared for the backend's pre-write refusals (`PlayRoamRound2Models.swift:265-270`, `:329-334`), and that list matches every `return error(...)` before the write in `ApiCityNodeController.java:196-248`. The later thrown errors (`:270-281`, photo/medal save) stay unknown with 再次核验, which is right for a write that may have run. |
| check-in | `roam/territory/checkin` | — | skipped: Monopoly. |
| check-in | `im/channel/checkin` (`App/BeGapImDesk.swift`) | none found | old screen, not read further. |
| scans | `registration/scan_qr_code*` | — | staff and merchant desks (merchant switched off); the player pass actions `scan_qr_code_chapter/station` have no native caller. |
| settings | governance appeal (`App/CheinDataL15SettingsLive.swift:659-680`) | native `settings` → governance records → 申诉 (entry not traced) | ok (the server text is shown in Chinese only; covered by `test_mine_b_post_governance_refusal_msg`). |
| settings | marketing consent (`settingsSetMarketing`, `Core/AccountComplianceService.swift:327-355`) | native `marketing` (entry not traced) | suspicion, see below. |
| club management | native club office writes (`App/CheinDataL09ClubOffice*Live.swift` → `ClubGovernanceCoordinator`) | native L09 club office pages (entry not traced) | ok: `ClubGovernanceService.transactionalRefusal` (`Core/ClubGovernanceService.swift:202-211`) separates a Chinese refusal sentence from `INTERNAL_ERROR` / `UPSTREAM_UNAVAILABLE`; 4xx and 409 are refusals (`:221-227`). |
| owner refunds | `registration/cancel-by-owner` | old screen | **F6**. |
| team meeting | `TeamMeetingFlow` | none | dormant in the app (ALLOW above). |
| external games | submit / resubmit / cancel (`Core/ExternalGameReviewClient.swift:260-306`, `:465-472`) | native import (`L18Publish/U3GameImportModel.swift:12` names `ExternalGameReviewModel.submit`; path not traced) | ok: HTTP 200 with any body code is a definite answer → `.refused(msg)`, and the saved request and archive are removed. |
| sign-up waitlist | F3 | same sheet as F1 | not re-checked here. |

## 5. The two suspicions of the first report

* Club chat entry: **proven, P3** (F9). No lock; the server's reason is replaced by a generic sentence.
* Post drafts: **proven, P2** (F10). The typed text is kept (the suspicion that it is lost is dropped), but the reason
  is lost and an edited post cannot be sent again until the editor is reopened.

## Suspicions (not proven from both sides)

* Marketing consent (`settings` → 营销信息): `AccountComplianceService.setMarketing` (`Core/AccountComplianceService.swift:340-355`)
  turns every error after `journal.begin` into `.unresolved` and keeps the journal; the row's toggle stays disabled
  (`App/CheinDataL15SettingsLive.swift:274-276`) until an original-result read says `recorded`. A refusal would
  therefore lock that toggle on this device. The endpoint is a merchant CRM route; its backend refusals were not traced.
* `NativeChannelNotificationCoordinator.handle`: app side only (F8).
* With the production registration grant on, F1 survives a restart (first report); still not checked whether a Release
  composition sets `registrationApproval`.

## The test

`Tests/ContractChecks/test_qa1226_body_refusal_writes.py`:

* `UNCHECKED` is empty; 22 new `ALLOW` entries with reasons; `KNOWN_OPEN` gains F6, F7 and F8 (two sites); a new
  `OUT_OF_SCOPE` list holds the merchant and payment sites, which were not read by rule.
* New checks: every `KNOWN_OPEN` reason starts with a finding number; `UNCHECKED` must stay empty; no key is in two
  lists; `OUT_OF_SCOPE` entries go stale like the others.

Results on this branch (run 2026-12-26):

* `python3 -B -m unittest Tests/ContractChecks/test_qa1226_body_refusal_writes.py`: 8 tests, OK.
* Negative check: with `TeamMeetingFlow.submitDurable` taken out of `ALLOW` and a made-up key put in `UNCHECKED`, 3 tests
  fail (new open site, stale entry, `UNCHECKED` not empty).
* Neighbours: `test_mine_b_post_governance_refusal_msg`, `test_player_write_grant`, `test_nearby_write_adapter`,
  `test_usage_events_server_contract`: 25 tests, OK. `check_release_routes.py`: ok.
* Full suite, `tools/ci/contract_ratchet.py 303`: ran 7433, failures 241, errors 62, skipped 55; failing 303 vs ratchet 303
  (equal, as before; the 3 new tests pass and are not in the failing list).

Not done: nothing was blocked. Merchant writes, payment, Monopoly (territory check-in) and dice story play were skipped
by rule.

Security: no security finding in the calls read.
