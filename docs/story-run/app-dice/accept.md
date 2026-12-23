> **总负责 12-23 17:09 更正：启动消息里「先装好 Swift 并跑通 check.sh」这句作废。云端不许用任何办法装 Swift，也不改环境设置；已经装了的，不要再用。规则用 node 按同一份考题验，标「Swift 未跑」，Swift 由组长在本机跑。**

# A-验收 · 分支 dice/app-dice-accept · 测试目录 `Accept` · 前缀 `SRAccept`
只能写：`CheinUI/Checks/dice/Tests/Accept/`、`CheinUI/Checks/dice/accept.sh`、`CheinUI/Checks/dice/ref/`、`docs/story-run/app-dice/ACCEPTANCE.md`。**不改产品代码。**

你独立于写代码的人。把 `RULES.md`、`plan/App方案.md`（第 1、3、4、7 节）和同目录 `a3-a … a6-b` 八份任务书里的条目，变成一条命令跑得完的检查，约一分钟。

1. **标准答案从原型里取，不从 Swift 里取。** `ref/make.mjs`：用 node（和一个最小 DOM 替身，或无头浏览器）跑 `proto/run/src` 的 `die.js skin.js open.js win.js pet.js ball.js`，导出 `ref/*.json`：二十个面的编号、法线、平放朝向；四主题 × 五配色的骰子颜色；`deal(1…20)` 和把手移动；七档的 `TIME TAIL LIMIT`；13 个动作的帧数帧率往返；恢复球的位置和常量。JSON 提交进来，检查时不需要 node。
2. **`Accept/*.swift`** 按任务书写死的函数名写检查。写代码的人还没交，所以一组一个文件（`AcceptDie.swift` …），`accept.sh` 发现对方的 `Logic/` 目录还没有就跳过那个文件并标「未交」，不让一个没交的卡住全部。
3. 至少有：1000 次落点一致；1～5 颗幸运哪几面暖、什么颜色；重掷烧光、没幸运不能重掷；同一请求不重复提交；断网可再扔；三场 × 每种输赢，加成加输赢合起来 `continueAt ≤ 3.85`（把 `SRDuelTimeline.handoffAt` 接到 `SRWinPlan.elapsed` 上算，这一条只有你能查）；阿蓬动作表与内存预算；恢复球倾斜、手指、不动三种都能通关；震动表齐全、关掉不震；四主题 × 五配色对比度；减弱动态步骤一步不少；宠物的话里没有剧情和地点。
   另加：五个宠物每个都走一遍，默认是阿蓬；`DGNudge` 每个等玩家动手的画面都用到了；写一份 `ref/web-elements.json`：从原型源码里数出本组负责的每个元素（动效、状态、台词、手势、进出场，带 `文件:行` 和负责的编号），检查时逐条对各人交的网页对照表，没认领的标红。
4. **源码检查**（grep 级，进 `accept.sh`）：`Logic/` 只 import Foundation；没有 `SceneKit RealityKit`；没有新的 `.metal`；没有「示例文字」；代码里没有写死的「阿蓬」（`DGPet.name` 除外）；没有 `print(`、写死的网址；界面文件里的动画都读了减弱动态；`CMMotionManager`、`CADisplayLink`、`CHHapticEngine` 都有停的地方；没人改了 `L19* L20* CheinRoute CheinDesign Package.swift`（和 `origin/ui/batch-1222-b27` 比）。
5. `accept.sh` 最后打印一张表：条目 | 过 / 没过 / 未交 / 未验，返回码跟着走。真机、旁白、帧率、Mac 编译、画面并排：写「未验」，不装作验过。
6. `ACCEPTANCE.md`：条目表，加一份截图清单（主题 × 配色 × 状态，每格写明原型怎么跳到这一步 `RP.set / RP.go / DICE.force`，App 里是哪个预览名）。

第一轮别人的代码还没有：先交 1、2、4、5 的架子和标准答案，用你自己写的最小假实现证明检查真的会红也会绿（假实现放在 `Tests/Accept/` 之外的临时目录，不提交）。之后会再叫你一次，对着真代码跑。

**没有 Swift 时**：`accept.sh` 分两半。有 `swift` 就跑 `check.sh AcceptTests`；没有就跑 `node/*.mjs` 对 `ref/*.json`，表里那几行写「node 过，Swift 未验」，不写「过」。源码检查两种情况都跑。

**合同**：标准答案还要包括 `contract/dice-run/dice-run-cases.json` 里和本组有关的（分点、输赢、幸运、重掷、恢复），直接引用，不另抄一份改过的。生命、体力分点至少 1；两样都归零只来一次球；没有请求号，断网先取状态。
