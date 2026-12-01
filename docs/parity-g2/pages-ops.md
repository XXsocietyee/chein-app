# G2 pages-ops — operator page parity (club / merchant / coop / publish / topic-ops / subpackageA)

Branch `parity/g2-pages-ops` from `origin/ui/combined-r7`. Source of truth: XXsocietyee/chengyin `master`
(`chengyinhub-xcx/`, backend `chengyinhub-admin/.../controller/api/`). MP paths below are relative to
`chengyinhub-xcx/`; app paths to the repo root. Verified 2026-11-30 against the current trees, not the older
`docs/release/completeness-matrix.md` / `docs/mp-gap/*` rows (several of those were stale — e.g. `copy-diff-g2.md`
took some aria-labels for visible copy; the payout-account "(none)" counterpart is `App/MerchantPayoutAccountView.swift`).

No Swift toolchain was available: every fix reuses initialisers/keys already present in the same file, and was
checked with `tools/check_scaffold.py` plus the `Tests/ContractChecks` suites that touch the edited files
(baseline-diffed against `ui/combined-r7`; pre-existing failures such as `test_merchant_review_draft_return` and the
`check_*` scripts that need `/home/user/app-audit` are unchanged). New/overridden copy goes through
`tools/add_g2_pages_ops_localizations.py` (idempotent; writes Localizable.xcstrings and syncs any table/fragment that
already carries the key). Generator sources that would regress the copy were synced too.

Fix commits: `80e5c65` coop reject removal · `607ff8b` coop/club copy · `74f34b8` host-apply experience + fabu ·
`4ba19be` order-detail + marketing · `21993c5` merchantapply/pricing/activity · `1f78c4e` merchant+club copy batch ·
`5c0b110` payout copy menu, merchant-content fragment, tests.

## Verification table

| item | MP evidence | app evidence | backend evidence | verdict | fix commit |
|---|---|---|---|---|---|
| **club/detail** load / sign-in / not-found, tabs 帖文/活动/概览/管理 | pages/club/detail/index.wxml:18-23,91 | App/ClubDetailTabBar.swift:47-50 | ApiClubController /api/club/detail | OK | |
| club/detail join pill 加入/申请加入/重新申请/等待主理人审核, 退出 | detail/index.wxml:66-80,1032-1040 | App/ClubActionPanel.swift:490; App/ClubDetailView.swift:877 | /api/club/join, /api/club/quit | OK | |
| club/detail posts/events empty + error copy | detail/index.wxml:155-157,212-215 | club.community.*, club.detail.events.* | — | OK | |
| club/detail 管理 quick row 扫码/出示二维码/分享/结算/设置 | detail/index.wxml:366-395 | App/ClubDetailQuickActions.swift:28-53 (分享 in nav bar, 结算 a separate 管理 row) | — | OK (native IA: 分享 sits in the nav bar, 结算 is a one-tap 管理 row) | |
| club/detail owner stats grid inline | detail/index.wxml:428-450 | App/ClubDetailView.swift:203-206 (link to ClubStatsOverviewView) | settlement/stats | PARTIAL (one tap deeper) | |
| club/detail 俱乐部设置 sheet groups | detail/index.wxml:690-871 | App/MPGap/Club/ClubGapManageExtensions.swift:268-321 | open-settings/* | PARTIAL (IA differs; every function reachable) | |
| club/detail 开放设置 label 俱乐部公开可见 | detail/index.wxml:822 | App/ClubOperationsViews.swift:516 `club.ops.publicVisible` | /api/club/open-settings/public-visible | BUG → fixed | 1f78c4e |
| club/workbench → detail?tab=manage | workbench/index.js:13-17 | App/MPReviewedPageScreen.swift:473-479 | — | OK | |
| club/create 4 steps, limits 30/20/60/30/200, ≤3 prefs, name-check, states | create/index.wxml; create/index.js:290,350,400 | App/ClubOperationsViews.swift:425-460,1104-1383; Core/ClubOperationsContracts.swift:52 | /api/club/create, name-check | OK | |
| club/create limit sub copy 每位主理人最多创建 2 个俱乐部 | create/index.wxml:27 | `club.ops.clubLimit.count %lld` (pinned by a contract test) | — | OK (deliberate verify-r1 2.3: keeps the live count; pinned by test_club_create_host_application) | |
| club/edit sections, owner-locked membership, discard guard, dissolve + blockers | components/cy/scene-club-edit/index.wxml; .js:210,270,313,431 | App/ClubOperationsViews.swift:1460-1527,358-369,526-548 | update-mine, dissolve, dissolution-blockers | OK | |
| club/apply 4 steps, merchant conflict, done card | apply/index.wxml; apply/index.js:13-14,56,385 | App/ClubGovernanceCommandForm.swift:316-334,604-651,857 | /api/club/become-leader | OK | |
| club/apply step-2 experience must be chosen (请选择你带过多少场) | apply/index.js:43,240 | Core/ClubGovernanceFormDraft.swift:30 pre-selected 没有经验 → gate never fired | become-leader hasExperience | BUG → fixed (+ tests) | 74f34b8 |
| club/join-requests list, approve, reject reason ≤500, row retry, empty | join-requests/index.wxml; .js:151-197 | App/ClubManagementView.swift:103-145,293-330,555-583 | join-requests, join-request/approve, /reject | OK | |
| club/join-requests intro 「N 条待审」, nothing at 0 | join-requests/index.js:41-46 | App/ClubOpsJoinRequestSections.swift:12-22 | — | BUG → fixed | 1f78c4e |
| club/roles list/assign/revoke + scope checks | roles/index.js:400-540 | App/ClubOpsGovernanceSections.swift:280-357,439 | ApiClubRoleController | OK | |
| club/governance report/appeal/ban 7/30/90/unban/transfer/cases | governance/index.js:10-14,440-715 | App/ClubOpsGovernanceSections.swift:57-495 | ApiClubGovernanceController | OK | |
| club/notify audiences, 1–80/1–1000, preview, delivery, retry failed | notify/index.wxml:20-114; .js:5-12,194-232 | App/ClubOpsNotifySections.swift; App/ClubGovernanceCommandForm.swift:495-511 | ApiClubEventNotificationController | OK | |
| club/notify 待投递 sub-label 投递中 | notify/index.wxml:98 | App/ClubOpsNotifySections.swift:89 (后台还在投递) | — | BUG → fixed | 1f78c4e |
| club/group-code activity/topic/invalid/no-permission | group-code/index.wxml:6-34 | App/MPReviewedPageScreen.swift:513-525; App/ClubKit/ClubGroupCodeSessionStep.swift | /api/verify/groupcode/issue | OK | |
| club/badges list/create/grant confirm | badges/index.wxml; .js:191-406 | App/ClubBadgeManagementView.swift:236-411 | /api/club/badge/list, create, grant | OK | |
| club/badges create validation 请填写勋章名 / 勋章名最多 120 个字 / 说明最多 255 个字 | pages/club/utils/club-badge.js:59-61 | Core/ClubBadgeManagementModels.swift:45-49 (徽章, extra notes) | — | BUG → fixed (+ test; localized for English in dc0e370) | 1f78c4e, 5c0b110, dc0e370 |
| club/enroll roster, money line, chips, tap → 核销详情 | enroll/index.wxml:8-80; .js:470 | App/ClubEnrollmentView.swift:104-139,282-300,501-510 | /api/club/topics, topic-registrations | OK | |
| club/event-ops series, recurrence, cancel occurrence, roster, attendance | event-ops/index.js:567-1261 | App/ClubOpsEventView.swift:81-627; Core/ClubGovernanceCommands.swift:153-163 | ApiClubEventOpsController | OK | |
| club/customers + customer-detail | customers/index.wxml:11; customer-detail/index.js:83,188 | App/ClubOpsCustomerViews.swift:97-542 | ApiClubCrmController | OK | |
| club/checkin-detail 清退并退款 confirm + unknown result | checkin-detail/index.js:143-200 | App/ClubGovernanceViews.swift:2207-2220; App/MPFirstClubApprovals.swift | /api/registration/cancel-by-owner | GATED-owner (ReleaseMoneyWriteSwitch .refund) | |
| club/topic-detail reads/writes (topic-setting/*, crm/topic-*, recruit) | topic-detail/index.js | App/ClubGovernanceViews.swift | ApiClubTopicSettingController | OK (director console sheets not compared one by one) | |
| club/topic-detail 结束主题 row title/sub/foot | topic-detail/index.wxml:531-539 | App/ClubGovernanceViews.swift:2157 (结束主题并审核退款, no sub/foot) | /api/club/topic-setting/end | BUG → fixed | 607ff8b |
| club/settlement summary, sessions, topics, 个人收款 link | settlement/index.wxml:8-120 | App/ClubGovernanceViews.swift:1506-1540; App/ClubOpsSettlementViews.swift | ApiClubSettlementController /summary | OK | |
| club/payout-receiver status + unbind confirm | payout-receiver/index.wxml; utils/danger-actions.js:56-62 | App/ClubPayoutReceiverView.swift:42-154 | personal-receiver/status, /unbind | OK | |
| club/payout-receiver bind (wx.login code) | payout-receiver/index.js:98-118 | App/ClubPayoutReceiverView.swift:130-142 hands off to the MP | personal-receiver/bind | GATED-owner | |
| **coop/list** tabs, sections, primary actions | coop/list/index.wxml:15-256 | App/CooperationBrowserView.swift:52-453 | ApiCoopController, ApiCoopPoolController | OK | |
| coop/list registration row: only 确认占槽 (婉拒 retired) | coop/list/index.wxml:145-147 | App/CooperationBrowserView.swift:435 sent `/api/coop/candidates/reject` | no `/candidates/reject` mapping (ApiCoopController.java:1453,1521,1574) | BUG → fixed (button always failed) | 80e5c65 |
| coop/list + invite-detail 缴纳保证金 / 重试保证金退款 | coop/list/index.wxml:94-98,230-234 | App/CooperationInviteActionSections.swift:27-33 notice only | /api/coop/deposit/create | GATED-owner (money) | |
| coop/invite steps, terms, targets, stations, send | coop/invite/index.js:305-868 | App/CooperationContextualViews.swift:177-775 | /api/coop/invite, supply-stations | OK | |
| coop/invite-detail sections, accept/reject/withdraw, contact, review, perks | invite-detail/index.js:166-666 | App/CooperationInviteDetailView.swift; App/CooperationFlowEditors.swift | /api/coop/handle, contact, review/save, perks/attach | OK | |
| coop/invite-detail confirm copy (接受合作 / 接受后条款锁定，按这张单结算 / 拒绝后对方可以改条款再邀你。 / 撤回后邀约结束，双方仍可查看处理记录。, confirm = title) | invite-detail/index.js:332-370 | App/CooperationFlowEditors.swift:285-351 | — | BUG → fixed | 607ff8b |
| coop/nearby location gating, call, 补位 | coop/nearby/index.wxml:13-47 | App/NearbyMerchantView.swift:22-204 | /api/merchant/nearby | OK | |
| coop/finance error titles + 重试 | subpackageA/components/scene-merchant-profit/index.wxml:48 | App/CoopFinanceProfitView.swift:183-190 | /api/coop/finance | BUG → fixed | 607ff8b |
| coop/settlement-detail 结算详情加载失败 / 重试, signed-out chip | coop/settlement-detail/index.wxml:21,35 | App/CoopSettlementDetailView.swift:77,82,168-172 | /api/coop/finance, /mybiz | BUG → fixed | 607ff8b |
| **merchant/index** gates, states, 暂停营业？ confirm, quick row, inbox | merchant/index/index.wxml:12-41; .js:175-180 | App/MerchantHomeView.swift:42-121,401-450,682-686 | /api/merchant/access/me, business-status/update | OK | |
| merchant/index 查看申请进度 | merchant/index/index.wxml:29-41 | App/MerchantHomeView.swift:69-72 (申请入驻或查看申请) | — | BUG → fixed | 1f78c4e |
| merchant/index 更多 → 手输码 (resolve then redeem) | merchant/index/index.js:1495-1520 | App/MerchantVerifyRecordsSections.swift:227-264 private, unmounted, classify-only | /api/merchant/desk/redeem/resolve + routed redeem | MISSING → fixed (更多 › 手输核销码 opens the native verification screen: typed code → review → same redeem path as a scan) | eb55105 |
| merchant/apply intro, identity first, ≤5 industries, ≤200 desc, success | apply/index.js:640-720 | Core/MerchantOnboardingService.swift:93-101 | /api/publisher/identity, /api/merchant/merchant_registration | OK | |
| merchant/apply step validation copy | apply/index.js:401-410 | Core/MerchantOnboardingContracts.swift:182-195 keys | — | BUG → fixed | 1f78c4e |
| merchant/apply buttons 继续 / 提交申请 | apply/index.wxml:297 | App/MerchantOnboardingView.swift:316,331 | — | BUG → fixed | 1f78c4e |
| merchant/apply 认领已有门店 | apply/index.wxml:30 | omitted (comment MC8-02-3) | claim sheet | GATED-owner (`/api/merchant/claims/submit` is refused by `ChinaReviewedRouteCapability.admitsMerchantOpsWp03`) | |
| merchant/apply 主理人身份处理 / 前往移交 | apply/index.wxml:61-77 | stub App/MPGap/MerchantCoop/MerchantGapRemainingViews.swift:45-68 unmounted | role snapshot ownedClubs | MISSING → fixed (role/info ownedClubs, MP normalisation, 前往移交 → club governance) | 2bf8e88 |
| merchant/profile legacy shell | merchant/profile/index.wxml | App/PublicMerchantHomeView.swift:65,82 | /api/merchant/public-home | OK | |
| merchant/decor home groups | decor/index.wxml:55-110 | App/MerchantOperationsViews.swift:23-108 | — | OK (MP M-31 hides 入驻资料 once the merchant is active; the app brand center only opens for active merchants) | |
| merchant/decor 入驻资料 (licence + brand images, read-only) | decor/index.wxml:394-417 | — | /api/merchant/info | OK (same M-31 rule: not shown to active merchants) | |
| merchant/decor address picker + 门店二维码 upload | decor/index.js:1034-1048,1221 | App/MerchantOperationsEditor.swift:108-111 | /api/merchant/update | PARTIAL (needs a new `MerchantImageField` in the retained-image pipeline and an `address` field in the decor save contract; not safe without a compiler) | |
| merchant/decor unsaved sheet 还没有保存 / 离开后，本次修改不会保留。 | decor/index.wxml:497-503 | App/MerchantOperationsViews.swift:371-387 | — | BUG → fixed | 1f78c4e |
| merchant/decor 升级权益 commerce purchase | decor/index.js:552-730 | not present | /api/merchant/commerce/* | GATED-owner (payments) | |
| merchant/decor/coop-setting | coop-setting/index.js:196 | Core/MerchantOperationsContracts.swift:289 | /api/merchant/coop-profile/save | OK | |
| merchant/decor/gallery (≤9) | gallery/index.js:193,262 | merchant.operations.gallery | /api/merchant/decor/save | OK | |
| merchant/decor/perks list/add/delete | perks/index.js:20-28,380-418 | App/MerchantPerkTemplatesView.swift:42-305 | /api/coop/perk-template/* | OK | |
| merchant/decor/perks copy (删除常备权益？, 已经发出去的权益不受影响…, 请填写正整数可接待份数, 零售价最多8位整数和2位小数, 保存权益) | perks/index.js; utils/danger-actions.js:266-269 | merchant.perks.* keys | — | BUG → fixed (name not interpolated in title) | 1f78c4e |
| merchant/decor/ai-npc | ai-npc/index.js:292-1150 | App/MerchantStoreCharacterView.swift | /api/merchant/npc/* | OK | |
| merchant/relation title 发现, tab 帖文, 合作数据加载失败, 部分俱乐部资料暂不可用 | relation/index.wxml:7,57-66; .js:110 | App/CoopRelationDiscoveryView.swift:57,85,103,122,137 | /api/club/post/feed, /api/merchant/relation-home | BUG → fixed | 1f78c4e |
| merchant/citynode hub + create | citynode/index.wxml; citynode/create/index.wxml:31-83 | App/MerchantCityNodeHubView.swift; App/MerchantCityNodeCreateView.swift | /api/merchant/city-node/* | OK | |
| merchant/game-node | game-node/index.wxml; utils/game-session-client.js | App/MerchantGameNodeView.swift | /api/game/session/* | OK | |
| merchant/predict confirm 公布答案「X」？ | predict/index.wxml | App/MerchantPredictionInboxView.swift:325-362 (inline acknowledge toggle) | /api/merchant/predict/inbox, settle | BUG → fixed (就是这个 → 公布答案「X」？ · 公布并结算 / 再想想) | 0fdec00 |
| merchant/coop-center tabs, empties | coop-center/index.wxml | App/MerchantCoopCenterView.swift | recruit-routes, /api/official/events | OK | |
| merchant/coop-center error titles 官方活动加载失败 / 路线加载失败 | coop-center/index.wxml | Resources/MerchantCoopCenter.xcstrings | — | BUG → fixed | 1f78c4e |
| merchant/team roster, invite, role, remove/revoke confirm, accept | team/index.wxml:34-92; .js:357-853 | App/MerchantBusinessViews.swift:1251-1259; App/MerchantOperatorRosterSections.swift | ApiMerchantOperatorController | OK | |
| merchant/team empty 还没有员工 | team/index.wxml | merchant.operatorRoster.membersEmpty | — | BUG → fixed | 1f78c4e |
| merchant/team operator invite accept body field `token` | team/index.js (accept) | Core/MPGap/MerchantCoop/MerchantGapRound4.swift:180-189 sent `inviteToken` | ApiMerchantOperatorController.java:167-173 `MerchantOperatorAcceptRequest.token` | BUG → fixed (not user-visible; client unused) | dc0e370 |
| merchant/reviews filters, reply/update/delete, report | reviews/index.wxml; .js:616 | App/MerchantBusinessViews.swift:575-651,1020-1032 | ApiMerchantReviewController | OK | |
| merchant/ledger 核销与退款 / 结算 views, chips, summary, finance gate | ledger/index.wxml:11-173 | App/MerchantLedgerSettlementOverview.swift; App/MerchantLedgerRedemptionsSection.swift:88-127 | /finance/redemptions, overview, settlement-entries | OK | |
| merchant/ledger refund/aftercare rows merged into 核销与退款 | ledger/index.js:337-380,696-700 | App/MerchantLedgerRedemptionsSection.swift:70-80 (redemptions only) | ApiMerchantAftercareController /list | MISSING → fixed (+ AppUnit test) | 4f1a9ee |
| merchant/ledger/order-detail hero | ledger/order-detail/index.wxml:9-64 | App/MerchantLedgerParityViews.swift:118-136 | /finance/redemption-detail | OK | |
| merchant/ledger/order-detail raw developer fields + raw ACTIVE/COOP_ORDER under the hero; 核销时间 | order-detail/index.wxml:26-29 | App/MerchantBusinessRecordViews.swift:38 | — | BUG → fixed | 4ba19be |
| merchant/ledger/batch-detail | batch-detail/index.wxml:6-52 | App/MerchantSettlementProgressView.swift | /finance/public-transfer-batch-detail | OK | |
| merchant/ledger/batch-detail 打款日期 | batch-detail/index.wxml:16 | merchant.business.field.paidAt | — | BUG → fixed | 1f78c4e |
| merchant/ledger/batch-detail empty title 结算批次不可见 | batch-detail/index.wxml | merchant.gate.batch.missingRecord (MP's sub text) | — | BUG → fixed | 6346047 |
| merchant/aftercare list buckets/states | aftercare/index.wxml:8-73 | App/MerchantBusinessViews.swift:569-588,993-1015 | /aftercare/list | OK | |
| merchant/aftercare search/clear/load-more copy | aftercare/index.wxml | merchant.business.aftercare.* | — | BUG → fixed | 1f78c4e |
| merchant/aftercare/detail decisions, two-step confirm, required reason/evidence | aftercare/detail/index.wxml:20-191 | App/MerchantAftercareProgressView.swift; App/MerchantBusinessEditor.swift:78-108 | /aftercare/respond | OK | |
| merchant/aftercare/detail field placeholder 写下可供平台审核的订单事实 | aftercare/detail/index.wxml | merchant.business.responseContent | — | BUG → fixed | 1f78c4e |
| merchant/aftercare/detail step-1 button 继续 | aftercare/detail/index.wxml | merchant.business.reviewDraft (预览草稿, shared by every business editor) | — | BUG → fixed (aftercare editor only) | 6346047 |
| merchant/verify-records tabs, day groups, empty, denied | verify-records/index.wxml:7-80 | App/MerchantVerifyRecordsSections.swift:40-120 | /finance/redemptions | OK | |
| merchant/verify-records 「今天」 block | verify-records/index.wxml:18-46 | path only (Core/MerchantCoopLaneBContract.swift:9) | ApiMerchantDeskController /arrivals/today | MISSING → fixed (+ Core test) | 25e4615 |
| merchant/bundle-reservations + 记未到店 | bundle-reservations/index.js:112-134 | App/MerchantBundleReservationsView.swift | ApiFreeExploreBundleController | OK / GATED-owner (merchantWrites) | |
| merchant/payout-account read-only status | payout-account/index.wxml | App/MerchantPayoutAccountView.swift | ApiMerchantPayoutAccountController | OK / GATED-owner (writes) | |
| merchant/payout-account masked 商户号 has no copy (L07-054) | payout-account/index.wxml:27 | App/MerchantPayoutAccountView.swift:84-88 copy menu | — | BUG → fixed | 5c0b110 |
| merchant/marketing hero, tools, 我的内容, coupons, 合作机会 | marketing/index.wxml | App/MerchantMarketingHomeSections.swift:46-155 | /merchant/marketing-home | OK | |
| merchant/marketing 活动 tile at 0 → 合作中心 (CU-M-45) | marketing/index.js:22-25 | App/MerchantMarketingHomeSections.swift:90 → activity publisher | — | BUG → fixed | 4ba19be |
| merchant/marketing hero shows 0, never a dash (2026-09-19 ruling) | marketing/index.js:54,556 | App/MerchantMarketingHomeSections.swift:183-185 | — | BUG → fixed | 4ba19be |
| merchant/marketing/ai-insight | marketing/ai-insight/index.wxml | App/MerchantMarketingView.swift:213-300 | /ai/merchant/insight | OK | |
| merchant/crm-campaigns 触达记录 read-only | crm-campaigns/index.wxml | App/MerchantCampaignHistoryView.swift | ApiMerchantCrmController /campaigns | OK | |
| merchant/customer list, filters, batch tag ≤100/16 chars | customer/index.wxml | App/MerchantBusinessViews.swift:891-990; App/MerchantCustomerListParityViews.swift | /crm/customers/list, tags/batch | PARTIAL (标签已添加 fixed in 7d6ca18; 管理 sheet / 存为分群 live on the engagement screen; 保存分群失败 uses the coordinator's generic failure copy) | 7d6ca18 |
| merchant/customer empty copy 清除筛选 / 换个关键词试试 / 换个筛选试试 | customer/index.js:562-605 | App/MerchantCustomerEmptyRecoverySection.swift:12-21 | — | BUG → fixed | 1f78c4e |
| merchant/customer/detail sections, tags, notes | customer/detail/index.wxml | App/MerchantCustomerDetailSections.swift:30-140 | /customers/{id}/* | OK | |
| merchant/customer/detail note placeholder 记录偏好、承诺事项或下次联系计划 | customer/detail/index.wxml | merchant.business.noteContent (开发者文案 UTF-16) | — | BUG → fixed | 1f78c4e |
| **publish/fabu** signed-out, clear local draft, AI precheck | publish/fabu/index.wxml:23; .js:1116,6986 | App/ProjectEditView.swift:461-471,820 | /api/ai/safety/precheck | OK | |
| publish/fabu blocked state title 这份主题加载失败 + 重新加载 | fabu/index.wxml:35-37 | App/ProjectEditView.swift:597-605 (heading read 重试) | /api/topic/author-edit-detail | BUG → fixed | 74f34b8 |
| publish/fabu 保存草稿 button | fabu/index.wxml:925 | ProjectCloudDraftReceipt `action.saveCloud` (保存云草稿 · 不发布) | /api/topic/v2/create, /update (saveDraft=1) | BUG → fixed | 74f34b8 |
| publish/fabu cloud-draft toast 草稿已保存到云端 | fabu/index.js:8340 | App/ProjectEditView.swift:727 `cloudDraft.saved` undefined → raw key shown | — | BUG → fixed | 74f34b8 |
| publish/fabu server-draft CTA (MP keeps 下一步) | fabu/index.wxml:928 | App/ProjectEditView.swift:672-684 提交云草稿审核 | /api/topic/publish-draft | PARTIAL → fixed (label 下一步; it already opens the publish review first) | e24e777 |
| publish/fabu publish toast 城市路线已发布 / 自由探索已发布 vs 已提交审核 | fabu/index.js:8034,8511-8513 | App/ProjectEditView.swift:732 always 已提交审核 | — | PARTIAL → fixed (branches on the bundle acknowledgement) | 69100e6 |
| publish/fabu free-explore 发布开售 | fabu/index.js:5082-5100 | paths declared only (Core/PlayerContentMPContract.swift:82,87) | /api/topic/fe/sale-readiness, /fe/publish-for-sale | GATED-owner (needs new live-write endpoint approvals for `api/topic/fe/sale-readiness` and `api/topic/fe/publish-for-sale` in the publisher grants, plus server ticket ids that `ProjectEditContract` deliberately does not decode) | |
| publish/temp submit-failure titles 玩法没有保存成功 / 草稿没有保存成功 / 玩法没有发布成功 | publish/temp/index.wxml:1572 | App/TemplateAuthoringView.swift (G1-owned) | — | for G1 | |
| publish/activity title, gates, validation | activity/index.wxml:8-16; .js:430-442 | App/PlayerGapViews.swift:879-902; Core/ActivityPublishingWizard.swift:269 | /api/activity/publish_precheck, /publish | OK | |
| publish/activity success 活动已发布 / 发布成功，活动已进入项目列表。 | activity/index.js:697-702 | App/PublishingModesViews.swift:288-289 | — | BUG → fixed | 21993c5 |
| publish/activity edit mode | activity/index.js:658,781 | App/ActivityEditingView.swift (separate screen) | /api/activity/update | OK (edit lives in `ActivityEditingView` on the same `/api/activity/update`) | |
| topic/index owner entries 移交给俱乐部承接 / 转为正式主题 / 暂停营业 / 参与商家 | topic/index/index.wxml:103-171; .js:1340-1440 | App/TopicDetailView.swift:266-842 | /api/topic/transfer-to-club, /beta/graduate | OK | |
| topic/merchantinfo API coverage | merchantinfo.js | Core/CooperationFlowContracts.swift:310-313 etc. | many | OK | |
| topic/merchantinfo per-chapter button set + 暂无任务向导 | merchantinfo.wxml:299-368 | App/MerchantContentViews.swift (generic merchant.content.*) | — | PARTIAL (copy 申请承接 / 配置节点 / 我的承接申请 and the 暂无任务向导 empty state fixed; the per-chapter 调名额 / 暂停新售 / 改说明 / 退出供给 set is still the generic merchant.content model) | 6346047, e24e777 |
| topic/merchantinfo uncertain-state copy (核对原本站操作回执 / 重试原冻结的本站请求) | — (no MP equivalent) | App/MerchantContentViews.swift:213-216 | — | BUG → fixed (刷新结果 / 重试) | 6346047 |
| topic/merchantapply title 商家报名 / 修改报名 | merchantapply/index.wxml:21 | App/MerchantContentEditor.swift:158 (章节招募 / 报名详情) | — | BUG → fixed | 21993c5 |
| topic/merchantapply submit 提交报名 / 保存修改 | merchantapply/index.wxml:203-206 | App/MerchantContentEditor.swift:104 (下一步) | /api/registration/merchant/create, /update | BUG → fixed | 21993c5 |
| topic/merchantapply per-field validation (5 messages) | merchantapply/index.js:623-632 | App/MerchantContentEditor.swift:118 generic line | — | OK (all five MP messages are shown verbatim by `MerchantApplyXcx.allMissing` in the date section) | |
| topic/merchantapply success + write gate | merchantapply/index.wxml:209-215 | App/MerchantContentEditor.swift:83,234-243 | — | OK / GATED (permitsWrites) | |
| merchant.content fragment still carried test copy 执行离线测试请求 / 预览冻结请求 | — | Resources/MerchantContentLocalizations.fragment.json:498,3239 | — | BUG (latent) → fixed | 5c0b110 |
| topic/pricing title, failure, review step | pricing/index.wxml:7,11 | App/PublisherLifecycleViews.swift:219-229 | /api/topic/pricing/preview, /confirm | OK | |
| topic/pricing free-explore CTA 确认终价 | pricing/index.wxml:109 | App/PublisherLifecycleViews.swift:205 | — | BUG → fixed | 21993c5 |
| topic/pricing/partner | pricing/partner/index.wxml:6-75 | App/PublisherLifecycleViews.swift:427-535 | /api/topic/pricing/preview, club/detail, merchant/public-detail | OK | |
| subpackageA/myproject tabs, states, row menu | subpackageA/pages/myproject/index.wxml:6-133 | App/CreatorContentViews.swift:31-126; App/MyProjectTabViews.swift | /api/project/my | OK | |
| subpackageA/video-bounty | video-bounty/index.wxml; .js:79-115 | App/VideoBountyView.swift:143-351 | /api/video-bounty/* | OK | |
| subpackageA/assetcenter/earnings (withdraw via CS popup) | assetcenter/earnings/index.wxml:8; utils/withdraw-cs.js | App/WalletCommerceViews.swift:152-258 | — | BUG → fixed (确认金额 copy) | 6346047 |
| subpackageA/assetcenter/income-detail | income-detail.wxml:11-18 | App/WalletCommerceViews.swift:804-830 | — | OK | |
| subpackageA/assetcenter/analysis | analysis/index.wxml:7-14 | WalletIncomeAnalysis.xcstrings | /api/user/balance/list | OK | |
| subpackageA/infomation + infomationdetail | infomation.wxml:10-72; infomationdetail.wxml:11-25 | App/SocialGuideViews.swift:3-212 | /api/common/infomation_list, _detail | OK | |

## Counts

| verdict | rows |
|---|---|
| OK | 62 |
| fixed (BUG / MISSING / PARTIAL → fixed) | 47 |
| PARTIAL (open, reason in row) | 5 |
| MISSING (open) | 0 |
| GATED-owner | 9 |
| for G1 | 1 |
| BLOCKED-backend | 0 |

Round 2 (rewake, 2026-11-30/12-01) closed the earlier MISSING rows: merchant 手输核销码 entry (`eb55105`), ledger refund
merge (`4f1a9ee`), verify-records 今天 (`25e4615`), apply club handover (`2bf8e88`); plus predict confirm, fabu toast/CTA,
merchantinfo copy and empty state, batch title, aftercare 继续, badge localization, invite-accept field, 标签已添加.
Two former MISSING rows were re-verified as correct (decor 入驻资料 under MP M-31; merchantapply validation already
verbatim) and two were reclassified GATED-owner with the gate named (claims submit, FE 发布开售).

## Open PARTIAL rows (reason)

1. **club/detail owner stats grid** — MP shows the 4-cell 成员与活动概况 inline; the app opens `ClubStatsOverviewView` one
   tap deeper. Same data and endpoint; inline embedding of that List-based view needs a layout refactor.
2. **club/detail 俱乐部设置 sheet** — MP groups 项目工具 / 成员与权限 / 开放设置 / 经营 / 俱乐部资料 in one sheet; the app keeps
   them on the 管理 tab, governance workspace and edit form. Every function is reachable; regrouping is an IA decision.
3. **merchant/decor address + 门店二维码** — needs a new `MerchantImageField` in the retained-image pipeline and an
   `address` field in the decor save contract (`MerchantDecorValue.fields()`); not safe without a compiler.
4. **merchant/customer 管理 sheet** — 批量标签 / 导出 / 触达记录 and 存为分群 live on the engagement screen; 保存分群失败 uses the
   coordinator's generic failure copy (`MerchantEngagementCoordinator.failure`).
5. **topic/merchantinfo per-chapter actions** — copy and empty state now match; the per-chapter 调名额 / 暂停新售 / 改说明 /
   退出供给 button set is still the generic `merchant.content` model.

## For G1

- `App/TemplateAuthoringView.swift`: add MP submit-failure titles 玩法没有保存成功 / 草稿没有保存成功 / 玩法没有发布成功 (`pages/publish/temp/index.wxml:1572`).

## Owner decisions needed

- Coop deposit (缴纳保证金 / 重试保证金退款) in the app, or change invite-detail's 「返回合作列表」 hand-off (money; GATED).
- Club payout-receiver bind stays a hand-off to the mini-program (needs WeChat login code).
- Club owner refund (清退并退款) and topic 结束主题 refunds stay behind ReleaseMoneyWriteSwitch `.refund`.
- Merchant decor 升级权益 commerce purchase: confirm it is excluded from the iOS launch.
- Bundle reservation 记未到店 and merchant content writes stay behind `ReviewedAreaSwitch.merchantWrites` / `permitsWrites`.
- Merchant engagement home's create/broadcast/dispatch buttons (no MP counterpart; MP crm-campaigns is read-only): confirm they stay gated.
- **New:** 认领已有门店 — enable `/api/merchant/claims/submit` in `admitsMerchantOpsWp03` (currently refused) if claims ship at launch.
- **New:** free-explore 发布开售 — approve `api/topic/fe/sale-readiness` + `api/topic/fe/publish-for-sale` for the publisher
  grants; the editor panel can then be built (ticket ids must be added to the edit readback).
- IA calls for the club 设置 sheet grouping and inline owner stats (PARTIAL 1–2).

STATUS: PARTIAL - 47 operator-page rows fixed incl. merchant 手输码, ledger refund merge, verify-records 今天, club handover card; 0 MISSING, 9 GATED-owner with named gates, 5 PARTIAL left (IA regrouping, decor address/QR upload, customer manage sheet, merchantinfo per-chapter actions).
