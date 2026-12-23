分支：dice/a4-c　提交：45ee3ce2f53ed9bf7f2ee7512fea977b99c4ca76　PR：#979
结论：不能照现在的头合（6 个文件冲突，取 PR 那边会盖回旧台词和旧手势）。底座里已有更新的一份，建议关掉这个 PR，下面的问题在底座修。
跑过：`PetMode.mjs` → PR 分支和底座都是 27 项全过，和 PR 一致；`git merge-tree` → SRPetModeMachineTests、PetMode.mjs、SRPetModeLines、SRPetModeRoundsB、SRPetModePaint、SRPetModeStage 冲突。没跑：Swift 编译、XCTest、真机。
检查脚本会不会真失败：写死宠物名、改道具尺寸会报；去掉发奖励那一步、断网改成直接重发、改玩法难度，都不报。

### 1. [严重] 比大小、二十面骰赢了不给奖励，「再试一次」永远没用
- 见 dice__a1-a.md 第 1 条。画面一侧在 CheinUI/Sources/L22StoryRun/Host/StoryHostPet.swift:38（不看发没发出去）和 CheinUI/Sources/L22StoryRun/Pet/Mode/Logic/SRPetModeMachine.swift:212（没记上就一直等再试）。

### 2. [重要] 在宠物那一面时，上面盖一页再回来，宠物就点不开了
- 位置：CheinUI/Sources/L22StoryRun/Host/StoryRunView.swift:86；CheinUI/Sources/L22StoryRun/Pet/Mode/SRPetModeStage.swift:109；CheinUI/Sources/L22StoryRun/Pet/Mode/Logic/SRPetModeMachine.swift:71
- 触发：正在宠物那一面，从外面推进一页（通知、链接），再返回。右下角宠物还在，点它、划它都没反应，直到整个故事页重建。正在发奖励时离开，那次的结果也不再显示，也没有「再试一次」。
- 应该：回来还能进去。
- 证据：`shutdown` 把画面扔了，状态机还停在「在宠物那一面」；再点发的是 `.open`，只有在故事那一面才认。
- 改法提示：`shutdown` 时让状态机走一次 `.close`，正在发的转成等再试。
- 把握：读代码追到的

### 3. [重要] 断网时赢了，没点「再试一次」就走到下一站，奖励丢了
- 位置：CheinUI/Sources/L22StoryRun/Pet/Mode/SRPetModeStage.swift:47-51（换站直接换新的记录，旧的不补）
- 触发：小游戏赢的那一刻没网，玩家回到故事接着走到下一站。这一站的提示或幸运没有了，后面掷骰也少 +1。
- 应该：合同允许补发走过的站。没记上的站号留着，联网或回前台先读状态再补发。
- 把握：读代码追到的

### 4. [重要] 问话没接、只写字的站立的东西不对
- 见 dice__a4-d.md 第 1、2 条。

### 记后补
- [一般] 右下角那只不跟着滚动走，约二十秒后睡着，碰屏幕也叫不醒：`corner.scrolled()`、`touched()` 没有任何地方调用，PR 写了要接。
- [一般] 投的张数最多 12，合同是 3～20（CheinUI/Sources/L22StoryRun/Pet/Mode/Logic/SRPetModeRoundsB.swift:16）。

### 看过没有问题的
没加上幸运时不写「+0」；奖励内容只取服务器的；十三种玩法、五个动手模块没找到会越界的地方；台词没有剧情和地点；切后台停钟、回来重开。
