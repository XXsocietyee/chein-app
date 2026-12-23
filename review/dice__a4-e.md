分支：dice/a4-e　提交：6454fc915a24106b400bf1ce3281899ea5fdd07f　PR：#985
结论：不能照现在的头合（会冲突，而且会盖回旧台词）。内容已经以别的提交进了 dice/app-dice-integ，建议以那边为准，把第 1 条直接改在那边。
跑过：`PetTouch.mjs` → 23 段手势、2871 条全过，和 PR 写的一样；`git merge-tree` 试合进 app-dice-integ → 4 个文件冲突（SRPetTouch、SRPetFlourish、SRPetTouchStage、SRPetTouchRuleTests），不同的地方都是 app-dice-integ 更新。没跑：Swift 编译、XCTest、真机手势。
检查脚本会不会真失败：改脚本自己的重力会报错；改 Swift 里的重力、长按时间、转身速度，三次都照样「通过」。它验的是另抄的一份 JS，「node 过」不能当成 Swift 对。

### 1. [重要] 故事页里把宠物扔远以后碰它一下，它就再也不回家
- 位置：CheinUI/Sources/L22StoryRun/Pet/Body/SRPetTouchStage.swift:51-52（`backAt = nil`、`halt()`），app-dice-integ 同一处
- 触发：`place: .page`，扔远；落地后一秒左右或正往回走时，点它、摸它，或从它身上起手滑正文。看到：停在原地不动，直到再被拎起放下。
- 应该：手离开以后接着走回来（PR 最后一个提交写的就是「扔远了一定走回来」）。
- 证据：`.page` 时 `roams=false`，每帧里自己回家的那条路不走；`backAt` 只在 `landed()` 里设，`up()`、`cancel()` 都不补。
- 把握：读代码追到的。现在只有预览用它，接上故事页就会出现。

### 2. [重要] 五只宠物都说阿蓬的话（app-dice-integ 已改，别选回来）
- 位置：CheinUI/Sources/L22StoryRun/Pet/Body/Logic/SRPetTouch.swift:138（`line` 不收宠物）
- 触发：在这个 PR 的头上点豆芽、咕嘟的头，说的是关于角、毛的话。解冲突时选了 PR 这边就会回来。
- 应该：RULES 8.4，台词跟着选的那只走。
- 把握：读代码追到的

### 记后补
- [一般] 外面接走「拎起来」（`onLift` 返回 true）以后，`SRPetTouchStage.swift:89` 没叫 `settlePace()`，刷新一直停在 60 帧，减弱动态也一样，白耗电。
- [一般] 除了预览，没有任何地方建 `SRPetTouchStage`、`SRPetVisitStage`；玩家现在碰到的仍是宠物模式里原来那套手势。PR 没写明。

### 待核实
- 手势要求别的手势都等它先定，和滚动、返回手势一起是否顺，要真机看。
