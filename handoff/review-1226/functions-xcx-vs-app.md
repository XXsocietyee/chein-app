# Mini-program vs app 1.0: what a person can do only in the mini-program

Review 1226, reading job. Mini-program: chengyin origin/master (folder chengyinhub-xcx) plus origin/feature/promo-code-fx for pages master lacks, marked (promo). App: chein-app origin/ui/batch-1222-b32 head 915faa21f. Code under DEBUG, fixtures and sample data do not count. Out of scope by decision: pass sale, AI, dice, collectible making, payments off for review, sounds, WeChat-only mechanics with an app replacement, the Monopoly / Mist / Orienteering HTML games.

Status: THERE, PARTLY (what is missing), MISSING (searched terms given), CLOSED (switch named). Ordered by how often a normal user needs it (freq 1 = daily .. 5 = rare), MISSING before PARTLY at equal frequency.

Sections done: E1-member, G-merchant. Not yet done: A-main, B-play, C-activity-publish-topic, D-club, E2-member-A, F-im-account-coop.

## 1. PARTLY and MISSING

| freq | function | who | mini-program file:line | server path | app page where it belongs / what exists | status | smallest thing to build | lead | conf | group |
|---|---|---|---|---|---|---|---|---|---|---|
| 3 | View my role card for a theme (attributes, RPG stats), refresh; reached from participation detail/list "我的角色卡" (PD wxml:67) | player | character/index.js:47-69 | GET /api/play/character | character → live opens participation-list (L16Growth/L16Chrome.swift:105-111); CharacterPage.swift:100-101 "live app never shows this page"; list/detail rows preview-only (L12Passes/ParticipationListScreen.swift:233-235, ParticipationDetailScreen.swift:292-300) | MISSING | No live read in any CheinData adapter. Old App/CharacterCardReadbackView.swift + Core/CharacterCardReadback.swift:344 exist (used by old App/ActivityDetailView.swift:772); smallest: add `character(topicID)` to L16GrowthData backed by CharacterCardReadback and show the row in live participation detail. searched: api/play/character, 角色卡, character, CharacterCard in App/Core/CheinUI | ui-1 | CERTAIN | E1-member |
| 4 | Share my invite link (inviter=my id) to bring friends | player | myinvite/myinvite.js:22-26 (share menu) | – (path pages/index/index?inviter=) | adapter builds it (App/CheinDataL16GrowthLive.swift:159) but no CheinUI page reads `inviteLink` (only L16GrowthData.swift:278); invite page has no share button (InvitePage.swift:120-121); 我 "邀请好友" sheet shows a fixture code (L01Frame/Shell.swift playerCodeSheet, L01Fixtures.playerCode) | MISSING | Add a share button on invite (or 我 → 邀请好友) that shares `inviteLink`. Old App/SocialInviteHistoryView.swift:18-36 had it. searched: inviter=, inviteLink, 邀请好友, Invite friends | ui-1 | LIKELY | E1-member |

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
- E2-member-A: not reviewed in this run.
- F-im-account-coop: not reviewed in this run.
### E1-member

- Left out as buying: free-explore catalog/purchase receipt (free-explore/index.js:145-157, /api/free-explore/bundle/catalog, /order/receipt).
- Rows 20, 27, 30, 32 (result lookups) judged from the shared InvoiceLaunchPresentation "unknown" states; did not trace each to /api/invoice/request or /titles/request inside Core.
- Rows 48-50: did not confirm in MP code that these show only for merchant/node-owner registrations; inferred from showOrderStats (info.status==1) and target pages.
- Row 53: did not check whether 我 → 关于 (L01Me.swift:384) is shown for live accounts; its sheet uses fixture text either way.
- Orient-score rows: City Orienteering HTML itself is behind CheinCityGames.previewBuild (CheinUI/Sources/CheinRoute/CheinCityGames.swift:16); rounds may still come from mini-program play. Did not check the old App OrientScoreView is reachable through any CheinUI bridge besides App/MPReviewedPageScreen.swift:1061 (mini-program deep links).
- Did not run the app; reachability judged from code only.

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

