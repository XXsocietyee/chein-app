> **总负责 12-23 17:09 更正：启动消息里「先装好 Swift 并跑通 check.sh」这句作废。云端不许用任何办法装 Swift，也不改环境设置；已经装了的，不要再用。规则用 node 按同一份考题验，标「Swift 未跑」，Swift 由组长在本机跑。**

# A4-a 阿蓬本体 · 分支 dice/a4-a · 测试目录 `PetBody` · 前缀 `SRPet`
只能写：`Pet/Body/`、`CheinUI/Checks/dice/Tests/PetBody/`。
原型：`proto/run/site/pet.js` 的 `CLIP`、`actor()` 和「跟在故事页右下角」、`proto/run/site/play3d.js` 里画阿蓬的部分（`raw view hop squash put petBox`、软身子 `flesh`）、`proto/run/src/dice.js` 的 `actor()`、`buddy.js`（做题时怎么来怎么走）、序列图 `proto/run/site/pet/*.webp`（一格 480×508，一行 8 格）。

**Logic/（名字照抄）**
- `struct SRPetSheet`：`static func info(_ clip: DGPetClip) -> SRPetSheet`，`frames fps pingpong columns(8) cellWidth(480) cellHeight(508)`，数照 `CLIP`；`func rect(frame: Int) -> (x: Int, y: Int, width: Int, height: Int)`。
- `struct SRPetClock`：`func frame(_ clip: DGPetClip, elapsed: Double, reduced: Bool) -> Int`；换动作 140 毫秒叠化，`func blend(elapsed:) -> Double`。一次性的动作放完停在最后一帧，由外面换回 idle。
- `struct SRPetBody`：弹簧身子（拔高、压扁、歪、跳），`mutating func step(_ dt: Double)`，和帧率无关：60、120 帧走同样时间结果差 < 2%；切到后台回来（dt 很大）不炸。
- `struct SRPetWalk`：从一处走到另一处，按方向选 `walkf walkb walkr walks walkq`（向左是翻面），脚不打滑，到了停。
- `struct SRPetCache`：同时最多留 2 张解好的图，预算 40 MB（算上叠化）；`mutating func want(_ clip:) -> (load: DGPetClip?, evict: [DGPetClip])`；收到内存警告只留正在用的。来回切 30 次总量不涨。
- `struct SRPetVisit`：做题时来访：一次答对从右边跑进来跳两下；试过才对走进来点点头；答错从底下探半个身子垂头再缩回去；同一题再错就留下，点它给提示；只剩一颗心换一句；收起来的不会自己出来。

**界面**
- `final class SRPetController: DGPetHandle`、`SRPetView`（读 `DGCamera` 摆位置和远近，脚底有影子，气泡跟着头）、`SRPetVisitView`。
- 图从 `CheinAssets` 的 `assets/story-run/pet/<pet>/<动作>.webp` 或 `.heic` 取（素材另一个组在切，可能是半尺寸；尺寸从图片本身读，不写死）；用 ImageIO 在后台降采样解码（`kCGImageSourceThumbnailMaxPixelSize`、`ShouldCacheImmediately`），裁格子用 `cropping` 或图层 `contentsRect`，**不为每一帧新建 UIImage**。图没到时画一个占位影子，不空白、不崩。查清楚 `CheinAssets` 现有的取资源写法再用。
- 动的时候才走 `CADisplayLink` / `TimelineView`，看不见就停。

`SRPetController(pet:)`、`SRPetVisitView(pet:)`。图的键是「宠物 + 动作」，换宠物时旧的全部放掉。只有阿蓬的图现在有，别的四个缺图时退到占位影子，不退成阿蓬。

**测试至少有**：五个宠物走同一张动作表；换宠物后内存归零重算；13 个动作的帧序列（含往返的）与 `CLIP` 一致；格子不越界；切换 30 次内存预算；换动作不闪（叠化两边都有图才开始）；弹簧和帧率无关；走路方向；`SRPetVisit` 五种情况；减弱动态下停在固定一帧。
