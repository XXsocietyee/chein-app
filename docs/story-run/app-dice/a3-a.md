> **总负责 12-23 17:09 更正：启动消息里「先装好 Swift 并跑通 check.sh」这句作废。云端不许用任何办法装 Swift，也不改环境设置；已经装了的，不要再用。规则用 node 按同一份考题验，标「Swift 未跑」，Swift 由组长在本机跑。**

# A3-a 骰子 · 分支 dice/a3-a · 测试目录 `Die` · 前缀 `SRDie`
只能写：`Dice/Die/`、`CheinUI/Checks/dice/Tests/Die/`。
原型：`proto/run/src/die.js`（全部）、`skin.js`（颜色）、`dice.js` 里「拎起、甩出去」「滚」两段。

做一颗二十面的骰子：拎、扔、滚、停、发光。画法用 Metal（倒了棱的二十面体，数字刻在面上，光在肚子里）。不用 SceneKit、RealityKit。

**Logic/（纯 Swift，名字照抄）**
- `struct SRQuat { x y z w }`，乘、逆、归一、转向量、球面插值。
- `enum SRDieGeometry`：`static let vertices: [DGVec3]`（12）、`faces: [SRDieFace]`（20，含 `number, corners: [Int], normal, up`）、`static func rest(face: Int, azimuth: Double) -> SRQuat`、`static func facing(_ q: SRQuat, eye: DGVec3) -> [Int]`（从最正对到第二正对）。1～5 围着同一个角，对面相加 21，和 `die.js` 一模一样。读的是**朝玩家的那一面**，不是朝天那一面。
- `struct SRDieThrow { velocityX, velocityY, start: DGVec3, rotation: SRQuat }`
- `struct SRDiePlan`：`static func make(face: Int, throwing: SRDieThrow, camera: DGCamera, avoid: [(x: Double, y: Double, radius: Double)], tense: Double, seed: UInt64) -> SRDiePlan`；`duration`、`hits: [(time: Double, strength: Double, wall: Bool)]`、`slowAt`、`near: [Int]`、`func pose(at: Double) -> (position: DGVec3, rotation: SRQuat)`。刚体固定步长 1/240 秒；总长 2～3.45 秒；停稳后贴地、整颗在画面里、不压到 `avoid`；中间没有硬扭（相邻两帧转角没有突跳）。点数不参与物理：靠换等价编号落到 `face`。
- `struct SRDieLoop`：点数还没回来时接着滚的那一段，随时能接到 `SRDiePlan` 上，接缝处位置和转速连续；等超过 6 秒由外面叫 `returnToHand`。
- `struct SRDieSkin`：`static func make(look: DGLook, palette: DGPalette) -> SRDieSkin`（`body ink edge glow passed failed critical` 都是 `#rrggbb`，`luck: [String]` 五级）、`static func contrast(_ a: String, _ b: String) -> Double`、`static func warm(face: Int, luck: Int) -> Bool`（1…luck 是暖的）。`skin.js` 的 `xmas` 不要。
- 计划要能在后台线程算，单次在手机上 < 60 毫秒分摊完；测试里给出 Linux 上的耗时。

**界面**
- `SRDieView`（UIViewRepresentable 包 MTKView，透明底，`preferredFramesPerSecond` 跟屏幕最高帧，没在动就暂停）、`final class SRDieController: DGDieHandle`，另有阿蓬那颗 `SRDieRivalController`（放着、亮、跳一下）。
- 着色器写成 Swift 字符串，运行时 `makeLibrary(source:)`，不新增 .metal 文件（免得动 Package）。四套主题四种肚子里的光，幸运由铜到金、烧掉、金着火都要有，照 `die.js` 着色器翻。数字用距离场，放大不糊。
- 没有 Metal 或出错时退到一张静态画法，流程照走。

等着玩家拎的时候骰子自己晃一下示范（`DGNudge`）。

**测试至少有**：20 面 × 50 个种子共 1000 次，每次 `facing(终点)[0] == face`；全部停稳、在画内、不压 `avoid`；时长范围；转角不突跳；四主题 × 五配色数字对比度 ≥ 3；1～5 颗幸运哪几面暖；`SRDieLoop` 接缝连续；同一个种子两次结果一样。四种屏宽都跑。
