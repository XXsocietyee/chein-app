# G8-kits — mini-program vs app, every mini-game screen

Lane G8-kits, branch `parity/g8-kits` (base `origin/parity/g1-integration`). MP truth: `XXsocietyee/chengyin`
`origin/feature/wave2-integrated-1130`, `chengyinhub-xcx/pages/playkit/**` (51 component dirs + `index`) plus
`pages/play/components/play-verdict`, `pages/play/look-tokens.wxss`, `pages/play/play-help.wxml`.
App: `App/NativeR2/Games/*` (the `NativeR2Flags.games` shell path), `App/PlayKit*`, kit palettes in `App/DesignSystem/CY*KitPalette.swift`, `CYGameSkin.swift`.

Target (owner 2026-12-01): not pixel-identical — same content, copy, order, rules, flows, states, theme looks and colours,
built natively (docs/parity-g6/ADA-BAR.md, commit eb8bcb0b5). Verdicts: **SAME**, **NATIVE-EQUIVALENT** (native control named, why
better on iOS), **FIX fixed** (changed in this lane), **FIX blocked** (reason given).

Looks compared: default (no route look → the kit's own MP skin from `play-skins.wxss`) and a dark look (STARDUST · 黑) through
the new shell skin (`NativeGameSkin.resolve` = MP `--pk-embed-*`); PAPER · 黄 covers the light-look case (unit test).
Nothing here was compiled (no Swift toolchain in the lane); every change was checked against the declarations it uses, plus
the repo's python checks: `tools/check_scaffold.py` passes at the final commit (design / typography lint, catalog coverage, structural checks).

## Summary

| group | screens | SAME | NATIVE-EQUIVALENT | FIX fixed | FIX blocked |
|---|---|---|---|---|---|
| shared stage / dispatcher / verdict / cooldown / hint / index (lead) | 6 | 14 | 12 | 14 | 1 |
| answer: qa, typein, hangman, predict, estimate, pricepair, diyname, note, profile, accusation | 10 | 62 | 19 | 26 | 1 |
| sort: sort, classify, match, bingo, silentorder, compare, barter, mixer, scratch (jigsaw: no MP) | 9 | 49 | 13 | 42 | 1 |
| sensor: ballshake, compass, quiethold, shout, reaction, stopwatch, countdown, walk, steps, timewindow, slowtask, ring-meter, utils | 13 | 56 | 15 | 62 | 1 |
| camera: photocheck, scan, album, album-glass, objectcard, spin-card (cy), cy-illus, journey-check, hidden | 9 | 56 | 30 | 24 | 1 |
| chance: coinflip, diceroll, random, branch, musiccorner, dailysign, blindtaste | 7 | 34 | 15 | 43 | 2 |
| **total** | **54** | **271** | **104** | **211** | **7** |

### FIX blocked (7)
1. play-stage `failByTime` 1.5 s burn-away — the app has no local timeout verdict (server-authoritative), so no local moment to animate.
2. qa letter-pool slots turn red after a wrong answer — the pool view gets no judged-wrong signal; the red line + haptic remain.
3. mixer 1.8 s track preview — no per-track audio from the server; the app plays only consented URLs.
4. stopwatch pass line 早/晚 N 秒 — server keeps only `|lastDiffMs|`; tier / 正好命中 shown.
5. objectcard reopen of a passed station re-showing the card — state read-back has no card (only the submit receipt).
6. branch ending as a neutral full-screen verdict (`stage.win(body, {neutral})`) — branch owns its ending in-kit; a neutral overlay needs an owner call.
7. branch `faceDownRitual` page-level overlay — blocked as in G5 (page owned by G8-play).

### Notes for the owner / other lanes
- App kinds `.trueFalse`, `.imageGuess`, `.jigsaw`, `.scratchCard` have no MP component (the MP kit list never sends them). Kept unchanged; owner decides whether to keep them.
- `Tests/CoreTests/TemplateSensorRehearsalTests.testPoorAccuracyAndDirectionChangeClearHold` expects iOS heading accuracy to clear the hold; the compass already ignored iOS accuracy (MP rule) before this lane — likely failing before G8; not changed.
- Kit art radii / tracking / line spacing copied from the MP wxss are listed under `allowed` in `tools/design_consistency_baseline.json` with reasons.
- `App/PlayGameStageViews.swift` and `App/PlayAdvancedView.swift` (play-lane files) got one-line edits for the stage head colour and the hangman stage surface.

## Shared screens (lead)

MP: `XXsocietyee/chengyin` `feature/wave2-integrated-1130`, `chengyinhub-xcx/pages/playkit/**`, `pages/play/components/play-verdict`, `pages/play/look-tokens.wxss`, `pages/play/play-help.wxml`.
App: `App/NativeR2/Games/NativeGameShell.swift` (shell, skin, primary button, verdict sheet), `NativeGameScreenHost.swift` (dispatch, header, terminal), `NativeGameLimitBar.swift`, `NativeGameHUD.swift`, `NativeGameHintSheet.swift`, `App/PlayKitMistakeCooldownViews.swift`, `App/PlayGameStageViews.swift`.
Looks checked: default (no route look → per-kit MP skin) and one dark look (STARDUST · 黑, `--lk-bg #0A0A0A`), plus PAPER · 黄 as the light-look case (unit test).

### pages/playkit/index (分包占位页)

| MP | App | verdict |
|---|---|---|
| `index/index.wxml:1` empty `theme-dark playkit-holder`; `index.js:4-6` `wx.reLaunch('/pages/index/index')` — no player surface | No counterpart page (none needed: iOS has no subpackage placeholder) | NATIVE-EQUIVALENT (WeChat subpackage artefact; nothing a player can reach) |

SAME 0 · NATIVE-EQUIVALENT 1 · FIX fixed 0 · FIX blocked 0

### components/playkit (dispatcher + terminal panel)

| MP | App | verdict |
|---|---|---|
| `playkit/index.js` KIT_TYPES / priority, unknown type renders nothing | `Core/PlayKitScreenContracts.swift:5-16` `PlayKitScreenKind.priority`, `NativeGameKits.covers` (`NativeGameScreenHost.swift:20`) | SAME |
| `index.wxml:15-18` terminal panel in a `cy-sheet` with handle (inline: in the flow) | `NativeGameScreenHost.swift` `nativeTerminalSection` inside the shell list / sheet | NATIVE-EQUIVALENT (sheet with grabber = system sheet) |
| `index.wxml:3` title 本次玩法已超时 (EXPIRED) / 本次玩法未通过 | `nativeTerminalSection` `playkit.terminal.expired` / `.failed` | SAME |
| `index.wxml:6-10` detail · 得分 N (only > 0) · 已完成 N 项 (only > 0) · feedback · images | same order, `playkit.terminal.score` / `.units`, feedback, `artwork` | SAME |
| retry 再次挑战 / 重新开始本次玩法 only when `canRetry === true` (`index.js:75-76`), else close | `nativeBottomAction` terminal branch (`NativeGameScreenHost.swift`) | SAME |
| `index.js:37,57` LIGHT_KITS (estimate, countdown, stopwatch, diceroll, bingo) switch the status bar to dark text | `NativeGameSkin.colorScheme` light for those skins + `.toolbarColorScheme` (`NativeGameShell.swift` listBody) | SAME (fixed with the skin, see play-stage) |

SAME 5 · NATIVE-EQUIVALENT 1 · FIX fixed 0 · FIX blocked 0

### components/play-stage (frame every full-screen kit sits in)

| MP | App | verdict |
|---|---|---|
| `play-stage/index.wxml:8` `.st` full-screen stage, background `var(--bg)` from the kit's skin (`style/play-skins.wxss` estimate/guess/hidden/predict/bingo/draw/qa/qadark/branch/glass, `none` = qa dark) | before: system inset-grouped List colours for every kit | **FIX fixed** c9c8d4bb9 — `NativeGameSkin` (values 1:1) + `NativeGameSkin.name(for:)` from each kit's `skin="…"`; list background = skin bg, `.scrollContentBackground(.hidden)` |
| Skin ink / sub / accent drive text and controls (`.st { color: var(--ink) }`), skins never flip with the phone theme | before: system label colours following the phone's light/dark | **FIX fixed** — `NativeGameSkinScope`: `.foregroundStyle(ink)`, `.tint(accent)`, `.environment(\.colorScheme)` by skin luminance, nav bar `.toolbarBackground/.toolbarColorScheme`; `\.nativeGameSkin` environment for kit parts |
| In a themed route, `look-tokens.wxss:11` sets `--pk-embed-bg/ink/sub/soft/accent/ok` = `--lk-bg/--lk-ink/--lk-mute/ink@.1/--lk-a/success` over every skin | before: look applied to the play page only; kit sheet ignored it | **FIX fixed** — `NativeGameSkin.resolve(_:look:)` reads `\.cyThemeLook` (STARDUST · 黑 → #0A0A0A / #F2F2F0 / #9AA0AA / #E9E2D0; PAPER · 黄 → light) |
| `.st__tex` paper grain / survival vignette (`--lk-tex`) | not drawn on the kit stage | NATIVE-EQUIVALENT (the flat look colour carries the look; the play lane owns look textures on the story page; ADA bar: no gradient/texture on native r2 cards) |
| `.st__back` 退出 (aria 退出这个玩法), top-left | before: toolbar 关闭 | **FIX fixed** — `nativeGames.exit` 退出 + a11y 退出这个玩法 in the cancellation slot |
| `.st__head` 第N站 (ink, bold) + chapter (sub) + lead line (sub) | `PlayGameStageHeader` (`PlayGameStageViews.swift:21-55`): 第N站 · chapter · lead; station line used `.tint` | **FIX fixed** — station line now ink (`.primary`); with a red accent skin the tint read as an error |
| `.st__limit` 限时 + bar (fill `--ink`, track `--soft`) + `Ns`; deadline pinned, server re-read on expiry | `NativeGameLimitBar`: 限时 + ProgressView + `Ns`, 时间到 at 0; tint was brand, red ≤ 5 s | **FIX fixed** — fill = skin ink, no colour change near the end; track is the system track (NATIVE-EQUIVALENT) |
| `.st__tries` 还能错 + dots (ink filled, soft used) | `NativeGameHUD` pill 还能错 `left/cap` | NATIVE-EQUIVALENT (stat pill = one VoiceOver value, scales with Dynamic Type) |
| `.g-btn` bottom primary: 56 pt capsule, white `#F8F8F8` / `#0A0A0A` on every skin, look: `--lk-a` / `--lk-bg`; disabled = outline in `--sub`; press opacity .88 | before: `.borderedProminent` in the tint colour | **FIX fixed** — `NativeGamePrimaryButtonStyle` (fill/label/outline/shadow/press 0.88) in the bottom safe-area bar on the skin bg |
| `cy-play-countin` 3-2-1 (aria N 秒后开始) only when `limitSeconds > 0` or `countIn` (stopwatch) | `NativeGameCountInOverlay` (`NativeGameLimitBar.swift:41-71`), 620 ms steps, Reduce Motion skips; shown for server-deadline kits | SAME (stopwatch's own count-in is compared in the sensor section) |
| `cy-play-calibrate` label + bar + sub | `NativeSensorCalibrationView` (sensor kits) | SAME (copy and 1.2 s / 2 s windows; see sensor section) |
| `nudge()` light-red rim flash on a wrong answer (`.st__flash`, 420 ms fade, off under reduced motion) | before: error haptic + red line only | **FIX fixed** — `wrongFlashRim` in the shell (danger #E5484D rim + 8 % wash, 420 ms, skipped with Reduce Motion); haptic kept |
| `failByTime()` 1.5 s burn-away before 时间到 | none; the server judges the timeout, the phone never fails a round by itself | FIX blocked — the app intentionally has no local timeout verdict (server-authoritative), so there is no local moment to animate; 时间到 shows in the limit bar and the result word |
| entrance `.pe` stagger (peGo/peOn) | system push / sheet transition | NATIVE-EQUIVALENT |
| header shows a 实景参考图 entry only in the qa family (`play/utils/playkit-view.js:624` `referenceUrl` for qa; hangman / qa wxml) | before: generic reference button in the header for every other kit with `referenceImage` / `remoteFallbackImage` | **FIX fixed** 259ccd3dd — removed for non-qa kits |
| hangman sits on the stage `skin="qadark"` (`playkit-hangman/index.wxml:6`) | drawn in its own advanced-view sheet (`PlayAdvancedView.swift`), system colours | **FIX fixed** — `.nativeGameStageSurface(.qadark)` (skin or route look) |
| `doneTap` 轻点任意处继续 cue (owner: no 继续 button) | bottom-bar 继续 / 继续故事 button | NATIVE-EQUIVALENT (an explicit button is reachable by VoiceOver and Switch Control; same action) |

SAME 2 · NATIVE-EQUIVALENT 5 · FIX fixed 10 · FIX blocked 1

### play-verdict (result card)

| MP | App | verdict |
|---|---|---|
| `play-verdict/index.wxml` full-screen card, tap anywhere continues | `NativeGameShell.resultSheet`: `.medium/.large` sheet, 完成 + 继续故事 / 再来一次 | NATIVE-EQUIVALENT (system sheet; design-r2 P16 record layout is owner-approved) |
| win: 「通过」 stamp (no success colour when neutral, e.g. branch) | `NativeGameRewardBadge` seal + eyebrow 通过; branch owns its neutral ending (`NativeGameKits.ownsOutcome`) | NATIVE-EQUIVALENT (SF Symbol seal with bounce; Reduce Motion still) |
| `pv__text` the kit's `stage.win(text)` line (全找到了 / 一字不差 / 撞满了 / 最快 N 毫秒 …) | before: absent | **FIX fixed** — `NativeGameVerdictLine` + `verdictText` row under the title; kit-specific dynamic lines added by the kit sections |
| fail: 「失败」, or 「时间到」 when the limit ran out; always red (`.pv--fail .pv__word` danger) | before: eyebrow 失败 in secondary grey; never 时间到 | **FIX fixed** — `verdictKey(_:timedOut:)` (deadline passed → 时间到), word in `CYColor.dangerText` |
| fail light-red flash once | shell `wrongFlashRim` + error haptic | SAME |
| result images (≤ 3) / 「X会记住这件事」 | the play page's `CYPlayVerdictOverlay` shows author feedback images after the stop (play lane) | SAME (owned by G8-play) |
| date line, score roll-up, share (P16) | `resultHeader`, `ShareLink` | NATIVE-EQUIVALENT (owner-approved native r2 record; ADA bar 2) |
| `pv--closable` colours: page bg / ink from `--pk-embed-*` | sheet now on the same skin bg / ink (`NativeGameSkinScope`) | **FIX fixed** c9c8d4bb9 |

SAME 2 · NATIVE-EQUIVALENT 3 · FIX fixed 3 · FIX blocked 0

### Wrong-answer cooldown (`.pk-cd`, utils/mistake-cooldown.js)

| MP | App | verdict |
|---|---|---|
| `线索核对冷却中，N 秒后可再次提交` / `…再次作答` (qa, blindtaste) | `PlayKitCooldownNotice` `playkit.cooldown.noticeSubmit/Answer` | SAME |
| bar empties once a second, linear 1 s | `ProgressView` + `.linear(duration: 1)`; Reduce Motion steps | SAME |
| dark skins: bg `rgba(255,92,92,.12)`, border `.28`, text `#FFD2D2`, fill `#FF7676`; light skins (qa/estimate/bingo/draw/glass): `#7B1212` family | before: `CYColor.dangerText` for all | **FIX fixed** 803d9b815 — colours by skin luminance from `\.nativeGameSkin` |
| submit blocked while cooling (`cooldownBlocksSubmit`) | `nativePrepare` guard | SAME |

SAME 3 · NATIVE-EQUIVALENT 0 · FIX fixed 1 · FIX blocked 0

### Hint (play-help ladder inside a kit)

| MP | App | verdict |
|---|---|---|
| `play-help.wxml` title 提示, close × (关闭提示) | `NativeGameHintSheet` nav title 提示, 完成 | NATIVE-EQUIVALENT (sheet Done button) |
| 本局剩余免费 N 次 · layer rows · 充能解锁提示 · notice · 分数明细 · 跳过，继续剧情 · 这一站有问题 | same order (`NativeGameHintSheet.swift:26-55`) | SAME |
| confirm before a paid / free use; skip confirmed | `confirmationDialog`s | NATIVE-EQUIVALENT |
| entry: 提示 on the stage | toolbar 提示 (lightbulb) + hint island | SAME |

Detailed play-help copy is owned by G8-play. SAME 2 · NATIVE-EQUIVALENT 2 · FIX fixed 0 · FIX blocked 0

## Answer group (G8-kits)

MP truth: `chengyinhub-xcx/pages/playkit/components/<kit>/index.{wxml,js,wxss}` on `feature/wave2-integrated-1130`, mapping
`pages/play/utils/playkit-view.js` (`pickPlayKit`). App path compared: `NativeGameShell` via `NativeGameScreenHost.nativeControls`
(flag on). Stage frame, skin palette, 退出, 限时条, 还能错 dots, verdict overlay: shell — see lead section.
Paths below: MP relative to `pages/playkit/components/`, App relative to `App/`.

### playkit-qa (type / letter pool / pick / multi pick / picture pick / evidence table / shot / reference photo)

App: `NativeR2/Games/NativeGameAnswerKits.swift` (`nativeQA`, `nativeQASubmit`, `NativeQAEvidenceTable`), `PlayKitQuestoViews.swift`
(`PlayKitQuestionLetterPoolView`, `PlayKitLetterPoolInput`), `NativeR2/Games/NativeGameScreenHost.swift` (header, wrong reply, outcome).

| MP | App | verdict |
|---|---|---|
| title + 多选 tag (`playkit-qa/index.wxml:10`) | shell title + `nativeTitleText` 多选 | SAME |
| shot mode hides title when shotLead == title (`:10`) | `nativeQAHidesHeaderTitle` | SAME |
| question image, alt / 图片没加载出来 + 重试 (`:14-20`) | `artwork` (PlayKitArtwork failure + retry) | NATIVE-EQUIVALENT (system image placeholder + retry) |
| 看不清？查看资料图 / 现场被围挡/找不到？查看实景参考图继续 (`:21-22`) | `PlayKitReferenceButton` same keys | SAME |
| audio 播放这段 / 暂停 (`:23-25`) | `PlatformAudioHost` | NATIVE-EQUIVALENT (system play/pause control) |
| lead (not in shot) (`:29`) | `nativeQALead` | SAME |
| no prompt / hint / sub lines, no 怎么填 in qa (`index.wxml` whole; mapping `playkit-view.js:614-660`) | header printed prompt/hint/sub and a `howTo` button | FIX fixed (header keys `[]`, howTo removed) |
| 限时 only as the stage bar (`:5` limit-seconds) | extra 限时挑战 · 到点由服务器判定 line + limit bar | FIX fixed (line removed; `NativeGameLimitBar` stays) |
| letter pool slots → candidates → 清空 (`:33-52`) | `PlayKitLetterPoolInput` | SAME (order); grid = NATIVE-EQUIVALENT (adaptive grid, 44pt keys vs 7 per row) |
| no visible instructions / 候选字 caption / 已去掉 N 个干扰字 | those three lines were visible | FIX fixed (removed; instructions kept as VoiceOver hint) |
| slot aria 第 N 格：X / 空，点一下退回; group 答案格，点已填的格子把字退回 (`:34-39`) | label was the bare letter / 空格 / 答案格子 | FIX fixed (`playkit.hangman.cell*`, `playkit.letterPool.answerRowReturn`) |
| pool wrong: feedback 还不对，再看看题面 (`index.js:223`) | wrong reply suppressed for letter pool | FIX fixed (`nativeWrongReply` no longer skips pool) |
| pool slots red on wrong (`lp__slot.is-wrong`) | no red slot | FIX blocked (pool view gets no judged-wrong signal; the red line + haptic carry it) |
| type field, placeholder 在这里作答, keep input after wrong (`:54-57`) | `TextField("playkit.qa.placeholder")`, text kept | SAME |
| CTA 提交 / 再试一次 / 确认选择 / 继续 / 重新选择 (`index.js:306,699`) | `nativeQASubmit` same keys | SAME |
| single pick: after a wrong confirm nothing stays picked, CTA off until a new pick (`index.js:699-701`) | wrong option kept selected, CTA live | FIX fixed (`.onChange(attempts)` clears the single selection) |
| option rows A–D, 你的选择 / 正确答案 tags, wrong row red (`:118-134`) | `nativeChoiceRow` | SAME (row = NATIVE-EQUIVALENT Settings list row) |
| multi: only the 多选 tag, no other hint | footer 可多选 under the options | FIX fixed (footer removed) |
| picture grid, wrong picture red ring (`:103-116`, wxss `.qa__pic.is-wrong`) | bordered buttons, no wrong state | FIX fixed (red ring + red caption + xmark) |
| evidence table: rules, table, 选 column, cue, 全部恢复, strike, #974 (`:65-101`) | `NativeQAEvidenceTable` | SAME |
| selected table dot `var(--ink)` | `CYColor.brand` | FIX fixed (skin ink) |
| shot: lead big, note, 拍一张 / 上传中… / 重拍 (`:138-141`, `index.js:595,643`) | shot lead + note + `photoInput` | NATIVE-EQUIVALENT (system camera / Photos picker owns the capture states) |
| 正在确认答案 while judging (`:143`) | busy bottom button + 发送中 | NATIVE-EQUIVALENT (ProgressView on the button) |
| feedback head 答对了 / 再想想 / 拍好了 + text + images (`:144-154`) | `nativeVerdictLabel`, feedback, `lastFeedbackImages` | SAME |
| 还不对，可以再选一次。(multi) (`:148`) | `playkit.qa.multiRetry` | SAME |
| cooldown 线索核对冷却中… + N 秒后重试 (`:155-168`) | `cooldownNotice` / `cooldownTitle` | SAME |
| answerText once finished (`:159`) | `nativeOutcomeExtras` | SAME |
| remember X会记住这件事 (`:160`) | — | SAME (mapping always passes `remember: ''`, `playkit-view.js:654`) |
| stage.win(feedback) (`index.js:662`) | `NativeGameVerdictLine` `.qa` | FIX fixed |

SAME 17 · NATIVE-EQUIVALENT 4 · FIX fixed 12 · FIX blocked 1

### playkit-typein

App: `NativeR2/Games/NativeGameTimedKit.swift` (typein parts only).

| MP | App | verdict |
|---|---|---|
| kicker title or 打出这行字 (`playkit-typein/index.wxml:30`) | shell title **and** kit kicker (title twice) | FIX fixed (kicker only when no title) |
| 第 N / M 次 (`:31`) | `playkit.type.attemptLabel` | SAME |
| target line (`:33`) | `playkit.type.target` | SAME |
| hint 没打对，再打一次 / server reply / N 秒内… / 不限时… / R5 line (`:37`) | same keys | SAME |
| input 在这里打, aria 照着上面那行打一遍 (`:40-43`) | placeholder only | FIX fixed (a11y label) |
| no 怎么填, no case-sensitivity line | howTo button + 不区分大小写 footer | FIX fixed (removed) |
| 开始 / 打完提交 / 正在连接… / 提交中… / 已完成 (`:49-53`) | 开始 / 打完提交 / 提交; shell 继续 once done | NATIVE-EQUIVALENT (busy spinner on the bar; done hands over to the shell) |
| 一字不差 (`:46`), stage.win 一字不差 | `playkit.type.exact`, lead's verdict line | SAME |
| terminal skin log, prompt, messages (`:6-27`) | `terminalSection` | SAME; drawn keys = NATIVE-EQUIVALENT (system keyboard) |
| limit bar (stage) | clock + ProgressView | NATIVE-EQUIVALENT (shell — see lead section for the bar) |

SAME 5 · NATIVE-EQUIVALENT 3 · FIX fixed 3 · FIX blocked 0

### playkit-hangman

App: `PlayKitQuestoViews.swift` (`PlayKitHangmanView`, drawn from `PlayAdvancedView` kit sheet).

| MP | App | verdict |
|---|---|---|
| title (`playkit-hangman/index.wxml:9`) | `shownTitle` | SAME |
| 怎么填 (server howto or default) + 看不清？查看资料图 while unsolved (`:11-15`) | `PlayKitHowToButton`, `PlayKitReferenceButton` | SAME |
| board, given / typed / active / ok cells (`:17-30`) | `board`, `cell` | SAME |
| board aria 答案：X / 答案格 (`:17`) | unsolved label was the field placeholder | FIX fixed (`playkit.hangman.boardLabel`) |
| pool: candidates, error line, 清空 (`:32-45`) | `poolSection` | SAME |
| field aria 逐字猜词输入框, 最多填 N 个字 / 还不对，再看看题面 (`:48-51`) | same keys | SAME; visible placeholder = NATIVE-EQUIVALENT (system field needs a prompt) |
| cooldown notice + Ns 后可重试 (`:54-65`) | `PlayKitCooldownNotice`, `retryShort` | SAME |
| display + pass text when solved (`:59-60`) | display + `shownFeedback` | SAME |
| 提交 / 提交中… (`:65`) | 提交 only | FIX fixed (`playkit.answer.submitting` while the write is out) |
| solved: tap anywhere to continue (done-tap) | 继续 pill | NATIVE-EQUIVALENT (explicit button, VoiceOver reachable) |

SAME 6 · NATIVE-EQUIVALENT 2 · FIX fixed 2 · FIX blocked 0

### playkit-predict

App: `NativeR2/Games/NativeGameAnswerKits.swift` (`nativePredict`), host `nativeKitSubmit`.

| MP | App | verdict |
|---|---|---|
| question once (`playkit-predict/index.wxml:5`) | shell title (= question) **and** section header | FIX fixed (header only if a separate title exists) |
| `hint` not drawn | header printed `hint` | FIX fixed (header keys `[]`) |
| option cards key + label, seal 选 on mine (`:13-34`) | rows + `seal.fill` 你的选择 | NATIVE-EQUIVALENT (list rows instead of the 3D ring) |
| reveal wait / won / lost / void (`index.js:252-275`) | `nativePredictReveal` same copy | SAME |
| hint 今天这一轮已经截止 / waitLabel (`:48`, `index.js:303-316`) | `nativePredictWaitLines` | SAME |
| 不选，继续 / 就选这个 / 已经选了 (`:51-57`) | same keys | SAME |

SAME 3 · NATIVE-EQUIVALENT 1 · FIX fixed 2 · FIX blocked 0

### playkit-estimate

App: `nativeEstimate`, `nativeEstimateSubmit`.

| MP | App | verdict |
|---|---|---|
| question (`playkit-estimate/index.wxml:8`), no sub (`:5-7`) | shell title; header keys `[]` | FIX fixed (sub/hint no longer printed) |
| reel picker (`:13-23`) | wheel `Picker` + Stepper | NATIVE-EQUIVALENT (system wheel; Stepper for VoiceOver nudge) |
| result head 猜中了 green / 差一点 · 差得有点远 red (`:30-34`, wxss `:81-82`) | head in default ink | FIX fixed (success / danger) |
| detail 正好 X / 你猜 · 实际 · 差, author reveal | `nativeEstimateDetail`, reveal | SAME |
| retry red head (`:36-38`) | `playkit.estimate.retry` | SAME |
| 就这个数, hidden once locked (`:42-43`) | `nativeEstimateSubmit` | SAME |
| stage.win(detail || head) on HIT (`index.js:148`) | `NativeGameVerdictLine` `.estimate` | FIX fixed |
| reel stays with the middle number when done | picker hidden, detail line shows the guess | NATIVE-EQUIVALENT |

SAME 3 · NATIVE-EQUIVALENT 2 · FIX fixed 3 · FIX blocked 0

### playkit-pricepair

App: `nativePricePair`, `nativePriceOption`.

| MP | App | verdict |
|---|---|---|
| title (`playkit-pricepair/index.wxml:5`) | shell title | SAME |
| two-column posters, name under, note once revealed (`:7-27`) | `LazyVGrid` 2 columns | SAME |
| poster tints #f0402f/#3563e9/#2a2a28/#8a6bf2/#0f7a55/#b7791f, light ink on the 3rd (`index.js:20-21`) | `.fill.tertiary` grey | FIX fixed (`nativePriceTints`) |
| placeholder picture (`:20-22`) | `photo` symbol in the poster ink | NATIVE-EQUIVALENT |
| marks 就是它 / 不是 / 正确答案 (`index.js:69-70`) | same keys | SAME |
| ring success / danger / ink (`index.wxss:78-81`) | none | FIX fixed |
| 确认选择 until revealed (`:32-33`) | `playkit.branch.confirmPick` | SAME |
| name fallback 图 N (`index.js:27`) | `playkit.pricePair.fallbackName` | SAME |

SAME 5 · NATIVE-EQUIVALENT 1 · FIX fixed 2 · FIX blocked 0

### playkit-diyname

App: `nativeDiyName`, host `.diyName` submit.

| MP | App | verdict |
|---|---|---|
| eyebrow 你的作品 (`playkit-diyname/body.wxml:3`) | `playkit.diy.eyebrow` | SAME |
| photo or camera placeholder, title (`:4-11`) | `dn__shot` equivalent + shell title | SAME |
| input 给它起个名字, maxlength (`:13-15`) | `playkitLegacy.name.placeholder`, `textBinding(limit:)` | SAME |
| 猫向导递来几个备选：+ chips 「name」, aria 用备选名 X (`:17-22`) | header + `g6a11y.quoted` + `playkit.diy.useSuggestion` | SAME; heading dropped with no suggestions = NATIVE-EQUIVALENT |
| 提交作品 / 继续 (`:26-28`) | `playkitLegacy.name.submit` / `playkit.diy.continue` | SAME |
| no lead / prompt / hint lines | header keys `[]` | FIX fixed |

SAME 5 · NATIVE-EQUIVALENT 1 · FIX fixed 1 · FIX blocked 0

### playkit-note

App: `nativeNote`, host `.note` submit.

| MP | App | verdict |
|---|---|---|
| kicker title or 留一句, prompt (`playkit-note/index.wxml:5-6`) | shell title / eyebrow 留一句, header `prompt` only | SAME (header keys narrowed to `prompt`) |
| 前面的人写过 + text + MM-dd HH:mm (`:8-14`) | section + localized date | SAME; date = NATIVE-EQUIVALENT (system date format) |
| textarea 写在下面, aria prompt or 写下你的留言 (`:16-19`) | `TextField(axis: .vertical)` | SAME |
| count n/max (`:20`) | footer | SAME |
| presets, aria 用这句：X (`:22-25`) | preset buttons | SAME |
| 这句已经留在这儿了 (`:27`) | `playkit.note.doneLine` | SAME |
| 留下这句 / 已留下 (`:30-33`) | same keys | SAME |

SAME 7 · NATIVE-EQUIVALENT 1 · FIX fixed 0 · FIX blocked 0

### playkit-profile

App: `nativeProfile`, `nativeProfileQuestion`, `nativeProfileSubmit`.

| MP | App | verdict |
|---|---|---|
| kicker title or 出生登记, lead (`playkit-profile/index.wxml:7-8`) | eyebrow + header `lead` | SAME |
| summary card 登记表 + rows (`:11-17`) | summary section | SAME |
| 上一题 + n / N (`:19-24`) | 上一题 button + shell progress | SAME |
| avatar 放一张照片 / 放张照片（可选）/ 换一张 (`:27-33`) | header + extra 头像已就绪 label | FIX fixed (换一张 header, extra label removed) |
| question label *, input 写在这里, options, n / max (`:35-53`) | header + 必填 footer, field, inline Picker, count | NATIVE-EQUIVALENT (inline Picker for the option chips) |
| seal 各项指标在范围内 (`:56`) | `playkit.profile.seal` | SAME |
| 下一题 / 完成建档 / 已登记 (`index.js:132`) | same keys | SAME |

SAME 5 · NATIVE-EQUIVALENT 1 · FIX fixed 1 · FIX blocked 0

### playkit-accusation

App: `NativeR2/Games/NativeGameKitsC.swift` (`NativeGameAccusationKit`).

| MP | App | verdict |
|---|---|---|
| ending: illus, 结果确认中 / outcome label, screen blocks, 继续 (`playkit-accusation/index.wxml:8-20`) | `ending`, bar 继续 | SAME; SF Symbol = NATIVE-EQUIVALENT for cy-illus |
| title (`:22`) | shell title | SAME |
| board image + pins 线索：X (`:25-29`) | board section, pin buttons | NATIVE-EQUIVALENT (list rows instead of pinned notes) |
| intro text (`:30`) | intro section | SAME |
| 还不是这个人，继续调查 / server note (`:33`) | `playkit.accusation.wrong` / retryNote | SAME |
| suspect deck, one card, tap / swipe, 第 n / N 位 (`:35-55`) | `suspectCard`, gestures, adjustable action | SAME |
| 再想想 + 指认 X (`:59-62`) | 再想想 row + bar 指认 X | SAME |
| confirm 这是最终指认：X, identity · 指认后不能更改, 确认指认 / 再想想 (`:65-77`) | `confirmationDialog` | NATIVE-EQUIVALENT (system confirmation dialog) |
| clue popup 线索, image, name, text, 收起 (`:80-89`) | `clueSheet` | NATIVE-EQUIVALENT (sheet) |

SAME 6 · NATIVE-EQUIVALENT 3 · FIX fixed 0 · FIX blocked 0

### trueFalse / imageGuess (app-only)

App: `NativeR2/Games/NativeGameKitsC.swift` (`nativeTrueFalse`, `nativeImageGuess`). The MP has no component and no
`pickPlayKit` branch for these kinds (`grep trueFalse|imageGuess pages/` is empty), so there is nothing to compare; left as is.

### Group summary

| screen | SAME | NATIVE-EQUIVALENT | FIX fixed | FIX blocked |
|---|---|---|---|---|
| playkit-qa | 17 | 4 | 12 | 1 |
| playkit-typein | 5 | 3 | 3 | 0 |
| playkit-hangman | 6 | 2 | 2 | 0 |
| playkit-predict | 3 | 1 | 2 | 0 |
| playkit-estimate | 3 | 2 | 3 | 0 |
| playkit-pricepair | 5 | 1 | 2 | 0 |
| playkit-diyname | 5 | 1 | 1 | 0 |
| playkit-note | 7 | 1 | 0 | 0 |
| playkit-profile | 5 | 1 | 1 | 0 |
| playkit-accusation | 6 | 3 | 0 | 0 |

## Sort group (G8-kits): sort · classify · match · bingo · silentorder · compare · barter · mixer · scratch · jigsaw

MP truth: `chengyinhub-xcx/pages/playkit/components/<name>/index.{wxml,wxss,js}` (feature/wave2-integrated-1130).
Drawing path: `NativeGameShell` via `NativeGameScreenHost.nativeControls` (flag on). Stage skin, verdict overlay,
退出, 第N站, 限时, 还能错 dots, count-in, nudge and done-tap belong to the shell, so those rows say "shell, see the lead section".
MP paths below are relative to `pages/playkit/components/`.

### playkit-sort
App: `App/NativeR2/Games/NativeGameSortKits.swift` (`nativeSortSection`, `nativeReasoningFeedbackLine`, `nativePromptIsHeading`), host prompt heading `NativeGameScreenHost.swift` `nativeHeaderSections`.

| MP | App | verdict |
|---|---|---|
| stage skin `qadark`, 退出, done-tap after a pass (playkit-sort/index.wxml:3) | shell | SAME (shell skin, lead) |
| `so__prompt` big heading, sheet-title 800 (index.wxml:6, wxss:224) | it was a grey secondary line under the header. Now a `.title2.bold` header line (`nativePromptIsHeading`) | FIX fixed |
| rows `so__row`, numbered `index + 1`, italic heavy numerals in --sub (wxml:17, wxss:238-246) | `.title3.heavy.italic` monospaced, secondary | SAME |
| row picture `so__img` 72rpx (wxml:18, wxss:248) | it was 48 pt. Now 36 pt | FIX fixed |
| label clamped to 2 lines, weight 600 (wxss:249-259) | it had no line limit. Now `.lineLimit(2)`, semibold | FIX fixed |
| grip bars, drag to reorder (wxml:20, js:149-192) | List `.onMove` with system drag handles plus VoiceOver 上移/下移 actions | NATIVE-EQUIVALENT (system reorder, works with VoiceOver) |
| tap one row then another to swap, tap the same row again to cancel (js:194-205) | `nativeSortTap` | SAME |
| picked row: ink inset ring, numeral turns ink (wxss:265-266) | it used the accent ring and a grey numeral. Now an ink (`.primary`) ring and an ink numeral | FIX fixed |
| passed: every row success-soft, success numeral (wxss:275-276) | it only turned the numeral green. Now `CYColor.successSoft` row background, `successText` numeral, plus a checkmark that does not rely on colour alone | FIX fixed |
| a wrong answer marks no single row, only one overall line (wxml:9-10) | same | SAME |
| `so__fb` 全排对了 / 次数用完了，这次不扣生命 / 还没排对，挪一挪再交 (wxml:25-27) | same copy | SAME |
| `so__fb` colours: success or danger text on a soft tint, bold (wxss:277-285) | it was an icon and a warning colour. Now bold text on `successSoft` / `dangerSoft` | FIX fixed |
| 线索核对冷却中 bar, button `N 秒后重试` (wxml:28-36) | `cooldownNotice` / `cooldownTitle` | SAME (shell / G5) |
| button 就这个顺序 / 提交中…, hidden after a pass or once finished (wxml:34-37) | `nativeReasoningSubmit`, busy state | SAME |
| no 还能错 pill (playkit/index.wxml:256-260 passes no max-tries) | `nativeHUD` skips sort | SAME |
| re-entry after a pass uses `lastOrder` (js:118-122) | `nativeSortIDs` | SAME |
| submit goes out straight from the tap (js:207-215) | `directWriteKinds` holds `.sort` | SAME |

Count: SAME 10 · NATIVE-EQUIVALENT 1 · FIX fixed 6 · FIX blocked 0

### playkit-classify
App: `NativeGameSortKits.swift` (`nativeClassifySections`, `nativeClassifyCard`), palette `App/DesignSystem/CYSortKitPalette.swift`.

| MP | App | verdict |
|---|---|---|
| skin `qadark`, no done-tap (playkit-classify/index.wxml:3) | shell | SAME (shell skin, lead) |
| `cf__prompt` heading (wxml:6) | `nativePromptIsHeading` | FIX fixed (shared with sort) |
| card pile: top card on paper #E6E3E4 with ink #111114, `n / total` in italic #6f6f78, label weight 900, two smaller and fainter cards behind it (wxml:9-15, wxss:55-74) | it was a plain list row with `n / total` as the section header. Now `nativeClassifyCard`: paper face, ink, italic count inside the card, two back cards (scale .92/.84, opacity .5/.25) | FIX fixed |
| ghost card flies into the bin, hidden under reduced motion (wxml:16, wxss:91,131) | none. The bin count changes and a selection haptic plays | NATIVE-EQUIVALENT (no decorative flight; list update plus haptic) |
| bins: label plus italic count; tap a bin to drop the top card (wxml:20-24) | bin buttons `label · count`, VoiceOver 把这一张放进「X」，里面已有 N 条 | SAME |
| chips inside each bin; tap one to take it back; all green after a pass (wxml:25-29, wxss:118) | one section per bin with take-back rows; the pass icon was `.green`, now `CYColor.successText` | FIX fixed |
| 还有 N 条没分 (wxml:34) | `playkit.classify.leftLine` | SAME |
| fb 全分对了 / 还有分错的，点小标签拿回来重放, success or danger (wxml:35-37) | same copy and colours | SAME |
| cooldown bar and 秒后重试 (wxml:38-46) | shell / G5 | SAME |
| 分好了 enabled only when every item is placed, hidden after a pass (wxml:44-47) | input contract requires every item; hidden when complete | SAME |
| sent straight from the tap (js onSubmit) | `directActions[.classify]` | SAME |

Count: SAME 7 · NATIVE-EQUIVALENT 1 · FIX fixed 3 · FIX blocked 0

### playkit-match
App: `NativeGameSortKits.swift` (`nativeMatchSection`, `nativeMatchDotColor`), `NativeGameScreenHost.swift` `directActions`.

| MP | App | verdict |
|---|---|---|
| skin `qadark`, done-tap after a pass (playkit-match/index.wxml:3) | shell | SAME (shell skin, lead) |
| `ma__prompt` heading (wxml:6) | `nativePromptIsHeading` | FIX fixed |
| two columns of cards; tap left then right (or right then left) to link, tap a linked card to unlink (wxml:8-37, js onTapLeft/onTapRight) | one menu Picker per left item lists the right items; 请选择… unlinks; a right item can only be linked once | NATIVE-EQUIVALENT (menu picker: one control per pair, VoiceOver reads it, no drawn line to aim at) |
| one colour per pair from the 6-colour palette, on the anchors and the line (wxss:90-119) | it had no colour. Now a dot before each left label in the pair colour (`CYSortKitPalette.matchPairs`, in pair order), --sub at half strength before a link | FIX fixed |
| after a pass every anchor and line is success green (wxss:121) | the dot and the picked value were tinted `.green`. Now `CYColor.successText` | FIX fixed |
| fb 全连对了 / **还有没连对的，点一下解开重连** (wxml:39-41) | the retry line said 改一改再交. Now `playkit.match.fb.retryUnpair` with the MP wording | FIX fixed |
| fb colours (wxss:123-131) | shared `nativeReasoningFeedbackLine` | FIX fixed (with sort) |
| cooldown (wxml:42-45) | shell / G5 | SAME |
| 连好了 enabled only once every left item is linked (wxml:48-51) | input contract `rows.count == left.count` | SAME |
| sent straight from the tap (js onSubmit) | it went through the confirm sheet. Now `directActions[.match] = SUBMIT_MATCH` | FIX fixed |

Count: SAME 3 · NATIVE-EQUIVALENT 1 · FIX fixed 6 · FIX blocked 0

### playkit-bingo
App: `NativeGameSortKits.swift` (`nativeBingo`, `nativeBingoCell`, `NativeGameBingoCellFace`, `NativeGameBingoRibbon`), `CYSortKitPalette`.

| MP | App | verdict |
|---|---|---|
| skin `bingo`, limit-seconds (playkit-bingo/index.wxml:1-3) | shell | SAME (shell skin, lead) |
| `bg__q` title, no subtitle (wxml:5-8) | shell title, no how-to line | SAME |
| ribbon only once earned: 九格全亮 · X / 连成一条线 · X (wxml:12, js ribbon) | same rule | SAME |
| ribbon look: pink #fc7ebd, ink #111114, black border and wall, weight 900, centred (wxss:105-117) | it was a tinted Label with a gift icon. Now `NativeGameBingoRibbon` with the MP colours | FIX fixed |
| 3×3 checkerboard of thick pieces: pale `--lk-ink`/`--lk-bg`, dark `--lk-ctl`/`--lk-ink`, black border, 3 px corners, solid wall (wxss:61-79) | it used bordered or prominent system buttons. Now `NativeGameBingoCellFace`: (row+col)%2 shade, look override through `@Environment(\.cyThemeLook)` | FIX fixed |
| lit cell `#3fd2d2`/`#00363a`, pressed down; line cells `#fc7ebd`/`#5c0030` (wxss:81-87) | same colours, a shorter wall and a 3 pt drop; the animation is off under Reduce Motion | FIX fixed |
| icon check / qr-scan / play, 扫码 picks scan (wxml:21, js kind) | `checkmark` / `qrcode.viewfinder` / `play.fill` | SAME |
| name and how (default 走到即亮) (wxml:22-23) | same | SAME |
| 已完成 n / 9 (wxml:27) | `playkit.bingo.filledCount` | SAME |
| tap an unlit cell: panel with title, scan or play body, 知道了 (wxml:30-35, js onCell) | medium-detent sheet, same copy, 知道了 | NATIVE-EQUIVALENT (system sheet instead of a bottom panel) |
| medium haptic on a new line or a full board (js) | `.sensoryFeedback(.impact(.medium))` on the line count | SAME |
| one column at large type | app only (accessibility size) | NATIVE-EQUIVALENT |

Count: SAME 7 · NATIVE-EQUIVALENT 2 · FIX fixed 3 · FIX blocked 0

### playkit-silentorder
App: `NativeGameSortKits.swift` (`nativeSilentOrder`, `NativeGameSilentOrderClock`).

| MP | App | verdict |
|---|---|---|
| half sheet or inline embed (playkit-silentorder/index.wxml:1-7) | shell sheet or inline | SAME |
| eyebrow 沉默点单 · 店员见证制 by default, title (body.wxml:3-4) | shell `nativeDefaultEyebrow`, title | SAME |
| `pk-desc` rule: body size, secondary (body.wxml:5, playkit.wxss:31-36) | it was `.headline`. Now body, secondary | FIX fixed |
| QR on a fixed white 150 pt tile, 132 pt image, VoiceOver 见证码，请店员扫描 (body.wxml:7-9, wxss:12-24) | it was loose artwork up to 220 pt with no label. Now a white 150 pt tile, a 132 pt code and `playkit.silent.qrA11y` | FIX fixed |
| 见证码生成中 inside the tile (body.wxml:10) | it was a ContentUnavailableView. Now the line inside the white tile | FIX fixed |
| caption 见证码 · 店员猜中后扫这里 (body.wxml:12) | `playkitLegacy.silent.qrCaption`, centred | SAME |
| clock 已表演 MM:SS: italic 900, orange `--cy-color-playkit-silent` (body.wxml:15, wxss:45-54) | it used the default colour. Now italic black weight, `CYDomainPalette(.game).playkitSilent` | FIX fixed |
| 认输说话 →: orange text, VoiceOver 认输说话，结束本次沉默点单, medium haptic, closes (body.wxml:16-18, js onGiveUp) | it was a red bordered destructive button. Now a plain orange text button with a 44 pt target; same label, haptic and close | FIX fixed |
| the clock resumes from `elapsedSeconds` and pauses in the background (js observers/pageLifetimes) | `seed` / `resume` / `stop` on scenePhase | SAME |

Count: SAME 4 · NATIVE-EQUIVALENT 0 · FIX fixed 5 · FIX blocked 0

### playkit-compare
App: `App/NativeR2/Games/NativeGameKitsC.swift` (`NativeGameCompareKit`), `Core/PlayCompareContracts.swift`.

| MP | App | verdict |
|---|---|---|
| skin `qadark`, no tries (playkit-compare/index.wxml:3) | shell; HUD skips compare | SAME (shell skin, lead) |
| `so__prompt` heading (wxml:6) | `nativePromptIsHeading` | FIX fixed |
| per side: small grey label, then rows in the given order (wxml:8-10, wxss:41) | Section header plus rows | SAME |
| row: the year in the sort numeral column (italic, ink while marked), the event text, 2 lines (wxml:17-18, wxss:43-44) | the year sat above the text as a caption. Now a leading italic heavy column (ink when marked), semibold text, 2 lines | FIX fixed |
| marked: `is-pick` ink ring; after a pass the marked rows are success-soft (wxml:12) | it showed a check only. Now the ink ring row background, success-soft after a pass, check in `successText` | FIX fixed |
| tap to toggle; locked once passed or finished (js onToggle) | same; also locked when the question changed (`stale`) | SAME |
| fb 全标对了 / 次数用完了，这次不扣生命 / 还没标对，再对照一遍 (wxml:23-25) | `statusSection`, same copy and colours | SAME |
| 继续 after a pass or once finished, otherwise 就标这些, disabled until something is marked (wxml:28-35) | shell continue `playkit.hangman.continue`; `primaryAction` | SAME |
| sent straight from the tap | `directActions[.compare]` | SAME |
| app only: 题目有变化 + 载入上次提交的标记 recovery | native recovery for a changed question | NATIVE-EQUIVALENT |

Count: SAME 6 · NATIVE-EQUIVALENT 1 · FIX fixed 3 · FIX blocked 0

### playkit-barter (+ utils/barter-plan.js)
App: `App/NativeR2/Games/NativeGameBarterMixerKits.swift` (`NativeGameBarterKit`, `NativeBarterIcon`), plan `Core/PlayKitBarterMixer.swift`, cooldown `Core/PlayKitG5KitParity.swift`.

| MP | App | verdict |
|---|---|---|
| skin `qadark`, tries = maxTries, used = attempts (playkit-barter/index.wxml:2-4) | shell HUD reads `maxTries` | SAME (shell skin, lead) |
| `bt__title` heading (wxml:6) | the shell drew the title and the kit drew it a second time as a headline. The kit copy is removed | FIX fixed |
| goals: ✓ green on success-soft when met, ✗ grey while open, red on danger-soft only after the server judged this plan (wxml:8-13, wxss:63-78, barter-plan.js view) | the icons were filled circles or an empty circle, with no tint. Now `checkmark` / `xmark`, success or danger text on a soft row, grey while open | FIX fixed |
| bag wraps across lines; 背包 only spoken (wxml:15-21, wxss:81-91) | it scrolled sideways under a visible 背包 header. Now an adaptive grid with no header and a 背包 accessibility label | FIX fixed |
| `bt__lost` X就不在背包里了 in --sub (wxml:22, wxss:107) | it used the warning colour. Now secondary | FIX fixed |
| offer card: key in an ink ring, dashed with the step number once used, give icon · give → get icon · get, dimmed to .38 when it cannot be used (wxml:24-39, wxss:148-180) | it was a plain number with no icons and the same look in every state. Now a ringed key (dashed with the step when used), small SF Symbol icons, .38 opacity when off | FIX fixed |
| tapping a used or blocked card: toast 这一步已经换过了 / 背包里还没有「X」(所需物品) (js onPick) | the button was disabled and said nothing. Now the tap shows the MP line under the cards | FIX fixed |
| 撤回上一步, off after a pass (wxml:41-43) | bold list button | NATIVE-EQUIVALENT (list button instead of underlined text) |
| `bt__wrong`: lastFeedback, or 还没换到X, bold danger (wxml:45, barter-plan.js wrongLine) | same rule, now bold | FIX fixed |
| cooldown: notice, button `Ns 后可重试`, spoken `N 秒后可提交` (wxml:46-54) | none (barter was not in the cooldown kinds). Now `PlayKitMistakeCooldownSource.kinds` holds `.barter`; the kit shows `playkit.cooldown.retryShort` / `a11ySubmit`; the notice comes from the shell | FIX fixed |
| 就这样换, hidden after a pass, sent straight away (wxml:52-54) | `primaryAction`, `directActions[.barter]` | SAME |
| re-entry shows `lastOrder` (js observer) | `onAppear` restore | SAME |
| pass: stage.win('') shows 通过 with no extra line | shell verdict | SAME (shell) |

Count: SAME 4 · NATIVE-EQUIVALENT 1 · FIX fixed 8 · FIX blocked 0

### playkit-mixer
App: `NativeGameBarterMixerKits.swift` (`NativeGameMixerKit`, `NativeMixerWave`).

| MP | App | verdict |
|---|---|---|
| skin `qadark`, tries = maxTries, used = 0 after a pass (playkit-mixer/index.wxml:4-5) | shell HUD | SAME (shell skin, lead) |
| `mx__title` heading (wxml:7) | the title showed twice (shell and kit). The kit copy is removed | FIX fixed |
| row: square dot (filled when picked), name, decorative wave; the picked row is bold ink on --soft, other rows --sub (wxml:10-22, wxss:71-94) | it used radio circles in the accent colour. Now an 8 pt square dot, bold ink label, soft row background, other rows secondary | FIX fixed |
| wave: ink bars at .82, .22 when muted with a dashed --sub strike (wxss:95-99) | it used tint bars and a solid strike. Now ink at .82/.22 with a dashed strike | FIX fixed |
| on/off switch plus a 静音 tag; a switch also picks the row and clears the red line (wxml:23-28, js onSwitch) | native `Toggle` plus 静音; same side effects | NATIVE-EQUIVALENT (system switch) |
| picking or switching plays a 1.8 s audio preview of the track (js `_previewTrack`) | none | FIX blocked: `PlatformAudioPlayback` plays a URL only after explicit consent to that exact source (`approveSelectedMedia`), so automatic previews are not allowed, and the server's mixer view sends no per-track audio (only id / label / muted) |
| `mx__fb` lastFeedback in `--accent` (wxml:32, wxss:108) | it used danger red. Now semibold in the stage tint (the shell sets `.tint` to the skin accent) | FIX fixed |
| wrong: soft red edge glow for 0.5 s, no shake (wxss:110-120) | it played an error haptic only. Now the track rows flash `dangerSoft` and fade out over 0.5 s (no animation under Reduce Motion), plus the haptic | FIX fixed |
| cooldown notice, `Ns 后可重试`, spoken `N 秒后可提交` (wxml:33-36, 55-58) | none. Now `.mixer` is in the cooldown kinds and the kit shows retryShort / a11ySubmit | FIX fixed |
| 就是这一轨: enabled only when the picked track is on, hidden once finished (wxml:55-58) | `primaryAction`, `canConfirm` | SAME |
| pass: 通过 stamp, tap to continue, then the 复原前 / 复原后 card (js onStampTap) | shell verdict, then `comparison` | SAME (shell) |
| 复原前 / 复原后 segments that play / stop, a waveform with a play head, captions (wxml:38-52) | segmented Picker plus `PlatformAudioHost` player, caption below | NATIVE-EQUIVALENT (system player with its own progress; the caption stays readable) |
| 这段音频放不出来 toast on an audio error | the `PlatformAudioHost` error state | NATIVE-EQUIVALENT |

Count: SAME 3 · NATIVE-EQUIVALENT 3 · FIX fixed 6 · FIX blocked 1

### scratch (cy-scratch + utils/scratch-progress.js)
MP `scratch` is a sub-component used by `playkit-slowtask` (body.wxml:25, threshold 0.4, label 今日进度) and `playkit-dailysign` (index.wxml:60, cover-color #C9CDD3). It is not a playkit kind. App counterpart: `App/DesignSystem/CYScratchCard.swift`, progress `Core/CYScratchProgress.swift`.

| MP | App | verdict |
|---|---|---|
| content always on screen under the cover (scratch/index.wxml:2-4) | the content is in a ZStack under the Canvas | SAME |
| cover fill `coverColor \|\| #8C8C8C` (index.js `_prepare`) | it used `CYNight.ink2` and could not be set by the caller. Now a `coverColor:` parameter defaulting to `#8C8C8C` | FIX fixed |
| `threshold` property default 0.55; bad values fall back to 0.45 (index.js properties; scratch-progress.js shouldReveal) | the init default was 0.45. It is now 0.55, and `clampThreshold` keeps the 0.45 fallback | FIX fixed |
| brush 16, destination-out erase (index.js `_erase`) | radius 16, `.destinationOut` stroke | SAME |
| progress from a sampled grid of cleared cells, 32-alpha tolerance (scratch-progress.js) | `CYScratchProgressTracker` grid, stride 16 | SAME |
| a light haptic every 5 moves, medium on reveal (index.js) | `.scratchRub` (120 ms throttled bucket), `.scratchReveal` | NATIVE-EQUIVALENT (throttled by time, not by move count) |
| VoiceOver 擦开看看：label (wxml:13-14) | `playkit.scratch.peekLabel` | SAME |
| 直接揭示 pill at the cover's bottom right, VoiceOver 直接揭示：label (wxml:15-17) | `CYPillButton` under the card, same label and hint | NATIVE-EQUIVALENT (44 pt button that does not hide the content) |
| reduced motion: no cover at all (index.js observer) | `isRevealed` includes reduceMotion | SAME |
| content is the bare slot (callers style it) | content in a glass card with a 140 pt minimum height | NATIVE-EQUIVALENT (the slowtask and dailysign lanes own the surrounding card) |

Count: SAME 5 · NATIVE-EQUIVALENT 3 · FIX fixed 2 · FIX blocked 0

App-only kinds: `.scratchCard` (`NativeGameScratchKit`) and `.jigsaw` (`NativeGameJigsawKit`, both in NativeGameKitsC.swift, legacy `PlayKitNewGameForms.swift`) have no MP component. MP `playkit-view.js` KIT_PRIORITY (lines 26-55) does not list `scratchCard` / `jigsaw` / `trueFalse` / `imageGuess`, so the server never sends them to the MP. They are left unchanged and reported to the lead.

### jigsaw
The MP has no jigsaw kit. There is no `playkit-jigsaw` component, nothing in KIT_PRIORITY, and the only 拼图 string in the repo is a template-art label (`utils/template-art.js:23`). Nothing to compare. The app's `NativeGameJigsawKit` is app-only (see above).

Count: SAME 0 · NATIVE-EQUIVALENT 0 · FIX fixed 0 · FIX blocked 0

### Sort group summary

| screen | SAME | NATIVE-EQUIVALENT | FIX fixed | FIX blocked |
|---|---|---|---|---|
| playkit-sort | 10 | 1 | 6 | 0 |
| playkit-classify | 7 | 1 | 3 | 0 |
| playkit-match | 3 | 1 | 6 | 0 |
| playkit-bingo | 7 | 2 | 3 | 0 |
| playkit-silentorder | 4 | 0 | 5 | 0 |
| playkit-compare | 6 | 1 | 3 | 0 |
| playkit-barter | 4 | 1 | 8 | 0 |
| playkit-mixer | 3 | 3 | 6 | 1 |
| scratch | 5 | 3 | 2 | 0 |
| jigsaw (no MP) | 0 | 0 | 0 | 0 |
| **total** | 49 | 13 | 42 | 1 |

Shared-file edits: `NativeGameScreenHost.swift` (the prompt heading in `nativeHeaderSections`, `directActions[.match]`) and `Core/PlayKitG5KitParity.swift` (cooldown kinds gain `.barter`, `.mixer`).
Strings: `tools/add_parity_g8_kits_sort_localizations.py`. Test: `PlayKitG5KitParityTests.testCooldownCoversBarterAndMixer`.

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

## Camera group (G8-kits): photocheck · scan · album · album-glass · objectcard · spin-card · cy-illus · journey-check · hidden · media-denied

MP truth: `chengyinhub-xcx/pages/playkit/components/<name>/index.{wxml,wxss,js}` on `origin/feature/wave2-integrated-1130`.
The path compared is the native r2 shell (`NativeR2Flags.games`). Stage frame, skin colours and the 通过 / 失败 overlay belong to the shell (lead section).
Strings: `tools/add_parity_g8_kits_camera_localizations.py`. Kit colours: `App/DesignSystem/CYCameraKitPalette.swift`; stage-skin tones (`CameraSkinSub`) read the lead's `nativeGameSkin`.

### playkit-photocheck (+ utils/media-denied.js)
App: `App/NativeR2/Games/CameraKits.swift` (`cameraOrdinaryPhotoCheck`, `CameraPhotoInput`, `CameraPhotoPlaceholder`), `App/PlayKitCameraPresentation.swift` (`PlayKitViewfinderFrame`), `App/PlayNativeDeviceProvider.swift` (system camera sheet), `Core/PlayKitCameraContracts.swift` (`PlayKitPhotoFrame.title`).

| MP | App | verdict |
|---|---|---|
| kicker `title \|\| '拍一张'` (index.wxml:5) | shell eyebrow `playkit.photo.kicker` / title | SAME |
| `pc__note` shotNote, body in `--sub` (wxml:6, wxss `.pc__note`) | was `.headline` ink → body in skin sub (`CameraSkinSub`) | FIX fixed |
| `pc__frame`: pending shot, else last photo, else dashed frame + camera icon on `--soft` (wxml:8-16) | last photo hidden while a fresh shot is pending (that shot shows in the capture section); empty → `CameraPhotoPlaceholder` (dashed, skin soft, camera glyph) | FIX fixed (was: no empty frame, both photos at once) |
| verdict ladder 这次没能审，先往下走 / 这次没能审，再拍一张 / 没拍照，已继续 / 已记录 / 机会用完了，这张先算过 / 这张过了 / 还差一点，再拍一张 (js:186-208) | `cameraPhotoVerdict` same order and copy | SAME |
| verdict colours `--ok` status-success, `--no` status-danger, none `--sub` (wxss `.pc__verdict*`) | was green / orange / secondary → `CameraVerdictTone` (#22C55E / #E5484D / skin sub); icons added | FIX fixed |
| `uploadFail` 上传失败，请重拍 / 提交失败，照片已保留 (js:168) | same copy in the capture section footer | NATIVE-EQUIVALENT (Form footer under the controls it explains) |
| uploadFail colour `pc__verdict--no` (wxml:19) | was default → `CYColor.dangerText` | FIX fixed |
| `pc__reason` lastReason via `tidyText` (wxml:20, js:191/207) | `cameraPhotoReason` (`PlayKitTerminalProjection.tidy`) | SAME |
| 照片已核验 only when `photoVerified` (wxml:21) | `playkit.photo.verified` | SAME |
| rewardNote XP_BADGE_ONLY (wxml:22) | `playkit.rewardNote.xpBadgeOnly` | SAME |
| 还能重拍 N 次 only with no verdict / reason / uploadFail, not record-only (wxml:23, js:217) | was missing the uploadFail condition → `!cameraPhotoUploadFailed` | FIX fixed |
| `pc__card` spin card when passed + card (inline CARD fallback, wxml:28-34) | `CameraObjectCardRevealView(inline: true)` (see objectcard / spin-card) | SAME |
| main button 拍一张 / 再拍一张 / 这一张已定 / 提交这张 / 重新提交 / 审核中… / 保存中… / 看一眼… (wxml:37-40) | `playkit.photo.capture` / `.again` / `.locked` / `nativeR2.gamesB.camera.uploadSubmit` / `.resubmit` / `.judging` / `.saving` / `.working` | SAME |
| `wx.chooseMedia` camera + album in one system sheet (js:257) | 拍一张 (system camera) + 选择照片 (PHPicker) side by side | NATIVE-EQUIVALENT (two system pickers; PHPicker needs no library permission) |
| — (MP uploads on 提交这张) | camera purpose dialog + 上传这张照片？ review | NATIVE-EQUIVALENT (iOS privacy disclosure before camera / upload) |
| 重拍 text button (wxml:41) | `nativeR2.gamesB.camera.retake` 重拍 bordered | SAME |
| 不拍照，继续 + modal 不拍照，继续？/ 这一站不留照片，直接往下走。/ 继续 / 再试试拍照 (wxml:43, js:290-296) | `playkit.photo.continueWithout` + `.skipConfirm.*` alert | SAME |
| media-denied 打开相机和相册 / 去设置 / 取消 (media-denied.js:4-9) | `ContentUnavailableView` 打开相机和相册 + 去设置 | SAME |
| media-denied content 点右上角「···」→「设置」… (media-denied.js:6) | 在设置里打开相机，或从相册选一张 | NATIVE-EQUIVALENT (iOS Settings path; WeChat menu does not exist) |
| `pcv` outline at `frameOpacity` (wxml:53-55) | `PlayKitViewfinderFrame` overlay on the system camera, same opacity | SAME |
| `pcv__tip` 「{title \|\| 这一景} —— 把它套进轮廓里」 (wxml:56) | was missing → glass pill on the viewfinder (`playkit.photo.frameTip %@` / `.frameTip.scene`) | FIX fixed |
| shutter / 退出取景 / toasts 这张没拍上，再按一次 · 相机拍不出来… · 取景器无法打开… · 没拿到照片 (wxml:57-61, js:317-346) | system camera shutter / Cancel; failures through `PlayExperienceIssueView` | NATIVE-EQUIVALENT (UIImagePickerController controls) |
| — | app-only 第 n/3 步 footer | FIX fixed (removed; not in MP) |
| stage skin qadark (wxml:3) | shell skin | SAME (shell skin, lead) |

SAME 12 · NATIVE-EQUIVALENT 5 · FIX fixed 7 · FIX blocked 0

### playkit-scan
App: `CameraKits.swift` (`CameraScanInput`, `cameraScanForm`, `CameraScanBubble`), `NativeGameScreenHost.swift` (title / aim / match note, shared, unchanged), `PlayKitCameraPresentation.swift` (`PlayKitCameraOverlayButton`), `App/PlayKitSpatialRevealView.swift`, `PlayKitSpatialAssets.swift`, `PlayKitGLBAssets.swift`.

| MP | App | verdict |
|---|---|---|
| `sc__q` title, default 扫描这一站的二维码 (wxml:9, js:20) | host title / `playkit.scan.title` | SAME |
| `sc__sub` 仅确认这一站的任务码 (wxml:11) | `playkit.scan.matchNote` | SAME |
| square frame with corner brackets + scan line, tap = `wx.scanCode` (wxml:17-26) | 扫一扫 button → VisionKit `DataScannerViewController` (still-photo + Vision fallback) | NATIVE-EQUIVALENT (system live scanner) |
| scanned code goes straight to SUBMIT_SCAN; same code retried after 6 s (js:140-176) | auto-submit on code + 扫到了，提交看看。/ 提交 kept for re-sending the same code | NATIVE-EQUIVALENT (VisionKit returns the same code again without an onChange; the button is the retry) |
| 语音 bubble: play/pause, 7-bar wave, N″ (wxml:29-38) | `PlatformAudioHost` + N″ | NATIVE-EQUIVALENT (system audio control) |
| 语音 reply as `sc__sub` small grey (wxml:39) | was headline → footnote secondary centred | FIX fixed |
| 图片 picture or 扫完给的那张图 (wxml:42-45) | `artwork` / `playkit.scan.imagePending` | SAME |
| 图片 / 文字 reply in the white bubble, black text (wxml:46,112; wxss `.sc__bub`) | was plain headline in stage ink → `CameraScanBubble` white / black, 14 pt radius | FIX fixed |
| 显形 pill: title, 对准这一站的码, match note (wxml:66-70) | host title + `playkit.scan.aim` + match note | SAME |
| 显形 overlay floats in over the live camera after the scan (wxml:74-77) | `PlayKitCameraOverlayButton` auto-opens the camera overlay when camera access is already granted; reply in the bubble | NATIVE-EQUIVALENT (camera opens only after an explicit purpose when not yet authorised) |
| `sc__camoff` 相机没开成。用微信扫一扫这一站照样能过。 + 去设置 + 用微信扫一扫 (wxml:79-86) | 相机没开成。 + issue + 去设置; 扫一扫 above retries | NATIVE-EQUIVALENT (no WeChat 扫一扫 on iOS) |
| AR pill 对着地面慢慢移动手机 / 点一下屏幕，把它放在这儿 / 对准这张图 + marker image + 看不到？改成叠图 (ar-gate.js:28-31, wxml:100-107) | same keys in `PlayKitSpatialSurfaceHost` | SAME |
| AR pill title `titleText` (wxml:103) | nav title was 空间显形 → the scan title (default 扫描这一站的二维码) | FIX fixed |
| AR 15 s give-up (js:22) | `.task` 15 s fallback | SAME |
| AR starts automatically (js:196-210) | 打开空间视图 + purpose dialog | NATIVE-EQUIVALENT (ARKit camera only after a stated purpose) |
| toast 没读到码 (js:153) | VisionKit never returns an empty code | NATIVE-EQUIVALENT |

SAME 6 · NATIVE-EQUIVALENT 7 · FIX fixed 3 · FIX blocked 0

### playkit-album
App: `CameraKits.swift` (`CameraAlbumView`), host `App/PlayAdvancedView.swift` (album sheet, CTA flow, unchanged), `App/PlayAreaPopupCloseSurfaces.swift` (`PlayKitAlbumRetryModal`), `CYCameraKitPalette`. `App/PlayKitAlbumView.swift` is the flag-off fallback only.

| MP | App | verdict |
|---|---|---|
| title `title \|\| '相册'` (wxml:6) | same | SAME |
| glass ring (wxml:7) | see album-glass | NATIVE-EQUIVALENT |
| count `n / N` (wxml:8) | same, monospaced | SAME |
| photo line, then 照片已提交，相册仅供查看，不能再更换 (wxml:11-12) | same order and copy | SAME |
| status lines 照片审核中 / 照片未通过审核 / 网络或服务暂时异常… / 这张照片没能上传，请重新选择照片 (wxml:14-17) | `PlayKitAlbumUploadState.lineKey` | SAME |
| CTA ladder 查看/重试审核 / 重试上传这张照片 / 重新提交照片 / 重新选择照片 / 拍照或选择照片完成相册 (wxml:19) | `ctaKey` | SAME |
| 重新选择照片 second action (wxml:20) | `offersReselect` | SAME |
| review modal 查看/重试审核 copy (js:59) | `PlayKitAlbumRetryModal` | SAME |
| chooseMedia camera + album (js:73) | confirmationDialog 拍照 / 从相册选择 | NATIVE-EQUIVALENT (action sheet) |
| auto-close 1.2 s after finishing while open > 0.5 s (js:40-46) | same in `.onChange(of: projection.done)` | SAME |
| background `--alb-bg` #F4F4F6, ink #1C1C1E, sub ink@.45; in theme look bg / ink / mute (wxss:1-27, look-tokens.wxss:16) | was the game domain page colour → `CYCameraKitPalette.albumBg/Ink/Sub(look)`, light scheme outside a theme | FIX fixed |
| CTA dark ink capsule with bg text (wxss `.album__cta`) | was accent `.borderedProminent` → ink-tinted capsule, bg text | FIX fixed |
| 收起相册 dark capsule; ghost ink outline while the CTA shows (wxss `.album__back*`) | was always `.bordered` → prominent ink capsule / ink-outlined capsule | FIX fixed |
| edge swipe back (wxml:3-5) | sheet swipe-down / Back | NATIVE-EQUIVALENT |

SAME 8 · NATIVE-EQUIVALENT 3 · FIX fixed 3 · FIX blocked 0

### album-glass (+ utils/album-lens.js)
App: `CameraAlbumView` pager.

| MP | App | verdict |
|---|---|---|
| canvas ring, cards turn 120°/step, curved-glass chromatic edges (album-lens.js:13-76) | `TabView(.page)` one-up pager | NATIVE-EQUIVALENT (system pager; no per-frame canvas, respects Reduce Motion) |
| ring wraps (album-lens.js:17-21, index.js:228) | side taps and VoiceOver adjust wrap | SAME |
| tap left / right side switches (wxml:4) | `SpatialTapGesture` left 30% / right 70% | SAME |
| aria 相册，左右滑动或轻点两侧切换 (wxml:4) | `playkit.album.carousel` + value 第 n 张，共 N 张 | SAME |

SAME 3 · NATIVE-EQUIVALENT 1 · FIX fixed 0 · FIX blocked 0

### playkit-objectcard
App: `CameraKits.swift` (`cameraObjectCardForm`, `CameraObjectCardProcessingSection`, `CameraObjectCardRevealView`), bottom pill in `NativeGameKitsB.swift` (`nativeKitSubmitB` `.photoCheck`), `App/ObjectCardViews.swift` (`ObjectCardArtwork`).

| MP | App | verdict |
|---|---|---|
| cam head 把物品放进框里 + hints 居中 / 明亮 / 清晰 (wxml:9-14, js:150) | section header `playCard.frameHint` + footer `playCard.tips` | SAME |
| live camera + album square + shutter + close (wxml:18-36) | 拍一张 / 选择照片 system pickers; shell 退出 | NATIVE-EQUIVALENT |
| 相机无法打开，可以从相册选一张 (wxml:20, js:190) | denied state with 选择照片 | NATIVE-EQUIVALENT |
| 处理中… · 背景越干净，效果越好, spinner (js:198) | `CameraObjectCardProcessingSection` | SAME |
| 45 s 这次没等到结果，再拍一次 (js:203) | same timeout and copy | SAME |
| retry 还差一点，再拍一张 + lastReason (js:231) | photocheck verdict + reason under the frame hint | SAME |
| notes 这张过了 / 这次没能审，先往下走 / 机会用完了 + 这张先算过 (js:126-242) | same three notes | SAME |
| 成功！ then info form 名称 · 分类 · 物品信息 · 地点 · 已收进藏品册 (· 3D 生成中…) (wxml:48-68) | GroupBox 成功！ + same rows + footer | SAME |
| dissolve particles / object lift (js:252-349) | fade + success haptic | NATIVE-EQUIVALENT (no particle canvas; Reduce Motion safe) |
| pill 保存 on a fresh reveal, 完成 on revisit, 继续 under a note (js:242-248) | was 完成 → 保存 (the app's receipt only exists for this submission), 继续 under a note | FIX fixed |
| revisit with a card from state (js:123) | the state refresh carries no card (`PlayObjectCardReceiptCache` only accepts the submission's receipt) → 这张过了 note | FIX blocked (backend contract: no card on read-back) |
| preview toast 试玩只看样子，不拍照也不判定 (js:156) | no editor preview in the player app | NATIVE-EQUIVALENT (N/A) |

SAME 6 · NATIVE-EQUIVALENT 4 · FIX fixed 1 · FIX blocked 1

### cy/spin-card
App: `CameraObjectCardRevealView(inline: true)`, `CardTiltReader`, `ObjectCardArtwork`.

| MP | App | verdict |
|---|---|---|
| card face photo, title + caption on the card (wxml:13-28) | was caption only (title in a 名称 form row) → title headline + caption under the artwork, no form inline | FIX fixed |
| inline head = photocheck verdict 这张过了 (photocheck wxml:18) | GroupBox label was 成功！ → 这张过了 in success colour | FIX fixed |
| broken 这张卡 / 照片没读出来 (wxml:20-23) | `brokenTitle` → `playCard.thisCard` / `playCard.photoUnreadable` | SAME |
| drag 30 px per frame, N frames (js:171) | `DragGesture` 30 pt per frame + previous / next buttons + n / N | SAME (buttons are the VoiceOver / 44 pt path) |
| hint 拖动转一圈 only with >1 frame; 加载中 while preloading (wxml:40-41) | `playCard.dragHint` only with frames; per-frame loading in `ObjectCardArtwork` | NATIVE-EQUIVALENT |
| single frame follows tilt (js) | `CardTiltReader` ±11°, off under Reduce Motion | SAME |
| foil / sheen layers (wxml:17-18) | none | NATIVE-EQUIVALENT (decorative; no motion layer) |
| aria 立体藏品卡 {title} (wxml:6) | `playCard.spinLabel %@` | SAME |
| 已收进藏品册 (· 3D 生成中，稍后在藏品册里转着看) (photocheck wxml:33) | footer `playCard.saved` / `.savedGenerating` | SAME |

SAME 5 · NATIVE-EQUIVALENT 2 · FIX fixed 2 · FIX blocked 0

### cy-illus
No camera-group kit renders it. MP users: `playkit-accusation` (answer group), `play-verdict`, `chapter-flip`, `play-stage.wxml`, `theme-backpack.wxml` (shell / lead / story).

| MP | App | verdict |
|---|---|---|
| decorative style-B illustration, `aria-hidden`, enter + idle motion, Reduce Motion = final state (index.js:1-30, index.wxml:1) | not used by any camera kit; owners draw their own art | NATIVE-EQUIVALENT (N/A to this group; see answer group / lead for its users) |

SAME 0 · NATIVE-EQUIVALENT 1 · FIX fixed 0 · FIX blocked 0

### playkit-journey-check
Renders outside the kit shell: story list via `App/PlayExperienceView.swift:1664` → `ChanceJourneyCheckView` in `App/NativeR2/Games/ChanceKits.swift` (shared with the chance lane; four surgical edits). `App/PlayJourneyContentViews.swift` is the flag-off fallback.

| MP | App | verdict |
|---|---|---|
| kicker 检定 · {skill} / 检定 (wxml:7) | `journey.check.kicker %@` / `.kickerPlain` | SAME |
| tiers 简单 / 标准 / 困难, chosen lit (wxml:9-13) | three Labels, checkmark + tint on the chosen one | NATIVE-EQUIVALENT |
| tags 优势 / 劣势 (wxml:14-17) | same copy | SAME |
| tag colours success / danger (wxss:27-28) | was default → success / danger | FIX fixed |
| DC track 1-20 (wxml:20-26) | `Gauge` + 达成值 T，难度 D label | NATIVE-EQUIVALENT |
| D20 canvas, hidden once settled (wxml:30-33) | `DiceD20CanvasView` until the total, gone when settled | SAME |
| 条件修正 rows 生效 / 未生效 ±n before the roll (wxml:36-44) | `journey.mods.title` section, problem mods only before a receipt | SAME |
| 检定明细已隐藏 (wxml:48) | `journey.detailsHidden` | SAME |
| total, 两颗取 K · 达成值 T · 难度 D (wxml:52-55) | `journey.summary.two/one` | SAME |
| nat tag 天然 20 (gold #F2C14E) / 天然 1 · 手滑了 (sub) (wxml:54, wxss:92-93) | was plain → bold, gold for CRIT, secondary otherwise | FIX fixed (colour) |
| 过线 N 点 / 正好过线 / 差 N 点 (js:32) | `journey.margin.*` | SAME |
| margin colour `jc__verdict--ok/--no` (wxss:101-102) | was default → success / danger | FIX fixed |
| breakdown rows / applied mods (wxml:59-70) | breakdown section / mods section | SAME |
| 还剩幸运，可以重掷一次 (wxml:71; r5 copy unused in the kit shell, r5=false) | `journey.rerollHint` | SAME |
| 判定中 while pending (wxml:72) | `journey.working` 请稍候… progress | NATIVE-EQUIVALENT (ProgressView) |
| settle 过线了 / 没过线 big, ok / no colour (wxml:77, wxss:100-102) | was headline default → title2 black weight, success / danger | FIX fixed |
| text, 代价 · label, 生命 N, 幸运 N, 力竭了，先找地方休整 (wxml:78-84) | text, 代价 row, hp / luck rows, exhausted | SAME |
| 查询原检定结果 (wxml:90) | `journey.recover` | SAME |
| 按住摇骰，松手掷出 / 摇……松手掷出 / 骰子在转 (wxml:91-96) | 掷骰 tap + shake; 骰子在转 progress | NATIVE-EQUIVALENT (one tap is the system primary action) |
| 重掷 + 判定 (wxml:97-102) | same buttons | SAME |
| 继续 on the settle screen (wxml:105) | `journey.continue` only when settled (or actions unavailable) | SAME |

SAME 13 · NATIVE-EQUIVALENT 4 · FIX fixed 4 · FIX blocked 0

### playkit-hidden
App: `App/NativeR2/Games/NativeGameKitsB.swift` (`nativeHiddenObjectB`, `hiddenFoundDots`); verdict line 全找到了 in `NativeGameVerdictLine` (lead).

| MP | App | verdict |
|---|---|---|
| title (wxml:5) | shell title | SAME |
| scene, image aspect-fit, tap → point % (wxml:7-13, js containFrame) | fitted image, `SpatialTapGesture` → `imagePoint` | SAME |
| aria 在图上点中藏起来的目标 (wxml:9) | was 在图里找一找 → `playkit.hidden.sceneTarget` (hint kept) | FIX fixed |
| empty scene: drawn picture placeholder on #0D0D10 (wxml:16-18) | 寻物图还在路上 empty state / skeleton | NATIVE-EQUIVALENT (ContentUnavailableView) |
| found dot: solid 14 px status-success + 64 px ring flash (wxss `.hd__dot`) | was 28 pt white-stroked green@.6 → solid 14 pt #22C55E | FIX fixed |
| chips, found ones with success border (wxml:26-28) | rows with checkmark, found in green + selected trait | NATIVE-EQUIVALENT (list rows) |
| — | section header 要找的东西 | NATIVE-EQUIVALENT (Form header for VoiceOver structure) |
| `hd__prog` n / total, label size, `--sub` (wxml:29, wxss:51) | was headline ink → footnote in skin sub | FIX fixed |
| `stage.win('全找到了')` under 通过 (js:64,83) | was an extra in-kit label → removed; the shell verdict line draws it | FIX fixed |
| skin `hidden` (wxml:1) | shell skin | SAME (shell skin, lead) |

SAME 3 · NATIVE-EQUIVALENT 3 · FIX fixed 4 · FIX blocked 0

### Group summary

| screen | SAME | NATIVE-EQUIVALENT | FIX fixed | FIX blocked |
|---|---|---|---|---|
| playkit-photocheck (+ media-denied) | 12 | 5 | 7 | 0 |
| playkit-scan | 6 | 7 | 3 | 0 |
| playkit-album | 8 | 3 | 3 | 0 |
| album-glass (+ album-lens) | 3 | 1 | 0 | 0 |
| playkit-objectcard | 6 | 4 | 1 | 1 |
| cy/spin-card | 5 | 2 | 2 | 0 |
| cy-illus | 0 | 1 | 0 | 0 |
| playkit-journey-check | 13 | 4 | 4 | 0 |
| playkit-hidden | 3 | 3 | 4 | 0 |
| **total** | 56 | 30 | 24 | 1 |

## Chance group (G8-kits): coinflip · diceroll · random · branch · musiccorner · dailysign · blindtaste

MP truth: `chengyinhub-xcx/pages/playkit/components/playkit-<name>/index.{wxml,js,wxss}` (feature/wave2-integrated-1130),
`pages/play/utils/playkit-view.js` (segment → kit), `pages/playkit/components/playkit/index.wxml` (bindings),
backend `AdvancedGameRuntimeServiceImpl.java` (which fields exist). App path: `NativeGameShell` →
`NativeGameScreenHost.nativeControls` → `NativeGameKitsB.nativeControlsB` / `nativeKitSubmitB`.

Colours: coinflip, diceroll (d6), random and dailysign paint their **own** field in MP. Their values now live in
`App/DesignSystem/CYChanceKitPalette.swift` (copied 1:1 from the wxss) and read `@Environment(\.cyThemeLook)` where the
MP reads `var(--pk-embed-*, fallback)` / `var(--lk-*, fallback)`. Everything else is the stage skin (shell, lead).

Kicker rule found here: `playkit-view.js:948-970` binds `kicker: seg.kicker || ''` and the backend only puts `kicker` when
the merchant wrote one (`putText`), so the component defaults (抛一次，认结果 / 掷到几就做第几件事) never show. Only d20 has
an explicit fallback in the wxml (`kicker || 'D20 检定'`).

### playkit-coinflip

App: `App/NativeR2/Games/ChanceKits.swift` `ChanceCoinFlipKit` (l.15), `ChanceCoinFace` (l.164); bar: `NativeGameKitsB.swift` `case .coinFlip` (no button).

| MP | App | verdict |
|---|---|---|
| `index.wxml:1` stage, 退出 | shell | SAME (shell, lead) |
| `index.wxss:220-221` field `var(--pk-card-bg, var(--pk-embed-bg, #000))`, ink `var(--pk-embed-ink, #f2f3f5)`; inline transparent | row background `coinField(look)` / ink `coinInk(look)`; inline clear | FIX fixed (was default list row, tinted symbol) |
| `index.wxml:5` kicker `{{kicker}}` (= `seg.kicker \|\| ''`) | kicker only when the server sends one, caption heavy, opacity .5 | FIX fixed (showed default 抛一次，认结果 as section header) |
| `index.wxml:7-15`, `wxss:232-266` silver knurled coin, faces.js: heads = name/action on the rim + logo relief, tails = code | `ChanceCoinFace`: conic silver stops, key light, rim shade, relief rings; heads name + action + seal mark, tails `qrcode` | FIX fixed (was sun / moon SF symbol in tint) · engraving NATIVE-EQUIVALENT (SF Symbols for the logo / code art) |
| `wxss:241` idle spin 9 s around X with −9° tilt; Reduce Motion still | `TimelineView` idle turn, `rotation3DEffect` −9° Y; Reduce Motion static | FIX fixed |
| `index.js:108-125` flip 6–8 turns over 2.2 s `cubic-bezier(.2,.62,.14,1)` around the horizontal axis, lands heads 0° / tails 180° | `settle(old:next:)` animatable angle, same curve and turns | FIX fixed (was a symbol replace + pulse) |
| `cf__big` 正面还是反面？ / 翻着… / face label | same keys | SAME |
| `cf__lab` before: `正面 · 动作\n反面 · 动作`; spinning: empty; after: the action | same, in the field | FIX fixed (a separate always-on faces list stayed after the flip) |
| `cf__hint` 摇一摇手机 → 再摇一次, always visible | same, always | FIX fixed (hidden when disabled) |
| tap anywhere / shake, aria 摇一摇手机，或点屏幕抛一次 | `onTapGesture` + `cyOnShake`, hint, button trait, `accessibilityAction` | SAME |
| `cy-celebrate` burst + medium haptic on settle | `CYBurst(.confetti)` + success haptic | SAME |
| no verdict screen (settled event only) | `NativeGameKits.ownsOutcome` | SAME |

SAME 5 · NATIVE-EQUIVALENT 1 · FIX fixed 6 · FIX blocked 0

### playkit-diceroll (d6 full screen / d6 inline / d20) + utils/d20-renderer.js

App: `ChanceKits.swift` `ChanceDiceRollKit` (l.216, `d6Body` l.250, `d20Body` l.335), `ChanceDiceTapTarget` (l.423), `ChanceDie` (l.443); `App/DiceD20View.swift` `DiceD20CanvasView` (port of d20-renderer.js); bar `NativeGameKitsB.swift` `case .diceRoll`; shake `App/DesignSystem/CYDiceGestures.swift` `cyOnShake`.

| MP | App | verdict |
|---|---|---|
| `wxss:32-34` floor `var(--pk-embed-bg, radial #f6eaea → #f3f0ee → #f1f1ef)`, ink `var(--pk-embed-ink, #2a2540)`; inline `dzi` same (`:164-165`) | `EllipticalGradient(diceFloorStops)` or look bg; `diceInk(look)` | FIX fixed (was list row + tint) |
| `wxss:61-89` die #f8f6f3, pips #2a2540 on a 3×3 grid, shadow; `dz__sh` floor shadow | `ChanceDie` (MP `PIPS` layout), ellipse shadow (full screen) | FIX fixed (was `die.face.N.fill` in tint) |
| `index.js:288-304` before the roll each die shows 1 | 1-pip die × `diceCount` | FIX fixed (was empty squares) |
| `dz__k` `{{kicker}}` (= `seg.kicker \|\| ''`) | only the server kicker | FIX fixed (default 掷到几就做第几件事 shown) |
| `index.js:177-202` roll 900 ms (`dz-roll`), sum hidden until the dice stop; Reduce Motion instant | `tumble(old:next:)` 720° spin 0.9 s, sum hidden while `rolling` | FIX fixed |
| `dz__sum` display, `dz__sub` 摇一摇，把骰子扔出去 / task / 摇到 N / `a + b，两颗只比大小` | same keys | SAME |
| `dz__hint` 摇一摇手机 / 再摇一次 (full screen, always) | same, always (full screen only) | FIX fixed (hidden when disabled) |
| full screen: **no button**, tap the floor, aria 摇一摇手机，或点屏幕扔一次 | floor is the tap target (`ChanceDiceTapTarget`), hint `playkit.dice.tapHint`; `nativeKitSubmitB` returns nil | FIX fixed (had a 掷骰子 bottom button) |
| inline: 掷骰子 / 掷出去了…, aria 摇一摇手机，或点这里掷骰子 | bar button, `accessibilityLabel` `playkit.dice.inlineA11y` | FIX fixed (aria) |
| shake in both d6 layouts (owner 2026-11-10), none in d20 | `cyOnShake` d6 only | SAME |
| d20 skin `qadark` | shell skin | SAME (shell skin, lead) |
| `wxml:13` title `kicker \|\| 'D20 检定'` | title2 bold header | SAME |
| `wxml:14-18` meta: 优势 · 取高 / 劣势 · 取低 / 普通 · `DC n` · `加值 ±n` in `--sub` | one caption row, skin `sub` | FIX fixed (was LabeledContent rows with an invented 掷法 label) |
| `wxml:20-21` 3D D20 canvas (tumbles while rolling, settles on the kept face) | `DiceD20CanvasView` with `rolling` / `animationStart` | FIX fixed (was SF `dice` / bare numbers) |
| stage aria 二十面骰旋转中 / 本次骰点：… / 立体二十面骰 | `playkit.d20.a11y.*` | FIX fixed |
| `wxml:23-24` 骰子暂时无法显示。重试显示 (canvas init failure) | SwiftUI `Canvas` cannot fail to mount | NATIVE-EQUIVALENT |
| `wxml:26-29` outcome hidden until the die lands: total + result text; 检定成功 / 失败 only in the aria | total `dataXL` + text after the 1.2 s (+0.6 s two dice) settle; aria `总分 N，检定成功/失败` | FIX fixed (visible 检定成功 label, 合计 row, shown before landing) |
| `wxml:19` 试玩，不计成绩 (`preview`, always false in play) | — | SAME (not reachable) |
| `wxml:32-35` 掷 D20 / 正在掷骰… / 继续 (closes) | bar | SAME |

SAME 6 · NATIVE-EQUIVALENT 1 · FIX fixed 13 · FIX blocked 0

### playkit-random

App: `ChanceKits.swift` `ChanceRandomKit` (l.476, `fan` l.577, `cardFace` l.622, `detailSection` l.655); `App/DesignSystem/CYDrawCardArt.swift` (art.js).

| MP | App | verdict |
|---|---|---|
| `index.wxml:1` stage skin `draw` around the deck | shell skin | SAME (shell skin, lead) |
| `index.js:74,81-84` field rotates `THEMES` by card position: #0b6adc / #d99a16 / #c5372f; in a theme look bg / `--lk-card` / `--lk-pop`; `.dk` ink `var(--pk-embed-ink, #fff)` | `deckTheme(current, look:)` row background, `deckInk(look)` | FIX fixed (no field, system card) |
| colour wipe .95 s (Reduce Motion: swap) | `.animation(.easeInOut(0.95))` on the field, nil with Reduce Motion | NATIVE-EQUIVALENT (cross-fade instead of the elliptical clip wipe) |
| `dk__deckname` caption, opacity .7, on the field | same, in the field | FIX fixed (was a section header) |
| `wxss:44-79` three-card fan: −2.2°; +5 % / −2 % 2° .985; +9 % / −4 % 5.5° .97; card `var(--lk-card, #e6e3e4)`, ink `#111114`, shadow | `fan(_:current:)` same transforms, `cardFace(look)`, `cardInk(look)`, `cardShadow` | FIX fixed (was a paged `TabView` of system cards) |
| `dk__tag` 这一关 / 还没翻开 in `--lk-dim #3c4043` on `--lk-ctl #e0dede` | same | FIX fixed |
| `dk__h` title; `dk__line` body large, 5 lines; `dk__art` whole or a corner mark | same | SAME |
| drag: card follows 30 %, sinks 2 %, tilts −2.2 → +4.8°; left past 22 % = 换一张, right = 就这张 | `DragGesture` with the same damping and `swipeRatio` 0.22 | FIX fixed (right swipe went to the previous card) |
| fold-out of the leaving card (`dk-fold`) | fan re-orders with a 0.9 s `timingCurve(.5,.05,.25,1)` | NATIVE-EQUIVALENT |
| `dk__act` 换一张 (left, chevrons) / 就这张 (right) in field ink | borderless buttons in field ink, 44 pt, VoiceOver labels | FIX fixed (bordered / prominent system buttons) |
| face-down card → DRAW (server picks the content) | `open(_:)` → `submit("DRAW")` | SAME |
| haptics light (next) / medium (open) | `.sensoryFeedback` light on `current`, medium on `opens` | SAME |
| `dk__detail` paper `var(--lk-card, #f1f0f0)` / ink `#1f1f1f`; pill 这一关; title; rule in the field colour; body `--lk-dim`; 回到牌堆 (aria 收起详情) | `detailSection(_:theme:)` same colours / order / a11y | FIX fixed (info chip, system colours, no rule) |
| opening on a drawn card shows its detail; a new draw opens it | `onAppear` / `onChange(drawn.count)` | SAME |

SAME 6 · NATIVE-EQUIVALENT 2 · FIX fixed 9 · FIX blocked 0

### playkit-branch

App: `App/NativeR2/Games/ChoiceKits.swift` `ChoiceBranchKit` (l.10); bar `NativeGameKitsB.swift` `case .branch`.

| MP | App | verdict |
|---|---|---|
| `index.wxml:4` skin `branch`, 限时 bar (`limitSeconds`) | shell skin + `NativeGameLimitBar` | SAME (shell skin, lead) |
| `br__q` title, display size, weight 900 | `.title.weight(.black)` | FIX fixed (was `.headline`) |
| `br__story` body, section-title size, line-height 1.85, line breaks kept | `.title3`, `lineSpacing(8)` | FIX fixed (was `.body`) |
| options = hairline rows `n` + label; pick, can change; selected row soft + ink; `is-off` after confirm / not writable | inline `Picker` rows `n · label` (checkmark = selected), disabled when not writable / busy | NATIVE-EQUIVALENT (system single-choice list, VoiceOver selected state) |
| single option (feedback 继续) confirms on tap | button row → `CHOOSE` | SAME |
| 确认选择 only with > 1 option and not ended, disabled without a pick / not writable | bar `nativeKitSubmitB` | SAME |
| no options and not ended: nothing extra | nothing extra | FIX fixed (removed invented 前面的路还没有分岔，稍等片刻。 state) |
| `br__end` 结局 | `playkit.branch.endMark` | SAME |
| end: `stage.win(body, { neutral: true })` neutral verdict overlay | branch is in `ownsOutcome`: no shell verdict | FIX blocked — shell-level (neutral verdict overlay with the body line); reported to lead |
| `faceDownRitual` page overlay | — | FIX blocked — page-level (play page lane, see docs/parity-g5/kits.md #21) |

SAME 4 · NATIVE-EQUIVALENT 1 · FIX fixed 3 · FIX blocked 2

### playkit-musiccorner

App: `ChoiceKits.swift` `ChoiceMusicCornerKit` (l.80); player `App/PlatformConsumerViews.swift` `PlatformAudioHost`; eyebrow `NativeGameScreenHost.nativeDefaultEyebrow`.

| MP | App | verdict |
|---|---|---|
| half sheet (`cy-sheet`) / inline block | shell list / embedded | SAME (shell) |
| `pk-eyebrow` 治愈音乐角 (kit.eyebrow never set → default) | shell `playkit.music.eyebrow` | SAME (shell) |
| `pk-pill--ok` 到点 when `arrived` — `playkit-view.js:774-785` never sets it | not drawn | FIX fixed (app showed 到点 from `raw.arrived`) |
| `pk-title` | shell header | SAME |
| player card: play/pause (aria 播放/暂停店主的歌单), 17 waveform bars, `trackName · pos / dur` | track row (default 店主的歌单) + duration, `PlatformAudioHost` play / pause / progress / retry | NATIVE-EQUIVALENT (system audio controls; waveform → progress) |
| `pk-desc` hint fixed 坐下来，听完这一首 (`playkit-view.js:784`) | always `playkit.music.hint` | FIX fixed (server `hint` could replace it) |
| `mc__track` progress | inside `PlatformAudioHost` | NATIVE-EQUIVALENT |
| `--cy-color-playkit-music` purple accents | system tint / skin | NATIVE-EQUIVALENT (purple is a restricted token in the app design contract) |
| 继续 (secondary, closes, never judged) | bar 继续 (`dismiss`) | SAME |

SAME 4 · NATIVE-EQUIVALENT 3 · FIX fixed 2 · FIX blocked 0

### playkit-dailysign + utils/dailysign-poster.js

App: `ChoiceKits.swift` `ChoiceDailySignKit` (l.124, `tearGesture` l.220, `slip` l.273); bar `NativeGameKitsB.swift` `case .dailySign`; scratch `App/DesignSystem/CYScratchCard.swift`.

| MP | App | verdict |
|---|---|---|
| `ds__nav` close + 今日城市签 / date | shell toolbar + slip head | SAME (shell) |
| 「纸的世界」 colours: paper #FFFFFF, ink #17191C, ink2 #5B6169, faint #8A9099, dashed rule #D7DAE0, poem block #F5F6F8 — same in every theme | `CYChanceKitPalette.slip*`, row background paper, light scheme, dashed `rule` | FIX fixed (was system background / `.secondary`, dark in dark mode) |
| printer + slot + stub (decor) | — | NATIVE-EQUIVALENT (decorative metal art; the slip itself carries the content) |
| `index.js:96-113` 出票中 1.5 s → 按住小票，往下拉; Reduce Motion / claimed start torn | `open()` same timings and skip rule | FIX fixed (app always started torn) |
| drag down: paper follows ×0.7, tilts ≤ 9°, ≥ 80 pt tears (medium haptic), else springs back | `tearGesture`, `tearDistance` 80 / `dragDamp` 0.7 | FIX fixed |
| 撕不下来？点这里 (aria 直接撕下小票) | footer button, 44 pt | FIX fixed |
| `ds__lock` 先撕下来 over the scratch until torn (cover #C9CDD3, text #6E747D) | lock block in `slipCover` / `slipCoverInk` | FIX fixed |
| slip rows: 出发 address (opens map) + time · 签号 NO. 0000 + 你是第几位 · 留签人 / 留于 defaults · photo + `X 拍的` · 留给你的一句 | same order and keys | SAME |
| `cy-scratch` cover `#C9CDD3`, threshold .55 → 刮开今日签文 | `CYScratchCard(coverColor: slipCover)` threshold .55 (also the flag-off `PlayKitDecisionProgressViews.swift` ticket) | FIX fixed |
| barcode (seeded by serial) | — | NATIVE-EQUIVALENT (decor, aria-hidden in MP) |
| 收下这张签 after reveal → `CLAIM_DAILY_SIGN {}`; then 出发 (closes, not inline) | bar | SAME |
| 保存到相册 / 生成中… / 签卡生成失败，再试一次 (canvas poster) | `ShareLink` of an `ImageRenderer` slip (Save Image), retry on failure | NATIVE-EQUIVALENT (system share sheet saves to Photos without a custom permission flow) |

SAME 3 · NATIVE-EQUIVALENT 3 · FIX fixed 7 · FIX blocked 0

### playkit-blindtaste

App: `NativeGameKitsB.swift` `ChoiceBlindTasteKit` (l.218), `BlindTasteEyesClosedView`; bar `case .blindTaste`; cooldown shell `nativeSubmit`.

| MP | App | verdict |
|---|---|---|
| skin `qadark` | shell skin | SAME (shell skin, lead) |
| `g-kicker` 闭眼味觉师 · 盲品 | shell `playkit.blind.eyebrow` | SAME (shell) |
| title `title \|\| 闭上眼，尝一口，猜猜是哪一种` | shell title / `playkit.blind.title` | SAME |
| steps 领小样 · 闭眼尝 · 作答 lit up to the stage (`--ink` on, `--sub` off); aria = steps sentence | same, skin ink / sub | FIX fixed (system primary / secondary) |
| cups: glass with tea `#c8a25e → #8a6326`, italic letter in `--sub` | cup symbol filled with the tea gradient, italic heavy letter in skin sub | FIX fixed (grey symbol) · glass art NATIVE-EQUIVALENT |
| cups lift one by one (decor) | — | NATIVE-EQUIVALENT |
| 小样拿到了 → stage 1 | button | SAME |
| 按住，闭上眼 hold: lids close, 3 → 好, 别睁眼，慢慢尝 / 尝好了，松手睁眼; early release = 偷看了？再闭一次眼 | press-and-hold with the same count and lines (black panel); VoiceOver `onEyesTap` path full-screen | NATIVE-EQUIVALENT (in-place black panel instead of full-screen lids so the finger keeps the hold) |
| 刚才那杯是哪一种？ rows `key label`, aria 选择 A …; 确认选择; locked when solved | inline Picker + bar 确认选择 | NATIVE-EQUIVALENT (system single-choice list) |
| cooldown 线索核对冷却中… / `Ns 后可重试` | shell `nativeSubmit` cooldown | SAME (shell) |
| `bt__foot` 答对 +N XP in status success | footer in `NativeGameSkin.success` | FIX fixed (colour) |

SAME 6 · NATIVE-EQUIVALENT 4 · FIX fixed 3 · FIX blocked 0

### Group summary

| screen | SAME | NATIVE-EQUIVALENT | FIX fixed | FIX blocked |
|---|---|---|---|---|
| playkit-coinflip | 5 | 1 | 6 | 0 |
| playkit-diceroll (+ d20-renderer) | 6 | 1 | 13 | 0 |
| playkit-random | 6 | 2 | 9 | 0 |
| playkit-branch | 4 | 1 | 3 | 2 |
| playkit-musiccorner | 4 | 3 | 2 | 0 |
| playkit-dailysign (+ dailysign-poster) | 3 | 3 | 7 | 0 |
| playkit-blindtaste | 6 | 4 | 3 | 0 |
| **total** | 34 | 15 | 43 | 2 |

Strings: `tools/add_parity_g8_kits_chance_localizations.py` (11 keys; 按住小票，往下拉 reuses `roamSub.w208.stamp.tearHint`).
Tests: `Tests/AppUnitTests/ChanceKitPaletteTests.swift` (palette fallbacks / look mapping, MP gesture thresholds).
Not verified here: no Swift toolchain — compile, unit tests and device feel (3D flip, drag-to-tear, deck drag inside a `List`) need a macOS run.

STATUS: DONE - all 54 kit screens (49 MP mini-game components, the stage frame, dispatcher, verdict, cooldown, hint and index) compared in default + dark look; 211 FIX rows fixed, 7 blocked with reasons; not compiled (no toolchain).
