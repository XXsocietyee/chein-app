# Mini-program vs app 1.0: what a person can do only in the mini-program

Review 1226, reading job. Mini-program: chengyin origin/master (folder chengyinhub-xcx) plus origin/feature/promo-code-fx for pages master lacks, marked (promo). App: chein-app origin/ui/batch-1222-b32 head 915faa21f. Code under DEBUG, fixtures and sample data do not count. Out of scope by decision: pass sale, AI, dice, collectible making, payments off for review, sounds, WeChat-only mechanics with an app replacement, the Monopoly / Mist / Orienteering HTML games.

Status: THERE, PARTLY (what is missing), MISSING (searched terms given), CLOSED (switch named). Ordered by how often a normal user needs it (freq 1 = daily .. 5 = rare), MISSING before PARTLY at equal frequency.

Sections done: G-merchant. Not yet done: A-main, B-play, C-activity-publish-topic, D-club, E1-member, E2-member-A, F-im-account-coop.

## 1. PARTLY and MISSING

| freq | function | who | mini-program file:line | server path | app page where it belongs / what exists | status | smallest thing to build | lead | conf | group |
|---|---|---|---|---|---|---|---|---|---|---|

## 2. Pages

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
- E1-member: not reviewed in this run.
- E2-member-A: not reviewed in this run.
- F-im-account-coop: not reviewed in this run.
### G-merchant

- Field-by-field parity inside the DEBUG/TEST-only native merchant screens was not checked. Every function behind the gate is CLOSED, so it was not needed for status.
- Relation page (row 31): its post-feed actions (like, follow, repost, open club) were not compared with the player club feed. Another group owns that.
- Navigation-only taps that land on pages outside this group were skipped: assetcenter/earnings, myproject, im/list, coop/settlement-detail, club/governance, publish/activity, official-detail, topic/merchantinfo.
- Left out on purpose: marketing/ai-insight and decor/ai-npc (AI), the decor subscription tier purchase (payment), the ledger settle-alert toggle (WeChat subscribe message) and the decor QR code preview (mini-program code).


## Appendix: full rows per group (THERE rows included)

