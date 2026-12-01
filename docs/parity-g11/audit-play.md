# G11-play 逐页与局内面板审计（2026-12-01）

- **分道：** `play`（分支 `parity/g11-play`，已合并 `g11-ds` v2 原生优先设计系统）
- **参考源：** `/Users/arlan/Downloads/chengyin/chengyinhub-xcx/`（只读）
- **规范：** 《城瘾 App 设计与动效规范 v1（2026-12-01）》、`docs/design-system.md`（DS v2）
- **作用域：** `page-audit.csv` 中 `lane == "play"` 的 3 行页面 + `pages/play/index` 全部局内面板（地图与 HUD、站点半屏、故事阅读器与章节转场、拇指操作坞与线索抽屉、游玩工具与领队操作、提示阶梯与团队提示池、角色与对话、背包与协作方案、紧急求助与切换章节、各类弹层）。
- **设计原则核验：**
  - 路线外观（STARDUST 玻璃、PAPER 做旧纸/卷角、SURVIVAL 极简拉丝金属、CYBER 切角霓虹）仅在主题游玩作用域（`.cyThemePlay(look)`）生效，卡片与弹层无描边；结算/排行/收藏等主题外页面保持纯黑白灰深色。
  - 统一 52 pt 按钮尺寸，悬浮主按钮无垫底栏，蓝色文字链接无下划线。
  - 原生优先：`.sheet` + `.presentationDetents`（无 ✕）、`.fullScreenCover`、`.cyGlass(in:)`、CYMotion 动效 token + `.sensoryFeedback` 触感反馈、减少动态效果降级。

---

## 1. CSV 页面审计（`lane == "play"`，共 3 行）

| mini_path | app_screen | structure diffs found | fixed | remaining | shot_id |
|---|---|---|---|---|---|
| `pages/play/index` | `App/PlayExperienceView.swift` (+ 局内面板见第 2 节) | 主容器含模式分流（城市定向/自由探索）、加载骨架/空态/错态、主题游玩外观作用域、到站边缘光、路线恢复/时间横幅、各类局内弹层与确认页；结构与顺序同小程序一致。 | 已完成 DS v2 原生玻璃、52 pt 统一按钮、主题游玩作用域、到站边缘光、无描边主题弹层、确认页改用 `CYSheet`；本轮清零局内手写动画与剩余非规范控件（详见第 2 节）。 | 站点任务页 `PlayNodeDetailView`（小游戏宿主）归属 `g11-kits`；5 处系统弹窗（站内扫码复核 `playx.review`、开局方式与桌面确认、领队确认、全队广播输入、外链地图选择）保留原生系统弹框。 | `shots-play-map` |
| `pages/play/merchant/index` | `App/PlayStoreDayMerchantView.swift` | 区块顺序与小程序完全一致（头图 → 状态标签/店名/营业与现场信息 → [仅权益店]本店权益与核销码 → 现场记录三步 → 现场参考三数 → 反馈条 → 门店授权 → 本店权益 → 商家地址导航 → 安全评价 → 底部操作条 + 本站任务/到店任务半屏 + 各类确认弹框）。发现 4 处 DS v2 / 动效偏差：①「撤回授权」带下划线且非蓝色文字链接；② 底部操作栏带 `.background(.bar)` 实底栏；③ 现场参考数字缺 `.contentTransition(.numericText())`；④ 选项切换、提交结果、撤回确认缺触感反馈。 | ① 撤回授权改为 `.buttonStyle(.cy(.link, fullWidth: false))`（蓝色无下划线）；② 移除底部栏 `.background(.bar)` 使主按钮悬浮；③ 现场参考数字补 `.contentTransition(.numericText())`；④ 补齐 `.selection` / `.success` / `.error` / `.warning` 触感反馈；⑤ 新增 `shots-play-merchant` 截图夹具。 | `PlayStoreDayMerchantView` 仍处于 `gated`（写操作受门控，读路径与布局完整）。 | `shots-play-merchant` |
| `pages/playkit/index/index` | *(UNMAPPED)* | 核查 `chengyinhub-xcx/app.json` 与 `pages/` 目录：小程序中**不存在**独立页面 `pages/playkit/index/index`，playkit 为嵌入 `pages/play/index` 的组件（`pages/play/components/playkit/index`），在 App 中对应 `App/PlayKitScreen.swift`（由 `g11-kits` 分道负责）。 | 未新建页面（遵守「未经业主批准不新建页面」规则），已登记至第 3 节待业主确认。 | 见第 3 节 missing (needs owner approval)。 | — |

---

## 2. 局内面板逐项审计（`pages/play/index` 全部局内面板与弹层）

| mini_path | app_screen | structure diffs found | fixed | remaining | shot_id |
|---|---|---|---|---|---|
| `pages/play/index.wxml`（地图 + 顶部导航条 + 路线与队友标记 + 底部常驻面板） | `App/NativeR2/CityOrientation/CityOrientationRunView.swift` | 全屏深色/外观地图 + 站点标记/路线折线/队友轨迹 + 顶部到达/距离横幅 + 右上玻璃圆钮（开启定位/队伍频道/路线图/结束）+ 底部三档可拉半屏（运行指标行、已暂停顶栏、下一站区、站点进度清单、同行队伍）；结构与小程序一致。 | 地图控件统一为 `.cyGlassIcon`（44 pt 原生玻璃圆钮），半屏底部面板在主题游玩内启用 `.cyLookSheetSurface(material: true)`，数字滚动与 50 m 到站触感/灵动岛已接入。 | `CYStepChecklist` 内部「开始」按钮位于共享组件 `App/NativeR2/Components/CYStepChecklist.swift`（属共享层，未越界修改）。 | `shots-play-map` |
| `pages/play/index.wxml`（下一站 HUD 卡 + 提示/队伍/背包操作栏 + 阅读器顶栏 HUD + 罗盘 + 走廊台词） | `App/PlayHUD.swift` | 下一站卡（地点名、15° 步进方向箭头、实时距离、用时/线索）+ 提示次按钮 + 队伍/背包玻璃圆钮；阅读器顶栏含罗盘、HP、归零挑战、背包、进度条；走廊台词浮层。结构与小程序一致。 | 统一使用 `CYDSSurface(look:)` 与 `.cyCard()`、52 pt 按钮、`.cyGlass(in:)`、无描边 `.cyPopSurface()`；箭头转向使用 `CYMotion.standard` 且支持减少动态效果。 | 无。 | `shots-play-hud` |
| `pages/play/index.wxml`（C. 节点详情卡 / 站点半屏） | `App/NativeR2/CityOrientation/CityOrientationPunchSheet.swift` | 封面图（含第 N 站角标、营业态、已通关勾、多图预览）→ 地址与营业时间 → 简介 → 距离/步行/开放三列事实 → 到达锁与定位状态（含换个方式开局）→ 站点任务与 AI 参考分 → 底部固定主次按钮（导航 / 我已到达 / 扫码到达 / 前往下一站 / 查看城市足迹卡）。结构与小程序一致。 | 统一为 52 pt DS 按钮、`.cyLookSheetSurface()`、`.cyGlass(in: Capsule())`、到达成功边缘光 + `.success`/`.error` 触感 + 飞分浮层。 | 站内扫码提交复核 `playx.review` 及换个方式开局保留系统 `confirmationDialog`/`alert`（3 条 UI 测试等待 `playx.confirm`）。 | `shots-station` |
| `pages/play/index.wxml`（章节内容全屏故事流 + 开场开机动画 + 外观转场 + 音频迷你/完整播放器 + 章节视频） | `App/ChapterStoryView.swift`, `App/NativeR2/Story/NR2StoryReaderParts.swift`, `App/NativeR2/Story/NR2StoryAudioTransport.swift`, `App/ChapterVideoCover.swift` | 章节开场头（序章/第 N 章、大标题、导语、三项读数）→ 旁白/角色台词/内心声音/手写体/分割线/内嵌玩法块/相册流 → 章末总结与继续按钮；配底部迷你播放器（展开完整播放器半屏）、章节转场与开机动画、全屏章节视频。发现 5 处手写动画曲线（`runLookTransition`、`.timingCurve`、`playBootOnce`、`ChapterReadingReveal`）。 | 全部 5 处手写动画替换为 `CYMotion.hide` / `CYMotion.reduced` / `CYMotion.standard`；确认弹层改用 `PlayConfirmSheet`；故事流与播放器使用 `.cyThemePlay(look)`、`.cyGlass(in:)`、`.symbolEffect(.replace)` 与触感反馈。 | 无。 | `shots-story-stardust`, `shots-story-paper`, `shots-story-survival`, `shots-story-cyber` |
| `pages/play/index.wxml`（拇指操作坞 + 半高线索抽屉 + 三十秒留白仪式） | `App/PlayInPlayTools.swift` (`PlayWave2DockHost`, `PlayClueDrawer`, `PlayFaceDownRitualView`) | 故事流底部胶囊操作坞（地图 / 线索 / 提示）→ 半高线索抽屉（已收集线索 + 证据卡 + 背包入口）→ 全屏三十秒留白仪式（倒扣传感 + 30 s 降级计时）。发现 3 处偏差：① 线索抽屉顶栏仍带多余 `xmark` 关闭按钮；② 留白仪式圆环带手写 `.easeInOut(duration: 0.6)`；③ 打开线索抽屉缺触感反馈。 | ① 移除 `PlayClueDrawer` 顶栏 `xmark` 按钮（改为原生下滑/点外部关闭）；② 留白仪式圆环动画改为 `CYMotion.standard`；③ 操作坞打开线索抽屉补 `.selection` 触感。 | 无。 | `shots-dock-clue` |
| `pages/play/index.wxml`（游玩工具 + 领队操作 + 旅程手记 + 联系主办/商家 + 紧急求助 + 切换章节） | `App/MPGap/PlayRoam/PlayToolsAndLeadSheetView.swift`, `App/PlayInPlayTools.swift` (`PlayEmergencyHelpSheet`, `PlayChapterPickerSheet`, `PlayToolsMenu`) | 领队操作区 → 联系主办/商家 → 内容/证据卡/背包与任务 → 伏笔 → 本局读数 → 我的角色/本局成绩/同行者榜 → 队伍位置与广播 → 定位与到点提醒 → 我的权益/入场码/旅程手记 → 偏好开关（背景音乐/旁白/动态效果）；独立紧急求助与切换章节半屏。发现偏好区 3 个 `Toggle` 未显式设置深色可见 `.tint(CYDS.Tone.success)`。 | 为 3 个 `Toggle` 补 `.tint(CYDS.Tone.success)`；联系拨打确认已用 `PlayResolvedConfirmSheet`；工具/紧急求助/切换章节均接入 `.cyLookSheetSurface()` 与原生半屏。 | 领队操作确认与全队广播输入保留系统 `.alert`。 | `shots-play-map` |
| `pages/play/index.wxml`（提示阶梯 + 充能解锁 + 团队共享提示池 + 站点问题反馈） | `App/NativeR2/CityOrientation/CityOrientationHintSheet.swift`, `App/PlayHelpLadderPanel.swift`, `App/TeamPoolHintSection.swift` | 提示半屏含剩余免费次数标签 → 分层提示行（免费充能/积分确认/重看）→ 团队共享池（总分/剩余提示与跳过/共享倒计时）→ 分数明细折叠组 → 跳过按钮 → 这一站有问题；结构与小程序一致。 | 统一 52 pt DS 按钮、`.cyLookSheetSurface()`、团队跳过改用 `PlayResolvedConfirmSheet`、充能球使用 `CYMotion.standard` + 轻/中触感。 | 个人单层提示确认与个人跳过确认在 `PlayHelpLadderPanel` 中使用 `CYModal`（居中决策弹层，符合 DS v2）。 | `shots-dock-clue` |
| `pages/play/index.wxml`（角色卡 + 演员表/角色档案 + 角色语音） | `App/PlayInPlayTools.swift` (`PlayRoleCardHost`, `PlayRoleCard`), `App/CastViews.swift` | 首入局角色卡（图标、角色名、简介、技能、确认身份/接受按钮）与故事内角色栏（头像、信任刻度、已知线索、语音播放）。结构与小程序一致。 | 角色卡统一为 `CYSheet`（无 ✕、底部固定 52 pt 按钮、跟随外观）；演员表卡片去描边、统一 DS 按钮。 | 无。 | `shots-story-stardust` |
| `pages/play/theme-backpack.wxml`（主题背包：负重/数值/归零挑战/待领奖励/携带物品/线索/玩法） | `App/PlayThemeBackpackView.swift` | 负重与数值（HP/幸运/行动）→ 归零挑战 → 三栏分段（物品/线索/玩法）→ 待领奖励 + 持有物品（使用/丢弃/详情半屏）+ 新事件轻提示。发现物品详情半屏仍用旧版带 ✕ 的 `PlayCloseSheetHost`（`CYSheetContainer`）。 | 物品详情半屏迁移为原生无 ✕ `CYSheet`；使用/丢弃等宽 52 pt 按钮已对齐。 | 无。 | `shots-play-map` |
| `pages/play/theme-plan-list.wxml`, `pages/play/theme-plan-sheet.wxml`（团队协作方案） | `App/PlaySharedPlanLifecycleView.swift` | 轮次/队长/阶段状态 → 待确认/回执 → 团队物资 → 方案列表（缺线索/条件状态）→ 所选方案意向/操作 → 投票与接受 → 确认半屏。发现 2 处偏差：① 确认半屏主按钮仍用 `.buttonStyle(.borderedProminent)`（设计 lint 命中 1 条）；② 接受开关用 `.tint(.green)` 而非 `CYDS.Tone.success`。 | ① 改为 `.buttonStyle(.cy(destructive ? .destructive : .primary))`（该文件 lint 1 → 0）；② 开关改为 `.tint(CYDS.Tone.success)`。 | 无。 | `shots-play-map` |

---

## 3. missing (needs owner approval)

| mini_path | 核查结论 | 建议处理 |
|---|---|---|
| `pages/playkit/index/index` | 在小程序源码 `chengyinhub-xcx/app.json` 与 `pages/` 目录下**不存在**独立页面；`playkit` 在小程序中是内嵌于 `pages/play/index` 的组件（`pages/play/components/playkit/index`），App 端已有对应的 `App/PlayKitScreen.swift`（归属 `g11-kits` 分道）。按规则未新建页面，待业主确认是否将该 CSV 行标为 `merged-into:pages/play/index` 或归入 `kits` 分道。 | 请业主确认关闭/重映射，无需新建独立页。 |

---

## 4. 本轮验证记录

- `python3 -B tools/check_design_lint.py`：PASS（`design lint` 0 violations；`G11 design lint` system button style 1922 → 1921，555 → 554 files，7 count(s) below baseline；`typography lint` 470 count(s) below baseline）。
- `python3 -B tools/current_ci.py refresh --base 24bc3b297046dda6a6d0d34c3226ac9a69203ebc && python3 -B tools/current_ci.py check`：PASS（`PASS_CURRENT_SOURCE_LEDGER`，13,773 sources，29,901 native methods，7,755 portable methods）。
- `python3 -B tools/check_scaffold.py`：PASS（`check_design_consistency.py`、`check_design_lint.py`、bilingual keys、privacy manifest、release config、5,598 Swift files、23,504 bilingual keys、project equivalence 全部通过）。
- 专项源码契约检查：`Tests/ContractChecks/test_w2_19_playMerchant.py` PASS。
- **未执行项：** 本机未执行 Swift 编译/模拟器构建/截图跑批（需 CI 或带 Xcode 的构建机验收）。

STATUS: DONE_PENDING_BUILD_AND_SHOTS
