# G8 pages: wallet-orders (票夹 · 优惠券 · 通行证 · 我的订单 · 订单详情)

MP = `/home/user/chengyin/chengyinhub-xcx` @ origin/feature/wave2-integrated-1130 (read-only). App = this worktree.
Short paths: `SU` = `subpackageMember/signup/index`, `CW` = `subpackageMember/components/cy/scene-game-coupon-wallet/index`,
`PS` = `subpackageMember/market/passes/index`, `OH` = `subpackageMember/components/cy/scene-member-order-history/index`,
`OD` = `subpackageMember/components/cy/scene-member-order-detail/index`, `OS` = `utils/order-status.js`.

## How the 票夹 candidates were mapped

What a player reaches from 我的 (MP `subpackageMember/components/cy/profile`):

| MP entry on 我的 | MP target | App entry | App screen |
|---|---|---|---|
| 「票夹」button beside the main CTA (profile/index.wxml:108-112, `goSignup` index.js:1712) | **`subpackageMember/signup/index`**, nav title 票夹 (SU.json) | 我的 → ticket card / passport `onOpenTickets` (AccountView.swift:58,276) | `TicketPassSheet` (pass sheet, App/TicketPassSheet.swift), whose 全部票券 hands off to `TicketWalletView` (AccountView.swift:189). Deep link `subpackageMember/signup/index` → `SessionTicketWalletHost` → `TicketWalletView` (MPReviewedPageScreen.swift:941-945) |
| 「我的优惠券」benefit tile (profile/index.wxml:536, `goCoupon` index.js:2318) | `subpackageMember/coupon-wallet/index` → `cy-scene-deep-link scene-id="game-coupon-wallet"` → `scene-game-coupon-wallet` (title 优惠券, utils/scene-registry.js:49) | 我的 coupon entry; link `subpackageMember/coupon-wallet/index` | `AccountCollectionCouponsView` (MPReviewedPageScreen.swift:992-998) |
| 「通行证与礼品」cell (profile/index.wxml:240, `goPasses` index.js:2315) | `subpackageMember/market/passes/index` (title 通行证) | 我的 › 通行证与礼品 (MPParityAccountLinks.swift) | `PassMarketView` (App/PassMarketViews.swift:195) |

So **票夹 = MP `signup/index`**: the MP comment at signup/index.wxml:27 says the old 票夹/优惠券 tab was removed and coupons
moved out (2026-07-31), and P-48 (profile/order-preview.js:43) says the entry code is shown 「在订单/票夹里」. The coupon
wallet and passes are separate pages, compared below as their own screens.
`BundleWalletView.swift` is **not** the 票夹: it is the per-order bundle entitlement list (T-06, needs backend B-04) and
has no MP counterpart on 我的; `E1TicketCard.swift` is the ticket card used inside `TicketWalletDetailView` (the detail a
wallet row pushes), not the wallet page. Neither was changed.

The MP 票夹 is one page that shows one big card at a time (deck, swipe to change, tap to flip to the entry code). The app
splits the same thing into the pass sheet (one card, horizontal pager, code on the card) and the full list it hands off
to. Both are compared against SU; the pass sheet is what 我的 opens, so most fixes land there.

## 票夹 (subpackageMember/signup/index → App/TicketPassSheet.swift, App/TicketWalletView.swift)

Look/theme: no look; platform `theme-dark` (SU.wxml:4, full-bleed blurred cover of the current ticket behind it). App
`.themeDomain(.player)` (TicketPassSheet.swift:101) on system grouped background (CYColor.bgPage, :64).

| MP | App | verdict |
|---|---|---|
| Page via `navigateTo`, custom overlay nav, page title 票夹 (SU.json, SU.wxml:15,21) | Sheet with inline title `ticketWallet.title` 票夹 + 关闭 (TicketPassSheet.swift:66-72); deep link pushes the list with `cyPageTitle("ticketWallet.title")` (TicketWalletView.swift:123) | NATIVE-EQUIVALENT: a pass is presented as a sheet like Wallet's pass view; 关闭 = MP back |
| Nav right「+」去探索主题 → switchTab 首页 (SU.wxml:23) | Toolbar `+`「去探索主题」closes and selects 首页 (TicketPassSheet.swift:73-79); list already had it (TicketWalletView.swift:128-133) | FIX fixed: pass sheet had no 去探索 |
| Nav own avatar → 我的 (SU.wxml:24) | Sheet is opened from 我的; 关闭 returns there (TicketPassSheet.swift:68-71) | NATIVE-EQUIVALENT: dismissing the sheet is the way back to 我的 |
| Focus loading 正在定位原报名凭证 skeleton (SU.wxml:33-35) | `ticketWallet.focus.resolvingLabel` progress (TicketWalletView.swift:231) | SAME |
| Focus missing 未定位到原报名凭证 + sub + 重试 (SU.wxml:36-38) | `ticketWallet.focus.missing` / `.retry` state (TicketWalletView.swift:235-239) | SAME |
| Loading ticket skeleton「正在加载我的票」(SU.wxml:39-41) | `CYSkeleton(.ticket, "ticketPass.loading")` now 正在加载我的票 (TicketPassSheet.swift:113; list TicketWalletView.swift:46) | FIX fixed: was 正在打开票券 / 加载中… |
| Error 票夹没能打开 + reason + 重试 (SU.wxml:42-45) | `ticketWallet.parity.error.title` + 重试 (TicketPassSheet.swift:194-201); list uses the same title + reason (TicketWalletView.swift:49-52) | FIX fixed: sheet said 出错了 / 过一会儿再试一次 |
| Signed out 登录后查看票夹 + 登录, no sub (SU.wxml:47-49) | `ticketWallet.issue.login` + 登录, no description (TicketPassSheet.swift:177-192) | FIX fixed: was 登录后查看票券 + an extra sentence |
| Empty 还没有票 + 去探索 → 首页 (SU.wxml:50-52) | `ticketWallet.empty` + `ticketWallet.emptyExplore` 去探索 → 首页; outside the root TabView it keeps 查看全部票券 (TicketPassSheet.swift:209-225) | FIX fixed: button was 查看全部票券 |
| Only usable tickets, usable first by usableUntil, upcoming after (SU index.js:865-883) | `ticketWallet().walletUsable` (TicketPassSheet.swift:280), `CYPassCardPick` (:11-16) | SAME |
| One card at a time, swipe to change (deck, SU.wxml:55-60) | `StackedPassHorizontalPager` + 「x / n」position (TicketPassSheet.swift:127-136) | NATIVE-EQUIVALENT: paged TabView-style pager instead of the page-curl deck; the position line is the native page indicator |
| Card face: cover image, else route illustration (SU.wxml:66-68) | `E1CoverArt` with `cover-route` fallback (TicketPassSheet.swift:337-341) | SAME |
| Card face title wTitle (SU.wxml:65) | `TicketWalletTitle` (TicketPassSheet.swift:357-364) | SAME |
| Card face sub `类型 · 剩 N 天 / 今天过期` or session `M月D日 HH:mm · 地点`, `· 已核销 x/y 家`, `· N 大 M 小同享` (SU index.js:822-839) | `TicketWalletSubline(ticket:typeKey:)` (TicketPassSheet.swift:348) | FIX fixed: sheet drew 日期 / 地点 rows with icons instead of the MP sub line |
| Card tag M月D日开始 / 退款中 / 已通关 / 未通关 (SU index.js:834-836) | `TicketWalletCardTag` (TicketPassSheet.swift:350) | FIX fixed: tag was missing on the pass |
| Card carries no status word (SU.wxml:57-58) | No status on the face (TicketPassSheet.swift:345) | SAME |
| Tap flips to the back: title, entry code (cy-dot-qr, `/api/verify/dyncode/issue`) (SU.wxml:73-81) | Code tile always on the pass, `VerificationCodeView` (TicketPassSheet.swift:368-376) | NATIVE-EQUIVALENT: Wallet-style pass shows the code without a flip; same approval-gated code |
| Back: 生成中… / 重新生成 (SU.wxml:78-80) | `VerificationCodeView` own loading / retry | SAME |
| Back under code: only wExpiry「N 天内过期」/「今天过期」, nothing otherwise, none when cleared/upcoming (SU.wxml:82, utils/ticket-expiry.js) | `hint` for ready = `passExpiryText(usableUntil ?? endDate)`, empty hides the line (TicketPassSheet.swift:376,406-410) | FIX fixed: was the app-only 到场出示，无需截图。 |
| Cleared ticket shows no code (SU.wxml:75) | `clearedFlag != true` gate (TicketPassSheet.swift:371) | SAME |
| Locked (upcoming / refunding) card grey, not tappable, no code (SU.wxml:59-60,73) | Locked never leads; no code when `isWalletLocked` (TicketPassSheet.swift:13,371) | SAME |
| 「我的队伍 title n/m」row for the current ticket (SU.wxml:91-101) | Team row in the ticket detail (`TicketWalletTeamEntrySection`, TicketWalletDetailView.swift:78) | FIX blocked: needs a per-ticket team read on the pass (Team lane owns `TeamCoordinator`/Team* views); reachable one tap away via 票券详情与退改 |
| Bottom 开始游戏 / 查看记录 with play glyph (SU.wxml:103-106) | Same button under the pass (TicketPassSheet.swift:143-155) | SAME |
| One lane failing: other lane's tickets stay, no red block (SU index.js:556,616) | Note under the pass now uses the MP lane strings 路线票加载失败 / 活动票加载失败 (TicketPassSheet.swift:156-161) | FIX fixed: was app-only 部分票券没能读取… |
| Seat companion tickets 同伴席位 (SU index.js:318-321) | `TicketWalletCompanionCard` rows in the list (TicketWalletView.swift:105-112) | SAME |
| Pull refresh / show refresh (SU index.js onShow) | `.refreshable` + overflow 刷新票券 (TicketPassSheet.swift:167,256-260) | NATIVE-EQUIVALENT: pull-to-refresh |
| — | Overflow 切换票券 / 票券详情与退改 / 全部票券 (TicketPassSheet.swift:236-266) | NATIVE-EQUIVALENT: menu = non-gesture path for the swipe; detail holds refund (MP order detail) |
| — | Add to Apple Wallet (TicketPassSheet.swift:141) | NATIVE-EQUIVALENT: iOS-only pass export, hidden until a signed pass exists |
| Brightness for scanning (none) | `cyBrightnessBoost` while ready (TicketPassSheet.swift:326) | NATIVE-EQUIVALENT: Wallet behaviour for a code |

## 优惠券 (subpackageMember/coupon-wallet/index → scene-game-coupon-wallet → App/AccountCollectionCouponsView.swift)

Look/theme: no look; platform `theme-dark` (coupon-wallet/index.wxml:1). App `.cyDomainScreen(.player)` (AccountCollectionCouponsView.swift:94).

| MP | App | verdict |
|---|---|---|
| Title 优惠券 (scene-registry.js:49) | `accountCollection.coupons.title` 优惠券 (AccountCollectionCouponsView.swift:95) | SAME |
| Chip tabs 全部 / 待使用 / 已使用 / 已过期 (CW.js:75, CW.wxml:2) | Menu Picker, same four in order (AccountCollectionCouponsView.swift:39-49) | NATIVE-EQUIVALENT: filter menu instead of a pill row |
| Signed out 登录后查看我的优惠券 + 登录 (CW.wxml:3) | `accountCollection.coupon.signIn` + 登录 (AccountCollectionComponents.swift:129,155-158) | SAME |
| 403 当前身份不能查看这些优惠券 + 重试 (CW.wxml:4, CW.js:140-141) | `.forbidden` → `accountCollection.coupon.permission` + 重试 (Core/AccountCollectionContracts.swift:192-199, AccountCollectionComponents.swift:130-131) | FIX fixed: 403 fell into the generic failure |
| Loading card skeleton ×3 (CW.wxml:5) | `CYSkeleton(.card)` (AccountCollectionCouponsView.swift:52) | SAME |
| Error 优惠券暂时没能打开 + reason + 重试 (CW.wxml:6, CW.js:147,154,156) | `accountCollection.coupon.errorTitle` + network/malformed/server detail + 重试 (AccountCollectionComponents.swift:113-127) | SAME |
| Empty 这里还没有优惠券 / filtered 当前筛选暂无优惠券 (CW.wxml:7) | `coupons.empty` / `coupons.filteredEmpty` (AccountCollectionCouponsView.swift:63-68) | SAME |
| Card head: name (fallback 优惠券) + status badge 待使用/已使用/已过期/已失效/状态待确认 (CW.wxml:10, CW.js:54-60) | `AccountCollectionCouponRow` head + `AccountCollectionCouponBadge` (AccountCollectionCouponsView.swift:172-178, AccountCollectionComponents.swift:172-186) | SAME |
| Badge colour info for 待使用, danger for 已失效 (CW.js:60) | `OrderStatusChip(emphasized: unused)` (AccountCollectionComponents.swift:184) | NATIVE-EQUIVALENT: emphasis on usable; 已失效 uses the xmark glyph |
| Description line (CW.wxml:11) | `displayDescription` (AccountCollectionCouponsView.swift:179-182) | SAME |
| Shop address + 导航 (CW.wxml:12-15) | Shop line + 导航 button (AccountCollectionCouponsView.swift:184-189, 229-276) | SAME |
| Date line「X 起可用 · 有效期至 Y」/「有效期至 Y」/「该券已被平台手动失效」, unknown end — (CW.js:48-50) | 还没到可用时间 + 起可用 row; 有效期至 row; invalid hint (AccountCollectionCouponsView.swift:190-205) | NATIVE-EQUIVALENT: the one MP date line is split into labeled rows; same facts |
| Foot action 出示核销码 / 查看可用时间 (CW.wxml:16) | `couponCode.show` / `viewAvailability` footer (AccountCollectionCouponsView.swift:206-211) | SAME |
| Tap unused → QR coupon page; others not tappable (CW.js:168-173) | Unused → code view; others → read-only detail (AccountCollectionCouponsView.swift:74-84) | NATIVE-EQUIVALENT: non-usable rows open a read-only detail instead of being dead |
| List shown on return without skeleton flash (CW.js:105) | `scheduleListIfNeeded` keeps rows (AccountCollectionCouponsView.swift:111-119) | SAME |
| `myrecvlist` keyword '' (no search UI) (CW.js:144) | `.searchable` 搜索优惠券 sending the keyword (AccountCollectionCouponsView.swift:97-101) | FIX blocked: owner — shipped app-only search (same GATED-owner precedent as the Settings extra rows); removing a feature is a product call |
| — | Toolbar 刷新 + pull to refresh (AccountCollectionCouponsView.swift:102-109,121-124) | NATIVE-EQUIVALENT |
| Card float-in motion (CW.js:160) | List insertion animation (system) | NATIVE-EQUIVALENT |

## 通行证 (subpackageMember/market/passes/index → App/PassMarketViews.swift)

Look/theme: no look; platform `theme-dark` (PS.wxml:2). App `.cyPushedChrome(domain: .player)` (PassMarketViews.swift:263).

| MP | App | verdict |
|---|---|---|
| Title 通行证, cy-page-title (PS.wxml:8) | `cyPageTitle("mp.pass.title")` 通行证 (PassMarketViews.swift:264) | SAME |
| Points card 积分 {n} + 积分记录 › (PS.wxml:11-14) | Balance row 积分 / number / 积分记录 (PassMarketViews.swift:282-300) | SAME |
| Chip tabs 可购买 / 我的订单 / 礼品 (PS.js:12-14) | Segmented picker same three (PassMarketViews.swift:221-232) | NATIVE-EQUIVALENT: segmented control |
| Loading list skeleton (PS.wxml:16) | `CYSkeleton(.card)` (PassMarketViews.swift:236-241) | SAME |
| Error 加载失败 + 重试 (PS.wxml:17) | `mp.common.loadFailed` + 重试 (PassMarketViews.swift:243-250) | SAME |
| Quiet refresh failure toast 刷新失败，稍后再试 (PS.js:151) | `CYOfflineStrip` (PassMarketViews.swift:233-235) | NATIVE-EQUIVALENT: inline offline strip instead of a toast |
| Member card 通行证 + side text (有效期至 / plans / N 个主题全部可玩) (PS.wxml:20-24, PS.js:84-85) | `mp.pass.member` + `.until` / plans / `.count` (PassMarketViews.swift:356-368) | SAME |
| Empty 暂无在售通行证 (PS.wxml:25) | `mp.pass.empty.shop` (PassMarketViews.swift:323-324) | SAME |
| Product card kind · city / name / validity / 含 N 个作品 · seats / price (PS.wxml:26-38) | `PassProductCardView` (PassMarketViews.swift:486-540) | SAME |
| Rows 游戏主题库 (member on) / 兑换码 (redeem on) (PS.wxml:41-51) | `mp.pass.library` / `mp.pass.redeem` rows (PassMarketViews.swift:343-351) | SAME |
| Orders/gifts need login 登录后查看自己的订单和礼品 (PS.js:174) | `signInPrompt` + 登录 (PassMarketViews.swift:267-279) | SAME |
| Orders empty 还没有通行证订单 (PS.wxml:53) | `mp.pass.empty.orders` (PassMarketViews.swift:377-378) | SAME |
| Pass order row name / refund-or-state / amount / time, tap → pass-order (PS.wxml:54-65) | City-pass order rows (PassMarketViews.swift:393-412) | SAME |
| Member order rows name / state / amount / time (PS.wxml:66-77) | Rows (PassMarketViews.swift:425-440) | SAME |
| Gifts empty 还没有礼品记录; 我送出的 / 我领取的 groups (PS.wxml:80-98) | `mp.pass.empty.gifts`, `gift.sent` / `gift.received` sections (PassMarketViews.swift:446-476) | SAME |
| enablePullDownRefresh (PS.json) | `.refreshable` (PassMarketViews.swift:262) | NATIVE-EQUIVALENT |

## 我的订单 (subpackageMember/order/order → cy-scene-member-order-history → App/ProfileOrdersView.swift)

Look/theme: no look; platform `theme-dark` (order.wxml:3). App `.cyPushedChrome(domain: .player)` (ProfileOrdersView.swift:270).

| MP | App | verdict |
|---|---|---|
| Merchant view redirects to 我的项目 (order.js:20-23) | `SubscribeMessageProjectsEntry(entryScope: "MERCHANT")` (MPReviewedPageScreen.swift:935-937) | SAME |
| `?detailId=` opens that order's detail (order.js:24-28) | `SessionOwnedOrderDetailView` (MPReviewedPageScreen.swift:939) | SAME |
| Title 我的订单, cy-page-title (order.wxml:9) | `appNavigationTitle("profile.orders.title")` inline (ProfileOrdersView.swift:267) | NATIVE-EQUIVALENT: system nav title |
| Filter chips 全部 待支付 未开始 进行中 已完成 退款中 退款成功 不可退款 人工售后 (OH.js:90-100), sticky (OH.wxml:6) | Menu Picker 订单状态 with the nine in order (ProfileOrderFilterSection.swift:11-29, Core/ProfileOrderSourcePresentation.swift:8-14) | NATIVE-EQUIVALENT: Mail-style filter menu |
| Loading list skeleton ×3 (OH.wxml:10) | `ProfileReadScreen` skeleton (ProfileReadScreen.swift:71-77) | SAME |
| Signed out 登录后查看订单 + 登录, no sub (OH.wxml:11-19) | `profile.orderParity.signIn.title` + 登录, empty detail key draws nothing (Core/ProfileOrderSourcePresentation.swift:148-154, ProfileReadScreen.swift:83-87) | FIX fixed: dropped 登录后可查看你的路线订单 sub |
| 403 当前身份不能查看订单 + 重试 (OH.wxml:16-17) | `forbiddenTitleKey` + 重试 (ProfileReadScreen.swift:177-181) | SAME |
| Failure 订单加载失败 + 重试, no sub (OH.wxml:12-19) | `profile.orderParity.error.title` + 重试, no description (Core/ProfileOrderSourcePresentation.swift:148-154) | FIX fixed: dropped 可能是网络波动…/订单数据暂时不可用 subs |
| Empty 还没有城市路线订单 + 去发现城市路线 (player only) (OH.wxml:21-23) | `profile.orders.sourceEmpty` + `profile.orderParity.discover` → 首页 (ProfileOrdersView.swift:181-189) | SAME |
| Filtered empty 当前筛选暂无订单, title only (OH.wxml:24-25) | `profile.orderFilter.empty`, hint removed, 查看全部订单 reset kept (ProfileOrderFilterSection.swift:31-44) | FIX fixed: removed app-only 试试切换其他状态查看订单。; reset is NATIVE (the menu hides the chip row the MP keeps visible) |
| Refresh failure with rows 订单刷新失败 + 重试 (OH.wxml:27-28) | Rows kept + toast `profile.refreshFailed` (ProfileReadScreen.swift:143-146); next-page failure 订单刷新失败 + 重试 (ProfileOrdersView.swift:223-230) | NATIVE-EQUIVALENT: toast over kept rows |
| Card: cover (ProfileOrdersView row) (OH.wxml:36,56) | `OrderCoverTile` (ProfileOrdersView.swift:443) | SAME |
| Mode tag 自由探索 (green) / 城市定向 / none (OH.wxml:41-46,61-66) | `profile.orders.mode.free` (successText) / `.city` (ProfileOrdersView.swift:489-494) | SAME |
| State word per utils/order-status (待支付 未开始 可使用 进行中 已完成 已结束 正在退款 退款审核中 退款成功 不可退款 人工售后 已取消 活动已取消 已过期 订单状态更新中) (OS.js:30-149) | `historyTagKey` (Core/ProfileOrderHistoryFilter.swift:172-189), `OrderStatusChip` (ProfileOrdersView.swift:436) | SAME |
| Name; 已下架 when neither activity nor topic (OH.wxml:49,75-78) | Title / 已下架 (ProfileOrdersView.swift:453-456) | SAME |
| Time range with d_orderIcon (OH.wxml:50,70) | `meta(range, dOrderIcon)` (ProfileOrdersView.swift:462) | SAME |
| Address with d_orderIcon2, tap → map (OH.wxml:51,71) | Address button → Maps (ProfileOrdersView.swift:469-478) | SAME |
| 待付款：¥ (payable) / 实付款：¥ (OH.wxml:82) | `u9cde.orders.payable` / `profile.orders.paid` (ProfileOrdersView.swift:522-524) | SAME |
| Pending: 取消订单 + 立即支付 (OH.wxml:84-87) | Row buttons when the money switch is on (ProfileOrdersView.swift:94-110) | SAME (writes gated: payment `ReleaseMoneyWriteSwitch`, reviewed cancel factory) |
| Paid: 取消并退款 / 取消报名 (refundable) + 查看详情 / 查看处理进度 (OH.wxml:88-91) | swipe/context/menu 取消并退款 / 取消报名 (ProfileOrdersView.swift:52-70,82-90) + pill 查看详情 / 查看处理进度 (:537-542) | NATIVE-EQUIVALENT: secondary destructive action in swipeActions + visible ⋯ menu |
| Refunding/refunded: 查看退款详情 (OH.wxml:92-94) | pill 查看退款详情 (ProfileOrdersView.swift:537) | SAME |
| Cancel confirm three-part copy (danger-actions order.cancel / cancel-free / cancel-refund with deadline) (OH.js:385-400) | `OrderLifecycleView` reviewed confirm (ProfileOrdersView.swift:251-264) | SAME (G2 verified; gated write, not exercised) |
| Pay flow toasts / 支付结果待确认 / 支付成功 去票夹 · 留在本页 (OH.js:530-615) | Lifecycle pay section | FIX blocked: owner gate — payment stays off (`ReleaseMoneyWriteSwitch`); copy not exercised |
| Paging on reach bottom (order.js onReachBottom) | Bottom sentinel `loadNextHistoryPage` (ProfileOrdersView.swift:216-233) | NATIVE-EQUIVALENT |
| Card stagger float-in (OH.wxml:9,34) | List animation (ProfileOrdersView.swift:238) | NATIVE-EQUIVALENT |
| — | Local `.searchable` 搜索订单 over loaded rows (ProfileOrdersView.swift:241) | FIX blocked: owner — shipped app-only feature (G-052), no request; removal is a product call |

## 订单详情 (subpackageMember/orderinfo/orderinfo → cy-scene-member-order-detail / cy-order-center-entry → App/ProfileOrdersView.swift `ProfileOrderDetailView`)

Look/theme: no look; platform `theme-dark` (OD.wxml:3). App `.cyPushedChrome(domain: .player)` (ProfileOrdersView.swift:595).

States / statuses in MP (OS.js:28-149, OD.js:24-50): 待支付, 未开始, 可使用, 进行中, 已完成, 已结束, 正在退款, 退款审核中, 退款成功,
不可退款, 人工售后, 已取消, 活动已取消, 已过期, 订单状态更新中. Countdown: MP has no ticking countdown on the order pages; the
pending hint is the static 「请在 {payExpireTime} 前完成支付」(OD.js:1069-1071). Refund rule text: 可免费取消至 M月D日 HH:mm /
backend reason for partial (<24 h) / 退款规则以提交后的平台判定为准 (OH.js:37-47, OD.js:1026-1031).

| MP | App | verdict |
|---|---|---|
| `orderinfo?id=` → detail; `?outTradeNo=` → order-center entry prefilled (orderinfo.js:7-15) | `SessionOwnedOrderDetailView` / `OrderCenterEntryView(initialOutTradeNo:)` else 我的订单 (MPReviewedPageScreen.swift:634-644) | SAME |
| Opened from the list as a page-size scene sheet (order.wxml:15-19) | Pushed detail (ProfileOrdersView.swift:74-76) | NATIVE-EQUIVALENT: NavigationStack push |
| Loading 订单详情加载中 (OD.wxml:4) | `orderDetail.loadingKey` 订单详情加载中 (Core/ProfileOrderSourcePresentation.swift:155-159) | SAME |
| Param/permission failure: result sheet 订单暂不可查看 + reason, 登录 when login needed (OD.wxml:12-13) | `profile.orderParity.detail.unavailable` + reason / sign-in state (ProfileReadScreen.swift:80-120) | NATIVE-EQUIVALENT: full-page ContentUnavailableView instead of a 2 s auto-closing result sheet |
| Network/business failure: reason + 重试 (OD.wxml:11) | failure title + 重试 (ProfileReadScreen.swift:99-117) | SAME |
| Refresh failure keeps the order: 没刷新成功，显示的是之前的订单 + 重试 (OD.wxml:39, OD.js:994) | toast `profile.refreshFailed` over the kept order (ProfileReadScreen.swift:143-146) | NATIVE-EQUIVALENT: toast instead of an inline card |
| Hero: amount (actualPaid, ¥x.xx, counts in) (OD.wxml:25) | `cyText(.dataXL)` actualPaidAmount (ProfileOrdersView.swift:858-861) | SAME |
| Hero: product title (OD.wxml:26) | Title (ProfileOrdersView.swift:862-865) | SAME |
| Hero: whenText (session slot or date · time; pass 可玩至) (OD.wxml:27, OD.js:1150) | — | FIX blocked: `sessionTimeText` (ticket slot) and the topic/activity start split are not in `ProfileOrder` (Core contract owned by the order-read lane); the 订单明细 schedule rows carry the times |
| Hero: status pill = order-status word, tone colour (OD.wxml:28, OD.js:1019) | `historyTagKey()` (ProfileOrdersView.swift:866-870) | FIX fixed: showed the raw server/registration state |
| State card: title (退款申请已提交 / 退款成功 / 售后处理进度 / 免费报名成功) + hint (orderHint) (OD.wxml:40-46, OD.js:1155-1163) | `ProfileOrderStateNoticeSection` (ProfileOrdersView.swift:635, :915-940) | SAME |
| 订单明细 section title (OD.wxml:66) | `profile.orderParity.section.order` (ProfileOrdersView.swift:639) | SAME |
| 订单号 row (OD.wxml:69-72) | `profile.orders.number` (ProfileOrdersView.swift:640) | SAME |
| 票种「{name} × {qty}」(OD.wxml:73-76) | `sourceTicketQuantityText` (ProfileOrdersView.swift:641, :1000-1005) | FIX fixed: was 票种 + separate 数量 row |
| 日期与时间 (hidden for pass) (OD.wxml:77-80) | `ProfileOrderTicketScheduleRows` (hidden for self-play pass) (ProfileOrdersView.swift:642) | NATIVE-EQUIVALENT: ticket start/end rows (same fact; see whenText blocked row for exact copy) |
| 集合点 · 查看 (map), 坐标待补充 (OD.wxml:82-86) | `meetingPointEntry` / external map host (ProfileOrdersView.swift:643-647) | SAME |
| No 名称 / 状态 / 提示 / 应付金额 / 主办方 / 地点 rows in 订单明细 (OD.wxml:57-65 comment) | Removed from the section (ProfileOrdersView.swift:636-652) | FIX fixed: app listed nine rows plus a 时段 and a 记录 section (核销/支付/退款 status codes) |
| 支付明细 / 费用明细 title (OD.wxml:92) | `paymentSectionTitleKey` (ProfileOrdersView.swift:655) | SAME |
| 票价 ¥x × qty (or total) (OD.wxml:94-97) | — | FIX blocked: `ticketPrice` / `originalAmount` snapshot not decoded in `ProfileOrder` (Core contract) |
| 积分抵扣（N 积分） -¥ (OD.wxml:98-101) | `g8.wo.order.pointDeduction(.count)` -¥ (ProfileOrdersView.swift:656-663) | FIX fixed: was 订单指定积分数量 / 积分抵扣金额 / 积分支付金额 rows |
| 微信实付 / 微信待付 (unpaid) (OD.wxml:103-106) | `profile.orderParity.wechatPaid` / `g8.wo.order.wechatPending` (ProfileOrdersView.swift:664-668) | FIX fixed: was 微信金额 |
| 合计 (payable, bold) (OD.wxml:107-110) | `g8.wo.order.total` semibold (ProfileOrdersView.swift:669-671) | FIX fixed: was 应付金额 under 订单明细 |
| 退款 ¥ only without a 退款进度 block (OD.wxml:112-115) | `g8.wo.order.refund` when `!settlementView.show` (ProfileOrdersView.swift:672-674) | FIX fixed: was 退款金额 always + 退款申请/人工售后 status rows |
| 退款进度: 进度 stage + rows (OD.wxml:119-132) | `profile.order.settlement` section, now right after 支付明细 (ProfileOrdersView.swift:676-689) | FIX fixed: section sat after the voucher card |
| 和队友一起出发 + 仅邀请可加入 + 叫上队友 (OD.wxml:135-153) | `ProfileOrderTeamSeatClubSection` team part (ProfileOrderSourceDetailSections.swift:87-112) | SAME (invite-only switch lives in team create, Team lane) |
| 订单进度 timeline 订单已创建 → 付款成功/免费报名成功 → 首次扫码成功/开始游玩 → 正在退款/退款成功 → 到集合点开场/等待到店核销/权益已核销 (OD.wxml:158-165, OD.js:225-270) | `orderLifecycle.timeline.title` + `sourceTimeline()` (ProfileOrderSourceDetailSections.swift:23-27) | SAME |
| 商家消息 consent (OD.wxml:169-183) | `ProfileOrderConsentSection` (ProfileOrderSourceDetailSections.swift:179) | SAME |
| 支付信息 / 报名信息: 支付时间/报名时间, 支付方式 (无需支付（免费报名）), 微信交易单号 — no 微信实付/积分 here (L09-085) (OD.wxml:178-195) | Section rows (ProfileOrderSourceDetailSections.swift:29-42) | FIX fixed: removed duplicated 微信实付 / 积分实付 rows |
| 同行席位 管理席位 N 人票 (after 支付信息) (OD.wxml:198-206) | seats section in the team slot, before the timeline (ProfileOrderSourceDetailSections.swift:113-124) | FIX blocked: the seats entry is built together with team/club in `ProfileOrderTeamSeatClubSection` (shared with the Team lane's slot); order differs by two sections only |
| 发票: 开票状态 未申请/开具中/已开具/退款核对中/暂不可申请, 发票号, 去申请, 查看申请 (OD.wxml:209-230) | `ProfileOrderInvoiceSection` (ProfileOrdersView.swift:1063-) | SAME |
| 报名人信息 姓名 / 手机 / 报名日期 (OD.wxml:232-249) | `profile.orderParity.section.registrant` (ProfileOrderSourceDetailSections.swift:45-50) | SAME |
| 凭证与有效期: 亲子票, 核销时间, 可玩至 (pass) / 权益到期, 票夹 已过期，票夹不再显示 — one card (OD.wxml:251-272) | One voucher section with the four rows (ProfileOrderSourceDetailSections.swift:52-70) | FIX fixed: party and wallet-expired were separate sections (同行人 / 已过期), no 可玩至 label |
| 权益明细 / 探店图鉴 / 通关奖励 / 下次再来 (OD.wxml:275-320) | `ExploreCompletionEntry`, `ProfileOrderRecordSection`, club follow (ProfileOrdersView.swift:711-712) | SAME (G2 verified; read-only) |
| 退款与客服 / 报名与客服: refundDeadlineDisplay or 支付成功后将按订单退款截止时间判断是否可原路退款。; free sub (OD.wxml:323-327) | `ProfileOrderRefundPolicyText` (ProfileOrdersView.swift:943-972) | SAME |
| refund-org 主理人 / 主办方：name (fallback 主题主理人 / 活动主办方) (OD.wxml:328, OD.js:1047-1048) | `organizerLine` (ProfileOrdersView.swift:946-952,968) | FIX fixed: organizer was a 主办方 row in 订单明细 without the topic label/fallback |
| 取消订单 / 取消并退款 / 取消报名, 处理中 (OD.wxml:337-339) | Lifecycle link with `selfServiceExitKey` label (ProfileOrdersView.swift:695-705) → reviewed confirm | NATIVE-EQUIVALENT (gated write; same labels, the confirm lives in the lifecycle screen) |
| Without a self-service writer (none in MP) | 「请联系客服处理」note (ProfileOrdersView.swift:726-729) | NATIVE-EQUIVALENT: tells the user where the gated action went |
| 联系客服 · 复制订单号 pair at the foot (OD.wxml:340-344) | 联系客服 link + `ProfileOrderNumberCopySection` in the same section (ProfileOrdersView.swift:718-727) | FIX fixed: 复制订单号 sat inside 订单明细 |
| Sticky bottom CTA 去支付 / 支付中... (pending) (OD.wxml:348-350) | Pay inside `OrderLifecycleView` | FIX blocked: owner gate — payment off (`ReleaseMoneyWriteSwitch`) |
| Sticky bottom CTA 查看记录 (completed explore with game) (OD.wxml:351-353, OD.js:187-194) | Completion / record entries (ProfileOrdersView.swift:711-712) | NATIVE-EQUIVALENT: inline entry instead of a sticky bar |
| No 查看票夹 / 开始游戏 on the order (V3-03, OD.js:190) | 查看本订单票券 entry (ProfileOrdersView.swift:708-710,761-775) | FIX blocked: the order→ticket hand-off is pinned by the owned-order read-isolation contract (Tests/ContractChecks/test_owned_order_composition.py:46-75); removal needs owner sign-off |
| Copy toast 已复制订单号 (OD.js:613) | `localCopy.copied` toast (ProfileOrdersView.swift:723-726) | SAME |
| Cancel/refund toasts 已取消 / 处理失败，请联系客服 / 取消结果暂未确认，正在刷新订单 (OD.js:649-682) | Lifecycle coordinator copy | SAME (G2 verified; gated) |
| cy-order-center-entry (outTradeNo lookup) (orderinfo.json, order-center-entry/index.wxml) | `OrderCenterEntryView` behind `CreatorEditorProduction.orderCenter` (MPReviewedPageScreen.swift:640-642) | SAME (G2 grant gated) |

## Summary

SUMMARY | 票夹 | SAME=11 | NATIVE=8 | FIXED=9 | BLOCKED=1
SUMMARY | 优惠券 | SAME=10 | NATIVE=6 | FIXED=1 | BLOCKED=1
SUMMARY | 通行证 | SAME=13 | NATIVE=3 | FIXED=0 | BLOCKED=0
SUMMARY | 我的订单 | SAME=15 | NATIVE=6 | FIXED=3 | BLOCKED=2
SUMMARY | 订单详情 | SAME=20 | NATIVE=7 | FIXED=12 | BLOCKED=5

## For other lanes

- Team lane: MP 票夹 shows 「我的队伍 title n/m」for the current ticket under the card (SU.wxml:91-101); the app shows it only in the
  ticket detail (`TicketWalletTeamEntrySection`). The 仅邀请可加入 switch on the order detail lives in team create.
- Order-read / Core lane: `ProfileOrder` lacks `ticketPrice` / `originalAmount` (MP 票价 row) and `sessionTimeText` + the
  activity/topic start split (MP hero whenText and 日期与时间 copy).
- `TicketWalletDetailView` header computes the expiry from `endDate` only; MP uses `usableUntil` first (SU index.js:300).
- Owner: app-only search fields on 优惠券 and 我的订单; the 查看本订单票券 entry on the order detail (MP removed it, V3-03).
