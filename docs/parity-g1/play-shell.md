# G1 play-shell — 游玩主页面对齐（小程序 pages/play/index）

- **小程序基准：** XXsocietyee/chengyin `master`（chengyinhub-xcx/），导入快照 fa8a9d00。
- **App 基准：** `origin/ui/combined-r7` → 分支 `parity/g1-play-shell`。
- **方法：** 逐个读 MP 的 wxml / js / json，在 App/、Core/ 和 `Resources/Localizable.xcstrings` 中按中文原文、API 路径和类型名查找对应实现。新增文案由 `tools/add_g1_play_shell_localizations.py` 写入（中英双语，可重复运行）。
- **状态说明：** DONE = 已对齐；PARTIAL = 部分对齐，剩余差距见「差距」列；MISSING-PAGE = 小程序有、App 整块没有；BLOCKED-backend = 需要后端。

## 本轮已修复

| # | MP 依据 | 修改 |
|---|---|---|
| 1 | `index.wxml` 游玩工具；`tests/unit/f-compliance-launch.test.js` D-38（业主：「不要紧急求助」） | 三处工具菜单（城市定向、自由探索、NR2 地图）不再显示「紧急求助」。代码仍保留，入口传 `showsEmergency: false` |
| 2 | `index.wxml` 本局读数（`mode!=2`）；`index.js` `_applyRoute` 中的 `doneCount` / `remainingGameCount` | 改为一行静态文字「章节 N · 已完成 N · 还有游戏 N」。已完成按站点计数，原来误用了章节数；还有游戏 = 带玩法模板（`hasTemplate`：启用的高级段，或 validationMethod 为 1/2/3/4/6）且未完成的站。仅城市定向显示 |
| 3 | `index.wxml` 游玩工具最后三行 | 文案改为小程序原文：背景音乐 / 旁白 / 动态效果。动态效果开关打开表示正常，副标题为「已减少」或「正常播放」。去掉小程序没有的分组标题「游玩设置」；工具菜单入口行改称「游玩工具」 |
| 4 | `index.wxml:1140` sheet-note | 首站提示改为原文「首站尚未到达：仅开局需在起点 300 米内核验定位，或扫码到达。」，半径取 `PlayArrivalPolicy.startRadiusMeters` |
| 5 | `utils/arrival-radius.js` `visitRadius` | 到访提示与「到这里 N 米内即可解锁本章」统一用夹取后的 300–500 米。原来显示固定 300 米，或作者配置的原始值 |
| 6 | `index.wxml:1065-1066` 完成 banner | mode 2 显示「本轮探索已完成 / 看看这一天的收获」 |

到达判定的数值（开局 300 米加精度放宽 ≤200 米，到访 300–500 米加精度放宽 ≤100 米，精度缺失按 80 米，精度差于 200 米判定位不准，50 米时点亮「我已到达」）在 `Core/PlayArrivalPolicy.swift` 中与 `arrival-radius.js` 一致，本轮没有改动。

## 清单

| MP 文件 | App 文件 | 差距 | 状态 |
|---|---|---|---|
| index.wxml 游玩工具层（:306-475） | `App/PlayInPlayTools.swift`（PlayToolsMenu）、`App/MPGap/PlayRoam/PlayToolsAndLeadSheetView.swift` | 已修 #1–#3。剩余差距：① PlayExperienceView 传入 `showsContentRows:false`，且没有接 `onOpenRewards`，所以「人物表 / 各站奖励」进不去。② 小程序只有一层菜单，App 拆成工具栏 Menu 加 sheet 两层。③ 背景音乐、旁白两行未按 `musicAvailable` / `narrationAvailable` 隐藏。④ 「我的角色 / 我的游玩记录 / 背包与任务 / 本局线索 / 提示 / 开始·暂停这一局（长按结束）」几行未接入 | PARTIAL |
| index.wxml HUD / 顶栏（:66-165） | `App/PlayHUD.swift`、`PlayExperienceView.swift` | 缺：罗盘 ⇄ 小地图切换（「罗盘，轻点切到地图」）；整章旁白按钮的三态（加载中 / 播放失败点此重试）；属性行（正在读取属性 / 属性暂时没有读到，轻点重试）。案件册入口在列表里，不在顶栏 | PARTIAL |
| play-topbar.wxml 案件册 / 各站奖励 | `App/JourneyNarrativeView.swift` | 分组标题小程序是「事实 / 人物 / 代价 / 日志」，App 是「已发现线索 / 人物关系 / 已承担的代价 / 旅程日志」。小程序隐藏空分组，全部为空时只显示一句「还没有记下什么」；App 每组显示「暂无记录」。各站奖励缺入口，也缺空态「这个主题没有站点奖励」。这些 journey.record.* 键与旅程记录页共用，留给 team-journey 道统一处理，避免冲突 | PARTIAL |
| index.wxml 故事流 / 整章（:176-305） | `App/ChapterStoryView.swift`、`App/NativeR2/Story/*` | 缺：章末「延伸任务」入口；末章对话翻面；按步数推进的伏笔（「边走边想 · 走 N 步后想通」依赖微信运动，iOS 可对应 HealthKit） | PARTIAL |
| index.wxml 切换章节（:571-594） | `App/PlayInPlayTools.swift`（PlayChapterPickerSheet） | 缺「到访后解锁」/ 过期态，缺章节里程与「meta · 分类」副行 | PARTIAL |
| index.wxml 站点 / 节点半屏（:1076-1340，:1834-1882） | `PlayExperienceView.swift`、`App/PlayGameStageViews.swift` | 缺：地点卡三项数字（距离 / 分钟步行 / 营业时间）；「开始任务」卡；「保底完成 · 不计入榜单分」；「实在解不出，揭示答案」；「本站暂停 · 已启用替代行动 / 原因 · / 预计恢复 ·」；偏好标签保存提示（「保存为我的主题标签？」） | PARTIAL |
| index.wxml 到达 + utils/play-location-once.js | `App/FreeExplorationViews.swift`（PlayArrivalControl）、`Core/PlayArrivalService.swift`、`Core/PlayArrivalPolicy.swift` | 已修 #4、#5。剩余：定位不可用时小程序主按钮变成「扫码到达」，App 只显示文字；「打开定位」引导（去设置 / 扫站点码）缺失；App 在端上预先拒绝自由探索到访，小程序交给服务端判定 | PARTIAL |
| index.wxml 弹层 / 覆盖层（:1022-1072，:1607-1773） | `PlayExperienceView.swift` | 夜间提示、飞分、券提示已有。缺「同时到账一张券 · 松手收下」，缺身份卡（今晚的身份 / 接下身份，出发） | PARTIAL |
| index.wxml 领队集合 / 等待放行（:554-562，:1029-1046） | `PlayExperienceView.swift`、`App/MPGap/PlayRoam/PlayLeadBar.swift` | 集合页已有。缺成员侧「等待放行」页及其「返回地图」 | PARTIAL |
| index.wxml 完成 / 结算（:478-524，:1385-1600） | `PlayExperienceView.swift`（CYMedalScreen）、`App/PlayFinishRouteCardView.swift` | 已修 #6。缺：路线缩略图（「路线预览暂未生成 · 重试」）、本局结局、里程碑「下一档 N 个主题」、「本章小结暂时没有读到。」、节点结果、我的旅途照片、回看旅程手记、查看成绩 | PARTIAL |
| play-stage.wxml + utils/play-stage-pops.js | `App/PlayKitScreen.swift` | 缺玩法开始弹窗（嵌入故事流 / 全屏、封面、「· 已到」），缺分支弹窗的「先不选，回到故事」，缺延伸任务翻牌组 | MISSING-PAGE |
| play-overlays.wxml + utils/play-hud-overlays.js | `PlayerJourneyViews.swift`、`OrientScoreView.swift`、`App/MPGap/PlayRoam/PlayCompanionBoardView.swift` | 调用的 API 相同。缺文案：角色信息暂时没有读到、最终名次、得分明细、申诉成绩、正在读取成绩、成绩暂时没有读到 | PARTIAL |
| play-help.wxml | `App/PlayHelpLadderPanel.swift` | 只缺关闭按钮的 VoiceOver 文案「关闭证据卡」 | DONE |
| index.json | — | 只是组件注册表 | n/a |
| components/advanced-game | `App/PlayAdvancedView.swift` | 缺随机卡（随机卡 已翻开 N/M、翻开一张）、「正在准备玩法…」，以及恢复文案「正在查询原请求结果，请勿重新提交」 | PARTIAL |
| components/ai-score-card | `App/PlayAIScoreSection.swift` | — | DONE |
| components/chapter-flip | `App/DesignSystem/CYChapterFlip.swift` | 终章缺「保存通关卡」 | PARTIAL |
| components/cy-frames、cy-illus | — | 帧动画与插画集未移植（装饰性） | MISSING-PAGE |
| components/finish-medals、medal-screen | `CYMedalStack.swift` | — | DONE |
| components/fragment | 站点任务内联文字 | 缺全屏翻卡「故事碎片 · N / 轻触收下」 | PARTIAL |
| components/look-transition + utils/look-fx.js、play-look.js | `App/PlayThemePresentation.swift`（只有标题卡） | 缺主题转场（光圈 / 快门 / 故障等）、粒子与天气层、逐字排版节奏 | MISSING-PAGE |
| components/play-verdict | `App/DesignSystem/CYPlayVerdict.swift` | — | DONE |
| components/roadmap | — | 没有任何 MP 页面注册它（死组件） | n/a |
| components/role-card | `JourneyRoleViewSection.swift` | 只缺兜底标题「角色信息」 | DONE |
| components/scene-qr-ticket | `App/PlayEntryCodeSection.swift` | 缺席位选择（选择本次出示的席位 / 确认席位并生成码 / 此席已核销，请勿重复提供权益） | PARTIAL |
| components/scene-roam-discover | `RoamFirstDiscoverySheet.swift`、`NearbyMerchantView.swift` | 缺场景内商家搜索（`/api/merchant/list`：搜店名 / 没有找到匹配的商家 / 正在更新商家列表…） | PARTIAL |
| components/story-sheet | NR2 故事阅读器 | 缺缩放压暗的半屏，及其「关闭剧情」 | PARTIAL |
| utils/playkit-view.js | `PlayKitScreen.swift`、`PlayAdvancedView.swift` | 玩法优先级选择一致 | DONE |
| utils/play-route-state.js | `Core/PlayProgression.swift` | BRANCH_GRAPH 与 DISCOVERED_LOCKED 状态一致 | DONE |
| utils/play-location-once.js | `Core/PlayArrivalService.swift` | App 每次都重新取一次位置，所以不需要 45 秒旧位置规则。缺只问一次的定位引导及「扫站点码」兜底 | PARTIAL |

## 未验证

本环境没有 Swift 工具链。改动只经过 `python3 tools/check_scaffold.py`，没有编译，也没有在模拟器或真机上运行。

STATUS: PARTIAL - 游玩工具（紧急求助下线、本局读数、偏好文案）、首站与到访半径提示、mode 2 完成横幅已按小程序对齐；HUD、站点半屏、完成页、玩法弹窗、转场等较大差距见上表，留待后续
