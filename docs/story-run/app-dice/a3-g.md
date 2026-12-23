> **总规则没变**：先读 `00-共同规则.md`。云端不许用任何办法装 Swift；规则用 node 按同一份考题验，标「Swift 未跑」；组长在 Mac 上跑测试、做类型检查、画图，报错发回来。
> **App 要和网页做到一样，一处不漏**：清单每一行都要有结果（做了 / 已有，写文件和行 / 差在哪 / 不做，写依据）。
> 做完就停。**不许给自己建定时任务、不许建「复查 PR」的任务**。8 分钟内先推第一版，以后每 8～10 分钟推一次。
> 从 `origin/dice/app-dice-integ` 最新的开始（12-23 11:20 以后的，里面已经有对掷整场、宠物模式、底座）。不启动任何工作流，不打标签，只开草稿 PR 到 `dice/app-dice-integ`。

# A3-g 掷骰和恢复的截图入口 · 分支 dice/a3-g
审计只认模拟器截图，截图从画廊里出。现在画廊里掷骰的多数格子是「还没有」。你把它们全部接上真的界面。
只能写：`Preview/StoryRunDiceParts.swift`、新建 `Preview/StoryRunDuelParts.swift`、`Preview/StoryRunShots.swift` 里 `dice-*`、`feel-*`、`heal-*` 这些行、`checks/shots.json` 和 `checks/shots.md` 的同样这些行（三处要一致，`checks` 里有核对脚本就跑它）。`pet-*` 的格子归 a4-g，别碰。
先整份读：`L22StoryRun/README.md`、`Preview/*.swift`、`checks/shots.md`、`Dice/Run/`、`Dice/Duel/`、`Dice/Win/`、`Heal/`、`Feel/`。
做到：
1. `dice-lead` 到 `dice-offline` 每一格都站到那一步停住：用真的 `SRRunScene` 接 `LocalRunServer`（指定点数），自动演到那一刻，**停在能截图的样子**，写清要等几秒（清单里加上等待秒数）。停法用现成的开关或时钟，不在正式界面里加只为截图用的代码；非加不可的，写进汇报由组长定。
2. 网页那边同一格的走法在 `shots.json` 的 `web`，点数、加成、主题、配色、宠物要和 App 那边一样，这样两张能直接并排。
3. 每一格都收 `pet`、`look.palette`、`+still`（减弱动态）、`+ax3`（最大字号）。
4. 用到的每个类型和参数名都核对过源码，因为你编译不了；写一张核对表。

## 总负责 12-23 11:07 改的（优先于上面）
- 模拟器以后再开。现在的图由 app-base 在 Mac 上用命令行小程序画：一份场景文件，列出（文件名, 界面），几秒后存成 PNG。**接好一格就推一格，别等齐**；每推一次，在 PR 正文里把这一格标「可以画」，写上编号和要等几秒。
- 画图程序的画布 402 × 874、两倍图，上留 62、下留 34。没有显卡：Metal 和 SpriteKit 画出来是空白，网络图片也没有。所以除了画廊入口，再写一份只给画图用的文件，放 `CheinUI/Checks/dice/Draw/`（不进产品）：
  - 场景表 `Draw/<你的编号>Scenes.swift`：每一格一行，编号和 `shots.md` 一样。
  - 骰子替身：用 `SRDieGeometry` 的二十面、`SRQuat` 的姿势、`SRDieSkin` 的颜色，在 CPU 上（CoreGraphics）把朝前的面按远近画出来，数字按面的方向摆。能看出朝向、大小、颜色、哪个数朝前就够，材质和里面的光不比。
- 产品代码里不为画图加开关。替身只换最底下那一层「怎么把像素画出来」，位置、大小、角度、颜色、时间全部取自正式代码的同一份 `Logic/`，不另写一套数。报告里写清哪几层是替身。
- 先做这几格：dice-ready、dice-start-big、dice-points、dice-mid-ready、dice-mid-edge、dice-mid-ask、dice-end-ready、heal-hp、feel-lose。每格先出星尘，再出另外三套。
