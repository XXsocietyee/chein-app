# G1 parity — play-story (故事、角色、主题与背包)

- **Lane:** G1-play-story · branch `parity/g1-play-story` (from `origin/ui/combined-r7`)
- **MP source of truth:** `XXsocietyee/chengyin` `master`, `chengyinhub-xcx/` (the production snapshot checkout, not `mp-source`)
- **Scope:** `pages/play/utils/*` except the play-shell files (playkit-view, play-hud-overlays, play-route-state, play-stage-pops, look-fx, play-look, play-location-once), plus `subpackageMember/{character,free-explore,orient-score}/index`.
- **Method:** every Chinese literal in each MP file was extracted and searched verbatim in `App/`, `Core/` and every `Resources/*.xcstrings`. Rules, thresholds and API paths were compared by hand for the larger files. Every MP API path in scope has an app counterpart.
- **New strings:** `tools/add_parity_g1_play_story_localizations.py` (idempotent; MP-verbatim zh-Hans plus English).
- **Gates kept:** no gated write was enabled. Rows marked *gated* are write flows that the app deliberately keeps preview-only or capability-off (trade confirm/cancel, player operations, cast writes, POOL_TRIM, bundle cancel/reserve/review).

## Fixed in this lane

| Commit | MP reference | Change |
|---|---|---|
| orient-score | `orient-score/index.wxml:42, 87-89, 97`, `index.js:269` | 「本局还没结算」 (nothing extra once settled); 「争议提交截止时间：」 moved into the 成绩争议 card; trailing 「刷新计分」 button; 「请填写 1–500 字的理由」. Test assertion updated for the verbatim copy. |
| help ladder | `play-help.wxml:8, 46`, `play-help-panel.js:7, 19, 258` | Title 「提示」; unknown free count shows nothing; skip row 「跳过，继续剧情」; confirm 「跳过这一关 / 这一关记 0 分 / 跳过」. Applied to both `PlayHelpLadderPanel` and `NativeGameHintSheet`. |
| reason codes | `theme-gameplay.js:43-49`, `theme-plans.js:7-8` | Ported `reasons` + `PLAN_WORDING` (`PlayThemeGameplayReasons`); quest status, trade targets, backpack items and shared-plan rows no longer show raw codes. |
| backpack toast | `theme-backpack.js:160` | A new event in the same session toasts its name or 「获得新线索」 (unit test added). |
| case book / rewards | `play-topbar.js:113, 130, 133-135` | 「案件册暂时没有读到」/「奖励暂时没有读到」; reward states 已领 / 待领取 / 完成后可领; only rows with a reward and status ≠ none. |
| plans / issues / board | `theme-plans.js:24, 29`, `stage-events.js:14, 48`, `play-board-view.js:29` | 「还缺线索：…」, 「尚无确认」; 「现场换了材料」, 「已记录」; 「已到达结局 / 尚未到达结局」. |

## Inventory

| MP file | App file(s) | Gaps | Status |
|---|---|---|---|
| subpackageMember/character/index | CharacterCardReadbackView, CharacterSheetDetailView, Core/CharacterSheetRules | All states, tags, meters, RPG facets and 刷新角色卡 present. Only `请更新小程序` is phrased natively (app update). | DONE |
| subpackageMember/orient-score/index | OrientScoreView, OrientScoreReviewSection, OrientScoreSettlementControls, Core/OrientScorePresentation | Fixed above. Appeal/dispute submit stays behind the existing review submitter gate (「暂未开放」). Modal titles 提交计分申诉 / 提交成绩争议 and the per-entry pending check copy (`该条目已有待处理申诉，请等待复核`, `选一条计分，或填写漏记任务的节点编号`) are not yet in the app form. | PARTIAL |
| subpackageMember/utils/orient-score-view.js | Core/OrientScorePresentation, OrientSessionContracts | ` 分` unit suffix on scores; phase labels 待开始/进行中/已完成/已放弃 vs app 对局进行中/已结束/已取消资格; `城市定向计分尚未启用`, `请从合法的对局记录进入`, `请使用本人账号查看对局` copy. | PARTIAL |
| subpackageMember/free-explore/index | FreeExploreBundleLaunchView, NativeFreeExploreBundleDetailView, BundleCancel*/BundleReview*, Resources/BundleCommerce + FreeExploreBundleLaunch | 33 MP strings not verbatim (e.g. `确认取消预约？`, `使用本月豁免取消预约？`, `商家公开评价`, `查看可退金额`, `暂无可更换的商家`, `请选择之后的日期和时间`). Cancel/reserve/swap/review writes are gated. | PARTIAL (gated) |
| cast-play.js | CastViews, Core/CastCoordinator, CastService | Write-failure toasts (`名字没存上，请换一个再试`, `没选上，请再试一次`, `配音暂时生成不了，请稍后再试`, `这句暂时放不了`, `网络不太好，请再试一次`) and the MP block-on-failure flow. The app is optimistic by design, and its cast writes are capability-off. | PARTIAL (gated) |
| fe-story-gate.js | FreeExplorationViews, Core/PlayArrivalService | A SCAN lock card has no scan action (`PlayArrivalService` excludes `.scan`); purpose/no-location modal (`用一次位置确认你到了这里`, `改用扫码`) and result copy (`没有识别到码`, `扫码失败，请重试`, `结果待确认，正在核对`, `这次没有解锁，可以再试一次`). | PARTIAL |
| fe-story-visit.js | FreeExplorationViews | `M月d日到访` format, `暂时没有解锁` fallback, `第 N 个到访` title. | PARTIAL |
| fe-story-cache.js, fe-story-expired.js | Core/PlayDurableRecovery, FreeExplorationArchiveCards | — | DONE |
| story-narration.js | ChapterStoryView mini player | Per-paragraph auto-read; MP stops narrating in background. | PARTIAL |
| story-scene.js | — | Mood particle scenes not built. | PARTIAL |
| story-resume.js | ChapterStoryView | Per-run gate-seen / openNodeId / trails persistence. | PARTIAL |
| story-kit-card.js | ChapterStoryView | 延伸任务 row (nodes ≥ 100) at the end of the story. | PARTIAL |
| role-card-view.js | JourneyRoleViewSection | — | DONE |
| npc-figure.js | — | Low-poly NPC figure not built. | PARTIAL |
| chapter-flip-data.js | CYChapterFlip, ChapterStoryView | End card lacks 用时, 本章得分, chapter reward; "下一站" should be the first unfinished node. | PARTIAL |
| chapter-trail.js | ChapterStoryView | Hold-for-trailing-text not built. | PARTIAL |
| lead-chapter-hold.js | PlayExperienceCoordinator, PlayLeadBar | Member hold before an unreleased chapter; `队长放行了「…」` cue. | PARTIAL |
| arrival-reading.js | PlayCommandRefusal, PlayExperienceView | — | DONE |
| theme-backpack.js | PlayThemeBackpackView, Core/PlayThemeBackpack* | 获得新线索 fixed. Remaining copy: `请先确认上一条操作`, `请先重试上一条操作`, `暂无可显示的内容`, discard/claim errors. WeChat-run `ZERO_HP_STEPS` is WeChat-only (N/A on iOS). | PARTIAL |
| evidence-cards.js | PlayToolsAndLeadSheetView | — | DONE |
| pack-detail.js | FreeExplorationViews | Sheen/float/squash motion. | PARTIAL |
| pack-skip.js | Core/PlayRunLifecycle (`PlayPackSkipPolicy`) | — | DONE |
| theme-plans.js | PlaySharedPlanLifecycleView, Core/PlaySharedPlanLifecycle | Reasons, 还缺线索, 尚无确认 fixed. Signature lines (`队长已变更，旧意向签名失效…`) and modal copy (:133-134) still differ. | PARTIAL |
| theme-gameplay.js | Core/PlayThemeGameplay | Reasons fixed. Task receipt copy (`任务已结算，本次实际扣除：`, `任务已取消，未扣除任何费用`, `凭证已通过，可结算`) not rendered. | PARTIAL |
| theme-trade.js | PlayTeamBackpackView, Core/PlayTeamBackpack | `确认本版本交换` / `取消交换` buttons and TRADE_CONFIRM/CANCEL: the app's trade path is preview-only ("Never a write"). | BLOCKED (gated) |
| theme-player-ops.js | Core/PlayThemeGameplay | Operation form sheet / exit confirm (`本队退出本局`, `退出不可撤销，已持有物品保留`) not presented; writes gated. | BLOCKED (gated) |
| theme-rewards.js, theme-command.js | Core/PlayThemeGameplay, PlayRuntimeGap | — | DONE |
| theme-look.js | CYThemeLook | Route transitions (光圈 擦除 百叶 跃迁 风刮 调频 幕布 推近) not rendered. | PARTIAL |
| circle-theme.js | PlayPlayerAndCircleViews, Core/PlayerParityBRoutes | Per-theme supply/prompt copy and `CITY_KEYWORDS` picker. | PARTIAL |
| orient-lifecycle.js | Core/OrientSession* | Unreachable in the MP (mixed in, never called). No UI needed. | DONE (dormant in MP) |
| r5-player-runtime.js | PlaySharedPlanR5HostView | `费用不足，待判定`, `原检定结果待确认，请使用原请求核对入口`. | PARTIAL |
| player-game-module.js | PlayPlayerAndCircleViews | Member label `已保底完成`. | PARTIAL |
| play-help-panel.js | PlayHelpLadderPanel, NativeGameHintSheet, Core/PlayHelpLadder | Title/count/skip copy fixed. POOL_TRIM (去掉干扰字) stays behind the existing `poolTrimEnabled` gate; `本机存储不可用，暂不提交`, `明细待补` copy. | PARTIAL |
| coop-help.js, coop-help-methods.js, puzzle-hint-label.js | PlayTeamBackpackView, NativeGameHintSheet | — | DONE |
| playkit-questo.js | PlayKitQuestoViews, Core/PlayKitQuestoContracts | Site-relative `/…` images dropped (https only); clue name fallback `线索`. | PARTIAL |
| playkit-r5-segments.js, playkit-steps.js, advanced-photo-pending.js | advanced-game hosts | Missing copy (`玩法状态已变化，请重进节点`, `请先拍摄或选择照片`, `走起来`, `落章`, photo-pending messages). | PARTIAL |
| play-accuracy.js | PlayDeviceTaskViews | 80 m matches; hint `定位精度不足 · 可扫码完成`. | PARTIAL |
| finish-medals.js, finish-result.js | PlayExperienceView finish screens | `通关 · 主题徽章`, `第 N 名 · 节点奖牌`, `本章完成`. | PARTIAL |
| play-milestone.js | — | Finish milestone rail (tiers 1/5/10/30/100) not built. | PARTIAL |
| play-recommend.js, play-open-state.js | PlayNodeDetailView | Mode-2 next-stop reasons; `即将打烊` state. | PARTIAL |
| play-topbar.js | JourneyNarrativeView | Fixed above. Reward rows still show the node id (no node names in that view). | PARTIAL |
| stage-events.js, play-board-view.js | PlayKitIssueReportMenu, PlayCompanionBoardView | Fixed above. | DONE |
| guard-appeal.js, arrival-guard-view.js | PlayCreatorTailViews, PlayRecoveryViews | Native paraphrases instead of MP next-step lines (`本次到达未通过平台核验` …). | PARTIAL |
| play-menu-share.js, game-shell.js | finish share, node intro | Fallback copy `来城瘾，走一段城市探索`, `走到这里，留意四周——故事就藏在细节里。`. | PARTIAL |
| arrival-radius.js, run-start-mode.js, journey-check-recovery.js, client-capabilities.js, team-trail.js, play-roadmap.js, play-history.js, play-net-fail.js, lead-ticket-scan.js, route-card.js | various | Rules and copy match (native wording where noted). | DONE |
| kit-head, answer-right-moment, play-puzzle-summary, finish-shown, play-trail, station-image, story-tap, story-font, reading-motion, perk-only, life-archive, ticket-wallet-url, merchant-game-assets, route-card-map, sound-prefs, audio-session, album-save, count-roll, dot-qr, keep-numerals, look-colors, poller, play-action-key, chapter-blocks-health, play-run-session, menu-open, sensor-contract | — | Helpers with no player copy (sensor-contract: threshold sentence differs). | DONE / N/A |

## Checks run

`python3 tools/check_scaffold.py` (PASS), `python3 tools/check_catalog_coverage.py` (0 gaps), and unittest contract checks `test_journey_narrative_workflows`, `test_personal_theme_backpack_contract`, `test_global_chrome_domain_contract`, `test_k50_r04_release_crashes`, `test_play_gameplay_mode_separation` (all OK). No Swift toolchain was available, so nothing was compiled or run.

STATUS: PARTIAL - orient-score, help ladder, reason codes, backpack toast, case book/rewards and plan/issue/board copy now match the MP; scan-unlock, chapter end card, finish milestones, story motion and the gated trade/ops/cast/bundle write flows remain.
