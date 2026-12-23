> **总规则没变**：先读 `00-共同规则.md`。云端不许用任何办法装 Swift；规则用 node 按同一份考题验，标「Swift 未跑」；组长在 Mac 上跑测试、做类型检查、画图，报错发回来。
> **App 要和网页做到一样，一处不漏**：清单每一行都要有结果（做了 / 已有，写文件和行 / 差在哪 / 不做，写依据）。
> 做完就停。**不许给自己建定时任务、不许建「复查 PR」的任务**。8 分钟内先推第一版，以后每 8～10 分钟推一次。
> 从 `origin/dice/app-dice-integ` 最新的开始（12-23 11:20 以后的，里面已经有对掷整场、宠物模式、底座）。不启动任何工作流，不打标签，只开草稿 PR 到 `dice/app-dice-integ`。

# A3-e 骰子和较量的零件补差 · 分支 dice/a3-e · 测试放进已有的 `Tests/Die`、`Tests/Duel`
只能写：`Dice/Die/`、`Dice/Duel/`、`Checks/dice/Tests/{Die,Duel}/`、`Checks/dice/node/{Die,Duel}.mjs`、`vectors/{Die,Duel}.json`；另外只准在 `Pet/Body/SRPetController.swift` 末尾加一个函数（见 3）。`Dice/Run/` 只准改为了接新接口的那几行。
原型：`proto/run/src/dice.js`、`die.js`、`win.js`（整份读完）。清单：`清单-a3-d.md` 的 L1-001 到 L1-095。
要补的（每条都要有测试或 node 证据）：
1. `SRDieMotion.canGrab`：骰子落地还在弹（`.dropping`）时也抓得到，网页可以；「转到幸运面」在这时候叫也不能丢。改好后删掉 `SRRunKit.showLuck` 里等它停稳再转的那段。
2. `SRDieRivalController`：加挪位置的口子（地面上推过去多远、几秒，减弱动态直接到位）；结尾输了，它那颗跟着宠物推向你（win.js 的 `nudge`）。
3. 开局赢了推纸条：两段路网页是 0.35 秒和 0.27 秒，现在各约 0.5 秒。给宠物加「几秒走到」的走法 `func walk(to spot: DGGround, seconds: Double)`，`SRDuelOpening.pushPaper` 用它。
4. `SRDieController.setFace` 收换字的时长：加成一颗颗飞进去时 0.09 秒，平常 0.24 秒。
5. 拎着晃，每 46 点宠物缩一下（力度 0.18，网页 dice.js 的 flinch(.18)）。
6. 开局掷出 20 又没有加成：网页 0.18 秒就交出去，现在多等 0.08 秒。
7. 按下「出发」以后按钮马上没了；`SRDuelMachine` 收到 `dealAccepted` 要清掉「等服务器」。
8. 分点的把手：外接键盘左右键能拨，读屏照旧。
9. 网页走着量一遍 L1-011、L1-014～L1-026、L1-041～L1-066 的数字（时长、距离、力度、缓动），和 Swift 里的逐个对，不一样的改掉，写成一张「网页值 / 原来 / 现在」的表。
