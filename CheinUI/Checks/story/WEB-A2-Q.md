# A2-Q 七种题接到真的数据上（主机）

**Swift 未跑，界面未编译。** 新测试 `Tests/CoreTests/PlayQuestionKitTests.swift` 写了，没跑。node 上跑过的见最后一节。
这份只有数据层，不画画面，所以没有网页截图，也没有位置、颜色的数可比。

## 每种题

开局都是 `PlayAdvancedCoordinator`（`POST /api/play/advanced/start`，和站点整页是同一个），整份都交 `POST /api/play/advanced/action`，编号就是 `idempotencyKey`。

| 题 | 站点配置里要有 | 开局后读哪一段 | 整份交什么 | 逐项交什么（`POST /api/play/check/run/check`） | 和小程序 `contract.js` 对过 | |
|---|---|---|---|---|---|---|
| 选择 | `qa`，`PICK`，不是多选，没有证据表、音频、题图 | `playKit.qa` | `SUBMIT_QA {optionId}` | 不逐项 | 整份逐字段一样 | ✓ |
| 选图 | 同上，每项都有图（有没有图由题面认） | `playKit.qa` | `SUBMIT_QA {optionId}` | 不逐项 | 和选择同一个字段；带图的配置没单独跑 | ✓ |
| 选字（问答打字） | `qa`，`TYPE`，有 `letterPool` | `playKit.qa` | `SUBMIT_QA {input}` | `{text}` | 只读代码对过，没跑 | ✓ |
| 选字（猜词） | `hangman`，`inputMode=pool` | `playKit.hangman` | `SUBMIT_HANGMAN {slots}` | `{text}`，整个词 | 整份逐字段一样 | ✓ |
| 排序 | `sort`，各项没有图 | `playKit.sort` | `SUBMIT_SORT {order}` | `{order}` | 整份逐字段一样 | ✓ |
| 连线 | `match`，右边可以多几条 | `playKit.match` | `SUBMIT_MATCH {pairs}` | `{pair}` | 整份逐字段一样 | ✓ |
| 分类 | `classify` | `playKit.classify` | `SUBMIT_CLASSIFY {placement}` | `{cat, rows, in}` | 整份逐字段一样 | ✓ |
| 剧情选择 | `branch` | `playKit.branch`，没有就 `branch` | `CHOOSE {optionId}` | 不逐项 | 整份逐字段一样 | ✓ 画面那边的开关还关着，照旧走岔路卡 |

逐项的内容由题面（`QZPayload.check`）拼好，主机原样放进 `payload`，另外带 `topicId`、`activityId`（活动局才有）、`nodeId`、`seq`，不带 `stop`。

## 规则

| 编号 | 哪一处 | 怎么做 | |
|---|---|---|---|
| 1 | 认题 | 只看 `advancedConfigJson`。先后照 `PlayKitScreenKind.priority`，猜词照小程序排在问答后面；轮到的第一种是七种题才给 | ✓ |
| 2 | 不给的 | 限时、组队、拍照、多选、证据表、键盘猜词、指认结案、自由探索，还有不认得的段 | ✓ |
| 3 | 开局以后再认一次 | 前一种做完了轮到下一种；轮到的不是七种题、限时、组队、恢复挑战，回 `.empty`，走站点页 | ✓ |
| 4 | 已经结束的站 | 服务器记着的那一局只读，不另开 | ✓ |
| 5 | 重发 | 同一个编号还没结果：只查回执、原样重放第一次那份字节 | ✓ |
| 6 | 杀掉重进 | 每站这次启动第一回交，先查这个编号的回执，查到就用；断网就回「不知道」，不发 | ✓ |
| 7 | 别的一份还没结果 | 不交新的，回「交不了」，回站点页处理 | ✓ |
| 8 | 被拒 | 服务器回执写明 `intentNotExecuted` 才放掉那一份；没有证明一律算「不知道」 | ✓ |
| 9 | 逐项判过以后交整份 | 先再读一次，用最新的版本号；读不到回「不知道」 | ✓ |
| 10 | 逐项判有没有 | 合同只写了交了以后怎么退回，没写事先怎么知道。用一次 `GET run/state` 带 `nodeId`：200 且 `enabled=false` 算有，别的都算没有。不拿答案去试 | ✓ |
| 11 | 做完了 | 和站点页一样把结果交给这一局（`acceptAdvanced`），后面的基础题才过得去 | ✓ |
| 12 | 提示 | 只给文字的：站点直接带下来、不影响得分的；阶梯里免费的、看过的。扣分的、看答案的、会用掉免费次数的不给 | ✓ |
| 13 | 外观、配色 | `themeFacts.look`，大写换成小写；没有给 nil | ✓ |
| 14 | 宠物 | 现有代码里没有「选中的那只」可读，给 nil，画面用阿蓬 | ✗ 没有数据 |

## 错误怎么翻

| 服务器 | 主机回 |
|---|---|
| `DR_WAIT` | `.wait`，秒数是 `data.wait` |
| `DR_ENDED`；整份交时这一局已经结束 | `.over` |
| `DR_OFF`、`DR_BAD_REQUEST`、`DR_LOGIN`、404 | `.unavailable`，这一站这次启动里不再逐项判 |
| `DR_ORDER`、`DR_NOT_YOURS`、`DR_CONFLICT`、其它 `DR_` | `.refused` |
| 429 | `.wait`，没给秒数就 10 秒（合同：每 10 秒 60 次） |
| 断网、5xx、看不懂 | `.unknown` |

整份交走的是现有接口，冷却没有 `DR_WAIT`，只有一句话，回 `.refused`。

## 要别人接的

1. **逐项判现在发不出去。** 正式环境只放行登记过的路径。要加：`App/ReviewedPlayerWriteLeases.swift` 的 `playPaths` 加 `api/play/check/run/check`，`playRuntimeReadPaths` 加 `api/play/check/run/state`；`Core/ChinaReviewedRouteCapability.swift` 登记这两条。加之前 `stepwise` 一直是 false：选字、排序交整份，连线、分类照旧走站点页。
2. `App/CheinUsageLive.swift` 的 `L19GamesUsage` 没转这三个新方法。我在 `App/CheinDataL19GamesLive.swift` 里用扩展补上了；那边正式加的时候把扩展删掉，不然重名。
3. 同一个 `L19GamesUsage` 也没转 `l19StoryFork`、`l19ChooseFork`、`l19RetryFork`，看代码岔路卡在正式包里一直是「没有」。这是原来就有的，没动。
4. 排序拼出来的大词在回应的 `words` 里，`L19QuestionReply.judge` 只装 `judges[nodeId]`，带不过去。`peek` 在 `judge` 里，原样带了。
5. 选中的宠物：有接口以后填 `L19PlayRead.pet`。
6. 新测试文件只进了 SwiftPM（`Tests/CoreTests`），工程文件没动。
7. `check_release_routes.py` 会多报一条：App 里写了、后端 master 还没有的路径从 549 变成 550（基线 548，没有这份时就已经超了）。后端把 `check/run/check` 合进 master 后会消掉。基线没改。

## 在 node 上跑过的

- 六段配置、六份答案直接从测试文件里读，过一遍小程序的 `pickPlayKit`、`contract.js`、`serverAction`、`serverPayload`：动作名和内容 6 条都一样。
- 合同自带的考题 94 条、假服务器自检 33 条都过。
- 假服务器上带 `nodeId` 走了连线：没判过、判过、同一个 `seq` 重发、重新来过的冷却、参数不对，回应的样子和 Swift 里读的字段对得上。这是看回应对的，不是跑 Swift。
- 仓库里 144 个会读到源码的 Python 检查，和 `dice/app-story-integ` 逐个比：除上面第 7 条，结果都一样（原来就没过的还是没过）。
