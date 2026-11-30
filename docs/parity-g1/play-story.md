# G1 parity — play-story (故事、角色、主题与背包)

- **Lane:** G1-play-story · branch `parity/g1-play-story` (from `origin/ui/combined-r7`) · draft PR #53
- **MP source of truth:** `XXsocietyee/chengyin` `master`, `chengyinhub-xcx/` (the production snapshot checkout, not `mp-source`)
- **Scope:** `pages/play/utils/*` except the play-shell files (playkit-view, play-hud-overlays, play-route-state, play-stage-pops, look-fx, play-look, play-location-once), plus `subpackageMember/{character,free-explore,orient-score}/index`.
- **Method:** every Chinese literal in each MP file was extracted and searched verbatim in `App/`, `Core/` and all `Resources/*.xcstrings`. Rules, thresholds and API paths were compared by hand.
- **New and changed strings:** most go through `tools/add_parity_g1_play_story_localizations.py` (idempotent; MP-verbatim zh-Hans, each with an English value). Table-specific catalogs were edited in place: `PlayRecovery`, `PlayCreatorTail`, `BundleCommerce` and the `PlayPlayerTeamStatus` fragment. `tools/add_h8_ug_localizations.py` was updated to the same values so a rerun cannot revert them.
- **Gates kept:** no capability or production write was enabled. A row marked **BLOCKED** needs a new live write path or configuration that this lane may not add.

## Rows

| MP file | App file(s) | Done in this lane | Remaining gap (reason) | Status |
|---|---|---|---|---|
| subpackageMember/character/index | CharacterCardReadbackView, CharacterSheetDetailView, Core/CharacterSheetRules | — (already aligned) | `请更新小程序` is phrased as an app update | DONE |
| subpackageMember/orient-score/index | OrientScoreView, OrientScoreReviewSection, Core/OrientScorePresentation | 本局还没结算; 争议提交截止时间 in 成绩争议; 刷新计分; 请填写 1–500 字的理由 | Appeal/dispute submit stays behind the existing review submitter gate | DONE (gated part kept) |
| subpackageMember/utils/orient-score-view.js | Core/OrientScorePresentation, OrientScoreView | ` 分` unit; chooser phases 待开始 / 进行中 / 已完成 / 已放弃 | — | DONE |
| subpackageMember/free-explore/index | FreeExploreBundleLaunchView, Bundle* views, BundleCommerce + FreeExploreBundleLaunch catalogs | Cancel / swap / review copy (商家仍可使用，无需更换, 正在确认取消结果, 使用每月免费取消, 评价结果确认中, 商家公开评价 …) | Reserve form and refund-quote lines still use the app wording; reviews open the merchant's public page rather than the MP inline card; writes are gated | PARTIAL |
| cast-play.js | CastViews, Core/CastCoordinator | Voice failures: server message / 配音暂时生成不了，请稍后再试 / 网络不太好，请再试一次 / 这句暂时放不了 | Name-save and branch-pick failure toasts and rollback: those writes are capability-off, so they can't fail visibly yet | PARTIAL (gated) |
| fe-story-gate.js | FreeExplorationViews, Core/PlayArrivalService | 扫码解锁 on SCAN places; 改用扫码 after a location failure or VISIT_SCAN_REQUIRED; 没有识别到码; 结果待确认，正在核对; 这次没有解锁，可以再试一次 (same review/submit channel, no new write) | Purpose modal 「用一次位置确认你到了这里」 before the first fix (iOS shows the system permission prompt instead) | PARTIAL |
| fe-story-visit.js | FreeExplorationViews, NativeFreeExploreMapView | 「11月17日到访」 China civil day; rejection copy 定位不准，再试一次 / 没有取到定位 / 这里需要扫码 | Fragment title 第 N 个到访 | PARTIAL |
| fe-story-cache.js, fe-story-expired.js | PlayDurableRecovery, FreeExplorationArchiveCards | — | — | DONE |
| story-narration.js | ChapterStoryView mini player | — | Per-paragraph auto-read is not built. The app keeps narrating in the background (P-083, a documented native decision); the MP pauses | PARTIAL |
| story-scene.js | — | — | Mood particle scenes (decorative canvas effect) are not built | PARTIAL |
| story-resume.js | Core/ChapterReadingPosition, ChapterStoryView | Opening gate remembered per run and content version (`gates`) | `openNodeId` / `trails` are not persisted | PARTIAL |
| story-kit-card.js | ChapterStoryView | 延伸任务 row and half sheet (sortId ≥ 100, or legacy chapters with several stops) | Full-screen kit entry cards belong to the kit host | DONE |
| role-card-view.js, arrival-reading.js, evidence-cards.js, pack-skip.js | various | — | — | DONE |
| npc-figure.js | — | — | Low-poly NPC figure (decorative) is not built | PARTIAL |
| chapter-flip-data.js | ChapterStoryView, CYChapterFlip, NR2ChapterFooter, Core/PlayContracts | End card: 用时 · 本章得分 · 站, chapter reward (`rewardText`), 下一站 = next unfinished stop | Opening-gate stats 站 / 距离 / 预计 are not checked | PARTIAL |
| chapter-trail.js | ChapterStoryView | — | Not needed: the app reader stays on the finished chapter until the player continues, so its closing text is read first | DONE |
| lead-chapter-hold.js | ChapterStoryView, PlayLeadBar, Core/PlayExperienceCoordinator | 等待放行 hold screen with 返回地图; member cue 队长放行了「…」/ 队长放行了下一章; unit tests | — | DONE |
| theme-backpack.js | PlayThemeBackpackView, Core/PlayThemeBackpack* | 获得新线索 toast; 本局已结束，仅可领取待领奖励; task and recovery receipts shown | Several recovery/claim error lines keep the app wording. `ZERO_HP_STEPS` (WeChat Run) is WeChat-only | PARTIAL |
| theme-plans.js | PlaySharedPlanLifecycleView, Core/PlaySharedPlanLifecycle | Reason wording (PLAN_WORDING); 还缺线索; 尚无确认; MP modal copy for 改案 / 撤回 / 拒绝全部 / 执行 | — | DONE |
| theme-gameplay.js | Core/PlayThemeGameplay, PlayThemeBackpackView | Reason table; buttons 开始任务 / 打开任务 / 完成任务 / 结算任务 / 开始工具任务 / 打开工具任务 / 使用工具; 本站任务 / 本站工具; proof and charge notes; receipt 任务已结算，本次实际扣除 / 任务已取消，未扣除任何费用 | — | DONE |
| theme-trade.js | PlayTeamBackpackView, Core/PlayTeamBackpack | — | 确认本版本交换 / 取消交换 need TRADE_CONFIRM / TRADE_CANCEL writes. The app trade path is preview-only, with no reviewed write adapter | BLOCKED (new live write) |
| theme-player-ops.js | Core/PlayThemeGameplay | — | Core builds ARRIVAL_ISSUE / MANUAL_SIGN / TEAM_EXIT commands, but nothing sends team commands; a form would need a new live write path | BLOCKED (new live write) |
| theme-rewards.js, theme-command.js | Core/PlayThemeGameplay, PlayRuntimeGap | — | — | DONE |
| theme-look.js | CYThemeLook | — | Route transitions (光圈 / 擦除 / 百叶 / 跃迁 / 风刮 / 调频 / 幕布 / 推近) are not rendered | PARTIAL |
| circle-theme.js | PlayPlayerAndCircleViews | — | The circle page UI (per-theme supply/prompts, CITY_KEYWORDS picker) is in the team-journey lane's scope (pages/play/circle/index) | PARTIAL (other lane) |
| pack-detail.js | FreeExplorationViews | — | Sheen / float / squash motion | PARTIAL |
| orient-lifecycle.js | Core/OrientSession* | — | Unreachable in the MP (mixed in, never called) | DONE (dormant in MP) |
| r5-player-runtime.js | PlaySharedPlanR5HostView | 费用不足，待判定 / 待判定 | — | DONE |
| player-game-module.js | PlayPlayerAndCircleViews | 已保底完成 | — | DONE |
| play-help-panel.js | PlayHelpLadderPanel, NativeGameHintSheet | 提示; unknown free count hidden; 跳过，继续剧情 / 跳过这一关 / 这一关记 0 分; 明细待补; 本机存储不可用，暂不提交 | POOL_TRIM 去掉干扰字 stays behind the existing `poolTrimEnabled` gate | DONE (gate kept) |
| coop-help*.js, puzzle-hint-label.js | PlayTeamBackpackView, NativeGameHintSheet | — | — | DONE |
| playkit-questo.js | PlayKitQuestoViews, Core/PlayKitQuestoContracts | Unnamed clue reads 线索 | Site-relative `/…` images need a configured media origin (MP `getImgUrl` host); the public repo can't ship a production host | BLOCKED (config) |
| playkit-r5-segments.js, advanced-photo-pending.js | PlayAdvancedRuntime | — | The MP's persisted pending-photo journal and its messages (照片尚未准备好 …) are not ported; the app uses its generic advanced-action journal | PARTIAL |
| playkit-steps.js | — | — | Generated copy of pages/playkit/utils (lane playkit-a/c) and not used by pages/play | DONE (N/A) |
| play-accuracy.js | PlayDeviceTaskViews | 定位精度不足 · 可扫码完成; 80 m matches | — | DONE |
| finish-result.js | PlayExperienceView | 本章完成; no result word while the report is unknown | — | DONE |
| finish-medals.js | PlayExperienceView | Medal screen 主题通关 / 探店完成; 获得 N 枚勋章，点或拖动切换; 通关 · 主题徽章 / 主题勋章; topic fallback item | Per-node rank medals (`medalRank` from check-in receipts) are not recorded | PARTIAL |
| play-milestone.js | CityOrientationFinishSummaryView, Core/PlayExperience* | 城市探索 rail from `/api/play/my-completed` (dedupe by topicId, plus this run's topic), tiers 1/5/10/30/100, copy, unit tests | — | DONE |
| play-recommend.js | — | — | Next-discovery card is in the play-shell HUD; scoring also needs `doneAt` (not decoded) | PARTIAL (other lane) |
| play-open-state.js | PlayNodeDetailView, Core/PlayGameplayMode | 营业中 / 即将打烊 / 已打烊 (server first, then hours on the China clock; all-day shows nothing); unit tests | — | DONE |
| play-topbar.js | JourneyNarrativeView | 案件册暂时没有读到 / 奖励暂时没有读到; 已领 / 待领取 / 完成后可领; rows filtered | Reward rows show the stop id (no node names in that view) | PARTIAL |
| play-menu-share.js | PlayExperienceView | Fallback share title 来城瘾，走一段城市探索 | — | DONE |
| game-shell.js | — | — | The app never inserts the placeholder description, so nothing needs filtering | DONE |
| stage-events.js, play-board-view.js | PlayKitIssueReportMenu, PlayCompanionBoardView | 现场换了材料 / 已记录; 已到达结局 / 尚未到达结局 | — | DONE |
| arrival-guard-view.js, guard-appeal.js | PlayRecoveryViews, PlayCreatorTailViews | 本次到达未通过平台核验; MP next-step sentences; 可提交原局守卫申诉 / 申诉已提交，等待处理 / 尚未取得原请求结果，保留原号，不重新提交 | — | DONE |
| sensor-contract.js | quiet/shout kits | — | Threshold sentence 本机阈值 N%（相对满幅振幅，不是分贝）: kit UI belongs to the playkit-c lane | PARTIAL (other lane) |
| arrival-radius.js, run-start-mode.js, journey-check-recovery.js, client-capabilities.js, team-trail.js, play-roadmap.js, play-history.js, play-net-fail.js, lead-ticket-scan.js, route-card.js | various | — | Rules and copy match (native wording where noted earlier) | DONE |
| Helpers without player copy (kit-head, answer-right-moment, play-puzzle-summary, finish-shown, play-trail, station-image, story-tap, story-font, reading-motion, perk-only, life-archive, ticket-wallet-url, merchant-game-assets, route-card-map, sound-prefs, audio-session, album-save, count-roll, dot-qr, keep-numerals, look-colors, poller, play-action-key, chapter-blocks-health, play-run-session, menu-open) | — | — | — | DONE / N/A |

## Tests and checks

- Unit tests were added or updated in OrientScorePresentationTests, PlayThemeBackpackTests, PlayJournalTests (milestone, lead hold, open state), PlayFullStoryH3Tests (gate memory) and RpgGameplayParityTests (MP title and receipt rules).
- Contract checks whose expected copy changed to the MP text: test_play_gameplay_mode_separation (playFree key count), test_play_player_team_status and test_play_location_fidelity.
- `tools/check_scaffold.py` passes, `tools/check_catalog_coverage.py` reports 0 gaps, and the related contract unittests pass. `test_play_experience_contracts` errors on the base branch as well.
- No Swift toolchain was available, so nothing was compiled or run.

STATUS: PARTIAL - copy, states and flows now match the MP on the orient-score, hint, theme-gameplay, plan, backpack, lock-card scan, chapter-end, finish, lead-hold and arrival-guard surfaces; trade/player-op writes and questo site images are BLOCKED; decorative effects (scenes, NPC figure, transitions, pack motion), narration autoplay and a few copy rows remain.
