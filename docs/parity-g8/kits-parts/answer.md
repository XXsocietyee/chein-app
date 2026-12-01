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
