> **总规则没变**：云端不许用任何办法装 Swift；规则用 node 按同一份考题验，标「Swift 未跑」；组长在 Mac 上跑测试、做类型检查、画图，报错发回来。
> **业主 12-23 又说了一遍：App 要和网页做到一样，一处不漏。** 旁边那份「清单」是审计组从网页源码逐条列的，每一行都要有结果。
> 做完就停。**不许给自己建定时任务、不许建「复查 PR」的任务**，占名额。
> 先推第一版（8 分钟内），以后每 8～10 分钟推一次。

# A3-d 对掷整场 · 分支 dice/a3-d · 测试目录 `Run` · 前缀 `SRRun`
只能写：`Dice/Run/`、`CheinUI/Checks/dice/Tests/Run/`、`vectors/Run.json`、`node/Run.mjs`。清单：`清单-a3-d.md`。**app-base 在等这一块。**
原型：`proto/run/src/` 的 `dice.js open.js win.js die.js run.js stage.js duel.css run.css`。

零件全在 `dice/app-dice-integ` 里了，一样都不要重写，先读：骰子 `Dice/Die/`（`SRDieStage SRDieLayer SRDieMarkView SRDieMarkButton`）、较量和分点 `Dice/Duel/`（`SRDuelDirector SRDuelStage SRDuelServer SRDuelFakeServer .duelPage`）、输赢 `Dice/Win/`（`SRWinStage SRWinLayer SRWinFront .winLens`，用法在 PR #973 正文）、宠物 `Pet/Body/`、地面 `Pet/Ground/`、反馈 `Feel/`、恢复球 `Heal/`。

**你做**：把它们拼成故事页能直接用的一场，现在是散的。
1. `SRRunVerdict`：让 `SRWinStage` 接上 `SRDuelVerdict` 的口子（`play(_ SRDuelVerdictInput)`、`hurry()`、`leave()`），两边一行不改。赢了宠物那颗灭，重掷以前重新亮。
2. `SRRunScene`：一个 View。收 `pet look palette kind need bonuses stats clue lines server origin`，自己建骰子、宠物、地面、输赢、反馈，按五层叠好，同一个 `DGCamera`，给外面 `onFinish(DGReceipt)`（故事那页可以立起来了）和 `onGone`（可以拿掉了）、`isHolding`（拎着骰子时关返回手势）。三种场：开局（第一站：扔、线索、分点）、路上、结局。
3. 从故事里点那颗小骰子（`SRDieMarkButton` 给出屏幕位置）到骰子放大到台上，再到掷完缩回去、故事里那颗变成结果的样子：整条接住，照 `stage.js` 和 `run.js`。故事那页倒下去成地面、掷完立起来用 `.duelPage`。
4. 整场时间账：从点开到能扔、从扔到结果、从结果到回故事，各几秒，和网页一拍一拍对，列成表；落定到看见输赢 ≤ 4 秒。
5. 一局走到底的测试：三种场 × 赢、输、幸运面、20、1、重掷过了、重掷没过；断网、超时、回执丢了、两边同时改；半路离开再回来（服务器有结果就直接演结果）；减弱动态；五个宠物的名字都对。没有人被挂住、没有重复请求、离开后骰子、画布、定时器、传感器全停。
6. 预览：`SRRunScene` 用假服务器能从头玩到尾，每种场一个，外加四套主题；再写一个「从故事点开到回来」的预览。
7. 清单 126 行逐行对，零件里缺的、和网页不一样的，**直接列出来**（哪个文件、差什么、该是多少），组长去改零件。
