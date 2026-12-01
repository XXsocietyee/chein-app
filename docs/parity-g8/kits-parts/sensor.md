## Sensor group (G8-kits · sensor)

MP truth: `chengyinhub-xcx/pages/playkit/components/<name>/index.{wxml,wxss,js}` (feature/wave2-integrated-1130); page
mapping `pages/play/utils/playkit-view.js` (PV). App drawing path (`NativeR2Flags.games` on): `NativeGameScreenHost.nativeControls`
→ `NativeGameSensorKit` (S = `App/NativeR2/Games/NativeGameSensorKit.swift`), `NativeGameTimedKit`
(T = `App/NativeR2/Games/NativeGameTimedKit.swift`), `NativeStepsHostView` / `NativeTimeWindowHostView`
(M = `App/NativeMotionReminderViews.swift`), `nativeSlowTask` (K = `App/NativeR2/Games/NativeGameSortKits.swift`).
Core: `Core/PlayKitChallengeMachines.swift` (ball, quiet), `Core/PlayKitAdditionalSensorMachines.swift` (compass, shout).
Colours the kits paint themselves: `App/DesignSystem/CYSensorKitPalette.swift` (P). Verdict line under 通过:
`NativeGameVerdictLine` in `App/NativeR2/Games/NativeGameShell.swift` (H). Stage frame (退出, 第N站, 限时 bar, verdict
overlay, count-in, calibrate) and the skin colours are the lead's: "shell — see lead section".
Legacy `PlayKitSensorChallengeView` / `PlayKitTimedChallengeView` / `PlayKitDecisionProgressViews` are only the flag-off
fallback (the ball board proportions were kept in step there).

### playkit-ballshake
App: S:189-300 (`ballBoard`, `ballField`, `edgeGlow`), S:522+ (`primaryAction`), Core `PlayKitBallRun`.

| MP | App | verdict |
|---|---|---|
| stage `calibrate-label` 拿成你打算玩的姿势, 1200 ms (index.wxml:6) | `NativeSensorCalibrationView` S:796 | SAME (shell calibrate, lead) |
| `g-kicker {{kicker}}` = `seg.kicker \|\| ''` (wxml:20, PV:983) | S:122 server kicker only; the old 撞够 N 次 stand-in removed | FIX fixed |
| figure `{hits}/ {goal} 次` / `{progress}/ {goal} 次（本队）` (wxml:21-22) | S:191-199 `bigValue` + VoiceOver n of N | SAME |
| 本次撞击 N · 提交后计入全队进度 (wxml:23) | S:194 | SAME |
| disabledReason / 挑战次数已用完 (wxml:24) | S:201-205 | SAME |
| `{{seconds}} 秒内撞满` (wxml:25, raw number) | S:207 `plain()`; was rounded to whole seconds and placed above the figure | FIX fixed |
| `bl__notice` 本次已中断… / 动作读取已中断… / 当前无法读取手机动作… (js:180,193,258) hidden while the challenge is closed | S:219-223 `issueKey` | SAME (order fixed with the row above) |
| 这一站已跳过 (wxml:27) | S:224 | SAME |
| 跳过这一站 when `canSkip && !skipped && !running` (wxml:31) | S:109 `showsSkip` (server `canSkip`) | NATIVE-EQUIVALENT (plain list button) |
| button 开始 / 免费重试 / 撞！ greyed while running / 正在确认… (wxml:37-40), aria 开始弹球 | S:560-585: 撞！ disabled while running, 正在确认… for a team run awaiting the result, aria 开始弹球 | FIX fixed (was hidden while running; no 正在确认…; no aria) |
| 提交本次撞击 for a shared run (wxml:35) | S:569 | SAME |
| field: `--pk-embed-soft` (white 5 %) over `--pk-embed-bg` #0a0a0b, 1 px white 14 % edge, radius lg (wxss:47-52,154-157) | S:239-275, P `field`; look bg / ink@0.1 in a theme | FIX fixed (was `.quaternary` fill) |
| ball flat `--pk-embed-ink` (#fff) (wxss:88-95) | S:266 look ink or white | FIX fixed (was tint) |
| field 750 × 1000 rpx (3:4), ball radius 26 rpx of 750, start (w/2, 0.35 h) (js:18-19,224,252) | Core `PlayKitBallRun.width/height/radius/startY` (300 × 400, r 10.4, y 140) | FIX fixed (was 300 × 420, r 13, y = h/2) |
| trail: 4 dots white .16 at opacity .14 → .035 (wxml:15, js:310-312) | S:258-263 + `onChange(of: stage.ball)` | FIX fixed (missing) |
| wall hit: soft gradient from the touched edge, fades .42 s; reduced → held at .5 (wxss:106-131) | S:248-256 `edgeGlow` + keyframes; Core `lastEdge` | FIX fixed (missing) |
| shake = 开始 while idle; shake while running = kick + haptic (js:117-152) | S:84-88 `cyOnShake`; Core `kickIfShaken` | SAME |
| light haptic per hit (js:316) | S:166 | SAME |
| timed 3-2-1 count-in (stage) | S autoAdvance `.ready` | SAME (shell count-in, lead) |
| 限时 bar (`limit-seconds`) | S:209-216 Gauge while running | NATIVE-EQUIVALENT (native `Gauge`; stage bar itself is the lead's) |
| `stage.win('撞满了')` / fail (js:340) | H `.ballShake` (lead) | SAME (shell) |
| `submit {hits, attemptId(fresh)}` auto on goal / time / team submit (js:327-346) | S autoAdvance `.measured` | SAME |
| — | purpose paragraph, phase header 进行中…, 停止 button | FIX fixed (removed: not in MP; 退出 ends a run) |

SAME 12 · NATIVE-EQUIVALENT 2 · FIX fixed 10 · FIX blocked 0

### playkit-compass
App: S:374-460 (`compassBoard`, `compassStatus`), S:696 `NativeCompassDial`, Core `PlayKitCompassRun`.

| MP | App | verdict |
|---|---|---|
| kicker `seg.kicker \|\| ''` (wxml:5, PV:1004) | S:122 | SAME |
| dial: rose turns with heading, 72 ticks / 12 labels, 北 red (#ff6b6b), lubber line, zone bars ±tol green #3ecf8e, arrow red → green in zone, hub (wxml:10-29, wxss) | S:696-790; tone / zone / north now `NativeSensorTone` | FIX fixed (system red/green, zone at 60 % opacity) |
| hold ring `cy-ring-meter` 60 segments, success (wxml:12) | S dial `trim` ring in green | NATIVE-EQUIVALENT (one stroked arc, same fill) |
| heading figure `{heading}°`, green when aligned (wxml:32) | S:378-386 | FIX fixed (colour) |
| 对准了，再保持 N 秒 (wxml:33, green, heavy) | S:424-427 | FIX fixed (was a Label with icon) |
| 这台设备还没报出方向，再试一次或先退出 (wxml:34) | S:428-429 (in the status chain, not a separate section) | FIX fixed (order) |
| 这次的方向交上去了 (wxml:35) | S:430-432 | SAME |
| 这一站已跳过 / 你已经对准过这个方向了 (wxml:36-37) | S:433-436 | FIX fixed (skipped line was in the kicker block) |
| 把红箭头转到顶上的白线 / 往右转 N° (wxml:39, js:62-65) | S:440-446 | SAME |
| 提示 + hint chip (white 7 %) (wxml:40) | S:447-454 | FIX fixed (chip background) |
| 方向有点飘… #f5b95f (wxml:42) | S:388-390 | FIX fixed (colour) |
| drift after 20 s: 磁场不稳定？可跳过此站 / 可稍后重试或退出 + 跳过此站, readfail {drift} (wxml:43-48, js:317-321,387-393) | S:391-405, S:79-82; Core `driftHint`, `driftAfter` | FIX fixed (missing) |
| 已对准 outlined capsule, aria 已经对准过 (wxml:50-52) | S:406-413 | FIX fixed (style + aria) |
| 跳过这一站 (wxml:54) | S:109 | NATIVE-EQUIVALENT |
| 找个能站稳的地方再开始 (wxml:59) | S:415-417 | SAME |
| rewardNote XP_BADGE_ONLY (wxml:60) | S:418 | SAME |
| 开始, aria 开始罗盘指向 (wxml:63-65) | S primaryAction | FIX fixed (aria) |
| EMA smoothing 0.35, snap ≥ 45° (js:52-59) | Core `smooth` | FIX fixed (missing) |
| 350 ms grace inside 2 × tol (js:246-261,313-316) | Core `ingest` | FIX fixed (cleared at once) |
| hold counted only from measured sample pairs, ≥ 2 frames, finish only aligned (js:247-250,329,357) | Core `ingest` | SAME |
| first frame 3 s / frame gap 0.5 s (js:20-21) | Core continuity | SAME |
| `stage.win('对准了，保持了 N 秒')` (js:368) | H `.compass` | FIX fixed (verdict line) |
| submit `{bearing, attemptId(fresh)}`; START_CHALLENGE at run (js:291-292,370) | S autoAdvance | SAME |
| toast 方向读取失败，请重试或退出 (js:192) | inline 这台设备还没报出方向… line | NATIVE-EQUIVALENT (no toast on iOS; the line stays) |
| — | purpose paragraph, phase header, 停止 button, 这一次被打断了 line on 退出 | FIX fixed (removed) |

SAME 9 · NATIVE-EQUIVALENT 3 · FIX fixed 16 · FIX blocked 0

### playkit-quiethold
App: S:303-340 (`quietBoard`), Core `PlayKitQuietRun`, utils `play-audio-level.js` (thresholds) = Core `ingest`.

| MP | App | verdict |
|---|---|---|
| calibrate 先听一下这儿有多吵, 2000 ms (wxml:3) | `NativeSensorCalibrationView` | SAME (shell, lead) |
| own dark card `linear-gradient(#0d1512,#050a08)`, mid / hot gradients (wxss:45-48) | S:331-335, P `quietGround` | FIX fixed (missing) |
| kicker `seg.kicker \|\| ''`, ink #e8f0ea .68 (wxml:9) | S:318-321 | FIX fixed (别出声 stand-in removed; colour) |
| figure seconds left, green #3ecf8e / #d9a327 / #e0464c by band, green before the run, .4 while listening (wxml:10, wxss:78-89) | S:322-324 | FIX fixed (was primary outside the run, system colours) |
| no unit under the figure | S `audioFigure` (VoiceOver label only) | FIX fixed (剩余秒数 removed from screen) |
| sub (wxml:11), rewardNote (wxml:12) | S:325-326 | SAME |
| 需要授权麦克风才能开始 (wxml:14) | S permissionView (+ Open Settings) | NATIVE-EQUIVALENT |
| 这一站已跳过 / 跳过这一站 (wxml:15-17) | S:330, S:109 | SAME |
| button 开始 / 准备中 / 安静中; 开始 again after a run; aria 开始安静挑战 (wxml:20-23, js:132) | S:527-547 | FIX fixed (was 提交 after a run; aria) |
| toast 声音读取失败，请重试或退出 (js:108) | S:327-329 inline | NATIVE-EQUIVALENT |
| — | 有声音响起来了，这一次到此为止。 line | FIX fixed (removed: not MP copy; the band turns red and the shell says 失败) |
| thresholds: 80th pct + .06 clamped .12….5, hot = mid + .09 ≤ .72; frame gap 500 ms (play-audio-level.js) | Core `PlayKitQuietRun.ingest` | SAME |
| `stage.win('安静地撑过了 N 秒')` (js:249) | H `.quietHold` | FIX fixed (verdict line; inline win removed) |
| submit heldSeconds (`Math.round` s) + attemptId (js:244-252) | Core `reviewDetail` (exact seconds → heldMs once) | NATIVE-EQUIVALENT (sub-second precision; the server judges ≥ target either way) |

SAME 4 · NATIVE-EQUIVALENT 3 · FIX fixed 7 · FIX blocked 0

### playkit-shout
App: S:346-372 (`shoutBoard`), Core `PlayKitShoutRun`.

| MP | App | verdict |
|---|---|---|
| kicker `seg.kicker \|\| ''` (wxml:9) | S:122 | FIX fixed (喊出来 stand-in removed) |
| figure seconds left, neutral; green #3ecf8e while loud (wxss:82-89) | S:349-350 | FIX fixed (was red) |
| one line 再大声一点 / 就是这样，别停 / 连续喊满 N 秒 (wxml:11) | S:351-359 plain secondary | FIX fixed (was red headline + check label) |
| rewardNote (wxml:12) | S:361 | SAME |
| 别对着人喊，嗓子不舒服就停 when not running (wxml:14) | S:362-364 | SAME |
| 需要授权麦克风才能开始 (wxml:16) | permissionView | NATIVE-EQUIVALENT |
| 这一站已跳过 / 跳过这一站 (wxml:17-19) | S:368, S:109 | SAME |
| 准备中 / 喊！ / 开始, aria 开始喊一嗓子 (wxml:22-25) | S primaryAction | FIX fixed (开始 after a run; aria) |
| hold resets when not loud; frame gap 500 ms (js:150-162) | Core `PlayKitShoutRun.ingest` | SAME |
| `stage.win('连续喊满 N 秒')` (js:217) | H `.shout` | FIX fixed |
| card bg `--pk-card-bg` (transparent inline) | shell skin | SAME (shell skin, lead) |

SAME 5 · NATIVE-EQUIVALENT 1 · FIX fixed 5 · FIX blocked 0

### playkit-reaction
App: T:305-355 (`reactionSections`), T:449 `reactionFigure`, Core `PlayKitReactionRun`.

| MP | App | verdict |
|---|---|---|
| whole stage is the tap target (wxml:4) | T:307 plain button over the stage | SAME |
| stage colour red #c5372f (idle / wait), green #22c55e, early #1b1b22, done #0f172a; white text (wxss:6-42) | T:330, P `CYReactionPalette` | FIX fixed (was gray / green / orange / accent bordered button) |
| kicker on the stage `seg.kicker \|\| ''` (wxml:7) | T:310-315 | FIX fixed (was a section header with 变绿就点 stand-in) |
| big 等 / 点！ / 抢跑 / ms; 毫秒; sub per phase (wxml:8-10, js:64-156) | T:449 | SAME |
| aria 等待变色… / 现在点 / sub (wxml:6) | T reactionAccessibilityLabel | SAME |
| no round dots / rows (wxss comment) | rows 轮数 / 目标反应时间, per-round list, result card removed | FIX fixed |
| random wait 1.4–4.2 s, < 120 ms = 抢跑 (js:12-14) | Core | SAME |
| START_CHALLENGE on first arm; submit after last round (js:104,163) | T start / `submitReaction` | SAME |
| `stage.win('最快 N 毫秒')` (js:160) | H `.reaction` (server `bestMs`) | FIX fixed |
| — | footer 本机测量读数… , 放弃这次 button | FIX fixed (removed) |

SAME 6 · NATIVE-EQUIVALENT 0 · FIX fixed 5 · FIX blocked 0

### playkit-stopwatch
App: T:116-160 (intro rows), T:220-300 (run), T:389 result, Core `PlayKitTimingRun`.

| MP | App | verdict |
|---|---|---|
| skin glass (wxml:6) | shell | SAME (shell skin, lead) |
| eyebrow `kicker \|\| 精准停表` (js:90) | T section header | SAME |
| 目标 10.000 秒 / 误差 ±0.300 秒 / rewardNote / 开始 (wxml:13-27) | T:133-152 LabeledContent rows | NATIVE-EQUIVALENT (list rows) |
| 3-2-1 count-in (wxml:6 count-in) | T runCountIn | SAME (lead) |
| chip 第 N 局 / 没停准 #c2412d (wxml:40-41) | T:220-233 | FIX fixed (colour) |
| hidden figure `—— · ——` after 1 s (wxml:44) | T:674 | FIX fixed (was —.—) |
| pill 目标 X 秒 · 允许差 ±Y 秒 on the run screen (wxml:45) | T:268-276 | FIX fixed (only after the stop) |
| cap 1 秒后数字会藏起来 / 凭感觉，点屏幕停 (js:17-18) | T cap + key | FIX fixed (copy said 点停止) |
| whole stage stops (wxml:32), aria 点屏幕任意处停 | T:290-295 tap + accessibility action/hint; bottom 停止 stays | FIX fixed (missing) |
| bottom bar clock mm:ss.xx masked ––:––.–– + 暂停 / 继续 (wxml:60-71) | T:277-283 + pause button | FIX fixed (clock missing) |
| 已暂停 (wxml:36) | T cap | SAME |
| over: deviation + 还有 N 次机会 + 再来一局 (wxml:46-58) | T:389-412, primaryAction | SAME |
| > target + 30 s → silent reset (js:130) | T ticker | FIX fixed (本次尝试已到达时限 line removed) |
| `stage.win(tier · detail)` (js:185) | H `.stopwatch`: tier (+ 正好命中) | FIX blocked (early / late word: the server keeps only `lastDiffMs` = abs value, and the line must be server-derived) |
| — | footer 本机测量读数…, 这一次被打断了, 放弃这次 | FIX fixed (removed) |

SAME 5 · NATIVE-EQUIVALENT 1 · FIX fixed 8 · FIX blocked 1

### playkit-countdown
App: `NativeCountdownOil` T:779, T:233-240.

| MP | App | verdict |
|---|---|---|
| white face, black oil draining with time (wxml:5-10, wxss:16-40) | `NativeCountdownOil`, P `CYCountdownPalette` | FIX fixed (was a plain ProgressView) |
| wave layers on the oil (wxml:8-9) | none | NATIVE-EQUIVALENT (flat level; Reduce Motion safe) |
| kicker `seg.kicker \|\| ''`, difference blend (wxml:14) | in the oil, `.blendMode(.difference)` | FIX fixed (倒计时 stand-in removed) |
| clock mm:ss, remaining rounded up (js:39-55,80,93) | oil clock + T:679-683 (VoiceOver value) | FIX fixed (was 90.0 秒 idle / — after) |
| 到点 doneText (wxml:17) | in the oil | SAME |
| button 开始 / 计时中 (disabled) / 再来一次; aria 开始倒计时 / 倒计时进行中 (wxml:22-26) | T primaryAction | FIX fixed (aria) |
| SUBMIT_COUNTDOWN at zero, no number (js:96-101) | T finishCountdown | SAME |
| — | 这一次被打断了 / 放弃这次 | FIX fixed (removed) |

SAME 2 · NATIVE-EQUIVALENT 1 · FIX fixed 5 · FIX blocked 0

### playkit-walk (node `steps` → walk, PV:80)
App: M:20-135 `NativeStepsHostView`, `NativeStepsControls`.

| MP | App | verdict |
|---|---|---|
| heading 还差多少 / 走到了 (wxml:5) | M:25 | FIX fixed (icon removed, display weight) |
| amber LCD: 还差 #C98A12, figure #F5A200, 步 / 到了 #8A6413, amber bar on amber 16 %, `steps / goal · %` (wxml:8-26, wxss:24-80) | M:32-58, P `CYWalkPalette` | FIX fixed (was system text + ProgressView) |
| stats 目标 / 已走 / 少排 N kg (> 0) dark tiles (wxml:29-33, wxss:84-101) | M:123-142 | FIX fixed (tile colours) |
| goal locked for node play (PV:180) | no ± in the app | SAME |
| readError 需要授权微信运动才能计步 (PV:184) | 需要授权读取步数才能计步 | NATIVE-EQUIVALENT (iOS reads Motion & Fitness, not WeChat) |
| 这一站已跳过 / 跳过这一站 (wxml:36-38) | M:62-66, M:99-120 | SAME |
| CTA 同步微信运动 / 同步中… / 落章 (wxml:41-44) | `NativeStepsControls` 同步步数 / 同步中… + review sheet | NATIVE-EQUIVALENT (App Attest + CMPedometer path) |
| `stage.win('走到了 N 步')` (js:119) | H `.steps` | FIX fixed (inline win label removed) |

SAME 2 · NATIVE-EQUIVALENT 2 · FIX fixed 4 · FIX blocked 0

### playkit-steps (old Figma screen) + utils/playkit-steps.js
MP: unreachable — `TYPE_OF.steps = 'walk'` (PV:80) and no segment maps to `steps`; `stepIcons('steps')` only feeds it.
App: `.walk` → K:502 `nativeWalk` reads a server `walk` segment the MP never renders.

| MP | App | verdict |
|---|---|---|
| whole component (no route) | K:502 also unreachable in MP terms | SAME (both dead paths; nothing to draw) |

SAME 1 · NATIVE-EQUIVALENT 0 · FIX fixed 0 · FIX blocked 0

### playkit-timewindow
App: M:290-470 `NativeTimeWindowHostView`.

| MP | App | verdict |
|---|---|---|
| eyebrow `seg.eyebrow \|\| 时段限定` (PV:1046) | M:306 | SAME |
| glyph 🌙 + title `seg.title \|\| 还没到开放时间` (PV:1047) | M:310 | FIX fixed (said 还没到开播时间, the component default) |
| 开放时段 from – to (body.wxml:7) | M range line | SAME |
| clock HH:MM:SS + 后开播 · 到点提醒我; at 0 ask the server (js:58-71) | M countdown / `reachedOpening` | SAME |
| CTA 订阅开播提醒 / 已订阅 · 到点会提醒你 (body.wxml:14-17) | M:350-366 local notification + cancel | NATIVE-EQUIVALENT (iOS local reminder instead of WeChat subscribe) |

SAME 3 · NATIVE-EQUIVALENT 1 · FIX fixed 1 · FIX blocked 0

### playkit-slowtask
App: K:563-620.

| MP | App | verdict |
|---|---|---|
| close ✕ (body.wxml:5) | shell close | SAME (shell, lead) |
| eyebrow 慢一点 · 跨日任务, title (body.wxml:8-9) | K:566-571 | SAME |
| startHint / 还有 N 天 + waitHint / ready line / scratch 今日进度 0.4 (body.wxml:12-29) | K:572-592 | SAME |
| CTA 就这么定了 / 明天再来 (disabled while `daysLeft > 0`, even claimed) / 看看留下了什么 (body.wxml:31-35) | K:602-620 | FIX fixed (nothing after a claim with days left) |

SAME 3 · NATIVE-EQUIVALENT 0 · FIX fixed 1 · FIX blocked 0

### ring-meter
Used only by the compass hold ring (compass wxml:12).

| MP | App | verdict |
|---|---|---|
| 60 bar segments, percent, tone success | `NativeCompassDial` trimmed green ring | NATIVE-EQUIVALENT (one vector stroke reads the same and scales with Dynamic Type) |

SAME 0 · NATIVE-EQUIVALENT 1 · FIX fixed 0 · FIX blocked 0

### utils/sensor-contract.js, play-audio-level.js, play-shake.js

| MP | App | verdict |
|---|---|---|
| `attemptOf` / `freshAttempt` / `withAttempt` | `PlayKitChallengeAttempt`, `NativeGameSensorKit.attempt` | SAME |
| `rewardNote` only for XP_BADGE_ONLY | `xpBadgeOnly` in S / T | SAME |
| audio thresholds / bands | Core quiet / shout | SAME |
| shake 26 m/s² sum, gap 250 ms | Core `shakeMagnitude`, `kickGap`; `cyOnShake` | SAME |

SAME 4 · NATIVE-EQUIVALENT 0 · FIX fixed 0 · FIX blocked 0

### Group summary

| screen | SAME | NATIVE-EQUIVALENT | FIX fixed | FIX blocked |
|---|---|---|---|---|
| playkit-ballshake | 12 | 2 | 10 | 0 |
| playkit-compass | 9 | 3 | 16 | 0 |
| playkit-quiethold | 4 | 3 | 7 | 0 |
| playkit-shout | 5 | 1 | 5 | 0 |
| playkit-reaction | 6 | 0 | 5 | 0 |
| playkit-stopwatch | 5 | 1 | 8 | 1 |
| playkit-countdown | 2 | 1 | 5 | 0 |
| playkit-walk | 2 | 2 | 4 | 0 |
| playkit-steps | 1 | 0 | 0 | 0 |
| playkit-timewindow | 3 | 1 | 1 | 0 |
| playkit-slowtask | 3 | 0 | 1 | 0 |
| ring-meter | 0 | 1 | 0 | 0 |
| utils | 4 | 0 | 0 | 0 |

Checks (no Swift toolchain here): `check_scaffold` (only remaining failure: design lint in the lead's
`PlayKitMistakeCooldownViews.swift`), `check_design_lint` clean for these files, `check_catalog_coverage` 0 gaps,
`check_locale_format` PASS, `check_a11y_lint` PASS. Tests: `Tests/CoreTests/PlayKitSensorStageTests.swift` (EMA, grace,
drift, ball field), `Tests/AppUnitTests/NativeGameSensorKitTests.swift` (verdict lines, number text, stopwatch bar).
Strings: `tools/add_parity_g8_kits_sensor_localizations.py`.
