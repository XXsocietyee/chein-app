分支：dice/a1-a　提交：1c58581a67c0cfb2a3689db99c4f6b9b1f656754　PR：#965（已合进 dice/app-integ）
结论：改完再合（已经合了，请在 app-integ 上补改第 1 条）
跑过：合同 `node contract/dice-run/check.js` → 94 条，94 过；`mock-check.js` → 33 条全过；自写脚本把合同 rules.js 和 App 的规则对着跑（下面引用）；类型名脚本：SRCore、SRSamples 用到的类型都有声明、没有重名。没跑：Swift 编译和 XCTest（云端没有 Swift）。

### 1. [严重] 比大小、二十面骰赢了不给奖励，还一直显示「没记上」
- 位置：CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/RunState.swift:116（`rewards` 把 dice、d20 排除）、CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/RunRules.swift:58（`.deed` 因此不许发）、CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRSamples/LocalRun.swift:264（假服务器也拒绝，所以考题发现不了）
- 触发：这一站 `petStops` 配 `play=dice` 或 `d20`，玩家赢了。手机连请求都不发，回来的状态里没有这一站，`SRPetModeDeed.received` 进 `waiting`，画面留在「再试」，点多少次都一样。玩家少一点幸运（或一条提示），路上和结尾那一掷也少 +1。
- 应该：合同第 3 节「比大小、二十面骰和别的小游戏一样，赢了就给，每站一次」。小程序照合同会给，两端结果不同。
- 证据：同样配置喂给合同 rules.js：`deed → ok，gifts=[{stop:1,k:luck,n:1}]，luck 1→2`；App 这边 `allows(.deed)` 为假，`RunStore.send` 直接返回 false。
- 改法提示：去掉 dice、d20 的例外，只看 `play != nil`；假服务器同改；考题换成合同现在这份。
- 把握：合同一侧跑出来的，App 一侧读代码追到的

### 2. [一般] 考题停在旧合同，上面这条因此测不出来
- 位置：CheinUI/Sources/L22StoryRun/StoryRunLogic/Tests/SRCoreTests/Resources/dice-run-cases.json:485、491
- 触发：现在是 93 条，合同 94 条；第 485 行那条的结论和现在的合同正好相反（旧：掷骰子的小游戏不给；新：一样给），还缺「排序填了大词」一条。
- 应该：README 写明「数字有出入时，以考题为准」，考题要和 `contract/dice-run/dice-run-cases.json` 同一份。
- 把握：跑出来的（两份文件 diff）

### 看过没有问题的
建议分法、分点上下限、加成、输赢顺序、重掷后幸运归零、`heal` 的 seq（all 传两样之和）、支线提示的 seq（用已看过的条数）、`judges` 按站号取、支线用 0、`leg` 三种情况的解码、道具连 `from` 一起认、重复请求不多扣。
没有改界面和公用文件，没有密钥、服务器地址、真实剧情。
