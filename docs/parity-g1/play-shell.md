# G1 play-shell：游玩主页面与小程序对齐（pages/play/index）

- **小程序基准：** XXsocietyee/chengyin `master`，目录 chengyinhub-xcx/，导入快照 fa8a9d00。
- **App 基准：** 以 `origin/ui/combined-r7` 为起点，在分支 `parity/g1-play-shell` 上修改。
- **方法：** 逐个读小程序的 wxml / js / json。在 App/、Core/ 和 `Resources/Localizable.xcstrings` 中，按中文原文、API 路径和类型名查找 App 侧对应。新文案由 `tools/add_g1_play_shell_localizations.py` 写入，中英双语，可重复运行。
- **状态含义：**
  - DONE：已对齐。
  - PARTIAL：部分对齐，剩余差距和原因写在「差距 / 原因」列。
  - BLOCKED-backend：需要后端或其他道的共享模型。
  - MISSING-PAGE：小程序有，App 整块没有，并写明原因。
- **分道边界：**
  - 以下归 play-story 道（见 `docs/parity-g1/briefs/play-story.md`）：故事流阅读、整章旁白、角色/对白、伏笔、案件册背后的 play-topbar.js、主题外观解析、本局成绩独立页。本道只改它们在游玩页上的入口和外壳。
  - `App/JourneyNarrativeView.swift` 只被游玩页使用。本道按 play-topbar.wxml 改了它的案件册和各站奖励渲染，与 play-story 道合并时需对照。

## 本道修改一览（按提交顺序）

| # | 小程序依据 | App 修改 |
|---|---|---|
| 1 | 游玩工具；D-38（业主：「不要紧急求助」） | 三处工具菜单移除「紧急求助」 |
| 2 | 本局读数（`_applyRoute` 中的 doneCount / remainingGameCount） | 改为一行「章节 N · 已完成 N · 还有游戏 N」。已完成改按站计（原来按章计）；还有游戏按 hasTemplate 计 |
| 3 | 游玩工具末三行 | 文案改为「背景音乐 / 旁白 / 动态效果（已减少 / 正常播放）」；去掉「游玩设置」标题；本局无音乐时隐藏背景音乐（hasMusic） |
| 4 | sheet-note | 首站提示用原文「首站尚未到达：仅开局需在起点 300 米内核验定位，或扫码到达。」 |
| 5 | arrival-radius.js visitRadius | 到访半径显示按 300–500 米夹取 |
| 6 | 完成 banner | mode 2 显示「本轮探索已完成 / 看看这一天的收获」 |
| 7 | play-topbar.wxml | 案件册：发现 N/总数；事实 / 人物 / 代价 / 日志四组，空组隐藏；人物状态为信任 / 中立 / 戒备；日志带生命·运气增减和 HH:mm；全部为空时显示「还没有记下什么」。各站奖励：站名 + 奖励 + 已领 / 待领取 / 完成后可领；空态「这个主题没有站点奖励」 |
| 8 | 游玩工具 | 补「人物表 / 各站奖励 / 我的角色 / 我的游玩记录 / 本局线索 / 背包与任务」，顺序同小程序 |
| 9 | index.wxml 扫码到达；play-location-once GUIDE | 定位不可用时，主按钮变为「扫码到达」，并提供「去设置」。到达站可以凭站点码 checkin（onScanArrive），结果以服务端为准 |
| 10 | lead-chapter-hold.js；`.chhold` | 新增 `PlayLeadChapterHold` 和 `PlayChapterHoldView`，显示等待放行、三点等待动画、返回地图 |
| 11 | gmod 站点行 | 节点 N；完成前置节点后解锁本角色线索；保底完成 · 不计入榜单分；查看第 N 级提示；揭示答案 · 记为保底完成，不计入榜单分；本站暂停四行；如需退款请联系平台客服 |
| 12 | play-overlays.wxml 本局成绩；play-hud-overlays.js scoreScreen | 新增 Core `PlayScoreScreen`（带单测）和 `PlayScoreScreenView`：最终名次 / 暂列、得分 / 用时 / 完成节点、得分明细、排行、申诉；读取中和失败态 |
| 13 | finsheet | 补「我的旅途照片」「回看旅程手记」，以及「保存通关卡」（对应 chapter-flip 终章） |
| 14 | `.chpick`、play-stage-pops `_chapterPickStates` | 去掉「全部章节」行；新增 visit 态「到访后解锁」；未解锁章只置灰 |
| 15 | hud2-line | HUD 第二行显示主题首字和前 3 项属性，点按进入「我的角色」 |
| 16 | advanced-game | 随机卡（已翻开 N / M、翻开一张 / 翻开中…）；首次进入显示「正在准备玩法…」 |
| 17 | components/fragment | 新增 `PlayFragmentCard`：故事碎片 · 第 N 个到访 / 我的第 N 步 · 店名，轻触收下；减弱动态时不翻转 |
| 18 | `.sheet-dist`；sheetFacts | 新增 `PlayPlaceFacts`：距离 / 分钟步行（每分钟 80 米，60 分钟封顶）/ 开放 |
| 19 | `.rolecard`；勋章 woo__coupon | 身份卡改为：今晚的身份、角色图标、说明（缺失时用兜底句）、技能、确认身份。勋章带券时显示「同时到账一张券 · 到店出示核销」 |
| 20 | play-stage.wxml；openKitStart | 新增 `PlayKitStartView`：第N站 · 章名、封面、玩法名、引子、地点 · 已到，以及「开始」按钮 |
| 21 | components/story-sheet | 旅程手记全文页：标题上方显示步序，有图才显示封面，正文分段 |
| 22 | look-transition；play-look `_withLookTransition` | 新增 `PlayLookTransition`：切换章节时按风格做转场（光圈 / 翻页 / 风刮 / 电流 / 淡出），时长 34/140/170 ms；开启减弱动态时不做 |
| 23 | `.pref-consent` / `.pref-inherit` | 保存为我的主题标签？；传给：…；保存后仍可在完局页随时撤回。；确认保存；结果不准？改一下标签档位；以及三句沿用文案 |

到达判定的数值与 `arrival-radius.js` 一致，见 `Core/PlayArrivalPolicy.swift`：开局 300 米加至多 200 米放宽；到访 300–500 米加至多 100 米放宽；缺精度时按 80 米；精度超过 200 米判为定位不准；50 米内点亮「我已到达」。

## 清单与状态

| MP 文件 / 区块 | App 文件 | 差距 / 原因 | 状态 |
|---|---|---|---|
| index.wxml 游玩工具层（:306-475） | `App/PlayInPlayTools.swift`、`App/MPGap/PlayRoam/PlayToolsAndLeadSheetView.swift` | #1 #2 #3 #8 已对齐。剩余三点。①「旁白」开关不按 narrationAvailable 隐藏：PlayNode 未解码 `audio` 字段，无法与小程序同口径判断，所以保持常显。②「开始 / 暂停这一局（长按结束）」和「提示」不在菜单里，游玩页的运行条和 HUD 提示钮已经提供。③ App 是工具栏 Menu 加 sheet 两层，小程序是单层抽屉（iOS 习惯写法） | PARTIAL |
| index.wxml HUD / 顶栏（:66-165） | `App/PlayHUD.swift` | #15 已对齐。罗盘 ⇄ 小地图的原地切换未做：HUD 已有朝向箭头和距离，完整路线图在工具栏一步可达。整章旁白按钮的三态归 play-story 道（故事阅读） | PARTIAL |
| play-topbar.wxml 案件册 / 各站奖励 / 延伸任务 | `App/JourneyNarrativeView.swift` | #7 已对齐。延伸任务翻页卡的数据来自故事流 storyTasks，归 play-story 道 | DONE（本道部分） |
| index.wxml 故事流 / 整章（:176-305） | `ChapterStoryView`、`App/NativeR2/Story/*` | 故事阅读、对白、伏笔、旁白归 play-story 道。本道已接入故事流里的玩法开始页（#20）和主题转场（#22） | DONE（本道部分） |
| index.wxml 切换章节（:571-594） | `App/PlayInPlayTools.swift` | #14 已对齐。章节「里程 · 分类」副行和封面图未接：`PlayChapter` 没有 meta / mileage / category 字段，`/api/play/nodes` 的章节卡字段需要后端补齐或另读 | PARTIAL |
| index.wxml 站点半屏（:1076-1340，:1834-1882） | `PlayExperienceView.swift`、`PlayPlayerAndCircleViews.swift`、`PlayRecoveryViews.swift`、`PlayPreferenceViews.swift` | #11 #18 #23 已对齐。地点卡距离只用新鲜定位计算；小程序在没有定位时用「上一站」推算距离，App 不推算，只是不显示 | DONE |
| index.wxml 到达 + utils/play-location-once.js | `App/FreeExplorationViews.swift`、`Core/PlayArrivalService.swift`、`Core/PlayExperienceCoordinator.swift` | #4 #5 #9 已对齐。App 每次重新取位，不需要 45 秒旧位规则。自由探索到访仍在端上预检（Core 既有安全门），小程序交给服务端判定 | DONE |
| index.wxml 弹层（奖励掉落 / 券 / 勋章 / 身份卡，:1022-1072，:1607-1773） | `PlayExperienceView.swift`、`PlayPlayerAndCircleViews.swift` | #19 已对齐。勋章全屏的「Woo! / 松手收下」滑动确认没有照搬；App 的奖励是列表内卡片，iOS 不用滑动确认 | DONE |
| index.wxml 领队集合 / 等待放行（:554-562，:1029-1046） | `App/MPGap/PlayShell/PlayChapterHoldView.swift`、`PlayExperienceView.swift` | #10 已对齐。小程序的「队长放行了「X」」提示没有做 | DONE |
| index.wxml 完成 / 结算（:478-524，:1385-1600） | `App/NativeR2/CityOrientation/CityOrientationFinishSummaryView.swift`、`PlayExperienceView.swift` | #6 #13 已对齐。以下块未做，原因分别是：①「本局结局 / 他们怎么看你 / 这一章 / 你走过的路」归 play-story 道（结局与角色）。②「城市探索 探索值 / 下一档里程碑」：本页没有 milestone 读数。③「节点结果 / 未来 7 天 / 30 天（新生活操作系统）」：App 没有 newLifeOS 读取。④「附近下一程」：本道不改购票推荐链路 | PARTIAL |
| play-stage.wxml + utils/play-stage-pops.js | `App/MPGap/PlayShell/PlayKitStartView.swift`、`PlayPlaceFacts.swift` | #18 #20 已对齐。「嵌入故事流 / 全屏」分段：App 只有整屏一种方式，小程序在只有一种方式时也不出分段。岔路弹窗「先不选，回到故事」归 playkit 分支玩法（playkit-a 道） | DONE |
| play-overlays.wxml + utils/play-hud-overlays.js | `App/MPGap/PlayShell/PlayScoreScreenView.swift`、`Core/PlayScoreScreen.swift` | #12 已对齐。「我的角色」打开会员角色卡页（play-story 道的 character 页），没有另做一个全屏层 | DONE |
| play-help.wxml | `App/PlayHelpLadderPanel.swift` | 提示阶梯归 play-story 道 | DONE |
| index.json | — | 只是组件注册表 | n/a |
| components/advanced-game | `App/PlayAdvancedView.swift` | #16 已对齐。剩余三点。①「重新开始本次玩法（RETRY）」：动作目录 `PlayKitActionCatalog` 没有 RETRY，新增写动作需要后端验收。②「剩余 N 秒」：服务端没有下发 serverNow，Core 有意不用本机时钟补。③ 随机卡音频播放未接 | PARTIAL |
| components/ai-score-card | `App/PlayAIScoreSection.swift` | — | DONE |
| components/chapter-flip | `App/DesignSystem/CYChapterFlip.swift`、完成页 | 「保存通关卡」已对齐（#13） | DONE |
| components/cy-frames、cy-illus | — | 逐帧动画和插画是小程序的位图素材。README 规定第三方美术不复制进公开仓库，App 用 SF Symbols 和系统动效代替 | MISSING-PAGE |
| components/finish-medals、medal-screen | `CYMedalStack.swift` | — | DONE |
| components/fragment | `App/MPGap/PlayShell/PlayFragmentCard.swift` | #17 已对齐 | DONE |
| components/look-transition + utils/look-fx.js、play-look.js | `App/MPGap/PlayShell/PlayLookTransition.swift` | #22 已对齐。剩余两点。① 作者自选的 transition 未读：look_json 解析在 `PlayThemePresentation`，归 play-story 道。② 百叶 / 像素 / 故障等多段转场按风格默认值落到五种基本形。粒子 / 天气层沿用既有 `PlaySceneWeather` | PARTIAL |
| components/play-verdict | `App/DesignSystem/CYPlayVerdict.swift` | — | DONE |
| components/roadmap | — | 没有任何页面注册它，是死组件 | n/a |
| components/role-card | `JourneyRoleViewSection.swift` | — | DONE |
| components/scene-qr-ticket | `App/PlayEntryCodeSection.swift` → `VerificationCodeView` | 多席位选择（选择本次出示的席位 / 确认席位并生成码 / 此席已核销）需要给 `api/verify/dyncode/issue` 加 `seatNo`。签发走共享的票码模型（订单 / 票夹道），本道不改共享写路径 | BLOCKED-backend |
| components/scene-roam-discover | `App/MerchantDiscoverView.swift` | 这个组件挂在 subpackageMember 的 scene-deep-link 里，不在游玩页。App 对应商家发现页（发现道），关键词搜索「搜店名 / 城市角色」未做 | PARTIAL |
| components/story-sheet | `PlayJournalStoryView`（`PlayToolsAndLeadSheetView.swift`） | #21 已对齐。App 用推入页代替缩放压暗的半屏 | DONE |
| utils/playkit-view.js | `PlayKitScreen.swift`、`PlayAdvancedView.swift` | 玩法优先级选择一致 | DONE |
| utils/play-route-state.js | `Core/PlayProgression.swift` | BRANCH_GRAPH 和 DISCOVERED_LOCKED 状态一致 | DONE |
| utils/play-location-once.js | `Core/PlayArrivalService.swift`、`PlayArrivalControl` | #9 已对齐 | DONE |

## 新版小程序差异行（G4 game delta，chengyin `origin/feature/wave2-integrated-1130`）

依据：`origin/parity/g3-mp-delta:docs/parity-g3/mp-delta.md` 中「FOR G4」一节。playkit 侧归 G5-kits 道，settle / seats 归 G5-journey 道，本道没有改动它们。

| 小程序变更 | App 修改 | 状态 |
|---|---|---|
| f945f086 / 2ff0b2e4：提交后提示「任务已提交」，待审核行去掉「核验编号」 | `PlayPlayerSubmissionStatusView` 删除待审核行的核验编号；本局线索提交生效后提示「任务已提交」（仅存证照片为「证据已记录」） | DONE |
| 898094d2 / cc2e9485：实景参考图兜底（gp2__ctl-ref） | Core `PlayNode.remoteFallbackImage`；答题站卡片底部显示「现场被围挡/找不到？查看实景参考图继续」，依次取 remoteFallbackImage / 题图 / 站点图，点开全屏查看 | DONE |
| cc2e9485 / 898094d2 / 457b7b1b：拇指操作坞 + 半高线索册 | `PlayThumbDock`（地图 / 线索册 / 提示）显示在章节故事阅读底部；提示无当前站时提示「当前关卡暂无提示」。`PlayClueDrawer`（线索册）：已收集线索、证据卡、背包入口、空态，打开时刷新背包。站点任务页右上角加「线索册」入口 | DONE |
| cc2e9485 / 898094d2：三十秒留白仪式 | Core `PlayChapter.faceDownRitual`；`PlayFaceDownRitualView`：手机扣放（加速度 z>0.72）计时、静默凝视 30 秒、完成、继续、先收起。每章首次打开故事时出现一次。分支玩法里的仪式（kit.faceDownRitual）归 playkit 道 | DONE |
| 898094d2：corridorBeats 步行同步字幕 | Core `PlayCorridorBeat` 和 `PlayWalkingSync`（带单测）；游玩页顶部显示字幕胶囊，7 秒后自动收起，轻点也可关闭。未做两项：① 字幕配音播放和背景音乐压低（×0.25），因为 App 的背景音乐和旁白播放器归 play-story 道；② `chapters[0].corridorBeats` 和节点 advancedConfig 里的 beats，只读了 `data.corridorBeats` | PARTIAL |

## 验证

- 每一步都跑了 `python3 tools/check_scaffold.py`，全部通过。新增文件用 `python3 tools/generate_project.py` 登记。
- 新增 Core 单测：`Tests/CoreTests/PlayScoreScreenTests.swift`、`Tests/CoreTests/PlayWalkingSyncTests.swift`。
- 本环境没有 Swift 工具链。代码没有编译，没有运行单测，也没有在模拟器或真机上验证。

STATUS: PARTIAL - 28 项小程序对齐已推送（含新版的 5 项差异：核验编号、实景参考图、操作坞与线索册、留白仪式、走廊字幕）；未完成的行都写明了原因：属于其他道、需后端或共享写路径、素材不入公开仓库、走廊字幕配音归旁白播放器
