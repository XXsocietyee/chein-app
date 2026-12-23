分支：dice/a4-d　提交：ca88f3c39b009731328b987f668ad8a56a68433c　PR：#983
结论：不能照现在的头合（会冲突，而且会盖回旧代码）。`Pet/Play/` 已经逐字节进了 dice/app-dice-integ，建议以那边为准；第 1、2 条要改。
范围：只审 `Pet/Play/` 和它带的改动；`Pet/Mode/` 见 dice__a4-c.md。
跑过：`PetPlay.mjs` → 15 项全过；`PetMode.mjs` → 27 项全过；`git merge-tree` 试合 → 6 个文件冲突，全在 `Pet/Mode` 和它的考题，都是 app-dice-integ 更新。没跑：Swift 编译、XCTest。
检查脚本会不会真失败：改 `SRPetPlayArt.swift` 一笔会报错；改 `SRPetPlayRig.swift`、`SRPetPlayEffects.swift` 的数，或把 `SRPetPlayAsk.swift` 里的函数名改成不存在的，都照样通过。

### 1. [重要] 「问话」这种小游戏在 App 里没有，送的东西也拿不到
- 位置：CheinUI/Sources/L22StoryRun/Pet/Mode/Logic/SRPetModeThings.swift:86-88（枚举里没有 `ask`）、CheinUI/Sources/L22StoryRun/Pet/Play/SRPetPlayStage.swift:217（问了第几句没有往外说）、CheinUI/Sources/L22StoryRun/Pet/Play/Logic/SRPetPlayAsk.swift:13-26（数据格式是自己定的）
- 触发：一站配了 `play=ask`。App 里这一站没有游戏；问不了，问话送的东西拿不到，这一段路也做不成，路上和结尾那一掷少 +1。
- 应该：合同第 1 节 `ask` 接口和第 6 节 `petStops.ask`（`open`、`more`、`items[q, say, back]`），每问一句发一次，用现成的 `RunAct.ask(stop:i:)`。这种问话是作者写好的，不是 AI、也没有输入框，不属于注释里说的「业主定了不接」。
- 证据：全仓库除了测试，没有一处发 `.ask`；`leg.playable` 对 `ask` 得到 nil。
- 把握：读代码追到的。PR 写「合同里还没有这一项」，现在已经有了。

### 2. [重要] 只写了几个字的站，路尽头立的不是那几个字
- 位置：CheinUI/Sources/L22StoryRun/Host/StoryHostPet.swift:29（只传 `leg?.thing`，没传 `leg?.word`）
- 触发：这一站没选东西，写的是 `word`。看到的是零件或问号。
- 应该：合同第 6 节「没有东西就写 `word`，1～4 个字」，立着的就是这几个字。
- 把握：读代码追到的（总入口的问题，和这个 PR 一起改最省事）

### 3. [一般] 「对」这个游戏，第一局要填的影子是椭圆，不是宠物
- 位置：CheinUI/Sources/L22StoryRun/Pet/Play/SRPetPlayStage.swift:89、198
- 触发：第一次进 `fit`。宠物的图是同一刻才开始读的，`picture()` 拿到 nil 以后不再补；点「再来」才变成剪影。现在新画面还没人用，接上才出现。
- 把握：读代码追到的

### 记后补
- [一般] 第一次赢了但没送到，先点「再来」又赢一局，再点「再试一次」成功：得了什么不显示（`SRPetPlayView.swift:191` 要 `isFirst`）。服务器记的是对的，不会多给。
- [一般] `SRPetPlayStage`、`SRPetPlayView` 还没有任何地方用（PR 已写明），玩家看到的是 a4-c 的画面。

看过：十三种玩法从开始到输赢、再来、退出、转屏、切后台、减弱动态、旁白、四套主题的骰子颜色。奖励只显示服务器回来的，没有手机自己发。
