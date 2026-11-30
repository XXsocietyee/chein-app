# G2-wp-tail: WP-06 / WP-08 / WP-09 verification (and WP-02 state for G1)

Branch `parity/g2-wp-tail` from `origin/ui/combined-r7` (`f2dec317e`). MP and backend: XXsocietyee/chengyin `master` `fa8a9d00`.
Backend routes were re-extracted from `chengyinhub-admin/src/main/java/**/controller/api/` (class `@RequestMapping` + method mapping).
No Swift toolchain here: `tools/check_scaffold.py` passes; Swift tests were written, not run.

Note on sources: `docs/release/completeness-missing.md` is stale. `completeness-matrix.md` already marks every WP-06/08/09 row DONE (ui/cur-wp-06/08/09, 3ac970ec2). Each row was re-checked below against the MP page and the backend controller rather than taken from the matrix.

Two MP pages named in WP-06 no longer exist on chengyin master: `pages/publish/simple/index` and `subpackageMember/couponInfo/couponInfo` are absent from the tree and from `app.json`. MP coupon creation now lives in `pages/publishkit/components/reward-selector` (`utils/coupon-form.js`); list and stop live in `subpackageMember/coupon/coupon.js`.

## WP-06 partial pages

| item | MP evidence | app evidence | backend evidence | verdict | fix commit |
|---|---|---|---|---|---|
| PAGE-pages/address/address (参与人 list / delete / add-edit) | pages/address/address.js:89 list `{}`, :173 delete `{id}`, 三段式确认; pages/addressinfo (action/info) | App/ProfileParticipantsView.swift:94-147; Core/ParticipantForm.swift:74-76; Core/ProfileParticipantAccess.swift:8-9 | ApiUmsMemberController.java:796 list, :805 info, :816 delete, :827 action, :891 setDefault | OK | — |
| PAGE-pages/publish/simple/index | page removed from MP master (no dir, not in app.json) | App/PublishingModesViews.swift (QuickPublishingView) still present | — | GATED-owner (app page has no current MP counterpart; keep or hide is an owner call) | — |
| PAGE-subpackageMember/complaint/index | complaint/index.js:187 topics, :249 mine, :322 report `{topicId, reason}` JSON, reason = 【类型】+内容+"\n联系方式：…", ≥5 字 | Core/ProfileComplaintPreparation.swift:68-70 (same reason assembly); App/WP06ComplaintWrite.swift | ApiCoopController.java:1267/1284/1294 (only topicId+reason trusted) | OK | — |
| PAGE-subpackageMember/couponInfo/couponInfo | page removed from MP master; create = publishkit reward-selector, stop = coupon/coupon.js:256 `{couponId[, scope]}` | App/CouponManagementView.swift editor, saveEnabled=false (no update contract) | ApiCouponController.java:155 publish, :247 stop; no update route | GATED-owner (editor has no MP page; publish/stop sit under ReviewedAreaSwitch.merchantWrites; merchant coupon parity is WP-03) | — |
| PAGE-subpackageMember/invoice-apply/index | invoice-apply/index.js:127-160 apply `{titleId, orderIds}` + requestId, pending/unknown recovery; utils/user-invoice.js:87 | App/InvoiceLaunchApplyView.swift; Core/InvoiceLaunchCoordinator.swift recover() | ApiUserInvoiceController.java:97 apply, :106 list, :112 detail | OK (code path; recovery test not re-run here) | — |
| PAGE-subpackageP3/pages/stamp-album/index/index | — | App/RoamStampViews.swift | — | for G1 (Roam* view file) | — |
| PAGE-subpackageP3/pages/stamp-camera/index/index | — | App/RoamStampCameraView.swift | — | for G1 | — |
| PAGE-subpackageRoam/citystamp/index | — | App/RoamSubpageParityViews.swift | — | for G1 | — |
| PAGE-subpackageRoam/history/index | — | App/RoamHistoryViews.swift | — | for G1 | — |
| PAGE-subpackageTools/anniversary/index | — | App/RoamPassportToolsViews.swift | — | for G1 | — |
| PAGE-subpackageTools/exploration-export/index | — | App/RoamExplorationExportView.swift | — | for G1 | — |
| PAGE-subpackageTools/monthly-recap/index | — | App/RoamPassportToolsViews.swift | — | for G1 | — |

## WP-08 host tip, video attribution, channel code, landing SEO

| item | MP evidence | app evidence | backend evidence | verdict | fix commit |
|---|---|---|---|---|---|
| 平台兑换码 status (OWN-20.2 / 十六-13 read) | market/gift/index.js:61 and market/passes/index.js:56 GET /api/channel/redeem/status, row only when `platformCodeEnabled === true`; passes reads only when signed in | Core/ChannelRedeemSource.swift status(); App/MPParityPassSession.swift:400 (signed-in only); App/PassMarketViews.swift PlatformCodeRedeemPage.loadStatus | ApiChannelRedemptionController.java:40 (requires login) | OK | — |
| 平台兑换码 redeem retry | gift/index.js:76-96: one `_reqId` per code (`code_<ms>_<8>`), reused after `fail`, cleared by onCodeInput; `fail` → state unknown "还在确认结果，再点一次看看" | was: new requestId on every tap, and a network failure (envelope.netFail) showed 兑换码暂不可用 | ApiChannelRedemptionController.java:48 (idempotent on requestId) | BUG → fixed | 84881145b |
| 平台兑换码 reason copy | gift/index.js:12-19 CODE_REASON | App/PassMarketViews.swift titleKey(for:) | ChannelVoucherException INVALID_CODE / CODE_REQUIRED … | OK | — |
| OTA channel-code sheet in 我的 (OWN-20.2) | no MP entry (MP only shows 兑换码 on 通行证 when the switch is on) | App/MPParityAccountLinks.swift:29 always visible, App/ChannelRedeemSheet.swift | same POST /api/channel/redeem | GATED-owner (app-only row, always shown; owner doc §20 says the entry stays visible) | — |
| Host tip config / prepare / intents (OWN-C, OWN-D, 十六-12) | no MP page | Core/HostTipSource.swift:120-149 fields clubId/enabled/minAmount/currency/channelFeeBearer; hostMemberId/amount/requestId/clubId/note | ApiHostTipController.java:45-75; HostTipConfigRequest / HostTipPrepareRequest DTOs match | OK (contract) / GATED-owner (app-only rows in 我的; payment stays off) | — |
| Host tip received list | no MP page | not wired | GET /api/host-tip/intent/received (ApiHostTipController.java:75) | PARTIAL (host cannot see received tips; owner doc scope decision) | — |
| Video bounty attribution (OWN-G) | subpackageA/pages/video-bounty/index has no attribution block | App/VideoBountyView.swift:86,170 no attribution UI (MP-first); Core/VideoBountySource attribution reads exist with unknown ≠ 0 | ApiVideoBountyController.java:104,116 | OK | — |
| Content landing info/save/translation (十六-14, OWN-20.1) | no MP page (pages/topic/catalog/* only reads public catalog) | App/ContentLandingScreen.swift; Core/ContentLandingSource.swift | ApiContentLandingMetadataController.java:38/48/58 (POST) | OK (contract) / GATED-owner (app-only row in 我的) | — |

## WP-09 presets, team roles, after-sale

| item | MP evidence | app evidence | backend evidence | verdict | fix commit |
|---|---|---|---|---|---|
| OWN-21.1 / 21.2 gameplay presets | MP never calls /api/preset/gameplay/* (only /api/preset/route/* in roam) | Core/GameplayPresetClient.swift; App/GameplayPresetSection.swift mounted only in DesignFixtures | ApiPresetController.java:98/110/131 | OK (parity: neither surface exposes it) | — |
| OWN-U02-04 source version | — | App/SocialRoamMounts.swift:192 | — | for G1 review (Roam-adjacent mount) / matrix DONE | — |
| OWN-U06-02 / U06-04 team roles and shared results | pages/team/detail | Core/PlayAdvancedTeamProjection.swift; views are App/Team* | team reads served | for G1 (Team* views); Core projection unchanged | — |
| OWN-U07-04 partial refund progress | subpackageMember/utils/order-settlement-view.js (STAGE_TEXT, 金额待确认, 退款合计 only when complete and >1 row, 已使用 n / m) | Core/ProfileContracts.swift:605-690 same stages, labels and rules | RegistrationSettlementSummaryVO fields match | OK with one deliberate deviation: app shows 金额待确认 only on the current stage row (core-green 11-29); MP shows it on every unknown row while incomplete → owner decision | — |
| OWN-U07-01/02/03/05 | quote-view.js (delivery/beneficiary), pay return, workshop install, creator accrual | Core/WP09AfterSaleFacts.swift (+ tests). Not mounted outside fixtures for 01/04 facts; live order detail uses ProfileContracts | — | OK (no extra screen; money stays read-only) | — |

## WP-02 play and creator tail (for G1, not edited here)

| row | state on this tree |
|---|---|
| PAGE-pages/play/index | Routes wired (release-station Core/PlayExperienceService.swift:220 form activityId/memberId/nodeId matches ApiClubLeadController.java:532; unlock-chapter-receipt GET :275). The old compile note (`.scan/.free` on CYRouteArrivalRequirement in App/PlayTaskSummaryView.swift:180) no longer applies: `.scan` at :165 is `PlayNodeTask.scan`. Matrix still says IN-PROGRESS; needs a G1 compile check. |
| PAGE-subpackageA/pages/myproject/index | Wired: App/PlayCreatorTailViews.swift, Core/PlayCreatorTailFlows.swift; matrix DONE |
| PAGE-pages/club/detail/index | Wired behind ReviewedAreaSwitch.moneyPayments; matrix DONE |
| API-/api/audit/appeal, /appeal/receipt, /guard/reference, /guard/appeal, /guard/appeal/receipt | Core/PlayCreatorTailRoutes.swift:50-78; backend ApiAuditController.java:52/82/95/106/119 (POST/GET match) |
| API-/api/club/lead/release-station, /unlock-chapter-receipt | wired as above |
| API-/api/club-compensation/editions/empty-reason | Core/PlayCreatorTailRoutes.swift:17 POST; ApiClubCompensationController.java:113 |
| API-/api/template/report-receipt | dropped client path (no backend route) — Core/TemplateContentReportContracts.swift:11 |

## Tests added

- Tests/CoreTests/G2WPTailPlatformCodeRetryTests.swift: same requestId resent after a network failure; requestId shape `code_<ms>_<8>`.

## Counts

| verdict | rows |
|---|---|
| OK | 11 (host tip and content landing are also listed under owner decisions because their rows are app-only) |
| BUG (fixed) | 1 |
| PARTIAL | 1 (host tip received list) |
| MISSING / MISSING-PAGE | 0 |
| GATED-owner | 3 |
| BLOCKED-backend | 0 |
| for G1 | 9 (7 WP-06 Roam/stamp pages, U02-04, U06) + the WP-02 list |

## Owner decisions needed

1. `pages/publish/simple/index` and `subpackageMember/couponInfo/couponInfo` were removed from the MP. Keep the app's QuickPublishingView and CouponManagementEditor, or hide them to match the MP?
2. 我的 → app-only rows (host tip settings, host tip, OTA channel code, content landing) have no MP counterpart and are always visible. Keep, hide, or gate them (for example, show the channel-code row only when `platformCodeEnabled` is true, as the MP does)?
3. Host tip received list (`GET /api/host-tip/intent/received`) is served but not shown in the app. Add it to the host-tip screen?
4. Refund progress: the app shows 金额待确认 only on the current stage row; the MP shows it on every unknown row while amounts are incomplete. Keep the app's version or match the MP exactly?
5. Payments, host-tip payment and channel switches stay off; no gate was flipped.

STATUS: DONE - WP-06/08/09 re-verified against MP and backend; 1 bug fixed (兑换码 retry/unknown), 4 owner decisions, Roam/Team/Play rows handed to G1.
