# G1 parity — play-story (故事、角色、主题与背包)

- **Lane:** G1-play-story · branch `parity/g1-play-story` (from `origin/ui/combined-r7`) · draft PR #53
- **MP source of truth:** `XXsocietyee/chengyin` `master`, `chengyinhub-xcx/` (the production snapshot checkout, not `mp-source`)
- **Scope:** `pages/play/utils/*` except the play-shell files (playkit-view, play-hud-overlays, play-route-state, play-stage-pops, look-fx, play-look, play-location-once), plus `subpackageMember/{character,free-explore,orient-score}/index`.
- **Method:** every Chinese literal in each MP file was extracted and searched verbatim in `App/`, `Core/` and all `Resources/*.xcstrings`. Rules, thresholds and API paths were compared by hand.
- **New and changed strings:** most go through `tools/add_parity_g1_play_story_localizations.py` (idempotent; MP-verbatim zh-Hans, each with an English value). Table-specific catalogs were edited in place: `PlayRecovery`, `PlayCreatorTail`, `BundleCommerce` and the `PlayPlayerTeamStatus` fragment. `tools/add_h8_ug_localizations.py` was updated to the same values so a rerun cannot revert them.
- **Gates kept:** no capability or production write was enabled. A row marked **BLOCKED** needs a new live write path, a capability that is off, configuration this lane may not add, or a surface owned by another G1 lane.

## Rows

| MP file | App file(s) | Done in this lane | Remaining gap (reason) | Status |
|---|---|---|---|---|
| subpackageMember/character/index | CharacterCardReadbackView, CharacterSheetDetailView, Core/CharacterSheetRules | — (already aligned) | `请更新小程序` is phrased as an app update | DONE |
| subpackageMember/orient-score/index | OrientScoreView, OrientScoreReviewSection, Core/OrientScorePresentation | 本局还没结算; 争议提交截止时间 in 成绩争议; 刷新计分; 请填写 1–500 字的理由 | Appeal/dispute submit stays behind the existing review submitter gate | DONE (gated part kept) |
| subpackageMember/utils/orient-score-view.js | Core/OrientScorePresentation, OrientScoreView | ` 分` unit; chooser phases 待开始 / 进行中 / 已完成 / 已放弃 | — | DONE |
| subpackageMember/free-explore/index | FreeExploreBundleLaunchView, Bundle* views, BundleCommerce + FreeExploreBundleLaunch catalogs | Cancel / swap / review copy (商家仍可使用，无需更换, 正在确认取消结果, 使用每月免费取消, 评价结果确认中, 商家评价 / 商家公开评价 / 填写本次体验（2～1000字）); reserve form, order, refund-hold and after-sale lines match | Cancel / reserve / swap / review writes stay behind their existing capability gates | DONE (gated writes kept) |
| cast-play.js | CastViews, Core/CastCoordinator | Voice: server message / 配音暂时生成不了，请稍后再试 / 网络不太好，请再试一次 / 这句暂时放不了; voice off or none hides the control silently | Name-save and branch-pick failure toasts and rollback: those writes (`.castProfile`, `.castBranch`) are capability-off, so they can never fail visibly | BLOCKED (capability off) |
| fe-story-gate.js | FreeExplorationViews, Core/PlayArrivalService | 扫码解锁 / 改用扫码 on the same review+submit channel; 没有识别到码; 结果待确认，正在核对; 这次没有解锁，可以再试一次; first-visit purpose prompt 用一次位置确认你到了这里 · 确认位置 | — | DONE |
| fe-story-visit.js | FreeExplorationViews, NativeFreeExploreMapView | 「11月17日到访」 (China civil day); 定位不准，再试一次 / 没有取到定位 / 这里需要扫码; story-fragment card 故事碎片 · 第 N 个到访 / 我的第 N 步 · 店名 · 轻触收下 | — | DONE |
| fe-story-cache.js, fe-story-expired.js | PlayDurableRecovery, FreeExplorationArchiveCards | — | — | DONE |
| story-narration.js + sound-prefs.js | ChapterStoryView, PlayBackgroundMusic (PlayStoryNarrator, PlaySoundSettings), Core/ChapterStoryContracts (PlayStoryNarrationQueue, PlaySoundPreferences), NativePlatformAdapters | Paragraph / cap `voice` read once when it scrolls into view, in display order; a new batch preempts; one dedicated player; music ducked while it speaks (theme 0.1, station 0.14, chapter music clip 0.3), never paused; background stops with no resume; 旁白 off still marks lines read; two independent switches 背景音乐 / 旁白 stored per account, music seeded from the legacy keys; unit tests | — | DONE |
| story-scene.js | ChapterStoryView, CYChapterFlip (NR2StorySceneLayer), Core PlayStoryScene | Particle scenes from the SC table (city / hush / grown / afternoon / office, dream → awake), ~1.5 s cross-fade, Canvas + TimelineView; still under Reduce Motion; unit test | — | DONE |
| story-resume.js | Core/ChapterReadingPosition, ChapterStoryView | Reading position and opening gate (`gates`) per run and content version | `openNodeId`: the app keeps the open game inline in the reader and resumes at the saved paragraph; `trails` belongs to chapter-trail (not needed, see below) | DONE |
| story-kit-card.js | ChapterStoryView | 延伸任务 row and half sheet (sortId ≥ 100, or legacy chapters with several stops) | Full-screen kit entry cards belong to the kit host | DONE |
| role-card-view.js, arrival-reading.js, evidence-cards.js, pack-skip.js | various | — | — | DONE |
| npc-figure.js | ShopNPCView, CYChapterFlip (CYNPCFigure), Core PlayNPCFigure | Code-generated low-poly figure (head/torso/shoulders/neck/arms), Y-rotation, weak perspective, back-face culling, painter sort, one light; opaque grey 28–114 with 0.4 pt seam cover; breathing ±5 pt; drag to turn ±38°; still under Reduce Motion; unit test | — | DONE |
| chapter-flip-data.js | ChapterStoryView, CYChapterFlip, NR2ChapterFooter, NR2ChapterOpener, Core/PlayContracts | End card 用时 · 本章得分 · 站, chapter reward, 下一站 = next unfinished stop; opener 站 / 距离 (`totalMileage` km) / 预计 (`totalTime`, 分) | — | DONE |
| chapter-trail.js | ChapterStoryView | — | Not needed: the app reader stays on the finished chapter until the player continues, so its closing text is read first | DONE |
| lead-chapter-hold.js | ChapterStoryView, PlayLeadBar, Core/PlayExperienceCoordinator | 等待放行 hold screen with 返回地图; member cue 队长放行了「…」/ 队长放行了下一章; unit tests | — | DONE |
| theme-backpack.js | PlayThemeBackpackView, Core/PlayThemeBackpack* | 获得新线索; 本局已结束，仅可领取待领奖励; 请先确认上一条操作; 操作结果待确认，请勿重复提交; 暂无可显示的内容; task and recovery receipts | Review-sheet lines for use/discard keep the app wording (no MP equivalent for that sheet). `ZERO_HP_STEPS` uses WeChat Run, which iOS does not have | DONE (WeChat-only part N/A) |
| theme-plans.js | PlaySharedPlanLifecycleView, Core/PlaySharedPlanLifecycle | Reason wording (PLAN_WORDING); 还缺线索; 尚无确认; MP modal copy for 改案 / 撤回 / 拒绝全部 / 执行 | — | DONE |
| theme-gameplay.js | Core/PlayThemeGameplay, PlayThemeBackpackView | Reason table; buttons 开始任务 / 打开任务 / 完成任务 / 结算任务 / 开始工具任务 / 打开工具任务 / 使用工具; 本站任务 / 本站工具; proof and charge notes; receipt 任务已结算，本次实际扣除 / 任务已取消，未扣除任何费用 | — | DONE |
| theme-trade.js | PlayTeamBackpackView, Core/PlayTeamBackpack | — | 确认本版本交换 / 取消交换 need TRADE_CONFIRM / TRADE_CANCEL writes. The app trade path is preview-only, with no reviewed write adapter | BLOCKED (new live write) |
| theme-player-ops.js | Core/PlayThemeGameplay | — | Core builds ARRIVAL_ISSUE / MANUAL_SIGN / TEAM_EXIT commands, but nothing sends team commands; a form would need a new live write path | BLOCKED (new live write) |
| theme-rewards.js, theme-command.js | Core/PlayThemeGameplay, PlayRuntimeGap | — | — | DONE |
| theme-look.js | ChapterStoryView, CYChapterFlip (CYLookTransition), Core/CloudB3Readers | `transition` read from look_json (AUTO → 星尘 IRIS / 纸本 PAGE / 末世 GUST / 夜城 SURGE); 14 kinds drawn natively; open = reveal, chapter change = cover → swap → reveal, ≤350 ms; none under Reduce Motion; unit test | — | DONE |
| circle-theme.js | PlayPlayerAndCircleViews | — | The circle page (pages/play/circle/index) and its per-theme supply/prompt and CITY_KEYWORDS picker are in the team-journey lane's brief | BLOCKED (other lane: team-journey) |
| pack-detail.js | FreeExplorationViews, CYChapterFlip (CYPackLiveDetail, CYPackSquashButtonStyle) | 3 s diagonal sheen, ±6 pt / 3 s float, press squash 0.96 → 1.04 → 1; off under Reduce Motion and while the pack tears | — | DONE |
| orient-lifecycle.js | Core/OrientSession* | — | Unreachable in the MP (mixed in, never called) | DONE (dormant in MP) |
| r5-player-runtime.js | PlaySharedPlanR5HostView | 费用不足，待判定 / 待判定 | — | DONE |
| player-game-module.js | PlayPlayerAndCircleViews | 已保底完成 | — | DONE |
| play-help-panel.js | PlayHelpLadderPanel, NativeGameHintSheet | 提示; unknown free count hidden; 跳过，继续剧情 / 跳过这一关 / 这一关记 0 分; 明细待补; 本机存储不可用，暂不提交 | POOL_TRIM 去掉干扰字 stays behind the existing `poolTrimEnabled` gate | DONE (gate kept) |
| coop-help*.js, puzzle-hint-label.js | PlayTeamBackpackView, NativeGameHintSheet | — | — | DONE |
| playkit-questo.js | PlayKitQuestoViews, Core/PlayKitQuestoContracts | Unnamed clue reads 线索 | Site-relative `/…` images need a configured media origin (MP `getImgUrl` host); the public repo can't ship a production host | BLOCKED (config) |
| playkit-r5-segments.js, advanced-photo-pending.js | PlayAdvancedRuntime, PlayKitAlbumView | — | Used only by the advanced-game album kit (`playkit-album` component, lane playkit-a). Its photo journal and messages are that lane's | BLOCKED (other lane: playkit-a) |
| playkit-steps.js | — | — | Identical copy of pages/playkit/utils (lane playkit-a/c); not used by pages/play | DONE (N/A) |
| play-accuracy.js | PlayDeviceTaskViews | 定位精度不足 · 可扫码完成; 80 m matches | — | DONE |
| finish-result.js | PlayExperienceView | 本章完成; no result word while the report is unknown | — | DONE |
| finish-medals.js | PlayExperienceView, Core/PlayExperienceCoordinator | 主题通关 / 探店完成; 获得 N 枚勋章，点或拖动切换; 通关 · 主题徽章 / 主题勋章; rank medals from receipt `medalRank` 「第 N 名 · 节点奖牌」 (专属徽章); topic fallback item | — | DONE |
| play-milestone.js | CityOrientationFinishSummaryView, Core/PlayExperience* | 城市探索 rail from `/api/play/my-completed` (dedupe by topicId, plus this run's topic), tiers 1/5/10/30/100, copy, unit tests | — | DONE |
| play-recommend.js | — | — | The next-discovery card lives in the play-shell HUD (index.wxml story-map__card, lane play-shell); scoring also needs `doneAt`, which /api/play/nodes is not decoded with in this lane | BLOCKED (other lane: play-shell) |
| play-open-state.js | PlayNodeDetailView, Core/PlayGameplayMode | 营业中 / 即将打烊 / 已打烊 (server first, then hours on the China clock; all-day shows nothing); unit tests | — | DONE |
| play-topbar.js | JourneyNarrativeView | 案件册暂时没有读到 / 奖励暂时没有读到; 已领 / 待领取 / 完成后可领; rows filtered; rows named from the page's nodes | — | DONE |
| play-menu-share.js | PlayExperienceView | Fallback share title 来城瘾，走一段城市探索 | — | DONE |
| game-shell.js | — | — | The app never inserts the placeholder description, so nothing needs filtering | DONE |
| stage-events.js, play-board-view.js | PlayKitIssueReportMenu, PlayCompanionBoardView | 现场换了材料 / 已记录; 已到达结局 / 尚未到达结局 | — | DONE |
| arrival-guard-view.js, guard-appeal.js | PlayRecoveryViews, PlayCreatorTailViews | 本次到达未通过平台核验; MP next-step sentences; 可提交原局守卫申诉 / 申诉已提交，等待处理 / 尚未取得原请求结果，保留原号，不重新提交 | — | DONE |
| sensor-contract.js | quiet/shout kits | — | Identical copy of pages/playkit/utils (lane playkit-a); the threshold sentence is shown by the quiet/shout kits (lane playkit-c) | BLOCKED (other lane: playkit-a/c) |
| arrival-radius.js, run-start-mode.js, journey-check-recovery.js, client-capabilities.js, team-trail.js, play-roadmap.js, play-history.js, play-net-fail.js, lead-ticket-scan.js, route-card.js | various | — | Rules and copy match (native wording where noted earlier) | DONE |
| Helpers without player copy (kit-head, answer-right-moment, play-puzzle-summary, finish-shown, play-trail, station-image, story-tap, story-font, reading-motion, perk-only, life-archive, ticket-wallet-url, merchant-game-assets, route-card-map, sound-prefs, audio-session, album-save, count-roll, dot-qr, keep-numerals, look-colors, poller, play-action-key, chapter-blocks-health, play-run-session, menu-open) | — | — | — | DONE / N/A |

## Tests and checks

- Unit tests added or updated:
  - OrientScorePresentationTests.
  - PlayThemeBackpackTests.
  - PlayJournalTests: milestone, lead hold, open state.
  - PlayFullStoryH3Tests: gate memory, narration queue, sound preferences, voice parsing, story scene, NPC figure, theme transition.
  - RpgGameplayParityTests: MP title and receipt rules.
- Contract checks whose expected copy or counts changed to the MP text: test_play_gameplay_mode_separation (playFree key count 66 → 74), test_play_player_team_status, test_play_location_fidelity.
- `tools/check_scaffold.py` passes, `tools/check_catalog_coverage.py` reports 0 gaps, and the related contract unittests pass.
- `test_play_experience_contracts` errors on the base branch as well.
- `check_shop_npc.py` needs the absent `../app-audit` checkout.
- No Swift toolchain was available, so nothing was compiled or run.

## Wave2 delta rows (MP `feature/wave2-integrated-1130`; specs: parity/g3-mp-delta 「FOR G4」, parity/g3-content-render items 1, 7, 8)

| MP source | App file(s) | Done in this lane | Remaining gap (reason) | Status |
|---|---|---|---|---|
| play-help.wxml:27-36, play-help-panel.js:42-72, 204-281 (hint charge ritual, `hintChallenge`) | Core/PlayHelpLadder (PlayHintChallenge, PlayHintCharge), PlayHelpLadderPanel (PlayHintChargeSection, PlayHintShakeMonitor), NativeGameHintSheet | `hintChallenge` decoded at the root and per layer; targetTaps = min(12, floor(target ‖ targetTaps)) else 6; every free first unlock charges first (orb tap or shake ≥ 1.85 g, ≥ 260 ms apart), light haptic per charge and medium at 100 %, then the existing `use`; paid rows keep the points confirm; copy 充能解锁提示 · {类型} / {prompt} or 摇一摇手机或轻点光球 N 次充能 / 取消 / 轻点信号球充能，当前进度 N%; unit tests | Kit-level `advancedConfig.hintChallenge` fallback belongs to the kit host (G5-kits) | DONE |
| story-narration.js (8234bf29): `line` voice, `pause` keeps the queue, `resume`, `playClip` | Core PlayStoryNarrationQueue, PlayStoryNarrator, ChapterStoryView | 台词 blocks carry `voice`; background `pause` keeps the current line and the queue (player paused in place); back within 60 s with the flow uncovered resumes the same line (index.js:889-893), otherwise stops; a new reveal clears the paused line; `playClip`; unit tests | — | DONE |
| content-render item 1: story blocks text/line/cap/node | Core ChapterStoryProjection, ChapterStoryView, NR2StoryReaderParts | Every `cap:open` leads the flow as paragraphs; `cap:end` closes it only when the flow was read to the end; `voice` on text/line/cap (first paragraph); `line` no longer cut at 300 characters; `node` never renders as a paragraph; role lines lose the in-text avatar and put the name small in the left margin (the cast card keeps the avatar); opener and end card no longer repeat the caps | The app keeps its existing 「去玩这一站」 link for an unfinished stop without an inline kit (content-render calls this a product call) | DONE |
| content-render item 7: `[手写]` (story-font.js) | Core ChapterStoryHand, NR2NarrationText, NR2RoleLineRow, ChapterStoryView | The marker is never shown; marker-only paragraphs are dropped; per paragraph in text, cap and line; the flag sets the hand face (`LongCang-Regular`), same size and spacing, falling back to the system face | The Long Cang font file is not in the repo: the MP downloads it from its production OSS host, which this public repo may not carry. Until the font is bundled, iOS shows the system fallback, which is what the MP also shows when its font load fails | DONE (font asset BLOCKED-config) |
| content-render item 8: look_json styles on the story surfaces | DesignSystem CYThemeLook, CYStoryFont, Core/CloudB3Readers, ChapterStoryView | The story reader takes the route look (background, ink, accent, colour scheme); unknown style → STARDUST; `storyFont` HAND/SONG/KAI/HEI/BOLD (default HAND) on story paragraphs; `transition` (see theme-look row); palette table updated (BLUE slot → pine green, paper light mute), 蓝 → 绿 | Reading the server key `look` (not only `look_json`) is the G3 content-render Core fix on its own branch; map style per look (8c) is the play-shell map | DONE (depends on the G3 `look` key fix) |

STATUS: DONE - every play-story row, including the wave2 delta rows (hint charge, 台词 voice + pause/resume, content-render 1/7/8), matches the MP or is BLOCKED with a concrete reason: trade confirm/cancel and player ops (new live write), cast save failures (capability off), questo site images and the Long Cang font file (config / production host), circle / recommend / sensor / album rows (owned by team-journey, play-shell and playkit lanes); reading the server `look` key is the G3 content-render Core fix.
