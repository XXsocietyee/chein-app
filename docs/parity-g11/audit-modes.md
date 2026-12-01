# G11 逐页核对台账 — modes 分道（18 页）

- 分支：`parity/g11-modes`
- 范围：`docs/parity-g11/page-audit.csv` 中 `lane == "modes"` 的全部 18 行（漫游、迷雾、自由探索、地图搜点、城市据点核销码、漫游历史/单次行程/据点详情/城市印章/附近队伍/我的队伍/官方线路、护照工具 4 页）
- 参考：小程序 `chengyinhub-xcx/`（只读）与设计系统 v2（`docs/design-system.md`、`/Users/arlan/Desktop/城瘾App设计与动效规范-v1-20261201.md`）

## 18 页逐页核对表

| mini_path | app_screen | structure diffs found | fixed | remaining | shot_id |
|---|---|---|---|---|---|
| `pages/roam/index` | `App/RoamBrowserView.swift` (+ `App/NativeR2/MapHome/RoamMapHomeView.swift`, `RoamMapHomeSheet.swift`, `RoamLiveSessionView.swift`) | 入口地图/漫游护照双栏、附近活动/队伍/地点、实时漫游+迷雾引擎、开始/暂停/结束确认、照片图钉与地点卡；旧版系统按钮与手画毛玻璃已清理 | 已统一 52pt DS 按钮、`cyGlass` 原生玻璃、`CYSheet` 确认弹层、`CYPhotoPinCallout`（`CYMotion` + 选择触感） | 附近筛选仍为系统分段 `Picker`（非带图标 `CYChip`）；真机/模拟器编译与截图待跑 | `24-roam-live`, `25-roam-fog` |
| `pages/play/circle/index` | `App/PlayPlayerAndCircleViews.swift` | 小程序已为退役重定向壳（有 `topicId` 转 `/pages/play/index`，缺参示错误页）；App 保留完整旧版圈层自助记录页，其中上海城市关键词选项仍用 `.buttonStyle(.bordered).buttonBorderShape(.capsule)`（2 处 G11 lint） | 将 `shanghaiKeywords` 关键词选项替换为带图标 `CYChip`（`checkmark.circle.fill` / `tag`）并补 `.sensoryFeedback(.selection)`，G11 lint 2 → 0 | 退役兼容壳，待 2026-12-31 随小程序统一摘除 | — |
| `pages/play/poi-challenge/index` | `App/PlayKitTimedChallengeView.swift` | 小程序当前分支已无独立 `pages/play/poi-challenge` 目录（收编至玩法组件）；App 计时/秒表/反应/限时输入挑战结构完整，已用 `CYHeroHeader`、`CYPillButton`、`CYStatusChip`、`.sensoryFeedback` 与减少动态效果降级 | 核对 0 处 G11 lint 违规，状态/触感/降级完整 | 依赖玩法运行态宿主截图覆盖 | — |
| `pages/searchmap/index` | `App/SearchMapExplorerView.swift` | 结构与小程序一致（导航栏搜索 + 区域/筛选/排序、离线横幅、图层开关、地图画布、视野重搜、选中点位卡含「查看活动详情」+「查看关联主题」、全部结果胶囊与 `SearchMapAllResultsSheet`、筛选/区域弹层）；存在 20 处系统 `.bordered`/`.borderedProminent`/`.controlSize(.large)` 违规，且深色玩家端图层 `Toggle` 未设 `.tint(CYDS.Tone.success)`，选点缺触感 | 全部 20 处系统按钮改为 `.buttonStyle(.cy(.primary / .secondary))`（52pt 统一尺寸），`layerControls` 两个 `Toggle` 补 `.tint(CYDS.Tone.success)`，选点补 `.sensoryFeedback(.selection, trigger: selectedPin)`，G11 lint 20 → 0 | 真机/模拟器编译与截图待跑 | — |
| `subpackageMember/free-explore/index` | `App/FreeExploreBundleLaunchView.swift` (+ `App/NativeR2/FreeExplore/NativeFreeExploreMapView.swift`, `NativeFreeExploreArrivalSheet.swift`, `NativeFreeExploreBundleDetailView.swift`) | 小程序当前分支已合并/移除原目录；App 分组列表（目录/门店可用态 → 订单/预约单元 → 预约确认 `CYSheet` → 取消/换店/评价 `CYSheet`）与地图优先模式结构完整，0 处 G11 lint | 已在 G11-modes 前序提交完成 DS v2 按钮、`CYSheet` 确认与照片图钉迁移 | 依赖真机/模拟器跑 `26/27/28` 截图验收 | `26-free-explore-pack`, `27-free-explore-map`, `28-free-explore-place-card` |
| `subpackageRoam/citynode-code/index` | `App/VerificationCodeView.swift` | 结构与小程序 `cy-qr-voucher` 一致（导航标题、带居中城瘾 Logo 的本地 QR、自动刷新倒计时、`出示给商家扫码领券`、加载/错误/缺参/未登录门禁、多席位入场码）；存在 8 处系统 `.bordered`/`.borderedProminent` 按钮违规，倒计时缺数字滚动过渡，席位选择缺触感 | 8 处系统按钮全部改为 `.buttonStyle(.cy(.primary / .secondary))`，倒计时补 `.contentTransition(.numericText)`，席位选择补 `.sensoryFeedback(.selection)`，按钮 lint 8 → 0 | 二维码白底静区（`VerificationCodeView.swift:221`）为扫码可读性必需保留 1 处 `light background` 基线项 | — |
| `subpackageRoam/history/index` | `App/RoamHistoryViews.swift` | 结构与小程序 `scene-roam-history` 一致（顶部总公里大数字 + 次漫游/家店/用时、工具快捷入口、按月分组 RunCard 含路线缩略图/日期/三项统计/勋章与邮票、漫游中空态/首次空态/错误态、缩放转场 `cyHeroSource`） | 核对 0 处 G11 lint，按钮与数值滚动 `.contentTransition(.numericText())` 已就位 | 真机/模拟器截图待跑 | — |
| `subpackageRoam/poi-detail/index` | `App/RoamItemDetailView.swift` (+ `RoamPlaceHeaderView.swift`, `RoamPOIActions.swift`) | 结构与小程序 `scene-roam-poi-detail` 一致（地点头图/信息/分享、加载骨架、已下线 410 无重试、缺失态、错误重试态、商家/活动/优惠券/印章关联入口） | 核对 0 处 G11 lint，按钮与状态组件已迁移 DS v2 | POI 答题与外部地图选择仍待与模拟器联调迁移至 `CYOptionMenu` / `.cyOptionDialog` | — |
| `subpackageRoam/session/index` | `App/RoamSubpageParityViews.swift` (+ `RoamHistoryViews.swift` `RoamHistoryDetailView`) | 结构与小程序 `scene-roam-session` 一致（`本次漫游` + `M月D日 周X · HH:mm` 副标题、路线回放/进度、总距离/时长/探店/探索度、解锁奖励、点亮地点、分享足迹卡弹层、分享快照失效/加载/错误态） | 核对 0 处 G11 lint，DS v2 合规 | 真机/模拟器截图待跑 | — |
| `subpackageRoam/nearby/index` | `App/NearbyTeamViews.swift` (+ `RoamNearbyParityExtras.swift`) | 结构与小程序 `subpackageRoam/nearby` 一致（全屏探索地图 + 可拖半屏面板、范围/地图样式 `CYSheet`、队伍卡/队长审批/失败半屏、顶部视图切换与下拉刷新） | 核对 0 处 G11 lint，DS v2 合规 | 地图标记点击弹出卡片动画待真机核对 | — |
| `subpackageRoam/citystamp/index` | `App/RoamSubpageParityViews.swift` (+ `RoamStampViews.swift`) | 结构与小程序三步流（拍照 → 写签投递 → 换票刮开）及收到印章隐藏确认 `CYSheet` 一致 | 核对 0 处 G11 lint，隐藏确认已迁入 `CYSheet` | 真机/模拟器截图待跑 | — |
| `subpackageRoam/my-teams/index` | `App/NearbyTeamViews.swift` | 小程序已整合至 `subpackageRoam/nearby` 的「我的队伍」浮层；App 通过 `NearbyTeamsView(initialTab: 1)` 承载「我的 / 附近招募」双段、右上「加入码」与「地图」入口、游客默认落「附近招募」与未决命令恢复 | 核对 0 处 G11 lint，DS v2 合规 | 真机/模拟器截图待跑 | — |
| `subpackageRoam/official-routes/index` | `App/RoamBrowserView.swift` (+ `App/NativeR2/MapHome/RoamMapHomeRoutes.swift`) | 小程序当前分支已收编至漫游入口；App 官方推荐线路列表结构完整，前序提交 `205fcffa8` 已修正列表错误标题与小程序一致 | 已修复错误标题（`205fcffa8`），0 处 G11 lint | 真机/模拟器截图待跑 | — |
| `subpackageRoam/official-route/index` | `App/RoamSubpageParityViews.swift` (+ `RoamOfficialTasksView.swift`, `RoamOfficialArrivalSection.swift`) | 官方推荐漫游线路详情与任务清单、到点打卡结构一致 | 核对 0 处 G11 lint，关闭按钮与任务按钮已迁入 DS v2 | 真机/模拟器截图待跑 | — |
| `subpackageTools/monthly-recap/index` | `App/RoamPassportToolsViews.swift` | 漫游月度回顾（月份切换、统计图表、行程回看、空态/错误态/未登录态）结构完整 | 核对 0 处 G11 lint，DS v2 合规 | 真机/模拟器截图待跑 | — |
| `subpackageTools/exploration-goals/index` | `App/RoamPassportPrivateToolsViews.swift` | 个人探索目标管理（创建/进度/取消确认 `CYSheet`/私有权限门禁）与时光胶囊结构完整 | 核对 0 处 G11 lint，取消目标与胶囊确认已全部迁入 `CYSheet` | 真机/模拟器截图待跑 | — |
| `subpackageTools/anniversary/index` | `App/RoamPassportToolsViews.swift` | 那年今日探索纪念（按年回忆列表、关联路线跳转、空态/错误态）结构完整 | 核对 0 处 G11 lint，DS v2 合规 | 真机/模拟器截图待跑 | — |
| `subpackageTools/exploration-export/index` | `App/RoamExplorationExportView.swift` | 分块导出探索记录（JSONL 时间范围预设、准备/分块读取进度、系统分享与 Files 导出、临时文件清理）；前序提交 `205fcffa8` 已修复取消分享提示与小程序一致 | 已修复取消分享提示（`205fcffa8`），0 处 G11 lint | 真机/模拟器截图待跑 | — |

## Missing (needs owner approval)

无（`modes` 分道 18 行均已映射到既有 App 页面，无 UNMAPPED 缺页，未新建任何页面）。

## 附注：City Monopoly 关联截图覆盖

`App/CityKit/` 与 `App/CityGamePanel.swift` 已在同分支完成 DS v2 迁移并登记 `29-monopoly-board`、`30-monopoly-property`、`31-monopoly-panel`（详见 `docs/parity-g11/modes.md`）。

STATUS: DONE (AUDITED & LINTED, NOT COMPILED — no Xcode build run in this pass)
