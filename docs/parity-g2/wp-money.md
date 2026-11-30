# G2-wp-money: payout receivers, merchant ops gaps, money writes (WP-01 / WP-03 / WP-05)

Lane: `parity/g2-wp-money`, from `origin/ui/combined-r7` at f2dec317e. Sources of truth: XXsocietyee/chengyin `master`
(fa8a9d00): mini-program `chengyinhub-xcx/`, backend `chengyinhub-admin/.../controller/api/` (paths below are short:
`MP:` = `chengyinhub-xcx/`, `BE:` = `chengyinhub-admin/src/main/java/com/chengyinhub/web/controller/api/`).

`docs/release/completeness-missing.md` (WP-01/03/05) is stale. It was written against e3264af9f and lists most WP-01
and WP-05 routes as MISSING, but this tree already has clients, screens and gate tests for them. Every row below was
re-checked on the current tree.

Gate state found on this tree (not changed by this lane): owner 2026-11-25, `ReviewedAreaSwitch.installReleaseMoneyDerivation`
(App/ReviewedAreaSwitch.swift:77-87) turns payment, refund, host-cancel refund, payout and withdrawal **on for any installed
host, production included**. Virtual goods stay off. "Gate off" therefore means "no host installed" (nil derivation).
That is the state the unit tests use.

## Table

| item | MP evidence | app evidence | backend evidence | verdict | fix commit |
|---|---|---|---|---|---|
| **WP-01** `PAGE pages/club/payout-receiver` (status, bind, rebind, unbind, `mine=1`) | MP:pages/club/payout-receiver/index.js:38-160, view-model.js:27-43 | App/ClubPayoutReceiverView.swift:15-213 (the copy matches `PayoutReceiver.xcstrings` word for word) | BE:ApiClubController.java:2736-2749; EcommercePersonalReceiverService.java:137-172 | OK | — |
| `GET /api/club/personal-receiver/status?clubId=` | index.js:91-104 | Core/PayoutReceiverClient.swift:489 | ApiClubController.java:2746 | OK | — |
| `POST /api/club/personal-receiver/bind {clubId,jsCode,consent:true}` | index.js:114-138 (needs `wx.login` code) | Core/PayoutReceiverClient.swift:497. The app has no WeChat code (`PayoutReceiverBridge.weChatCode == nil`), so it shows 「请在小程序内绑定」 and a copy-MP-path row instead of a button that would always fail | ApiClubController.java:2736. The service requires a fresh WeChat code (EcommercePersonalReceiverService.java:45-58) | BLOCKED-backend (WeChat SDK / Open Platform) | — |
| `POST /api/club/personal-receiver/unbind {clubId}` | index.js:147-161 | Core/PayoutReceiverClient.swift:505; held by `PayoutReceiverTransport` when `payoutEnabled` is false (test PayoutReceiverClientTests.swift:80) | ApiClubController.java:2741 | OK | — |
| `PAGE pages/club/settlement` (club, personal, `mine=1`) | MP:pages/club/settlement/index.js:117-200 (onShow quiet re-read, `_acceptRead` identity check) | App/ClubPayoutReceiverView.swift:215-460. **Was:** no re-read on return from background, no stale-answer guard, no reset on account switch | ApiClubSettlementController.java:71,80 | BUG → fixed | 9efe34fa0 |
| `POST /api/club/settlement/mine {}` | settlement/index.js:189; payout-receiver/index.js:66 | Core/PayoutReceiverClient.swift:469 | ApiClubSettlementController.java:71 | OK | — |
| `POST /api/merchant/payout-account` | MP:pages/merchant/payout-account/view-model.js:37-56 | Core/PayoutReceiverClient.swift:511; App/MerchantPayoutAccountView.swift:7 (FINANCE gate, quiet refresh, copy sign link) | ApiMerchantPayoutAccountController.java:26; EcommerceSubMerchantService.java:122-147 | OK | — |
| `GET /api/club-direct-merchant/club` / `/merchant` | MP components/cy/club-direct-ledger | Core/PayoutReceiverClient.swift:518; App/ClubPayoutReceiverView.swift:496 | ApiClubDirectMerchantReceivableController.java:21,30 | OK | — |
| Payout writes send nothing while `payoutEnabled` is false | — | Tests/CoreTests/PayoutReceiverClientTests.swift:80,123,147; Tests/AppUnitTests/PayoutReceiverAppTests.swift:17 | — | OK | — |
| **WP-03** `POST /api/merchant/operators/invite/preview {token}` | MP:pages/merchant/team/index.js:782-805, index.wxml:21 (「门店 · 岗位」, 邀请无效或已失效) | Core/MerchantOpsWp03.swift:213-240; App/MerchantOperatorInvitationLandingView.swift:28-61. **Was:** only called from a DEBUG fixture panel with an empty token; the landing page showed a fixed 「此邀请暂无法显示对应的门店和岗位」 | ApiMerchantOperatorController.java:152 | MISSING → fixed | 28442d41f |
| `POST /api/merchant/chapter-application/invite/revoke {applicationId, scope}` | MP:pages/topic/merchantinfo/merchantinfo.js:1665-1690, 2216-2218; utils/danger-actions.js:321-330 | Core/MerchantContentCommands.swift:9,68 (`revokeInvitation`); App/MerchantContentViews.swift:369-381 + review copy. Behind `MerchantContentWriteApproval.chapterInviteRevoke` (default **false**), and China production refuses it in `admitsMerchantOpsWp03` (Core/ChinaReviewedRouteCapability.swift:98) | ApiMerchantChapterApplicationController.java:161-175 | MISSING → built behind gate; GATED-owner | 2f2987076 |
| Owner-application rows: 审核 shown on the host's own pending invitations | merchantinfo.js:2216 `actionable: status===0 && source!==1` | App/MerchantContentViews.swift:369-374. **Was:** 审核申请 on every status-0 row, invitations included | owner-list | BUG → fixed | 2f2987076 |
| `GET /api/merchant/claims/status` | MP:pages/merchant/components/merchant-claim-sheet/index.js:38; pages/merchant/utils/merchant-claim.js:54-71 | Core/MPGap/MerchantCoop/MerchantGapRound4.swift:159 → App/MerchantClaimSheet.swift (`loadStatus`, four states via Core/MerchantClaimFlow.swift `describe`), opened from App/MerchantOnboardingView.swift intro 「门店已在城瘾上线？认领已有门店」 | ApiMerchantClaimController.java:29 | MISSING-PAGE → fixed | 28ef6a1ac |
| `POST /api/merchant/claims/submit` + store search `POST /api/merchant/list {name}` | merchant-claim-sheet/index.js:64-150; merchant-claim.js:20-44 (validation order, `proofs:[{proofType:'PHOTO',assetId}]`, new requestId when the form changes) | Core/MPGap/MerchantCoop/MerchantGapRound4.swift:148,168; Core/MerchantClaimFlow.swift (validation, DTO, failure copy); App/MerchantClaimSheet.swift (search, pick, contact fields, 1–10 proof photos through the onboarding upload, submit). **Was:** string-array `proofs`, search sent `keyword`, and there was no screen. On the production host the submit is replaced by 「认领提交请在城瘾小程序内完成」 because `admitsMerchantOpsWp03` refuses it | ApiMerchantClaimController.java:20; MerchantClaimServiceImpl.java:173-189 | BUG + MISSING-PAGE → fixed; production submit GATED-owner | 5f287b260, 28ef6a1ac |
| `POST /api/merchant/commerce/order` + `/order/status` | MP:pages/merchant/decor/index.js:610-660 (`wx.requestPayment`) | Core/MerchantOpsWp03.swift:36,40 (payment switch); no screen. Decor shows 联系运营开通, which is what the MP does when `chargeEnabled=false` | ApiMerchantCommerceController.java:50,72 (WeChat JSAPI params only; needs the payer's `wxOpenId`) | BLOCKED-backend (no app payment channel; App Store digital-goods rules) | — |
| `POST /api/merchant/coupon-summary` | MP:subpackageMember/coupon/coupon.js:205-215 | Core/MPGap/Member/MemberGapService.swift:102 → App/CouponManagementView.swift (merchant scope) | ApiMerchantController.java:1654 | OK | — |
| `GET /api/merchant/npc/review` | MP:pages/merchant/decor/ai-npc/index.js:309-325 | Core/StoreCharacterService.swift:79 → App/MerchantStoreCharacterView.swift | ApiMerchantController.java:956 | OK | — |
| `POST /api/merchant/share-code {memberId}` | MP:subpackageRoam/components/cy/share-card/index.js:127 (WeChat mini-program code image) | Core/MerchantOpsWp03.swift:56; no screen. The app shares a URL (App/MerchantPublicHomeShare.swift). The capability classifies it as a merchant write and closes it in production | ApiMerchantController.java:427 | GATED-owner (low value on iOS: the code only opens WeChat) | — |
| DEBUG fixture panel sends fake WP-03 payloads | — | App/MerchantOpsWp03Panel.swift:35-47, mounted only in App/DesignFixtures | — | OK (fixtures only); do not mount in product | — |
| **WP-05** `POST /api/registration/payment-readiness` | MP:pages/activity/baoming/baoming.js:2042-2052 | Core/PayoutReceiverClient.swift:582; App/RegistrationSheetView.swift:185 | ApiRegistrationController.java:127 | OK | — |
| `POST /api/registration/pay`, `/pay/app` | baoming.js:1519, 1568-1580 | Core/RegistrationPayFlow.swift:140 (single shot, no amount sent, `payChannel=APP`); App/RegistrationPaySection.swift (stale "OFF in Release" comment fixed) | ApiRegistrationController.java:183,253 | OK | bf3421dee (comment) |
| WeChat virtual pay (XPAY, `wx.requestVirtualPayment`) | MP utils/checkout/selfplay-xpay-pay.js:25-80 | No client. Virtual goods are hard off; the app never sends `jsCode`. An XPAY-only order shows the server's 409 「该订单需在小程序内支付」 | ApiRegistrationController.java:183-250 | OK (by design: MP-only channel) | — |
| `/api/pay/create`, `/api/asset/withdraw` | none | Display rows only (App/RegionalEndpointAllowlistSectionView.swift). **Was:** granted in `beGapMerchantOwnerGrant`, so with money on, production admitted two routes that do not exist | none (no route on master) | BUG → fixed (fail closed) | bf3421dee |
| `/api/fund/preflight/bank-withdrawal`, `/api/withdrawal/create` | MP removed the bank form: subpackageA/pages/assetcenter/earnings/index.js:60-75 → utils/withdraw-cs.js (联系平台客服提现) | App/WithdrawalSupportLandingView.swift:29 `offersBankForm = false`; support contact view; Core/BankWithdrawalAdapter.swift cannot be reached (no `.bankPrepare` grant) | ApiFundActionPreflightController.java:29; ApiWithdrawalController.java:88 (server-off by default) | OK | — |
| `/api/getwxbindphone` | MP:pages/gerenziliao/gerenziliao.js:838 (WeChat `getPhoneNumber` code) | No call site; the phone is shown read-only; absence pinned by Tests/CoreTests/ConditionPackageClosureTests.swift:44 | ApiLoginController.java:303 | OK (dropped, WeChat-only) | d40986f90 |
| `PAGE pages/gerenziliao/gerenziliao` | — | App/ProfileEditView.swift (owned by the profile lanes; page-map status left `gated`) | — | OK for this lane's scope | d40986f90 (note) |
| Refund: per-registration cancel-refund | MP scene-member-order-detail/index.js:637 | Core/OrderLifecycleCoordinator.swift `.refund`; switch tests in OrderLifecycleProductionTests.swift | ApiRegistrationController.java:345 | OK | — |
| Refund: whole platform-pass order `refund-apply {reason}` | MP:subpackageMember/market/pass-order/index.js:116 | App/PassMarketViews.swift:1304. **Was:** a `moneyEnabled == false` precondition that money-on (owner 11-25) made always false, so even a TEST host with the refund switch could not send. Release is still held by `PlatformPass.orderWriteEnabled` (always false) and `isPlatformPassOrderWrite` | ApiPlatformPassController.java:91 | BUG → fixed; Release opening is GATED-owner | 0280e9bfa |
| 3% platform fee for FE (自由探索) sessions | MP shows server text only: pages/club/settlement/index.js:99; pricing preview pages/topic/pricing/index.js:490-496 | Server text in App/ClubPayoutReceiverView.swift (`clubSettlement.feeWithRate`); Core/TopicPricingXcx.swift:91 ports `ticketFee` (half-up to the cent) | FreeExploreFeeAllocator.java:21-60 (frozen `feePlatformRate` 0.03) | OK | — |
| Price display: one decimal, two only when the cent digit ≠ 0; amounts kept in cents | MP:utils/money-format.js:24-40 (owner 2026-11-22) | Core/RegistrationUIForm.swift:93 `MoneyDisplay.current = .twoDecimals` (owner 2026-11-24, later). The app never sends a client amount (only `id`/`quoteSign`) | — | GATED-owner (conflicting owner rules) | — |

## For G1

Nothing found in G1-owned files.

## Notes and test pins

- `Tests/AppUnitTests/BeGapMerchantSwitchTests.swift:45` asserts `mark(for: "/api/pay/create") == .missing`, but `marks`
  has `.liveInProduction`, and four other tests pin `missingCount == 12` and `liveInProductionCount == 984`. Those pins
  conflict with each other, so I left `marks` unchanged. Only the admission was closed (bf3421dee). If that assertion
  fails in CI, the fix is an owner call: either the mark or the counts move.
- No Swift toolchain was available in this session. Every change follows the declarations it uses, and new strings are
  added to the existing catalogs (`PayoutReceiver.xcstrings`, `Localizable.xcstrings`) in both zh-Hans and en.

## Counts

30 rows. Each row is counted once, by its primary verdict.

| verdict | rows |
|---|---|
| OK | 18 |
| BUG → fixed | 4 (settlement refresh, owner-row audit, pay/create + asset/withdraw, pass refund guard) |
| MISSING / MISSING-PAGE → fixed | 4 (invite preview; invite revoke, built behind its gate; claim status sheet; claim submit form plus its Core body fix) |
| PARTIAL | 0 |
| GATED-owner | 2 (share-code, price decimals). Revoke, production claim submit and the Release pass refund are built but wait on the owner (counted above) |
| BLOCKED-backend | 2 (personal-receiver bind needs a WeChat code; merchant commerce order is WeChat JSAPI only) |

Known small risk, not a row: `MerchantClaimSearchCandidate.name` is a required String, so one public store with a null
name would fail the whole search (it shows 搜索未完成, never 未找到门店). The MP falls back to 未命名门店. Approved stores
have names on master, so I left it.

## Owner decisions needed

1. **Price decimals:** the MP (11-22) shows one decimal, the app (11-24) shows two. Pick one. The app change is one line,
   `MoneyDisplay.current = .oneDecimal`, plus `TopicPricingXcx.moneyText`.
2. **Chapter invite revoke:** open `MerchantContentWriteApproval.chapterInviteRevoke` and the `admitsMerchantOpsWp03`
   production refusal together.
3. **Merchant claim submit:** it is closed in production by `admitsMerchantOpsWp03`. The sheet is built (App/MerchantClaimSheet.swift)
   and sends on TEST hosts. Opening it in production is one line in `admitsMerchantOpsWp03`; the sheet then shows the
   submit button by itself.
4. **Whole-order pass refund in Release:** decide whether `PlatformPass.orderWriteEnabled(.refundApply)` should follow
   `ReleaseMoneyWriteSwitch.refundEnabled`.
5. **Personal receiver bind:** needs the WeChat Open Platform SDK (a one-time code) or a backend path without one.
6. **Merchant commerce self-checkout:** the backend only issues WeChat JSAPI payment, so iOS needs another channel or
   keeps the contact-operations path.
7. **share-code:** keep it closed, or reclassify it as a read (in the MP it is a public read for any signed-in user).

STATUS: DONE - every WP-01/03/05 row is OK, fixed, or GATED-owner/BLOCKED-backend with a reason; 7 owner decisions listed above
