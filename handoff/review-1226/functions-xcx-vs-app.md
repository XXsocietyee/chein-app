# Mini-program vs app 1.0: what a person can do only in the mini-program

Review 1226, reading job. Mini-program: chengyin origin/master (folder chengyinhub-xcx) plus origin/feature/promo-code-fx for pages master lacks, marked (promo). App: chein-app origin/ui/batch-1222-b32 head 915faa21f. Code under DEBUG, fixtures and sample data do not count. Out of scope by decision: pass sale, AI, dice, collectible making, payments off for review, sounds, WeChat-only mechanics with an app replacement, the Monopoly / Mist / Orienteering HTML games.

Status: THERE, PARTLY (what is missing), MISSING (searched terms given), CLOSED (switch named). Ordered by how often a normal user needs it (freq 1 = daily .. 5 = rare), MISSING before PARTLY at equal frequency.

Sections done: E1-member, E2-member-A, F-im-account-coop, G-merchant. Not yet done: A-main, B-play, C-activity-publish-topic, D-club.

## 1. PARTLY and MISSING

| freq | function | who | mini-program file:line | server path | app page where it belongs / what exists | status | smallest thing to build | lead | conf | group |
|---|---|---|---|---|---|---|---|---|---|---|
| 3 | View my role card for a theme (attributes, RPG stats), refresh; reached from participation detail/list "我的角色卡" (PD wxml:67) | player | character/index.js:47-69 | GET /api/play/character | character → live opens participation-list (L16Growth/L16Chrome.swift:105-111); CharacterPage.swift:100-101 "live app never shows this page"; list/detail rows preview-only (L12Passes/ParticipationListScreen.swift:233-235, ParticipationDetailScreen.swift:292-300) | MISSING | No live read in any CheinData adapter. Old App/CharacterCardReadbackView.swift + Core/CharacterCardReadback.swift:344 exist (used by old App/ActivityDetailView.swift:772); smallest: add `character(topicID)` to L16GrowthData backed by CharacterCardReadback and show the row in live participation detail. searched: api/play/character, 角色卡, character, CharacterCard in App/Core/CheinUI | ui-1 | CERTAIN | E1-member |
| 3 | See stamps collected and clear rewards on a finished order | player | order-detail wxml:285-308, js:823-876 | /api/registration/explore-completion, /api/play/nodes | order-detail: samples only OrderDetailView.swift:401-406 | MISSING | Live read exists only in old App/ExploreCompletionView.swift, not CheinUI. Feed benefit/stamp/reward blocks from explore-completion. searched: explore-completion, ExploreCompletion, 通关奖励 | ui-1 | CERTAIN | E2-member-A |
| 3 | Send a location card (pick a place) | player | subpackageB/pages/im/chat/index.js:1020-1046 | /api/im/send (msg_type 3, cardType location) | im-chat ＋ menu has no place (ChatLive.swift:155-167; L06L:817-827 "No places at all") | MISSING | place picker + location card send (needs WGS84→GCJ-02). searched: 位置, location, place, chooseLocation in L06Messages and L06L | ui-3 | CERTAIN | F-im-account-coop |
| 3 | Accept or decline a stranger message request | player | subpackageB/pages/im/chat/index.wxml:203-204; index.js:380-410 | /api/im/dm/request/accept, /api/im/dm/request/decline (/api/im/dm/permission) | im-requests is sample only (L06Messages/U3ImRequests.swift:12, liveWired Catalog.swift:164-180 excludes it); nothing in L06L | MISSING | accept / decline buttons on a request chat + the two writes. searched: dm/request, dm/permission, 消息请求, Message requests, 接受 in App Core CheinUI | ui-3 | CERTAIN | F-im-account-coop |
| 3 | System chat: tap a notice card / its buttons to open the linked item (查看详情, 查看当前原单), with click stat | player | subpackageB/pages/im/chat/index.wxml:124-142; index.js:1388-1462 | /api/official/broadcast/{id}/click | im-chat: generic card becomes `.other` with no target (L06L:1151; ChatLive.swift:218-222 taps only route/place) | MISSING | read the card's action URL / buttons, open the native page, post the click. searched: broadcast/…/click (only Core/OfficialActionService.swift:85), 查看详情, 原单, genericButtons | ui-3 | CERTAIN | F-im-account-coop |
| 4 | Share my invite link (inviter=my id) to bring friends | player | myinvite/myinvite.js:22-26 (share menu) | – (path pages/index/index?inviter=) | adapter builds it (App/CheinDataL16GrowthLive.swift:159) but no CheinUI page reads `inviteLink` (only L16GrowthData.swift:278); invite page has no share button (InvitePage.swift:120-121); 我 "邀请好友" sheet shows a fixture code (L01Frame/Shell.swift playerCodeSheet, L01Fixtures.playerCode) | MISSING | Add a share button on invite (or 我 → 邀请好友) that shares `inviteLink`. Old App/SocialInviteHistoryView.swift:18-36 had it. searched: inviter=, inviteLink, 邀请好友, Invite friends | ui-1 | LIKELY | E1-member |
| 4 | Cancel an unpaid (pending-payment) order | player | order-history wxml:85, js:427; order-detail wxml:343, js:659 | /api/registration/cancel | adapter has it: CheinDataL13OrdersLive.swift:85; no UI caller (OrderDetailView.swift footer :921-951 has no pendingPayment case; OrderListView.swift:212 only refund) | MISSING | Add 取消订单 for pendingPayment calling data.cancelOrder (adapter + copy L13Orders/Copy.swift:73-75 exist). searched: cancelOrder(, 取消订单, cancelOrderTitle, api/registration/cancel | ui-1 | CERTAIN | E2-member-A |
| 4 | Go to the next edition of the route | player | order-detail wxml:323-324, js:935-939 | /api/registration/explore-completion (nextEdition) | order-detail sample-only OrderDetailView.swift:909-911 | MISSING | Needs explore-completion nextEdition + link to topic-detail. searched: nextEdition, 下期, 下次再来 | ui-1 | CERTAIN | E2-member-A |
| 4 | System chat: review-result sheet with audit timeline (生成时记录) | player, theme author | subpackageB/pages/im/chat/index.wxml:135,222-236; index.js:1426-1450 | /api/audit/{taskId}/detail | ChatView.swift:468 sample only; no live read in L06L | MISSING | sheet fed by the audit detail read. searched: /api/audit/ (Core/PlayerContentMPContract.swift:111 only), 生成时记录, audit in L06L | ui-3 | CERTAIN | F-im-account-coop |
| 4 | Remove a showcase photo | player | pages/gerenziliao/gerenziliao.wxml:118 | /api/user/update | live sheet offers upload only (ProfileEditScreen.swift:602-604); delete exists on sample sheet only (:960-971) | MISSING | delete action on a saved showcase photo + save. searched: 删除这张作品图, removeWork, deleteWork in L15Account and L15P | ui-1 | CERTAIN | F-im-account-coop |
| 4 | Saved spots (据点): list and open | player | pages/mylike/mylike.wxml:44; mylike.js:413,511 | /api/city/nodes/favorites | my-likes drops the 据点 tab live (SavedNotify.swift:45-47) | MISSING | third tab fed by the spots read (Core/PlayerGapRoutes.swift:248 has it, not wired to L02S). searched: nodes/favorites, 据点, Spots in L02Discover and L02S | ui-1 | CERTAIN | F-im-account-coop |
| 4 | Resubmit rejected media | player, theme author | pages/privacy/index.wxml:69; index.js:240 | /api/media/asset/{id}/retry | live rows hide 重新提审 (PrivacyScreen.swift:556-557) | MISSING | resubmit for live rows (Core/OwnMediaStatus.swift:88 exists). searched: media/asset/{}/retry, 重新提审 in L15S | ui-1 | CERTAIN | F-im-account-coop |
| 4 | List my orders, filter by status | player | SMC/scene-member-order-history/index.wxml:6 (tabs js:90-99), list js:205 | /api/registration/list | order-list UI/L13Orders/OrderListView.swift:21-31 (live CheinDataL13OrdersLive.swift:45) | PARTLY | App has 4 filters (全部/进行中/已完成/售后); MP has 9: no 待支付, 未开始 vs 进行中 split, 退款中/退款成功/不可退款/人工售后 split. Add finer filter chips over the same list | ui-1 | CERTAIN | E2-member-A |
| 4 | Follow the host club after finishing | player | order-detail wxml:317, js:878-903 | /api/user/follow/action | order-detail follow is sample-only OrderDetailView.swift:895-900; follow exists on user-profile (CheinDataL15AccountProfileLive.swift:78) | PARTLY | No follow button on finished order live; add it using L15 setFollow with clubLeaderMemberId | ui-1 | LIKELY | E2-member-A |
| 4 | See a project's review (audit) timeline | host/author | myproject wxml:103,144, js:826 | /api/audit/timeline | Projects.swift:775-787 (current step only, no reason) | PARTLY | Only current state; no timeline entries, no reject reason. Read /api/audit/timeline | ui-2 | CERTAIN | E2-member-A |
| 4 | Check nickname availability while typing (+ retry) | player | pages/gerenziliao/gerenziliao.wxml:159; gerenziliao.js:262 | /api/user/nickname/check | ProfileEditScreen.swift:792-794 local rules only; server says "taken" on save | PARTLY | live check while typing; Core/ProfileNicknameAvailabilityService.swift:145 exists, not wired to L15P | ui-1 | CERTAIN | F-im-account-coop |
| 5 | Opt in to the organiser's event messages | player | order-detail wxml:165-180, js:504-540; SM/shared/utils/marketing-consent-entry.js:61,84 | /api/merchant/crm/marketing-consents | order-detail block hidden live OrderDetailView.swift:623-626; L13OrdersData.swift:152 default nil, not implemented in CheinDataL13OrdersLive.swift | MISSING | Implement setEventMessages in L13OrdersLive and show block live. searched: marketing-consents, setEventMessages, 接收活动消息 | ui-1 | CERTAIN | E2-member-A |
| 5 | Appeal a report decision | player | report-detail wxml:43,64,71, js:90-127 | /api/community-trust/reports/appeal | report-detail: appealable forced false live L16LiveMap.swift:118-119; submit is simulated ReportPages.swift:1837-1851 | MISSING | Add appeal write to L16 adapter (old App/CommunityTrustPlayerViews.swift:341 has it) and map appealable. searched: reports/appeal, 提交申诉, appealable | ui-1 | CERTAIN | E2-member-A |
| 5 | Open one appeal in its play scoring view | player | appeal-mine wxml:29, js:78-85 | (play page layer=scoring) | appeal row only states live AppealPage.swift:205-214 | MISSING | Row has no destination live; open the session's scoring view (play / orient-score by session). searched: layer=scoring, orient-score, orient/scoring | games | CERTAIN | E2-member-A |
| 5 | Cancel a topic and refund buyers | host | myproject js:656,1125 | /api/topic/cancel_preview, /api/topic/cancel | dropped live Projects.swift:711 (kind == activity only); no case in L17LiveProjectAction (L17TopicsData.swift:358-366) | MISSING | Add cancelTopic action to L17LiveProjectAction + MyProjectHTTPMutator. searched: api/topic/cancel, 取消主题并退款, cancelTopic | ui-2 | CERTAIN | E2-member-A |
| 5 | Save a topic as a template | host | myproject js:563-590 | /api/template/topic-template/save-as | dropped live Projects.swift:712 (default nil) | MISSING | Add save-as action (old App/MyProjectTabViews.swift:72 has it). searched: topic-template/save-as, 另存为模板 | ui-2 | CERTAIN | E2-member-A |
| 5 | Appeal a review rejection with attachments | host/author | myproject wxml:163-169, js:912-990 | /api/audit/appeal, /api/audit/appeal/receipt | none live; UI/L17Topics/U3MyProjectsTemplatesModel.swift:23-30 DEBUG-only | MISSING | searched: api/audit/appeal, 申诉, auditTimeline | ui-2 | CERTAIN | E2-member-A |
| 5 | Submit a template to the plaza | author | myproject wxml:101, js:1014 | /api/template/{id}/market-submit | sample only Projects.swift:1008-1013; U3MyProjectsTemplatesModel.swift:19-20 DEBUG-only | MISSING | Add market-submit write. searched: market-submit, 提交广场 | ui-2 | CERTAIN | E2-member-A |
| 5 | Revenue allocation (分佣) tab | author | SA/pages/assetcenter/income-detail/income-detail.wxml:14; SA/components/revenue-allocations/index.js:19 | /api/marketing/revenue/author/mine | dropped live Earnings.swift:565-566 ("no live read") | MISSING | Add a read for /api/marketing/revenue/author/mine and show the 分佣 segment. searched: revenue/author/mine, 分佣, revenueAllocation | ui-1 | CERTAIN | E2-member-A |
| 5 | Change profile background (16:9) | player | pages/gerenziliao/gerenziliao.wxml:35; gerenziliao.js:791-816 | (device-local + identity sync) | profile-edit hides the button live (ProfileEditScreen.swift:403-405,516) | MISSING | 更换背景 picker + 16:9 crop, kept on device. searched: 更换背景, Change background, heroBg, LocalCover in CheinUI and L15P | ui-1 | CERTAIN | F-im-account-coop |
| 5 | Nickname suggestions (换一批, tap to use) | player | pages/gerenziliao/gerenziliao.wxml:165,170; gerenziliao.js:324 | /api/user/nickname/suggest | ProfileEditScreen.swift:801-803 uses AccountSample.suggestions | MISSING | wire suggest read (Core/ProfileNicknameAvailabilityService.swift:157) into L15P + chips. searched: nickname/suggest, 换一批, suggestions in L15P | ui-1 | CERTAIN | F-im-account-coop |
| 5 | Remove contact QR | player | pages/gerenziliao/gerenziliao.wxml:137 | /api/user/update | live sheet: upload/replace only (ProfileEditScreen.swift:615-618) | MISSING | 清除 action + save. searched: 删除, 清除, contactQR remove in L15Account and L15P | ui-1 | CERTAIN | F-im-account-coop |
| 5 | Unsave a spot | player | pages/mylike/mylike.wxml:57; mylike.js:475 | /api/city/nodes/{id}/favorite | none in my-likes | MISSING | toggle write from the spots tab. searched: nodes/{}/favorite in L02S and L02Discover | ui-1 | CERTAIN | F-im-account-coop |
| 5 | Preview my own media (image, audio, 3D) | player, theme author | pages/privacy/index.wxml:66,77; index.js:264 | /api/media/asset/{id}/preview | live rows hide 本人预览 (PrivacyScreen.swift:535-536,741) | MISSING | preview for live rows. searched: media/asset/…/preview (Core/OwnMediaAudioPreview.swift:45 only), 本人预览, OwnMediaPreview in CheinData*.swift | ui-1 | CERTAIN | F-im-account-coop |
| 5 | Copy approved media link | player, theme author | pages/privacy/index.wxml:70; index.js:292 | /api/media/asset/{id} | live rows hide 复制已审链接 (PrivacyScreen.swift:563-566) | MISSING | copy action for approved live rows. searched: 复制已审链接, approvedURL in L15S | ui-1 | LIKELY | F-im-account-coop |
| 5 | Open an order from a link by trade number (order center) | player | orderinfo.js:6-10; SMC/order-center-entry/index.js:120 | /api/order-center/detail | only old link screen App/MPReviewedPageScreen.swift:688-693 (App/OrderCenterEntryView.swift), needs G2 grant | PARTLY | No CheinUI page; only via MP-path link screen when CreatorEditorProduction.orderCenter is granted | ui-1 | LIKELY | E2-member-A |

## 2. Pages

### E1-member

- subpackageMember/free-explore/index — functions 7: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 7
- subpackageMember/character/index — functions 1: THERE 0 / PARTLY 0 / MISSING 1 / CLOSED 0
- subpackageMember/orient-score/index — functions 9: all left out (Orienteering game scoring, out of scope by decision; recorded in the appendix)
- subpackageMember/invoice/index — functions 3: THERE 3 / PARTLY 0 / MISSING 0 / CLOSED 0
- subpackageMember/invoice-detail/index — functions 3: THERE 3 / PARTLY 0 / MISSING 0 / CLOSED 0 (withdraw from detail counted in row 19)
- subpackageMember/invoice-apply/index — functions 4: THERE 4 / PARTLY 0 / MISSING 0 / CLOSED 0
- subpackageMember/invoice-titles/index — functions 3: THERE 3 / PARTLY 0 / MISSING 0 / CLOSED 0
- subpackageMember/invoice-title-edit/index — functions 2: THERE 2 / PARTLY 0 / MISSING 0 / CLOSED 0
- subpackageMember/complaint/index — functions 2: THERE 2 / PARTLY 0 / MISSING 0 / CLOSED 0
- subpackageMember/coupon-wallet/index — functions 2: THERE 2 / PARTLY 0 / MISSING 0 / CLOSED 0
- subpackageMember/coupon-qr/index — functions 1: THERE 1 / PARTLY 0 / MISSING 0 / CLOSED 0
- subpackageMember/coupon/coupon — functions 4: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 4
- subpackageMember/mycanyu/mycanyu — functions 9: THERE 6 / PARTLY 0 / MISSING 0 / CLOSED 3 (role-card, score and free-explore entries counted in rows 1, 8, 9)
- subpackageMember/mycanyuinfo/mycanyuinfo — functions 1: THERE 1 / PARTLY 0 / MISSING 0 / CLOSED 0 (same detail component as mycanyu)
- subpackageMember/myinvite/myinvite — functions 2: THERE 1 / PARTLY 0 / MISSING 1 / CLOSED 0
- Total 53: THERE 28 / PARTLY 0 / MISSING 11 / CLOSED 14

### E2-member-A

- SM/order/order (+ order-history, order-detail components) — functions 18: THERE 12 / PARTLY 2 / MISSING 4 / CLOSED 0
- SM/orderinfo/orderinfo — functions 2: THERE 1 / PARTLY 1 / MISSING 0 / CLOSED 0
- SM/points-history — functions 1: THERE 1 / PARTLY 0 / MISSING 0 / CLOSED 0
- SM/report-mine — functions 2: THERE 2 / PARTLY 0 / MISSING 0 / CLOSED 0
- SM/report-detail — functions 3: THERE 2 / PARTLY 0 / MISSING 1 / CLOSED 0
- SM/appeal-mine — functions 3: THERE 2 / PARTLY 0 / MISSING 1 / CLOSED 0
- SM/signup (ticket wallet) — functions 6: THERE 6 / PARTLY 0 / MISSING 0 / CLOSED 0
- SM/tixianjilu/tixianjilu — functions 1: THERE 1 / PARTLY 0 / MISSING 0 / CLOSED 0
- SM/market/passes — functions 5: THERE 5 / PARTLY 0 / MISSING 0 / CLOSED 0
- SM/market/pass — functions 0 (product detail, buy for self / as gift: pass sale, out of scope)
- SM/market/gift — functions 3: THERE 3 / PARTLY 0 / MISSING 0 / CLOSED 0
- SM/market/membership — functions 2: THERE 2 / PARTLY 0 / MISSING 0 / CLOSED 0 (plans, buy, agree: out of scope)
- SM/market/pass-order — functions 3: THERE 3 / PARTLY 0 / MISSING 0 / CLOSED 0 (cancel, refund, resume pay: out of scope)
- SM/market/library — functions 2: THERE 2 / PARTLY 0 / MISSING 0 / CLOSED 0
- SA/pages/myproject — functions 17: THERE 10 / PARTLY 1 / MISSING 4 / CLOSED 2
- SA/pages/infomation — functions 4: THERE 4 / PARTLY 0 / MISSING 0 / CLOSED 0
- SA/pages/infomationdetail — functions 1: THERE 1 / PARTLY 0 / MISSING 0 / CLOSED 0
- SA/pages/assetcenter/earnings — functions 7: THERE 4 / PARTLY 0 / MISSING 0 / CLOSED 3
- SA/pages/assetcenter/income-detail — functions 3: THERE 1 / PARTLY 0 / MISSING 1 / CLOSED 1
- SA/pages/assetcenter/analysis — functions 1: THERE 1 / PARTLY 0 / MISSING 0 / CLOSED 0
- SA/pages/video-bounty — functions 4: THERE 4 / PARTLY 0 / MISSING 0 / CLOSED 0

Total 88: THERE 67 / PARTLY 4 / MISSING 11 / CLOSED 6.

### F-im-account-coop

- subpackageB/pages/im/list — functions 8: THERE 6 / PARTLY 0 / MISSING 0 / CLOSED 2
- subpackageB/pages/im/chat — functions 16: THERE 12 / PARTLY 0 / MISSING 4 / CLOSED 0
- pages/address/address — functions 3: THERE 3 / PARTLY 0 / MISSING 0 / CLOSED 0
- pages/addressinfo/addressinfo — functions 1: THERE 1 / PARTLY 0 / MISSING 0 / CLOSED 0
- pages/shezhi/shezhi — functions 6: THERE 4 / PARTLY 0 / MISSING 0 / CLOSED 2
- pages/shezhi/about — functions 3: THERE 3 / PARTLY 0 / MISSING 0 / CLOSED 0
- pages/shezhi/marketing — functions 2: THERE 2 / PARTLY 0 / MISSING 0 / CLOSED 0
- pages/gerenziliao/gerenziliao — functions 13: THERE 8 / PARTLY 1 / MISSING 4 / CLOSED 0
- pages/userinfo/userinfo — functions 7: THERE 6 / PARTLY 0 / MISSING 0 / CLOSED 1
- pages/mylike/mylike — functions 6: THERE 4 / PARTLY 0 / MISSING 2 / CLOSED 0
- pages/crop/index — functions 1: THERE 1 / PARTLY 0 / MISSING 0 / CLOSED 0
- pages/privacy/index — functions 10: THERE 7 / PARTLY 0 / MISSING 3 / CLOSED 0
- pages/agreement/index — functions 1: THERE 1 / PARTLY 0 / MISSING 0 / CLOSED 0
- pages/deregister/index — functions 5: THERE 5 / PARTLY 0 / MISSING 0 / CLOSED 0
- pages/coop/list — functions 8: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 8
- pages/coop/invite-detail — functions 6: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 6
- pages/coop/invite — functions 2: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 2
- pages/coop/nearby — functions 2: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 2
- pages/coop/finance — functions 1: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 1
- pages/coop/settlement-detail — functions 1: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 1
- Total 102: THERE 63 / PARTLY 1 / MISSING 13 / CLOSED 25

## 3. Merchant tools (merchants may stay in the mini-program)

Abbreviations used below:
- **Gate**: CLOSED by `PlayerLaunch.merchantCenterEnabled`, which is false in Release (Core/PlayerLaunch.swift:13). Every `pages/merchant/*` link except `profile/index` goes to player home in Release (App/MPReviewedPageScreen.swift:62, App/MPParityKit.swift:170, Core/PlayerLaunch.swift:56-67). The in-app workbench `merchant-home` is gated the same way (App/QuestifyApp.swift:557). In Release, 设置 › 切换到商家端 opens `merchant-intro` instead (App/CheinDataL15SettingsLive.swift:79), and that page tells the merchant to use the mini-program (CheinUI/Sources/L02Discover/G1CMerchantIntro.swift:2).
- **+W**: content writes are also behind `ReviewedAreaSwitch.merchantWrites` (App/ReviewedAreaSwitch.swift:39/75), which allows test hosts only.
- Native screens named below exist in the App target but only open under DEBUG/TEST. They are not counted as present.
- MP = pages/merchant/. Lead "merchant" means the merchant section owns it if the gate is reopened.

| # | function | who | mini-program file:line | server path | app page id + file:line (live adapter file:line) | status | what is missing / smallest thing to build | lead | conf | freq |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | See workbench: today's to-dos, income, upcoming runs, live events | merchant | MP index/index.js:383,479,543,1139 | /api/merchant/dashboard, todo-summary, upcoming-runs, events | SessionMerchantWorkbenchView, App/QuestifyApp.swift:558 (App/ReviewedMerchantWorkbenchReadRoute.swift:10-12) | CLOSED | Gate | merchant | CERTAIN | 1 |
| 2 | See own merchant application status from workbench | merchant | MP index/index.wxml:37 | /api/merchant/info | App/ReviewedMerchantWorkbenchReadRoute.swift:90 | CLOSED | Gate | merchant | CERTAIN | 4 |
| 3 | Open or close the store for business (with confirm) | merchant | MP index/index.wxml:52 | /api/merchant/business-status/update, business-status | App/ReviewedMerchantWorkbenchReadRoute.swift:54 | CLOSED | Gate (+W) | merchant | CERTAIN | 2 |
| 4 | Scan a player's QR to verify a ticket, coupon or group code | merchant | MP index/index.wxml:92 (index.js:1582-1585) | /api/registration/scan_qr_code, scan_dynamic_code, /api/verify/groupcode/redeem, /api/coupon/verification | App/MPFirstClubApprovals.swift:269-272 | CLOSED | Gate | merchant | CERTAIN | 1 |
| 5 | Type a code by hand to verify | merchant | MP index/index.wxml:296 (index.js:1641) | /api/merchant/desk/redeem/resolve | Core/MerchantDeskManualCode.swift:29 | CLOSED | Gate | merchant | CERTAIN | 1 |
| 6 | Pick the chapter or station a verification belongs to | merchant | MP index/index.wxml:330,343 | /api/registration/scan_qr_code_chapter, scan_qr_code_station | Core/MerchantRedemptionContext.swift:43-44 | CLOSED | Gate | merchant | CERTAIN | 2 |
| 7 | Open a published project card / station page for a run | merchant | MP index/index.wxml:165 | /api/game/session/merchant/entries | Core/MerchantGameNodeService.swift:191 | CLOSED | Gate | merchant | CERTAIN | 2 |
| 8 | Workbench inbox: open, dismiss or clear message/invite items | merchant | MP index/index.wxml:242,252,267 | /api/im/conversations, /api/im/read, /api/coop/list | App/MerchantInboxPreviewSection.swift (Core/IMInbox.swift:210) | CLOSED | Gate (only the workbench preview is gated; player messages not checked here) | merchant | LIKELY | 2 |
| 9 | Manage merchant coupons (More › 管理优惠券) | merchant | MP index/index.wxml:282 (index.js:350) | subpackageMember/coupon?scope=MERCHANT | App/MPParityKit.swift:272 | CLOSED | Gate | merchant | CERTAIN | 3 |
| 10 | Apply to become a merchant: name, industry, location, hours, licence, extra documents | guest/player | MP apply/index.wxml:35-301 (index.js:661) | /api/merchant/merchant_registration, /api/category/list | MerchantOnboardingView, App/MPReviewedPageScreen.swift:755 (Core/MerchantBusinessMutation.swift:252); Release shows only `merchant-intro`, which hands off to the MP | CLOSED | Gate. Owner decision 3 removed the form from the app (G1CMerchantIntro.swift:2) | merchant | CERTAIN | 5 |
| 11 | Claim an existing store (search store, submit claim, see claim status) | player | MP components/merchant-claim-sheet/index.js:38,79,126 (apply/index.wxml:36) | /api/merchant/claims/submit, claims/status, /api/merchant/list | Core/MPGap/MerchantCoop/MerchantGapRound4.swift:166,180 | CLOSED | Gate (merchant-intro 认领已有门店 is preview-only, G1CMerchantIntro.swift header) | merchant | CERTAIN | 5 |
| 12 | See application review status; reapply after rejection | player | MP apply/index.wxml:308 | /api/merchant/info | MerchantOnboardingView (App/MPReviewedPageScreen.swift:755) | CLOSED | Gate (merchant-intro status states are preview-only) | merchant | CERTAIN | 4 |
| 13 | Ledger: list redemptions with a filter, open one | merchant | MP ledger/index.wxml:23,44 | /api/merchant/finance/redemptions | MerchantLedgerSettlementOverview, App/MPReviewedPageScreen.swift:717 (Core/MerchantCoopReads.swift:72) | CLOSED | Gate | merchant | CERTAIN | 2 |
| 14 | Ledger: settlement overview, entries, public-transfer batches | merchant | MP ledger/index.wxml:106-159 | /api/merchant/finance/overview, settlement-entries, public-transfer-batches | App/MPReviewedPageScreen.swift:717 (Core/MerchantBusinessQuery.swift:87-90) | CLOSED | Gate | merchant | CERTAIN | 3 |
| 15 | See one redemption/order detail | merchant | MP ledger/order-detail/index.js (load) | /api/merchant/finance/redemption-detail | App/MPReviewedPageScreen.swift:732 (Core/MerchantBusinessQuery.swift:94) | CLOSED | Gate | merchant | CERTAIN | 3 |
| 16 | See a transfer batch detail; copy voucher number | merchant | MP ledger/batch-detail/index.wxml:17 | /api/merchant/finance/public-transfer-batch-detail | App/MPReviewedPageScreen.swift:743 (Core/MerchantBusinessQuery.swift:91) | CLOSED | Gate | merchant | CERTAIN | 4 |
| 17 | After-sales list: switch bucket, search, load more, open case | merchant | MP aftercare/index.wxml:13,35,39,52 | /api/merchant/aftercare/list | App/MPReviewedPageScreen.swift:769 (Core/MerchantBusinessQuery.swift:84) | CLOSED | Gate | merchant | CERTAIN | 2 |
| 18 | After-sales case detail; copy refund number | merchant | MP aftercare/detail/index.wxml:58 | /api/merchant/aftercare/detail, manual-case-detail | Core/MerchantBusinessQuery.swift:85 | CLOSED | Gate | merchant | CERTAIN | 2 |
| 19 | Answer a refund request: decision, add/remove evidence photos, submit | merchant | MP aftercare/detail/index.wxml:24,156,159,188,190 | /api/merchant/aftercare/respond | App/MerchantAftercareEvidenceFlow.swift (App/MerchantApprovals/MPFirstMerchantApprovals.swift:13) | CLOSED | Gate | merchant | CERTAIN | 2 |
| 20 | Prediction inbox: open round, pick the result, confirm, settle, recheck | merchant | MP predict/index.wxml:44-84 | /api/merchant/predict/inbox, predict/settle | SessionMerchantPredictionLinkScreen, App/MPReviewedPageScreen.swift:792 (Core/MerchantMarketingService.swift:156,193) | CLOSED | Gate (settle also refused without the flag, MPFirstMerchantApprovals.swift:79) | merchant | CERTAIN | 3 |
| 21 | Old merchant link `profile?id=` opens the public merchant home | guest/player | MP profile/index.js:68 | /api/merchant/public-home | PublicMerchantHomeView, App/MPReviewedPageScreen.swift:710 (Core/PublicMerchantHomeReading.swift:32) | THERE | | — | CERTAIN | 4 |
| 22 | Old merchant link `profile?poiId=` opens the POI page | guest/player | MP profile/index.js:54 | (redirect to subpackageRoam/poi-detail) | App/MPReviewedPageScreen.swift:713 shows unavailable when poiId is set | PARTLY | the poiId form shows "unavailable" in the app; send it to the POI detail page instead | ui-1 | CERTAIN | 5 |
| 23 | Marketing home: overview, links to brand, coupons, my content, coop center | merchant | MP marketing/index.wxml:40-133 | /api/merchant/marketing-home | SessionMerchantMarketingLinkScreen, App/MPReviewedPageScreen.swift:788 (App/ReviewedProductionRoutes.swift:200) | CLOSED | Gate | merchant | CERTAIN | 3 |
| 24 | Read a store's public reviews; view review photos | guest/player | MP reviews/index.js:270, index.wxml:177 | /api/merchant/reviews/public | PublicMerchantReviewsView via public home, App/AppSession.swift:824 (Core/PublicMerchantReviews.swift:103) | THERE | (the MP link to `pages/merchant/reviews/index` itself is gated; reached from the public home instead) | — | CERTAIN | 3 |
| 25 | Write a review after a visit: stars, text, up to 9 photos | player | MP reviews/index.wxml:106-127 (index.js:446) | /api/merchant/reviews/create | PublicMerchantReviewEditor, App/PublicMerchantReviewsView.swift:52 (Core/PublicMerchantReviewWrites.swift:31,44) | THERE | | — | CERTAIN | 4 |
| 26 | Report a public review | player | MP reviews/index.wxml:231,243 (index.js:638) | /api/merchant/reviews/report | App/PublicMerchantReviewsView.swift:115 (Core/PublicMerchantReviewWrites.swift:44) | THERE | | — | CERTAIN | 5 |
| 27 | Manage own reviews: filter, load more | merchant | MP reviews/index.wxml:84,249 (index.js:269) | /api/merchant/reviews/manage | App/MPReviewedPageScreen.swift:775 | CLOSED | Gate | merchant | CERTAIN | 2 |
| 28 | Reply to a review; edit or delete the reply; recover a reply that was sent but not confirmed | merchant | MP reviews/index.wxml:6,7,188-216 | /api/merchant/reviews/reply, reply/update, reply/delete, reply/receipt | App/MerchantReviewReplyRecoveryView.swift (MPFirstMerchantApprovals.swift:14; Core/MerchantReviewOriginalReceiptReader.swift:16) | CLOSED | Gate | merchant | CERTAIN | 2 |
| 29 | Merchant reports a review on own store | merchant | MP reviews/index.js:636 | /api/merchant/reviews/manage/report | MPFirstMerchantApprovals.swift:15 | CLOSED | Gate | merchant | CERTAIN | 4 |
| 30 | Coop relation home: partner clubs and their post feed; open a club | merchant | MP relation/index.wxml:13-62 | /api/merchant/relation-home, /api/club/post/feed, /api/club/my | SessionCoopRelationDiscoveryView, App/MPReviewedPageScreen.swift:699 (Core/CooperationFlowService.swift:34) | CLOSED | Gate | merchant | CERTAIN | 3 |
| 31 | Write a post from the relation page (composer) | merchant | MP relation/index.wxml:22,70 | (cy-post-compose) | App/MPReviewedPageScreen.swift:699 | CLOSED | Gate (on this page; the like/follow/repost feed actions on it were not checked against the player club feed) | merchant | LIKELY | 4 |
| 32 | City nodes: list own nodes, see quota | merchant | MP citynode/index.js:202 | /api/merchant/city-node/list | merchantCityNodeHub, App/MPReviewedPageScreen.swift:876 (Core/MerchantContentService.swift:349) | CLOSED | Gate | merchant | CERTAIN | 3 |
| 33 | Claim a claimable city node; cancel a claim | merchant | MP citynode/index.wxml:26,57,111 | /api/merchant/city-node/claimable, claim, claim/cancel | App/MerchantContentMPWriteRoute.swift:19 (Core/MerchantContentService.swift:352) | CLOSED | Gate (+W, App/CityMerchantOperationsView.swift:127) | merchant | CERTAIN | 4 |
| 34 | Show a node's poster code | merchant | MP citynode/index.wxml:82 | /api/merchant/city-node/poster-code | Core/MerchantContentService.swift:395 | CLOSED | Gate | merchant | CERTAIN | 4 |
| 35 | Take a node offline / back online | merchant | MP citynode/index.wxml:87 | /api/merchant/city-node/offline | App/MerchantContentMPWriteRoute.swift:19 | CLOSED | Gate (+W) | merchant | CERTAIN | 4 |
| 36 | Scan a player at a city node to redeem; see receipt | merchant | MP citynode/index.wxml:27 (index.js:517,550) | /api/verify/citynode/redeem, /api/verify/citynode/receipt | Core/CityNodeRedemption.swift:11, Core/CityNodeRedemptionReceiptReading.swift:48 | CLOSED | Gate | merchant | CERTAIN | 2 |
| 37 | Create a city node from a template (store address, template config, submit) | merchant | MP citynode/create/index.wxml:31-82 (index.js:416) | /api/merchant/city-node/save, city-node/template/submit | MerchantCityNodeCreateView, App/MPReviewedPageScreen.swift:879 (App/MerchantContentMPWriteRoute.swift:20) | CLOSED | Gate (+W) | merchant | CERTAIN | 4 |
| 38 | Brand page: upload logo and cover | merchant | MP decor/index.wxml:59,70,523,529 | /api/merchant/decor/save, /api/merchant/update | MerchantOperationsHomeView, App/MPReviewedPageScreen.swift:850 (App/ReviewedMerchantWorkbenchReadRoute.swift:63) | CLOSED | Gate (+W) | merchant | CERTAIN | 4 |
| 39 | Brand page: edit name, slogan, story and basic fields | merchant | MP decor/index.wxml:111,114,392,451 | /api/merchant/decor/save, /api/merchant/update | App/MPReviewedPageScreen.swift:850 (Core/MPGap/MerchantCoop/MerchantGapRemaining.swift:181) | CLOSED | Gate (+W) | merchant | CERTAIN | 4 |
| 40 | Brand page: choose store tags, add a custom tag | merchant | MP decor/index.wxml:140,164,167,492 | /api/merchant/decor/save, /api/category/list | App/MerchantDecorTagEditor.swift | CLOSED | Gate (+W) | merchant | CERTAIN | 4 |
| 41 | Brand page: pin or clear a featured activity; publish a new one | merchant | MP decor/index.wxml:212-240 | /api/merchant/decor/save, /api/activity/list | App/MerchantFeaturedActivityPicker.swift | CLOSED | Gate (+W) | merchant | CERTAIN | 4 |
| 42 | Brand page: preview own public home | merchant | MP decor/index.wxml:85 | /api/merchant/public-home | App/MPReviewedPageScreen.swift:858 | CLOSED | Gate (players can open any public home: row 21) | merchant | CERTAIN | 4 |
| 43 | Edit cooperation settings (available time, demand, capacity, charge type, open to coop) | merchant | MP decor/coop-setting/index.wxml:75-118 | /api/merchant/coop-profile, coop-profile/save | MerchantDecorLinkedPage, App/MPReviewedPageScreen.swift:867 (App/ReviewedMerchantWorkbenchReadRoute.swift:63) | CLOSED | Gate (+W) | merchant | CERTAIN | 4 |
| 44 | Edit store photo gallery (add, remove, save) | merchant | MP decor/gallery/index.wxml:24,26,37 | /api/merchant/decor/save | App/MerchantGalleryBatchView.swift, App/MPReviewedPageScreen.swift:867 | CLOSED | Gate (+W) | merchant | CERTAIN | 4 |
| 45 | Standing perk templates: create, edit, delete | merchant | MP decor/perks/index.wxml:86,103,218 | /api/coop/perk-template/list, save, delete | MerchantPerkTemplatesHost, App/MPReviewedPageScreen.swift:873 (Core/CooperationFlowContracts.swift:321) | CLOSED | Gate | merchant | CERTAIN | 4 |
| 46 | Coop center: recruiting topics and official events; open a topic or event | merchant | MP coop-center/index.wxml:12,28,64 | /api/merchant/recruit-routes, /api/merchant/marketing-home | merchantCoopCenterDestination, App/MPReviewedPageScreen.swift:902 (Core/MerchantCoopCoverageA.swift:12) | CLOSED | Gate | merchant | CERTAIN | 3 |
| 47 | Customer list: filter by segment, source and tag; clear filters | merchant | MP customer/index.wxml:16,135-169 | /api/merchant/crm/customers/list | App/MPReviewedPageScreen.swift:779 (Core/MerchantBusinessQuery.swift:79) | CLOSED | Gate | merchant | CERTAIN | 2 |
| 48 | Save a filter as a segment; apply a saved segment | merchant | MP customer/index.wxml:143,175 | /api/merchant/crm/segments | MPFirstMerchantApprovals.swift:34 | CLOSED | Gate | merchant | CERTAIN | 3 |
| 49 | Tag many customers at once | merchant | MP customer/index.wxml:33,35 | /api/merchant/crm/customers/tags/batch | MPFirstMerchantApprovals.swift:13 | CLOSED | Gate | merchant | CERTAIN | 3 |
| 50 | Call a customer or copy the phone number | merchant | MP customer/index.wxml:86,87 (index.js:648) | /api/merchant/crm/customers/{id}/contact | App/MerchantCustomerContactFlow.swift | CLOSED | Gate | merchant | CERTAIN | 3 |
| 51 | Export customers to a file; check status; download | merchant | MP customer/index.wxml:47,49,115 | /api/merchant/crm/exports, exports/{id}/status, exports/{id}/download | MPFirstMerchantApprovals.swift:34 | CLOSED | Gate | merchant | CERTAIN | 4 |
| 52 | Customer detail: add or hide a note, correct a note | merchant | MP customer/detail/index.wxml:88,122-155 | /api/merchant/crm/customers/{id}/notes, notes/hide | App/MerchantCustomerDetailSections.swift (MPFirstMerchantWriteRoute.customerSuffixes, MPFirstMerchantApprovals.swift:45) | CLOSED | Gate | merchant | CERTAIN | 3 |
| 53 | Customer detail: add or remove a tag | merchant | MP customer/detail/index.wxml:106,114 | /api/merchant/crm/customers/{id}/tags, tags/remove | MPFirstMerchantApprovals.swift:45 | CLOSED | Gate | merchant | CERTAIN | 3 |
| 54 | Campaign history: list and detail | merchant | MP crm-campaigns/index.wxml:24 | /api/merchant/crm/campaigns, campaigns/{id} | MerchantCampaignHistoryHost, App/MPReviewedPageScreen.swift:783 (Core/MerchantEngagementContracts.swift:131) | CLOSED | Gate | merchant | CERTAIN | 4 |
| 55 | Station in a game: accept or decline (with reason) | merchant | MP game-node/index.wxml:103,104,197,199 | /api/game/session/command (STATION_ACCEPT/DECLINE) | SessionMerchantGameNodeView, App/MPReviewedPageScreen.swift:885 (MPFirstMerchantApprovals.swift:42) | CLOSED | Gate | merchant | CERTAIN | 3 |
| 56 | Station: tick the ready checklist, set service time, mark ready | merchant | MP game-node/index.wxml:113,134,145 | /api/game/session/command (STATION_READY) | App/MerchantStationServiceTimeFields.swift | CLOSED | Gate | merchant | CERTAIN | 3 |
| 57 | Station: pause (with reason) and resume | merchant | MP game-node/index.wxml:60,155,208,233 | /api/game/session/command (STATION_PAUSE/RESUME) | App/MPReviewedPageScreen.swift:885 | CLOSED | Gate | merchant | CERTAIN | 3 |
| 58 | Station: scan or open a player submission; approve or reject (with reason) | merchant | MP game-node/index.wxml:62,63,245-252 | /api/game/session/command (VERIFY_SUBMISSION) | App/MerchantStationSubmissionImportView.swift | CLOSED | Gate | merchant | CERTAIN | 2 |
| 59 | Station: show the live check-in code for players | merchant | MP game-node/index.wxml:59 (index.js:616) | /api/merchant/chapter-node/live-checkin-code | App/MerchantStationLiveCodeView.swift (Core/MerchantGameNodeService.swift:193) | CLOSED | Gate | merchant | CERTAIN | 2 |
| 60 | Station: confirm or retry a write whose result is unknown | merchant | MP game-node/index.wxml:15,16 | /api/game/session/receipt | MPFirstMerchantApprovals.swift:64 | CLOSED | Gate | merchant | CERTAIN | 4 |
| 61 | Verification records: today's arrivals plus records by bucket | merchant/staff | MP verify-records/index.wxml:53 (index.js:121,156) | /api/merchant/finance/redemptions, /api/merchant/desk/arrivals/today | App/MPReviewedPageScreen.swift:765 (Core/MerchantCoopLaneBContract.swift:9) | CLOSED | Gate | merchant | CERTAIN | 2 |
| 62 | Bundle reservations for the next days | merchant | MP bundle-reservations/index.js:2 | /api/free-explore/bundle/merchant/reservations | MerchantBundleReservationsView, workbench only (Core/MerchantBundleReservations.swift:55) | CLOSED | Gate | merchant | CERTAIN | 2 |
| 63 | Mark a bundle reservation as no-show | merchant | MP bundle-reservations/index.wxml:23 (index.js:123) | /api/free-explore/bundle/merchant/reservation/{id}/no-show | App/MerchantBundleReservationsView.swift:16 | CLOSED | Gate + `merchantWrites` | merchant | CERTAIN | 3 |
| 64 | See the payout account (read only); copy the signing link | merchant | MP payout-account/index.wxml:41 (index.js:81) | /api/merchant/payout-account | MerchantPayoutAccountView, App/MPParityKit.swift:254 (App/ReviewedPlayerWriteLeases.swift:20) | CLOSED | Gate | merchant | CERTAIN | 4 |
| 65 | Team: list staff and roles | merchant | MP team/index.js:433,483 | /api/merchant/operators/list, operators/roles | App/MPReviewedPageScreen.swift:793 (Core/MerchantBusinessQuery.swift:98-99) | CLOSED | Gate | merchant | CERTAIN | 4 |
| 66 | Team: invite staff with a role; revoke an invite | merchant | MP team/index.wxml:86,92,102 | /api/merchant/operators/invite, invite/revoke | MPFirstMerchantApprovals.swift:16-17 | CLOSED | Gate | merchant | CERTAIN | 4 |
| 67 | Team: change a staff role; remove staff | merchant | MP team/index.wxml:71,102,112,119 | /api/merchant/operators/role, operators/remove | MPFirstMerchantApprovals.swift:16-17 | CLOSED | Gate | merchant | CERTAIN | 5 |
| 68 | Accept an invitation to join a store's staff | player (invitee) | MP team/index.wxml:22,38 (index.js:790,815) | /api/merchant/operators/invite/preview, invite/accept | MerchantOperatorInvitationLandingView, App/MPReviewedPageScreen.swift:795 (Core/MerchantEngagementContracts.swift:197) | CLOSED | Gate (also `.merchantInvitation` intents go home, Core/PlayerLaunch.swift:79) | merchant | CERTAIN | 5 |

- pages/merchant/index/index — functions 9: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 9
- pages/merchant/apply/index — functions 3: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 3
- pages/merchant/ledger/index — functions 2: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 2
- pages/merchant/ledger/order-detail/index — functions 1: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 1
- pages/merchant/ledger/batch-detail/index — functions 1: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 1
- pages/merchant/aftercare/index — functions 1: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 1
- pages/merchant/predict/index — functions 1: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 1
- pages/merchant/aftercare/detail/index — functions 2: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 2
- pages/merchant/profile/index — functions 2: THERE 1 / PARTLY 1 / MISSING 0 / CLOSED 0
- pages/merchant/marketing/index — functions 1: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 1
- pages/merchant/reviews/index — functions 6: THERE 3 / PARTLY 0 / MISSING 0 / CLOSED 3
- pages/merchant/marketing/ai-insight/index — left out (AI)
- pages/merchant/relation/index — functions 2: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 2
- pages/merchant/citynode/index — functions 5: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 5
- pages/merchant/citynode/create/index — functions 1: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 1
- pages/merchant/decor/index — functions 5: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 5 (subscription tier purchase left out: payment)
- pages/merchant/decor/ai-npc/index — left out (AI)
- pages/merchant/decor/coop-setting/index — functions 1: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 1
- pages/merchant/decor/gallery/index — functions 1: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 1
- pages/merchant/decor/perks/index — functions 1: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 1
- pages/merchant/coop-center/index — functions 1: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 1
- pages/merchant/customer/index — functions 5: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 5
- pages/merchant/game-node/index — functions 6: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 6
- pages/merchant/customer/detail/index — functions 2: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 2
- pages/merchant/verify-records/index — functions 1: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 1
- pages/merchant/bundle-reservations/index — functions 2: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 2
- pages/merchant/payout-account/index — functions 1: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 1
- pages/merchant/crm-campaigns/index — functions 1: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 1
- pages/merchant/team/index — functions 4: THERE 0 / PARTLY 0 / MISSING 0 / CLOSED 4
- Total: 68 functions: THERE 4 / PARTLY 1 / MISSING 0 / CLOSED 63

## 4. CLOSED

### E1-member

- Free-explore entitlement: view, reserve, cancel, swap merchant, merchant reviews, refund quote (rows 1-7) — `freeExploreBundleReadApproval` never issued (+ `bundleApprovals = .closed`) — App/AppCompositionRoot.swift:133,136; App/BundleComposition.swift:59; also CheinUnservedFeature.moneyExtras — CheinUI/Sources/CheinRoute/CheinUnservedFeature.swift:33, used App/BundleCommerceMount.swift:97; reservation write also Core/FreeExploreLaunchService.swift:40
- Merchant published coupons: list, detail, stats, stop (rows 38-41) — PlayerLaunch.merchantCenterEnabled (false in Release) — Core/PlayerLaunch.swift:13; stop also ReviewedAreaSwitch.merchantWrites — App/ReviewedAreaSwitch.swift:39 (see App/ReviewedPlayerWriteLeases.swift:1007-1013)
- Node-owner scan/verify and counts, edit merchant sign-up, open merchant template in participation detail (rows 48-50) — PlayerLaunch.merchantCenterEnabled — Core/PlayerLaunch.swift:13 (LIKELY: the CheinUI states exist only in previews)

### E2-member-A

- Withdraw earnings — ReviewedAreaSwitch.payout (and ReleaseMoneyWriteSwitch .withdrawal) — App/ReviewedAreaSwitch.swift:30-32, :103; entry hidden CheinUI/Sources/L17Topics/Earnings.swift:186-190
- My club settlement — payouts off: ReviewedAreaSwitch.payout, hard gate `L17Live.isLive` — App/ReviewedAreaSwitch.swift:30; CheinUI/Sources/L17Topics/Earnings.swift:194-199
- Personal payout receiver — same as above — CheinUI/Sources/L17Topics/Earnings.swift:194-199
- Organizer share (主办分润) — ChinaReviewedRouteCapability route mark `.payout` for /api/club-direct-merchant/club — Core/ChinaReviewedRouteCapability.swift:347; dropped CheinUI/Sources/L17Topics/Earnings.swift:560-570
- Received requests on my topic (coop list) — PlayerLaunch.merchantCenterEnabled (false in Release; `pages/coop/` prefix) — Core/PlayerLaunch.swift:10-14, :40; dropped CheinUI/Sources/L17Topics/Projects.swift:702-712
- Merchant-scope 我的项目 (merchant list, chapter applications, invites) — PlayerLaunch.merchantCenterEnabled — Core/PlayerLaunch.swift:10-14; App/CheinDataL17TopicsLive.swift:224

### F-im-account-coop

- Coop invites in the inbox (#7) — PlayerLaunch.merchantCenterEnabled — Core/PlayerLaunch.swift:10-14; IMListView merchant strip is sample text, CheinUI/Sources/L06Messages/IMListView.swift:276-330
- Merchant prediction entry in inbox (#8) — PlayerLaunch.merchantCenterEnabled — Core/PlayerLaunch.swift:10-14,40
- Become a merchant (#31) — PlayerLaunch.merchantCenterEnabled — App/CheinDataL15SettingsLive.swift:77-81; CheinUI/Sources/L15Account/SettingsScreen.swift:306
- Merchant brand center from settings (#32) — PlayerLaunch.merchantCenterEnabled — App/QuestifyApp.swift:554-560
- Merchant starts a cooperation from a player profile (#59) — PlayerLaunch.merchantCenterEnabled — Core/PlayerLaunch.swift:41
- All pages/coop/* functions (#83-#102) — PlayerLaunch.merchantCenterEnabled — Core/PlayerLaunch.swift:13,41; App/MPReviewedPageScreen.swift:62; App/MPParityKit.swift:170
- Club settlement detail (#102, source=club) — also ReleaseMoneyWriteSwitch.payoutEnabled — Core/ChinaReviewedRouteCapability.swift:2904; App/CheinDataL09ClubOfficeLive.swift:31-35
- Left out (not counted): coop deposit pay / refund retry (pages/coop/list/index.wxml:94,98,230,234; invite-detail goDeposit) as payments; invite-alert subscribe switch (im/list index.wxml:44, WeChat subscribe); AI chat records (shezhi.wxml:24).

### G-merchant

- All merchant-center functions (rows 1-20, 23, 27-68) — `PlayerLaunch.merchantCenterEnabled` (false in Release) — Core/PlayerLaunch.swift:13. It is checked at App/MPReviewedPageScreen.swift:62 (MP links), App/MPParityKit.swift:170, App/QuestifyApp.swift:557 (`merchant-home` workbench), App/CheinDataL15SettingsLive.swift:79 (the settings row goes to `merchant-intro`) and Core/PlayerLaunch.swift:77-81 (deep links, push, scan, staff invitations).
- Merchant content writes (business status, brand/decor, gallery, coop settings, city nodes, bundle no-show) — `ReviewedAreaSwitch.merchantWrites` (test hosts only) — App/ReviewedAreaSwitch.swift:39,75. It is used at App/MerchantBundleReservationsView.swift:16, App/CityMerchantOperationsView.swift:127, App/ReviewedPlayerWriteLeases.swift:26,2000.
- Merchant application in the app — the onboarding form is behind the same gate, and owner decision 3 also removed it from the Release intro page (CheinUI/Sources/L02Discover/G1CMerchantIntro.swift:2). Merchants are sent to the mini-program.
- Note: the MP-first CRM, after-sales, review-reply and team writes (App/MerchantApprovals/MPFirstMerchantApprovals.swift:9-17) are not behind `merchantWrites`. They are closed only because their screens are hidden by `merchantCenterEnabled`.

## 5. Not finished

- A-main: not reviewed in this run.
- B-play: not reviewed in this run.
- C-activity-publish-topic: not reviewed in this run.
- D-club: not reviewed in this run.
### E1-member

- Left out as buying: free-explore catalog/purchase receipt (free-explore/index.js:145-157, /api/free-explore/bundle/catalog, /order/receipt).
- Rows 20, 27, 30, 32 (result lookups) judged from the shared InvoiceLaunchPresentation "unknown" states; did not trace each to /api/invoice/request or /titles/request inside Core.
- Rows 48-50: did not confirm in MP code that these show only for merchant/node-owner registrations; inferred from showOrderStats (info.status==1) and target pages.
- Row 53: did not check whether 我 → 关于 (L01Me.swift:384) is shown for live accounts; its sheet uses fixture text either way.
- Orient-score rows: City Orienteering HTML itself is behind CheinCityGames.previewBuild (CheinUI/Sources/CheinRoute/CheinCityGames.swift:16); rounds may still come from mini-program play. Did not check the old App OrientScoreView is reachable through any CheinUI bridge besides App/MPReviewedPageScreen.swift:1061 (mini-program deep links).
- Did not run the app; reachability judged from code only.

### E2-member-A

- Did not trace each Core reader down to its exact request builder; server paths for app rows come from the adapter / Core comments and the route list in Core/ChinaReviewedRouteCapability.swift.
- Did not check whether ChinaReviewedRouteCapability marks (beyond /api/club-direct-merchant) close any THERE row at runtime in production (for example invoice, team create, video bounty writes); those rows assume the route is admitted.
- Did not check the support sheet rows (L13Support.rows) per market; row 9 assumes at least one contact way is shown.
- Old App views (ProfileOrderDetailView, ExploreCompletionView, MemberReportProgressDetailView, MyProjectTabViews, OrderCenterEntryView) have some of the MISSING functions; I counted CheinUI pages only and did not confirm whether any CheinUI route still opens those old views, except the MP-path link screen for row 20.
- Order page also hosts the play-activity-detail scene (SM/order/order.wxml:21-25); its functions belong to the event detail group and were not counted here.
- No promo-branch-only functions in this group (promo-only-taps.txt lists none under subpackageMember or subpackageA).

### F-im-account-coop

- Settings scene sheets opened from shezhi (settings-profile nickname+email form, settings-feedback, club-apply, merchant-apply, member-withdraw via submitSceneForm, shezhi.wxml:81-87) not checked one by one; their own pages belong to other groups.
- cy-profile (userinfo) has more handlers that apply only to the own profile (goWall, goAlbum, goFeatured, claimNewcomer, etc.); only the viewer=other ones were mapped. The subject-is-merchant branch (merchant public home, report merchant, correction, node favorite) was not checked.
- Report page live wiring (#18, #57) taken from the report-list / report entry and the CheinSafety guard, not followed into App/CheinDataL16GrowthLive.swift.
- Hide conversation (#5, #20): app allows it for direct and system chats only; MP official chats (type 3) not compared.
- Phone bind (#46) depends on `phoneLinkOffered()`; when it is shown in Release was not checked.
- Promo branch not used: none of these pages are in promo-only-taps.txt.

### G-merchant

- Field-by-field parity inside the DEBUG/TEST-only native merchant screens was not checked. Every function behind the gate is CLOSED, so it was not needed for status.
- Relation page (row 31): its post-feed actions (like, follow, repost, open club) were not compared with the player club feed. Another group owns that.
- Navigation-only taps that land on pages outside this group were skipped: assetcenter/earnings, myproject, im/list, coop/settlement-detail, club/governance, publish/activity, official-detail, topic/merchantinfo.
- Left out on purpose: marketing/ai-insight and decor/ai-npc (AI), the decor subscription tier purchase (payment), the ledger settle-alert toggle (WeChat subscribe message) and the decor QR code preview (mini-program code).


## Appendix: full rows per group (THERE rows included)

### E1-member

Paths: MP = chengyinhub-xcx/subpackageMember/ (master; this group has no promo-only taps in promo-only-taps.txt). PD = components/scene-member-participation-detail/index.* (shared by mycanyu and mycanyuinfo). App: CheinUI/Sources/..., live adapters in App/.

| # | function | who | mini-program file:line | server path | app page id + file:line (live adapter file:line) | status | what is missing / smallest thing to build | lead | conf | freq |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | See my free-explore entitlement: units, validity, reservations, after-sales cases (also the "自由探索权益" entry in participation detail, PD wxml:64) | player | free-explore/index.js:124-128 | GET /api/free-explore/bundle/order | no CheinUI page (CheinLink "free-explore" only in previews, L12Passes/ParticipationDetailScreen.swift:301-303); old App entry App/ProfileOrdersView.swift:696-698 needs `freeExploreBundleReadApproval` | CLOSED | Built in App/Bundle*.swift but never switched on: approval defaults nil (App/AppCompositionRoot.swift:133), `bundleApprovals = .closed` (:136), bundles listed under CheinUnservedFeature.moneyExtras | | CERTAIN | 3 |
| 2 | Reserve a unit: pick store, date, time, confirm | player | free-explore/index.js:341-372 | POST /api/free-explore/bundle/reservation | App/BundleReserveWindowView.swift (unmounted) | CLOSED | as row 1; also `permitsReservationDispatch` false (Core/FreeExploreLaunchService.swift:40) | | CERTAIN | 3 |
| 3 | Cancel a reservation, normal or with the monthly free cancel (quote then cancel) | player | free-explore/index.js:256-280 | GET /api/free-explore/bundle/reservation/{id}/cancel-quote, POST .../cancel | App/BundleCancelView.swift, App/BundleCancelCanceler.swift (unmounted) | CLOSED | as row 1 | | CERTAIN | 4 |
| 4 | Swap to another merchant when the merchant has left | player | free-explore/index.js:296-325 | GET /api/free-explore/bundle/exit-options, POST /api/free-explore/bundle/exit-decision | App/BundleExitSwapView.swift (unmounted) | CLOSED | as row 1 | | CERTAIN | 5 |
| 5 | Read a used merchant's public reviews, load more | player | free-explore/index.js:165-195 | POST /api/merchant/public-home, POST /api/merchant/reviews/public | App/BundleCommerceMount.swift:51 (.review, unmounted) | CLOSED | as row 1 | | CERTAIN | 4 |
| 6 | Write a review (1-5 stars, 2-1000 chars) of a merchant used through the bundle | player | free-explore/index.js:205-222 | POST /api/merchant/reviews/create | App/BundleCommerceMount.swift:854 (unmounted) | CLOSED | as row 1 | | CERTAIN | 4 |
| 7 | See refundable amount of the bundle | player | free-explore/index.js:248-251 | GET /api/free-explore/bundle/order/refund-quote | App/BundleRefundQuoteView.swift (unmounted) | CLOSED | as row 1 | | CERTAIN | 5 |
| 8 | View my role card for a theme (attributes, RPG stats), refresh; reached from participation detail/list "我的角色卡" (PD wxml:67) | player | character/index.js:47-69 | GET /api/play/character | character → live opens participation-list (L16Growth/L16Chrome.swift:105-111); CharacterPage.swift:100-101 "live app never shows this page"; list/detail rows preview-only (L12Passes/ParticipationListScreen.swift:233-235, ParticipationDetailScreen.swift:292-300) | MISSING | No live read in any CheinData adapter. Old App/CharacterCardReadbackView.swift + Core/CharacterCardReadback.swift:344 exist (used by old App/ActivityDetailView.swift:772); smallest: add `character(topicID)` to L16GrowthData backed by CharacterCardReadback and show the row in live participation detail. searched: api/play/character, 角色卡, character, CharacterCard in App/Core/CheinUI | ui-1 | CERTAIN | 3 |
| 9 | Pick one of my current orienteering rounds to see its scoring | player | orient-score/index.js:60-85 | GET /api/play/orient/session/current | orient-score → participation-list (L16Chrome.swift:110-111); "定向成绩" row preview-only (ParticipationDetailScreen.swift:292-300) | OUT (Orienteering, left out by decision) | No CheinData adapter calls orient/scoring. Old App/OrientScoreView.swift (OrientScoreDeepLinkScreen :766) has it but is not reached from CheinUI. Smallest: live route orient-score → OrientScoreDeepLinkScreen from participation detail. searched: orient/scoring, orient/session/current, 定向成绩, OrientScore | games | CERTAIN | 3 |
| 10 | View round score: entries, total, appeal states | player | orient-score/index.js:89-91 | GET /api/orient/scoring/session/{id} | as row 9 | OUT (Orienteering, left out by decision) | as row 9 (L19Games/L19Sheets.swift:158 links "orient-score" from the HTML-game menu only). searched: as row 9 | games | CERTAIN | 3 |
| 11 | View this round's leaderboard | player | orient-score/index.js:103-117 | GET /api/orient/scoring/session/{id}/leaderboard | as row 9; old App/MPGap/PlayRoam/PlayCompanionBoardView.swift:11 not in CheinUI | OUT (Orienteering, left out by decision) | as row 9. searched: scoring/session leaderboard, 看本场榜单 | games | CERTAIN | 3 |
| 12 | Sync passed tasks into the score | player | orient-score/index.js:254,294-313 | POST /api/orient/scoring/session/{id}/sync | as row 9 (lease exists App/ReviewedOrientScoreReviewLease.swift:17) | OUT (Orienteering, left out by decision) | as row 9. searched: scoring .../sync, 同步已通过任务 | games | CERTAIN | 4 |
| 13 | Settle the round | player | orient-score/index.js:255,294-313 | POST /api/orient/scoring/session/{id}/settle | as row 9 | OUT (Orienteering, left out by decision) | as row 9. searched: scoring .../settle, 结算本局 | games | CERTAIN | 4 |
| 14 | Appeal one score entry or a missed task (node id), reason 1-500 | player | orient-score/index.js:256,266-280 | POST /api/orient/scoring/appeal | as row 9 (old App/OrientScoreReviewSection.swift:110); my appeals list only is THERE in appeal page (App/CheinDataL16GrowthLive.swift:277) | OUT (Orienteering, left out by decision) | as row 9: no way to file a new score appeal. searched: scoring/appeal, 申诉这一条, 申诉漏记任务 | games | CERTAIN | 4 |
| 15 | Raise a score dispute | player | orient-score/index.js:262,266-313 | POST /api/orient/scoring/dispute | as row 14 | OUT (Orienteering, left out by decision) | as row 9. searched: scoring/dispute, 提出成绩争议 | games | CERTAIN | 5 |
| 16 | Ask for a manual check when a write result is unknown | player | orient-score/index.js:179-205 | POST /api/orient/scoring/session/{id}/recovery | as row 9 | OUT (Orienteering, left out by decision) | as row 9. searched: scoring .../recovery, 请人工核对 | games | CERTAIN | 5 |
| 17 | Look up the result of an unconfirmed score write | player | orient-score/index.js:141-155 | GET /api/orient/scoring/receipt | as row 9 | OUT (Orienteering, left out by decision) | as row 9. searched: scoring/receipt, 查看结果 | games | LIKELY | 5 |
| 18 | List my invoice applications, filter by status | player | invoice/index.js:42,56 | /api/invoice/list | invoice-list L14Wallet/L14Invoices.swift:52,66 (App/CheinDataL14WalletLive.swift:38) | THERE | | | CERTAIN | 4 |
| 19 | Withdraw a submitted application (list and detail) | player | invoice/index.js:89; invoice-detail/index.js:23 | /api/invoice/cancel | L14Invoices.swift:117,500 (CheinDataL14WalletLive.swift:105) | THERE | | | CERTAIN | 5 |
| 20 | Check result of an unconfirmed application | player | invoice/index.js:62 | /api/invoice/request | L14Invoices.swift:54 (InvoiceLaunchPresentation via CheinDataL14WalletLive.swift:38) | THERE | | | LIKELY | 5 |
| 21 | View application detail (title, tax no, issuer, invoice no, reject reason, orders) | player | invoice-detail/index.wxml:19-48 | /api/invoice/detail | invoice-detail L14Invoices.swift:371-453 (CheinDataL14WalletLive.swift:51) | THERE | | | CERTAIN | 4 |
| 22 | Re-apply after rejection | player | invoice-detail/index.js:32 | – | L14Invoices.swift:399 | THERE | | | CERTAIN | 5 |
| 23 | Contact support about an invoice | player | invoice-detail/index.wxml:56 (WeChat contact) | – | L14Invoices.swift:505, L14Sheets.swift:88-98 (phone/e-mail/feedback) | THERE | | | CERTAIN | 5 |
| 24 | Pick invoice title in apply (or add one when none) | player | invoice-apply/index.js:44,118,126 | /api/invoice/titles | invoice-apply L14Invoices.swift:199 | THERE | | | CERTAIN | 4 |
| 25 | Pick eligible orders grouped by issuer, select all per issuer | player | invoice-apply/index.js:52,83,97 | /api/invoice/orders/eligible | L14Invoices.swift:292 | THERE | | | CERTAIN | 4 |
| 26 | Submit invoice application (max 50 orders) | player | invoice-apply/index.js:127 | /api/invoice/apply | L14Invoices.swift:165-172 (CheinDataL14WalletLive.swift:70) | THERE | | | CERTAIN | 4 |
| 27 | Check result of an unconfirmed apply from the apply page | player | invoice-apply/index.js:165 | /api/invoice/request | L14Invoices.swift:153,187 ("unknown") | THERE | | | LIKELY | 5 |
| 28 | List invoice titles | player | invoice-titles/index.js:22 | /api/invoice/titles | invoice-titles L14Invoices.swift:554 | THERE | | | CERTAIN | 5 |
| 29 | Delete an invoice title | player | invoice-titles/index.js:45 | /api/invoice/titles/delete | L14Invoices.swift:633 (CheinDataL14WalletLive.swift:97) | THERE | | | CERTAIN | 5 |
| 30 | Check unconfirmed title save (titles list) | player | invoice-titles/index.js:28 | /api/invoice/titles/request | L14Invoices.swift:589 ("unknown") | THERE | | | LIKELY | 5 |
| 31 | Add or edit a title: company/personal, name, tax no, set default | player | invoice-title-edit/index.js:67,72,73 | /api/invoice/titles/save | invoice-title-edit L14Invoices.swift:642-820 (CheinDataL14WalletLive.swift:81) | THERE | | | CERTAIN | 5 |
| 32 | Check unconfirmed title save (edit page) | player | invoice-title-edit/index.js:105 | /api/invoice/titles/request, /titles/save-request | L14Invoices.swift:815 | THERE | | | LIKELY | 5 |
| 33 | File a complaint: pick event and type, reason, contact | player | complaint/index.js:165,297-322 | /api/coop/complaint/topics, /api/coop/complaint/report | complaint L16Growth/ComplaintPage.swift:78,119 (App/CheinDataL16GrowthLive.swift:319,349; App/WP06ComplaintWrite.swift:12) | THERE | | | CERTAIN | 5 |
| 34 | See my complaint progress and handling note, refresh | player | complaint/index.js:217-249 | /api/coop/complaint/mine | ComplaintPage.swift:80,102 (CheinDataL16GrowthLive.swift:336) | THERE | | | CERTAIN | 5 |
| 35 | List my coupons with tabs all/unused/used/expired | player | components/cy/scene-game-coupon-wallet/index.js:144,165 | /api/coupon/myrecvlist | coupon-wallet L13Orders/CouponViews.swift:5-170 (App/CheinDataL13OrdersLive.swift:217) | THERE | | | CERTAIN | 3 |
| 36 | Open map/navigation to a coupon's shop | player | scene-game-coupon-wallet/index.js:174 | – | CouponViews.swift:156-158 | THERE | | | CERTAIN | 4 |
| 37 | Show live QR redemption code (token refresh, used-status polling) | player | coupon-qr/index.js:245,442 | /api/coupon/qr-token, /api/coupon/status | coupon-detail CouponViews.swift:174-260 (CheinDataL13OrdersLive.swift:243; App/ReviewedPlayerWriteLeases.swift:1788) | THERE | | | CERTAIN | 3 |
| 38 | Merchant: list my published coupons | merchant | coupon/coupon.js:166 | /api/coupon/mypublishlist (scope MERCHANT) | published-coupons L13Orders/L13PublishedCoupons.swift:131-134 shows "unavailable" live | CLOSED | merchant center off in Release: PlayerLaunch.merchantCenterEnabled | | CERTAIN | 3 |
| 39 | Merchant: open a published coupon's detail | merchant | coupon/coupon.wxml:16,45 | – | as row 38 | CLOSED | as row 38 | | CERTAIN | 4 |
| 40 | Merchant: claim/redeem statistics | merchant | coupon/coupon.js:221 | /api/merchant/coupon-summary | as row 38 (old App/CouponPageSummary.swift fixture-only) | CLOSED | as row 38 | | CERTAIN | 4 |
| 41 | Merchant: stop issuing a coupon | merchant | coupon/coupon.js:245-266 | /api/coupon/stop | as row 38 | CLOSED | PlayerLaunch.merchantCenterEnabled and ReviewedAreaSwitch.merchantWrites | | CERTAIN | 5 |
| 42 | List my participations, filter all/not started/in progress/done | player | mycanyu/mycanyu.js:175,203 | /api/registration/my-joined | participation-list L12Passes/ParticipationListScreen.swift:62,95 (App/CheinDataL12PassesLive.swift:274) | THERE | | | CERTAIN | 2 |
| 43 | Open participation detail | player | mycanyu/mycanyu.js:209; PD index.js:353 | /api/registration/info | participation-detail ParticipationDetailScreen.swift:67 (CheinDataL12PassesLive.swift:292) | THERE | | | CERTAIN | 2 |
| 44 | View sign-up voucher | player | mycanyu/mycanyu.js:216 | – (opens signup) | ParticipationListScreen.swift:221-223 → ticket-detail | THERE | | | CERTAIN | 3 |
| 45 | Start the game from a participation | player | PD index.js:231-244 | – (opens play) | ParticipationDetailScreen.swift:416-432 → play-session | THERE | | | CERTAIN | 2 |
| 46 | Cancel participation (cancel, or cancel-refund for paid) | player | PD index.js:567-637 | /api/registration/cancel, /api/registration/cancel-refund | ParticipationDetailScreen.swift:381-395 → order-detail (App/CheinDataL13OrdersLive.swift:85-94; Core/OrderLifecycleCoordinator.swift:9-10) | THERE | | | CERTAIN | 4 |
| 47 | Contact support from participation | player | PD index.wxml:141 (WeChat contact) | – | ParticipationDetailScreen.swift:378-379 | THERE | | | CERTAIN | 5 |
| 48 | Node owner: pending/verified counts and scan to verify a player's code | merchant | PD index.wxml:74,122; index.js:272-293 | /api/verify/groupcode/redeem, /api/registration/scan_qr_code, /scan_dynamic_code, /api/coupon/verification | ParticipationDetailScreen.swift:323-325,418-423 ("host" state, never set live :73) | CLOSED | merchant center off: PlayerLaunch.merchantCenterEnabled | | LIKELY | 3 |
| 49 | Merchant: edit own merchant sign-up (去修改) | merchant | PD index.js:671-673 | – (opens topic/merchantapply mode=1) | ParticipationDetailScreen.swift:425-428 ("modify" state, never set live) | CLOSED | PlayerLaunch.merchantCenterEnabled | | LIKELY | 5 |
| 50 | Merchant: open the merchant template of this participation | merchant | PD index.js:266-268 | – (opens templatedetail scope=my) | none in live record (CheinDataL12PassesLive.swift:409-438 has no templateId) | CLOSED | PlayerLaunch.merchantCenterEnabled | | LIKELY | 5 |
| 51 | Open one participation by link (mycanyuinfo?id=) | player | mycanyuinfo/mycanyuinfo.wxml:10 | /api/registration/info | App/MPParityDeepLinkEntry.swift:478-479 → participation-detail | THERE | | | CERTAIN | 4 |
| 52 | View invite history with reward per invitee, load more | player | subpackageA/components/scene-member-invite-history/index.js:250,390; wxml:64 | /api/user/invite_list, /api/user/points/list | invite L16Growth/InvitePage.swift:67,94 (App/CheinDataL16GrowthLive.swift:169) | THERE | | | CERTAIN | 4 |
| 53 | Share my invite link (inviter=my id) to bring friends | player | myinvite/myinvite.js:22-26 (share menu) | – (path pages/index/index?inviter=) | adapter builds it (App/CheinDataL16GrowthLive.swift:159) but no CheinUI page reads `inviteLink` (only L16GrowthData.swift:278); invite page has no share button (InvitePage.swift:120-121); 我 "邀请好友" sheet shows a fixture code (L01Frame/Shell.swift playerCodeSheet, L01Fixtures.playerCode) | MISSING | Add a share button on invite (or 我 → 邀请好友) that shares `inviteLink`. Old App/SocialInviteHistoryView.swift:18-36 had it. searched: inviter=, inviteLink, 邀请好友, Invite friends | ui-1 | LIKELY | 4 |

### E2-member-A

Paths: MP = chengyinhub-xcx/ (master). SM = subpackageMember, SMC = subpackageMember/components/cy, SA = subpackageA. App: UI = CheinUI/Sources, live = App/CheinData*Live.swift. Pass buying/selling, order payment (payments off) and pass-order cancel/refund are left out per brief.

| # | function | who | mini-program file:line | server path | app page id + file:line (live adapter file:line) | status | what is missing / smallest thing to build | lead | conf | freq |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | List my orders, filter by status | player | SMC/scene-member-order-history/index.wxml:6 (tabs js:90-99), list js:205 | /api/registration/list | order-list UI/L13Orders/OrderListView.swift:21-31 (live CheinDataL13OrdersLive.swift:45) | PARTLY | App has 4 filters (全部/进行中/已完成/售后); MP has 9: no 待支付, 未开始 vs 进行中 split, 退款中/退款成功/不可退款/人工售后 split. Add finer filter chips over the same list | ui-1 | CERTAIN | 4 |
| 2 | Open an order's detail | player | SMC/scene-member-order-history/index.wxml:34 | /api/registration/info | order-detail OrderListView.swift:234 (CheinDataL13OrdersLive.swift:67) | THERE | | | CERTAIN | 3 |
| 3 | Open order address / meeting point in a map | player | order-history wxml:51; SMC/scene-member-order-detail/index.wxml:81 | none (map) | order-detail OrderDetailView.swift:319-321 | THERE | (list row has no map tap; detail has it) | | CERTAIN | 4 |
| 4 | Empty list: go discover routes | guest/player | order-history wxml:23 | none | order-list OrderListView.swift:150 (topic-list) | THERE | | | CERTAIN | 5 |
| 5 | Cancel an unpaid (pending-payment) order | player | order-history wxml:85, js:427; order-detail wxml:343, js:659 | /api/registration/cancel | adapter has it: CheinDataL13OrdersLive.swift:85; no UI caller (OrderDetailView.swift footer :921-951 has no pendingPayment case; OrderListView.swift:212 only refund) | MISSING | Add 取消订单 for pendingPayment calling data.cancelOrder (adapter + copy L13Orders/Copy.swift:73-75 exist). searched: cancelOrder(, 取消订单, cancelOrderTitle, api/registration/cancel | ui-1 | CERTAIN | 4 |
| 6 | Cancel and refund a paid order / cancel a free sign-up | player | order-history wxml:89; order-detail wxml:343, js:659 | /api/registration/cancel-refund | refund UI/L13Orders/RefundView.swift:164, OrderDetailView.swift:936, :1101 (CheinDataL13OrdersLive.swift:89) | THERE | | | CERTAIN | 4 |
| 7 | See refund progress of an order | player | order-history wxml:93; order-detail wxml:116-130 | /api/registration/info | order-detail OrderDetailView.swift:569 (CheinDataL13OrdersLive.swift:67) | THERE | | | CERTAIN | 4 |
| 8 | Copy order number | player | order-detail wxml:347, js:608 | none | order-detail OrderDetailView.swift:310; OrderListView.swift:221 | THERE | | | CERTAIN | 5 |
| 9 | Contact customer service about an order | player | order-detail wxml:346 (open-type contact) | WeChat contact | UI/L13Orders/Screen.swift:630-656 (support sheet) | THERE | | | CERTAIN | 4 |
| 10 | View play record of a finished order | player | order-detail wxml:357, js:558 | none (opens play) | order-detail OrderDetailView.swift:946,971 (play-session) | THERE | | | CERTAIN | 4 |
| 11 | Start a team for a paid event (size, invite-only) | player | order-detail wxml:142-150, js:570-596; SM/utils/team-up.js:24 | /api/team/create | team-create (CheinDataL10TeamsLive.swift:298,342) | THERE | Other entry point; order-detail team block is off live (CheinDataL13OrdersLive.swift:451 team:false) | | CERTAIN | 4 |
| 12 | Manage companion seats of a multi-ticket order | player | order-detail wxml:208, js:450 | (seats page) | journey-seats OrderDetailView.swift:373-378 (CheinDataL13OrdersLive.swift:73) | THERE | | | CERTAIN | 4 |
| 13 | Apply for / view invoice of an order | player | order-detail wxml:227,231, js:446 | /api/invoice/orders/eligible | invoice-apply OrderDetailView.swift:756-759; invoice-list (CheinDataL14WalletLive.swift:38,70) | THERE | Only when invoicesOpen; invoice status per order not shown, use invoice-list | | CERTAIN | 4 |
| 14 | Opt in to the organiser's event messages | player | order-detail wxml:165-180, js:504-540; SM/shared/utils/marketing-consent-entry.js:61,84 | /api/merchant/crm/marketing-consents | order-detail block hidden live OrderDetailView.swift:623-626; L13OrdersData.swift:152 default nil, not implemented in CheinDataL13OrdersLive.swift | MISSING | Implement setEventMessages in L13OrdersLive and show block live. searched: marketing-consents, setEventMessages, 接收活动消息 | ui-1 | CERTAIN | 5 |
| 15 | See stamps collected and clear rewards on a finished order | player | order-detail wxml:285-308, js:823-876 | /api/registration/explore-completion, /api/play/nodes | order-detail: samples only OrderDetailView.swift:401-406 | MISSING | Live read exists only in old App/ExploreCompletionView.swift, not CheinUI. Feed benefit/stamp/reward blocks from explore-completion. searched: explore-completion, ExploreCompletion, 通关奖励 | ui-1 | CERTAIN | 3 |
| 16 | Follow the host club after finishing | player | order-detail wxml:317, js:878-903 | /api/user/follow/action | order-detail follow is sample-only OrderDetailView.swift:895-900; follow exists on user-profile (CheinDataL15AccountProfileLive.swift:78) | PARTLY | No follow button on finished order live; add it using L15 setFollow with clubLeaderMemberId | ui-1 | LIKELY | 4 |
| 17 | Join the host club after finishing | player | order-detail wxml:319, js:905-933 | /api/club/join | order-detail -> club-detail OrderDetailView.swift:903-905 (needs clubID, CheinDataL13OrdersLive.swift:460) | THERE | | | CERTAIN | 4 |
| 18 | Go to the next edition of the route | player | order-detail wxml:323-324, js:935-939 | /api/registration/explore-completion (nextEdition) | order-detail sample-only OrderDetailView.swift:909-911 | MISSING | Needs explore-completion nextEdition + link to topic-detail. searched: nextEdition, 下期, 下次再来 | ui-1 | CERTAIN | 4 |
| 19 | Open an order from an outside link by id | player | SM/orderinfo/orderinfo.js:11 | /api/registration/info | order-detail id param OrderDetailView.swift:42-45 | THERE | | | LIKELY | 5 |
| 20 | Open an order from a link by trade number (order center) | player | orderinfo.js:6-10; SMC/order-center-entry/index.js:120 | /api/order-center/detail | only old link screen App/MPReviewedPageScreen.swift:688-693 (App/OrderCenterEntryView.swift), needs G2 grant | PARTLY | No CheinUI page; only via MP-path link screen when CreatorEditorProduction.orderCenter is granted | ui-1 | LIKELY | 5 |
| 21 | Points history with earned/used filter, load more | player | SM/points-history/index.wxml:13,28, js:29 | /api/points/list | points-history UI/L14Wallet/L14Funds.swift:30-46 (CheinDataL14WalletLive.swift:199) | THERE | | | CERTAIN | 3 |
| 22 | List my reports with in-progress/decided tabs | player | SM/report-mine/index.wxml:15, js:32 | /api/community-trust/reports/mine | report-list UI/L16Growth/ReportPages.swift:738,1438 (CheinDataL16GrowthLive.swift:244) | THERE | | | CERTAIN | 5 |
| 23 | Open a report | player | report-mine wxml:18 | /api/community-trust/reports/{id} | report-detail (CheinDataL16GrowthLive.swift:258) | THERE | | | CERTAIN | 5 |
| 24 | See report progress timeline and decision | player | SM/report-detail/index.wxml (timeline), js:45 | /api/community-trust/reports/{id} | report-detail ReportPages.swift:1957-1967 (CheinDataL16GrowthLive.swift:258) | THERE | | | CERTAIN | 5 |
| 25 | Appeal a report decision | player | report-detail wxml:43,64,71, js:90-127 | /api/community-trust/reports/appeal | report-detail: appealable forced false live L16LiveMap.swift:118-119; submit is simulated ReportPages.swift:1837-1851 | MISSING | Add appeal write to L16 adapter (old App/CommunityTrustPlayerViews.swift:341 has it) and map appealable. searched: reports/appeal, 提交申诉, appealable | ui-1 | CERTAIN | 5 |
| 26 | Go to all my reports from a report | player | report-detail wxml:48 | none | ReportPages.swift:1989 (report-list) | THERE | | | CERTAIN | 5 |
| 27 | See account reputation | player | SM/appeal-mine/index.wxml:13, js:41 | /api/member/reputation | appeal UI/L16Growth/AppealPage.swift:103-140 (CheinDataL16GrowthLive.swift:293) | THERE | | | CERTAIN | 5 |
| 28 | List my score appeals with tabs | player | appeal-mine wxml:27, js:58 | /api/orient/scoring/mine | appeal AppealPage.swift:77 (CheinDataL16GrowthLive.swift:277) | THERE | | | CERTAIN | 5 |
| 29 | Open one appeal in its play scoring view | player | appeal-mine wxml:29, js:78-85 | (play page layer=scoring) | appeal row only states live AppealPage.swift:205-214 | MISSING | Row has no destination live; open the session's scoring view (play / orient-score by session). searched: layer=scoring, orient-score, orient/scoring | games | CERTAIN | 5 |
| 30 | Ticket wallet: see usable tickets, focus one by id | player | SM/signup/index.wxml:91, js:654,714 | /api/registration/list | ticket-wallet (CheinDataL13OrdersLive.swift:140) | THERE | | | CERTAIN | 2 |
| 31 | Flip ticket to show live entry code, regenerate | player | signup wxml:91,109, js:492-523 | /api/verify/dyncode/issue | ticket-detail / wallet flip (CheinDataL13OrdersLive.swift:182) | THERE | | | CERTAIN | 2 |
| 32 | Start game / view record from a ticket | player | signup wxml:163, js:383 | none (opens play) | ticket-wallet play params CheinDataL13OrdersLive.swift:528-532 | THERE | | | CERTAIN | 2 |
| 33 | Open my team for the current ticket | player | signup wxml:151, js:561-611 | /api/team/my | my-teams (CheinDataL10TeamsLive.swift:27) | THERE | Other entry; wallet card has no per-ticket team link live (CheinDataL13OrdersLive.swift:510 team:nil) | | CERTAIN | 3 |
| 34 | Claim companion seats sent to my phone, show them | player | signup js:620-640 | /api/play/seat-invitations/claim-phone, /api/play/seat-invitations/mine | ticket-wallet seats (CheinDataL13OrdersLive.swift:156; Core/TicketWalletService.swift:139) | THERE | | | CERTAIN | 4 |
| 35 | Empty wallet: go explore | player | signup wxml:74 | none | ticket-wallet empty state | THERE | | | LIKELY | 5 |
| 36 | Withdrawal history with load more | player/host | SM/tixianjilu/tixianjilu.wxml:10; SMC/scene-member-withdraw-history/index.js:88 | /api/withdrawal/list | withdraw-history (CheinDataL14WalletLive.swift:268) | THERE | | | CERTAIN | 5 |
| 37 | Pass store: see points balance, open points history | player | SM/market/passes/index.wxml:11, js:105 | /api/user/info | market UI/L12Passes/MarketScreen.swift:117 (CheinDataL12PassesLive.swift:39) | THERE | | | CERTAIN | 4 |
| 38 | See my pass orders, open one | player | passes wxml:57, js:160-164 | /api/marketing/product/orders, /api/platform-pass/orders | market MarketScreen.swift:288 (CheinDataL12PassesLive.swift:50-52) | THERE | | | CERTAIN | 5 |
| 39 | See gifts I sent / received | player | passes wxml (gifts tab), js:162-163 | /api/marketing/product/gifts/bought, /gifts/received | market (CheinDataL12PassesLive.swift:51,88-89) | THERE | | | CERTAIN | 5 |
| 40 | Open the theme library | player | passes wxml:41 | none | market-library MarketScreen.swift:271 | THERE | | | CERTAIN | 4 |
| 41 | Open redeem code | player | passes wxml:46, js:59 | /api/channel/redeem/status | market-gift?mode=code MarketScreen.swift:197 (CheinDataL12PassesLive.swift:234) | THERE | | | CERTAIN | 5 |
| 42 | Claim a gift pass from a link | player | SM/market/gift/index.wxml:25, js:109 | /api/marketing/product/gifts/claim | market-gift (CheinDataL12PassesLive.swift:207) | THERE | | | CERTAIN | 5 |
| 43 | Redeem a platform code | player | gift wxml:24-25, js:83 | /api/channel/redeem | market-gift (CheinDataL12PassesLive.swift:243) | THERE | | | CERTAIN | 5 |
| 44 | After claim/redeem: go to topic or library | player | gift wxml:26, js:125-131 | none | GiftScreen.swift:207-212 | THERE | | | LIKELY | 5 |
| 45 | See my active pass (dates, days left, benefits) | player | SM/market/membership/index.wxml:24, js:120 | /api/platform-pass | market-membership MembershipScreen.swift:203-215 (CheinDataL12PassesLive.swift:150-184) | THERE | | | CERTAIN | 4 |
| 46 | See themes my pass covers, open one | player | membership wxml:67,94, js:151 | /api/platform-pass/library | market-membership -> market-library MembershipScreen.swift:211 (CheinDataL12PassesLive.swift:187) | THERE | App shows a count + library page, not the cover strip | | LIKELY | 4 |
| 47 | View a pass order's detail | player | SM/market/pass-order/index.js:48 | /api/platform-pass/orders/{no} | market-pass-order (CheinDataL12PassesLive.swift:131) | THERE | | | CERTAIN | 5 |
| 48 | Copy pass order number | player | pass-order wxml:28 | none | OrderScreen.swift:232 | THERE | | | CERTAIN | 5 |
| 49 | Contact assistant about a pass order | player | pass-order wxml:24, js:100 | (IM) | OrderScreen.swift:259-261 (im-chat / complaint) | THERE | | | LIKELY | 5 |
| 50 | Browse library by kind (all/city/free) | guest/player | SM/market/library/index.wxml:6, js:31 | /api/public-catalog/list | market-library (CheinDataL12PassesLive.swift:187) | THERE | | | CERTAIN | 4 |
| 51 | Open a theme from the library | guest/player | library wxml:13 | none | LibraryScreen.swift:121 (topic-detail) | THERE | | | CERTAIN | 4 |
| 52 | My projects: list topics / events / templates by tab | host/author | SA/pages/myproject/index.wxml:9, js:328,761 | /api/project/my, /api/template/my-list | my-projects UI/L17Topics/Projects.swift:18 (CheinDataL17TopicsLive.swift:214) | THERE | | | CERTAIN | 3 |
| 53 | Open a project (home, editor, event detail, template) | host/author | myproject wxml:33,79, js:427-459 | none | Projects.swift:905-924, :1071-1082 | THERE | | | CERTAIN | 3 |
| 54 | Open project address on map | host | myproject wxml:47 | none | Projects.swift:822 (roam-map) | THERE | | | CERTAIN | 5 |
| 55 | Create topic / event / template | host/author | myproject wxml:61,114, js:593,604,998 | none | Projects.swift:137, :276-280 | THERE | | | CERTAIN | 4 |
| 56 | Edit a topic / event | host | myproject ops, js:611,623 | none | Projects.swift:690-706 (project-edit / publish-activity) | THERE | Event edit blocked once tickets sold (same as MP) | | CERTAIN | 4 |
| 57 | Put a topic / event online or offline | host | myproject ops, js:700 | /api/topic/update_user_status, /api/activity/update_publish_status | Projects.swift:709 (CheinDataL17TopicsLive.swift:257-259) | THERE | | | CERTAIN | 4 |
| 58 | Delete a topic / event | host | myproject js:1087-1088 | /api/topic/delete, /api/activity/delete | Projects.swift:709 (CheinDataL17TopicsLive.swift:266-268) | THERE | | | CERTAIN | 5 |
| 59 | Cancel an event with refunds | host | myproject js:635,1099 | /api/activity/cancel_preview, /api/activity/cancel | Projects.swift:711 (CheinDataL17TopicsLive.swift:260-265) | THERE | China host only (hostCancelRefund) | | CERTAIN | 5 |
| 60 | Cancel a topic and refund buyers | host | myproject js:656,1125 | /api/topic/cancel_preview, /api/topic/cancel | dropped live Projects.swift:711 (kind == activity only); no case in L17LiveProjectAction (L17TopicsData.swift:358-366) | MISSING | Add cancelTopic action to L17LiveProjectAction + MyProjectHTTPMutator. searched: api/topic/cancel, 取消主题并退款, cancelTopic | ui-2 | CERTAIN | 5 |
| 61 | Save a topic as a template | host | myproject js:563-590 | /api/template/topic-template/save-as | dropped live Projects.swift:712 (default nil) | MISSING | Add save-as action (old App/MyProjectTabViews.swift:72 has it). searched: topic-template/save-as, 另存为模板 | ui-2 | CERTAIN | 5 |
| 62 | See a project's review (audit) timeline | host/author | myproject wxml:103,144, js:826 | /api/audit/timeline | Projects.swift:775-787 (current step only, no reason) | PARTLY | Only current state; no timeline entries, no reject reason. Read /api/audit/timeline | ui-2 | CERTAIN | 4 |
| 63 | Appeal a review rejection with attachments | host/author | myproject wxml:163-169, js:912-990 | /api/audit/appeal, /api/audit/appeal/receipt | none live; UI/L17Topics/U3MyProjectsTemplatesModel.swift:23-30 DEBUG-only | MISSING | searched: api/audit/appeal, 申诉, auditTimeline | ui-2 | CERTAIN | 5 |
| 64 | Submit a template to the plaza | author | myproject wxml:101, js:1014 | /api/template/{id}/market-submit | sample only Projects.swift:1008-1013; U3MyProjectsTemplatesModel.swift:19-20 DEBUG-only | MISSING | Add market-submit write. searched: market-submit, 提交广场 | ui-2 | CERTAIN | 5 |
| 65 | List / delist a template in the library | author | myproject wxml:102, js:1055 | /api/template/updateLibraryStatus | Projects.swift:1015-1022 (CheinDataL17TopicsLive.swift:270-271) | THERE | | | LIKELY | 5 |
| 66 | Delete a template | author | myproject wxml:104, js:1174 | /api/template/delete | Projects.swift:1039 (CheinDataL17TopicsLive.swift:268-269) | THERE | | | CERTAIN | 5 |
| 67 | See received requests on my topic (club / merchant applies) | host | myproject ops, js:680 | (pages/coop/list) | Projects.swift:651-654, dropped live :702-712 | CLOSED | PlayerLaunch.merchantCenterEnabled | | CERTAIN | 4 |
| 68 | Merchant scope: my projects, accepted chapters, invites | merchant | myproject js:294,374,381 | /api/merchant/access/me, /api/registration/merchant/list, /api/merchant/chapter-application/mine | filtered CheinDataL17TopicsLive.swift:224 | CLOSED | PlayerLaunch.merchantCenterEnabled | | CERTAIN | 3 |
| 69 | Play guide: three play modes lead to their entries | guest/player | SA/pages/infomation/infomation.wxml:18 | none | info-guide UI/L17Topics/Info.swift:98-100 | THERE | | | CERTAIN | 5 |
| 70 | Play guide: featured games, open one | guest/player | infomation wxml:38, js:182 | /api/template/homeData | info-guide Info.swift:186-188 (CheinDataL17TopicsLive.swift:162) | THERE | | | CERTAIN | 5 |
| 71 | Play guide: more games -> template square | guest/player | infomation wxml:35,48 | none | Info.swift:157,170 | THERE | | | CERTAIN | 5 |
| 72 | Play guide docs list, open a doc | guest/player | infomation wxml:64, js:223 | /api/common/infomation_list | info-guide -> info-detail Info.swift:214 (CheinDataL17TopicsLive.swift:145) | THERE | | | CERTAIN | 5 |
| 73 | Read a play guide doc | guest/player | SA/pages/infomationdetail/infomationdetail.js:65 | /api/common/infomation_detail | info-detail (body from list read, CheinDataL17TopicsLive.swift:149-154) | THERE | | | CERTAIN | 5 |
| 74 | Earnings: balance and overview | host/author | SA/components/scene-asset-earnings/index.js:151; earnings-overview/index.js:112,135 | /api/user/info, /api/user/balance/list, /api/wallet/stages | earnings UI/L17Topics/Earnings.swift (CheinDataL17TopicsLive.swift:56) | THERE | | | CERTAIN | 3 |
| 75 | Withdraw earnings | host/author | scene-asset-earnings wxml:16, js:203-207 | (member-withdraw) | hidden live Earnings.swift:186-190 | CLOSED | ReviewedAreaSwitch.payout | | CERTAIN | 4 |
| 76 | Earnings detail with all/creator/brand filter, load more | host/author | SA/components/scene-asset-income-detail/index.wxml:9,37, js:104 | /api/user/balance/list | income-detail Earnings.swift:475-530 (CheinDataL17TopicsLive.swift:96) | THERE | | | CERTAIN | 4 |
| 77 | Earnings analysis, income vs withdrawals | host/author | SA/pages/assetcenter/analysis/index.wxml:9, js:71 | /api/user/balance/list | earnings-analysis Earnings.swift:934 (CheinDataL17TopicsLive.swift:120) | THERE | | | CERTAIN | 5 |
| 78 | My club settlement | club owner | scene-asset-earnings wxml:33, js:181 | (pages/club/settlement) | hidden live Earnings.swift:194-199 | CLOSED | payouts off (ReviewedAreaSwitch.payout; hard gate L17Live.isLive) | | CERTAIN | 5 |
| 79 | Personal payout receiver | host | scene-asset-earnings wxml:34, js:180 | (pages/club/payout-receiver) | hidden live Earnings.swift:194-199 | CLOSED | payouts off (ReviewedAreaSwitch.payout; hard gate L17Live.isLive) | | CERTAIN | 5 |
| 80 | Withdrawal history from earnings | host/author | scene-asset-earnings wxml:35 | /api/withdrawal/list | Earnings.swift:146 (withdraw-history) | THERE | | | CERTAIN | 5 |
| 81 | Invite history from earnings | player | scene-asset-earnings wxml:36; SA/components/scene-member-invite-history/index.js:250 | /api/user/invite_list | Earnings.swift:147 (invite; CheinDataL16GrowthLive.swift:169) | THERE | | | CERTAIN | 5 |
| 82 | Empty earnings: go publish | host/author | scene-asset-earnings wxml:22 | none | Earnings.swift:134 | THERE | | | CERTAIN | 5 |
| 83 | Organizer share (主办分润) earnings filter | club owner | scene-asset-income-detail wxml:11 (scene-merchant-profit) | /api/club-direct-merchant/club | dropped live Earnings.swift:560-570 | CLOSED | route mark .payout (ChinaReviewedRouteCapability) | | CERTAIN | 5 |
| 84 | Revenue allocation (分佣) tab | author | SA/pages/assetcenter/income-detail/income-detail.wxml:14; SA/components/revenue-allocations/index.js:19 | /api/marketing/revenue/author/mine | dropped live Earnings.swift:565-566 ("no live read") | MISSING | Add a read for /api/marketing/revenue/author/mine and show the 分佣 segment. searched: revenue/author/mine, 分佣, revenueAllocation | ui-1 | CERTAIN | 5 |
| 85 | Video bounty: submit a video link | author/player | SA/pages/video-bounty/index.wxml:19, js:75 | /api/video-bounty/submission | video-bounty (CheinDataL16GrowthLive.swift:450) | THERE | | | CERTAIN | 5 |
| 86 | Video bounty: see my submissions and accruals | author/player | video-bounty wxml:22, js:60 | /api/video-bounty/submission/mine, /accrual/mine | video-bounty (CheinDataL16GrowthLive.swift:407) | THERE | | | CERTAIN | 5 |
| 87 | Video bounty: appeal a review | author/player | video-bounty wxml:36, js:102 | /api/video-bounty/submission/{id}/appeal | video-bounty (CheinDataL16GrowthLive.swift:462) | THERE | | | CERTAIN | 5 |
| 88 | Video bounty: cancel a submission | author/player | video-bounty wxml:37, js:118 | /api/video-bounty/submission/{id}/cancel | video-bounty (CheinDataL16GrowthLive.swift:471) | THERE | | | CERTAIN | 5 |

### F-im-account-coop

Short names: MP = chengyinhub-xcx/ (master). L06L = App/CheinDataL06MessagesLive.swift, L15P = App/CheinDataL15AccountProfileLive.swift, L15S = App/CheinDataL15SettingsLive.swift, L02S = App/CheinDataL02DiscoverSocialLive.swift. CheinUI files are under CheinUI/Sources/. PL = `PlayerLaunch.merchantCenterEnabled` (Core/PlayerLaunch.swift:10-14, false in Release; every `pages/coop/` page is hidden by it at Core/PlayerLaunch.swift:41 and App/MPReviewedPageScreen.swift:62).

| # | function | who | mini-program file:line | server path | app page id + file:line (live adapter file:line) | status | what is missing / smallest thing to build | lead | conf | freq |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | See my conversation list | player | subpackageB/pages/im/list/index.js:139 | /api/im/conversations | im-list L06Messages/IMListView.swift:96-106; Catalog.swift:171 (L06L:37) | THERE | | | CERTAIN | 1 |
| 2 | Open a conversation | player | subpackageB/pages/im/list/index.wxml:137 | /api/im/messages | im-list IMListView.swift:486 → im-chat Catalog.swift:237 | THERE | | | CERTAIN | 1 |
| 3 | Mark a conversation read (swipe) | player | subpackageB/pages/im/list/index.wxml:120; index.js:476 | /api/im/read | live list has no swipe (IMListView.swift:443-445); opening the chat marks it read (L06L:600) | THERE | other entry: read happens on open; no mark-read without opening | | CERTAIN | 3 |
| 4 | Mute / unmute a conversation (swipe) | player | subpackageB/pages/im/list/index.wxml:123 | /api/im/mute | im-chat ⋯ menu L06Messages/ChatLive.swift:122-127,138 (L06L:617) | THERE | other entry: inside the chat | | CERTAIN | 4 |
| 5 | Delete (hide) a conversation (swipe) | player | subpackageB/pages/im/list/index.wxml:126 | /api/im/delete | im-chat ⋯ 隐藏会话 ChatLive.swift:149 (L06L:668); direct and system chats only (L06L:524) | THERE | other entry: inside the chat | | LIKELY | 4 |
| 6 | Open the message-requests box | player | subpackageB/pages/im/list/index.js:345 | /api/im/conversations | im-list box=requests IMListView.swift:217,242 (L06L:37) | THERE | | | CERTAIN | 3 |
| 7 | See received / sent cooperation invites in the inbox and open one | merchant, club owner | subpackageB/pages/im/list/index.wxml:36-94; index.js:255 | /api/coop/list | im-list merchant strip is sample text only (IMListView.swift:276-330) | CLOSED | PL | | CERTAIN | 3 |
| 8 | Open pending prediction answers (merchant entry) | merchant | subpackageB/pages/im/list/index.js:351,368 | /api/merchant/access/me | IMListView.swift:303 shows a toast only | CLOSED | PL (pages/merchant/) | | CERTAIN | 4 |
| 9 | Read history, load older messages | player | subpackageB/pages/im/chat/index.wxml:35; index.js:530,606 | /api/im/messages | im-chat (L06L:440,486) | THERE | | | CERTAIN | 1 |
| 10 | Send a text | player | subpackageB/pages/im/chat/index.wxml:211-212; index.js:821 | /api/im/send | im-chat (L06L:531) | THERE | | | CERTAIN | 1 |
| 11 | Resend a failed message | player | subpackageB/pages/im/chat/index.wxml:156,174 | /api/im/send, /api/im/send-receipt | im-chat (L06L:552,913) | THERE | | | CERTAIN | 3 |
| 12 | Send a picture | player | subpackageB/pages/im/chat/index.js:1126 | /api/im/send (msg_type 2) | im-chat ＋ 图片 ChatLive.swift:158 (L06L:829,867) | THERE | | | CERTAIN | 2 |
| 13 | Send a location card (pick a place) | player | subpackageB/pages/im/chat/index.js:1020-1046 | /api/im/send (msg_type 3, cardType location) | im-chat ＋ menu has no place (ChatLive.swift:155-167; L06L:817-827 "No places at all") | MISSING | place picker + location card send (needs WGS84→GCJ-02). searched: 位置, location, place, chooseLocation in L06Messages and L06L | ui-3 | CERTAIN | 3 |
| 14 | Send a route card (search and pick a theme) | player | subpackageB/pages/im/chat/index.js:1053-1124 | /api/topic/list, /api/im/send | im-chat ＋ 路线 ChatLive.swift:161 (L06L:850,867) | THERE | | | CERTAIN | 3 |
| 15 | Open a location card in maps | player | subpackageB/pages/im/chat/index.wxml:74; index.js:1353 | (none) | im-chat ChatLive.swift:198-217 (Apple Maps search, copy address) | THERE | | | CERTAIN | 3 |
| 16 | Open a route / sign-up card | player | subpackageB/pages/im/chat/index.wxml:88; index.js:1359 | (none) | im-chat ChatLive.swift:218-219 → topic-detail | THERE | sign-up card of a removed theme does not fall back to the ticket wallet | | CERTAIN | 3 |
| 17 | Report the latest message from the other person | player | subpackageB/pages/im/chat/index.js:1180-1208 | /api/im/report | im-chat ⋯ 举报对方 / long-press 举报 ChatLive.swift:140,190 (L06L:634) | THERE | | | CERTAIN | 4 |
| 18 | Report the other person (member report sheet) | player | subpackageB/pages/im/chat/index.wxml:262; index.js:1239 | /api/community-trust/reports/submit | im-chat ⋯ 查看对方主页 ChatLive.swift:135 → user-profile 举报 L15Account/UserProfileScreen.swift:823 | THERE | other entry: via their profile | | LIKELY | 4 |
| 19 | Block / unblock | player | subpackageB/pages/im/chat/index.js:1210,1265,1321 | /api/im/block, /api/im/unblock | im-chat ChatLive.swift:143-147 (L06L:644) | THERE | | | CERTAIN | 4 |
| 20 | Hide the conversation | player | subpackageB/pages/im/chat/index.js:1161,1303 | /api/im/delete | im-chat ChatLive.swift:149 (L06L:668) | THERE | | | CERTAIN | 4 |
| 21 | Accept or decline a stranger message request | player | subpackageB/pages/im/chat/index.wxml:203-204; index.js:380-410 | /api/im/dm/request/accept, /api/im/dm/request/decline (/api/im/dm/permission) | im-requests is sample only (L06Messages/U3ImRequests.swift:12, liveWired Catalog.swift:164-180 excludes it); nothing in L06L | MISSING | accept / decline buttons on a request chat + the two writes. searched: dm/request, dm/permission, 消息请求, Message requests, 接受 in App Core CheinUI | ui-3 | CERTAIN | 3 |
| 22 | System chat: open my report progress | player | subpackageB/pages/im/chat/index.wxml:25; index.js:212-241 | /api/v1/community/notifications | im-chat system head ChatView.swift:442-443,530 → report-list | THERE | | | LIKELY | 4 |
| 23 | System chat: tap a notice card / its buttons to open the linked item (查看详情, 查看当前原单), with click stat | player | subpackageB/pages/im/chat/index.wxml:124-142; index.js:1388-1462 | /api/official/broadcast/{id}/click | im-chat: generic card becomes `.other` with no target (L06L:1151; ChatLive.swift:218-222 taps only route/place) | MISSING | read the card's action URL / buttons, open the native page, post the click. searched: broadcast/…/click (only Core/OfficialActionService.swift:85), 查看详情, 原单, genericButtons | ui-3 | CERTAIN | 3 |
| 24 | System chat: review-result sheet with audit timeline (生成时记录) | player, theme author | subpackageB/pages/im/chat/index.wxml:135,222-236; index.js:1426-1450 | /api/audit/{taskId}/detail | ChatView.swift:468 sample only; no live read in L06L | MISSING | sheet fed by the audit detail read. searched: /api/audit/ (Core/PlayerContentMPContract.swift:111 only), 生成时记录, audit in L06L | ui-3 | CERTAIN | 4 |
| 25 | List my participants | player | pages/address/address.js:112 | /api/user/address/list | address-list L15Account/AddressScreens.swift:65-71 (L15P:439) | THERE | | | CERTAIN | 3 |
| 26 | Pick a participant for a sign-up | player | pages/address/address.wxml:17 | (none) | address-list mode=participant AddressScreens.swift:162,238 | THERE | | | CERTAIN | 3 |
| 27 | Delete a participant | player | pages/address/address.wxml:27; address.js:196 | /api/user/address/delete | AddressScreens.swift:250,701 (L15P:486) | THERE | | | CERTAIN | 4 |
| 28 | Add / edit a participant (name, phone) and save | player | pages/addressinfo/addressinfo.wxml:49; addressinfo.js:98,195 | /api/user/address/info, /api/user/address/action | address-edit AddressScreens.swift:613,640 (L15P:452,465) | THERE | | | CERTAIN | 3 |
| 29 | Sign out | player | pages/shezhi/shezhi.wxml:43 | (local) | settings L15Account/SettingsScreen.swift:170,389 (L15S:164) | THERE | | | CERTAIN | 4 |
| 30 | Become a club leader | player | pages/shezhi/shezhi.wxml:18; shezhi.js:158 | /api/club/my | settings SettingsScreen.swift:295,349 (L15S:141; China only L15S:70) | THERE | | | CERTAIN | 5 |
| 31 | Become a merchant (apply) | player | pages/shezhi/shezhi.wxml:19; shezhi.js:186 | (pages/merchant/apply) | settings SettingsScreen.swift:306 opens merchant-intro that points to the mini-program (L15S:77-81) | CLOSED | PL | | CERTAIN | 5 |
| 32 | Merchant: open brand center from settings | merchant | pages/shezhi/shezhi.js:194-198 | (pages/merchant/decor) | SettingsScreen.swift:285-287 (merchant-home behind PL, QuestifyApp.swift:554-560) | CLOSED | PL | | CERTAIN | 4 |
| 33 | Post actions and appeals (see enforcements, appeal) | player | pages/shezhi/shezhi.wxml:27,53-55 (post-governance component) | /api/v1/community/me/enforcements, /api/v1/community/appeals | settings GovernanceSheet SettingsScreen.swift:92,943,1096 (L15S:644,659) | THERE | | | CERTAIN | 5 |
| 34 | Settings entries: how to play, favorites, invites, privacy, marketing, feedback, appeals, invoice, service agreement, deregister, about | player | pages/shezhi/shezhi.wxml:20-35 | (navigation) | settings SettingsScreen.swift:65-163 | THERE | AI chat records left out (AI) | | CERTAIN | 3 |
| 35 | Read service agreement / privacy guide from About | player | pages/shezhi/about/index.wxml:18-19 | (legal docs) | about L15Account/AboutScreen.swift:91-92 (L15S:199) | THERE | | | CERTAIN | 5 |
| 36 | Contact us (WeChat customer service) | player | pages/shezhi/about/index.wxml:20 | (WeChat contact) | about AboutScreen.swift:305-317 (feedback, call, copy number; L15S:175) | THERE | replacement for the WeChat chat | | CERTAIN | 5 |
| 37 | Copy asset-credit source link | player | pages/shezhi/about/index.wxml:30,36 | (none) | about AboutScreen.swift:246 | THERE | | | CERTAIN | 5 |
| 38 | See marketing consent per merchant | player | pages/shezhi/marketing/index.wxml:11; components/marketing-consent/index.js:33 | /api/merchant/crm/marketing-consents | marketing L15Account/MarketingScreen.swift:190 (L15S:231) | THERE | | | CERTAIN | 5 |
| 39 | Turn in-app / coupon marketing on or off per merchant | player | pages/shezhi/components/marketing-consent/index.wxml:18-26; index.js:61 | /api/merchant/crm/marketing-consents | MarketingScreen.swift:222 (L15S:250) | THERE | | | CERTAIN | 5 |
| 40 | Change avatar (pick, crop, upload, review) | player | pages/gerenziliao/gerenziliao.wxml:26-31 | /api/user/update, /api/user/profile/review | profile-edit ProfileEditScreen.swift:626; crop CropScreen.swift:474 (L15P:236,290) | THERE | | | CERTAIN | 4 |
| 41 | Change profile background (16:9) | player | pages/gerenziliao/gerenziliao.wxml:35; gerenziliao.js:791-816 | (device-local + identity sync) | profile-edit hides the button live (ProfileEditScreen.swift:403-405,516) | MISSING | 更换背景 picker + 16:9 crop, kept on device. searched: 更换背景, Change background, heroBg, LocalCover in CheinUI and L15P | ui-1 | CERTAIN | 5 |
| 42 | Edit nickname | player | pages/gerenziliao/gerenziliao.wxml:40,178; gerenziliao.js:735 | /api/user/update | profile-edit ProfileEditScreen.swift:592-594 (L15P:196) | THERE | | | CERTAIN | 4 |
| 43 | Check nickname availability while typing (+ retry) | player | pages/gerenziliao/gerenziliao.wxml:159; gerenziliao.js:262 | /api/user/nickname/check | ProfileEditScreen.swift:792-794 local rules only; server says "taken" on save | PARTLY | live check while typing; Core/ProfileNicknameAvailabilityService.swift:145 exists, not wired to L15P | ui-1 | CERTAIN | 4 |
| 44 | Nickname suggestions (换一批, tap to use) | player | pages/gerenziliao/gerenziliao.wxml:165,170; gerenziliao.js:324 | /api/user/nickname/suggest | ProfileEditScreen.swift:801-803 uses AccountSample.suggestions | MISSING | wire suggest read (Core/ProfileNicknameAvailabilityService.swift:157) into L15P + chips. searched: nickname/suggest, 换一批, suggestions in L15P | ui-1 | CERTAIN | 5 |
| 45 | Edit intro | player | pages/gerenziliao/gerenziliao.wxml:44-48,108 | /api/user/update | profile-edit (L15P:196) | THERE | | | CERTAIN | 4 |
| 46 | Bind / change phone number | player | pages/gerenziliao/gerenziliao.wxml:53; gerenziliao.js:937 | /api/getwxbindphone | ProfileEditScreen.swift:265,540 (L15P:38-46) | THERE | when phone linking is offered | | LIKELY | 5 |
| 47 | Add showcase photos (up to 9) | player | pages/gerenziliao/gerenziliao.wxml:59,120 | /api/user/update | ProfileEditScreen.swift:596-604 (L15P:236,390) | THERE | | | CERTAIN | 4 |
| 48 | Remove a showcase photo | player | pages/gerenziliao/gerenziliao.wxml:118 | /api/user/update | live sheet offers upload only (ProfileEditScreen.swift:602-604); delete exists on sample sheet only (:960-971) | MISSING | delete action on a saved showcase photo + save. searched: 删除这张作品图, removeWork, deleteWork in L15Account and L15P | ui-1 | CERTAIN | 4 |
| 49 | Upload / replace contact QR | player | pages/gerenziliao/gerenziliao.wxml:65,139 | /api/user/update | ProfileEditScreen.swift:612-620 (L15P:236) | THERE | | | CERTAIN | 5 |
| 50 | Remove contact QR | player | pages/gerenziliao/gerenziliao.wxml:137 | /api/user/update | live sheet: upload/replace only (ProfileEditScreen.swift:615-618) | MISSING | 清除 action + save. searched: 删除, 清除, contactQR remove in L15Account and L15P | ui-1 | CERTAIN | 5 |
| 51 | Edit route preferences | player | pages/gerenziliao/gerenziliao.wxml:71 | /api/user/update | ProfileEditScreen.swift:274,624 (L15P:190,196) | THERE | | | CERTAIN | 5 |
| 52 | Save profile | player | pages/gerenziliao/gerenziliao.wxml:94 | /api/user/update | ProfileEditScreen.swift:211 (L15P:196) | THERE | | | CERTAIN | 4 |
| 53 | See another player's profile (about, achievements) | player | pages/userinfo/userinfo.wxml:5 (cy-profile viewer=other) | /api/user/info | user-profile UserProfileScreen.swift:195-212 (L15P:579) | THERE | | | CERTAIN | 3 |
| 54 | See their posts | player | subpackageMember/components/cy/profile/index.wxml:293 | (community posts) | UserProfileScreen.swift:215 (L15P:593) | THERE | | | CERTAIN | 3 |
| 55 | Follow / unfollow | player | subpackageMember/components/cy/profile/index.wxml:98; index.js:1908 | /api/user/follow/action | UserProfileScreen.swift:550 (L15P:78) | THERE | | | CERTAIN | 3 |
| 56 | Share their profile | player | subpackageMember/components/cy/profile/index.wxml:603 | (none) | UserProfileScreen.swift:270 (L15P:654) | THERE | | | CERTAIN | 5 |
| 57 | Report the player | player | subpackageMember/components/cy/profile/index.wxml:607 | /api/community-trust/reports/submit | UserProfileScreen.swift:823-830 → report page | THERE | | | LIKELY | 5 |
| 58 | View a showcase photo full screen | player | subpackageMember/components/cy/profile/index.wxml:535 | (none) | UserProfileScreen.swift:763,1099 | THERE | | | CERTAIN | 4 |
| 59 | Merchant: start a cooperation with this player (发起合作) | merchant | subpackageMember/components/cy/profile/index.wxml:593-594,719 | /api/coop/invite | pages/coop/invite behind PL | CLOSED | PL | | CERTAIN | 4 |
| 60 | Saved posts: list and open | player | pages/mylike/mylike.js:240,728 | /api/creativesquare/list | my-likes L02Discover/SavedNotify.swift:668,778 (L02S:122,151) | THERE | | | CERTAIN | 3 |
| 61 | Unsave a post | player | pages/mylike/mylike.js:674,698 | /api/creativesquare/bookmark | SavedNotify.swift:386,622 (L02S:184) | THERE | | | CERTAIN | 4 |
| 62 | Saved themes: list and open | player | pages/mylike/mylike.wxml:79; mylike.js:329 | /api/topic/like_list | SavedNotify.swift:668 (L02S:151) | THERE | | | CERTAIN | 3 |
| 63 | Unsave a theme | player | pages/mylike/mylike.wxml:94; mylike.js:625 | /api/topic/like | SavedNotify.swift:460 (L02S:184-200) | THERE | | | CERTAIN | 4 |
| 64 | Saved spots (据点): list and open | player | pages/mylike/mylike.wxml:44; mylike.js:413,511 | /api/city/nodes/favorites | my-likes drops the 据点 tab live (SavedNotify.swift:45-47) | MISSING | third tab fed by the spots read (Core/PlayerGapRoutes.swift:248 has it, not wired to L02S). searched: nodes/favorites, 据点, Spots in L02Discover and L02S | ui-1 | CERTAIN | 4 |
| 65 | Unsave a spot | player | pages/mylike/mylike.wxml:57; mylike.js:475 | /api/city/nodes/{id}/favorite | none in my-likes | MISSING | toggle write from the spots tab. searched: nodes/{}/favorite in L02S and L02Discover | ui-1 | CERTAIN | 5 |
| 66 | Crop an image (reset, confirm, use original) | player | pages/crop/index.wxml:73-82 | (upload by caller) | crop L15Account/CropScreen.swift:357-390,474 (L15P:290) | THERE | live crop only for the avatar (CropScreen.swift:33) | | CERTAIN | 4 |
| 67 | Agree to privacy terms (with service agreement tick) | guest | pages/privacy/index.wxml:10,26 | (WeChat privacy authorization) | privacy L15Account/PrivacyScreen.swift:153 (L15S:290) | THERE | | | CERTAIN | 5 |
| 68 | Decline privacy terms | guest | pages/privacy/index.wxml:21 | (local) | PrivacyScreen.swift:396 (L15S:299) | THERE | | | CERTAIN | 5 |
| 69 | Read service agreement / privacy guide | guest | pages/privacy/index.wxml:10,13 | (legal docs) | privacy / legal LegalScreen.swift:113 (L15S:199) | THERE | | | CERTAIN | 5 |
| 70 | Home-city auto-location on / off | player | pages/privacy/index.wxml:31-32 | (compliance consent) | PrivacyScreen.swift:952 (L15S:332) | THERE | | | CERTAIN | 5 |
| 71 | Turn off nearby-people location sharing | player | pages/privacy/index.wxml:40 | (roam presence) | PrivacyScreen.swift:971 (L15S:346) | THERE | | | CERTAIN | 5 |
| 72 | Withdraw roam location consent | player | pages/privacy/index.wxml:48 | (compliance consent) | PrivacyScreen.swift:417 (L15S:351) | THERE | | | CERTAIN | 5 |
| 73 | My pending media: list, load older, check status | player, theme author | pages/privacy/index.wxml:59,67,72; index.js:175,215,251 | /api/media/asset/list, /api/media/asset/{id} | PrivacyScreen.swift:844,874,897 (L15S:357) | THERE | | | CERTAIN | 5 |
| 74 | Preview my own media (image, audio, 3D) | player, theme author | pages/privacy/index.wxml:66,77; index.js:264 | /api/media/asset/{id}/preview | live rows hide 本人预览 (PrivacyScreen.swift:535-536,741) | MISSING | preview for live rows. searched: media/asset/…/preview (Core/OwnMediaAudioPreview.swift:45 only), 本人预览, OwnMediaPreview in CheinData*.swift | ui-1 | CERTAIN | 5 |
| 75 | Resubmit rejected media | player, theme author | pages/privacy/index.wxml:69; index.js:240 | /api/media/asset/{id}/retry | live rows hide 重新提审 (PrivacyScreen.swift:556-557) | MISSING | resubmit for live rows (Core/OwnMediaStatus.swift:88 exists). searched: media/asset/{}/retry, 重新提审 in L15S | ui-1 | CERTAIN | 4 |
| 76 | Copy approved media link | player, theme author | pages/privacy/index.wxml:70; index.js:292 | /api/media/asset/{id} | live rows hide 复制已审链接 (PrivacyScreen.swift:563-566) | MISSING | copy action for approved live rows. searched: 复制已审链接, approvedURL in L15S | ui-1 | LIKELY | 5 |
| 77 | Read service agreement / deregistration notice | player | pages/agreement/index.wxml:13-24 | (legal docs) | legal LegalScreen.swift:113 (L15S:199) | THERE | | | CERTAIN | 5 |
| 78 | Deregistration: status, blockers, recheck | player | pages/deregister/components/scene-settings-deregister/index.wxml:28; deregister-flow.js:191,225 | /api/user/deregister/status, /api/user/deregister/precheck | deregister DeregisterScreen.swift:473,717 (L15S:395) | THERE | | | CERTAIN | 5 |
| 79 | Deregistration: send SMS code | player | scene-settings-deregister/index.wxml:15-17; deregister-flow.js:294 | /api/sms/send | DeregisterScreen.swift:165 (L15S:467) | THERE | | | CERTAIN | 5 |
| 80 | Apply for deregistration | player | scene-settings-deregister/index.wxml:21; deregister-flow.js:362 | /api/user/deregister/apply | DeregisterScreen.swift:201 (L15S:491; Apple re-auth instead of WeChat) | THERE | | | CERTAIN | 5 |
| 81 | Cancel a pending deregistration | player | scene-settings-deregister/index.wxml:8; deregister-flow.js:433 | /api/user/deregister/cancel | DeregisterScreen.swift:724 (L15S:586) | THERE | | | CERTAIN | 5 |
| 82 | Read the deregistration notice | player | scene-settings-deregister (goCancellationNotice) | (legal docs) | DeregisterScreen.swift:96 | THERE | | | CERTAIN | 5 |
| 83 | Coop inbox: received / sent invites, topic filter, chapter takeover records | merchant, club owner, theme author | pages/coop/list/index.wxml:19,32-33,55 | /api/coop/list, /api/merchant/chapter-application/mine, /owner-mine | App/MPReviewedPageScreen.swift:810 (CooperationBrowserView) behind PL | CLOSED | PL | | CERTAIN | 3 |
| 84 | Accept / reject a received invite | merchant, club owner | pages/coop/list/index.wxml:85-86 | /api/coop/handle | behind PL | CLOSED | PL | | CERTAIN | 3 |
| 85 | Copy partner phone | merchant, club owner | pages/coop/list/index.wxml:75,212 | (none) | behind PL | CLOSED | PL | | CERTAIN | 4 |
| 86 | Club lead applications on my theme: decline or answer with a formal invite | theme author, merchant | pages/coop/list/index.wxml:118-119 | /api/coop/pool/received, /api/coop/pool/decline | behind PL | CLOSED | PL | | CERTAIN | 4 |
| 87 | Merchant registrations for my chapter: confirm slot, send terms invite | theme author | pages/coop/list/index.wxml:146,150 | /api/coop/candidates/received, /api/coop/candidates/confirm | behind PL | CLOSED | PL | | CERTAIN | 4 |
| 88 | Platform invites to a merchant: accept / reject | merchant | pages/coop/list/index.wxml:169-170 | /api/official/merchant-invites | behind PL | CLOSED | PL | | CERTAIN | 4 |
| 89 | Cancel a sent invite | merchant, club owner | pages/coop/list/index.wxml:221 | /api/coop/handle | behind PL | CLOSED | PL | | CERTAIN | 4 |
| 90 | Withdraw my lead application | club owner | pages/coop/list/index.wxml:253 | /api/coop/pool/withdraw, /api/coop/pool/mine | behind PL | CLOSED | PL | | CERTAIN | 4 |
| 91 | Invite detail with partner credit (open theme / project) | merchant, club owner | pages/coop/invite-detail/index.wxml:54,123 | /api/coop/list, /api/coop/credit, /api/coop/invite/read | App/MPReviewedPageScreen.swift:826 behind PL | CLOSED | PL | | CERTAIN | 3 |
| 92 | Accept / reject / withdraw from detail | merchant, club owner | pages/coop/invite-detail/index.wxml:169-175 | /api/coop/handle | behind PL | CLOSED | PL | | CERTAIN | 3 |
| 93 | Contact the partner (opens chat) | merchant, club owner | pages/coop/invite-detail/index.wxml:129 | /api/coop/contact | behind PL | CLOSED | PL | | CERTAIN | 4 |
| 94 | Attach perks to an accepted cooperation | merchant | pages/coop/invite-detail/index.wxml:136,195,204 | /api/coop/perk-template/list, /api/coop/perks/list, /api/coop/perks/attach | behind PL | CLOSED | PL | | CERTAIN | 4 |
| 95 | Review the cooperation | merchant, club owner | pages/coop/invite-detail/index.wxml:113,145 | /api/coop/review/save, /api/coop/review/summary | behind PL | CLOSED | PL | | CERTAIN | 5 |
| 96 | Cancel an accepted cooperation | merchant, club owner | pages/coop/invite-detail/index.wxml:153 | /api/coop/handle | behind PL | CLOSED | PL | | CERTAIN | 5 |
| 97 | Create a cooperation invite (theme, split mode, fee, targets, message) | merchant, club owner | pages/coop/invite/index.wxml:56-158 | /api/topic/list, /api/club/merchants, /api/merchant/clubs, /api/coop/supply-stations, /api/coop/invite | App/MPReviewedPageScreen.swift:836 behind PL | CLOSED | PL | | CERTAIN | 4 |
| 98 | Look up an earlier invite send (by request id / list) | merchant, club owner | pages/coop/invite/index.wxml:17-26 | /api/coop/invite/request, /api/coop/invite/requests | behind PL | CLOSED | PL | | CERTAIN | 5 |
| 99 | Nearby merchants for my theme: view, call | theme author | pages/coop/nearby/index.wxml:30,37 | /api/merchant/nearby | App/MPReviewedPageScreen.swift:903 behind PL | CLOSED | PL | | CERTAIN | 4 |
| 100 | Invite a nearby merchant to a chapter (with replacement) | theme author | pages/coop/nearby/index.js:497-502 | /api/merchant/chapter-application/invitable, /api/merchant/chapter-application/invite | behind PL | CLOSED | PL | | CERTAIN | 4 |
| 101 | Profit-share detail (分润明细) | merchant, club owner | pages/coop/finance/index.wxml:10 | /api/coop/finance | App/MPReviewedPageScreen.swift:805 behind PL | CLOSED | PL | | CERTAIN | 4 |
| 102 | Settlement detail (finance / ledger / club) | merchant, club owner | pages/coop/settlement-detail/index.wxml:22; index.js:126-141 | /api/coop/finance, /api/coop/mybiz, /api/club/settlement/summary | App/MPReviewedPageScreen.swift:741 behind PL; club settlement also needs payout (App/CheinDataL09ClubOfficeLive.swift:31-35) | CLOSED | PL; club source also ReleaseMoneyWriteSwitch.payoutEnabled | | CERTAIN | 4 |

