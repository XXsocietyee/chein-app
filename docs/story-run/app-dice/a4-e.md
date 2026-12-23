> **总规则没变**：云端不许用任何办法装 Swift；规则用 node 按同一份考题验，标「Swift 未跑」；组长在 Mac 上跑测试、做类型检查、画图，报错发回来。
> **业主 12-23 又说了一遍：App 要和网页做到一样，一处不漏。** 旁边那份「清单」是审计组从网页源码逐条列的，每一行都要有结果。
> 做完就停。**不许给自己建定时任务、不许建「复查 PR」的任务**，占名额。
> 先推第一版（8 分钟内），以后每 8～10 分钟推一次。

# A4-e 宠物本体：按、摸、掉毛、拎、扔、睡、溜达 · 分支 dice/a4-e · 测试目录 `PetTouch` · 前缀 `SRPet`
只能写：`Pet/Body/`、`CheinUI/Checks/dice/Tests/PetTouch/`、`vectors/PetTouch.json`、`node/PetTouch.mjs`。清单：`清单-a4-e.md`。
原型：`proto/run/site/play3d.js`（41-42、92-100、126-160 行一带的 `sf`、`flesh`、`touch`、`lift`、`drop`、`puff`、闲着时的溜达和打瞌睡）、`proto/run/site/pet.js`、`proto/run/src/buddy.js`。

**组长已经写好、测过的，不要重写，先整份读完**：
- `Pet/Body/Logic/SRPetBody.swift`：`SRPetShape`（五只各自的个头、宽、毛色）、`SRPetBody`（压、摸、松手弹回、戳头肚子脚、拎、晃、落地，参数全照网页）、`SRPetMesh`（14×14 的网）、`SRPetPuffs`（掉的毛、扬的灰）。
- `Pet/Body/SRPetController.swift`：`locate press stroke release tuft poke lift held carry land`，身子软的时候用 SpriteKit 的网来画（`SRPetSoftView`），站定了换回平的。

**你做**：
1. `Pet/Body/Logic/SRPetTouch.swift`：手指从按下到抬起的状态机（纯规则）。按住 0.33 秒没动就拎起来；来回摸满 90 点进入「享受」、满 200 点掉第一撮毛、以后每 150 点一撮、满 620 点说一句；轻点按头、肚子（1 下、2～3 下、4 下以上三种反应，1.6 秒内算连点）、脚分开。**头和脚的分界用 `SRPetShape.part(at:)`，不许写死 0.74**：咕嘟、麻薯总共才到 0.76 和 0.73，写死了头就点不到。`dice/a4-c` 分支的 `Pet/Mode/Logic/SRPetModeHand.swift` 有一份可以参考，名字和事件尽量一致，组长合并时把那份换成你的。
2. 扔出去和落下来：抛物线、最远最高、落地的灰、摔重了、飞远了、站稳了各演什么；星尘里轻。
3. 闲着：五秒没人碰就自己溜达，四十秒没人碰打瞌睡，碰一下醒；说话时嘴动；看着手指。减弱动态时不溜达不晃，直接换动作。
4. `SRPetTouchView`（或修饰符）：把手势接到控制器上，一个地方接好，故事页、答题后、宠物模式都能用；和故事页的上下滚动不抢（在它身上开始的横着摸归它，竖着快划归页面，照网页怎么分）；旁白有「摸一摸」「拎起来」两个替代操作。
5. 自己从头审一遍组长写的网：`SKWarpGeometryGrid` 顶点顺序、`SKTexture(rect:in:)` 的上下方向、翻面、两张图淡入淡出、第一帧会不会闪、切后台回来、退出时有没有全放掉。有错直接改。掉的毛和身子颜色太近看不清：和网页实际画出来的比，网页是 `#ff9a3c` 加材质，说清差别，要改就改。
6. 预览：五只 × （站、按住、往右摸、往上摸、松手、点头、点肚子、连点、点脚、拎、扔、摔、睡、溜达、说话），星尘和纸本各一套。
