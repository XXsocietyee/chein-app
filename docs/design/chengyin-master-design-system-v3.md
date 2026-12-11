# 城瘾 Questify · 全量统一设计体系总纲（Master Design System v3.0）

> **定位**：单一真源、Agent-Ready、零拼凑漂移。融合 **Revolut iOS 26 Dark** 的严谨几何骨架、**Apple Games iOS 26 Liquid Glass** 的材质与原生交互、以及 **小程序 `tokens.wxss`** 的语义色阶。
> 适用范围：城瘾 iOS 玩家端全量页面（强制暗黑 `.cyPlayerRoot()`）；商家端沿用同一组件几何与间距，切至浅色域 `.cyMerchantRoot()`。

---

## 1. 页面骨架与精确间距（Page Grid & Spacing）

所有页面严格遵循 **4 pt 网格**，禁止随意写死魔数（对照 Revolut 实拍与 `jaimintf` 几何约束）：

| 令牌 | 数值 | 用途 | 铁律 |
| :--- | :--- | :--- | :--- |
| `CYDS.Space.pageX` | **16 pt** | 全局页面左右页边距 | 所有内容区、分组卡、表单、底栏 CTA 左右必须对齐 16 pt 基准线 |
| `CYDS.Space.section` | **24 pt** | 两个功能区块 / 分组卡片之间的垂直间距 | 标题上方 24 pt，标题与下方卡片之间 12 pt（`x3`） |
| `CYDS.Space.x4` | **16 pt** | 卡片内部四周内边距（Card Padding） | 所有表单卡、信息卡、弹窗卡默认内边距统一 16 pt |
| `CYDS.Space.x3` | **12 pt** | 同组内卡片间距 / 表单字段间距 | 列表卡片之间 12 pt；横滑 Rail 卡片之间 12 pt |
| `CYDS.Space.x2` | **8 pt** | 标题与副标题间距 / 胶囊按钮组内间距 | 紧密相关元素用 8 pt，图标与文字间距 8 pt |
| `CYDS.Size.row` | **52–56 pt** | 标准列表行 / 表单行 / 设置行最小高度 | 绝不低于 44 pt 触控热区；单行文本垂直居中 |
| `CYDS.Size.button` | **52 pt** | 全站主操作 / 次操作大按钮统一高度 | 全站统一 52 pt 胶囊（`Radius.pill`），仅导航栏/卡片内小操作使用 32–36 pt |
| `CYDS.Size.tabBarClearance` | **72 pt** | 底部悬浮玻璃 Tab 栏预留安全底距 | 所有一级根页面滚动底部必须留足 72 pt + 安全区 |

### 顶部导航栏铁律
- **永不出现不透明纯色导航栏或 1px 硬底线**。
- 一级根页（首页、探索、漫游、频道、我的）：使用 `.cyHeroRootChrome()`，内容自然贴合状态栏下方，**无多余导航栏空白**。
- 二级推送页：使用 `.cyTransparentEdgeNav(progressiveBlur: true)`，内容上滑穿过状态栏时呈光学渐进虚化。

---

## 2. 排版与行高阶梯（Typography & Line Height）

全站统一使用 `.cyText(_:)` 语义角色，全部支持 Dynamic Type；数字统计、倒计时、金额、距离强制 `.monospacedDigit()`：

| 语义角色 (`CYDS.TypeRole`) | 字号 / 字重 | 行高 (Line Height) | 适用场景 |
| :--- | :--- | :--- | :--- |
| `.largeTitle` (`display`) | **34 pt · Bold** | 41 pt | 一级页面大标题（如「票夹」「我的」） |
| `.title` (`pageTitle`) | **22 pt · Bold** | 28 pt | 主题名、活动名、核心卡片主标题 |
| `.sheetTitle` | **20 pt · Semibold** | 25 pt | 弹窗 / Sheet 顶部居中或左对齐标题 |
| `.headline` (`cardTitle`) | **17 pt · Semibold** | 22 pt | 分组小节标题、列表主行标题、按钮文字 |
| `.body` | **16 pt · Regular** | 24 pt（1.5×） | 剧情正文、活动介绍、帖子正文 |
| `.callout` (`bodyCompact`) | **15 pt · Regular** | 20 pt | 列表右侧值、表单输入内容、次级说明 |
| `.label` | **13 pt · Medium** | 18 pt | 表单顶部字段标签、筛选 Chip、状态徽章文字 |
| `.footnote` (`meta`) | **12 pt · Regular** | 16 pt | 时间、地点距离、参与人数等辅助元信息 |
| `.caption` | **11 pt · Semibold** | 14 pt | 极简角标、徽章编号、Tab 栏标签 |

---

## 3. 深色灰阶与表面层级（Revolut OLED Dark Grayscale）

分层靠**中性灰明度阶梯**，严禁紫相/蓝相污染，严禁用发光阴影假装层级（对照 `tokens.wxss` 与 Revolut 实测 609 张深色屏）：

| 层级角色 | Token | 玩家端（暗黑） | 商家端（浅色） | 使用场景 |
| :--- | :--- | :--- | :--- | :--- |
| **L0 页底画布** | `CYDS.Tone.bg` | `#000000` | `#F2F2F7` | 整屏最底层背景 |
| **L1 卡片 / 表单组 / 弹层底** | `CYDS.Tone.card` | `#1C1C1E` | `#FFFFFF` | 分组表单容器、列表卡片、Sheet 底面 |
| **L2 输入框 / 次按钮 / 卡中卡** | `CYDS.Tone.raised` | `#2C2C2E` | `#E5E5EA` | 表单输入框底、次级按钮底、未选 Chip、卡内子块 |
| **分隔线 / 细描边** | `CYDS.Tone.hairline` | `#38383A`（0.5 pt） | `#C6C6C8` | 分组内行分隔线（左侧缩进 16 pt）、玻璃边缘描边 |
| **主文字** | `CYDS.Tone.text` | `#FFFFFF` | `#000000` | 标题、正文、高对比主信息 |
| **次文字** | `CYDS.Tone.text2` | `#8E8E93` | `#6C6C70` | 副标题、表单标签、时间地点元信息 |
| **弱文字** | `CYDS.Tone.text3` | `#636366` | `#8E8E93` | 输入框占位符、非关键补充说明 |

---

## 4. 完整语义色彩体系（状态色 + Apple 原生控件铁律）

### 4.1 Apple 原生控件原色铁律
- **`Toggle` 开关**：**100% 保留 Apple 原生系统绿（`#34C759` / `#30D158`）**，禁止使用 `.tint(.white)` 或自定义开关样式覆盖。根层已在 `CYScreenStyle`、`cyDomainScreen(_:)`、`RoleThemeRootModifier`、`CYThemeDomainModifier` 统一挂载 `CYNativeSwitchToggleStyle`。
- **系统 Picker / DatePicker / 滚动条**：沿用 iOS 原生语义交互。

### 4.2 五色业务状态体系（全站唯一真源 `CYStatusKind`）
所有订单、票券、报名、审核、核销、活动状态标签**禁止各自配颜色**，全部走 `CYStatusKind` + `CYStatusTag`（前景语义色 + 14% 同色柔光圆角底 `CYDS.Radius.inner` 或圆点+文字，绝不刺眼）：

| 状态语义 (`CYStatusKind`) | 暗端色值 | 浅端色值 | 对应业务状态（覆盖小程序 + App 全链路） |
| :--- | :--- | :--- | :--- |
| **`.approved` / `.success`（翠绿）** | `#30D158` | `#248A3D` | **已通过**、已核销、已到场、在线、审核通过、可用票券 |
| **`.completed` / `.info`（克莱因蓝）** | `#0A84FF` | `#007AFF` | **已完成**、**已购买**、进行中、已报名、官方认证、进行中会话 |
| **`.pending` / `.warning`（琥珀橘黄）** | `#FF9F0A` | `#B25000` | **未通过（待修改）**、**待审核**、审核中、待支付、即将过期、余位紧张 |
| **`.canceled` / `.danger`（警示红）** | `#FF453A` | `#D70015` | **已取消**、已驳回、支付失败、已退款、封禁/违规、危险操作 |
| **`.neutral`（中性灰）** | `#8E8E93` | `#6C6C70` | 已结束、草稿、已过期、已下架、隐身 |

---

## 5. 按钮层级规范（Button Hierarchy）

全站按钮按清晰度严格分 4 级，**一屏之内最多只出现 1 个实心纯白主按钮**：

| 层级 | 外观规格（暗黑玩家端） | 高度 / 圆角 | 适用场景 |
| :--- | :--- | :--- | :--- |
| **Primary（主操作）** | **实心纯白 `#FFFFFF` 底 + 纯黑 `#000000` 字**（Semibold） | 52 pt · `Capsule` | 立即报名、去支付、保存、发布、进入主题、重试 |
| **Secondary（次操作）** | **深灰 `#2C2C2E` 或暗黑磨砂玻璃底 + 纯白 `#FFFFFF` 字** | 52 pt · `Capsule` | 取消、暂存草稿、查看详情、分享、上一步 |
| **Destructive（危险操作）** | **透明/暗红柔底 + 警示红 `#FF453A` 字**（确认弹窗可用实心红底白字） | 52 pt · `Capsule` | 删除、退出登录、取消报名、注销账号、拉黑 |
| **Text Link（文字链）** | **克莱因蓝 `#0A84FF` 文字，无下划线** | 最小 44 pt 热区 | 了解更多、刷新核销码、查看主页、忘记密码 |

- 按下反馈统一为 `scaleEffect(0.97)` + 轻微触感（`.impact(weight: .light)`），参照 `reui_io` token 规范。

---

## 6. 表单与内容块格式规范（Forms & Grouped Cards）

彻底告别 iOS 默认 `Form` 白底或杂乱边框，全站表单统一采用 **Revolut 深灰分组卡范式**：

1. **外容器**：`CYDS.Tone.card`（`#1C1C1E`），圆角 `16 pt`（`CYDS.Radius.card`），内边距 `16 pt`，页边距 `16 pt`。
2. **字段结构**：
   - 顶置字段标签：`13 pt Medium`，`CYDS.Tone.text2`（`#8E8E93`），与输入框间距 `8 pt`。
   - 输入框体：`CYDS.Tone.raised`（`#2C2C2E`），圆角 `12 pt`（`CYDS.Radius.inner`），高度 `48–52 pt`，水平内边距 `14 pt`，聚焦时 `1 pt` 纯白/蓝色细边。
   - 开关行：左标题（16 pt 白字）+ 可选下方单行灰字说明 + 右侧 **Apple 原生绿色 `Toggle`**，行间用 `0.5 pt` `#38383A` 分割线分隔。
3. **底部主操作**：表单最底部或固定安全区悬浮纯白 52 pt 主按钮，绝不用厚重实底条压住内容。

---

## 7. 全量弹窗与弹窗内按钮体系（5-Tier Modal & Sheet Taxonomy）

全站所有弹层必须归入以下 **5 种标准形态之一**，**严禁自定义杂乱弹窗，严禁手画 `✕` 关闭按钮**：

| 弹窗类型 | 对应 SwiftUI 组件 | 材质与圆角 | 弹窗内按钮排布规范 | 使用场景 |
| :--- | :--- | :--- | :--- | :--- |
| **1. 透明玻璃浮卡** | `CYGlassSheetCard` / `CYFluidDialog` | `.ultraThinMaterial` + 暗色微染 + 白色细高光描边，`Radius.sheet (24 pt)` | **双按钮等宽并排**：左深灰次按钮（取消）+ 右纯白主按钮（确认）；或全宽单白钮 | 快捷重命名、轻量表单确认、权限引导 |
| **2. Apple 原生半屏/分层 Sheet** | `.cyLayeredSheet`（原生 `.sheet` + `.presentationDetents` + 拖拽条） | `#1C1C1E` 或 `.ultraThinMaterial`，圆角 `24–32 pt`，支持 Apple 原生卡后叠卡景深 | 顶部无 `✕`，靠拖拽条收起或原生导航栏 `Close / Done` 按钮；底部主操作 52 pt 全宽纯白胶囊 | 地图找局、选人邀请、游玩 OS 控制台、场次选择 |
| **3. Apple 原生全屏玻璃覆盖** | `.cyFullScreenGlassCover`（原生 `.fullScreenCover`） | 暗色毛玻璃全屏 + 顶部拖拽指示条（下滑关闭） | 顶部左侧透明返回胶囊（或下滑关闭）；底部纯白主 CTA | 3D 主题展台、沉浸式开包、3D 勋章全屏展台 |
| **4. 锚点液态玻璃菜单 / 浮层** | `CYFluidSelect` / `CYFluidMenu` / `CYFluidPopover` | `.cyGlass` 液态玻璃 + `F = -kx - cv` 弹簧物理展开 | 列表项单行 44–48 pt，危险项红字居末 | 下拉选择、更多操作菜单、在线状态切换 |
| **5. 顶部灵动岛轻提示** | `CYDynamicIslandToast` / `IslandOverlay` | 暗色磨砂胶囊，**必须避开顶部安全区（`max(safeAreaInsets.top, 20) + 4`）** 严禁遮挡 `9:41` 与状态栏图标 | 无重按钮，仅图标 + 标题/副标题 + 可选右侧轻图标 | 收藏成功、复制核销码、新消息/挑战提醒 |

> **切换类弹层另有规定（2026-12-05 业主）**：凡弹层内有页签、分段、步骤或分页切换，一律用 §10.1 的浮动卡（`CYFloatingCard` + `.cyCardSheet`），不再用上表第 2 类的固定档位 Sheet。

---

## 8. 照片卡片、图标与动效规范

- **每一张照片卡片**：强制使用 **6 层指数级光学渐进模糊**（`CYProgressiveCardBlur`，`0.6 → 17.0 pt`，`46% → 100%`），确保标题清晰可读且画面平滑融化。
- **图标体系**（对照 `Kubai Icons` 规范）：全站统一 SF Symbols `medium` 字重（等效 `1.75–2.0` 线宽），导航/工具栏 `20–22 pt`，列表行 `18 pt`，关键互动图标启用原生 `.symbolEffect(.bounce)` / `.pulse`。
- **动效物理**：全站基于 `CYMotion` 与 `CYFluidSpring`（`F = -kx - cv` 真实弹簧，零生硬关键帧），并 100% 尊重 `accessibilityReduceMotion` 与 `accessibilityReduceTransparency`。

---

## 9. 跨机 AI 交接与验证清单（V46–V54 已落地约束）

1. **分支与核心目录**
   - 集成主分支：`parity/g11-integrated`
   - 设计系统单一真源：`App/DesignSystem/`、`App/Theme/`
   - 既有设计规范：`docs/design/type-and-chrome.md`、`docs/design/levels.md`、`docs/design/haptics-map.md`、`docs/design/view-template-map.csv`
   - 小程序对齐契约：`docs/mp-contract-coverage/`
   - 离线页面/弹窗夹具：`App/DesignFixtures/`（支持 `--design-fixture <name>` 启动直达任意页面与状态）
2. **已知红线（切勿回退）**
   - 不要修改 `CYDomainPalette.followsSystem`（单测 `DesignR1FoundationTests.swift` 强断言）；商家与编辑域浅色通过 `.cyDomainScreen(.merchant)` + `.environment(\.colorScheme, .light)` + `.environment(\.roleTheme, .merchant)` 保证。
   - 不要使用 `.minimumScaleFactor(...)` 强行缩字（`check_design_consistency.py` 拦截）；优先调整排版或文案长度。
   - iOS 26 inset-grouped `Form` 中不要对首行文本使用 `.listRowInsets(EdgeInsets())`，否则圆角裁切会削掉标题首字（参考 `CYConfirmSheet.swift`）。
   - 弹窗不要使用 `CYSheetHeader` / `CYSheetContainer` 的 `✕` 关闭按钮，统一用 `NavigationStack` + `.cancellationAction` / `.confirmationAction`。
   - 禁止新建 `.swift` 文件却不更新 `Questify.xcodeproj/project.pbxproj`。
3. **双语模拟器截图与 CI 门禁**
   - 切换语言启动夹具：
     `xcrun simctl launch <UDID> invalid.example.questify.ios --design-fixture <name> --uitesting-reset-language -AppleLanguages "(en)" -AppleLocale "en_US"`（中文用 `"(zh-Hans)"` / `"zh_CN"`）
   - 每次提交前必跑全套门禁：
     `python3 tools/check_design_lint.py && python3 tools/check_scaffold.py && python3 tools/check_design_consistency.py && python3 tools/check_v3_standard.py && python3 tools/current_ci.py refresh --base HEAD && python3 tools/current_ci.py check`
   - v3 业主标准门禁（2026-12-10 起必跑，计数只降不升，`check_scaffold.py` 已串联）：`python3 tools/check_v3_standard.py`（`--summary` 看分项，`--list` 看全部命中，修完 `--update` 下调基线 `tools/v3_standard_baseline.json`）。统计：§7 五类弹层之外的 `.sheet` / `.fullScreenCover` / 手画遮罩 / 手画 `✕` / 非破坏性 `.alert`；§10.1 带切换却不用 `CYFloatingCard` + `.cyCardSheet` 的弹层；§5 同一视图多个白色主按钮、非 CY 按钮样式、非 `CYDS.Tone.link` 的蓝色文字链；§6 无深色分组底的 `Form` 与改色 `Toggle`；§8 标题压在照片上却无 `CYProgressiveCardBlur`；§3 未强制暗黑的玩家根（`WindowGroup` / `UIHostingController`）与玩家域强制浅色。确属例外的写进基线 `allowed` 并注明原因。
   - 中英双语门禁（2026-12-09 起必跑，计数只降不升）：`python3 tools/check_l10n.py` 与 `python3 tools/check_locale_format.py`，以当前计数为上限；任何新增硬编码中文或手拼日期/距离/计数的提交都不能合入。翻译规则与术语表见仓库根目录 `TRANSLATION.md`（Xcode 27 代理翻译读取）。

---

## 10. 2026-12-05 增补：弹层切换、按压与奖励动效（业主定稿）

本节记录 2026-12-05 业主确认的动效规则与已落地组件。和前面各节冲突时，以本节为准。

### 10.1 切换类弹层：浮动卡 + 高度跟内容走

**规则**：弹层里只要有切换（页签 / 分段 / 步骤 / 分页），点切换时弹层高度必须跟着内容变；外形统一为浮动卡。参考：[TrninhHuy1 四步弹层](https://x.com/TrninhHuy1/status/2114763310243746015)、[Kavsoft 可变高度弹层](https://x.com/_Kavsoft/status/2121680258139312440)、[LucasReedft2i 弹层长成整页](https://x.com/LucasReedft2i/status/2127696322501181809)。

| 项 | 规格 |
| :--- | :--- |
| 外形 | 离屏幕左右与底边各 **12 pt** 的浮动卡；底部圆角与机身圆角同心（iOS 26 `ConcentricRectangle`，旧系统 44 pt），顶部 **24 pt**；`CYDS.Tone.card` 底，无描边，无 `✕` |
| 高度 | 卡高 = 当前内容高度；横滑翻页时按滑动进度**实时插值**两页高度（滑到一半 = 两页高度的一半）；松手不足则一起弹回 |
| 内容 | 旧页按页序方向滑出并淡出，新页从另一侧滑入；底部主按钮**原地不动** |
| 切换方式 | 按钮与手指都能切；**按钮必须有**，横滑只是额外方式（遵守「按钮不是滑动」的游玩 UI 规则） |
| 长成整页 | 上拖或展开时，边距收到 0、圆角长到屏幕圆角，同一根弹簧，可下拉还原 |
| 关闭 | 下拉、点遮罩、VoiceOver 退出手势；不画 `✕` |
| 减少动效 | 不滑不长：高度一步到位，内容 0.15 s 交叉淡入 |

**组件**（`App/DesignSystem/CYDSPopups.swift`、`CYSheetModal.swift`）：
- `.cyCardSheet(isPresented:expandable:onDismiss:)` + `CYFloatingCard(title) { 内容 } footer: { 按钮 }`：浮动卡本体；入场用 `CYMotion.handoff`，退场用 `exit`（不过冲）。
- `CYCardPager` / `CYCardTabs`：卡内分页与页签，高度随进度插值（`CYCardSheetMetrics.pagerHeight`）。
- `CYPopupTabs` / `CYPopupSwap`：不需要浮动卡的旧弹层里，内容切换 + 高度贴合（`cySheetFitDetent` / `cySheetFitPart`，`CYSheetFit`）。

**小程序对应**：`cy-sheet` / `cy-modal` + `cy-tabs` + `cy-pane`，视图层 `utils/wxs/fit.wxs`。受动效闸限制，**只动 transform / opacity**：布局高度一步到位，差值用 `translateY` 回放，页脚不动，面板底色向下补一截防露缝。分支：chengyin #58 → #62 → #64。

### 10.2 按压与弹簧三档

- **App 按压**：保持 §5 的 `scaleEffect(0.97)` + 轻触感（`CYMotion.Scale.press` + `CYMotion.press`），不另起一套。
- **三档弹簧（质量 1，业主 2026-12-05 在原型上确认，数值冻结）**：

| 档位 | 刚度 / 阻尼 | 实测过冲 | 进入 ±1% | 用于 |
| :--- | :--- | :--- | :--- | :--- |
| 软 soft | 260 / 26 | 1.3% | 381 ms | 大面：弹层、对话框、票夹卡、轻提示 |
| 标准 standard | 400 / 30 | 2.7% | 326 ms | 控件：按钮、Chip、行、开关 |
| 弹跳 bouncy | 300 / 20 | 10.7% | 474 ms | 小件（< 48 pt）：图标、角标、点赞、Tab 图标 |

- 规则：入场可过冲，退场不过冲；只弹一下；面越大过冲越小；付款 / 删除 / 报错不回弹；所有弹簧可被新触摸接住并从当前位置与速度继续；触感轻、每个完成的动作一次，拖动中不震。
- **小程序按压**：药丸按钮压成 1.02 宽 × 0.95 高，整行均匀 0.98，松手走标准档（原型：chengyin #56，`design/prototypes/motion-1205/`）。

### 10.3 奖励与页面动效（已落地组件）

| 场景 | 组件 | 要点 |
| :--- | :--- | :--- |
| 奖励时刻（徽章、印章、漫游结束、结算） | `.cyCelebrationRoot()`（挂在 App 根）+ `CYCelebrationCenter` 队列 | 一次只放一个，按 id 去重，不因重新读取而重放；印章落进相册、徽章两个出口（查看 / 分享） |
| 骨架屏 | `CYSkeleton`（自带 `cySkeletonShimmer` 慢扫光） | 减少动效下不扫光 |
| 骨架 → 内容 | `.cyLoadSwap(value:)` | 0.20 s 交叉淡入 |
| 页面进场 | `.cyPageArrival(_:index:)` + `CYPageArrivalLedger` | 每页每次启动只进场一次，35 ms 递进、总长 ≤ 0.40 s；下拉刷新与分页不重放 |
| 详情页分组进场 | `.cyArrivalGroup(_:gate:)` | 最多 3 组 |
| 长按结束 | `CYHoldToEnd`（`CYHoldToEndTiming`：0.18 s 判定点按，3 s 填满） | 漫游与游玩共用；VoiceOver 与减少动效走原确认弹层 |
| 首次启动引导 | `CYOnboarding`（雾盘），设置 › 关于 可重看 | 一个开关可关 |

### 10.4 红线补充

- **没有 UI 音效**（业主 2026-12-05）；反馈全靠触感。
- 不加彩纸、粒子、溶解；唯一例外：结算页优惠码的「尘埃」效果（业主单独批准）。
- 文字链用 §5 的克莱因蓝 `#0A84FF`，这是规范，不是系统色泄漏。

### 10.5 页面对齐现状（2026-12-05）

小程序 168 页逐页对照 `parity/g11-integrated`：玩家侧 131 页中，113 页有可达原生页、7 页部分完成、5 页受 v1「不开售 / 不提现」阻断、6 页小程序已退役、**0 页缺失**；另 37 页商家 / 合作页在 Release 隐藏。逐页表：`docs/mp-contract-coverage/player-pages-20261205.csv`；说明：`docs/mp-contract-coverage/player-pages-20261205.md`。

---

## 11. Liquid Dark components (12-10)

业主 2026-12-10 发来 31 张参考截图（Revolut 美国开户流程·深色；Trip Way 行程规划·主题色与浅色），要求「水一样的质感」：OLED 纯黑画布 + 底部居中一团柔和暖灰环境光，所有元素都是漂浮在上面的胶囊或大圆角卡片；**卡片内不画分隔线**（靠间距分行），**不用默认 iOS Form**；层次只靠模糊、光晕和弹簧，不靠颜色。颜色只用于状态、链接与当前主题色（主题编辑器的调色板给光晕、卡片底和文字染色；无主题时纯灰阶）。与前文冲突时，**以本节为准**。规则原文：`docs/cloud-1209/std-refs.md`（分支 `cloud/1209-briefs`），截图：`docs/cloud-1209/refs-1210/`。

> **2026-12-11 业主改口：本节的「外观数值」（暖灰环境光、胶囊高度、大圆角、液态玻璃、`#3A3A3C` 聚焦等）已被 §12 小程序令牌对齐取代；`std-refs.md` 与小程序不一致处一律以小程序为准。** 本节保留的是组件结构与 API（名字、参数、层级），数值看 §12。

### 11.1 令牌（`CYDS.Liquid`，`App/DesignSystem/CYLiquidTokens.swift`）

| 令牌 | 值 | 用途 |
| :--- | :--- | :--- |
| `card` / `field` | `#1C1C1E` | 卡片、输入框静止态 |
| `fieldFocused` | `#3A3A3C` | 聚焦：**填充变亮，不画描边** |
| `fieldError` / `errorInk` | `#3B1414` / `#FF6961` | 错误输入框底 / 错误提示字与图标 |
| `iconCircle` | `#2C2C2E` | 行首图标圆、按下行高亮、弹层次按钮 |
| `circleFill` + `stroke` | `#1C1C1E` + 0.5 pt `#FFFFFF14` | 圆形顶栏按钮、次按钮描边 |
| `disabledFill` / `disabledLabel` | `#3A3A3C` / `#FFFFFF59` | 主按钮禁用 |
| `inlineLink` | `#5E8BFF` | 副标题、信息卡、法律说明里的行内链接（文字链按钮仍用 `Tone.link`） |
| `glow` | `#2B2926` | 画布底部环境光（契约 `.cyLiquidCanvas(tint:)`，`App/DesignSystem/CYLiquidDark.swift`） |
| 圆角 | 输入框 / 按钮 = Capsule；验证码格 16；卡片 = `CYLiquid.cardRadius`（26）；胶囊卡 28；磁贴 / 空状态卡 32；对话框 36；搜索浮层 38；内嵌浮层 40 | |
| 尺寸 | 输入框 58；按钮 56；圆形按钮 48；搜索胶囊 48；行 ≥ 64；行首图标 44；时间线节点 40 | 均为最小值，Dynamic Type 下随字号增长（`@ScaledMetric`） |
| 间距 | 页边 16；卡内 16–20；字段间 16；组间 24；对话框离屏 20；内嵌浮层离边 16 | |

主题染色：组件通过 `CYLiquidInk`（`@CYLiquidInkReader`）取色；只在 `cyThemePlay(_:)` 内读取主题的调色板，其余处纯灰阶。按压统一 `CYLiquidPressStyle`：0.97 + 轻触感，减少动效下改为变暗。

### 11.2 组件与参考图

| # | 组件 | 参考图 | 要点 |
| :--- | :--- | :--- | :--- |
| 1 | `CYCircleButton`（`.back` `.close` `.help` `.more`）/ `CYCircleButtonLabel` | 1681、1698、1701 | 唯一允许的顶栏按钮，左上 / 右上 16 pt；`✕` 只在全高浮层 / 全屏覆盖上用这个组件，带档位的 Sheet 保留拖拽条不画 `✕` |
| 2 | `CYLargeTitleHeader` / `CYLargeTitleScroll` / `CYTopBlurBand` | 1694、1700、1706、1707 → 1708、1709 | 34 pt 粗体左对齐大标题 + 15 pt 灰副标题（行内 `#5E8BFF` 链接）；滚走后中间淡入 17 pt 小标题，下面是渐进模糊带（导航栏内用 principal + 柔和滚动边缘） |
| 3 | `CYPillField`（`.text` `.number` `.decimal` `.email` `.phone` `.money`）/ `CYSearchPill` | 1694、1699–1704、1709 | 58 pt 胶囊；空时 17 pt 占位，聚焦或有值时缩成 13 pt 顶部浮动标签；`⊗` 只在聚焦且有字时出现；下方左侧说明（「选填」）右侧计数「11/50」；错误态红底 + `exclamationmark.circle` + 红字；金额式标签在左值在右（`valueTrailing` + `prefix: "¥"`）；搜索式前置放大镜、0.5 pt 描边、无底色 |
| 4 | `CYSegmentedPillFields` / `CYCodeField` | 1696–1697；Revolut「Check your messages」 | 等宽一行（月 / 日 / 年）；验证码 6 格 3–3 分组，当前格更亮带呼吸光标（减少动效下静止），整行是一个文本框（粘贴、短信自动填充、VoiceOver） |
| 5 | `CYPrimaryButton` / `CYSecondaryButton` / `CYLiquidButtonStyle`（`.primary` `.secondary` `.destructive` `.raised`）/ 契约 `.cyBottomCTA { }` 与带法律说明的 `.cyBottomCTA(legal:)` | 1688、1689、1694、1695、1704、1706、1708 | 56 pt 白胶囊 17 pt 中黑字；禁用 `#3A3A3C` + 暗字；加载时转圈替代文字、按钮不消失；次按钮 `#1C1C1E` + 细描边；底部 CTA 距安全区 / 键盘 16 pt，随键盘上移，可带 13 pt 居中法律说明 |
| 6 | `CYGroupedCard`（契约）+ `CYGroupedRow` / `CYGroupedRowLabel` / `CYInfoRow` / `CYChecklistRow`（契约行 `CYCardRow` 亦可） | 1701、1704、1706、1707 | 一张大卡装多行，无分隔线；行 = 44 pt 灰圆图标 + 17 pt 标题 + 灰值 / 箭头；按下或选中 = 内缩圆角浅色高亮；信息行 24 pt 图标 + 标题 + 15 pt 灰正文含链接；清单行 `checkmark` + 17 pt |
| 7 | `CYFloatingDialog` + `.cyFloatingDialog(isPresented:dismissible:)` | Revolut「Confirm your number」 | 第 1 类玻璃浮卡：离屏 20 pt、圆角 36、页面模糊并压暗；居中图标 + 22 pt 标题 + 13 pt 灰正文；白主按钮在上、灰次按钮在下；从 0.92 + 模糊弹入，退场不过冲 |
| 8 | `CYInsetSheet` + `.cyInsetSheet(isPresented:dismissible:)` | 1711 | 第 2 类紧凑浮层：离两侧与底边 16 pt、圆角 40、拖拽条、居中粗标题、正文、单个白色「知道了」；页面压暗约 45 %；下拉 / 点外部关闭 |
| 9 | `CYSearchSheet` + `.cySearchSheet(isPresented:query:)` / `CYSearchPromptRow` | 1698、1701 | 全高 `#1C1C1E` 浮层、圆角 38；搜索胶囊与 `✕` 圆按钮同一行；结果放在一张 `CYGroupedCard`；空查询显示「输入关键词，查看结果」 |
| 10 | `CYLiquidEmptyState` | 1685 | 填满内容区的 32 圆角细描边大卡：圆中图标、22 pt 粗标题、15 pt 灰正文、「或」、一个次胶囊按钮 |
| 11 | `CYTile` / `CYTilePair`、`CYRangeCapsule`、`CYTimelineNode` / `CYTimelineAddButton` | 1681、1684 | 圆角 32 磁贴（左上图标、左下 20 pt 标题）；日期 – 晚数 – 日期一条胶囊（两端内嵌小胶囊，日期用 `LocaleDisplay`）；40 pt 圆节点挂在细线上 + 行内「+ 添加信息」胶囊 |
| 12 | `CYFloatingBottomBar`（`CYFloatingBarTab` / `CYFloatingBarAction`） | 1681、1684 | 左：胶囊分段页签（首页 / 地图），选中小胶囊弹簧滑动；右：圆形次按钮（✦）+ 实心胶囊「+」主按钮；悬浮在 Home 指示条上方，没有通栏底色。只用于页面内的模式切换，App 根页签仍是原生 `TabView` |
| 13 | `CYCapsuleActionRow` / `CYCapsuleFieldCard` | 1682、1683 | 一行胶囊：前置图标 + 标签，尾部内嵌小胶囊动作（「打开地图」「+ 添加日期」）；多行内容变成圆角 28 卡片，输入框在卡内 |
| 14 | `CYKeypad`（`CYKeypadKey`） | 1705 | 金额 / 比分输入：一排运算符胶囊 + 大号无边框数字；`=` 先乘除后加减；只在需要数字键盘的地方用 |

动效：聚焦填充 0.2 s 变亮；浮动标签用标准弹簧；对话框 / 浮层用柔和弹簧缩放 + 模糊入场；底部 CTA 随键盘；减少动效时一律交叉淡入。只有触感，没有声音。

### 11.3 与契约文件的关系

`App/DesignSystem/CYLiquidDark.swift` 是各页面线共用的签名契约（`CYLiquid`、`.cyLiquidCanvas(tint:)`、`.cyBottomCTA`、`.cyLargeTitle`、`CYGroupedCard`、`CYCardRow`、`CYPickerSheet`，以及 `CYCapsuleActionRow(systemImage:title:actionTitle:action:)`、`CYCodeField(code:length:)`、`CYSearchSheet(text:prompt:onClose:results:)`）。后三个类型的实现在本节组件文件里，契约签名作为它们的初始化方法保留，行为不变（验证码框、搜索框出现即聚焦；搜索为空时显示提示行）。签名只增不改。

### 11.3a 旧组件改道（调用处不用改）

| 旧组件 | 现在由谁绘制 |
| :--- | :--- |
| `CYRevolutField` | `CYPillField` |
| `CYRevolutOTPField` | `CYCodeField` |
| `CYRevolutTextArea` | 原组件，改为圆角 28 卡 + Liquid 错误色 |
| `CYRevolutPickerRow` | 58 pt 胶囊 + `CYLiquidPressStyle` |
| `CYRevolutPickerSheet` | `CYSearchSheet` + `CYGroupedCard` / `CYGroupedRow` |
| `CYRevolutConfirmModal` / `.cyRevolutConfirmModal` | `CYFloatingDialog` / `.cyFloatingDialog`（约 20 处确认弹窗） |
| `CYRevolutBottomInfoCard` / `.cyRevolutBottomInfoCard` | `CYInsetSheet` / `.cyInsetSheet` |
| `CYGroupedSectionCard` | 圆角改为 `CYDS.Liquid.cardRadius`（= `CYLiquid.cardRadius`） |

### 11.4 已迁移页面（示范）

- 手机号 + 验证码登录（`PhoneSignInForm`，`App/AuthChannelView.swift`）：大标题、国家码胶囊 + 手机号胶囊、发送验证码次按钮（发送中转圈）、验证码格、底部白色主按钮与法律说明随键盘。
- 资料编辑字段页（`App/ProfileTextFieldEditor.swift`）：Liquid 画布、胶囊 / 卡片输入框、底部主按钮随键盘。
- 设置根页（`App/SettingsSupportSections.swift` 的 `SettingsTileLabelStyle`）：彩色方块图标改为 44 pt 灰圆白色图标；分组卡圆角跟随 `CYLiquid.cardRadius`。
- 搜索（`App/GlobalSearchView.swift`）：搜索框改为 `CYSearchPill`；无结果改为 `CYLiquidEmptyState`。
- 确认弹窗：`.cyRevolutConfirmModal` 全部调用处（含设置页退出登录）改为 `CYFloatingDialog`。
- 首页底栏：是原生 `TabView`（`CYDomainTabBar`），不是自绘底栏，按规则不替换。

### 11.5 夹具

`--design-fixture liquid-dark-gallery`（`App/DesignFixtures/LiquidDarkGalleryFixture.swift`）在一页深色画布上展示全部组件与状态（默认 / 聚焦 / 有值 / 错误 / 禁用 / 加载）；`liquid-dark-gallery-dialog`、`-sheet`、`-search` 启动即打开对应弹层，`-keypad` 滚到键盘。中英文案见 `tools/add_cloud1209_std_components_localizations.py`；截图流程 `.maestro/liquid-dark-gallery.yaml`（每种语言各跑一次）。

## 12. Mini-program token parity (12-11)

业主 2026-12-11：「界面要和小程序一致……背景模糊和现在的样式差别很大……相似度至少 98%」。**唯一真源**改为小程序 `XXsocietyee/chengyin` master 的 `chengyinhub-xcx/style/tokens.wxss`（`page { }` 玩家暗色块，521 个 `--cy-*` 令牌）。与 §1–§11（含 `std-refs.md` 的 Liquid Dark 数值）冲突时，**以本节为准**；§7 弹层五档、§10 按压/弹簧/奖励的结构规则不变。

### 12.1 生成与校验

- `python3 tools/gen_mp_tokens.py --tokens <chengyin>/chengyinhub-xcx/style/tokens.wxss`：解析 `page { }`、展开 `var()` 链（含前向引用；`--cy-type-scale` = 1），生成 `App/DesignSystem/CYMPTokens.generated.swift`，并把源文件快照到 `docs/design/mp-tokens.snapshot.wxss`。
- 类型：`CYMP.Color`（`CYRGB`，含 rgba）、`CYMP.Length`（pt）、`CYMP.Number`（行高、透明度、缩放、层级）、`CYMP.Duration`（秒）、`CYMP.Curve`（`cubic-bezier`）、`CYMP.Shadow`（`box-shadow` 多层）、`CYMP.Gradient`（`linear-gradient`）、`CYMP.Viewport`（vh / 100）、`CYMP.Raw`（含 `env()` 的 calc、字体栈、transition 原文）；`CYMP.color(named:)` 按 CSS 名取色。
- **单位**：`rpx → pt = 值 × 屏宽 / 750`（`CYMP.scale`，读首个 window scene 的屏宽并缓存，未连接前按 375 pt），`px → pt` 1:1。375 pt 屏上 1 rpx = 0.5 pt，390 pt 屏上 0.52 pt。
- `python3 tools/check_mp_tokens.py`（已进 `ios-ci.yml` design-lint 作业）：在内存里重新生成并与已提交文件比对；有 chengyin 检出（同级目录或 `$CHENGYIN_DIR`）时同时比对真源，没有时只比快照。小程序改了令牌 → 跑生成器 → 提交两份文件。

### 12.2 映射（左：App 令牌；右：小程序令牌）

| App | 小程序令牌 | 值 |
| :--- | :--- | :--- |
| `CYDS.Tone.bg` | `--cy-color-bg-page` | `#000000` |
| `CYDS.Tone.card` / `Liquid.card` | `--cy-comp-card-bg` = `--cy-color-bg-elevated` | `#1C1C1E` |
| `CYDS.Tone.raised` / `Liquid.iconCircle` | `--cy-color-bg-raised` | `#2A2A2C` |
| `CYDS.Tone.fieldFocused` / `Liquid.fieldFocused` | `--cy-comp-field-filled-bg` = `--cy-color-bg-surface-strong` | `#3B3B3D` |
| `Liquid.field` | `--cy-comp-field-idle-bg` | `#1C1C1E` |
| `CYDS.Tone.fieldError` / `Liquid.fieldError` | `--cy-color-status-danger-soft` | `rgba(229,72,77,.14)` |
| `CYDS.Tone.disabledFill` / `disabledText` | `.btn--disabled` = `--cy-bg-subtle` / `--cy-text-placeholder` | `rgba(255,255,255,.04)` / `#9E9E9E` |
| `CYDS.Tone.hairline` / `Liquid.stroke` | `--cy-color-border-subtle` | `rgba(255,255,255,.08)` |
| `CYDS.Tone.text` / `text2` / `text3` | `--cy-color-text-primary` / `-secondary` / `-tertiary` | `#F8F8F8` / `#C7C7C7` / `#A8A8A8` |
| `CYDS.Tone.accent` / `onAccent` | `--cy-color-action-primary-bg` / `-fg` | `#F8F8F8` / `#0A0A0A` |
| `CYDS.Tone.danger` / `success` / `warning` / `info` / `link` | `--cy-color-status-*` | `#E5484D` / `#22C55E` / `#D58300` / `#4C86FF` / `#4C86FF` |
| `CYDS.Tone.neutral` | `.tag--mono` = `--cy-color-text-tertiary` | `#A8A8A8` |
| `CYDS.Tone.scrim` | `--cy-color-overlay` | `rgba(0,0,0,.56)` |
| `CYDomainPalette`（玩家侧的 surface / text / separator） | 同名 `--cy-color-*`（`CYMP.color(named:)`，不再用 iOS 语义色；商家侧不变） | — |
| `CYMPSurface.glass`（`cyGlass`、`cyNightGlass`、地图/封面玻璃、浮动底栏） | `--cy-color-bg-glass` | `rgba(28,28,30,.82)` + 背景模糊 |
| `CYMPSurface.sheet`（`cyPopSurface`、原生 sheet、`CYGlassSheetCard`、Liquid 弹层） | `--cy-comp-sheet-player-glass` + `--cy-comp-sheet-player-lift` | `rgba(44,44,46,.98)`，顶边 1px 白 .18 + 上投影 |
| Liquid 弹层遮罩 / 居中弹窗遮罩 | `--cy-comp-sheet-player-overlay` / `--cy-color-overlay` | `.50` / `.56`（不再模糊背景页） |
| 轻提示胶囊 | `.ct` = `--cy-comp-modal-panel` | `#4D4D4D` 实底 |
| `CYDS.Space.x1…x8` / `pageX` | `--cy-space-1…6` / `--cy-page-x` | 8 / 16 / 24 / 32 / (40) / 48 / 64 rpx；32 rpx |
| `Theme.Space.*`（→ `CYSpacing`） | `--cy-space-*` | rpx × scale |
| `CYDS.Radius.card`、`Theme.Radius.card`、`CYLiquid.cardRadius` | `--cy-comp-card-radius` = `--cy-radius-lg` | 32 rpx |
| `Theme.Radius.hero`、照片卡 | `--cy-radius-2xl`（`.photo-card`、`.cy-card--media`） | 44 rpx |
| `CYDS.Radius.inner`、输入框 | `--cy-radius-md` | 24 rpx |
| `CYDS.Radius.button`（页内按钮） | `--cy-comp-btn-radius` | 24 rpx |
| 底部动作条按钮 | `--cy-comp-bottom-btn-radius` + `--cy-comp-pill-btn-press` | 胶囊 + scale(1.02, .95) |
| `CYDS.Radius.sheet` / `CYLiquid.sheetRadius` | `--cy-comp-sheet-radius` | 24 px |
| `CYDS.Radius.floatingSheet` / `Liquid.insetSheetRadius` | `--cy-comp-sheet-float-radius-top` | 48 rpx |
| `CYDS.Radius.popover`（`CYFluidSelect/Menu/Popover`） | `--cy-comp-popover-radius` | 28 rpx |
| `Liquid.dialogRadius` | `--cy-comp-result-fail-panel-radius` | 28 px |
| `CYDS.Size.button` / `Liquid.buttonHeight` / `fieldHeight` | `--cy-btn-h` | 88 rpx |
| `CYDS.Size.chip` | `--cy-btn-h-sm` | 64 rpx |
| `CYDS.Size.row` / `CYLiquid.rowHeight` | `--cy-comp-cell-min-h` | 96 rpx |
| `CYDS.Size.sheetInset` / `Liquid.sheetInset` | `--cy-comp-sheet-float-inset` | 24 rpx |
| `CYDS.Size.glassIcon` / `touch` | `--cy-comp-icon-pair-standard-circle` / `-hit`（玻璃圆 = `--cy-comp-nav-back-size` 64 rpx） | 88 rpx |
| `CYDS.Size.modalMaxWidth` | `.mo__card` | 640 rpx |
| `CYTextStyle`（`.cyText`） | `--cy-type-display / page-title / sheet-title / section-title / card-title / button / body / label / caption / micro / data-xl / data-2xl` | 56 / 58 / 44 / 36 / 32 / 32(700) / 28 / 24 / 22 / 20 / 64 / 84 rpx，仍随 Dynamic Type 缩放 |
| 按钮颜色 | `--cy-comp-btn-primary-*`、`--cy-color-action-secondary-bg` + `--cy-comp-btn-secondary-fg`、`--cy-color-action-danger-*` | 主 `#F8F8F8/#0A0A0A`（按下 `#C7C7C7`）；次 `rgba(255,255,255,.08)/#C7C7C7`；危险实心 `#D0323B/#FFF` |
| `CYField` | `cy-field`：`.fd__control` | 88 rpx、无描边、空 `#1C1C1E` / 填 `#3B3B3D`、聚焦 2 pt 白环、错误 1 pt 红环 |
| `CYListRow` | `cy-cell` | 标题 body 主文字、说明/值 label 三级文字、三级色箭头、按压 `--cy-comp-cell-press-bg` |
| `CYStatusChip` | `cy-tag` | 胶囊 40 rpx 高、18 rpx 内距、caption 600、状态色 + 软底 |
| 卡片顶边 | `--cy-comp-card-highlight` | 1 rpx 白 .08（仅暗色） |
| `CYNavBar` | `cy-nav-bar` | 标题 `--cy-font-title` 36 rpx 700；暗色背景 `--cy-comp-nav-scrim` 渐变；玻璃返回圆 64 rpx |
| 底栏 | `components/tabBar` | `.82` 玻璃、未选中 60 % 透明、选中软胶囊 `--cy-comp-tabbar-pill` |
| `cyFloatingPrimary` | `cy-footer-bar` | 页底色、上下 `--cy-comp-footer-pad-y`、无分隔线、胶囊按钮 |
| `CYProgressiveCardBlur` | `--cy-comp-cover-scrim` | 照片保持清晰，只叠 `.82 → .28 → 0` 渐变 |
| `.cyLiquidCanvas()` | `--cy-color-bg-page` | 纯黑平铺，**去掉暖灰环境光** |

### 12.3 未对齐 / 有意保留

- 背景模糊半径：SwiftUI 不开放 backdrop 模糊半径，玻璃面用最薄的系统材质 + 小程序色调（.82 / .98 不透明度下半径差异几乎不可见）。
- 底栏形态：小程序是整宽、仅图标的底栏；App 保留现有胶囊 + 头像展开的结构（导航结构不是本 lane 的范围），只换了颜色、透明度与选中胶囊。
- 原生导航栏 / iOS 26 系统工具栏按钮的玻璃由系统绘制，未改。
- 商家（浅色）域与主题游玩（`cyThemePlay` look）不变。
