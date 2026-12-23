> **总负责 12-23 17:09 更正：启动消息里「先装好 Swift 并跑通 check.sh」这句作废。云端不许用任何办法装 Swift，也不改环境设置；已经装了的，不要再用。规则用 node 按同一份考题验，标「Swift 未跑」，Swift 由组长在本机跑。**

# A4-b 地面 · 分支 dice/a4-b · 测试目录 `PetGround` · 前缀 `SRGround`
只能写：`Pet/Ground/`、`CheinUI/Checks/dice/Tests/PetGround/`。
原型：`proto/run/src/stage.js`（全部：故事的底图留在后面、地面怎么受光、那一页倒下去再立起来、脚下亮度挪到看得清为止）、`stage.css`、`skin.js`、`proto/run/site/play3d.js` 里画地面和路的部分、`proto/run/src/base.html` 里四套主题、五种配色的底（搜 `data-look`、`--ink`、`S.world`）。

做一块跟着主题和配色走的地，掷骰和宠物模式都站在上面。它不另配颜色：故事的底留在后面，地面只在上面加纹理、光和影。所以发布者新配的颜色也对得上。

**Logic/（名字照抄）**
- `struct SRGroundTone`：`static func make(look: DGLook, palette: DGPalette) -> SRGroundTone`（`sky ground ink haze` 都是 `#rrggbb`，数从原型取）、`static func make(look: DGLook, base: String, ink: String) -> SRGroundTone`（任意新配色）。
- `static func shade(under luminance: Double, dieLuminance: Double) -> Double`：骰子脚下那一摊往亮或往暗挪，直到亮度比 ≥ 1.9，哪边近往哪边。
- `struct SRGroundTexture`：按种子确定地生成每套主题的纹理数据（尘点、纸的横格和纤维、雪和车辙、湿地反光的竖条），用 `DGCamera` 摆，远处融进背景，地平线没有硬边。
- `struct SRGroundFold`：那一页放倒的过程 `func pose(at progress: Double, look: DGLook) -> (angle: Double, textOpacity: Double, dissolve: Double)`，四套主题四种倒法；0 立着、1 倒平；倒回来是同一条路。
- `struct SRGroundScroll`：宠物模式里走路时地往后退，速度和阿蓬脚步对上，不打滑。

**界面**
- `SRGroundView(look:palette:camera:scroll:light:)`，第 1 层，用 `Canvas` 加 iOS 17 着色器或 Metal 字符串，不新增 .metal 文件。静止时不重画。`SRGroundFoldModifier` 给故事那一页用（故事页由另一个组写，你只提供一个 `ViewModifier`）。
- 二十格（四主题 × 五配色）每格一个预览。城市那套地上有阿蓬的倒影：留一个插槽传图层，不直接认识阿蓬。
- 减弱动态：不倒，直接切。减弱透明：不用模糊。

**测试至少有**：二十格的天、地、字对比度（地上的字 ≥ 4.5）；`shade` 在底从全黑到全白都 ≥ 1.9；随便给的新配色也过；纹理同一种子一样、不出画；倒下和立起首尾相接；四种屏宽。
