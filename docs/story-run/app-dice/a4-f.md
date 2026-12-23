> **总规则没变**：先读 `00-共同规则.md`。云端不许用任何办法装 Swift；规则用 node 按同一份考题验，标「Swift 未跑」；组长在 Mac 上跑测试、做类型检查、画图，报错发回来。
> **App 要和网页做到一样，一处不漏**：清单每一行都要有结果（做了 / 已有，写文件和行 / 差在哪 / 不做，写依据）。
> 做完就停。**不许给自己建定时任务、不许建「复查 PR」的任务**。8 分钟内先推第一版，以后每 8～10 分钟推一次。
> 从 `origin/dice/app-dice-integ` 最新的开始（12-23 11:20 以后的，里面已经有对掷整场、宠物模式、底座）。不启动任何工作流，不打标签，只开草稿 PR 到 `dice/app-dice-integ`。

# A4-f 宠物模式接上宠物本体的手势，逐行对清单 · 分支 dice/a4-f · 测试目录 `PetMode`（已有，补进去）
只能写：`Pet/Mode/`、`Checks/dice/Tests/PetMode/`、`Checks/dice/node/PetMode.mjs`、`vectors/PetMode.json`。`Pet/Body/`、`Pet/Play/` 只读。
原型：`proto/run/src/petmode.js`、`proto/run/site/{pet,play3d,props,hands,legs}.js`（整份读完）。
1. `Pet/Mode/Logic/SRPetModeHand.swift`、`SRPetModeFlight.swift` 换成宠物本体里那一份（`Pet/Body/Logic/SRPetTouch.swift`、`SRPetFlight.swift`、`SRPetRoam.swift`，`Pet/Body/SRPetTouchStage.swift`；还没合进来就从 `dice/a4-e` 取来看接口，组长会先合它）。规则只留一份。原来测试里的条目一条不少，搬过去接着过。
2. 台词只从 `SRPetModeLines` 和 `Pet/Body/Logic/SRPetWords.swift` 取，**一个字不改**，业主刚定过稿。
3. 小游戏的画面 `Pet/Play/`（a4-d）和 `Pet/Mode/` 里 a4-c 画的有重复：列一张对照，哪一份更像网页就用哪一份，另一份从 `Pet/Mode/` 里拿掉，调用处接好。
4. 从网页源码逐条列宠物模式里的每个元素、状态、手势、动效、台词时机（听故事／宠物模式两个标签、球、饼干、能问的话、按住说话、打字聊、到站、路尽头的东西、进度、赢了加的数、再来／回到故事、返回），和 App 逐条对，差的补上。一张不漏的表交上来。
5. 没有的不要自己发明：网页没有的按钮、文字、说明一律不加。不写剧情，不写地点。
