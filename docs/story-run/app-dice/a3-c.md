> **总负责 12-23 17:09 更正：启动消息里「先装好 Swift 并跑通 check.sh」这句作废。云端不许用任何办法装 Swift，也不改环境设置；已经装了的，不要再用。规则用 node 按同一份考题验，标「Swift 未跑」，Swift 由组长在本机跑。**

> **组长 12-23 18:00：规则层写完了，你只做「界面」那一节。** `Dice/Win/Logic/`（SRWinTier、SRWinPlan、SRWinPath、SRWinPetCue，本机 9 项测试过）照用。真有错才改，PR 里写明改哪一行、为什么。
> **总规则没变**：云端不许用任何办法装 Swift；规则用 node 按同一份考题验，标「Swift 未跑」；组长在 Mac 上跑测试、做类型检查，报错发回来。
> `dice/app-dice-integ` 里现在有：`Dice/Shared`、`Dice/Die`（真骰子，`SRDieStage` `SRDieLayer`）、`Dice/Duel/Logic`、`Dice/Win/Logic`、`Pet/Body`（真宠物，`SRPetController` `SRPetView` `SRPetVisitView`，图在 `SRPetSource` 一处常量里，五只都有）、`Pet/Ground`（真地面，`SRGroundView` `SRGroundScroll` `SRGroundLight`）、`Heal`、`Feel`（`SRFeelHaptics` `SRFeelStage` `SRFeelOverlay`）。**先读它们现在的名字和参数再用**，不要重写，不要改你目录以外的文件；要改就写进 PR 让组长改。
> 做法建议（照这个最省事，有更好的可以换）：
> 1. `Logic/SRWinLight.swift`：纯函数 `static func at(_ time:, plan:, kind:, full:, distance:) -> SRWinLight`，把 `win.js` 里 `s.tick` 的「收 / 放 / 退 / 幸运」四段翻成一个时刻的全部数（暗多少 dim、骰子脚下 ka、宠物那颗脚下 kb、光走多远 R、亮度 lit、光晕 core、放开那一下 veil、二十面片光 glo、金线 au aR aP、格子 head tot ember bright bk、镜头 zoom 目标、骰子肚子里的光、宠物身上的光）。给它写测试：四主题 × 七档 × 0～3.85 秒没有 NaN、不突跳、赢的铺满、输的退回。时刻一律从 `SRWinPlan` 取，不再写一份时间表。
> 2. 着色器照 `win.js` 的 `GROUND_FS SKY_FS AIR_FS FAN_FS STEP_* DUST_*` 逐个翻成 Metal，写成 Swift 字符串运行时编译，做法照 `Pet/Ground/SRGroundShader.swift` 和 `SRGroundSurface.swift`（地面坐标怎么从屏幕算出来也在那里）。`SRWinLayer` 画天、地、片光、格子；`SRWinFront` 画光晕和尘、雪。两层共用一个 `@MainActor final class SRWinStage: ObservableObject`。编不出来或者没有 Metal 就用 `Canvas` 画格子，流程照走。
> 3. 宠物在地上的影子：网页拿宠物的图来挡光，这里用一个椭圆身子加一个圆头代替。宠物身上的明暗给出两个数（`petLight`、`petDim`），由外面套在宠物那一层上。
> 4. `SRWinStage.play(receipt:need:kind:elapsed:canReroll:) async`：到时间或者放开以后点一下就返回；离开、没有画面、减弱动态都要能返回，没有人被挂住。它指挥 `DGDieHandle`、`DGPetHandle`、`DGFeelSink`；宠物那颗骰子用一个小协议 `SRWinRival`（`onScreen`、`setHeat`、`dim()`、`hop(_:)`，名字和 `SRDieRivalController` 一样，它拿来就能套上）。镜头推近给 `zoom` 和 `focus`，由外面套。
> 5. 网页在门槛 22 时只亮 20 格，那是毛病，App 已经改对，别改回去。金色只在幸运时出现。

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
