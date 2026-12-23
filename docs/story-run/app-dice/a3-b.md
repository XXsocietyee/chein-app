> **总负责 12-23 17:09 更正：启动消息里「先装好 Swift 并跑通 check.sh」这句作废。云端不许用任何办法装 Swift，也不改环境设置；已经装了的，不要再用。规则用 node 按同一份考题验，标「Swift 未跑」，Swift 由组长在本机跑。**

> **组长 12-23 17:45：规则层写完了，不要重写。** `dice/app-dice-integ` 里已经有 `Dice/Duel/Logic/`（SRDeal、SRDuelLines、SRDuelMachine、SRDuelTimeline、SRDuelPath，本机 17 项测试过）、`Dice/Die/` 全部（真的骰子，用 `SRDieLayer`、`SRDieStage`、`SRDieController`，说明在 PR #959）、`Dice/Win/Logic/`、`Heal/Logic/`、`Feel/Logic/`、`Pet/Body/Logic/`。**你只做「界面」那一节**：先读这些文件，照它们现在的名字和参数用。发现规则真有错才改 `Dice/Duel/Logic/`，改了在 PR 里写明改哪一行、为什么。
> 骰子已经是真的：预览里直接用 `SRDieStage`。宠物、地面、输赢还用替身（`DGPetHandle` 等协议），插槽留好。骰子头上那支箭头归你（`dice.js:116`）。骰子自己会报 `dieGrab dieShake dieThrow dieBounce dieSettle luckBurn`，你不要再报一遍。
> 效果由一个 `@MainActor final class SRDuelDirector` 执行：收 `SRDuelEffect`，指挥骰子、宠物、震动，把结束的事件送回 `SRDuelMachine`；问服务器走外面传进来的 `protocol SRDuelServer { func roll() async throws -> DGReceipt … }`，预览里自己写一个假的，能点出断网、超时、重复回执。中途离开要取消全部任务，没有人被挂住。
> 组长会在 Mac 上用 iOS SDK 给你的界面做类型检查，报错发回来让你改。所以分三次推：导演和假服务器、五层和手势、分点和四种加成走法。

# A3-b 开局、分点、较量 · 分支 dice/a3-b · 测试目录 `Duel` · 前缀 `SRDuel`、`SRDeal`
只能写：`Dice/Duel/`、`CheinUI/Checks/dice/Tests/Duel/`。
原型：`proto/run/src/dice.js`（全部）、`open.js`（全部）、`duel.css`、`run.css`、`run.js` 的 `bonus` 和调 `DICE.open` 的三处、`packs.js`、`stage.js` 的进出场（故事那一页倒下去成地面，掷完再立起来）。

做掷骰这一场的流程：开场白「跟我摇骰子 / 决定你的点数」→ 扔 → 赢了阿蓬推来线索（或收着、或分你几点）→ 横杠分点；路上和结尾：阿蓬那颗先亮在脚边 → 你扔 → 加成一颗颗飞进骰子 → 交给输赢 → 可以重掷就问「认了 / 再掷」→ 回到故事。

**Logic/（名字照抄）**
- `enum SRDeal`：`static func initial(points: Int) -> DGStats`（同 `open.js` 的 `deal`）、`static func move(handle: Int, to: Int, stats: DGStats, points: Int) -> DGStats`（同 `mv`：两个把手，三项之和不变，不超上限）、`static func top(up natural: Int) -> Int`（不到 6 补到 6，返回补了几点）。合同的分法：总数是服务器给的 `base`（6～20），生命、体力至少 1，幸运可以 0（`DGStat.floor`），原型允许 0，**以合同为准**。每个 `base`、每个把手位置都要合法；`initial` 和合同的建议分法逐个一致。
- `struct SRDuelInput { pet: DGPet, kind: DGRollKind, need: Int, bonuses: [DGBonus], stats: DGStats, clue: String, lines: SRDuelLines, reduced: Bool }`
- `struct SRDuelMachine`：`private(set) var phase`（`enter waiting rolling summing judging asking spent dealing clue done`）；`mutating func send(_ event: SRDuelEvent) -> [SRDuelEffect]`。事件：`ready, grab, release(vx,vy), receipt(DGReceipt), rollTimedOut, networkFailed, landed, bonusesDone, verdictDone, accept, reroll, clueTaken, dealt(DGStats), tap, leave`。效果里要问服务器的只有 `requestRoll`、`requestReroll`、`submitDeal(DGStats)`、`acceptResult`、`refetchState`（合同没有请求号，服务器自己认得重复）。断网、超时、409 `DR_CONFLICT`：先 `refetchState`，有结果就演那个结果，没有才让玩家再扔，不自动重发；重复点、重复回执不产生第二次请求；断网回到能再扔；只有 `canReroll` 为真才出现「再掷」；重掷只能一次；掷出 20 不加加成直接过；落在幸运面加成不动。
- `struct SRDuelTimeline`：`static func make(receipt: DGReceipt, bonuses: [DGBonus], need: Int, kind: DGRollKind, reduced: Bool) -> SRDuelTimeline`，`beats: [(at: Double, beat: SRDuelBeat)]`（秒，从落定算起）、`handoffAt`（交给输赢的时刻）。数照 `BEAT`。会越过门槛的那一颗单独一拍。
- `struct SRDuelLines`：阿蓬的短句，发布者填的优先，没填用 `dice.js`、`open.js` 里的草稿句。不含剧情、地点。

**界面**
- `SRDuelStage<Ground: View, Win: View, Pet: View, Die: View>`：五层叠好，四个 `@ViewBuilder` 插槽，自己画第 5 层；拿 `DGDieHandle`、`DGPetHandle`、`DGFeelSink` 三个协议编排，不认识具体类型。预览里用自己写的替身。
- 手势：拎起、拖、甩；也能点一下扔、摇一摇扔（摇一摇由外面传进来一个信号，不碰 `App/`）。拎着的时候返回手势要关掉：用一个 `Binding<Bool>` 报给故事页。
- 旁白：给一个「掷」按钮；落定念「掷出 N，加成 M，共 T，过了 / 没过」；把手能上下滑调，念「生命 3，体力 7，幸运 2」。
- 加成飞进去四套主题四种走法（`PATH`）。

每一步该做什么要一眼看得出：该扔时箭头和骰子示范，分点时把手自己动一下，问重掷时「再掷」最显眼，等服务器时骰子一直滚。

**测试至少有**：五个宠物的台词里名字都对、没有写死的「阿蓬」；上面每条规则；点数 1～20 × 三场 × 有无幸运全走一遍不卡死；断网、超时、重复回执、中途离开；`handoffAt` 上限；减弱动态下步骤一步不少。

事件再加 `stateFetched(DGReceipt?)`。重掷过的回执带第一次的点数，先演「幸运烧光」再滚。考题里的 roll、deal、reroll 每条都过一遍。
