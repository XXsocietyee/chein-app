# G2-behaviour — journey behaviour-bug hunt (2026-11-30)

Branch `parity/g2-behaviour` from `origin/ui/combined-r7` (f2dec317e). Source of truth: XXsocietyee/chengyin `master`
(`chengyinhub-xcx/` MP, `chengyinhub-admin/.../controller/api/` backend).

Method: each journey (first launch → guest browse → login → route browse → buy → ticket → team → play → leave → kill/relaunch →
resume → finish → badge → refund; club join / check-in; merchant verification) was traced in the MP (onLoad/onShow/onHide/onUnload,
API, fields, states) and in the app, then checked against the backend controller. Only findings confirmed by reading both sides are
listed. No Swift toolchain here: fixes were kept small, declarations were read before use, and unit tests were added next to existing ones.

## Findings

| # | Item | MP evidence | App evidence | Backend evidence | Verdict | Fix commit |
|---|------|-------------|--------------|------------------|---------|------------|
| 1 | Re-entering the play page (back from store / Home → 继续) rewinds a live run clock to its last pause or 00:00 | `pages/play/index.js:1281` `_restoreRunSession` returns early while `_runStarted` | `Core/PlayExperienceCoordinator.swift` `reconcileRun` called `clock.restore` unconditionally | `ApiPlayRunSessionController` | BUG → fixed (Core; test `PlayModeLifecycleTests.testRestoreOnPageReentryKeepsLiveRunClockRunning`) | cfd47abda |
| 2 | Official route list reloads (skeleton flash, scroll lost, offline → error screen) every time you pop back from a route; overlapping retry/refresh could race | `subpackageRoam/official-routes/index.js:13` loads in `onLoad` only, `_seq` guard | `App/OfficialRouteViews.swift` `.task { await load() }` | `GET /api/preset/route/list` | BUG → fixed (load once unless still loading; sequence guard) | cfd47abda |
| 3 | SMS resend countdown frozen at "60s"; button stays disabled until the user types | n/a (MP has WeChat login only); backend 60 s limit | `App/AuthChannelView.swift` `TimelineView` read a stored `Int` | `ApiLoginController.java:496` | BUG → fixed (remaining derived from `context.date` via `AuthChannelCoordinator.smsCooldownRemaining(until:now:)`; test `AuthChannelSMSCooldownClockTests`) | 32c371f24 |
| 4 | Ticket pass: one failed 30 s background re-read replaces the on-screen QR with an error page (venue with weak signal) | `subpackageMember/signup/index.js:386-415` `keepOld` keeps the old code on silent-refresh failure | `App/TicketPassSheet.swift` `load()` catch | `api/registration/list` | BUG → fixed (keep loaded pass; next tick retries) | 32c371f24 |
| 5 | Wallet shows every ticket 2–3× once a lane has ≥10 registrations | `subpackageMember/signup/index.js:303-308` dedupes by registration id | `Core/TicketWalletService.swift` `list(lane:)` appended each page | `RegistrationQueryApplication.java:449-451` `//startPage()` — unpaged, full `total` | BUG → fixed (first row per id; stop when a page adds nothing; test `TicketWalletTests.testUnpagedBackendTableIsNotRepeatedAcrossPages`) | 3772d7aca |
| 6 | Merchant scans a dynamic (`v1.`) ticket needing a chapter/station choice → plain "rejected", no picker; ticket unredeemable from the app | `pages/merchant/index/index.js:1482-1489` opens picker for any scan route | `Core/MerchantRedemptionContext.swift` read choice flags for `.legacyTicket` only | `RegistrationRedemptionApplication.java:670-690` (`scanDynamicCode` → `scanQrCode`), `:102-110` follow-ups resolve `v1.` codes | BUG → fixed (test `testDynamicCodeChapterChoiceOpensPickerAndFollowUpSendsSameCode`) | 9e3217e35 |
| 7 | A redemption that committed but failed post-commit (award) is shown as rejected and the redemption lock is released → re-scan / customer turned away | `utils/merchant-verification.js:60-80` (M-02): 500 is "not redeemed" only with `data.notRedeemed=true` (or 该订单已核销), else unknown | `MerchantRedemptionResult` mapped every non-200 to `.failed` | `RegistrationRedemptionApplication.java:1030-1063` | BUG → fixed for ticket/group kinds (throws `.unknown`, lock kept; test `testAmbiguousTicket500IsUnknownButMarkedRefusalIsFailed`). Coupon 500 kept as `.failed` (existing contract test) — see owner list | 9e3217e35 |
| 8 | Coupon redemption sent without `scope=MERCHANT` → a club-owner-and-merchant redeems under the club identity | `pages/merchant/index/index.js:1471` | `MerchantRedemptionContext.request` | `ApiCouponController.java:633-647` | BUG → fixed (test `testCouponRedemptionActsForMerchant`; K60 coupon contract test updated) | 9e3217e35 |
| 9 | After paying in WeChat the pay row usually sticks on "Checking payment…" (paid flag only lands after the WeChat server callback); no `onSettled`, no "View ticket" | `utils/checkout/payment-verifier.js` (1.5 s interval, 20 s window) used by `baoming.js:1582`, `scene-member-order-detail/index.js:749` | `App/RegistrationAppPayRows.swift` single read after provider return | `ApiRegistrationController.java:400` reads DB only | BUG → fixed (`RegistrationAppPayResolver.pollAfterProvider`; tests in `RegistrationAppPayTests`) | c059df6d5 |
| 10 | Club application message: 60-char message with trailing newline / emoji wrongly "too long"; trailing whitespace stored | `pages/club/detail/index.js:500-505` trim + `Array.from`; `:2574` sends trimmed | `Core/ClubActionContracts.swift` untrimmed UTF-16 count; `App/ClubActionPanel.swift` sent untrimmed | `ApiClubController.java:966-969` trimmed `codePointCount` | BUG → fixed (test updated: `testCodePointBoundOnTrimmedTextMatchesMPAndBackendAndTextNotTruncated`) | c88f0d399 |
| 11 | Wrong/expired SMS code shows generic "请求未被接受…" | n/a (no MP phone login) | `Core/AuthChannelService.swift` → `.businessCode` → `.rejected` | `ApiLoginController.java:519-521` `error("验证码错误或已过期")` | BUG → fixed (`AuthChannelError.codeRejected`, key `auth.channels.codeRejected` zh/en; frozen-account etc. stay generic; test `testPhoneLoginWrongOrExpiredCodeIsTypedButOtherBusinessErrorsStayGeneric`) | 7defe8087 |
| 12 | Pinned club-notice read marks carry over to the next account on the same phone | `pages/shezhi/shezhi.js:313` → `utils/roam-player-memory.js:198-267` `clearStorageForLogout` | `App/ClubCommunityViews.swift` `cy_club_notice_read_<id>` in `UserDefaults.standard`, never cleared | — | BUG → fixed (`ClubPinnedNoticeReads.clearAll()` on logout; AppUnitTest `ClubPinnedNoticeReadsLogoutTests`) | 94e4ed4e7 |
| 13 | Pay button hidden for good on order detail after one failed/unknown pay attempt | `utils/checkout/checkout-workflow.js:124-127,215-218` return to idle on failure | `Core/RegistrationPayFlow.swift:274` single-shot fence; `App/RegistrationPaySection.swift:377` `isLocked` | `ApiRegistrationController.java:275` `/pay/app` → `retryPayment` | GATED-owner (deliberate money fail-closed fence; not loosened here) | — |
| 14 | Bundle refund progress calls `GET api/free-explore/bundle/order/refund`, which the backend does not expose | MP only uses `/order/refund-quote` (`subpackageMember/free-explore/index.js:217`) | `Core/BundleRefundClient.swift:79`; `BundleRefundProgressView` is not mounted anywhere; apply gated `allowsRefundApply=false` | `ApiFreeExploreBundleController.java:32-125` (no `/order/refund`) | BLOCKED-backend (unmounted; no user impact today) | — |
| 15 | Refund re-apply after a rejected application | `utils/order-status.js:155` allows re-apply | `Core/OrderLifecycleCoordinator.swift:258` requires `refundApplication == nil` | second application acceptance not confirmed | PARTIAL (unverified; owner/backend to confirm) | — |
| 16 | Price/fen→yuan formatting across payout, aftercare, marketing, pass offer, invoice | various `toFixed(2)` | `Core/PayoutReceiverClient.swift:357`, `Core/MerchantAftercareParity.swift:136`, `Core/G6MarketingReads.swift:198`, `App/PlayerJourneyPromoBinding.swift:75`, `Core/TopicPricingXcx.swift:97` | — | OK (integer-cent or Decimal rounding, sign handled) | — |
| 17 | Date/time formatting time zones (non-ISO `DateFormatter` without explicit zone) | base.js `timeText` uses phone local time | `App/InvoiceLaunchPresentation.swift:266-288` parses and formats in device zone (wall clock preserved) | — | OK | — |
| 18 | Logout/account switch: coordinators, session gate, IM/play/project caches, search history, merchant inbox marks | `clearStorageForLogout` | `App/AppSession.swift` `logout()` / expiry paths, generation fences | — | OK (only #12 leaked) | — |
| 19 | Route detail endpoint/params/not-found/share; team join double-submit & account checks; run-session save/clear form fields | `pages/play`, `subpackageRoam/official-route` | `Core/TeamCoordinator`, `OfficialRouteDetailView` | `ApiPlayRunSessionController` | OK | — |

## for G1 (game-view files — recorded, not edited)

| # | File | Bug | MP evidence | Suggested fix |
|---|------|-----|-------------|---------------|
| G1-a | `App/PlayExperienceView.swift` (scenePhase declared at :108, unused) | A running run is never checkpointed on background, leaving the page, or app kill — only manual pause/end write the paused record. After an eviction the run restarts at 00:00 and Home's 继续游戏 card does not list it | `pages/play/index.js:1164-1185` onHide and `:1131-1153` onUnload call `_persistRunSession` (`utils/play-run-session.js:127`, `/api/play/run-session/save`) | Add a Core `checkpointRun(now:savedAt:)` (writes the same `PlayPausedSnapshot` + server save without changing the clock phase) and call it on `scenePhase == .background` and on disappear. Safe now that #1 keeps a live clock on restore |
| G1-b | `App/PlayRuntimeGapProduction.swift:39-44` (`clearRunSessionOnFinish`), `App/PlayRuntimeGapViews.swift:115` | Finishing only sends the server tombstone; the coordinator clock keeps running and the local paused record survives, so Home shows 继续游戏 · 已进行 N 分钟 for a finished route and the Live Activity keeps counting | `pages/play/index.js:1286-1294` clears local + server when all stops are done | On completion call the existing `PlayExperienceCoordinator.endRun(now:savedAt:)` (ends the clock, writes the local tombstone, dispatches the remote clear) instead of / before the raw clear |
| G1-c | `App/PlayExperienceView.swift:237,1010,1036,1043,1164,1171` | Run clock uses `ProcessInfo.systemUptime`, which stops while the phone sleeps → walking with the phone locked under-counts elapsed time (finish time, rank, Live Activity) | `utils/play-ui-contract.js:76` wall-clock `Date.now`; `pages/play/index.js:1177` keeps counting in background | Pass a sleep-inclusive monotonic source (e.g. `clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)` / `ContinuousClock`) through one helper |

## Counts

- BUG fixed: 12 (#1–#12)
- GATED-owner: 1 (#13)
- BLOCKED-backend: 1 (#14)
- PARTIAL: 1 (#15)
- OK: 4 rows (#16–#19)
- MISSING / MISSING-PAGE: 0
- for G1: 3

## Owner decisions needed

1. **Pay retry fence (#13):** allow "pay again" on order detail after a definite `.rejected` / network failure (MP returns to idle; backend `/pay/app` reuses the registration via `retryPayment`), or keep the single-shot fence. Code change is small in `RegistrationPayModel` once approved.
2. **Coupon 500 classification (#7):** MP treats any coupon 500 as "result pending, do not re-redeem". The app keeps showing it as a refusal (existing contract test `K60CouponManagementContractTests`). Confirm whether coupon verification can fail after commit before switching it to unknown.
3. **Bundle refund progress (#14):** backend has no `GET /api/free-explore/bundle/order/refund`; either add the endpoint or remove the dormant client before mounting `BundleRefundProgressView`.
4. **Refund re-apply (#15):** confirm the backend accepts a second refund application after a rejection, then relax `OrderLifecycleCoordinator.swift:258`.

## Checks run

- `python3 tools/check_scaffold.py` — PASS (5531 Swift files, 22801 bilingual keys, project equivalence).
- `python3 Tests/ContractChecks/test_registration_app_pay_channel.py` — OK.
- `python3 tools/check_appsession_ratchet.py` — PASS.
- No Swift toolchain in this environment: Core/App unit tests were written but not executed.

STATUS: PARTIAL - 12 journey bugs fixed with unit tests (play re-entry clock, payment polling, wallet dupes, merchant dynamic-code choice/unknown/scope, SMS countdown & copy, ticket pass keepOld, club message, notice reads, route list reload); 3 G1 play-lifecycle bugs and 4 owner decisions recorded; Swift tests not run here.
