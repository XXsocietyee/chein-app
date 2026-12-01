# G1 parity · playkit-b (game kit components, group B)

Source of truth: `XXsocietyee/chengyin` `master`, `chengyinhub-xcx/` (the checkout in this session; `mp-source` was not needed).
Kit props: `pages/play/utils/playkit-view.js`; dispatcher `pages/playkit/components/playkit/index.wxml`.
App path: the native shell is on by default (`NativeR2Flags.games`), so the app side is `App/NativeR2/Games/*` (+ `App/PlayKitQuestoViews.swift` for hangman).
No Swift toolchain here: changes were checked with `python3 tools/check_scaffold.py` only (pass).

| MP component | App file(s) | Gaps found | Fix | Status |
|---|---|---|---|---|
| playkit-countdown | `NativeGameTimedKit.swift` | none (kicker 倒计时, 开始 / 计时中 / 再来一次, doneText at zero, SUBMIT_COUNTDOWN {}) | — | DONE |
| playkit-dailysign | `ChoiceKits.swift` `ChoiceDailySignKit`, `NativeGameKitsB.swift` | app asked for a message before claiming (MP sends `{}`, no input); 收下这张签 showed before the scratch; save could hang on 生成中… | message field removed; claim sends `{}` (Core contract accepts it, test added); CTA only after reveal; 签卡生成失败，再试一次 + retry | DONE (the slip follows the MP's own Reduce Motion path: printed and torn, then scratch) |
| playkit-diceroll | `ChanceKits.swift`, `NativeGameKitsB.swift`, `GamesBKitContext.swift` | d20: no 继续 after the result, no 正在掷骰…, DC row labelled 难度值 and hidden without dc; inline d6 showed the shake hint row and no 掷出去了… | 继续 closes; 正在掷骰…; `DC` row, default 10; inline: no hint row, 掷出去了… while rolling | DONE |
| playkit-diyname | `NativeGameAnswerKits.swift`, `NativeGameScreenHost.swift` | chips not 「name」, no a11y label; no 继续 once named; extra footer 名字审核后可能会公开显示。 | 「name」 chips, 用备选名 label; 继续 closes once named; footer removed | DONE |
| playkit-estimate | `NativeGameAnswerKits.swift` | CTA read 提交 not 就这个数; no red retry line when a guess missed but the round stays open (2026-11-24 re-guess) | 就这个数; 差一点 / 差得有点远 retry line | DONE |
| playkit-hangman | `PlayKitQuestoViews.swift`, `PlayGameStageViews.swift` | wrong answer wiped cells; pool mode doubled the wrong line + 还没猜对… + second 怎么填 + decoy count; extra whole-word switch; reference link copy | keep cells, one red line (wrongFeedback ‖ 还不对，再看看题面); removed extras; 看不清？查看资料图 | DONE (native adaptation: after a solve the sheet keeps a 继续 button where the MP continues on a tap anywhere) |
| playkit-hidden | `NativeGameKitsB.swift` | no 全找到了 | added | DONE |
| playkit-journey-check | `ChanceKits.swift` `ChanceJourneyCheckView`, `Core/JourneyCheckContracts.swift` | kicker, 条件修正 header, summary 两颗取 · 达成值 · 难度, margin, reroll hint, settled screen kept die/numbers, copy 判定 / 查询原检定结果 / 代价 / 力竭了，先找地方休整 / 骰子在转 / 继续; breakdown rows and 检定明细已隐藏 missing; close offered before settling | all applied; `JourneyCheckReceipt` parses `breakdown` exactly like MP `checkReceiptView` (骰子 / 属性 / named mods only when they sum to the applied value, else 条件修正 / 魔鬼交易 / 动量 / 一项隐藏的加成 · 已计入) and hidden receipts; 继续 only once settled (kept when live actions are unavailable so the story never locks); Core test added, UI test step updated | DONE |
| playkit-match | `NativeGameSortKits.swift` | native menu picker instead of drawn lines (Apple-style adaptation); 连好了 / 全连对了 match | retry copy adapted to the picker (no tap-to-unlink) | DONE |
| playkit-musiccorner | `ChoiceKits.swift`, `NativeGameKitsB.swift` | hint 坐下来，听完这一首 missing (MP fills it client-side) | default hint | DONE |
| playkit-note | `NativeGameAnswerKits.swift`, `NativeGameScreenHost.swift` | no 已留下 after the line is kept | disabled 已留下 | DONE |
| playkit-objectcard | `CameraKits.swift`, `PlayGameStageViews.swift`, `PlayExperienceView.swift` | capture/processing copy; no-card results; degraded copy; tries line; no finish pill; frame pager; 成功！; place from card instead of page; no 45 s wait | 把物品放进框里 · 居中 · 明亮 · 清晰; 处理中… · 背景越干净，效果越好; 这张过了 / 这次没能审，先往下走 / 机会用完了 (这张先算过); 完成 / 继续; one still (cutout → source → frames[0]); 成功！; 地点 = 「主题名 · 节点名」 via `playObjectCardPlace`; 45 s → 这次没等到结果，再拍一次 | DONE (the pending write is not cancelled at 45 s; the reconcile path settles it) |
| playkit-photocheck | `CameraKits.swift`, `Core/PlayKitScreenContracts.swift` | record-only never detected; record action `RECORD` (server/MP: `SUBMIT_PHOTO_RECORD`); no 不拍照，继续; flagged counted as complete; button ladder copy; separate upload + use steps | mode-based record-only, SUBMIT_PHOTO_RECORD, denied → 不拍照，继续 with confirm, 没拍照，已继续; only `passed` completes (test updated); 拍一张 / 再拍一张 / 提交这张 / 审核中… / 保存中… / 看一眼… / 这一张已定; upload submits at once (button kept for 重新提交) | DONE |
| playkit-predict | `NativeGameAnswerKits.swift`, `NativeGameScreenHost.swift` | no 已经选了; 未猜中 / 等商家揭晓答案 copy; wait hint split; hint hidden for a pending no-shop round | 已经选了; 没猜中 / 等商家给答案; one sentence; hint gated on no reveal | DONE |
| playkit-pricepair | `NativeGameAnswerKits.swift` | none (确认选择, 就是它 / 不是 / 正确答案, 图 N) | — | DONE |
| playkit-profile | `NativeGameAnswerKits.swift` | no 已登记 after the record is locked; extra footer 提交后无法修改。 | disabled 已登记; footer removed | DONE |

STATUS: DONE - all 16 group-B kits aligned with the mini-program (copy, states, flows, payloads); native adaptations noted per row; scaffold checks pass, no Swift toolchain to compile.
