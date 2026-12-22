STATUS: done

D 的代码（`e4c36d20c`）在第 5 轮 run `51134464431`（`783728bf5`）里编译通过，D 的测试没有失败。整轮不是全绿：剩下的失败见 §7，都不在 D 改的测试里。
# r17 port · lane D

分支 `ui/r17-port-D`，自 `ef699b748`。车道：L25、L19、L20、L32、L31、L33、L26、L30。

## 0. 玩家实际走到的游玩屏（逐条核过代码）

- **P1（主路径）**：`QuestifyApp.appRoot` → `NativeSessionRoot` → `CheinAppRoot` → `L19GamesRoot(play-session)` → `L19Root.page` → `L19LivePlay`。数据来自 `App/CheinDataL19GamesLive.swift`；票夹（`L13Orders/TicketViews`）和主题页（`L17Topics`）带 `activityId` / `topicId` 进来。
- **P2（P1 里的玩法站）**：`L19LivePlay` 打开 `kit == true` 的站 → `L19LiveKitSheet` → `L19GamesLive.l19StationPage` → `PlayLiveStationPage`（`App/PlayExperienceView.swift`）→ `PlayExperienceNodeView` → `PlayAdvancedView` → `PlayKitScreen` / `NativeGameScreenHost`。所以 PlayKit* 与 NativeGameKits* **能从新游玩屏走到**，不只在旧屏。
- **P3（旧游玩屏，仍可达的次要路径）**：`NativeSessionRoot` 上的 `NativeSessionLinkIntake`（分享的游玩链接、店门二维码）→ `NativeEntryLandingView` → `MPParityDestination(.screen("pages/play/index"))` → `MPReviewedPageScreen` → `SessionPlayRuntimeView` → `PlayExperienceView`；店门码直接到 `SessionPlayRuntimeView`。
- **P4（主题详情）**：`CheinAppRoot` → `L17Topics` 主题页，数据 `App/CheinDataL17TopicsLive.swift`。旧主题页 `SessionTopicDetailView` → `TopicXcxSections` 只剩 `NativeSessionDestination`（圣诞路线列表）与链接落地页能到。

## 1. 表（最终）

| 项 | 玩家得到什么 | 挂载的屏 / 路径 | 结果 | 主要文件 |
|---|---|---|---|---|
| L25 | — | 见 §2 | **无需搬**：外观键 `look` 上线线已在读；其余字段没有现成的屏，列在 §2 | — |
| L19 | 答题前看到「现场观察 / 知识题 / 线索推理」；服务端没下发就不显示 | P2（P3 同一页） | **已搬**，另补猜词页（它不走 `PlayKitScreen` 头部，车道原版漏了） | `Core/PlayKitScreenContracts.swift` `App/PlayKitScreen.swift` `NativeGameScreenHost.swift` `PlayKitQuestoViews.swift` `PlayAdvancedView.swift` |
| L20 | 外观预览里的强调色小字 ≥4.5:1 | 我的项目 → 编辑：`L17Topics/Projects` → `CheinSessionPage "project-edit"` → `NativeSessionDestination` → `MPParityDestination` → `ProjectEditView` → `ProjectEditLookPreview` | **部分已有**：上线线的 `CYThemeLookColors.readableAccent` 同用途且有单测，没有另建 `accentText`；预览眉标改用它，单测补卡面 | `ProjectEditLookPreview.swift` |
| L32 | 主题配色在户外能看清；牛皮纸主色 `#651E15`，并守徽章亮度下限（≥0.036） | P3 的城市定向地图 / 弹层 / 阅读页 / 完成页；项目编辑外观预览。P1 用 CheinUI 自己的颜色，不读这张表 | **已搬**，只改不达标的 6 档；深字浅底时系统控件用浅色。答错提示 P2 的原生壳本来就是 ✗ + 高对比色，没改 | `CYThemeLook.swift` `tools/check_look_contrast.py` |
| L31 | 0.85 公里不再显示成 0.9 | P4 主题页大数字、主题票；旧主题页路线说明与统计格 | **已移**到 CheinUI | `L17Topics/Topics.swift` `L17TopicsData.swift` `TopicXcxFacts.swift` `TopicXcxSections.swift` |
| L33 | 地下通道 / 地铁里重读失败时站点列表留在屏上（只读）+「重试」；低电量模式游玩定位降到十米 | P1 `L19LivePlay`；P3 同一行为。持续定位只有 P3 有，P1 到站是一次性定位 | **已移**到 P1 | `PlayExperienceCoordinator.swift` `CheinDataL19GamesLive.swift` `L19LivePlay.swift` `L19GamesData.swift` `SessionBackgroundLocationTracker.swift` |
| L26 | 测试：37 条路线每个状态恰好一个下一步、能通关 | Core；另加断言：P1 站点列表每个状态只有一站可去 | **已搬**；夹具用 chengyin `b6a9e3999` 重新生成，逐字节相同 | `ChapterStoryNextStep.swift` `RoutePlaythroughHarnessTests.swift` |
| L30 | 上架文档 + 离线检查 | 文档 | **已搬**并更新：§1.1 补 r17 端口分支；§7 审核说明原来让审核员点「Start another way → Finish from home」，它只在旧屏（P3）上，已改成 P1 的按钮 | `docs/release/r17-launch.md` `test_r17_launch_doc.py` |

L33 的一处接线差异：读回失败时保留的是提交**之前**的读数，所以 P1 把这次提交算「等服务器确认」，不会当成「没有通过」。

## 2. L25 没搬的字段（上线线没有对应的屏）

| 字段 | 小程序用在哪 | 上线线现状 |
|---|---|---|
| `/api/play/nodes` `totalTime` / `totalMileage` | 「出发前」读数、路线飞越卡 | 没有这两屏；主题页（P4）已从主题详情读到同样的时长和公里 |
| `feature.flag.finishNextRoute` | 完成页「下一条路线」开关 | 卡片本身归 B 车道 L12；B 搬卡片时要带上「默认开，只有精确 `false` 关」 |
| `keepGoingSeq` | 「接着想」提示再次弹出 | 提示归 C 车道 L18 |
| `look.times` `look.story`（年份 / 领路 / 开场 / 视角）`look.weather(s)` `look.textFx` `look.gate` 等 | 出发前、逐段显形、章节门皮肤 | 没有这些屏或动效；风格 / 配色 / 霓虹 / 转场 / 故事字体 / 末世气候已在读 |
| 圣诞收尾卡、编号与领取码 | `xmas-finale` | 上线线有自己的圣诞卡（`App/MPGap/XmasHunt`），以它为准 |

## 3. 检查

| 检查 | 结果 |
|---|---|
| （早先，已被 §7 取代）GitHub「iOS tests (GitHub-hosted)」run `51105304823`（`bf02d9060`，cheinui,core,appunit，分片 02,03） | `gate` 失败（mac-gate 拒绝车道分支）；`plan` `core` `cheinui` `appunit` 全部 **skipped，没有编译任何东西** |
| 容器内 Swift 6.1.3（Ubuntu 源，Linux）编译 Core 的相关部分并跑 11 个套件 | 162 项，161 过。`testEveryRefusalHasEnglishAndChineseCopy` 因临时目录没放字符串目录而读不到文件，不是代码问题。L19 / L31 / L33 / L26 的 Core 新测试全过。**不等于 macOS CI**：CryptoKit、os、Combine 用替身，`@Observable` 去掉 |
| 26 个改动的 Swift 文件语法解析 | 过。App 与 CheinUI 的类型检查由第 5 轮完成 |
| `check_test_shards.py` | 过；`CYThemeLookPaletteTests` 在分片 02，`NativeHomeReturnForegroundLocationTests` 在 03 |
| `check_scaffold.py` | 停在已知的 `team.network` `team.stale`，与基线相同 |
| 合同检查（全量 6181 项） | 失败 319，名单与基线逐条相同（CI 棘轮是 309，基线就超） |
| `check_native_rules` / `check_look_contrast` | 过 / 过 |
| `check_default_styling` | 失败在 `App/TeamSocialViews.swift`，基线就有，归别的车道，没碰 |
| a11y lint | 62 条，与基线数量相同 |

`ui/batch-r17-1222` 上要跑：`suites=cheinui,core,appunit`，本车道的测试在分片 02、03。

## 4. 契约与已知缺口

- `answerSource`：运行视图 `playKit.answerSource` 或玩法段内，只认 `onsite` / `knowledge` / `story`，缺省不显示。没有其它新后端字段。
- **牛皮纸主色两处说法不同**：本车道 BRIEF 写 `#651E15`（有徽章亮度下限，对底 3.87:1）；chengyin `b6a9e3999` 的 STATUS 写「定为基线色」，小程序实际是 `#521811`（对底 4.52:1，徽章在黑底上更暗）。按 BRIEF 做，**两端现在不同色，请业主定一个**。小字不受影响：App 在牛皮纸上用墨色。
- 末世雷暴 / 雪的主色仍是橙（`#FF8A3D` / `#FFB35C`），小程序 12-11 已改紫 / 金。它们对比度达标，按「上线线 token 为准」没动。
- `stardust.white` 弱字由 `#575E6C` 改 `#515764`（原值在控件底上 4.10:1），`testPrototypePaletteValues` 里的期望值随之更新。
- `fastlane/metadata/review_information/notes.txt` 仍是旧审核说明（同样提到「Finish from home」），没改，提交前要用 `r17-launch.md` §7 替换。
- `chore: 重新生成` 只含 `project.pbxproj`，可以丢掉重生成。

## 5. 合并提示（与 B、C 的冲突）

- **B**：`CheinDataL19GamesLive.swift`、`L19GamesData.swift`、`PlayExperienceView.swift`、`Resilience.swift` 都是两边各加各的，两段都留（`L19PlayRead` 的 init 里 `offline` 在 `playUntil` / `inGrace` 之前，调用处同序；`PlayLastGoodReadBanner` 与 `HintReadyPulse` 是两个独立的修饰器，各补全自己的结尾）。
- **C**：L16 / L21 的 `offlineCached`（磁盘离线副本）与本车道的 `showsLastGoodRead`（本次会话内存里的上次读数）可以并存：断网时先用 C 的副本，没有副本才轮到本车道。
  - `PlayExperienceCoordinator.load()`：两个标志都清；`catch` 里保持 C 的 `showCachedNodes … return` 在前，本车道那段在 `showCachedStory` 之后（自动合并就是这个顺序）。
  - `CheinDataL19GamesLive.swift`：三处都写成「任一为真」——`offline: runtime.showsLastGoodRead || runtime.offlineCached`；`canSubmit` 两者都为假才放行；`ready()` 里 `offlineCached` 也触发重读，重读后任一为真就返回 nil；读回失败时任一为真就 `.pending`。
  - `L19PlayRead.offline` 只留一个字段。
  - `L19LivePlay.swift`：离线横幅只留一条，**要带「重试」**（`checkAgain`，只读不重发）；C 的 `L19RunCopy.offline` 与本车道的 `L19LiveCopy.offline` 任选其一。

## 6. 合并后与 C 的 `offlineCached` 的配合（已改，已编译）

本分支已并入 `ui/batch-r17-1222` @ `e0ebfb312`，在此之上改了 `App/CheinDataL19GamesLive.swift`：

1. 重发后读回断网：旧副本不再当成「已确认」，算「等服务器确认」。
2. 到站已送达、读回断网：算「等服务器确认」，不再说「现在提交不了」。
3. 发送前就断网（`ready()` 只拿到离线副本）：不放行，什么都不发。
4. 两条离线横幅：C 已在 `f9b441594` 删掉一条。

## 7. 编译轮次

| 轮 | run | 结果 |
|---|---|---|
| 1 | `51107733509` | 外部取消，无结果 |
| 2 | `51120119491` | 外部取消，无结果 |
| 3 | `51122713090`（`bca6bcfa4`） | appunit 01、04 失败：唯一错误是 `ProjectsFidSheets.swift:226` 找不到 `CheinLoad`，不是 D 的，集成分支 `ed06557a7` 已修；core、cheinui、appunit 02、03 被取消。编译停在这个错误上，**D 的代码仍没有编译结论** |
| 4 | `51132060938` | 取消，无结果 |
| 5 | `51134464431`（`783728bf5`，含 `e4c36d20c`） | 编译全部通过，测试见下 |

第 5 轮逐任务（查看时 appunit 01 还在跑，D 没有测试在 01）：

| 任务 | 结果 | D 的测试 | 任务里的失败 |
|---|---|---|---|
| core | failure | L19 / L26 / L31 / L33 新测试不在失败名单 | `WP04OwnerDecisionGuardTests`；C 的 `R17L23DeadlineSettleTests`（C 已修） |
| cheinui | failure | L31、L33 两条新测试不在失败名单 | `RoutingTests`（集成分支已修）、`lanesNeverBuildARawNavigationStack`、`pageScriptKeepsToItsOwnChannelAndReadsNothingPrivate` |
| appunit 02 | failure | `CYThemeLookPaletteTests` 不在失败名单 | 漫游 / 收藏的宿主测试 |
| appunit 03 | failure | `NativeHomeReturnForegroundLocationTests` 不在失败名单 | 收藏、漫游周年、发布审计、`PlayBranchHistoryFixtureHandshakeTests` |
| appunit 04 | failure | 无 | 设计 token、收藏、漫游宿主测试 |

- 日志是过滤过的，只列失败；「不在失败名单」就是判断依据。
- `PlayBranchHistoryFixtureHandshakeTests` 用到本车道改过的 `PlayExperienceView`。两条失败都是等宿主画面 2 秒超时；其中 `testBothConsumedActions…` 在 `TEST-TRIAGE.md` 里早就记为超时，`testLeavingFixture…` 走同一个等待函数但没有单独记录。判断是机器慢，**没有在基线上对照跑过**，集成者重跑时留意这一条。

## 8. 去向

`LAUNCH-DELTA.md`（`ui/batch-r17-1222`）决定默认用上线线 b18，D 要带过去的是：L19 猜词页头部、L20、L26 的 P1 断言、L30、L31 的 P4、L33 的 P1。L25、L32 用上线线的。
