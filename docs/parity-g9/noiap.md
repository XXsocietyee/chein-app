# G9-noiap: v1 ships without in-app purchase

Owner decision 2026-12-01: **"v1 without IAP"**. The first App Store release has no in-app purchase and no in-app
payment of any kind (no StoreKit, WeChat Pay, Alipay, Stripe or Apple Pay), for digital or physical items. Players
sign in (Apple / SMS), browse, and use what their account already owns. Withdrawals, payouts and merchant money are
off. App Store Review Guidelines 3.1.1 and 3.1.3: no buy button for digital content without IAP, and nothing that
tells or links the user to buy elsewhere.

Branch `parity/g9-noiap`, from `origin/parity/g1-integration`. Scope: the shipped China Release composition
(`Config/Release.xcconfig` → `RegionalLaunchConfiguration.composition` → `shippedComposition`, pinned to
`https://www.chengyinhub.com/prod-api/`).

## How it is switched off

Before this lane every money gate was **on** in Release. Owner rule 2026-11-25 turned payment, refund, payout and
withdrawal on for any installed host, production included. Many screens drew their buy controls and only refused
when tapped.

| Layer | Change | Where |
|---|---|---|
| Owner constant | `ReleaseCommerce.v1NoPurchase = true`. `closes(kind, host:)` closes payment, payout, withdrawal and virtual goods on the production host and in every Release build. A DEBUG/TEST build on a non-production test host keeps the old derivation so fixtures and E2E can still exercise the dormant code. | `Core/ReleaseCommerce.swift` (new; no existing switch covered "off on production") |
| Area switch | Every money label consults `ReleaseCommerce`: `openMoney`, `areaOpen`, `configuredMoneyEnabled`, `admits` (Access) and `releaseMoneyDerivation`. Refund and host-cancel refund follow an installed host. New labels: `hostCancelRefund(apiHost:)` and `ownedPurchaseReads(apiHost:)`, for the two non-purchase uses that used to borrow `moneyPayments`. | `App/ReviewedAreaSwitch.swift:96` |
| Core money switch | Unchanged source. It reads the derivation the app installs from the shipped host, so on production `paymentEnabled`, `payoutEnabled`, `withdrawalEnabled` and `virtualGoodsEnabled` are false. The route firewall (`admitsChinaProductionCall`) and `RegionalConfiguration.showsRoute` therefore refuse every pay, payout, withdrawal and cart route. | `Core/ChinaReviewedRouteCapability.swift` (`ReleaseMoneyWriteSwitch`) |
| Order lifecycle | `devicePaymentApproved` follows `ReleaseCommerce` (was a constant `true`). | `App/ReviewedPlayerWriteLeases.swift:1708` |
| UI | Each purchase CTA is gated on the switch so that it is **not built**: no disabled pill and no "payment unavailable" note. Owned content keeps its own gates. | rows below |

`PlayerLaunch` and `NativeR2Flags` needed no change. Merchant center, coop and merchant commerce are already hidden
in Release by `PlayerLaunch.merchantCenterEnabled == false`. `BusinessRuntimeConfiguration` grants are unchanged; the
money writes they would carry are refused by the switch above.

## Entry points

Verdicts: **hidden** (not built in Release), **info-only** (plain facts, no CTA, no pointer), **unchanged-owned-use**
(owned content, still works), **already-off** (closed before this lane, re-verified), **closed-by-switch** (no player
control; the write is refused by the closed switch).

| # | Entry point (file:line) | Before (Release) | After | Commit |
|---|---|---|---|---|
| 1 | Activity detail 立即报名 footer / city CTA / auto-open (`App/ActivityDetailView.swift:856`, `:594`, `paidSignUpHidden`) | Shown for paid activities; the sheet refused later | hidden when no ¥0 ticket; free sign-up unchanged; host cancel footer kept | 6b5d2d057 |
| 2 | Activity price line "From ¥X" (`ActivityDetailView.pinnedSummary`) | Price next to the sign-up CTA | info-only (MP shows it; no CTA on paid-only activities) | 6b5d2d057 |
| 3 | Registration sheet ticket picker (`App/RegistrationSheetView.swift:243`) | Every ticket, with prices | Only ¥0 tickets while payment is closed | 6b5d2d057 |
| 4 | Registration checkout bar: 付款 ¥X / 确认价格并付款, Pay-with row (`App/RegistrationSheetView.swift:727`) | Shown; disabled with "暂不支持在线支付" | hidden for a priced ticket (only "请选择可报名的票种"); free 确认报名 unchanged | 6b5d2d057 |
| 5 | Registration pay step: WeChat / Alipay / Stripe / Apple Pay, 再次支付 (`App/RegistrationPaySection.swift:347`) | Live on production | hidden, including the locked "本版本暂未开放付款" row | 6b5d2d057 |
| 6 | Payment-readiness probe (`App/RegistrationPaymentReadinessSection.swift:30`) | Locked note on paid tickets | hidden (no reader) | 0a2c36d17 |
| 7 | Topic self-play pass: price, 自玩通行证, 立即解锁, locked-chapter paywall tap (`App/TopicSelfPlaySaleGate.swift:11`, `App/TopicDetailView.swift:920`) | On sale when the runtime factory permitted | hidden; "解锁后可看…" pitch only with a buy action; 已购？去票夹 kept | 6b5d2d057 |
| 8 | Topic bar 立即报名 + lowest price (`App/TopicXcxSections.swift:327`) | Buy CTA with price | priced topic: 查看场次 (browse sessions), no price; free topic unchanged | 6b5d2d057, 0a2c36d17 |
| 9 | Self-play checkout city-pass rows (`App/MPPassEntries.swift:118`) | On-sale passes with prices | hidden; "你的通行证覆盖这个主题" kept (owned) | 5aae231e2 |
| 10 | Order list 立即支付 (`App/ProfileOrdersView.swift:1041`) | `paymentEnabled` (on) | hidden | 393f50f3c (switch) |
| 11 | Order list "App 内暂不支持支付" note (`App/ProfileOrdersView.swift:480`) | Shown on 待付款 | removed; status 待付款 stays | 5aae231e2 |
| 12 | Order detail re-pay (OrderRepaySection) and "App 内暂不支持支付" (`App/OrderLifecycleView.swift:177`) | Live pay step | hidden | 5aae231e2 |
| 13 | Order detail 查看场次，重新购买 (`App/OrderLifecycleView.swift:329`) | Shown | hidden | 5aae231e2 |
| 14 | Ticket wallet pending order 查看待支付订单 (`App/TicketWalletView.swift:93`) | Opens the order | unchanged-owned-use (opens read-only order; no pay step there now) | — |
| 15 | Order cancel / cancel-refund (`App/ProfileOrdersView.swift:62`, OrderLifecycleView refund) | `refundEnabled` | unchanged-owned-use (refund needs no in-app payment) | — |
| 16 | Explore feed pass store card, price + 获取通票 (`App/MPPassEntries.swift:44`, binding `App/MPParityPassSession.swift:427`) | Shown | hidden | 5aae231e2 |
| 17 | Pass market 可购买 tab product list (`App/PassMarketViews.swift:324`) | Products with prices | hidden; tab renamed 我的通行证 (`:14`), keeps pass status, 主题库, 兑换码 | 5aae231e2 |
| 18 | Pass detail checkout summary, group quote, 去报名 checkout button, priced bar + "App 内暂未开放购买" (`App/PassMarketViews.swift:769`, `:794`) | Shown; 去报名 led to a paid registration | hidden; product facts are info-only | 5aae231e2 |
| 19 | Membership plans, 购买须知, 开通通行证 ¥X / 续买30天 ¥X (`App/PassMembershipViews.swift:156`) | Inert price label + lock note | hidden; status card and library kept | 5aae231e2 |
| 20 | Pass order 继续支付 / 取消 / 申请退款 + gated note (`App/PassMarketViews.swift:1241`) | Shown from server flags; refused on tap | built only when `PlatformPass.orderWriteEnabled` (never in Release) | 5aae231e2 |
| 21 | Journey settle finish offer (price card, 推荐下一程) (`App/PlayerJourneyReadBindings.swift:861`) | Shown with price, no lock note | hidden (not read) | 5aae231e2 |
| 22 | Journey landing 自己购买 (`App/PlayerJourneyReadBindings.swift:189`) | Shown after a refused claim | hidden | 5aae231e2 |
| 23 | Pass gift claim, 兑换码, journey gift/seat claim (`App/JourneyLandingViews.swift:249`) | Live | unchanged-owned-use (claims send no money) | — |
| 24 | Seat packs (加座) | Filtered from the shop | already-off | — |
| 25 | Coupon purchase / activation (`App/WP07CommerceViews.swift:97`, `/api/marketing/product/activate`) | `MPCommerceGate.purchasesEnabled == false` | already-off; route refused by the switch | — |
| 26 | Coupon wallet, coupon QR, usability read | Live | unchanged-owned-use | — |
| 27 | Free-explore bundle 续期意向 (`App/BundleCommerceMount.swift`, `shows`) | Entry to an unavailable renewal screen | hidden | this commit |
| 28 | Free-explore bundle voucher, transfer, reservation, refund quote, receipt | Live | unchanged-owned-use | — |
| 29 | Host tip rows 打赏设置 / 我的打赏 (`App/MPParityAccountLinks.swift:13`) | Shown, no gate | hidden (needs payment and payout) | f3c8ef282 |
| 30 | External game "TEST 解锁购买" / "当前环境未开启支付" (`App/ExternalGameReviewScreens.swift:121`) | Button on any host | hidden; price label info-only; owned/free install unchanged | f3c8ef282 |
| 31 | Wallet 提现 quick action → 联系客服提现 (`App/WalletCommerceViews.swift:262`) | Shown, no gate | hidden | f3c8ef282 |
| 32 | Wallet More 本人俱乐部结算 / 个人收款 (`App/WalletCommerceViews.swift:380`) | Shown for every player | hidden (payout) | f3c8ef282 |
| 33 | Withdrawal history 联系客服提现 (`App/WalletCommerceViews.swift:1190`) | Shown | hidden; history stays read-only | f3c8ef282 |
| 34 | Deep link `subpackageMember/tixian/tixian` (`App/MPReviewedPageScreen.swift:1021`) | Withdrawal landing + contact | opens the read-only withdrawal history | f3c8ef282 |
| 35 | Wallet assets 提现 link, bank withdrawal form | `WalletPayoutCapability.isOn` (on) / `offersBankForm = false` | hidden / already-off | 393f50f3c |
| 36 | 我的 club PayoutAccountLinks: 俱乐部结算, 收款人 (`App/ClubPayoutReceiverView.swift:602`), ClubPayoutReceiverLink | Shown | hidden (payout) | f3c8ef282 |
| 37 | Payout receiver bind/unbind and 去小程序绑定 / copy MP path (`App/ClubPayoutReceiverView.swift:125`) | Unbind live; MP hand-off shown | hidden; page shows the closed note | f3c8ef282 |
| 38 | Deep links to payout receiver / payout account / club settlement (`App/MPParityKit.swift:322`) | Pages with closed actions | quiet unavailable state | f3c8ef282 |
| 39 | Club owner funds 通过客服提现 + hand-off note (`App/ClubOwnerFundsView.swift:254`) | Shown | hidden | 0a2c36d17 |
| 40 | Club FE reference settlement 标记已结清 (`ClubFEReferenceSettlementHost.settleOpen`) | `payoutOpen` (on) | closed-by-switch | 393f50f3c |
| 41 | Club lead 全团结算 (lease `api/club/lead/settle`) | `moneyPayments` (on) | closed-by-switch | 393f50f3c |
| 42 | Mod / workshop store and StoreKit (`App/WorkshopCommerceView.swift:10`) | Row shown; StoreKit off | hidden (virtual goods off) | f3c8ef282 |
| 43 | Mod creator settlement row (`App/ModSettlementViews.swift:13`) | Shown; loads followed payout | hidden | f3c8ef282 |
| 44 | Workshop purchased library (`App/WorkshopPurchasedLibraryView.swift:32`, lease `App/ReviewedPlayerWriteLeases.swift:1145`) | Followed `moneyPayments` | unchanged-owned-use: follows `ownedPurchaseReads` (installed host) | f3c8ef282 |
| 45 | Workshop paid install of a purchased item | `workshopPaidInstallApproval` never composed | already-off (no approval in Release) | — |
| 46 | Nearby team 去买这场的票 (`App/NearbyTeamViews.swift:497`) | Shown | hidden | f3c8ef282 |
| 47 | Team join 去买这一场的票 (`App/TeamHomeView.swift:375`, G1 file, one condition) | Shown on TICKET_REQUIRED | hidden; joining with an owned ticket unchanged | f3c8ef282 |
| 48 | Circle offer BUY 复制购买入口 (copies a purchase link) (`App/PlayPlayerAndCircleViews.swift:464`, G1 file, one condition) | Shown | hidden | f3c8ef282 |
| 49 | Host cancel 取消活动并退款 (`App/ActivityHostCancelView.swift:353`, `App/AppSession.swift:3478`, `App/CloudB3Production.swift:141`, `App/ReviewedPlayerWriteLeases.swift` activity cancel) | Followed `moneyPayments` | unchanged-owned-use: follows host-cancel refund (a refund, not a purchase) | f3c8ef282 |
| 50 | Reward pledge CASH_REFUND support case (`App/RewardPledgeViews.swift:817`) | Free-text reason; cash case passed | closed-by-switch (CASH_CLOSED notice); non-cash claims unchanged | 393f50f3c |
| 51 | Play product buy (`App/PlayGapMiscSurfaces.swift:193`) | Entry is `#if DEBUG` | already-off in Release | — |
| 52 | Coop deposit create / refund retry | No caller; coop hidden by `PlayerLaunch` | already-off | — |
| 53 | Merchant commerce order, merchant ops, merchant cancel-refund modal | Merchant center hidden | already-off | — |
| 54 | Payment-pending modal after a paid signup (`PlayPaymentPendingModal`) | Reachable after payment | unreachable (no payment) | 6b5d2d057 |
| 55 | Stripe / Alipay / WeChat SDK bridges (`App/StripePayBridge.swift`, `App/AppSession+AlipayPay.swift`, `App/AppSession.swift:5394`, `App/QuestifyApp.swift:785`) | Live | closed-by-switch | 393f50f3c |
| 56 | Ticket wallet, entry QR / Apple Wallet pass, team with owned ticket, order history | Live | unchanged-owned-use | — |
| 57 | Edition empty reason (`App/PlayCreatorTailViews.swift:437`, G1 file) | Borrowed `moneyPayments` | closed-by-switch; not a purchase. For G1: move it to a non-money gate if it should stay | 393f50f3c |

## Copy that points to buying elsewhere

A search found no "去小程序购买", "官网购买" or "联系客服购买" wording (or the English equivalents). These pointers were
reachable in Release and are no longer built:
- `playx.circle.actionButton.BUY` (复制购买入口, copies a purchase link): #48.
- `payoutReceiver.bind.copyMPPath`, `payoutReceiver.bind.mpOnly`, `payoutReceiver.bind.mpPathCopied` (去小程序绑定): #37.
- `withdrawal.support.contact`, `withdrawal.apply.contact`, `clubSettlement.withdrawSupport` and the club funds strings (联系客服提现): #31, #33, #34, #38, #39.
- `profile.orders.payElsewhere` (App 内暂不支持支付), `mp.gate.purchase`, `mp.pass.buy.useCheckout`, `mpr3.order.reorder.open` (重新购买), `paymentReadiness.closed`, `finishOffer.gatedNote`: their screens no longer build them (#11, #12, #13, #6, #18, #19, #21).

These still mention the mini-program but are not about buying, so they are out of scope (listed for the owner):
- `merchantClaim.submitInMiniProgram` and `merchantHost.workbench.gatedFooter`: merchant only.
- `authEntry.deregister.wechatUnavailable`: account deletion.
- `participationSupport.configurationBoundary`: general support.
- The two Chinese literals in `Core/PlayRPGPresentation.swift:36` and `Core/TopicTemplateUse.swift:143`.

New copy (`tools/add_g9_noiap_localizations.py`) is neutral and names no other channel: 请选择可报名的票种, 我的通行证, 暂无通行证.

## Tests

- `Tests/AppUnitTests/ReleaseCommerceNoPurchaseTests.swift` covers the shipped China composition with its installed derivation:
  - payment, payout, withdrawal and virtual goods are off, and refund and host-cancel refund are on;
  - 26 purchase and cash-out routes are refused by `admitsChinaProductionCall`;
  - no device payment or self-play payment is approved;
  - every area-switch label is closed on production;
  - no purchase CTA gate opens: self-play sale, host tips, withdrawal, and paid-only sign-up;
  - free sign-up and host cancel stay;
  - the new copy names no other channel.
- `Tests/CoreTests/ReleaseCommerceTests.swift` covers the `closes` / free-sign-up rules.
- Updated, not removed: assertions that pinned the 2026-11-25 "money on in production" rule, in
  - ReviewedAreaSwitch, AcceptanceR2Gate, ReviewedChinaLaunchComposition, PayoutReceiverApp, WP07/WP08/WP09, AppSecKeychainClear, PlayGapOwnerGrant, MerchantOpsWp03Gate, BeGapMerchantSwitch and ReleasePlayerServiceAudit;
  - the UI tests Cur3Offline and WalletCommerceFlow;
  - the contract checks cb97, activity_design_structure and workshop_paid_lifecycle_closure.
- `python3 tools/check_scaffold.py` passes. The full contract-check suite was compared with the base branch: see STATUS.

## Docs

`docs/release/app-review-notes.md` and `docs/release/app-store-pack.md` now say that v1 has no in-app purchases and
takes no payment, and that digital content is used only by accounts that already own it.

## Owner decisions / follow-ups

1. Flipping v1 back to payments needs `ReleaseCommerce.v1NoPurchase = false` **and** IAP for digital content (self-play pass, platform pass, workshop modules).
2. Events with only paid tickets show details but no sign-up in v1. If some should be free for the launch, the backend must publish a ¥0 ticket.
3. The G1 files have one-condition gates (#47, #48). The edition empty reason (#57) is closed because it borrowed the money label. G1 may want a non-money gate for it.
4. The circle facts line still names the offer type 购买 (`App/PlayPlayerAndCircleViews.swift:433`, G1 file). It is a plain fact with no action.

## Counts

57 entry points:
- **hidden: 37.** Not built in Release. 7 of these are replaced by a browse or owned view: free tickets only, 查看场次, read-only withdrawal history, the quiet unavailable state, an unreachable modal, no pay note, and order writes only when sendable.
- **info-only: 1.** Plus the product facts and price labels kept as information in #18 and #30.
- **unchanged-owned-use: 8.**
- **already-off: 6.**
- **closed-by-switch: 5.**

Checks:
- `tools/check_scaffold.py`: PASS.
- `tools/contract_ratchet.py`: the failing set (71 ids) is identical on `origin/parity/g1-integration` and on this branch. That is 0 new failures; the baseline file was already stale on the base branch.
- No Swift toolchain here. Declarations were read for every type used. XCTest results come from CI.

STATUS: DONE - v1 has no in-app purchase in the China Release composition: payment, payout, withdrawal and virtual goods are off through `ReleaseCommerce.v1NoPurchase`, every purchase/payment/cash-out CTA is hidden, owned content and refunds stay usable, tests and review docs are updated.
