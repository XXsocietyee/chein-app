# QA-1226 B: refused writes, blocked states and lost text

Branch `qa/1226-server-answers` (from `ui/batch-1222-b32` at `915faa21f`). Backend read: chengyin `master` at `58136441`
(read only). Everything here comes from reading the code. No server was called and no page changed.

Scope: only calls that write, and only what the app does after the answer. Routes, request fields and response fields
belong to the backend audit (`audit/server-calls-1226`).

## Refresh on batch 34 (2026-12-26, `c2c59fb381`)

F1 to F4 are repaired, and F5 on the path in use. The five sites left `KNOWN_OPEN`. Two entries went to `ALLOW`, because
the check looks only at the coordinator and cannot see a repair that sits elsewhere: `OrderLifecycleCoordinator.confirm`
(the dispatcher drops the lock) and `MessageActionCoordinator.settleRefusal` (a receipt read, as F4 below foretold).

## How the backend answers a refusal (applies to every finding)

* `GlobalExceptionHandler.java:143-161` turns a `ServiceException` into `AjaxResult.error(...)`, and `:217-251` does
  the same for any `RuntimeException`. The answer is **HTTP 200** with body `code` 500, or with the code the exception
  carries.
* `ErrorEnvelopeResponseAdvice.java` decorates every error body. `ErrorEnvelope.java:76-101` (`classify`) adds an
  `errorCode`: `BUSINESS_REJECTED`, `SOLD_OUT`, `ALREADY_REGISTERED`, `VALIDATION_FAILED`, `FORBIDDEN`, `NOT_FOUND`,
  `CONFLICT` and `RATE_LIMITED` for refusals. It adds `INTERNAL_ERROR` (the generic sentence) or
  `UPSTREAM_UNAVAILABLE` plus `retryable: true` for faults.
* So body code 500 on its own cannot tell a refusal from a fault, but **`errorCode` can**. The app reads `errorCode`
  in `Core/ClubGapClient.swift:128` and `MessagingReadFailure.errorCode`, but no owner branches on
  `BUSINESS_REJECTED` (`grep -rn BUSINESS_REJECTED App Core CheinUI` finds nothing).

## Findings (by severity)

### F1 (P1, ui-3 sign-up): a refused sign-up locks every sign-up until the app restarts

Status on batch 34: **repaired** by `6c5f3c7502`, `e3719a17b8` and `3a4acec781` (#1465). A refusal keeps the server's sentence, then the own
order list is read: no order for this request frees the sign-up, a found order is opened, a server fault or a failed
read stays unknown, with one button that checks the own orders again. Locks are kept per event, so another event is not held.

* App: `Core/RegistrationCoordinator.swift:290-305`. Every create error except a 409 quote conflict becomes
  `.outcomeUnknown` and the record stays. `RegistrationResponse` (`Core/RegistrationContracts.swift:305-320`) throws
  `RegistrationResponseFailure(code:message:)` for any body code other than 200, and `quoteConflictMessage`
  (`:357-371`) releases only code 409. After that, `confirm` stops at `:261` (`.intentAlreadySubmitted`) and
  `select` stops at `:207`. Records are kept per account for the whole app run, and sign-out or sign-in brings the
  lock back (`setAccount`, `:175-181`). The live coordinator is the single `retainedRegistration` in
  `App/AppSession.swift:1195`.
* Backend refusals that reach this path as HTTP 200:
  * `ApiRegistrationController.java:169-177`: `catch (Exception)` returns `AjaxResult.error(...)`, which is code 500.
    The messages come from `CmsRegistrationServiceImpl.java:2925` 票种已售罄, `:2941` 票种报名已截止 and `:2947`
    该场次已开始，不能再报名, plus the other checks in `validateAndGetTicket` (`:2900-2967`).
  * `ApiRegistrationController.java:155-158`: 请先完成报名信息提供的单独同意, code 500.
  * `RegistrationOrderCreateGateImpl.java:110`, `:125` and `:130` (codes 400) through `checkoutError` (`:554-564`).
* What the player sees: 「可能已报名，请先核对订单，勿重复提交」 (`App/RegistrationSheetView.swift:2265-2271`). The
  server's sentence (for example 票种已售罄) is never shown. The 报名 button stays blocked as 已提交报名. On **every
  other event** the sheet says 「另一场活动的报名还没完成」 (`App/RegistrationSheetView.swift:2250`,
  `Core/RegistrationUIFlow.swift:137-138`), until the app is restarted.
* Variant when the production registration grant is set (`RegistrationProductionService`, `registrationApproval`,
  nil by default in Release): `Core/RegistrationProduction.swift:200-213` writes a journal record and clears it only
  for the 409 quote conflict. The lock (`creationLock`, `:225-229`) then **survives a restart**, because the
  journal is `OperationDefaultsJournal`.
* Smallest repair (app, ui-3): decode `errorCode` in `RegistrationResponseFailure`. In the `confirm` catch (and in
  `RegistrationProduction.create`), a body refusal whose `errorCode` is a refusal (anything other than
  `INTERNAL_ERROR` or `UPSTREAM_UNAVAILABLE`, and without `retryable`) should release the record the way the
  409 path does and show `failure.message`. Keep the unknown state for faults. This is safe: the backend replays a
  known `requestId` and builds the order in one transaction (`RegistrationOrderServiceImpl.java:99-113`). Model:
  `MessagingReadFailure.isServerAnswer` plus the receipt check in PR #1310.

### F2 (P1, ui-3 orders): a refused cancel blocks cancel and refund of that order for good, also after a restart

Status on batch 34: **repaired** by `e09a1bebb3`, `1faef9cef2`, `51a03525ca` (#1465) and `aa00eab0f7` (#1516). A refused cancel or refund
is read back; an untouched order loses its lock, also a lock left from an earlier launch. The reason is kept.

* App: `Core/OrderLifecycleProduction.swift:350` reserves the order in `OrderLifecycleFileJournal` (`orders-v1.json`,
  `App/AppSession.swift:5227`) before the request is sent. `send` (`:313-317`) throws
  `OrderLifecycleFailure.response(code:message:)` for body code ≠ 200. `Core/OrderLifecycleCoordinator.swift:306-315`
  then finds the reservation and sets `.outcomeUnknown`. `OrderLifecycleJournaling` (`OrderLifecycleProduction.swift:76-80`)
  has **no way to clear** a reservation, and `reserve` (`:100`) refuses every later cancel, and a refund after a
  refused cancel. `attempt(orderID:)` (`OrderLifecycleCoordinator.swift:188-189`) reads the file on every start.
  Release turns cancel and cancel-refund on: `App/ReviewedPlayerWriteLeases.swift:1805`.
* Backend refusals (all reach the app as HTTP 200, code 500, because `ApiRegistrationController.java:383-385` catches
  everything):
  * `RegistrationCheckoutServiceImpl.java:279` 订单正在支付或已支付…, `:286` 该报名状态已变化,无法取消, and `:289`
    支付结果确认中，请稍后再试 (a "try again later" state).
  * `CmsRegistrationServiceImpl.java:3912` 已核销的报名不能取消, `:3915` 已完成支付，请从订单详情申请取消报名…, and
    `:3927`.
* What the player sees: 「结果未知。请勿重复提交，请刷新订单并确认状态。」 (`App/OrderLifecycleView.swift:525`). The
  cancel and refund buttons stay disabled (`:188`, `:519`) for that order on this device for good. The server's
  reason is not shown on the order.
* Smallest repair (app, ui-3): add `release(_:)` to `OrderLifecycleJournaling`. When the error is
  `OrderLifecycleFailure.response` with a refusal `errorCode` (see F1), release the reservation and show the message
  as a refused state. Keep the lock for faults and lost answers. A repeated cancel is harmless on the server (it
  answers 该报名状态已变化).

### F3 (P2, ui-3 waitlist): a refused waitlist join or cancel reads as "result unknown", and the reason is lost

Status on batch 34: **repaired** by `19a02ff1f2` (#1465): the refusal is an answer, its sentence is shown and the place is read again.

* App: `Core/RegistrationUIFlow.swift:573-575` (`mutateWaitlist`) sets `waitlistOutcomeUnknown = true` for every
  error. The Release lease service (`Core/RegistrationWaitlistLeaseService.swift:59-73`) passes the decoded
  `RegistrationResponseFailure` through (`Core/RegistrationWaitlist.swift:155`).
* Backend: `ClubWaitlistServiceImpl.java:784` `conflict()` gives HTTP 200, code 409, with for example `:91`
  票种报名已截止，不能加入候补, `:95` 当前仍有名额，请直接报名, `:97` 你已有该票种的有效报名 and `:100`
  你已在该票种候补队列中.
* What the player sees: 「操作结果未知。请先刷新候补状态，不要重复加入。」 The join and cancel buttons are off until
  刷新 (`App/RegistrationSheetView.swift:1532`), so there is a way round. 当前仍有名额，请直接报名 is never shown, so
  the player is not told to sign up directly.
* Smallest repair (app, ui-3): `catch let failure as RegistrationResponseFailure` → keep `waitlistOutcomeUnknown = false`,
  show `failure.message` and call `loadWaitlist()`. The production service already clears its journal for this case
  (`Core/RegistrationProduction.swift:297-301`).

### F4 (P1, ui-3 messages): QA-523 is still open on this branch

Status on batch 34: **repaired** by `8e1cf0602` (#1465, the work of #1310).

* PR #1310 (`8e1cf0602`, `d90fe0e4a`) is **not** merged into `ui/batch-1222-b32`.
  `Core/MessageActionCoordinator.swift:75` and `Core/IMExpandedCoordinator.swift:850` still give `.rejected` only
  for body codes 400/401/403/404, so a body code 500 refusal keeps the chat held. The repair in #1310 has been read
  and is the model for F1 to F3. Nothing new is needed here beyond merging it. When it lands, drop the two QA-523
  rows from `KNOWN_OPEN` in the new test. After #1310 the test also finds `MessageActionCoordinator.settleRefusal`:
  there, a failed receipt read correctly stays unknown, so add it to `ALLOW` with that reason.

### F5 (P3, ui-3 sign-up): a refused sign-up consent reads as a broken answer

Status on batch 34: **repaired** on the path in use by `6c5f3c7502` (#1465, `Core/RegistrationService.swift:104-108`). Open and not reachable
today: the consent of `Core/RegistrationProduction.swift:165-167`, used only with a production registration grant, which
no Release composition sets.

* App: `Core/RegistrationService.swift:91-103` (`agreeToActivitySignup`) and `Core/RegistrationProduction.swift:164`
  map any body code other than 200 to `APIError.malformedResponse`, which drops the code and the message. The
  player can try again, but sees no reason. Repair (app): throw `RegistrationResponseFailure` as `execute` does.

## Suspicions (not proven by reading)

* Club chat entry (`Core/ClubChatService.swift:92-97`): after the request is sent, any error, including a body
  refusal, becomes `.unknown`. Entering again is possible (`canEnter`), so at most P3.
* Community posts (`Core/SquareWorkspaceService.swift:34`): a refusal becomes `.rejected(code)`, which is correct,
  but `msg` is dropped. I did not follow whether the editor keeps the typed draft after `.rejected`.
* The 29 `UNCHECKED` owners in the new test (clubs, club refunds, bundles, IM media recovery, team meeting, invoice
  launch, merchant onboarding) have the same shape: a catch that sets outcome-unknown with no general refusal branch.
  Some of them may have the refusal already removed by their service (as `ParticipantService` does). Not read.
* With the production registration grant on, F1 survives a restart (see F1). I did not check whether any Release
  composition sets `registrationApproval`. `AppSession(composition:)` passes nil.

## Write calls checked

| Area | Write call (app owner) | Refusal in body handled? | Result |
|---|---|---|---|
| sign-up | `registration/create` (`RegistrationCoordinator.confirm`) | 409 only | **F1** |
| sign-up | `compliance/consents` sign-up consent (`RegistrationService.agreeToActivitySignup`) | becomes malformed | **F5** |
| sign-up | participant create (`ParticipantCoordinator.confirm`) | yes, `ParticipantWriteError.rejected` | ok |
| cancel | `registration/cancel`, `cancel-refund` (`OrderLifecycleCoordinator.confirm`) | no, reservation kept | **F2** |
| waitlist | `club/event-ops/waitlist/join`, `cancel` (`RegistrationUIFlow.mutateWaitlist`) | no | **F3** |
| chats | `im/send` text (`MessageActionCoordinator.dispatch`) | 400-404 only; fixed in #1310 | **F4** |
| chats | `im/send` media (`IMExpandedCoordinator.dispatch`) | 400-404 only; fixed in #1310 | **F4** |
| chats | `club/chat` entry (`ClubChatCoordinator.enter`) | unknown, retry allowed | suspicion |
| posts | community post create, publish, location (`SquareWorkspaceService`) | yes, `.rejected(code)` | ok (message dropped) |
| clubs | `club/join-requests/apply` and the other ClubGap calls (`ClubGapClient.reply`) | yes, keeps code, msg and `errorCode` | ok (good model) |
| play | chapter unlock (`PlayExperienceCoordinator.unlockChapter`) | yes, `PlayExperienceError.rejected` | ok |
| profile | profile save (`ProfileEditCoordinator.save`) | yes | ok |
| social | social actions (`SocialActionCoordinator.confirm`) | yes | ok |
| theme editor | topic draft save (QA-515 repair, `CheinDataL18TopicSendLive`) | repair read, not audited again | not re-checked |

Not checked (time, or out of scope): publishing and the theme editor beyond QA-515; check-in (`registration/scan_qr_code*`,
`roam/territory/checkin`, `im/channel/checkin`); settings writes; club management, operations and owner refunds;
merchant writes; team meeting; external-game submissions; the 29 `UNCHECKED` owners. Skipped by rule: payment
(`registration/pay*`, `RegistrationPayFlow`), dice story play, Monopoly, Mist and Orienteering.

Double sending after a timeout (point 5): `registration/create` sends a `requestId` and the backend replays it
(`RegistrationOrderServiceImpl.java:99-108`). A cancel sent twice is refused the second time (该报名状态已变化). A
waitlist join sent twice is refused by `ClubWaitlistServiceImpl.java:100` and `:113`. No double storage found in the
calls checked.

## The test

`Tests/ContractChecks/test_qa1226_body_refusal_writes.py` (unittest; found by `tools/ci/contract_ratchet.py`). It
finds every Release `*Coordinator.swift` or `*Flow.swift` `catch` that sets an outcome-unknown lock. Each such site
must branch on a body refusal in general (`isServerAnswer`, `errorCode`, `BUSINESS_REJECTED`,
`catch X.rejected(...)`, or a typed refusal catch with no `where`), or be listed:

* `ALLOW`: 3 entries, each with a reason;
* `KNOWN_OPEN`: F1, F2, F3 and the two QA-523 sites;
* `UNCHECKED`: 29 sites found but not read (a baseline, not a verdict).

All lists may only get shorter: a stale entry fails the test.

Results on this branch:

* `python3 -B -m unittest Tests/ContractChecks/test_qa1226_body_refusal_writes.py`: 5 tests, OK.
* Negative check: a made-up owner with `catch ... where code == 409 { .rejected } catch { .outcomeUnknown }` is
  reported as open.
* With the two coordinators taken from PR #1310, both QA-523 `dispatch` sites pass.
* Neighbouring tests: `test_mine_b_post_governance_refusal_msg`, `test_player_write_grant`, `test_nearby_write_adapter`
  and `test_usage_events_server_contract` ran 25 tests, OK. `check_release_routes.py` is ok.
* Full suite with `tools/ci/contract_ratchet.py 303`: 7430 run, 241 failures, 62 errors (303, equal to the ratchet).
  The new test is not among them.

## For the backend audit

* `POST /api/registration/cancel` (`ApiRegistrationController.java:383-385`) catches `RegistrationCheckoutException`
  as a plain `Exception`. Its 409 and 503 codes and its `errorCode` (for example `XPAY_PAYMENT_IN_PROGRESS`) reach the
  app as code 500.

Security: no security finding in the calls read.
