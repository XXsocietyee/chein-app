> **总负责 12-23 17:09 更正：启动消息里「先装好 Swift 并跑通 check.sh」这句作废。云端不许用任何办法装 Swift，也不改环境设置；已经装了的，不要再用。规则用 node 按同一份考题验，标「Swift 未跑」，Swift 由组长在本机跑。**

# A3-c 输赢 · 分支 dice/a3-c · 测试目录 `Win` · 前缀 `SRWin`
只能写：`Dice/Win/`、`CheinUI/Checks/dice/Tests/Win/`。
原型：`proto/run/src/win.js`（全部）、`win.css`、`stage.js` 里地面怎么受光、`skin.js` 的绿、红、金。

做分出高下的那一下：你那颗骰子里的光沿着地面朝阿蓬那颗走，掷出几点亮几格；够到就赢，够不到就退。各档的演法照 `win.js`。

**Logic/（名字照抄）**
- `enum SRWinTier: String, CaseIterable { case edge, win, big, crit, near, far, lucky }`，`static func of(receipt: DGReceipt, need: Int) -> SRWinTier`（赢 0～1 / 2～5 / ≥6 / 掷出 20 / 差 1～2 / 差更多 / 落在幸运面）。
- `struct SRWinPlan`：`static func make(tier: SRWinTier, kind: DGRollKind, total: Int, need: Int, elapsed: Double, canReroll: Bool, reduced: Bool) -> SRWinPlan`；`run last still stop tail duration`（秒），`continueAt`（从骰子落定算起什么时候能点下一步，**≤ 3.85 秒**，`elapsed` 是前面加成用掉的），`cells`（一共几格）、`lit(at:) -> Double`（此刻亮到第几格）、`release`（放开的时刻）。随时点一下就往下走。
- `struct SRWinPath`：从你那颗的边到阿蓬那颗的边一点一格匀着排，太近就绕一点；输入是两颗骰子在屏幕上的位置半径和 `DGCamera`。
- `struct SRWinPetCue`：阿蓬在每一刻的动作、站位：玩家赢 → 愣住、看骰子、不服、垂下去、偷看一眼；玩家输 → 装没事、憋着抖、憋不住、发现你在看；还能重掷时只演到装没事。用 `DGPetClip`，不许站到自己那颗骰子前面。

**界面**
- `SRWinLayer`（第 2 层，铺满，透明底；用 SwiftUI `Canvas` 或 iOS 17 的 `colorEffect` / Metal 字符串着色器，不新增 .metal 文件）和 `SRWinFront`（骰子周围的光晕、第 5 层下面那点前景）。四套主题四种地面受光：尘、纸的折痕、冰裂和雪、霓虹湿地。
- 七档 × 四主题每格都有预览，预览能停在给定的时刻（传 `freeze: Double?`），总负责靠它和原型同一时刻并排看。
- 金色只在满五颗幸运或掷出 20 时出现，照 `win.js`。

**测试至少有**：七档边界值；每档 × 三场 × `elapsed` 0～2 秒，`continueAt ≤ 3.85`；险胜和掷出 20 的开局这一场单独断言（网页上这两格超过 4 秒，这里必须压下去）；`lit` 单调（赢）或先进后退（输）；赢的一定亮到头、输的一定不到头；格子不重叠、不出画（四种屏宽）；阿蓬不挡自己那颗；减弱动态直接到结果但留够看清的时间。
