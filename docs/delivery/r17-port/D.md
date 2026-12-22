STATUS: in progress - 表已交，代码在做

# r17 port · lane D

分支 `ui/r17-port-D`，自 `ef699b748`。车道：L25、L19、L20、L32、L31、L33、L26、L30。

## 0. 玩家实际走到的游玩屏（逐条核过代码）

- **P1（主路径）**：`QuestifyApp.appRoot` → `NativeSessionRoot` → `CheinAppRoot` → `L19GamesRoot(play-session)` → `L19Root.page` → `L19LivePlay`。数据来自 `App/CheinDataL19GamesLive.swift`；票夹（`L13Orders/TicketViews`）和主题页（`L17Topics`）带 `activityId` / `topicId` 进来。
- **P2（P1 里的玩法站）**：`L19LivePlay` 打开 `kit == true` 的站 → `L19LiveKitSheet` → `L19GamesLive.l19StationPage` → `PlayLiveStationPage`（`App/PlayExperienceView.swift`）→ `PlayExperienceNodeView` → `PlayAdvancedView` → `PlayKitScreen` / `NativeGameScreenHost`。所以 PlayKit* 与 NativeGameKits* **能从新游玩屏走到**，不只在旧屏。
- **P3（旧游玩屏，仍可达的次要路径）**：`NativeSessionRoot` 上的 `NativeSessionLinkIntake`（分享的游玩链接、店门二维码）→ `NativeEntryLandingView` → `MPParityDestination(.screen("pages/play/index"))` → `MPReviewedPageScreen` → `SessionPlayRuntimeView` → `PlayExperienceView`；店门码直接到 `SessionPlayRuntimeView`。
- **P4（主题详情）**：`CheinAppRoot` → `L17Topics` 主题页，数据 `App/CheinDataL17TopicsLive.swift`。旧主题页 `SessionTopicDetailView` → `TopicXcxSections` 只剩 `NativeSessionDestination`（圣诞路线列表）与链接落地页能到。

## 1. 表

| 项 | 玩家得到什么 | 挂载的屏 / 路径 | 结论 |
|---|---|---|---|
| L25 | 新后端字段在 App 里生效 | 见 §2 | 外观键 `look` 上线线已有；其余字段没有现成的屏，列出不搬 |
| L19 | 答题前看到「现场观察 / 知识题 / 线索推理」 | P2（也覆盖 P3） | 搬 |
| L20 | 强调色当小字时 ≥4.5:1 | P3 与外观预览 | 上线线已有同用途的 `CYThemeLookColors.readableAccent`，用它，不另建 token；补卡面口径与漏用处 |
| L32 | 户外能看清：牛皮纸主色 `#651E15`、不达标的配色值、浅底时系统控件跟着变浅、答错提示不只靠灰字 | P3（配色）；P2（答错提示） | 搬；只改不达标的值 |
| L31 | 0.85 公里不再显示成 0.9 | P4 新主题页；旧主题页一并 | 移到 CheinUI 主题页 |
| L33 | 断网重读时保留上次读到的路线（只读 + 重试）；低电量模式降定位精度 | P1 与 P3；定位 P3 | 移到 P1，P3 一并 |
| L26 | 每条路线每个状态恰好一个下一步（测试） | Core 测试 + 夹具 | 搬，另加 P1 站点列表的断言 |
| L30 | 上架文档与离线检查 | 文档 | 搬，基线改为当前上线线 |
