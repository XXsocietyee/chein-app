> **总规则没变**：云端不许用任何办法装 Swift；规则用 node 按同一份考题验，标「Swift 未跑」；组长在 Mac 上跑测试、做类型检查、画图，报错发回来。
> **业主 12-23 又说了一遍：App 要和网页做到一样，一处不漏。** 旁边那份「清单」是审计组从网页源码逐条列的，每一行都要有结果。
> 做完就停。**不许给自己建定时任务、不许建「复查 PR」的任务**，占名额。
> 先推第一版（8 分钟内），以后每 8～10 分钟推一次。

# A4-d 小游戏和路尽头的东西：画面 · 分支 dice/a4-d · 测试目录 `PetPlay` · 前缀 `SRPetPlay`
只能写：`Pet/Play/`、`CheinUI/Checks/dice/Tests/PetPlay/`、`vectors/PetPlay.json`、`node/PetPlay.mjs`。清单：`清单-a4-d.md`。
原型：`proto/run/site/play3d.js` 的 `GAMES`、`legs.js`、`props.js`、`hands.js`、`kinds.js`、`hands.css`、`pet.css`。

**分工**：`dice/a4-c` 正在写宠物模式（开关、故事和宠物两面、远近、挖土、底下一排、聊天、随身的纸）和全部**规则**（`Pet/Mode/Logic/` 里的 `SRPetModeRoundsA`、`SRPetModeRoundsB`、`SRPetModeKit`、`SRPetModeThings`）。**你只画**：十四个小游戏的画面、五个动手模块（拧、按、拨、拼、对）的画面、路尽头的东西和缺的零件。
开工多做一步：`git fetch origin dice/a4-c && git merge origin/dice/a4-c`，用它的规则，不另写一套。每次推之前再 fetch 一次；它要是已经画了某一个游戏，你就跳过那一个，写在 PR 里。规则有错写进 PR，不改它的文件。

**你做**：
1. `SRPetPlayView`：给它一个小游戏的规则对象、当前宠物、主题配色、`DGCamera`，它画出来并把手势送回去；赢了、输了、再来一次的画面；赢了发一次 `deed`，给提示还是给幸运由服务器定，你只演收到的。
2. 十四个小游戏逐个照网页：东西怎么摆、怎么动、宠物怎么反应、赢输怎么演、字怎么出。`手机右上没有胶囊`，不留空。
3. 五个动手模块：四套主题四种材料，照 `hands.css` 和 `hands.js` 画，每样都有不用拖的替代操作给旁白。
4. 路尽头的东西：每一样用 Canvas 画，会动起来的那一下照 `legs.js` 的 `ON`；缺的零件照 `PN`。网页用的图片在公开的 `proto/dice-run` 里有就列进缺图表（文件名、尺寸、用在哪），先用画的占位。
5. 不用 SceneKit、RealityKit。宠物用 `SRPetController`，震动用 `DGFeelSink`。小游戏只在作者给这一站配了才有。
6. 预览：每个小游戏三张（开始、玩到一半、赢了），五个模块四套主题各一张。
东西很多：先把十四个小游戏全部能玩，再做动手模块，再做路尽头的东西。每做完一个推一次。
