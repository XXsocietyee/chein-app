# G2-api-player: player API contract audit (app vs MP vs backend)

- Branch: `parity/g2-api-player`, created from `origin/ui/combined-r7` (`d0c4d6b`, 2026-11-30)
- Source of truth: `XXsocietyee/chengyin` `master` `fa8a9d00`. MP is `chengyinhub-xcx/`. Backend controllers are `chengyinhub-admin/.../web/controller/api/`.
- Method:
  1. Built three indexes from the code:
     - every backend endpoint, from the `@*Mapping` annotations (1,868);
     - every `"/api/..."` literal in app `Core/` and `App/` (6,860 literals);
     - every `/api/...` literal in MP JS (734 unique paths).
  2. Cross-checked the three indexes by path.
  3. Five verifiers traced the player areas by hand. They read the Swift request builders, CodingKeys and envelope handling, the Java signature and `ajax.put` fields, and the MP page and request code.
- No network calls were made, and no production server was called.
- Paths below are short. `BE` means `chengyinhub-admin/src/main/java/com/chengyinhub/web/controller/api/`.

## Path-level cross-check

- **MP → app.** Every player-area MP API path also appears in the app, except the following:
  - `/api/getwxbindphone`: needs the WeChat MP `getPhoneNumber` button, so N/A in a native app.
  - `/api/common/img/*`: an MP image-rendition URL helper, not a client call.
  - `/api/media/asset` (bare): the app calls `/api/media/asset/{id}`.
  - The rest are game/merchant pages owned by other lanes.
- **App live table → backend.** 338 of the 984 routes that `Core/ChinaReviewedRouteCapability.swift` marks `.liveInProduction` have **no route on chengyin master**.
  - The table was last checked against a different backend branch (`integration/backend-app-r2` `5c2017eef`, see `docs/release/completeness-matrix.md:47`). That branch is not on chengyin master.
  - By prefix: `im` 75, `friend` 32, `merchant` 31, `city-game` 26, `club` 26, `reward-pledge` 15, `topic` 14, `native` 12, `workshop` 12, `channels` 10, others fewer.
  - Player-scope examples:
    - `/api/im/{roles,search,read-receipt,read-state,mute-state,mute-receipt,unread-summary,appeals,…}`
    - `/api/user/follow-list`
    - `/api/registration/original-event`
    - `/api/coupon/command-receipt`
    - `/api/common/uploadOSS/receipt`
    - the whole `/api/creativesquare/*` family, which master **retires with HTTP 410** (`BE ApiCreativeSquareController.java:90-106`)
  - This is owner decision **O1** below.

## Verification table

Verdicts: OK / BUG / MISSING / PARTIAL / GATED-owner / BLOCKED-backend / N/A. A "fix" value is a commit on this branch.

### Auth, account, profile, upload

| item | MP evidence | app evidence | backend evidence | verdict | fix |
|---|---|---|---|---|---|
| SMS send `POST /api/sms/send` `{phone}` | utils/ui-state-request.js:49; deregister-flow.js:213 | Core/AuthChannelService.swift:103 | BE ApiLoginController.java:496 | PARTIAL: app maps errors by `errorCode`, which master never sends, so it shows a generic message instead of the server `msg` | — |
| Phone login `POST /api/login/phone` `{phone,code}` → `token`,`data{id,userType,avatar,nickname,role}` | (MP uses /api/login/code) | Core/AuthChannelService.swift:120 | BE ApiLoginController.java:507 | OK | — |
| `+1` numbers on SMS/phone login | — | Core/LocaleDisplay.swift:341 accepts `+1…` | BE `^1\d{10}$` (SmsVerificationService.java:52) | BLOCKED-backend: every +1 number gets 手机号格式不正确 (wrong phone format) | — |
| WeChat app login `POST /api/login/wechat/app` `{code}` | — | Core/WeChatAppAuth.swift:103,200 | BE ApiLoginController.java:583 | **BUG fixed**: commit used the roleless `/api/userInfo` account, so the stored role was cleared and cold restore failed | 107e99967 |
| Apple login `POST /api/login/apple` `{identityToken}` | — | Core/AuthChannelService.swift:126 | BE ApiLoginController.java:723 (no givenName/familyName) | OK: extra name fields are ignored, new accounts are named 城瘾用户 | — |
| `/api/userInfo` | — | Core/AuthService.swift:95; Core/Account.swift | BE ApiLoginController.java:265-293 (`appUser` has no `role`, and nickName/avatar are null) | PARTIAL: role comes from the stored login role, which is consistent with `/api/role/info` (same `ums_member.role` column). The role is never refreshed until re-login. | — |
| `/api/role/info` | utils/roleGuard.js:84 | Core/MemberHome.swift:148 | BE ApiRoleController.java:75 | OK | — |
| Logout `POST /api/logout` | pages/shezhi/shezhi.js:339 | Core/AuthService.swift:100 | BE ApiLoginController.java:179 | OK | — |
| 401 / expired token | utils/transport/upload-client.js:62 | Core/AuthService.swift (HTTP 401 or code 401) | AuthenticationEntryPointImpl.java:30 | OK | — |
| Self profile `POST /api/user/info` | pages/gerenziliao/gerenziliao.js:583 | Core/ProfileEditService.swift:28,49 | BE ApiUmsMemberController.java:531 | OK | — |
| Profile save `POST /api/user/update` (JSON) | gerenziliao.js:701-714 (`name` omitted when unchanged) | Core/ProfileEditContracts.swift:184 | BE ApiUmsMemberController.java:650-690 (nickname uniqueness check whenever `name!=null`) | **BUG fixed**: default-nickname users got NICKNAME_TAKEN on any avatar or bio save | 6f93d297b |
| Nickname check/suggest | gerenziliao.js:252,314 | Core/ProfileNicknameAvailabilityService.swift:145 | BE ApiUmsMemberController.java:125,131 | OK | — |
| Profile review `GET /api/user/profile/review` | gerenziliao.js:670 | Core/ProfileCurrentReview.swift:190 | BE ApiUmsMemberController.java:756 | OK | — |
| Avatar upload `uploadOSS` bizType `image_1_1` | app.js:665 | Core/ProfileAvatarUpload.swift:178 | BE ApiCommonController.java:107; UploadImagePolicy | OK | — |
| Club post image upload bizType | square post-compose/index.js:448 `COMMUNITY_POST` | Core/ClubPostImageUpload.swift:181 sent `club_post_image` | BE UploadImagePolicy.java:36,288 rejects unknown bizType with 400 | **BUG fixed** | 7969c3718 |
| Media asset status/retry/list | upload-client.js:204,208 | Core/OwnMediaStatus.swift:60-90; Core/OwnMediaReview.swift:110 | BE ApiMediaAssetController.java:25,37 | OK | — |
| Deregister status/precheck/cancel/apply (SMS) | utils deregister-flow.js | Core/AccountPublishGapModels.swift:403-434 | BE ApiAccountDeregistrationController.java:46-104 | OK | — |
| Deregister for Apple-only / app-WeChat-only users (no phone) | precheck → WECHAT via wx.login | Core/AccountComplianceCoordinator.swift:310 | AccountDeregistrationServiceImpl.java:85 (SMS / WECHAT `wx_open_id` only) | BLOCKED-backend: these users cannot delete their account in the app (App Store 5.1.1(v) risk) | — |
| Checkout participant save before self-play | pages/topic/index/index.js:1796 `/api/user/address/action` `{fullName,mobilePhone,requestId}` | App/AppSession+PopupsClose.swift:104 sent `/api/user/update {realName,phonenumber}` | BE ApiUmsMemberController.java:827 (address); `/api/user/update` answers `{code:400}` with HTTP 200 | **BUG fixed**: app said 资料已保存 (saved) but nothing was saved. It now uses the participant writer and shows the server reason. | 0a4278b3d |

### Home, discovery, search, activity and topic detail

| item | MP evidence | app evidence | backend evidence | verdict | fix |
|---|---|---|---|---|---|
| Home 编辑精选 (editor's picks) / 主题 (topics) / 活动 (activities) streams (`/api/topic/list`, `/api/activity/list`) | pages/index/index.js:725,1134,731,757,1197 | Core/HomeFeedService.swift:26-45; Core/TopicService.swift:44 | BE ApiTopicController.java:2652; ApiActivityController.java:189 | OK: same params; backend ignores `sort_type`/`status` for both clients | — |
| List pagination `hasMore` | index.js:1156 uses `total` | Core/HomeFeedContracts.swift:86; Core/TopicService.swift:24 use `count >= size` | `data.total` present | PARTIAL: one extra empty page when total is a multiple of the page size | — |
| Topic/activity list cell fields | index.wxml | Core/TopicContracts.swift:93; Core/ActivitySummary.swift:29 | PublicTopicListVO, PublicActivityListVO | OK | — |
| Banners `/api/common/banner` | profile/index.js:1277 | Core/DiscoveryService.swift:21 | BE ApiCommonController.java:257 | OK | — |
| Categories `/api/category/list` | search2/index.js:444 | Core/SearchMapService.swift:22 | BE ApiCategoryController.java:36 | OK | — |
| Feature flags `/api/config/features` | app.js:219 | Core/LaunchFeatureFlags.swift:11 | BE ApiConfigController.java:52-91 | PARTIAL → fixed key list. Settings still does not hide 发票 (invoices) on `userInvoice=false`, as MP shezhi.js:68 does. | 38007d52d |
| Unified search `GET /api/search/unified` | search2/result/index.js:279 | Core/MapSearchPlayerService.swift:182 | BE ApiContentSearchController.java:54 | OK | — |
| Search lanes (topic/activity/club/merchant/template) | utils/discover-search.js:202-224 | App/GlobalSearchLinksAndTemplates.swift:314-345 | BE controllers | OK | — |
| Activity detail `/api/activity/info` | scene-play-activity-detail/index.js:233 | Core/ActivityService.swift:35 | BE ApiActivityController.java:1331 | OK | — |
| Topic detail `/api/topic/info-to-user` code 404 (hidden/delisted/under review) | pages/topic/index/index.js:2412 (terminal refusal page) | Core/TopicService.swift:62 → `.failed` | BE ApiTopicController.java:2627 `AjaxResult(404,"主题活动不存在")` | **BUG fixed**: now shows the refused/返回 (back) page instead of a retryable failure | 2dd1802c2 |
| Official events list/detail | pages/activity/list/index.js:196,242 | Core/OfficialEventService.swift:20 | BE ApiOfficialEventController.java:142,202 | OK | — |
| `/api/native/home` (private home) | — | Core/PrivateHomeService.swift:7 (grant-gated) | missing | BLOCKED-backend | — |

### Registration, orders, tickets, refunds, invoices

| item | MP evidence | app evidence | backend evidence | verdict | fix |
|---|---|---|---|---|---|
| Quote `POST /api/registration/quote` (JSON) | pages/activity/baoming/baoming.js:1203 | Core/RegistrationContracts.swift:27 | BE ApiRegistrationController.java:104 | OK | — |
| Create `/api/registration/create` | baoming.js:1446 | Core/RegistrationContracts.swift:222 | BE ApiRegistrationController.java:140 | GATED-owner: shapes match | — |
| payment-readiness / pay / pay/app / xpay/confirm | baoming.js:2042,1519 | Core/OrderLifecycleDormantAdapter.swift:14 | BE ApiRegistrationController.java:127-253 | GATED-owner | — |
| My orders `/api/registration/list` owner_type=3 | scene-member-order-history/index.js:205 | Core/ProfileService.swift:59 | BE ApiRegistrationController.java:476 (unpaged, `startPage()` commented out) | OK | — |
| Ticket wallet `/api/registration/list` owner_type 1/2 | subpackageMember/signup/index.js:535 | Core/TicketWalletService.swift:20 | same, unpaged | **BUG fixed**: with >10 tickets the app re-requested pages 2..10 and duplicated rows (the MP has the same flaw) | da2e124ac |
| Order detail / my-joined / explore-completion | order-detail:1000; mycanyu.js:171 | Core/ProfileService.swift:71; Core/PlayerJourneyService.swift:21 | BE ApiRegistrationController.java:400,547,420 | OK | — |
| Order center detail | order-center-entry/index.js:12 | Core/OrderCenterDetailService.swift:44 | BE ApiOrderCenterController.java:17 | OK | — |
| Ticket entry code, single seat `/api/verify/dyncode/issue` | pages/play/components/scene-qr-ticket/index.js:143 | Core/OrderLifecycleDormantAdapter.swift:37; Core/VerificationCodePresentation.swift | RegistrationTicketApplication.java:112 | OK | — |
| Ticket entry code, **multi-seat** (orderNum>1) | scene-qr-ticket:146-160 (seat picker → `seatNo`) | app never sends `seatNo`; receipt requires `code`; type check only accepts `activity`/`topic` | RegistrationTicketApplication.java:83-90 (`requiresSeatSelection`, `seatCount`); codeType `topic_seat_N` | **BUG (open)**: multi-seat tickets show 无效 (invalid). Plan in "Open items" below. | — |
| Entry-code error text | scene-qr-ticket:152 shows `res.msg` | VerificationCodePresentation.swift:153 maps to `.failed` | `AjaxResult.error(msg)` | PARTIAL | — |
| Cancel unpaid / cancel-refund | participation-detail:637,567 | Core/OrderLifecycleCoordinator.swift:3-31 | BE ApiRegistrationController.java:310,345 | OK / GATED-owner (refund switch; note that the free-order "取消报名" (cancel signup) is also behind it) | — |
| Seat invite/claim/claim-phone/mine | subpackageJourney/utils/journey-api.js:50-56; signup/index.js:509 | Core/JourneyLoopSource.swift:270; Core/TicketWalletService.swift:162 | BE ApiRegistrationSeatInvitationController.java:39-88 | OK | — |
| `seatClaimPhone(token:)` → `/claim-phone/{token}` | not called | Core/JourneyLoopSource.swift:308 | no route | MISSING (dead code, no callers) | — |
| Bundle refund `/api/free-explore/bundle/order/refund` | not called | App/BundleRefundTransport.swift:63 | absent | BLOCKED-backend (gated) | — |
| Invoices titles/eligible/list/detail/request | subpackageMember/utils/user-invoice.js:81-91 | Core/InvoiceLaunchService.swift:36-190 | BE ApiUserInvoiceController.java:40-126 | OK (writes GATED-owner) | — |
| Invoice command routes | not called | Core/InvoiceLaunchContracts.swift:286 | absent | BLOCKED-backend (gated off) | — |
| `/api/registration/original-event` | not called | Core/ProfileOrderEventHost.swift:8, marked live | absent | MISSING (dead code; wrong live mark, see O1) | — |
| Cart list/settlement | not called by MP | Core/WalletCommerceService.swift:72 | BE ApiCartController.java:39 | N/A (gated) | — |

### Coupons, points, membership/passes, invites

| item | MP evidence | app evidence | backend evidence | verdict | fix |
|---|---|---|---|---|---|
| My coupons `/api/coupon/myrecvlist` | scene-game-coupon-wallet/index.js:144 | Core/AccountCollectionService.swift:34 | BE ApiCouponController.java:299 | OK | — |
| Coupon QR / status poll | subpackageMember/coupon-qr/index.js:187,374 | Core/OrderLifecycleDormantAdapter.swift:41; Core/OrderLifecycleService.swift:26 | BE ApiCouponController.java:398,446 | OK | — |
| Coupon usability | — | Core/WP07CommerceClient.swift:44 | BE ApiCouponController.java:573 | OK | — |
| Points list / rules / weekly / ledger | points-history/index.js:29; profile/index.js:1697,1491; invite-history:250 | Core/WalletCommerceService.swift:18-38; Core/ProfileWeeklyPoints.swift:4 | BE ApiPointsController.java:40,70; ApiUmsMemberController.java:168,215 | OK | — |
| Pass overview `GET /api/platform-pass` | market/membership/index.js:81; passes:77; pass-order:103 | Core/PlatformPass.swift:96 (called from App/MPParityPassSession.swift:766) | BE ApiPlatformPassController.java:38 (read) | **GATED-owner**: the path is in no production admission set (Core/ChinaReviewedRouteCapability.swift:111 admits only `/orders`), so the membership page cannot load. See O3. | — |
| Pass orders list/detail | passes:145; pass-order:45 | Core/PlatformPass.swift:177 | BE ApiPlatformPassController.java:67,73 | OK | — |
| Pass purchase/pay/confirm/cancel/refund; product quote/order/pay | utils/platform-pass-pay.js; market/pass | Core/PlatformPass.swift:236-330 | BE ApiPlatformPassController / ApiMarketingProductController | GATED-owner: shapes match | — |
| Product list/detail/orders/gifts | market/passes:141; market/pass:54 | Core/PlatformPass.swift:114-140 | BE ApiMarketingProductController.java:49-122 | OK | — |
| Gift claim | market/gift/index.js:109 | Core/PlatformPassGiftClaimSource.swift:38 | BE ApiMarketingProductController.java:110 | OK | — |
| Referral landing / token / affiliate summary | journey-api.js:46-48; promo/index.js:16 | Core/JourneyLoopSource.swift:162-249 | BE ApiReferralLandingController; ApiMarketingAttributionController; ApiPlayerAffiliateController | OK | — |
| Attribution claim after order | utils/commerce/referral.js:74 via baoming.js:1512 | hidden on purpose (Core/G6CapabilitySource.swift:74) | BE ApiMarketingAttributionController.java:47 | MISSING / GATED-owner (O4) | — |
| Invite list / setInviter | invite-history:245; pages/index/index.js:454 | Core/SocialAccountService.swift:41; Core/DoorReferralService.swift:54 | BE ApiUmsMemberController.java:480,775 | OK | — |
| Publisher identity / reputation / appeals | utils/publisher-identity.js:90; appeal-mine:41 | Core/PublisherIdentityRegistration.swift:20; Core/MemberScoreAppealReadContracts.swift:14 | BE ApiMemberIdentityController; ApiMemberAccountController | OK | — |

### Messages/IM, square, likes/favorites, comments, reports

| item | MP evidence | app evidence | backend evidence | verdict | fix |
|---|---|---|---|---|---|
| IM conversation list | subpackageB/pages/im/list/index.js:117 | Core/MessagingService.swift:35 | BE ApiImController.java:34 | PARTIAL: app drops the `lastMsgText` preview line on purpose (O6) | — |
| IM history / incremental / send / send-receipt / read / mute / delete / block / report / start / unread-total | im/chat/index.js:332-1045 | Core/MessagingService.swift; Core/MessageActionService.swift; Core/IMConversationSafety.swift; Core/IMUnreadTotal.swift | BE ApiImController.java:54-272 | OK | — |
| IM channel desk routes (`/api/im/roles`, `search`, `chain/*`, `moderation/*`, `appeals`, `webhook/*`…) | none | App/BeGapImDesk.swift:140-250 reached from App/ClubDetailView.swift:377 | not on master | BLOCKED-backend: a live club-overview row whose every call fails on master (O1/O5) | — |
| Square feed / detail / publish / like / bookmark / delete / comments | utils/community-post-api.js:214-300 (v1 shim) | Core/SquareService.swift; Core/SquareWorkspaceService.swift:118; Core/SocialActionContracts.swift:160-187 | BE ApiCommunityPostController.java:44-179 | OK | — |
| 我的收藏 → 帖文 tab (saved posts) | pages/mylike/mylike.js:191 → `GET /api/v1/community/me/bookmarks` | Core/AccountCollectionService.swift:21 `POST /api/creativesquare/list` | BE ApiCreativeSquareController.java:90 → **410** | **BUG (open)**: the tab always fails. Plan in "Open items". | — |
| 取消收藏 (remove) a saved post | mylike.js:622 → `DELETE /api/v1/community/posts/{id}/actions/BOOKMARK` | Core/ProfileFavoriteRemoval.swift:169,221 (legacy `info`+`bookmark`) | 410 | **BUG (open)**: same migration | — |
| Roam 发到广场 (share a walk to the square) | pages/roam/index.js:5185 via v1 shim | Core/RoamSquareShare.swift:97 → `api/creativesquare/action` | 410 | BUG (open, G1-adjacent; see "for G1") | — |
| Topic like/unlike `/api/topic/like` | pages/topic/index/index.js:627 | Core/TopicLikeHostController.swift:23 | BE ApiTopicController.java:1844 | **BUG fixed**: the builder replaced the URL path, dropping the production `/prod-api` base path, so likes went to the host root. The same fix covers the beta-graduate/transfer-to-club requests. | ecead0236 |
| `like_list` | mylike.js:265 | Core/AccountCollectionService.swift:15 | BE ApiTopicController.java:2881 | OK | — |
| Follow | square/detail:436 | Core/SocialActionContracts.swift:146 | BE ApiUmsMemberController.java:912 | OK | — |
| POI comment list/delete; topic/activity rating | nearby/index.js:965; poi-detail:645 | Core/RoamPlaceCommentClient.swift:51; Core/ContextualReviews.swift:28 | BE ApiCommentController.java:107,243,339 | OK | — |
| POI review add `request_id` | nearby/index.js:1059 | App/RoamPlaceExtrasProduction.swift:136 (no `request_id`) | BE ApiCommentController.java:118 dedups on it | PARTIAL: a retry can post twice (G1-owned file, see "for G1") | — |
| Trust report submit | report-sheet/index.js:118 | Core/UGCContentSafetyService.swift:370-389 (new `requestId` each build) | BE ApiCommunityTrustController.java:38 | PARTIAL: retries are not idempotent | — |
| Report taxonomy/mine/detail/appeal | report-common/taxonomy.js:22; report-detail:107 | Core/MemberReportProgressContracts.swift:148; Core/CommunityTrustPlayerService.swift:215 | BE ApiCommunityTrustController.java:55-94 | OK | — |
| Content audit timeline/appeal/receipt; guard appeal; IM audit detail | subpackageA/pages/myproject/index.js:810-937; guard-appeal.js | Core/PlayCreatorTailRoutes.swift:22-300; App/IMReviewAuditReader.swift:34 | BE ApiAuditController.java:31-130 | OK | — |

## Open items (not fixed here, with exact plans)

1. **Multi-seat entry code** (tickets, launch-visible). Four changes are needed:
   - `OrderLifecycleRequestContract.issueTicket` takes an optional `seatNo`.
   - `VerificationCodeReceipt` accepts `{requiresSeatSelection:true, seatCount}` without `code` and surfaces a seat-choice state.
   - The ticket type check accepts `^(activity|topic)_seat_N$` with N equal to the requested seat.
   - `App/ReviewedPlayerWriteLeases.swift:104-108` must allow an optional positive `seatNo` field.

   I did not do this because it adds a failure case and a picker state across Core and App views, and it is too risky without a compiler in this session.
2. **Saved posts → v1** (`GET api/v1/community/me/bookmarks?limit&cursor`, decoded as `{items,hasMore,nextCursor}`) and removal via `DELETE api/v1/community/posts/{id}/actions/BOOKMARK`. These also need:
   - `AccountCollectionPostAccumulator` to accept `.communityV1`;
   - a v1 branch in `AccountCollectionFavoritesPageModel.resolvePosts`;
   - the cursor book (`Core/CommunityV1Wire.swift:141` `CommunityPageBook`).

   The route is already admitted (Core/ChinaReviewedRouteCapability.swift:337).
3. **Ticket entry-code and SMS/login rejection text**: show the server `msg` as the MP does (scene-qr-ticket:152; AuthChannelCoordinator.swift:185).
4. **List `hasMore` from `total`** (HomeFeedContracts.swift:86, TopicService.swift:24).
5. **Trust report idempotency**: keep the `requestId` across a retry (UGCContentSafetyService.swift:383).
6. **Settings 发票 (invoices) entry**: hide it when `userInvoice` is not true (MP shezhi.js:68). The key is now decoded.

## For G1 (game-page files; not edited)

- `App/RoamPlaceExtrasProduction.swift:136`: POI review publish omits `request_id`. The backend dedups on `[A-Za-z0-9_-]{16,64}`. Add it to `PlayerContentMPContract.commentAdd`.
- `Core/RoamSquareShare.swift:97` (roam share to square) still calls retired `api/creativesquare/action` (410). Move it to the v1 guideline → ack → upsert → publish chain that `SquareWorkspaceService` already has.
- `Core/MerchantCoopCoverageA.swift:25,41` (ops lane) sets `parts.path = "/" + …`, which drops `/prod-api`. Same class of bug as ecead0236.

## Owner decisions needed

- **O1.** 338 routes marked `.liveInProduction` do not exist on chengyin master. Either merge the backend branch the app was verified against into master, or re-mark those routes and hide their entries. This includes the IM channel desk, friends, `/api/user/follow-list` and `/api/creativesquare/*` (410).
- **O2.** No in-app account deletion for phone-less Apple-only or app-WeChat-only users (backend supports SMS/WECHAT-openid only). This is an App Store 5.1.1(v) risk. Backend work is needed.
- **O3.** Admit `GET /api/platform-pass` (read-only overview) for China production. Without it the membership/pass page cannot load. Proposed: add `platformPassOverviewReadGrant = ["/api/platform-pass"]` next to `platformPassOrderReadGrant`. Not flipped here, because it is a production admission gate.
- **O4.** Referral attribution claim after an order is hidden in the app (G6CapabilitySource.swift:74). App orders are never attributed. Should it be enabled?
- **O5.** The club overview "IM desk" row (App/BeGapImDesk.swift via ClubDetailView.swift:377) is live and every call fails on master. Should it be hidden?
- **O6.** Inbox preview line (`lastMsgText`): the MP shows it and the app hides it.
- **O7.** `+1` phone numbers are offered in the login picker, but the backend accepts only `^1\d{10}$`.
- **O8.** Money gates stay as they are: registration create/pay, cancel-refund (which also blocks the free-order cancel), pass and product purchase, invoice writes.

## Counts

There are 77 rows.

| verdict | rows |
|---|---:|
| OK | 44 |
| BUG fixed | 7 |
| BUG open | 4 |
| PARTIAL | 8 (the feature-flag key list is fixed in 38007d52d) |
| MISSING | 3 |
| GATED-owner | 4 |
| BLOCKED-backend | 6 |
| N/A | 1 |

The fix commits are da2e124ac, 107e99967, 6f93d297b, 7969c3718, 2dd1802c2, ecead0236, 0a4278b3d and 38007d52d. Each code fix has a unit test in Tests/CoreTests, except 0a4278b3d (an App closure) and 38007d52d (key list only).

STATUS: PARTIAL - 8 player API contract fixes (WeChat role restore, profile save nickname, club post upload bizType, topic 404 refusal, /prod-api loss on topic like, checkout participant save, ticket wallet duplicates, feature keys); multi-seat entry code and saved-posts v1 migration remain open, and 338 live-marked routes are missing on chengyin master (owner).
