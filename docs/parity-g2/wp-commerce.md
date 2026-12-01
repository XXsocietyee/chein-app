# G2-wp-commerce: WP-04 (coop invites, creative-square delete) and WP-07 (commerce §16–§17)

Branch `parity/g2-wp-commerce` from `origin/ui/combined-r7` (f2dec317e). Source of truth: XXsocietyee/chengyin `master`
(fa8a9d00): MP in `chengyinhub-xcx/`, backend in `chengyinhub-admin/.../controller/api/`.

`docs/release/completeness-missing.md` is stale for both packages. Most "not wired" rows already have client code on
this tree. Each row below was traced again: MP page → request → backend controller → app call site and states.

Abbreviations: MP = `chengyinhub-xcx/`, BE = `chengyinhub-admin/src/main/java/com/chengyinhub/web/controller/api/`.

## Key findings

1. **The backend retired the legacy square routes.** `ApiCreativeSquareController.java:90-101` answers HTTP 410 GONE
   (`旧版广场接口已停用，请更新客户端后使用社区帖文`) for `/api/creativesquare/{list,info,action,bookmark,delete,report,like}`.
   The MP still names these URLs, but `utils/community-post-api.js:229-272` translates them to `/api/v1/community/*`
   (`/me/bookmarks`, `/posts/{id}` DELETE with `{expectedVersion, requestId}`, and so on). The app's v1 delete
   (`Core/SquareDeletionFlow.swift`) matches the MP. The app's direct legacy calls do not (see row W4-06).
2. **WP-07 has almost no MP counterpart.** The MP never calls `/api/marketing/group-checkout/*`,
   `/api/marketing/product/activate` or `/api/coupon/usability`. These are owner-doc §16–§17 requirements. The MP sends
   group/school products (kind 5/6) through `product/quote` → `purchaseRoute=2` → 去报名 (`baoming?activityId&ticketId`).

## Table

| id | item | MP evidence | app evidence | backend evidence | verdict | fix commit |
|---|---|---|---|---|---|---|
| W4-01 | coop/invite: original-request list `GET /api/coop/invite/requests` (cursor `before`, `limit=20`) | `pages/coop/invite/index.js:309-313`, `pages/coop/utils/coop-invite-request.js:51-113` | `Core/CooperationFlowService.swift:16,41,53-58`; `App/CooperationContextualViews.swift:247-279` (load + 加载更多, cursor guard) | `ApiCoopController.java:479-487` | OK | — |
| W4-02 | coop/invite: exact readback `GET /api/coop/invite/request?requestId=` | `pages/coop/invite/index.js:304-308,348` | `Core/CooperationFlowService.swift:14-15,55,85-87` (client case + id validation); **no App call site**. The app's `POST /api/coop/invite` body (`Core/CooperationFlowContracts.swift:326-332`) sends no `requestId`, so the backend takes the legacy non-idempotent path (`ApiCoopController.java:358-384`) and the app's sends never appear in the receipt list. | `ApiCoopController.java:469-476` | GATED-owner | — (the invite write is dormant: `requiresSeparateEnablement`, `CooperationFlowService.swift:194`. Add `requestId` + exact readback when the owner turns the invite write on.) |
| W4-03 | coop/invite: merchant 核销据点 `GET /api/coop/supply-stations?topicId&merchantMemberId` | `pages/coop/invite/index.js:603-618` (requiresSupplyStation, stations, retry) | `App/CoopInviteSupplyStationSection.swift:116-119`; `Core/CoopInviteSupplyStations.swift`; body key `supplyStationId` `Core/CooperationFlowContracts.swift:332` | `ApiCoopController.java:489-` | OK | — |
| W4-04 | coop/invite-detail: invitee read receipt `POST /api/coop/invite/read {id}` | `pages/coop/invite-detail/index.js:194-200` (received box only, once) | `App/CooperationInviteDetailView.swift:312-351` (received only; `.task(id:)` once per invite; retry on failure); `Core/CooperationFlowContracts.swift:303,316` | `ApiCoopController.java:534-` (`@RequestBody CoopInvite`, `id`) | OK | — |
| W4-05 | square/detail: author deletes own post | `pages/square/detail/index.js:742-777` → `utils/community-post-api.js:267-272` = `DELETE /api/v1/community/posts/{id} {expectedVersion, requestId}`; detail falls to the unavailable state, list marked dirty | `App/SquareDetailView.swift:484-487` → `Core/SquareDeletionFlow.swift:9-140` (same wire, stable requestId, unknown-result readback); approval `App/MPFirstSocialApprovals.swift:68-79` (on with the community writer) | v1 community controller; legacy `/api/creativesquare/delete` = 410 (`ApiCreativeSquareController.java:97-101`) | OK | — |
| W4-06 | square/detail legacy fallback: `POST /api/creativesquare/delete` for `.legacySquare` posts | MP never sends it raw (translated to v1, see W4-05) | `App/SquareDetailView.swift:488-492,749-766`; `Core/SocialActionContracts.swift:255-327` | 410 GONE (`ApiCreativeSquareController.java:97-101`) | OK (unreachable) | — Legacy posts only load through `/api/creativesquare/info`, which is also 410, so this branch never shows. Cleanup can wait. |
| W4-07a | mylike 帖文 tab: favorites list, open a saved post, its comments | `pages/mylike/mylike.js:187-197` → `community-post-api.js:229-249` = `GET /api/v1/community/me/bookmarks {limit, cursor}` (cursor per page, 分页游标已失效 when unknown); detail `GET /api/v1/community/posts/{id}` | Before: `POST api/creativesquare/list favorite_only=1` only, so a load error on the current backend. After: `Core/AccountCollectionService.swift` `favoritePosts` falls back to `SquareService.mine(.bookmarks)` once the legacy list answers 410 (then stays on v1), numbered pages map to server cursors per token, an unread page is refused; `AccountCollectionPostPage.serverHasMore` drives continuation; `AccountCollectionPostPagination` and `ProfileFavoritesReader.selectPost` accept one generation per collection (legacy or v1); `ProfileFavoriteDetailReader` reads v1 comments through `SquareService.comments(route:)`. Transport: GET `api/v1/community/*` is already admitted for the player square grant (`App/ReviewedPlayerWriteLeases.swift:98-99`) and in production (`socialRoamOwnerGrant`, `Core/ChinaReviewedRouteCapability.swift:337`). | Legacy list/info 410 GONE (`ApiCreativeSquareController.java:90-101`); v1 community controller | BUG → fixed | 4e2e6eb95 |
| W4-07b | mylike 帖文 tab: 取消收藏 on a v1 row | `mylike.js:612-640` → `DELETE /api/v1/community/posts/{id}/actions/BOOKMARK {requestId}` | `ProfileFavoriteRemovalController.isAvailable(post:)` accepts legacy rows only, so the in-list button is hidden on v1 rows (fails closed). A v1 row can still be un-bookmarked from its detail page (`App/SquareDetailView.swift:689`, the v1 BOOKMARK action under the square grant). | `/api/creativesquare/bookmark` and `/info` are 410 | GATED-owner | — The removal write is an exact, separately reviewed grant whose legacy routes are pinned by `Tests/ContractChecks/test_profile_favorite_removal*.py` and its dedicated transport (`Core/ProfileFavoriteRemovalAccess.swift`). Moving it to the v1 BOOKMARK delete changes that reviewed write grant, so it needs owner/security sign-off. |
| W4-08 | merchant/relation and talent/list rows ("not wired: /api/creativesquare/delete") | No delete on either page (grep: the only delete is `pages/square/detail/index.js:757`) | — | — | OK (stale row) | — |
| W7-01 | §17.4 / 十六-04 / 十六-07 group/school product (kind 5/6) price and checkout | `subpackageMember/market/pass/index.js:79-110` + `subpackageMember/utils/market-view.js:85-95`: `product/quote` → route 2 → 去报名 with `checkout.activityId/ticketId`; no local price | `App/MPParityPassSession.swift:616-668`: `POST /api/marketing/group-checkout/quote {productId, quantity}` shows the server tier and `quote.payAmount` (`Core/WP07CommerceClient.swift`), then 去报名 opens the native baoming route with the quoted activity/ticket (`App/PassMarketViews.swift:828-835`) | `ApiMarketingGroupCheckoutController.java:38-42`; `MarketingGroupCheckoutServiceImpl.java:80-95,225-260` (fields `productName, productKind, activityId, ticketId, quote.payAmount, quote.marketingAdjustments`) | OK | — |
| W7-02 | same page, guest | `market/pass/index.js:83`: no session → `buy.state='login'` (登录后购买) | Before: no token → `groupQuote=.failed`, `buy=.unavailable` ("报价没有加载出来"). After: `.signIn`, no request | Backend needs a member (`requireAppMemberId`) | BUG → fixed | dbd1766d5 |
| W7-03 | same page, quote refused by the server (off sale, not started, …) | `market/pass/index.js:99-104`: `reasonText(res.reasonCode)`, no button; only a network failure gives 报价暂不可用 + 重试 (`:106-109`) | Before: every error → `.requote` (retry that repeats the refusal). After: `WP07CommerceRejection(code, reasonCode)` → `.unavailable(reason: G6Copy.productReason(code))` (same copy table, default 暂不可购买); body code 401 → `.signIn`; transport errors keep `.requote` | Exception handler puts `reasonCode` at top level (`ApiMarketingGroupCheckoutController.java:51-57`) | PARTIAL → fixed | dbd1766d5 |
| W7-04 | §17.4 group/school create `POST /api/marketing/group-checkout/create` | Not called by the MP (the order is made by the registration flow, `pages/activity/baoming`) | `Core/WP07CommerceClient.swift` `create` throws `.closed`; gated note in `App/WP07CommerceViews.swift` `GroupCheckoutPanel` | `ApiMarketingGroupCheckoutController.java:44-48` (needs requestId, quoteSign, realName, phone, signup consent) | GATED-owner | — |
| W7-05 | §17.1 first-play activation `POST /api/marketing/product/activate?topicId=` | Not called by the MP; `market/pass` has no 首次使用时激活 block | `Core/WP07CommerceClient.swift` `activate` throws `.closed`; panel not drawn (`App/PassMarketViews.swift:780`) | `ApiMarketingProductController.java:104-107` | GATED-owner | — |
| W7-06 | §17.6 coupon usability `POST /api/coupon/usability` | Not called by the MP; `pages/activity/baoming/baoming.wxml:120-137` shows only the reward coupon from the quote | Client `Core/WP07CommerceClient.swift` `usability()`; closure passed in `App/SessionRegistrationSheet.swift:18-21`; `CouponUsabilitySection` exists but is not drawn and `reloadCoupons()` has no caller (`App/RegistrationSheetView.swift:1105`). `couponDeductYuan` stays 0. | `ApiCouponController.java:572-585` | OK (matches MP: nothing shown) | — |
| W7-07 | roll-ups 十七, 十三-08, 十三-09, 十六, 十一-16 | — | — | — | OK for the WP-07 children (十六-12/13/14 belong to WP-08) | — |

Real-phone checks on the pass page (W7-01..03): the quote reruns on every appear (`PassDetailHost .task`), so a sign-in or
account switch that happens while the page is covered re-quotes, like MP `onShow` identity check
(`market/pass/index.js:76`). Cancellation keeps the previous state. The quote is a read, so a double tap cannot create
anything.

## For G1 / other lanes

- Legacy `/api/creativesquare/info` is still called by `Core/SquareWorkspaceService.swift:70` (edit load of a legacy
  post) and `Core/ProfileFavoriteRemoval.swift:169` (W4-07b). Both are 410 on the current backend. Square/content lane.
- `Core/ChinaReviewedRouteCapability.swift:1173` still marks `/api/creativesquare/list` `.liveInProduction`. The backend
  retired it, and the route table should follow once the owner confirms.

## Counts

| verdict | count |
|---|---|
| OK | 9 |
| BUG fixed | 2 (W7-02, W4-07a) |
| PARTIAL fixed | 1 (W7-03) |
| BUG / PARTIAL / MISSING open | 0 |
| GATED-owner | 4 (W4-02, W4-07b, W7-04, W7-05) |
| BLOCKED-backend | 0 |

Verification: `python3 tools/check_scaffold.py` passes. The Tests/ContractChecks suites for account collection,
mylike, favorite removal, square and backend sync pass with `python3 -m unittest`. Swift was not compiled: no
toolchain in this lane, and download.swift.org is blocked by the proxy. New or updated unit tests:
`WP07CommerceClientTests`, `WP07CommerceLeaseTests`, and
`AccountCollectionPostTests.testRetiredLegacyListFallsBackToV1BookmarkCursorPages`.

## Owner decisions needed

1. W4-07b: approve moving the saved-post removal grant to `DELETE /api/v1/community/posts/{id}/actions/BOOKMARK
   {requestId}` with a `GET /api/v1/community/posts/{id}` readback (MP parity). Until then, v1 favorites are removed from
   the post detail page.
2. W4-02: when the coop invite write is turned on, send MP's `requestId` and add the exact readback.
3. W7-04 / W7-05: `group-checkout/create` and `product/activate` have no MP caller. Keep them closed, or define the
   native flow (the MP buys group/school through registration).
4. W7-06: coupon usability has no MP screen. Keep it undrawn, or approve a read-only section on the sign-up sheet.
5. Route table: mark `/api/creativesquare/list|info|bookmark|delete` retired to match the backend's 410.

STATUS: DONE - every row is OK, fixed (W7-02, W7-03, W4-07a) or GATED-owner with a reason (W4-02, W4-07b, W7-04, W7-05); Swift not compiled in this lane
