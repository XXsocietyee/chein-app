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
