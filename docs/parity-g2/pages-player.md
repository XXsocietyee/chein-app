# G2 · pages-player parity (non-game player pages)

Branch `parity/g2-pages-player` from `origin/ui/combined-r7`. Source of truth: XXsocietyee/chengyin `master`
(`chengyinhub-xcx/` mini-program, `chengyinhub-admin/.../controller/api/` backend). Verified 2026-11-30 by reading the
current code on both sides (the `docs/mp-gap/*` inventories were stale hints only). No Swift toolchain here:
evidence is static, guarded by `Tests/ContractChecks/test_g2_pages_player.py`, Core unit tests and `tools/check_scaffold.py`.

Verdict after this lane. "fixed → OK" means the row was BUG/MISSING/PARTIAL and is fixed in the listed commit.
Paths: MP relative to `chengyinhub-xcx/`; backend controller names under `controller/api/`.

Commits: `94c66ee51` (square/search/discover), `66fa2cd90` (orders/invoice/points), `4d9fda3a6` (activity/official),
`a6d2ac79d` (settings/profile), `ae71b7f58` (IM/complaint/report), `5abf03edf` (small copy/theme).
Second pass (rewake): `0edf6f660` (chat 8 s poll, composer placeholders), `34ba17767` (profile link, pass 已结束),
`5edcc013f` (结算 title, tax hint, complaint subtitle), `b7321672c` (report-mine quiet re-read, 收件箱 badge),
`7fab8757a` / `2102e7fd0` (merchant sign-up block, square signed-out bar, invite nickname).

## Home, discover, search, square

| item | MP evidence | app evidence | backend | verdict | fix commit |
|---|---|---|---|---|---|
| Home section order hero → 编辑精选 → 附近活动 → 即将上线 → stream | pages/index/index.wxml sec-* | App/HomeFeedView.swift:162-223 | — | OK | |
| Home read params (reco is_recommend 1 / upcoming is_my 2 status 2 / nearby / stream sort_type 1) | index/index.js:725-764,1134-1206 | Core/HomeFeedService.swift:27-47 | ApiActivityController:191, ApiTopicController:2654 | OK | |
| Home rail/stream error and empty copy | index.wxml rails | HomeFeedView.swift:171,243,255,283 | — | OK | |
| search2 history/推荐/类别/在地图上找/筛选 | search2/index.wxml:21-92 | GlobalSearchView.swift:277-362 | ApiCategoryController:36 | OK | |
| search2 empty-submit toast 请输入关键词或选择类别 | search2/index.js:130 | GlobalSearchView.swift:142 | — | OK | |
| Search placeholder 搜索主题、活动、俱乐部、商家 | search2/index.wxml:13 | GlobalSearchSession.swift:67 `searchMap.placeholder.player` | — | fixed → OK | 94c66ee51 |
| result all/partial failure copy 搜索服务暂不可用，请重试 / 部分搜索没有完成，结果可能不全 | search2/result/index.js:158-164 | GlobalSearchView.swift:471,481 | ApiContentSearchController:40 | fixed → OK | 94c66ee51 |
| result skeleton / 没能完成搜索 / 没有找到 / 不能搜索俱乐部 | result/index.wxml:18-24 | GlobalSearchView.swift:120-506 | — | OK | |
| searchmap reads (activity/list, city/nodes radius 20000) | searchmap/index.js:275-288,578-588 | Core/SearchMapService.swift:73-98 | ApiActivityController:191, ApiCityNodeController:77 | OK | |
| searchmap copy 加载失败，点这里重试 / 活动加载失败 / 正在更新商家节点… / 更多活动加载失败 | searchmap/index.js:345, index.wxml | SearchMapParityPresentation.swift:49, SearchMapResultsCapsule.swift:56-88 | — | fixed → OK | 94c66ee51 |
| searchmap auto-locate on open | searchmap/index.js:495 | SearchMapExplorerView.swift:101-136 manual centre | — | GATED-owner: the app explorer is manual-area by design and never prompts for location on open (SearchMapExplorerView.swift:101-136, privacy); auto-locate needs the owner to accept a location prompt at page open |  |
| talent/list 发现 tabs, pass card, club list, empties | talent/list/index.wxml:19-89 | ClubHomeView.swift:57-162 | ApiClubController:1340,642 | OK | |
| 发现 · 帖文 feed read + 登录后查看帖文 | talent/list js:182-211 | ClubCommunityReadRuntime.swift:93-101 | ApiClubController:2172 | OK | |
| 发现 · 帖文 empty title 还没有帖文 | talent/list/index.wxml:51 | ClubCommunityViews.swift:592-597 | — | fixed → OK | 94c66ee51 |
| square/detail deep link read path | square/detail/index.js:9 → utils/community-post-api.js:256 GET /api/v1/community/posts/{id} | MPReviewedPageScreen.swift `pages/square/detail/index` used legacy `api/creativesquare/info` | ApiCreativeSquareController:104 returns **410**; ApiCommunityPostController:70,145 | fixed → OK (page was dead) | 94c66ee51 |
| square/detail states (动态加载失败/链接已失效/还没有评论…) | square/detail/index.wxml:9-172 | SquareDetailView.swift:81-959 | — | OK | |
| square/detail like/comment bar for signed-out viewers | wxml:101-117,180-203 always shown | SquareDetailView.swift:113,194 hidden without account | — | fixed → OK (signed-out counts + 留下你的评论 hand off to sign-in) | 7fab8757a |

## 我的, settings, profile, participants, legal

| item | MP evidence | app evidence | backend | verdict | fix commit |
|---|---|---|---|---|---|
| 我的 signed out 登录后查看我的主页 + 登录 | member/index/index.wxml:6 | WelcomeView.swift:87-101 | — | OK | |
| Settings row order (个人资料 … 账号注销 → 关于, 退出账号 last) | shezhi.wxml:14-47 | SettingsView.swift:226-320, SettingsSupportSections.swift:37-72 | — | GATED-owner: MP order kept; the app-only rows after 关于 (我的举报, teams, support tickets, notifications, region, language, safety) are shipped native features with no MP page — removing them is a product decision |  |
| Settings account row states | shezhi.js:375-425 | SettingsView.swift:77-205 | ApiUmsMemberController:531 | OK | |
| 成为俱乐部主理人 / 成为商家 | shezhi.js:111-148 | SettingsAccountEntries.swift:22-83 | — | OK / 成为商家 GATED-owner (`merchantCenterEnabled`) | |
| 退出账号 confirm + server-first logout | shezhi.js:302-357 | SettingsAccountEntries.swift:95-143 | ApiLoginController:179 | OK | |
| 发票 row | shezhi.wxml:32 | SettingsInvoiceEntry.swift:13 | — | GATED-owner (userInvoice flag) | |
| 关于 second legal row 隐私保护指引 | about/index.wxml:19 | SettingsAboutView.swift:44-50 | — | fixed → OK | a6d2ac79d |
| 关于 Lucide ISC credit (app ships icon_lc_* assets) | about/index.wxml:39-43 | Core/SettingsAboutContracts.swift:27-36 | — | fixed → OK (licence requirement) | a6d2ac79d |
| 营销消息与优惠券 list/empty/error | components/marketing-consent/index.wxml:2-31 | AccountComplianceViews.swift:449-466 | ApiMerchantCrmController:56 | OK | |
| Marketing opt-in/out write | marketing-consent/index.js:49-84 POST | Core/MerchantMarketingConsentOriginal.swift:49,81 also GETs `/marketing-consents/result` | ApiMerchantCrmController has only :56 GET and :65 POST | BLOCKED-backend + GATED-owner | |
| 个人资料 fields | gerenziliao.wxml:39-77 | ProfileEditView.swift:693-745 | — | GATED-owner: 手机号 stays read-only because WeChat getPhoneNumber has no iOS equivalent (binding goes through the SMS session contract); the extra 作品描述 row maps to the backend `caseIntroducton` field the MP also saves — keep or hide is an owner call |  |
| 个人资料 load-failure primary 重新加载 | gerenziliao.wxml:11-13 | ProfileEditView.swift:677 | — | fixed → OK | a6d2ac79d |
| 个人资料 save body | gerenziliao.js:686-760 | Core/ProfileEditService.swift | ApiUmsMemberController:650-700 | OK | |
| Nickname rules 2–24 | nickname-check.js:15-48 | Core/ProfileNicknameAvailabilityService.swift:14-40 | ApiUmsMemberController:125,131 | OK | |
| Nickname feedback copy (这个昵称可以用 / 重新检查 / 换一批 / 正在找可用的昵称… …) | nickname-check.js:61-81, gerenziliao.wxml:160-167 | Resources/ProfileNicknameRead.xcstrings | — | fixed → OK | a6d2ac79d |
| gerenziliao signed-out deep link | gerenziliao.wxml:3 login gate | MPReviewedPageScreen.swift gerenziliao → `unavailable` | — | fixed → OK (editor shows its own 登录 state; identity is nil signed out, AppSession.swift:6095) | 34ba17767 |
| 参与人信息 list/empty/edit/× | address.wxml:12-38 | ProfileParticipantsView.swift:95-143 | ApiUmsMemberController:796 | OK | |
| 参与人信息 primary 新增参与人信息 | address.wxml:44 | ProfileParticipantsView.swift:147 | — | fixed → OK | a6d2ac79d |
| Delete confirm 删除这条参与人信息？ (full-width ？) | utils/danger-actions.js:254 | MemberAreaPopupSurfaces.swift:447 | ApiUmsMemberController:816 | fixed → OK | a6d2ac79d |
| Participant validation ^1[3-9]\d{9}$, requestId | addressinfo.js:190-268 | Core/ParticipantForm.swift:25-53 | ApiUmsMemberController:827-878 | OK (CN); US +1 numbers BLOCKED-backend (server regex CN-only) | |
| 我的收藏 帖文/主题/据点 | mylike.wxml:13-100 | AccountCollectionFavoritesView.swift:31-105 | ApiTopicController:1844,2881 | OK; 据点 tab GATED-owner | |
| agreement ?type= / privacy | agreement/index.js:37-41 | MPReviewedPageScreen.swift:234-235 | — | OK | |
| 注销账号 status/precheck/apply/cancel | deregister-flow.js:131-349 | Core/AccountDeregistrationOriginal.swift:58-160 | ApiAccountDeregistrationController:46-105 | OK, GATED-owner (`accountComplianceCoordinator`) | |
| userinfo userId/id/tab, missing id | userinfo.js:34-46 | MPReviewedPageScreen.swift userinfo | — | OK | |

## Activity pages

| item | MP evidence | app evidence | backend | verdict | fix commit |
|---|---|---|---|---|---|
| Route mapping for the 7 activity pages | pages/activity/* | MPReviewedPageScreen.swift:270-301 | — | OK | |
| list tabs/search/summary/empties, 我的 states | list/index.js:45-344, wxml:14-72 | OfficialEventsBrowserView.swift:20-130, OfficialEventComponents.swift:203-239 | ApiOfficialEventController:142,202,496 | OK | |
| detail load error / 活动不存在 | scene-play-activity-detail/index.wxml:3,8 | ActivityDetailView.swift:189-224 | ApiActivityController:1331 | OK | |
| detail whole-page cancelled 活动已取消 / 退款进度见订单 | scene-play-activity-detail/index.wxml:5-6 | PlayerContentRound2Views.swift:200-205 | — | fixed → OK | 4d9fda3a6 |
| detail inline cancelled sub 退款进度见对应订单详情 | wxml:27 | ActivityDetailView.swift:454 | — | fixed → OK | 4d9fda3a6 |
| detail club gate button 去加入俱乐部 | wxml:10 | ActivityDetailView.swift:423 | ApiActivityController:1368-1376 | fixed → OK | 4d9fda3a6 |
| detail merchant account cannot register (商家用户不可报名活动) | scene-play-activity-detail/index.js:395-430 | ActivityDetailView.swift:793-827 no role check | backend enforcement unverified | fixed → OK (toast 商家用户不可报名活动 on every sign-up entry; backend also refuses merchants on club activities, ClubWaitlistServiceImpl:44) | 7fab8757a |
| review 300 / host cancel reason 100 | wxml:127,138 | Core/ContextualReviews.swift:26, ActivityHostCancel.swift:8 | — | OK | |
| baoming page title 结算 | baoming.wxml:12 | RegistrationSheetView.swift:200 活动报名 | — | fixed → OK (zh 结算; English and its UI tests unchanged) | 5edcc013f |
| baoming sections/order, participant picker, consent, submit labels | baoming.wxml:25-330 | RegistrationSheetView.swift:311-1240 | ApiRegistrationController:152 | OK | |
| baoming phone rule ^1[3-9]\d{9}$ | utils/form-state.js:1, baoming.js:1707 | Core/RegistrationUIForm.swift:16-22 accepted ^1\d{10}$ | RegistrationRequest.java:44 | fixed → OK | 4d9fda3a6 |
| baoming quote/create body + double-submit lock | baoming.js:1444-1862 | Core/RegistrationContracts.swift:27-237, RegistrationProduction.swift:168-215 | ApiRegistrationController:104,127,140 | OK; payment GATED-owner (`paymentsOpen`) | |
| baoming waitlist / host reservation | baoming.js:920-1092 | RegistrationProduction.swift:20-257 | ApiClubEventOpsController:163-202 | OK | |
| official-detail facts/CTA/安全须知/console/share | official-detail/index.wxml:38-207 | OfficialEventDetailView.swift:160-320 | ApiOfficialEventController:170,92 | OK | |
| official-detail network copy 活动详情加载失败，连接恢复后可以重试。 | official-detail/index.js:325 | OfficialEventDetailView.swift:65 | — | fixed → OK | 4d9fda3a6 |
| official-inbox cards/statuses/actions | official-inbox/index.wxml:14-31 | OfficialPrivateViews.swift:3-111, OfficialActionViews.swift:249-317 | ApiOfficialEventController:254,224 | OK | |
| official-inbox scope 指定节点职责 | official-inbox/index.js:8 | `official.inbox.scope.node` | — | fixed → OK | 4d9fda3a6 |
| official-inbox organizer-exit toast 主办需先完成转交才能退出 | official-inbox/index.js:148 | OfficialActionViews.swift:291 | — | fixed → OK | 4d9fda3a6 |
| official-mine lists/复盘/恢复投递 | official-mine/index.wxml:14-30 | OfficialPrivateViews.swift:113-368 | ApiOfficialEventController:485,464,457 | OK | |
| official-organizer states/limits/validation | official-organizer/index.wxml:24-90 | OfficialOrganizerConsoleView.swift:166-425 | ApiOfficialEventController:363-411 | OK | |
| official-organizer resume label 风险处理说明* + placeholder 说明暂停原因已如何处理 | official-organizer/index.wxml:71 | OfficialOrganizerConsoleView.swift:415-425 | — | fixed → OK | 4d9fda3a6 |

## subpackageMember orders, tickets, invoices, coupons, points, withdrawals

| item | MP evidence | app evidence | backend | verdict | fix commit |
|---|---|---|---|---|---|
| Invoice row status 开具中 (tab chip stays 处理中) | invoice/base.js:18-20, invoice/index.wxml:31 | InvoiceLaunchHistoryView.swift:136 | ApiUserInvoiceController:106 | fixed → OK | 66fa2cd90 |
| Invoice detail tags/notices | invoice-detail/index.wxml:17-33 | InvoiceLaunchDetailView.swift:35 | :112 | OK | |
| Invoice tabs & API paths | invoice/index.js:6-14, base.js:105-145 | Core/InvoiceLaunchContracts.swift:14-135 | ApiUserInvoiceController:40-127 | OK | |
| Invoice command routes titles/delete-request, cancel-request, commands/request | none | InvoiceLaunchContracts.swift:287-289 (off) | not in controller | BLOCKED-backend (stays off) | |
| Title rules ^[0-9A-Z]{15,20}$, name ≤100 | invoice-title-edit/index.js:10-14 | Core/InvoiceLaunchTitleRules.swift:9-26 | UserInvoiceServiceImpl:46 | OK | |
| Title editor inline tax hint (MP has none) | — | InvoiceLaunchTitleEditor.swift:60-63 | — | fixed → OK (hint only for a pasted masked value; typing just keeps 保存 disabled like the MP) | 5edcc013f |
| invoice-title-edit?id= edits that title | invoice-title-edit/index.js:45-51 | MPReviewedPageScreen.swift → `InvoiceLaunchTitleEditLink` (InvoiceLaunchTitlesView.swift) | :52 | fixed → OK (was creating duplicates) | 66fa2cd90 |
| Title list edit/delete | invoice-titles/index.js:49-59 | InvoiceLaunchTitlesView.swift:76-90 | :81 | OK | |
| Order card 正在退款 / 退款审核中 | utils/order-status.js:33-51 | `orderLifecycle.state.refunding`, Core/ProfileOrderHistoryFilter.swift historyTagKey | — | fixed → OK | 66fa2cd90 |
| Order card 活动已取消 (host cancel) | order-status.js:82-85 | ProfileOrderHistoryFilter.swift historyTagKey | — | fixed → OK | 66fa2cd90 |
| Expired self-play pass 已结束 | order-status.js:139 | historyTagKey → 已完成 | — | fixed → OK | 34ba17767 |
| Order filter chips, list read params, states | scene-member-order-history/index.js:90-212 | Core/ProfileService.swift:59-64, ProfileOrderFilterSection.swift | ApiRegistrationController:476 | OK | |
| order/order?detailId= opens detail | order/order.js:24-28 | MPReviewedPageScreen.swift `subpackageMember/order/order` | ApiRegistrationController:400 | fixed → OK | 66fa2cd90 |
| Pay/cancel/refund actions | order-history index.wxml:84-94 | ProfileOrdersView.swift:49-110 | /api/registration/pay, cancel-refund | GATED-owner | |
| Ticket wallet states | signup/index.wxml:34-52 | `ticketWallet.*` | /api/registration/list | OK | |
| 我的参与 tabs/empties/核销 | mycanyu.wxml:11-40 | Core/ParticipationParity.swift:55-118 | ApiRegistrationController:547 | OK (refund label now 正在退款) | 66fa2cd90 |
| 积分明细 hides 0-point rows | points-history/rows.js:100-103 | WalletCommerceViews.swift:535-541 | ApiPointsController:70 | fixed → OK | 66fa2cd90 |
| 积分明细 tabs/paging/empty/keep rows on failed refresh | points-history/index.js:23-92 | WalletCommerceViews.swift:528-631 | api/points/list | OK | |
| 提现记录 statuses/paging | scene-member-withdraw-history/index.js:17-22 | WithdrawalHistoryView.swift:42-69 | ApiWithdrawalController:63 | OK; withdrawal create GATED-owner | |
| tixianjilu?theme=merchant | tixianjilu.js:9 | MPReviewedPageScreen.swift tixianjilu | — | fixed → OK | 5abf03edf |
| Coupon wallet tabs/status/QR entry | scene-game-coupon-wallet/index.js:43-75 | AccountCollectionCouponsView.swift:41-90 | ApiCouponController:299 | OK | |
| Coupon QR 60s token / 5s poll / 503,410 | coupon-qr/index.js:198-330 | CouponCodeView.swift | ApiCouponController:398,446 | OK | |
| Coupon management statuses / 停发 | coupon/coupon.js:26-256 | CouponManagementLocalizations.fragment.json | ApiCouponController:102,247 | OK | |

## IM, invite, complaint, reports, appeals

| item | MP evidence | app evidence | backend | verdict | fix commit |
|---|---|---|---|---|---|
| report-mine list/chips/empties/paging/error | report-mine/index.wxml:8-33 | SquareReportProgressView.swift:33-118 | ApiCommunityTrustController:55,60 | OK | |
| report-mine quiet re-read on return (keeps rows) | report-mine/index.js:20-23 | SquareReportProgressView.swift:145-147 restarts with skeleton | — | fixed → OK (returning from detail keeps rows/filter and re-reads) | b7321672c |
| report-detail without reportId → 链接已失效 + 返回 | report-detail/index.wxml:10 | MPReviewedPageScreen.swift report-detail | — | fixed → OK | ae71b7f58 |
| report-detail sections/timeline/denied | report-detail/index.wxml:16-49 | MemberReportProgressDetailView.swift:24-245 | ApiCommunityTrustController:72 | OK | |
| Report appeal 1–1000, requestId reuse, no double submit | report-detail/index.js:91-127 | CommunityTrustPlayerService.swift:185-226 | ApiCommunityTrustController:94 | OK | |
| Appeal sheet result button 知道了 | report-detail/index.wxml:81,85 | ReportAppealAndCouponSummaryViews.swift:92,104 | — | fixed → OK (app keeps an extra 再试一次 on failure) | 5abf03edf |
| appeal-mine reputation row, sheets, empties, error | appeal-mine/index.wxml:9-50 | MemberScoreAppealListView.swift:44-245 | ApiMemberAccountController:41,55 | OK | |
| complaint form fields, 5–500, ≤50, reason format | complaint/index.wxml:41-76, js:291-324 | ProfileComplaintPreparationView.swift, Core/ProfileComplaintPreparation.swift:59-70 | ApiCoopController:1267,1294 | OK | |
| complaint extra subtitle + confirm sheet | complaint/index.wxml:16 | ProfileComplaintPreparationView.swift:96-202 | — | fixed → OK for the subtitle (removed); the confirm sheet stays as the double-submit guard — GATED-owner if it should go | 5edcc013f |
| complaint after background → foreground | complaint/index.js:42-47 reloads onShow | screen retired permanently → 页面已关闭 | — | fixed → OK (rebuilt with fresh reads on resume) | ae71b7f58 |
| 我的处理进展 5xx/network error 处理进展没有加载出来 · 请稍后点「刷新进展」再试 | complaint/index.js:244, wxml:88 | Core/ProfileComplaintProgress.swift `loadFailed`, ProfileComplaintProgressSection.swift | ApiCoopController:1284 | fixed → OK | ae71b7f58 |
| myinvite hero/rows/empty/error/share | scene-member-invite-history/index.wxml:5-64 | SocialInviteHistoryView.swift:40-82 | ApiUmsMemberController:480 | fixed → OK (nickname fallback now —) | 7fab8757a / 2102e7fd0 |
| im/list tabs/empties/signed-out/error | im/list/index.wxml:9-108 | MessagingHomeView.swift:31-280 | ApiImController:34 | fixed → OK (收件箱 N badge over unmuted conversations; pending invites are counted by the invite strip, not the segment) | b7321672c |
| im/list re-read on return from chat / foreground | im/list/index.js:54-65 | MessagingComponents.swift `MessagingReadScreen` onAppear + scenePhase | — | fixed → OK | ae71b7f58 |
| im/list swipe actions 标已读 / 免打扰 / 恢复提醒 / 删除 | im/list/index.wxml:115-124 | MessagingHomeView.swift:283-305 (`im.full.*`) | ApiImController:137,178,158 | fixed → OK (app keeps its confirm sheet) | 5abf03edf |
| im/chat 8 s polling while visible (after_id) | chat/index.js:1188-1252 | MessagingHistoryView.swift:301-310 first load + pull only; MessagingService.swift:41 no after_id | ApiImController:54 | fixed → OK (8 s foreground poll, 1/3/7 backoff, merge keeps earlier pages) | 0edf6f660 |
| im/chat 更多 menu 举报这条消息 / 举报对方 / 拉黑 / 隐藏会话 | chat/index.js:17 | MessagingHistoryView.swift buildOptionItems | ApiImController:272 | fixed → OK | ae71b7f58 |
| im/chat composer placeholder 发消息… | chat/index.wxml:198 | MessageActionComposer.swift:164 | — | fixed → OK (不可回复 / 发消息… / 会话不可用) | ae71b7f58 / 0edf6f660 |
| im/chat 我的举报 notices marked read on open | chat/index.js:196-233 POST …/notifications/{id}/read | IMDriftEntries.swift:28-58 never POSTs | — | GATED-owner: the app reads the unread count but mark-read is a leased governance write (Core/CloudB3Readers.swift:225-232, SquareGovernanceCoordinator prepare/commit); auto mark-read on open needs the owner to approve that write |  |
| im/chat mark conversation read on open | chat/index.js:865 | MessagingHistoryView.swift:503-528 behind `.imRead` permit | ApiImController:137 | GATED-owner | |

## For G1

Nothing in G1-owned files (App/Play*, Roam*, Template*, Journey*, Team*, GrowthCenter*, ObjectCard*, Badge*, Stamp*) was
touched or needed by this lane.

## Counts (105 rows above, by primary verdict)

- OK (already at parity): 51
- Fixed in this lane (was BUG / MISSING / PARTIAL, now OK): 45
- PARTIAL remaining: 0
- MISSING remaining: 0
- GATED-owner: 7 (rows whose only remaining step is an owner decision or a gate flip; more OK rows keep a gated write)
- BLOCKED-backend: 2 (marketing-consent `/result`, invoice command routes; US participant phones noted on an OK row)

## Owner decisions needed

1. Merchant marketing opt-in/out: the backend has no `GET /api/merchant/crm/marketing-consents/result`; either add it or
   let the client take its receipt from the list read (as deregistration does). The write also stays GATED-owner.
2. Gates still off by default (not flipped here): registration payment (`paymentsOpen`), order pay/cancel/refund,
   withdrawal create, 成为商家 (`merchantCenterEnabled`), 发票 entry (userInvoice), account deregistration
   (`accountComplianceCoordinator`), 我的收藏 · 据点 tab, IM mark-read (`.imRead` permit).
3. Auto mark-read of 我的举报 notices when the entry is opened (MP POSTs `/api/v1/community/notifications/{id}/read`):
   the app keeps this behind the leased governance write; approve it to match the MP badge clearing.
4. searchmap auto-locate on open (MP) vs the app's manual-area explorer with no location prompt.
5. App-only settings rows after 关于, the extra 作品描述 profile row and the complaint confirm sheet: keep (native extras)
   or remove for strict MP parity.
6. US market: participant phone accepts `+1` E.164 but the backend regex is CN-only (BLOCKED-backend for US).
7. Invoice command routes (`titles/delete-request`, `cancel-request`, `commands/request`) do not exist in the backend; the
   app keeps them off.

STATUS: DONE - every player-page row is OK (51) or fixed (45); the 9 remaining rows are GATED-owner (7) or BLOCKED-backend (2) with concrete reasons listed above.
