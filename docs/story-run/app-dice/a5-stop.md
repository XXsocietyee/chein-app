> **总规则没变**：先读 `00-共同规则.md`。云端不许用任何办法装 Swift；能用 node 验的用 node 验，标「Swift 未跑」。
> 做完就停，不许建任何定时任务。8 分钟内先推第一版，以后每 8～10 分钟推一次。只开草稿 PR 到 `dice/app-dice-integ`。

# A5-stop 40 格停在和网页同一刻 · 分支 dice/a5-stop
只能写：`CheinUI/Sources/L22StoryRun/Preview/StoryRunDuelParts.swift`、`Preview/StoryRunDiceParts.swift`、`CheinUI/Checks/dice/Draw/`、`CheinUI/Checks/dice/node/Stop.mjs`（新）。产品代码（`Dice/`、`Heal/`、`Feel/`、`Pet/`、`Host/`）一行不改；非改不可的写在 PR 里，说清改哪一行。

**为什么**：画图程序现在按 `StoryRunDuelCell.seconds` 等固定几秒再存图。机器一慢就停错：分点数那格三个数是 0 0 0，宠物动作、箭头浓淡、骰子转到哪都和网页不同，没法并排看。

**网页停在哪**：`checks/shots.json` 每格的 `web` 就是走法（prelude 里有 `at / st / up / zz / roll`）。例：`dice-ready` 是「进到 wait 状态，再过 700 毫秒」；`dice-points` 是「`.dz__pts` 出现，再过 2200 毫秒」。网页源码：`XXsocietyee/chengyin` 分支 `proto/dice-run` 的 `proto/run/`。

**做**：
1. 列表：40 格每格「网页的状态 + 再过多少毫秒」对到 App 的哪个状态（`SRDuelDirector.phase`、`deal?.isReady`、`askLuck`、`flights.*`、恢复球的 `game.time` …）+ 同样的毫秒数。写成一张数据表，代码照表走，不要每格一段 if。
2. 到点就把整个画面定住，不是只停导演的钟：骰子、宠物、光、地面、恢复球、箭头示范、气泡都要停在那一刻，之后重画多少次都一样。只能用现有的停法（各处已有的 `stop()`、`pause()`、`freeze`、`isPaused`）。哪一处停不住，写进 PR，说清差哪个入口，不要去改产品代码。
3. 毫秒按演出自己的钟算（导演每帧给的 dt 累加），不按墙上的钟：慢机器画得慢，演到的那一刻也要一样。确实只能按墙钟的，写明。
4. 定住以后设一个「好了」的标记，画图程序看到标记就存图，不再等 `seconds`；`seconds` 留作最长等待。`A3GScenes.Scene` 加一个 `isReady: () -> Bool`，默认按 `seconds`，不破坏现有调用。画图主程序不在仓库里，PR 里写明它要怎么改（三五行）。
5. 正式那条路（`SRRunScene` 整场，`isReal`）拿不到导演时，怎么拿到「状态到了」：优先用整场已有的回调和假服务器（`StoryRunDuelServer`）；拿不到就让这一格走 `open(...)` 那条自己拿着零件的路，但画的层必须是 `StoryRunDuelView.real`，返回栏也要在。绝不能退回 `SRDieStill`、`SRGroundPlain`、`SRWinPlain` 那几个替身。
6. `Stop.mjs`：读 `shots.json` 和 Swift 里的表，逐格核对毫秒数一致、一格不漏。

**注意**：`Checks/dice/Draw/a3-gScenes.swift` 里带 `FALLBACK` 才用替身，这条规则别动。
**交**：PR 正文第一行 STATUS；40 格对照表（网页状态、毫秒、App 状态、毫秒、能不能全定住）；没跑的就说没跑。
