> **总负责 12-23 17:09 更正：启动消息里「先装好 Swift 并跑通 check.sh」这句作废。云端不许用任何办法装 Swift，也不改环境设置；已经装了的，不要再用。规则用 node 按同一份考题验，标「Swift 未跑」，Swift 由组长在本机跑。**

> **总规则没变**：云端不许用任何办法装 Swift；规则用 node 按同一份考题验，标「Swift 未跑」；组长在 Mac 上跑测试、做类型检查，报错发回来。
> `dice/app-dice-integ` 里现在有：`Dice/Shared`、`Dice/Die`（真骰子，`SRDieStage` `SRDieLayer`）、`Dice/Duel/Logic`、`Dice/Win/Logic`、`Pet/Body`（真宠物，`SRPetController` `SRPetView` `SRPetVisitView`，图在 `SRPetSource` 一处常量里，五只都有）、`Pet/Ground`（真地面，`SRGroundView` `SRGroundScroll` `SRGroundLight`）、`Heal`、`Feel`（`SRFeelHaptics` `SRFeelStage` `SRFeelOverlay`）。**先读它们现在的名字和参数再用**，不要重写，不要改你目录以外的文件；要改就写进 PR 让组长改。
> **你这一块规则和界面都要写**，和别人不重叠。顺序：先 `Logic/` 和测试，8 分钟内推第一版；再界面。
> 走路用 `SRPetController.walk`，地往后退用 `SRGroundScroll`，两边同一个步子。湿地上的倒影是 `SRGroundView` 的插槽。答题时宠物怎么来已经在 `SRPetVisit` 里，不归你。摇球归 `Heal`，不归你。
> 地面用故事那一页的颜色，不另配；不出现月亮、地图、地点名。
> 不许有的话：带地点、带剧情、「示例文字」。不加说明小字：看不懂就让东西自己先动一下（`DGNudge`）。

# A4-c 宠物模式 · 分支 dice/a4-c · 测试目录 `PetMode` · 前缀 `SRPetMode`
只能写：`Pet/Mode/`、`CheinUI/Checks/dice/Tests/PetMode/`。
原型：`proto/run/site/pet.js`（「一屏两面：听故事 / 和阿蓬玩」以下全部）、`legs.js`、`props.js`、`hands.js` 的五个通用模块、`play3d.js` 的 `GAMES`、`pet.css`、`hands.css`。

故事和宠物之间一个开关。宠物这一面是玩家正走着的这段路：前面立着下一站的东西，路上捡缺的那块，到了和阿蓬一起让它动起来，换来这一站的提示。不念故事。

**先守的规矩**（业主定的，比原型优先）
- 阿蓬不说剧情、不说地点名。只用写好的句子，不接 AI，没有输入框、没有按住说话。
- 小游戏只在作者给这一站配了的时候才有；没配就只能摸它、丢球、喂饼干。
- 不出现月亮，不出现地图，不显示下一站叫什么，只有「还有多远」这个数。
- 回故事时停在原来读到的位置；收起来的阿蓬不会自己出来。

**Logic/（名字照抄）**
- `struct SRPetModeLeg { hasGame: Bool, object: String?, part: String?, game: String?, metersLeft: Int?, metersTotal: Int? }`
- `struct SRPetModeMachine`：`phase`（`story pet carrying arrived playing solved stowed`）、`send(_:) -> [SRPetModeEffect]`；事件 `open close stow unstow distance(Int) pick tapPet throwBall feed arrive gameSolved leave`；`readingAnchor` 进去时存、出来时还。来回 30 次状态不残留。没有定位时也能走通。
- `enum SRPetModeLines`：全部短句（从 `pet.js` 的 `SAY` 抄，带地点、剧情或「示例文字」的删掉），`static var all: [String]`，`static func next(_ topic: SRPetModeTopic, count: Int) -> String`（同一话题轮着说，不连续重复）。
- 五个通用动手模块的规则（拧、按、拨、拼、对），每个一个纯状态机 `SRPetModeKit.<名字>`：手指轨迹进、进度出；手抖不会倒退到零；都有不用拖的替代操作给旁白。原型里具体叫什么以 `hands.js` 为准，名字对照写进 PR。

**界面**
- `SRPetModeView<Ground: View, Pet: View>`：插槽给地面和阿蓬本体；开关是故事页右下角那只阿蓬，位置和大小照原型。
- 二维画法，不用 SceneKit、RealityKit。道具用原型里已有的图，没有的先占位，列一张缺图表。
- 每个状态一个预览。

道具、小游戏、手势和反应逐个照原型列清单，`legs.js` 的 `ON`、`PN` 每样都要有。做不完就先排好顺序，写清还差哪些。

**测试至少有**：五个宠物的句子；状态机全部走法、进出 30 次；`SRPetModeLines.all` 里没有《最后一件失物》的人名、站名、「示例文字」；没配玩法的站不会冒出游戏；五个模块各自能通关、能用替代操作通关；阅读位置原样还回来；没有定位。

**合同里跟你有关的**：小游戏赢了发一次 `deed`（`stop` 站号），给提示还是给幸运由服务器定（`gifts`：`hint` / `luck`，`n=0` 是满了没加上），你只演收到的那种；每站一次，再玩再赢不再给；`place.quiet` 里的站宠物安静，不冒出来。断网先取状态，不重发。
