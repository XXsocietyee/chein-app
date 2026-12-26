# QA-1226 F: the unread write owners and the rest of the writes

Branch `qa/1226-server-answers-2` (from `qa/1226-server-answers` at `6e4b8b8b9`). Backend read: chengyin `master` at
`dd23c16e` (read only; four commits after the first report's `58136441`, none in the services read here except
`ImServiceImpl`, see below). Everything comes from reading code. No server was called and no page changed.

Read this after `docs/qa/qa-1226-server-answers.md` (how the backend answers a refusal: HTTP 200, body `code` 500 or
the exception's code, plus `errorCode`). Finding numbers go on from F6.

## 1. F1 and F2 on the native pages (answer first)

### F1 (refused sign-up): yes, the native sign-up page uses the faulty coordinator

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
