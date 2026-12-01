# G1-playkit-c · 玩法组件 C 组对齐清单

Source of truth: `XXsocietyee/chengyin` `master` (fa8a9d00, 2026-11-26), `chengyinhub-xcx/pages/playkit/components/`.
App: `ui/combined-r7` → branch `parity/g1-playkit-c`. With `NativeR2Flags.games` on (default), every kit below draws
through `App/NativeR2/Games/` (`NativeGameScreenHost` dispatch). Strings are added by
`tools/add_parity_g1_playkit_c_localizations.py` into `Resources/Localizable.xcstrings`.

Cross-cutting (all kits): every action in the app goes through the frozen action review sheet (`PlayKitScreen.prepare`
→ 请核对…). The MP fires start / submit / skip / draw directly. The review is the app's single write outlet (offline
queue, version guard), so it is kept; recorded as PARTIAL on the kits below where it adds a tap.

Status: DONE = closed on this branch · PARTIAL = some gaps left (listed) · OPEN = not started · N/A = no MP screen.

| ID | MP file | App file(s) | Gap | Status |
|---|---|---|---|---|
| SORT-1 | playkit-sort/index.js:138 `onTapRow` | NativeGameSortKits.swift `nativeSortSection` | tap one row then another to swap; tap again to cancel | DONE |
| SORT-2 | playkit-sort/index.js:70 `lastOrder` | NativeGameSortKits.swift `nativeSortIDs` | passed round reopens in server `lastOrder` | DONE |
| SORT-3 | playkit/index.wxml:256 (no `max-tries`) | NativeGameScreenHost.swift `nativeHUD` | no 还能错 pill for sort | DONE |
| SILENT-1 | playkit-silentorder/index.js:64 `onGiveUp` | NativeGameSortKits.swift `NativeGameSilentOrderClock` | 认输说话 closes straight away, no confirm, no 已停止 state | DONE |
| SILENT-2 | playkit-silentorder/body.wxml:15 | same | one row `已表演 MM:SS` beside 认输说话 | DONE |
| SILENT-3 | playkit-silentorder/index.js:28 observer | same | new `elapsedSeconds` re-seeds the clock | DONE |
| SLOW-1 | playkit-slowtask/body.wxml:8 | NativeGameSortKits.swift `nativeSlowTask` | title drawn twice (header + kit) | DONE |
| SLOW-2 | playkit-slowtask/body.wxml:24 `cy-scratch label=今日进度 threshold=0.4` | same, CYScratchCard | claimed `unlockText` must be scratched | DONE |
| SLOW-3 | same | same | no 已领取。 filler when unlock text is empty | DONE |
| SLOW-4 | play/utils/playkit-view.js:767 | same | missing/negative `daysLeft` = 0 (ready), not "没设置好" | DONE |
| WIN-1 | playkit-timewindow/index.js:62 | NativeMotionReminderViews.swift `NativeTimeWindowHostView` | countdown ticks every second | BLOCKED-backend — owner rule OPT-042b (`test_own_opt042b_countdown_does_not_tick_from_the_device_clock`) forbids a phone-clock tick; the clock shows the server gap (`nextOpenAt − serverNow`), refreshed every 20 s, until the backend pushes a ticking source |
| WIN-2 | play/index.js:8253 `open` → refreshState | same | at 0, refresh state so the real kit appears | DONE — when the server gap reaches 0 the page refreshes the play state (no local opening) |
| WIN-3 | playkit-timewindow/body.wxml | same | title drawn twice | DONE |
| WIN-4 | playkit-timewindow/body.wxml:5 | same | server `glyph` (default 🌙) | DONE |
| WIN-5 | playkit-timewindow/body.wxml:17 | same | 订阅开播提醒 → 已订阅 · 到点会提醒你 from `subscribed` (app uses local notification) | BLOCKED-backend — `subscribed` is a WeChat subscription with no iOS delivery path; `tools/check_native_motion_reminders.py` forbids reading it. iOS offers its local reminder (订阅开播提醒 / 已订阅 · 到点会提醒你) until a native subscribe contract exists |
| WIN-6 | playkit-timewindow/body.wxml | same | clock + after-line shown even without reminder runtime | DONE — clock (—) and 后开播 · 到点提醒我 always shown; a numeric countdown needs the server window (OPT-042b) |
| STEPS-1 | playkit-walk/index.wxml:37 (server `steps` segment opens walk) | NativeMotionReminderViews.swift `NativeStepsHostView` | 跳过这一站 reachable when the step runtime is off | DONE |
| STEPS-2 | playkit-walk/index.js:95,112 | same | 落章 CTA + 走到了 N 步 once reached | DONE — reached: 走到了 N 步 line, sync controls hidden, the shell continue closes |
| STEPS-3 | playkit-walk/index.js:65 | same | CTA 同步步数 / 同步中…; extra review/send steps | BLOCKED-backend — copy aligned (同步步数 / 同步中…); the purpose + review/send steps are the native step contract (App Attest–signed sample, ISSUE_NATIVE_STEP_CHALLENGE → SUBMIT_NATIVE_STEPS, guarded by `check_native_motion_reminders` "two-stage steps review"); there is no WeChat-Run-style server sync on iOS |
| STEPS-4 | — | same | app-only baseline/review copy | DONE — 此 iPhone 的步数 / 服务器基准 / 新增步数 rows and idle headlines removed |
| STEPS-5 | playkit-view.js:166 | same | read-error line on local denial | DONE |
| STEPS-6 | playkit-walk/index.js onSkip | same | skip without confirmation dialog | DONE |
| STEPS-7 | playkit-walk/index.wxml | same | goal 0 still shows LCD/stats | DONE |
| STEPS-8 | playkit-steps (unreachable: `TYPE_OF` maps steps→walk) | — | none | N/A |
| RING-1 | ring-meter | NativeR2/Components/CYRing.swift | segmented vs continuous ring (styling only) | N/A |
| SCR-1 | scratch/index.js:33 default 0.55 | ChoiceKits.swift, PlayKitDecisionProgressViews.swift, CYScratchProgress | dailysign threshold 0.55 (app 0.45) | DONE |
| SCR-2 | scratch/index.js brush 16 | CYScratchCard.swift | brush radius 16 (app 22) | DONE |
| SCR-3 | scratch/index.wxml:13 | CYScratchCard.swift | no visible text on the cover; VO 擦开看看：… | DONE |
| QH-1 | playkit-quiethold/index.js:127-251 | NativeGameSensorKit.swift | one tap: listen 2 s → run → auto submit (app: calibrate / start / submit buttons + review) | DONE — 开始 → 准备中 → 安静中, run starts after calibration and submits by itself; no confirm sheet (`nativeWriteDirect`) |
| QH-2 | playkit-view.js quiethold:submit `attemptId` | PlayKitSensorChallengeView.swift, Core/PlayAdvancedRuntime.swift | submit carries `attemptId` | DONE |
| QH-3 | playkit-quiethold/index.js:248 | NativeGameSensorKit.swift | win line 安静地撑过了 N 秒 | DONE |
| QH-4 | playkit-quiethold/index.js:107 | same | read failure 声音读取失败，请重试或退出 | DONE |
| QH-5 | playkit-quiethold/index.wxml:284 | same | mic denied 需要授权麦克风才能开始 | DONE |
| QH-6 | — | same | app-only purpose / privacy / phase copy | DONE — purpose paragraph, privacy footer, phase headers and 停止 removed for the audio kits |
| QH-7 | playkit-quiethold/index.js:4 | Core/PlayKitChallengeMachines.swift | 500 ms frame gap, no 10-sample minimum | DONE — audio gap 0.5 s with MP `>=` rule, calibration accepts any frames; other sensors keep 0.25 s |
| SH-1 | playkit-shout/index.wxml:258 | NativeGameSensorKit.swift | same flow as QH-1 (开始 / 准备中 / 喊！) | DONE — 开始 → 准备中 → 喊！, same one-tap flow |
| SH-2 | playkit-shout/index.js:218 | same | `attemptId` | DONE |
| SH-3 | playkit-shout/index.js:15 | Localizable `playkit.shout.kicker` | default kicker 喊出来 | DONE |
| SH-4 | playkit-shout/index.wxml:245 | NativeGameSensorKit.swift | 连续喊满 5 秒 (no decimal) | DONE |
| SH-5 | playkit-shout/index.js:93 | same | read failure 声音读取中断，可重试或退出 | DONE |
| SH-6 | playkit-shout/index.js:215 | same | win line 连续喊满 N 秒 | DONE |
| SCAN-1 | playkit-scan/index.js:151 | CameraKits.swift `CameraScanInput` | submit right after the scan | DONE |
| SCAN-2 | playkit-scan/index.wxml:66 | NativeGameScreenHost.swift, CameraKits.swift | OVERLAY default title + 对准这一站的码 | DONE |
| SCAN-3 | playkit-scan/index.wxml:76 | CameraKits.swift | OVERLAY reply shown inline | DONE |
| SCAN-4 | playkit-scan/index.js:117 | PlayKitCameraPresentation.swift | overlay/AR opens on its own | DONE — with camera already allowed the overlay opens by itself after the scan; otherwise the button + purpose dialog (iOS permission rule) |
| SCAN-5 | playkit-scan/ar-gate.js, index.wxml:106 | PlayKitSpatialRevealView.swift | AR copy + 15 s give-up + marker thumbnail | DONE |
| SCAN-6 | playkit-scan/index.wxml:81 | CameraKits.swift | camera failure 相机没开成… copy | DONE — 相机没开成。 + 去设置 (WeChat 扫一扫 has no iOS counterpart; the scan button retries) |
| SCAN-7 | playkit-scan/index.wxml:37 | CameraKits.swift | voice reply duration `N″` | DONE |
| RND-1 | playkit-random/index.wxml:326 | ChanceKits.swift `ChanceRandomKit` | fan deck with 换一张 / 就这张 | DONE |
| RND-2 | playkit-random/index.wxml:312 | same | card detail 这一关 · 回到牌堆 | DONE |
| RND-3 | playkit-random/index.js:81 | same | at least one face-down card when drawCount is 0 | DONE |
| RND-4 | playkit-random/art.js | same | per-card picture | DONE — `CYDrawCardArt` ports `artSvg(i)` |
| QA-1 | playkit-qa/index.js:57 | NativeGameScreenHost.swift `nativeVerdictLabel` | 答对了 / 再想想 / 拍好了 | DONE |
| QA-2 | playkit-qa/index.js:61 | NativeGameScreenHost.swift `nativeWrongReply` | fallback 还不对，再看看题面 | DONE |
| QA-3 | playkit-qa/index.wxml:144 | NativeGameAnswerKits.swift | multi wrong 还不对，可以再选一次。 | DONE |
| QA-4 | playkit-qa/index.js:255,606 | NativeGameAnswerKits.swift `nativeQASubmit` | 确认选择 / 再试一次 labels | DONE |
| QA-5 | playkit-qa/index.js:601 | NativeGameAnswerKits.swift `nativeQATags` | last wrong option marked while open | DONE |
| QA-6 | playkit-qa/index.js:68 | NativeGameScreenHost.swift `nativeHUD` | PICK tries cap = min(maxTries, options−1) | DONE |
| QA-7 | playkit-qa/index.wxml:5 limitSeconds | NativeGameScreenHost.swift | timed round shown | BLOCKED-backend — 限时 label shown; a ticking bar needs a server clock on the payload (`PlayAdvancedRuntime.swift:38`, owner rule OPT-042b) |
| QA-8 | playkit-qa/index.wxml:64-97 | — | evidence table / rules / strike-out | DONE — `NativeQAEvidenceTable` |
| QA-9 | playkit-qa/index.wxml:152 | — | 「X会记住这件事」 remember line | N/A — playkit-view.js:637 always feeds `remember: ''` |
| QA-10 | playkit-qa/index.wxml:151 | NativeGameScreenHost.swift | answerText shown when finished | DONE |
| TYPE-1 | playkit-typein/index.wxml:4 | NativeGameTimedKit.swift | 3-2-1 count-in | DONE |
| TYPE-2 | playkit-typein/index.wxml:53 | same | one button 打完提交; auto-submit at time-out | DONE |
| TYPE-3 | playkit-typein/index.wxml:37 | same | 没打对，再打一次 replaces the goal line | DONE |
| TYPE-4 | playkit-typein | same | goal line integer seconds | DONE |
| TYPE-5 | playkit-typein/index.wxml:41 | Localizable `playkit.type.input` | placeholder 在这里打 | DONE |
| TYPE-6 | playkit-typein/index.wxml:46 | same | pass line 一字不差 | DONE |
| TYPE-7 | playkit-typein/index.wxml:6-37 | same | R5 deadline line, terminal skin | DONE — R5 hint + terminal skin (system keyboard stands in for the drawn keys) |
| REA-1 | playkit-reaction/index.wxml:1 | NativeGameTimedKit.swift | whole stage is the tap target | DONE |
| REA-2 | playkit-reaction/index.js:91-136 | same | phase copy 等 / 点！ / 抢跑 … | DONE |
| REA-3 | playkit-reaction/index.js:160 | same | auto-submit + 最快 N 毫秒 | DONE — last round submits by itself, no confirm sheet |
| REA-4 | playkit-view.js:1220 | Core/PlayKitScreenContracts.swift | `attemptId` | DONE |
| SW-1 | playkit-stopwatch/index.wxml:6 | NativeGameTimedKit.swift | 3-2-1 count-in | DONE |
| SW-2 | playkit-stopwatch/index.js:164 | same | 早/晚 0.123 秒 / 正好命中 | DONE |
| SW-3 | playkit-stopwatch/index.js:35 | same | 优秀 / 达标 tier | DONE |
| SW-4 | playkit-stopwatch/index.wxml:16 | same | 目标 / 误差 labels, 3-decimal seconds | DONE |
| SW-5 | playkit-view.js:996 | same | tries cap from `seg.tries` | DONE |
| SW-6 | playkit-view.js:1229 | Core/PlayKitScreenContracts.swift | `attemptId` | DONE |

## Checks run

- `tools/check_scaffold.py` PASS (incl. typography lint, project equivalence after `tools/generate_project.py` for the
  new `App/DesignSystem/CYDrawCardArt.swift`), `tools/check_design_consistency.py` PASS.
- 256 ContractChecks that reference the changed App/Core files or the string catalog: all OK except 11 that fail
  identically on `ui/combined-r7` (missing `flutter_source` module / merchant & template contracts outside this lane).
- `tools/check_native_motion_reminders.py` and `tools/check_native_enrollment.py` fail on `ui/combined-r7` too
  (3 `nativePlatform.steps.*` fragment strings; enrollment key export rule), unchanged here.
- No Swift toolchain here: Swift tests touched (`PlayKitSensorStationSkipTests`, `NativeGameStopwatchTriesLeftTests`,
  `PlayKitSensorStageTests`) are not run in this environment.

Cross-cutting: this lane's kits (`NativeGameKits.directWriteKinds`: qa, typeIn, reaction, stopwatch, quietHold, shout,
scan, random, sort, slowTask) now write straight from the tap like the MP (`nativeWriteDirect`: same frozen
`model.review` + `performWriteOptIn` → `model.submit`, minus the confirm sheet). Other lanes' kits are unchanged.

STATUS: DONE - every row is DONE, N/A, or BLOCKED-backend with a reason (WIN-1/QA-7 owner rule OPT-042b no device-clock tick; WIN-5 WeChat-only subscription; STEPS-3 native signed step contract); Swift not compiled here.
