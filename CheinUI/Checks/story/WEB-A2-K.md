# A2-K 任何主题的一站都走新题面

**Swift 未跑，界面未编译。** 代码要和 `dice/app-questions-integ` 合在一起才编得过：`QZKit`、七种题的画面和六个着色器都在那边，`CheinUI/Package.swift` 也点名要那六个着色器。先合那边，再合这份。

## 七种题：从哪进、换成什么、交哪个接口、退回哪里

改之前，`L19LivePlay` 的 `.sheet(item: $model.liveStop)` 有三条路：剧情岔路 `L19StoryForkSheet`、整页玩法 `L19LiveKitSheet`、到站问答 `L19LiveStopSheet`。

| 题 | 原来从哪进 | 题的数据在哪 | 换成 | 答案交到 | 退回 | |
|---|---|---|---|---|---|---|
| 选择（站点自己的选项题） | 到站问答弹层 | `L19PlayStation.question/options` | 铺满的 `QZQuestionScreen` | `l19Answer` → `/api/play/answer` | 到站问答弹层 | ✓ |
| 选择（特殊玩法 `qa`） | 整页玩法 | `playKit.qa` | 同上 | `SUBMIT_QA {optionId}` | 整页玩法 | ✓ L19 这边；等主机 |
| 选图（`qa`，每项都有图） | 整页玩法 | `playKit.qa` | 同上 | `SUBMIT_QA {optionId}` | 整页玩法 | ✓ L19 这边；等主机 |
| 选字（`qa` 打字带字池） | 整页玩法 | `playKit.qa.letterPool` | 同上 | 逐项 `POST check`，再 `SUBMIT_QA {input}`；没有逐项判就只交整份 | 整页玩法 | ✓ L19 这边；等主机 |
| 选字（`hangman`） | 整页玩法 | `playKit.hangman` | 同上 | 逐项 `POST check`，再 `SUBMIT_HANGMAN {slots}`；同上 | 整页玩法 | ✓ L19 这边；等主机 |
| 排序（`sort`） | 整页玩法 | `playKit.sort` | 同上 | 逐项 `POST check`，再 `SUBMIT_SORT {order}`；同上 | 整页玩法 | ✓ L19 这边；等主机 |
| 连线（`match`） | 整页玩法 | `playKit.match` | 同上 | 逐项 `POST check`，再 `SUBMIT_MATCH {pairs}` | 整页玩法；没有逐项判也走它 | ✓ L19 这边；等主机 |
| 分类（`classify`） | 整页玩法 | `playKit.classify` | 同上 | 逐项 `POST check`，再 `SUBMIT_CLASSIFY {placement}` | 整页玩法；没有逐项判也走它 | ✓ L19 这边；等主机 |
| 剧情选择（`branch`） | 剧情岔路卡 | `l19StoryFork` | 同上 | `l19ChooseFork` → `CHOOSE {optionId}` | 剧情岔路卡 | ✗ 开关关着：画面 a5-6 还没合，现在是空白 |

「等主机」：`App/` 不在这次能改的范围。站点上的 `questionKit`、`l19Question`、`l19SubmitQuestion` 主机还没填，填之前这几种照旧走整页玩法，题做得完。

## 规则

| 编号 | 哪一处 | 原来 | 现在 | 文件 | |
|---|---|---|---|---|---|
| 1 | 认不认得 | 不分 | `QZKit` 回 nil 就走原来的，记一条日志 | L19QuestionPage | ✓ |
| 2 | 到没到站 | 基础题在同一个弹层里先到站再答 | 先走原来的到站步骤，到了弹层收起、直接进题 | L19Model、L19LivePlay | ✓ |
| 3 | 特殊玩法和到站的先后 | 特殊玩法在前，不等到站 | 不变：先题，后到站和基础题 | L19QuestionPage | ✓ |
| 4 | 对错 | 弹层里一条横幅，再弹一句 | 画面自己演，不再弹；只听服务器 | 同上 | ✓ |
| 5 | 冷却 | 服务器的一句话 | 画面上一条越来越短的线；秒数来自 `mistakeCooldownSec` 或 `data.wait` | 同上 | ✓ |
| 6 | 次数用完、过时 | 站点页的结束样子 | 看完服务器的话，点「继续」；站没完就接原来的页面 | 同上 | ✓ |
| 7 | 没送到 | 「上次提交待确认」 | 题面上「再交一次」，同一个编号 | 同上 | ✓ |
| 8 | 重发不重复 | 日志重放 | 特殊玩法带同一个编号；基础题先读服务器，有结果用结果，没结果只重放那一条；岔路只重放 | 同上 | ✓ |
| 9 | 杀掉重进 | 横幅加重试 | 本机存着那一份，停在「没送到」；逐项判过的照服务器给的摆回来 | 同上 | ✓ |
| 10 | 做完最后一站 | 直接翻到完成页 | 先看回应，点「继续」再翻 | L19Model | ✓ |
| 11 | 没做完就走 | 弹层收起 | 站点还在原处；切出去不到 30 分钟回来，题还开着 | L19Model | ✓ |
| 12 | 摆到一半、还没交就点返回 | 不留 | 不留（交过的、判对过的留着） | | ✗ 外壳要一直挂着才留得住，铺满的这一层关掉就没了 |
| 13 | 连着两次没收，或交不了 | 一直在弹层里 | 马上回原来那条路 | L19QuestionPage | ✓ |
| 14 | 外观、配色 | 不跟主题 | 主机给的主题外观；没给用现在选中的，名字不认得照 `L19LookPalette` 的老规矩退 | 同上 | ✓ |
| 15 | 宠物 | 没有 | 主机给的选中的那只，没有是阿蓬；静止的一张加一句话 | 同上 | ✓ 动作等 `SRPetVisitView` 公开 |
| 16 | 支线题 | 主机里还没有支线题的入口 | 同一套 `QZKit`、同一个页面 | | ✗ 没有数据可接 |
| 17 | 剧情选择只有一个选项的那种 | 岔路卡替玩家选好 | `QZKit` 不认，仍走岔路卡 | | ✓ 题做得完 |

## 题页上我画的那几样，和网页逐项对

网页 390 × 844；`RP.set(0, 主题, 'default')` 再 `RP.q('order')`，等 4.5 秒，四套各截一张；返回钮的数另用 `RP.q('choice')` 量了七组主题加配色。题本身的样子归题目组，这里不重复。

| 编号 | 哪一处 | 网页 | App 改成 | |
|---|---|---|---|---|
| 18 | 返回钮位置、大小 | 左 16，安全区下 6，42 × 42 | 一样；点按区 44 | ✓ |
| 19 | 返回钮形状 | 圆；城市是方块，右上、左下各切 8 | 一样 | ✓ |
| 20 | 返回钮底色 | 星尘、末世：字色 8%；纸本默认 #3E3933 82%，其余配色 #FFFCF4 70%；城市 #19F0FF 10% | 一样 | ✓ |
| 21 | 返回钮箭头 | 约 6 × 12，粗 2.2 | 系统箭头 15 号半粗 | ✓ 要画图再比 |
| 22 | 返回钮做题时看不看得见 | 只有星尘看得见，另三套被压暗的底盖住 | 四套都看得见 | ✗ 有意不同：这一层是单独铺满的，盖住就没有路回去 |
| 23 | 题后面的背景 | 主题自己的：星空、纸、雷雨、街 | 主题的纯底色 | ✗ `SkinBackdrop` 没公开，题目组或底座公开后换 |
| 24 | 题从故事的字里变出来、做完飞回故事 | 有 | 从屏幕中间展开，原地淡出 | ✗ 普通主题现在是站点列表，没有故事里的字可用 |

`L20Play` 没有改：里面七种题的面板只在预览里出现（`L20Play.previewOnly`），玩家看不到，也不向服务器交答案。

## 主机（`App/CheinDataL19GamesLive.swift`）要接的

1. `L19PlayStation.questionKit`：看 `advancedConfig` 里开着的那一段，和 `hasBranchKit` 同一种写法，不开局。
2. `l19Question`：用 `forkRuntime` 那个协调器取状态，回这一段的 JSON。有限时、前面还有别的玩法没做完的，回 `.empty`。
3. `l19SubmitQuestion`：`.whole` 走 `review` 加 `submit`；`requestID` 第二次来只能 `recover`、`retryExact`，绝不新建。`.step` 走 `POST /api/play/check/run/check`，带 `nodeId`、`seq`；404、`DR_OFF`、`DR_BAD_REQUEST` 回 `.unavailable`。最后一份交成以后照岔路那样 `acceptAdvanced`。
4. `L19GamesUsage`（`App/CheinUsageLive.swift`）是一层包装，这三个新方法都要转过去，不然一直是默认的「没有」。
5. `lookFamily`、`lookPalette`、`pet`：现在没有人填。不填就用默认外观和阿蓬。
6. 站点选项题的回话分不清「答错」和「服务器不收」（两样都是 `.rejected(.server(…))`），现在都按答错演，话照服务器的。要分开得主机多给一种。
