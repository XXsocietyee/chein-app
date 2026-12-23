# 游玩菜单里的卡：怎么接、数据从哪来

界面只认 `StoryToolsRead`，不联网。主机读好填进去；没有的给 `nil` 或空数组，那一格就不出现。接口没有的不要自己算。

## 怎么接

```swift
.sheet(isPresented: $open) {
    StoryToolsSheet(kind: .bag, data: keeper.read, phase: keeper.phase, busy: busy, onClose: { open = false }) { act in … }
        .environment(\.storySkin, skin)
}
```

- 外形、高度、底、关闭按钮都在里面了，**外面不要再加** `presentationDetents`、`presentationBackground`、`storySheetHeights()`，也不要套 `L19SheetView` 那层标题。
- 菜单里哪一行出现：`data.offers(kind)`。`.status`、`.cast`、`.settings` 是新加的。
- `onAct`：`.use/.drop/.take` 有 `act.run` 就发 `RunStore.send`，没有就是主题自己的东西，走原来的背包写入（`PlayThemeBackpackActions`）；`.recover` 去恢复球；`.set` 改设置；`.reload` 重读。
- 别的弹层要同样的外形：里面那个视图最外层加 `.storySheetShape(content: 量出来的正文高)`。
- 盖章：故事页加 `.storyStampFlights(read, paused:, bag: 菜单按钮的中心, onLanded: { landed += 1 })`，菜单按钮加 `.storyBagBump(landed)`。
- 换掉哪里：`L19Sheets.swift` 的 `content` 里 `.bag`、`.cast`、`.hints`、`.clues`、`.record`、`.evidence` 六个分支（`L19Model.swift` 的 `L19Sheet`）。`L19PlayMenu.swift` 管的是队伍广播和联系主办，这几张卡不经过它。

## 每张卡用到的字段

「掷骰局」是 `GET /api/play/check/run/state` 的 `data`，App 里是 `RunState`。`L19PlayRead` 在 `L19GamesData.swift`。「核对」一栏：✓ 在源码或合同里看到了；待查是只知道有这个接口，字段没逐个对。

| `StoryToolsRead` 里的 | 哪张卡用 | 从哪来 | 核对 |
|---|---|---|---|
| `topic` | 记录、这一趟、邮戳 | `L19PlayRead.title` | ✓ |
| `stops[].id` | 全部 | 站在作者站序里的位置，从 1 数，和 `road.now`、`items[].stop` 同一套。**不是** `L19PlayStation.id`（那是服务器编号） | ✓ 合同第 3 节 |
| `stops[].name`、`.done`、`.pass` | 全部 | `L19PlayStation.name`、`.done`、`.passed` | ✓ |
| `stops[].chapterID`、`chapterID` | 背包的任务、车票几号线 | `L19PlayStation.chapterID`；掷骰局现在在哪一章是 `road.chapterId` | ✓ |
| `stops[].answer` | 线索、任务 | 掷骰局 `answers[].payload`，是提交的原样，要换成玩家看得懂的字；没有就给 `nil`，会用 `pass` | ✓ 要转换 |
| `stops[].photo` | 证据、线索、收藏 | Core `PlayRunKeepsakes.photos(in:)`；`L19PlayStation` 没带出来 | ✓ 要带出来 |
| `stops[].hints` | 提示、成就 | Core `PlayNodeExtras.usedHints`；`L19PlayStation` 没带出来。没读到给 `nil`，不要给空数组 | ✓ 要带出来 |
| `stops[].score` | 这一趟的分数、评语 | Core 站点的 `puzzleScore`（见 `PlayPuzzleSummary`）；`L19PlayStation` 没带出来 | ✓ 要带出来 |
| `stops[].claimed` | 奖励 | `GET /api/play/journey/backpack`，Core `JourneyBackpackItem.status == "claimed"`，`id` 是服务器的站点编号，要换成站序 | ✓ |
| `covers` | 收藏没有照片时的图 | `L19PlayRead.chapters[]` 的 `pictureURL`，键是章 id | ✓ |
| `run` | 背包、我的状态、任务、骰子、道具 | 整份掷骰局 | ✓ |
| `run.stat`、`.caps`、`.zero` | 背包、我的状态 | 同名 | ✓ |
| `run.items` | 背包、获得道具 | 同名 | ✓ |
| `run.tally.first`、`.wrong` | 记录、这一趟、我的状态 | 同名 | ✓ |
| `run.log[].text` | 我的状态，最近四次 | 同名 | ✓ |
| `run.clue` | 线索 | 同名 | ✓ |
| `run.start`、`.mid`、`.end` | 这一趟 | 同名 | ✓ |
| `pet` | 线索的落款 | 掷骰局 `pet`；没开局用 `L19PlayRead.pet` | ✓ |
| `bag` | 没有掷骰的主题的背包 | `GET /api/play/theme/state`，Core `PlayThemeBackpack` 的 `values`、`items`、`pending`、`used`、`capacity` | ✓ |
| `clues` | 线索 | 同上，`clues[]` 的 `name`、`content`；`from` 用 `blocks[].source` | ✓ |
| `openStop` | 提示 | 主机自己知道打开着哪一站 | ✓ |
| `past` | 记录 | `GET /api/play/theme/history`，Core `PlayThemeRecords` 的 `sceneName`、`endedAt`、`summary` | ✓ |
| `medals` | 这一趟 | `GET /api/play/theme/card`，同一个文件里的 `medals` | ✓ |
| `ending` | 这一趟 | `GET /api/play/ending` 或 `/api/play/journey/ending`；掷骰局只给 `ending.endingId`，名字要从结局章里对。查过：`/api/play/ending` 只有 `opener`、`fragments`，没有名字；名字是 `/api/play/journey/ending` 的 `title`，这一局走完才问 | ✓ |
| `people` | 人物表 | Core `PlayExperienceDocument.castPayload` 的 `castConfig.cast[]`（`CastRuntimeFacts.config`）：`id`、`name`、`identity` | ✓ |
| `speaker` | 这一趟的评语落款 | 查过：`castConfig.cast[]` 没有标谁是主角，不猜，给 `nil`，界面用自带的称呼 | 没有 |
| `settings` | 设置 | 主机自己的开关。旁白是 `L19Session` 的 `narration` / `toggleNarration()`；大字号、减弱动态 App 跟系统走，**不要给**；配乐按决定 #57 不放，**不要给** | ✓ |

## 现有接口里没有的

都不显示，也没有编。要的话请后端加。

| 缺什么 | 网页哪里用 | 现在怎么办 | 建议 |
|---|---|---|---|
| 这一局用了多久 `seconds` | 记录、这一趟 | 那一行不出现 | 掷骰局里加开始时间；先查 `/api/play/run-session` 有没有 |
| 走了几公里 `kilometres` | 这一趟 | 那一格不出现 | 用主题自己的路线长度，要字段 |
| 行动次数 | 我的状态 | 不出现。`tally.act` 是走过几站，不是这个数 | 不加也行 |
| 玩家在这条线上叫什么 `you` | 我的状态的大字 | 没有大字 | 给会员昵称即可 |
| 道具的图 `pictures` | 背包、获得道具 | 写名字第一个字 | 答对送的那五件只有 `id`、`name`；问话送的有 `img`，但 `RunItem` 现在没有这一项 |
| 道具的一句话 | 点开一件 | 不出现 | `items[]` 加 `tip` |
| 城市名 | 邮票、星图、徽章、车票 | 只写站号 | 主机知道就能给，`StoryToolsRead` 再加一项 |
| 彩蛋个数 | 这一趟的成就 | 不出现 | 不加也行 |
| 没有掷骰的主题：一次答对几题、答错几次 | 记录、这一趟 | 不出现，不在手机上数 | 服务器记 |

## 主机实际怎么接的（A2-T）

写在 `App/CheinDataL19GamesLive.swift` 末尾（工程要逐个登记文件，没有开新文件）。Swift 未编译。

- 这一局用页面手上的那份 `PlaySnapshot`，没有才读；读不到才 `.failed`。其余四样一起读，哪样失败哪样空着：`theme/state`（走完再加 `theme/card`）、`theme/history`、`journey/backpack`、`journey/ending`（走完才问）。
- 主题开没开背包，`/api/play/nodes` 里没有字段，只有 `theme/state` 的 `inventoryEnabled` 知道。所以每局问一次，说没开就记在内存里，不再问；这种主题的 `bag`、`clues`、`medals` 都空着。
- `stops[].hints`：服务器只给算解谜分的站（`puzzleScoring`）发 `usedHints`，别的站给 `nil`。
- `stops[].claimed` 没有「没读到」这一档：`journey/backpack` 失败时是 `false`，奖励卡写成「已得到」那一档。
- `openStop`、`settings`：打开着哪一站、旁白开关都在 `L19Session` 里，主机拿不到，没给。要的话在界面那边补。
- `run`：App 里没有 `RunTransport` 的实现，给 `nil`；`stops[].answer` 跟着没有。
- 写：`PlayThemeBackpackActions` 在 App 里从来没有装过，`PlayThemeBackpackTransport` 也没有实现，所以 `.use/.drop/.take` 现在都回 `.unavailable`，「使用」「丢掉」不出现。发送和恢复的代码写好了，等 `PlayThemeAuxiliaryStore` 给出带 `actions` 的协调器就会走。
- 服务器拒绝背包写入时，`PlayThemeBackpackActions.fail` 把它记成 `unknown`，原话不留下来，所以会回 `.unknown`。要显示原话得改 Core。
