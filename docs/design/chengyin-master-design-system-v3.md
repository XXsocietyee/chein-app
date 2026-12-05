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
     `python3 tools/check_design_lint.py && python3 tools/check_scaffold.py && python3 tools/check_design_consistency.py && python3 tools/current_ci.py refresh --base HEAD && python3 tools/current_ci.py check`
