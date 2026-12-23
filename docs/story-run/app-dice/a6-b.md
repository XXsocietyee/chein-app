> **总负责 12-23 17:09 更正：启动消息里「先装好 Swift 并跑通 check.sh」这句作废。云端不许用任何办法装 Swift，也不改环境设置；已经装了的，不要再用。规则用 node 按同一份考题验，标「Swift 未跑」，Swift 由组长在本机跑。**

# A6-b 反馈与震动 · 分支 dice/a6-b · 测试目录 `Feel` · 前缀 `SRFeel`
只能写：`Feel/`、`CheinUI/Checks/dice/Tests/Feel/`。
原型：`proto/run/src/feel.js`（全部）；所有 `src/*.js`、`kit/*.js`、`kinds/*/kind.js` 里的 `vibrate(` 和 `SFX.cue(`（每一处都要在表里有着落）；`sfxmap.js`（只看有哪些名字）。
App 里现有的震动：`Core/HapticsService.swift`、`App/DesignSystem/CYHapticMoments.swift`、`App/CityMonopolyHapticPlayer.swift`，读开关是怎么判断的，做法接得上，不改它们。

**Logic/（名字照抄）**
- `struct SRFeelPattern { events: [(time: Double, intensity: Double, sharpness: Double, duration: Double)] }`（duration 0 是一下；大于 0 是连续）。
- `enum SRFeelTable`：`static func pattern(_ name: DGFeel, strength: Double) -> SRFeelPattern`。`DGFeel` 每个名字都要有。骰子每磕一下按力度走；幸运烧掉是一串渐弱；掉心是沉的，得到是脆的，掷出 20 最长但 ≤ 0.6 秒。轻重次序：碰 < 磕 < 落定 < 掷出 20。
- `struct SRFeelGate`：`mutating func allow(_ name: DGFeel, at: Double, enabled: Bool) -> Bool`。关掉就一下都不震；同名太密合并（骰子连磕不能糊成一片）；重要的（掉心、落定）不会被轻的挤掉。
- `struct SRFeelShape`：心、星、闪电的轮廓点和里面的点（从 `feel.js` 的 `d` 路径解析，按种子撒点），`static func make(_ stat: DGStat) -> SRFeelShape`。
- `struct SRFeelScene`：四种反馈（`lose(from:to:)`、`last`、`gain(stat, from:to:)`、`critical`）× 四套主题在时刻 t 的绘制数据；得到就是失去倒着放；时长照 `DUR`。
- `struct SRFeelStrip`：顶上那一排什么时候出来、什么时候走；只剩一颗时留着跳，直到这题做完。
- 声音这一版不做：留一个空的 `protocol SRFeelSoundSink`，名字和 `DGFeel` 一一对应，默认什么都不做。

- `gifts` 里的幸运和答对得星用同一种得到；满了（`n=0`）只跳一下，不假装加了。

**界面**
- `final class SRFeelHaptics: DGFeelSink`：Core Haptics 引擎，按需启动、闲 5 秒停、被打断能重启、机器不支持就退到 `UIImpactFeedbackGenerator`，系统或 App 里关了就完全不震。开关从外面传进来，不自己读偏好。
- `SRFeelOverlay`：一层 `Canvas`，接 `SRFeelScene`；没有动画时不重画、不挡手指。四主题 × 四反馈每格预览，能停在给定时刻（`freeze: Double?`）。
- 旁白念「生命还剩 2」「幸运 3」。减弱动态：直接变，不飞、不抖屏。

**测试至少有**：每个 `DGFeel` 都有样式；轻重次序；`burn` 渐弱；关掉零输出；密集磕碰的合并；原型里每个 `vibrate(` 出处对应到哪个名字的清单（写成测试里的表）；四主题形状点数、不出画；倒放首尾一致；只剩一颗的停留。
