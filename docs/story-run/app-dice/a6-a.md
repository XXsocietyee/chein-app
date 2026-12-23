> **总负责 12-23 17:09 更正：启动消息里「先装好 Swift 并跑通 check.sh」这句作废。云端不许用任何办法装 Swift，也不改环境设置；已经装了的，不要再用。规则用 node 按同一份考题验，标「Swift 未跑」，Swift 由组长在本机跑。**

# A6-a 恢复球 · 分支 dice/a6-a · 测试目录 `Heal` · 前缀 `SRHeal`
只能写：`Heal/`、`CheinUI/Checks/dice/Tests/Heal/`。
原型：`proto/run/src/ball.js`（全部）、`dot.js`（球的四种画法）、`feel.js` 的 `shape` 和 `MID`（心和闪电的形状）。

生命或体力到 0：字退下去，页面还是那一页，一个点掉下来变成球；倾斜、摇晃手机，或者用手指拨，把空着的心（闪电）撞满，回来接着走。生命回 2，体力回 3，不限次数，不收费，没有时间限制，没有输。球停在地上会滚到阿蓬那儿，它一脚踢回去，所以完全不动手也能过。

**Logic/（名字照抄）**
- `struct SRHealConfig { stats: [DGStat], count: Int, hits: Int, width: Double, height: Double }`，`static func standard(_ stat: DGStat, width: Double, height: Double)`（2 颗心 / 3 格体力，每格 3 下）。原型坐标是 390 × 844，别的屏按比例摆，球和心的大小不变形。
- `struct SRHealWorld`：`init(config: SRHealConfig, seed: UInt64)`；`mutating func step(_ dt: Double, input: SRHealInput) -> [SRHealEvent]`；`ball`、`targets`、`finished`、`filled`。
- `enum SRHealInput { case none, tilt(x: Double, y: Double, shake: DGVec3), finger(dx: Double, dy: Double), poke(x: Double, y: Double) }`；事件 `wall(Double) hit(target: Int, strength: Double) filled(Int) kick done`。
- 重力 620、最快 1650、墙、弹性、阿蓬踢球的规则照原型。固定步长，60 和 120 帧结果一样；球不穿墙；dt 很大（切后台回来）不炸；不会出现 NaN。
- 该回多少由服务器说了算：完成只发一个 `done`，外面去问；问不到时留在这一屏，可以重试，不重复提交。写成 `struct SRHealSession`（`playing submitting retry finished`）。

- **两样都归零时只来一次**（合同的 `heal what=all`）：一颗球把心和闪电一起撞满，靶子里两种都有；次数 `seq` 由外面给。重复提交同一个 `seq` 服务器只算一次，没有请求号；断网先重新取状态，已经补上了就直接收场。`standard` 的参数改成 `_ stats: [DGStat]`。

**界面**
- `SRHealView<Pet: View>`：阿蓬是插槽；四套主题四种填法（一粒粒落进去、纸从底下推上来、一道道划满、一截截亮起来）和四种拖尾，照 `FILL`、`TRAIL` 翻成 `Canvas`。
- `SRHealMotion`：Core Motion `deviceMotion`，60 赫兹；拿不到传感器、没有权限、放在桌上都要能玩（手指、阿蓬踢）。离开就停。查一下 App 的 Info.plist 有没有 `NSMotionUsageDescription`、`deviceMotion` 要不要它，写进 PR，不改 plist。
- 旁白：给四个方向的可调操作和一个「帮我」（让阿蓬踢），念出还差几格。减弱动态：没有甩、没有拖尾，照样能玩。

一进来球自己晃一下、手机图形不要，靠球和阿蓬示范该怎么玩（`DGNudge`）。

**测试至少有**：只倾斜、只摇、只用手指、完全不动（靠阿蓬）四种，各 200 个种子，都能在合理时间里通关，给出时间分布；两种 stat；四种屏宽；帧率无关；不穿墙、无 NaN；会话的断网、重复提交。
