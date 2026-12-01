# 城瘾 App 设计与动效规范 v1

版本：v1（2026-12-01）
适用：城瘾 iOS App（SwiftUI，iOS 26 为主，iOS 17+ 兼容）；小程序按第 11 节对应。
依据：
- 你的历次原话与审阅；
- 设计规则页的审阅记录（artifact GrkPW7GYPd56JFyZ3jcsvH）；
- 你发的 40 余条参考；
- Revolut Business iOS；
- uiarc.dev（Arc UI 的动效规范与 259 个组件）；
- transitions.dev（38 个转场与动效 token）；
- Apple Human Interface Guidelines；
- 对我们 App 代码的实测审计（parity/g1-integration，d2da7f15d）。

配套文件：
- 《城瘾设计语言与参考-20261201.md》：偏好与参考的说明，本规范是它的工程化版本；
- 仓库 `docs/design-ref/DESIGN-SYSTEM.md`：开发执行用。

---

## 0. 摘要

**定位**：一个安静、高级的城市游戏 App。外壳像 Revolut 一样克制可靠，进入游戏后世界活起来。

**三条总原则**
1. **一个系统。** 每个元素只有一种实现，放在设计系统里；页面只组装，不自定义颜色、字号、按钮、弹层和动效。
2. **原生优先。** 苹果已有的组件和动效一律用原生：玻璃、弹层、全屏、转场、触感、数字滚动、符号动效。只有苹果没有的（渐进模糊、主题材质、主题转场）才自己做，而且只做一次。
3. **动效讲因果。** 每个动效都回答一个问题：从哪来、变成什么、到哪去、现在准备好了什么。回答不了就删掉。

**当前差距**（第 9 节详述）
- 视觉层：玩家页还有浅色页；按钮有多种尺寸；弹层约有 10 套各自实现。
- 动效层：已有动效 token（CYMotion），但 192 个带动画的文件里只有 84 个在用；另有约 274 处手写曲线、约 40 种不同时长。
- 原生连续转场几乎没用：共享元素 15 处，缩放转场 2 处，原生玻璃 1 处。
- 结论：素材够多，缺的是统一和连续性。

---

## 1. 设计原则

| # | 原则 | 含义 | 反例 |
|---|---|---|---|
| P1 | 内容是颜色 | 界面黑白灰，颜色只来自照片、勋章、数据、地图 | 外壳页用主题色、渐变装饰 |
| P2 | 一屏一事 | 大标题、一句话、一个主按钮 | 辅助小字、并列多个主按钮、拥挤 |
| P3 | 浮起来的层 | 弹层、底栏、提示悬浮，四周留边，内容透出 | 贴底的实色面板、无意义的 × |
| P4 | 材质真实 | 原生玻璃；主题内用纸、金属、霓虹；徽章 3D | 手画玻璃描边、假质感 |
| P5 | 连续变形 | 同一个元素在状态间变形，而不是消失再出现 | 先淡出、再滑入、再放大，分三段 |
| P6 | 高光有度 | 到达、解谜、完成、获得时才有情绪动效 | 每个区块都滚动出现、常驻循环动画 |
| P7 | 手势即习惯 | 返回、关闭、刷新、长按、左滑都和 iOS 一致 | 自定义手势、点了没反应 |
| P8 | 结构以小程序为准 | 页面结构、内容、流程照小程序；参考只取风格与手感 | 照搬别家 App 的页面结构 |

---

## 2. 视觉基础（Tokens）

### 2.1 颜色

| Token | 玩家（深） | 商家（浅） | 用途 |
|---|---|---|---|
| `bg` | #000000 | #F2F2F7 | 页面底 |
| `card` | #1C1C1E | #FFFFFF | 卡片、分组 |
| `raised` | #2C2C2E | #E5E5EA | 次按钮、输入框、弹层内卡片 |
| `hairline` | #38383A | #C6C6C8 | 列表分隔线（只用在列表行之间，卡片不描边） |
| `text` | #FFFFFF | #000000 | 主文字 |
| `text2` | #8E8E93 | #6C6C70 | 次文字 |
| `text3` | #636366 | #8E8E93 | 装饰文字，不承载信息 |
| `link` | systemBlue（#0A84FF） | systemBlue（#007AFF） | 文字链接，无下划线 |
| `danger` | #FF453A | #D70015 | 删除、错误 |
| `success` | #30D158 | #248A3D | 成功 ✓（只在图标上） |

主题内的颜色由路线外观给出：每种外观的底、墨、次、主色、辅色五档 × 黑蓝红黄白五套。来源是小程序的同一份外观目录（`theme-look.js`）。

### 2.2 字

| 角色 | 规格（SF） | 用途 |
|---|---|---|
| 大标题 | 34 / Bold，`.largeTitle` | 一级页标题，滚动收进导航栏 |
| 页面标题 | 22 / Bold，`.title2` | 详情页对象名 |
| 弹层标题 | 17 / Semibold，`.headline` | 弹层、卡片标题 |
| 正文 | 17 / Regular，`.body` | 阅读 |
| 说明 | 15 / Regular，`.subheadline` | 行值、副标题 |
| 附注 | 13 / Regular，`.footnote` | 时间、元信息 |
| 分组标题 | 12–13 / Semibold，次文字色 | 列表分组 |
| 数字 | SF Pro Rounded / Expanded 粗斜体，`tabular-nums` | 公里、积分、名次（Nike Run Club 风格） |
| 故事正文 | 宋体；`[手写]` 段落龙藏体 | 只在故事阅读里 |

全部使用 Dynamic Type 的文本样式，不写死字号。最大字号下布局不能破。

### 2.3 间距、圆角、尺寸

- 间距：4 的倍数（4, 8, 12, 16, 20, 24, 32）；页边距 16；分组间距 24。
- 圆角：卡片 16；卡内元素 12；弹层由系统决定（iOS 26 半屏为大圆角）；按钮全圆。
- 尺寸：
  - 按钮高 52（只有这一种）；
  - 玻璃圆钮 44；
  - 可点区域至少 44×44；
  - 列表行至少 52。

### 2.4 材质

| 材质 | 实现 | 用途 |
|---|---|---|
| 原生玻璃 | iOS 26 `.glassEffect()`；多元素用 `GlassEffectContainer`；旧系统退到 `.ultraThinMaterial` | 底栏、玻璃圆钮、地图上的控件、星尘外观 |
| 渐进模糊 | 设计系统一处实现：多层逐级加大的模糊，配从透明到实的渐变遮罩 | 所有照片卡片、主题入口页头 |
| 主题材质 | 纸本：做旧纸、毛边、卷角、胶带；末世：极简拉丝金属；夜城：切角霓虹 | 只在主题游玩里 |

---

## 3. 组件规格

### 3.1 按钮
- 一种尺寸：高 52，胶囊形，通栏或两个等宽并排。
- 三种类型：主要（白底黑字）、次要（`raised` 底白字）、删除（`raised` 底红字）。
- 文字链接：蓝色无下划线。右上角文字动作：灰色小胶囊（「清除」「完成」），这是唯一的小尺寸例外。
- 状态：
  - 按下：缩到 0.97，弹簧回弹不过冲。
  - 加载：按钮原地变为加载圈。
  - 成功：变 ✓ 和「已保存」，不另外弹提示。
  - 禁用：透明度降到 40%。
- 主题内：形状跟随外观（纸本小圆角、夜城切角），尺寸不变。

### 3.2 玻璃圆钮
44 pt，原生玻璃，SF Symbol 图标 20 pt。用于照片或地图上的返回、关闭、分享、更多。

### 3.3 照片卡片（渐进模糊）
- 照片铺满。底部 45% 是渐进模糊：越往下越模糊越暗，模糊半径从 0 逐级到约 24，叠一层 0→60% 的黑。
- 标题 20 粗体，信息行 13，压在模糊上。
- 点按缩放进入详情（缩放转场）；长按出预览菜单。

### 3.4 列表行与分组
左图标（可选）+ 标签 + 右值 + 箭头，最小高度 52。行之间用细线，分组卡片不描边。

### 3.5 筛选标签
每个标签带图标，高 32，选中白底黑字。选中高亮在标签间滑动（共享元素）。

### 3.6 底栏（玩家端）
- 两个悬浮的原生玻璃胶囊：左边 首页 · 漫游 · 俱乐部，右边 头像。
- 点头像展开为 频道 · 发布 · 我的，左边胶囊同时缩成只有图标。两者在同一个 `GlassEffectContainer` 里，用 `glassEffectID` 做形变，点外面收回。
- 选中项高亮在标签间滑动。
- 商家端用同样的胶囊样式，浅色，五个标签。

### 3.7 导航栏
- 一级页：大标题，滚动后收进导航栏。
- 二级页：返回 + 居中标题；页头是照片或地图时导航栏透明，按钮换成玻璃圆钮，滚动过页头后渐变为实底。

### 3.8 悬浮主按钮
一页最多一个主按钮，悬浮在内容上方，下面没有底。内容底部留出按钮高度 + 16 的空白，避免被挡。

### 3.9 状态组件
- 骨架屏：形状与真实内容一致，加载完成时从骨架交叉模糊过渡到内容，不要硬切。
- 空态：你的插图 + 一句话 + 一个按钮。
- 出错：一句话 + 重试。
- 断网：做一个可爱版本（参考 60fps no internet）。
- 未登录：先能看，写操作时才弹登录。

---

## 4. 页面模板

| 模板 | 结构 | 例子 |
|---|---|---|
| L1 一级页 | 大标题 + 右上玻璃圆钮（≤2）+ 带图标筛选 + 照片卡片或分组列表 + 悬浮玻璃底栏 | 首页、漫游、俱乐部 |
| L2 二级页 | 照片或地图页头（透明导航）或普通导航 + 分组内容 + 悬浮主按钮 | 路线详情、活动详情、订单 |
| L3 全屏页 | 沉浸，左上玻璃 ×，中间进度，无底栏 | 游玩、相机、漫游实时、结算 |
| 主题入口页 | 整屏照片 + 渐进模糊上的大标题 + 层叠卡片轮播（参考沙特旅游 App） | 路线 / 主题详情页头 |
| 地图页 | 深色地图 + 照片头像钉 + 底部半屏弹层（可上拉） | 漫游、自由探索、城市大富翁 |

---

## 5. 弹层体系

| 类型 | 原生实现 | 行为 | 用途 |
|---|---|---|---|
| 半屏弹层 | `.sheet` + `.presentationDetents([.medium, .large])` | iOS 26 原生就是悬浮、四周留边、透明玻璃；拉到全屏变实底。无 ×，下滑、点外面或「取消」关闭；按钮在弹层底部 | 确认、选择、筛选、出发前 |
| 全屏 | `.fullScreenCover` | 整屏升起，左上玻璃 × | 游玩、相机、扫码、结算 |
| 叠层 | sheet 上再开 sheet；或 sheet 内 `NavigationStack` | 下层后退变暗；sheet 内可往下钻 | 多步流程：出发前 → 选队友 → 邀请 |
| 操作列表 | `.confirmationDialog` / `Menu` | 危险项 `role: .destructive`，红字 | 更多操作 |
| 决定 | `.alert` | 只用于不可撤销 | 注销、删除主题 |
| 轻提示 | 设计系统 toast | 悬浮胶囊，可带「撤销」，自动消失 | 已复制、已发送、已删除 |
| 主题内弹层 | 同半屏弹层，外观随路线 | 星尘原生玻璃、纸本、末世、夜城；无描边 | 线索、提示、站点 |

---

## 6. 动效系统（核心）

### 6.1 原则（综合 Apple HIG、uiarc、transitions.dev 与你的偏好）
1. **讲因果。** 每个动效回答「从哪来 / 变成什么 / 到哪去」。回答不了的删掉。
2. **一个动作一段连续运动。** 状态变化是一段空间运动，而不是淡出、滑动、缩放分开计时。
3. **能打断。** 凡是用户能反悔的都用弹簧，中途反向不会跳。
4. **报告状态的不过冲。** 开关、进度、面板高度、数值落地不能回弹，回弹等于短暂显示了一个不真实的状态。回弹只留给庆祝时刻。
5. **退出比进入快。** 进入约 250–400 ms，退出约 150–250 ms。
6. **只动 transform 和 opacity**，加短暂轻微的模糊。尺寸变化本身就是信息时，才用弹簧动尺寸。
7. **不跳尺寸。** 内容变化时要么动画过渡尺寸，要么预留空间。
8. **一页最多一个编排好的入场。** 不做每段滚动都浮现，不做常驻循环（实时状态除外）。
9. **数字滚动**用 `.contentTransition(.numericText())` 和等宽数字。
10. **按下 0.97**：除了会弹出菜单的触发元素，它们用颜色反馈。
11. **反馈要即时**：点击 100 ms 内必须有视觉或触感回应。
12. **减少动态效果**：每个动效都有降级方案，保留终态、焦点和反馈，去掉位移、循环、视差和自动播放。

### 6.2 动效 Token（SwiftUI 实现，全 App 只用这些）

| Token | SwiftUI | 用途 |
|---|---|---|
| `press` | `.spring(duration: 0.2, bounce: 0)` | 按下、开关、小指示 |
| `snappy` | `.snappy(duration: 0.26, extraBounce: 0.04)` | 图标切换、选中高亮 |
| `smooth` | `.smooth(duration: 0.35)`（bounce 0） | 面板、高度变化、进度、布局移动 |
| `morph` | `.spring(duration: 0.42, bounce: 0.12)` | 共享元素、形变（底栏展开、卡片进详情） |
| `enter` | `.timingCurve(0.16, 1, 0.3, 1, duration: 0.3)` | 进入 |
| `exit` | `.timingCurve(0.7, 0, 0.84, 0, duration: 0.18)` | 退出 |
| `celebrate` | `.spring(duration: 0.5, bounce: 0.35)` | 只用于庆祝：勋章、通关、彩纸 |
| `stagger.item` | 每项 0.035 s，总计不超过 0.4 s | 列表入场 |
| `stagger.char` | 每字 0.016 s | 故事标题逐字 |
| `scale.press` | 0.97 | 按下 |
| `scale.modal` | 0.96 | 居中弹窗进出 |
| `blur.subtle / soft / text` | 2 / 4 / 8 | 内容交叉切换 |
| `distance.micro / base / medium` | 4 / 8 / 12 | 文字切换、页面滑动、文字浮现 |

现状：`CYMotion` 与 `NativeR2/Motion` 两套并存，另有约 274 处手写曲线、约 40 种时长。
目标：合并为一套 `CYMotion`；检查脚本禁止页面里出现 `.spring(` / `.easeOut(` / 时长数字。

### 6.3 动效模式目录：我们的场景 × 参考 × 实现

| 场景 | 模式（参考来源） | SwiftUI 实现 | Token |
|---|---|---|---|
| 卡片进详情 | Card to article（uiarc）/ zoom | `.navigationTransition(.zoom(sourceID:in:))` + `.matchedTransitionSource` | morph |
| 底栏头像展开 | Expandable tab bar（appllama）/ Glass tab bar（uiarc） | `GlassEffectContainer` + `glassEffectID` + `withAnimation(.morph)` | morph |
| 筛选、分段选中 | Tabs sliding（transitions）/ Chip group（uiarc） | `matchedGeometryEffect` 高亮 | snappy |
| 半屏弹层 | 系统 sheet | `.presentationDetents`，系统动效 | 系统 |
| 叠层 | Sheet stack（uiarc） | 系统 sheet 叠加 | 系统 |
| 主按钮提交 | Confirm morph / Celebrate button（uiarc） | 按钮原地：文字 → 加载圈 → ✓「已完成」，用 `.contentTransition(.symbolEffect(.replace))` | press → smooth |
| 删除 | Confirm morph、Hold to confirm（uiarc）、Undo toast | 可撤销的直接删，行收起，弹撤销提示；不可撤销的长按确认 | smooth / exit |
| 成功 ✓ | Success check（transitions） | SF Symbol `checkmark.circle` 加 `.symbolEffect(.bounce)`，配 `.sensoryFeedback(.success)` | celebrate |
| 答错 | Error state shake（transitions） | `KeyframeAnimator` 横向抖动 8 / 6 / 4，红字说明，配 `.sensoryFeedback(.error)` | — |
| 数字变化（积分、名次、公里） | Number pop-in / Spinning counter / Animated counter | `.contentTransition(.numericText(value:))`；里程碑用滚轮 | smooth；里程碑 celebrate |
| 文字状态切换（发送中 → 已发送） | Text states swap（transitions）/ Text morph（uiarc） | `.contentTransition(.interpolate)` 加 4 pt 位移与 2 pt 模糊 | snappy |
| 图标切换（播放 / 暂停、复制 / ✓） | Icon swap / Icon morph | `.contentTransition(.symbolEffect(.replace))` | snappy |
| 加载 → 内容 | Skeleton reveal / Skeleton morph | 骨架到内容交叉模糊（2 pt） | smooth |
| 进行中文字（定位中、同步中） | Shimmer text / Thinking states | 文字上扫过一道光（线性，循环），完成后切换文字 | linear |
| 轻提示 | Toast / Toast stack / Immerse toast（灵动岛长出） | 从顶部灵动岛区域长出的胶囊，进入慢、退出快，可撤销 | enter / exit |
| 列表重排（站点、任务） | To-do reorder（transitions）/ Reorderable list | 原生 `onMove`，拖动时其他行让位 | smooth |
| 左滑操作 | Swipe actions | 原生 `.swipeActions` | 系统 |
| 长按菜单 | Glass menu（uiarc） | 原生 `.contextMenu(menuItems:preview:)` | 系统 |
| 展开收起 | Accordion / Expandable text | `DisclosureGroup` 或高度弹簧，箭头翻转 | smooth |
| 站点清单 | Onboarding checklist（dev_ya）/ Agent plan | 进度环加已完成可折叠，完成一项时环推进、行划掉 | smooth |
| 队伍集合 | Invite（ashdesignin）/ Presence stack / Delivery tracker | 邀请卡展开成小地图；队友头像入场；到达时间数字滚动 | morph / smooth |
| 地图钉子 | Places Map & Pins（rybinandy） | `Map` + `Annotation` 照片钉；点击后地点卡从钉子放大弹出 | morph |
| 漫游迷雾 | — | 走过的区域迷雾以径向消散露出，用遮罩动画 | smooth |
| 到达站点 | Edge glow（insporadesign） | 屏幕边缘柔光一圈加触感，颜色取路线外观 | celebrate |
| 通关、结算 | Celebrate button / Activity rings | 屏幕边缘光，数字滚动，勋章 3D 落入 | celebrate |
| 勋章、通行证 | Holo card / danywander 勋章 | 可拖动 3D 翻转（`rotation3DEffect`）加高光随角度变化 | 手势驱动 |
| 票夹 | Wallet stack（uiarc） | 票层叠，拿起一张看详情 | morph |
| 线索、提示（防剧透） | Spoiler dust（uiarc） | 提示内容上覆粒子尘，点按吹开 | — |
| 旁白播放 | Now playing（uiarc） | 迷你播放条形变为完整播放器 | morph |
| 分享、邀请 | Share sheet（uiarc / eliakuratli） | 复制按钮原地出 ✓；选人后按钮文字变为「发送给 N 人」；发送中 → 已发送 → 撤销 | snappy |
| 下拉刷新、断网 | 60fps no internet | 原生 `.refreshable`；断网页一个会动的小插图 | — |
| 引导 | Gesture onboarding（uiarc）/ trpfsu onboarding | 每页一个手势示范，文字逐行浮现（每行 0.08 s） | enter |

### 6.4 主题内的动效签名（与小程序同一套）

| 外观 | 转场（章节、进入游戏） | 文字动效 | 弹层出现 |
|---|---|---|---|
| 星尘 | 光圈收拢再展开 | 聚拢、浮起、微光 | 玻璃从中心放大，模糊由 8 到 0 |
| 纸本 | 翻页（Page curl） | 打字、墨迹晕开、下落 | 纸从下方滑入并带轻微旋转，落定时卷角回弹 |
| 末世 | 风刮过 | 风吹字、信号、雾 | 金属板从边缘滑入，落定时有一次轻微「咔」的触感 |
| 夜城 | 电流闪 | 解码、霓虹、扫描线 | 切角面板扫描出现 |

这些是苹果没有的，统一放在设计系统的主题层，页面不各自实现。

### 6.5 触感（Haptics）

| 时刻 | `.sensoryFeedback` |
|---|---|
| 选中、切换 | `.selection` |
| 主按钮按下 | `.impact(weight: .light)` |
| 成功、到达、完成 | `.success` |
| 答错、失败 | `.error` |
| 警告（即将删除） | `.warning` |
| 拖动吸附、滑块刻度 | `.alignment` / `.increase` |
| 勋章落下 | `.impact(weight: .heavy)` |

### 6.6 减少动态效果
- 读取 `@Environment(\.accessibilityReduceMotion)`。设计系统里的每个动效 token 自带降级：位移和缩放变为淡入淡出，循环停止，数字直接跳到终值，面板直接全高出现。
- 主题转场在减少动态效果时改为 0.2 s 交叉淡化。

---

## 7. 手势

| 手势 | 行为 |
|---|---|
| 左边缘右滑 | 返回（导航栈） |
| 下滑 | 关闭弹层；全屏页也可下滑关闭，游玩页除外（防误触） |
| 点按 | 卡片进详情（缩放），100 ms 内有反馈 |
| 长按 | 预览菜单（`.contextMenu` 带预览） |
| 左滑行 | 操作（删除、置顶） |
| 下拉 | 刷新 |
| 双指 | 地图、照片缩放 |
| 拖动 | 重排、勋章 3D 翻转、弹层高度 |
| 点头像 | 展开底栏三个选项 |

写操作才要登录。可撤销的直接做并给「撤销」；不可撤销的确认或长按。

---

## 8. 两个世界

| | 外壳（玩家端） | 主题游玩 | 商家端 |
|---|---|---|---|
| 底色 | 永远深色 | 路线外观 | 永远浅色 |
| 颜色来源 | 照片、勋章、数据 | 外观五档色 | 照片、数据 |
| 材质 | 原生玻璃 | 玻璃、纸、金属、霓虹 | 原生材质 |
| 弹层 | 原生半屏玻璃 | 外观弹层、无描边 | 原生半屏（浅） |
| 动效 | 第 6.2 节 token | 加第 6.4 节主题签名 | 第 6.2 节 token |

结算、排行、评价、分享、通行证、票夹、收集册在主题之外，纯黑白灰。

---

## 9. 差距分析：参考网站 vs 我们的 App

### 9.1 与 uiarc.dev（Arc UI）对比

| 维度 | Arc 的做法 | 我们现在 | 差距与动作 |
|---|---|---|---|
| 设计基调 | 安静、中性；性格由字、间距和一个精心设计的交互来体现 | 页面风格不一，部分玩家页是浅色 | G11 设计系统统一；玩家端强制深色 |
| Token | 语义色 token，没有原始色值 | 已有 CYDS.Tone，但页面里仍有大量手写颜色 | 检查脚本加基线，逐页清零 |
| 动效 token | 三种弹簧（snappy、smooth、morph）、四种缓动、时长档、错峰、模糊档，一处定义 | `CYMotion` 与 `NativeR2/Motion` 两套；约 274 处手写曲线；约 40 种时长 | 合并为第 6.2 节一套；禁止页面内手写 |
| 动效规则 | 一个动作一段连续运动；状态不过冲；退出更快；一页最多一个入场；保持元素挂载 | 部分页面分段动画、过冲回弹、多处入场 | 按第 6.1 节逐页审查 |
| 形变组件 | Confirm morph、Action morph、Morph select、Expanding search、Now playing、Card to article | 主按钮提交后多为另弹提示；卡片进详情是普通推入（缩放转场仅 2 处） | 主按钮原地变化；卡片进详情全部用缩放 |
| 玻璃组件 | Glass tab bar、Glass menu、Glass segmented、Glass card | 原生玻璃只在 1 处使用 | 底栏、圆钮、地图控件全换原生玻璃 |
| 弹层 | Bottom sheet、Sheet stack，可拖动关闭、叠层有纵深 | 约 10 套自写弹层组件 | 统一到系统 sheet，删掉自写弹层 |
| 数字 | Animated counter、Slot text、Metric ticker，等宽数字 | 67 个文件已用 numericText，较好 | 补齐积分、名次、公里、倒计时 |
| 状态 | Skeleton morph、Text shimmer、Morph loader | 骨架多为硬切 | 骨架到内容交叉模糊；进行中用扫光 |
| 庆祝 | Celebrate button、Activity rings、Holo card | 有勋章与庆祝组件，但不统一 | 庆祝只在第 6.3 节列出的时刻出现 |
| 减少动态效果 | 每个动画都有降级分支 | 122 个文件有检查，但不是全部 | 由 token 自带降级，页面不用再写 |

### 9.2 与 transitions.dev 对比

| 维度 | transitions.dev | 我们现在 | 差距与动作 |
|---|---|---|---|
| 范围 | 38 个常用转场，每个都有语义变量和减少动态效果的处理 | 同类场景各页自己写 | 按第 6.3 节目录在设计系统里各实现一次 |
| 时长档 | 40 / 80 / 150 / 250 / 350 / 400 / 500 ms，按用途选 | 约 40 种随手写的时长 | 映射到第 6.2 节，按用途而不是按数字 |
| 缩放档 | 弹窗 0.96、下拉 0.97、提示 0.98 | 不统一 | 采用 |
| 模糊档 | 2 / 3 / 8 px，只在交叉切换时用 | 少用 | 文字、图标、骨架切换加 2 pt 模糊 |
| 决策规则 | 先看元素类型再选转场，两个都行时选更轻的 | 无 | 写进设计系统文档与审查清单 |
| 错误抖动 | 分段抖动，边框和提示自动恢复 | 多为直接红字 | 答错、表单错统一抖动 + 红字 + 触感 |
| 头像组 | 悬停时距离衰减抬起 | 无 | 队伍头像组按下时抬起 |
| 社区组件 | Liquid Glass Sheet、Boarding Pass Check-in、Upload modal、Spinning counter | — | 登机牌式检票可用于入场码；玻璃弹层用原生 |

### 9.3 与你的视频参考对比（摘要）
- **玻璃弹层（Frida）**：iOS 26 原生 sheet 已经是这样；我们自写的弹层需要换成原生。
- **展开底栏**：还没有，G11 正在做。
- **渐进模糊卡片**：还没有，现在是黑色渐变。G11 在设计系统里实现，所有卡片统一使用。
- **地图钉子与地点卡**：漫游已有地点卡，缺「从钉子里弹出」的连续形变。
- **边缘发光、彩纸、3D 勋章**：有零散实现，需要统一到庆祝时刻。

---

## 10. 落地计划与验收

**进行中（G11 分道）**
1. 设计系统 v2：
   - 一种按钮；
   - 原生 sheet、全屏、叠层；
   - 缩放转场；
   - 原生玻璃底栏与头像形变；
   - 渐进模糊卡片；
   - 主题材质；
   - 动效 token 合并。
2. 六条页面分道：首页与票夹、游玩、小游戏、其他模式（自由探索、漫游迷雾、城市大富翁）、个人与结算、编辑器与商家。
3. 下一批：按第 6.3 节动效目录，在设计系统里逐一实现，再替换页面里的手写动效。

**验收标准（每页都要过）**
- 检查脚本为 0：页面里没有手写颜色、字号、按钮样式、弹层，也没有动画曲线和时长数字。
- 玩家页全部深色；商家页全部浅色。
- 只有一种按钮尺寸；一页最多一个主按钮。
- 弹层全部是系统 sheet、全屏或叠层；没有多余的 ×。
- 每个状态变化是一段连续运动；状态类动效不过冲；退出比进入快。
- 每个动效都有减少动态效果的降级。
- 关键时刻有触感。
- 截图与小程序逐页对照，内容一致；我先审，再给你看。

---

## 11. 小程序对应
- 同一套 token（`style/tokens.wxss`）：颜色、字号、间距，动效时长与曲线也同步一份 CSS 变量（第 6.2 节对应：`--duration-*`、`--ease-*`）。
- 弹层：cy-sheet 悬浮、四周留边、无 ×；cy-option-sheet、cy-modal、cy-toast 照第 5 节。
- 玻璃用 `backdrop-filter` 近似；渐进模糊用多层模糊叠遮罩。
- 动效用 `this.animate()` 与 CSS transition，遵守第 6.1 节原则；减少动态效果读取系统设置。
- 展开式底栏是否同步到小程序（需自定义 tabBar），需要你另外确认。

---

## 12. 参考索引

- **网站**：
  - uiarc.dev（Arc UI：动效 token、动效规则、259 个组件，llms.txt）；
  - transitions.dev（38 个转场、动效 token、社区组件）；
  - libraries.dev/waves。
- **视频与图片**：
  - 第一批（10 条）：仓库 `docs/design-ref/refs-1201/`；
  - 第二批（17 条）：仓库 `docs/design-ref/refs-1201b/`；
  - 逐条取舍见《城瘾设计语言与参考-20261201.md》第 9 节。
- **Revolut Business iOS**：`~/Downloads/Revolut Business ios Feb 2026/`（62 张）。
- **我们自己的原型**：
  - 城瘾玩家游戏原型（artifact WSLFgvKeh15JTrnszMn3VS）；
  - 弹层规范（2yxBJV1mrTE7wjBuw6yRTg）；
  - 漫游卡片落地页；
  - 设计规则页（GrkPW7GYPd56JFyZ3jcsvH）。
