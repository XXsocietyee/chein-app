分支：dice/app-integ　提交：ea2a9ef2abf630cc9f066891a5ebd0c4820bd4dd　PR：#967
结论：改完再合（第 1～3 条是会卡死、丢奖励的）
跑过：合同 `check.js` → 94 过；`mock-check.js` → 33 过；自写脚本把合同 rules.js 的真实回应按 App 的读法走一遍（结果写在各条里）；类型名脚本：整个 L22StoryRun 和它的纯逻辑模块共 1373 个类型，界面里用到的类型名都能在本仓库或系统框架里找到，没有真重名（重复的几对都在 `#if` 两边）。没跑：Swift 编译、XCTest、真机。
范围：请求层（SRCore）、总入口（Host/）和它们接到各组的地方。各组自己的代码另写报告。

### 1. [严重] 三类以上的分类题，做完一轮后重进，永远交不上
- 位置：CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Shared/QuestionJudge.swift:65-68（轮数从 `done.cats` 取）、CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Shared/QuestionSession.swift:50（取不到就当 0）
- 触发：分类题有三类，第一类划对了，退出 App 再进来（或换手机）。服务器下发的 `done` 只有 `placement`，没有 `cats`；App 把轮数当 0，又从第一类开始划，交的是第一类，服务器回 `DR_BAD_REQUEST`，画面说「这次没有交上，可以再交」，再交多少次都一样，这一站做不完。
- 应该：合同第 9 节，分类的 `done` 是 `{"placement":{条:类}}`，重进照它摆回来，接着第二类。
- 证据：rules.js 跑出来的回应 `{"done":{"placement":{"a":"x","d":"x"}}}`；按 App 的读法 rounds=null→0，交 `cat=x` 连着三次都是 `DR_BAD_REQUEST`，交 `cat=y` 一次就过。Java 后端同样把 `cats` 拿掉再下发（DiceRunExtras.java:136）。
- 改法提示：从 `placement` 里出现过的最靠后的类推轮数。注意有一类一条都没有时推不出来，要后端组长在合同里补一个「判到第几类」，或收到 `DR_BAD_REQUEST` 时往下一类试。
- 把握：服务器一侧跑出来的，App 一侧读代码追到的

### 2. [严重] 没有掷骰的局、急停以后的局，连线、分类、排序、选字永远「没送到」
- 位置：CheinUI/Sources/L22StoryRun/Host/StoryRunView.swift:237-247（`check`）、CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/RunState.swift:12（`enabled:false` 时把整份回应丢掉）、CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/Net/RunRequest.swift:41（只会传 `stop`，没有 `nodeId`）、CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/Net/RunStore.swift:29（没有 `run` 就不发）
- 触发 A：没开掷骰的主题从这个入口进来（文件开头写明同样能走），打开连线题，推一对上去。请求根本没发，结果当成断网，显示「没送到，再交一次」，点多少次都一样，也不退回整份交。
- 触发 B：掷骰的局玩到一半，后台打开急停。交题先收到 `DR_OFF`（显示可以再交，又被拒）；切一次后台再回来，状态变成 `enabled:false`，之后和 A 一样。
- 应该：合同第 9 节，没有掷骰的局传 `nodeId`，从 `judges[nodeId]` 取结果和 seq，`enabled:false` 不等于不能判；HTTP 404、`DR_OFF`、`DR_BAD_REQUEST` 退回整份交，别的错误（`DR_WAIT` 带 `data.wait`、`DR_ENDED`、限流）照提示走。现在 nodeId、`again`、`left`、`words[].nodeId`、`data.wait` 都没有，三种退回也都没有：404 的网页原文会被当成断网，另两种当成「可以再交」。
- 证据：`QZSession.submit` 对这四种题一律带 `seq` → `StoryRunView.submit` 走 `check` → `RunStore.send` 的 `guard let run` 不过，返回 false → `judged()` 为空 → `unsent` 为 `.offline`。
- 把握：读代码追到的。总入口现在还没登记进 `CheinUI/Package.swift`，App 里没有人用它，所以今天的旧主题没有变化；接上之前必须改。

### 3. [严重] 比大小、二十面骰赢了不给奖励
- 见 `review/dice__a1-a.md` 第 1 条。代码已经在这个分支里：CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/RunState.swift:116、RunRules.swift:58。

### 4. [重要] 排序的大词和排错以后露的字，在掷骰的局里都出不来
- 位置：CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/RunState.swift:88-95（`RunJudge` 没有 `peek`）、CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Shared/QuestionSide.swift:52-55（换成 `QZJudge` 时没带）、CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Shared/QuestionContracts.swift:77-79（要求每一条都有位置）、CheinUI/Sources/L22StoryRun/Host/StoryRunView.swift:241（没把 `run.words` 传进 `verdict`）、CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Shell/ShellCore.swift:250（整份的回执里有 `word` 也没往下传）
- 触发：排序题填了大词。排错一次，应该露出错位的碎字，什么都没有；排对以后，应该拼出大词，也没有。预览里能看到，是因为样例直接把词写在题面里。
- 应该：合同第 9 节「排序排错以后看一眼」和 `words`。另外 `at` 只写每一截头一条，后面的由手机顺着往下数。
- 证据：rules.js 对 `c d a b` 回 `{"text":"末班船","at":{"c":2,"a":0}}`，四条里只有两条有位置，按 `QZPeek.fits` 判成无效。所以只把字段接上还不够，还要把后面几条补数出来。
- 把握：服务器一侧跑出来的，App 一侧读代码追到的

### 5. [重要] 整段换掉的结局，图也一起没了
- 位置：CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Host/StoryWeave.swift:64
- 触发：某个结局写了自己的遗憾版（`replace=true`），结尾没掷过。结局页只剩字，原来结局里的图不见了。
- 应该：合同第 2 节「`replace=true`：结局里的图留着，字换成 `lines`」。现在 `out.blocks = end.replace ? extra : …` 把图片块也换掉了。
- 把握：读代码追到的

### 6. [重要] 没网时进来，读取页和开局那一屏都没有返回
- 位置：CheinUI/Sources/L22StoryRun/Host/StoryRunView.swift:93-101（只有出发页放了 `StoryHostBack`）
- 触发：没网打开主题，画面只有宠物和「再试一次」；或者进了开局以后断网，骰子回到手里反复掷不出去。两屏都没有返回按钮，`SRRunScene`、`SRDuelStage` 里也没有。
- 应该：断网时能退出去；出发页同一个返回按钮放上去即可。
- 把握：读代码追到的；导航栏左边缘手势能不能退，要在手机上看

### 记后补
- [一般] `RunStore.send` 返回 false（正忙、不允许）时，`StoryHostDuel.swift:68-71` 和 `StoryHostPet.swift:38` 都不看，拿当时的状态当成结果。第 3 条就是这样变成「一直没记上」的。
- [一般] 401（登录过期）、`DR_NEED_UPDATE` 没有单独处理，都显示成「可以再交」。
- 公用文件：整个分支在 L22StoryRun 和 Checks 以外只加了 `CheinAssets/assets/story-run/` 的四个素材和 `tools/story-run-assets/hand_font.py`，没有动旧页面。

### 看过没有问题的
每个接口的路径和参数、`sessionId` 拿到以后每次都带、旧版本号的回应不盖新的、`DR_CONFLICT` 只重读不重发、支线 seq 用 `side.tries` 且重交不变、支线提示 seq、逐项判先看是不是已经判过再交、恢复球的 seq、掷过没定重进接着问、开局定下的宠物中途不变、输赢点数结局都取服务器的。
