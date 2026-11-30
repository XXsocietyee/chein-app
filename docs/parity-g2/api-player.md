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
| SMS send `POST /api/sms/send` `{phone}` | utils/ui-state-request.js:49; deregister-flow.js:213 | Core/AuthChannelService.swift:103 | BE ApiLoginController.java:496 | GATED-owner (O9): the app maps errors by `errorCode`, which master never sends, so it shows a generic message instead of the server `msg`. It keeps raw server text out of the UI on purpose, and Tests/CoreTests/AuthChannelServiceTests.swift:142 (`…WithoutRawMessage`) guards that. Showing `msg` as the MP does is an owner policy choice. | — |
| Phone login `POST /api/login/phone` `{phone,code}` → `token`,`data{id,userType,avatar,nickname,role}` | (MP uses /api/login/code) | Core/AuthChannelService.swift:120 | BE ApiLoginController.java:507 | OK | — |
| `+1` numbers on SMS/phone login | — | Core/LocaleDisplay.swift:341 accepts `+1…` | BE `^1\d{10}$` (SmsVerificationService.java:52) | BLOCKED-backend: every +1 number gets 手机号格式不正确 (wrong phone format) | — |
| WeChat app login `POST /api/login/wechat/app` `{code}` | — | Core/WeChatAppAuth.swift:103,200 | BE ApiLoginController.java:583 | **BUG fixed**: commit used the roleless `/api/userInfo` account, so the stored role was cleared and cold restore failed | 107e99967 |
| Apple login `POST /api/login/apple` `{identityToken}` | — | Core/AuthChannelService.swift:126 | BE ApiLoginController.java:723 (no givenName/familyName) | OK: extra name fields are ignored, new accounts are named 城瘾用户 | — |
| `/api/userInfo` | — | Core/AuthService.swift:95; Core/Account.swift | BE ApiLoginController.java:265-293 (`appUser` has no `role`, and nickName/avatar are null) | BLOCKED-backend: role comes from the stored login role, which is consistent with `/api/role/info` (same `ums_member.role` column). The role is not refreshed until re-login, and a reinstall that keeps the Keychain token cannot restore it. The fix is one backend line: `view.put("role", …)` in `ApiLoginController.userInfoView`. The app already decodes `role` there (Core/Account.swift:18). Patching the session role from a page read in the app would change session authority. | — |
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
| List pagination `hasMore` | index.js:1156 uses `total` | Core/HomeFeedContracts.swift:86; Core/TopicService.swift:24 use `count >= size` | `data.total` present (`startPage()` + `getDataTable` on the paged list) | **BUG fixed**: `hasMore` now uses `total` (`pageNum*pageSize < total`) when the server sends it, and falls back to a full page | 7371018a6 |
| Topic/activity list cell fields | index.wxml | Core/TopicContracts.swift:93; Core/ActivitySummary.swift:29 | PublicTopicListVO, PublicActivityListVO | OK | — |
| Banners `/api/common/banner` | profile/index.js:1277 | Core/DiscoveryService.swift:21 | BE ApiCommonController.java:257 | OK | — |
| Categories `/api/category/list` | search2/index.js:444 | Core/SearchMapService.swift:22 | BE ApiCategoryController.java:36 | OK | — |
| Feature flags `/api/config/features` | app.js:219 | Core/LaunchFeatureFlags.swift:11 | BE ApiConfigController.java:52-91 | **BUG fixed**: the key list now matches the backend, and Settings shows 发票 (invoices) only when `userInvoice === true`, as MP shezhi.js:68 does | 38007d52d, 8b24f2351 |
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
| Ticket entry code, **multi-seat** (orderNum>1) | scene-qr-ticket:146-160 (seat picker → `seatNo`) | app never sends `seatNo`; receipt requires `code`; type check only accepts `activity`/`topic` | RegistrationTicketApplication.java:83-90 (`requiresSeatSelection`, `seatCount`); codeType `topic_seat_N` | **BUG fixed**: added the MP seat choice (选择本次出示的席位 · 本单共 N 席 · 确认席位并生成码), the `seatNo` field, `topic_seat_N` binding to the chosen seat, 此席已核销 (this seat already scanned), 重新选择席位 (choose another seat), and a lease that admits exactly `{registrationId, seatNo}` | 76f141c83 |
| Entry-code error text | scene-qr-ticket:152 shows `res.msg` | VerificationCodePresentation.swift (Envelope) | `AjaxResult.error(msg)` | **BUG fixed**: a refusal keeps the server reason (e.g. 该票已核销, ticket already redeemed) under 入场码没生成出来 (entry code not created) | 76f141c83 |
| Cancel unpaid / cancel-refund | participation-detail:637,567 | Core/OrderLifecycleCoordinator.swift:3-31 | BE ApiRegistrationController.java:310,345 | OK / GATED-owner (refund switch; note that the free-order "取消报名" (cancel signup) is also behind it) | — |
| Seat invite/claim/claim-phone/mine | subpackageJourney/utils/journey-api.js:50-56; signup/index.js:509 | Core/JourneyLoopSource.swift:270; Core/TicketWalletService.swift:162 | BE ApiRegistrationSeatInvitationController.java:39-88 | OK | — |
| `seatClaimPhone(token:)` → `/claim-phone/{token}` | not called | Core/JourneyLoopSource.swift:308 | no route | N/A: no caller in any flow. Unit tests pin the builder, so it was left in place. The live claim uses `/claim-phone` `{}` (OK row above). | — |
| Bundle refund `/api/free-explore/bundle/order/refund` | not called | App/BundleRefundTransport.swift:63 | absent | BLOCKED-backend (gated) | — |
| Invoices titles/eligible/list/detail/request | subpackageMember/utils/user-invoice.js:81-91 | Core/InvoiceLaunchService.swift:36-190 | BE ApiUserInvoiceController.java:40-126 | OK (writes GATED-owner) | — |
| Invoice command routes | not called | Core/InvoiceLaunchContracts.swift:286 | absent | BLOCKED-backend (gated off) | — |
| `/api/registration/original-event` | not called | Core/ProfileOrderEventHost.swift:8, marked live | absent | N/A: optional injection with no producer, and the order page keeps its quiet path without it. The wrong `.liveInProduction` mark is part of O1. | — |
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
| Attribution claim after order | utils/commerce/referral.js:74 via baoming.js:1512 | hidden on purpose (Core/G6CapabilitySource.swift:74) | BE ApiMarketingAttributionController.java:47 | GATED-owner (O4): hidden on purpose by the owner capability list | — |
| Invite list / setInviter | invite-history:245; pages/index/index.js:454 | Core/SocialAccountService.swift:41; Core/DoorReferralService.swift:54 | BE ApiUmsMemberController.java:480,775 | OK | — |
| Publisher identity / reputation / appeals | utils/publisher-identity.js:90; appeal-mine:41 | Core/PublisherIdentityRegistration.swift:20; Core/MemberScoreAppealReadContracts.swift:14 | BE ApiMemberIdentityController; ApiMemberAccountController | OK | — |

### Messages/IM, square, likes/favorites, comments, reports

| item | MP evidence | app evidence | backend evidence | verdict | fix |
|---|---|---|---|---|---|
| IM conversation list | subpackageB/pages/im/list/index.js:117 | Core/MessagingService.swift:35 | BE ApiImController.java:34 | GATED-owner (O6): the app drops the `lastMsgText` preview on purpose. The backend's latest-message query includes recalled messages (ImConversationMemberMapper.xml:101-105 `status != 2`), so showing it could reveal recalled text. Owner choice, or a backend filter. | — |
| IM history / incremental / send / send-receipt / read / mute / delete / block / report / start / unread-total | im/chat/index.js:332-1045 | Core/MessagingService.swift; Core/MessageActionService.swift; Core/IMConversationSafety.swift; Core/IMUnreadTotal.swift | BE ApiImController.java:54-272 | OK | — |
| IM channel desk routes (`/api/im/roles`, `search`, `chain/*`, `moderation/*`, `appeals`, `webhook/*`…) | none | App/BeGapImDesk.swift:140-250 reached from App/ClubDetailView.swift:377 | not on master | BLOCKED-backend: a live club-overview row whose every call fails on master (O1/O5) | — |
| Square feed / detail / publish / like / bookmark / delete / comments | utils/community-post-api.js:214-300 (v1 shim) | Core/SquareService.swift; Core/SquareWorkspaceService.swift:118; Core/SocialActionContracts.swift:160-187 | BE ApiCommunityPostController.java:44-179 | OK | — |
| 我的收藏 → 帖文 tab (saved posts) | pages/mylike/mylike.js:191 → `GET /api/v1/community/me/bookmarks` | App/AccountCollectionFavoritesView.swift (posts tab) → `SquareMineListView(.bookmarks)` → Core/SquareService.swift `mine` | BE ApiCommunityPostController.java:84 (`me/bookmarks`) | **BUG fixed**: the tab reads the v1 bookmarks with cursor paging. Rows open the v1 post detail. The legacy list remains only where community capabilities are absent. | 698ca96e3 |
| 取消收藏 (remove) a saved post | mylike.js:622 → `DELETE /api/v1/community/posts/{id}/actions/BOOKMARK` | the v1 detail opened from the tab gets `SocialActionCoordinator` (`postAction(.bookmark)` → v1 DELETE) | BE ApiCommunityPostController.java:133 | **BUG fixed**: 取消收藏 works from the opened post, as on MP detail. The list has no swipe-remove; pull to refresh drops the row. | d7eec5589 |
| Roam 发到广场 (share a walk to the square) | pages/roam/index.js:5185 via v1 shim | Core/RoamSquareShare.swift → `SquareWorkspaceService` guideline/ack/upsert/publish | BE ApiCommunityPostController.java:44,54 | **BUG fixed**: uses the same v1 chain as the MP shim (community-submit-progress). Keys come from the stable intent id, so a retry does not post twice. | 830625f40 |
| Topic like/unlike `/api/topic/like` | pages/topic/index/index.js:627 | Core/TopicLikeHostController.swift:23 | BE ApiTopicController.java:1844 | **BUG fixed**: the builder replaced the URL path, dropping the production `/prod-api` base path, so likes went to the host root. The same fix covers the beta-graduate/transfer-to-club requests. | ecead0236 |
| `like_list` | mylike.js:265 | Core/AccountCollectionService.swift:15 | BE ApiTopicController.java:2881 | OK | — |
| Follow | square/detail:436 | Core/SocialActionContracts.swift:146 | BE ApiUmsMemberController.java:912 | OK | — |
| POI comment list/delete; topic/activity rating | nearby/index.js:965; poi-detail:645 | Core/RoamPlaceCommentClient.swift:51; Core/ContextualReviews.swift:28 | BE ApiCommentController.java:107,243,339 | OK | — |
| POI review add `request_id` | nearby/index.js:1059 | Core/PlayerContentMPContract.swift `commentAdd(…requestID:)` now sends a valid `request_id`; the caller App/RoamPlaceExtrasProduction.swift:136 is G1-owned | BE ApiCommentController.java:118 dedups on it | PARTIAL (for G1): the contract is fixed here, and passing `requestID` at the G1-owned call site is a one-line change | 7c7e73e93 |
| Trust report submit | report-sheet/index.js:118 | Core/UGCContentSafetyService.swift `submitReport(…requestID:)`; App/UGCSafetyComponents.swift keeps one key per sheet until a definite result | BE ApiCommunityTrustController.java:38 (8-96 char key) | **BUG fixed** | af5df40f7 |
| Report taxonomy/mine/detail/appeal | report-common/taxonomy.js:22; report-detail:107 | Core/MemberReportProgressContracts.swift:148; Core/CommunityTrustPlayerService.swift:215 | BE ApiCommunityTrustController.java:55-94 | OK | — |
| Content audit timeline/appeal/receipt; guard appeal; IM audit detail | subpackageA/pages/myproject/index.js:810-937; guard-appeal.js | Core/PlayCreatorTailRoutes.swift:22-300; App/IMReviewAuditReader.swift:34 | BE ApiAuditController.java:31-130 | OK | — |

## Open items

There are no open app-side BUG rows. The rows left are owner gates (O-items) and backend work (BLOCKED-backend), each with a reason in its row.

## For G1 (game-page files; not edited)

- `App/RoamPlaceExtrasProduction.swift:136`: POI review publish omits `request_id`. `PlayerContentMPContract.commentAdd` now takes `requestID:` (7c7e73e93). Pass the attempt's id there when it matches `[A-Za-z0-9_-]{16,64}`.
- (done here, 830625f40) `Core/RoamSquareShare.swift` (roam share to square) now uses the v1 chain.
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
- **O9.** SMS/login rejections show generic copy because the app keeps raw server `msg` out of the UI by policy (a test guards this). The MP shows `msg` (e.g. 发送过于频繁，请稍后再试 "too many requests, try later", 验证码错误或已过期 "code wrong or expired", 账号已被冻结 "account frozen"). Should the app show it?
- **Backend asks.**
  - Add `role` to `/api/userInfo` (`userInfoView`) so a cold restore is authoritative.
  - Accept `+1` numbers, or have the app hide `+1` (O7).
  - Provide an in-app deletion proof for phone-less Apple and app-WeChat users (O2).

## Counts

There are 77 rows.

| verdict | rows |
|---|---:|
| OK | 44 |
| BUG fixed | 15 |
| BUG open | 0 |
| PARTIAL | 1 (POI review `request_id`: the contract is fixed here, and the call site is in a G1-owned file) |
| MISSING | 0 |
| GATED-owner | 7 (O3 pass overview, O4 attribution, O6 inbox preview, O9 SMS text, money gates O8) |
| BLOCKED-backend | 7 (+1 numbers, phone-less deletion, `/api/userInfo` role, IM desk, private home, bundle refund, invoice command routes) |
| N/A | 3 |

The fix commits are:
- da2e124ac, 107e99967, 6f93d297b, 7969c3718, 2dd1802c2, ecead0236, 0a4278b3d, 38007d52d (round 1);
- 76f141c83, 698ca96e3, d7eec5589, 7371018a6, af5df40f7, 8b24f2351, 830625f40, 7c7e73e93 (round 2).

Unit tests added for each code fix:
- `Tests/CoreTests` covers the ticket wallet, WeChat role, profile `name`, topic 404, base path, multi-seat code and server reason, list `total`, report key, roam v1 share and comment `request_id`.
- The App-only wiring has no unit test: 0a4278b3d, 698ca96e3, d7eec5589, 8b24f2351.

The related `Tests/ContractChecks` pass. `tools/check_scaffold.py` passes.

There are pre-existing failures that also fail on the base `ui/combined-r7`:
- `tools/check_l10n.py`: 16 problems in files this lane did not touch.
- `Tests/ContractChecks/test_merchant_station_live_code.py`: 2 failures.

STATUS: DONE - every player-scope row is OK, fixed (16 commits), GATED-owner or BLOCKED-backend with a concrete reason; the one PARTIAL is a one-line call-site change in a G1-owned file (contract already fixed); owner must decide O1-O9 (notably 338 live-marked routes absent on chengyin master).
