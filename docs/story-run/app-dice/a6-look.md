> 先读 `00-共同规则.md`。云端不许用任何办法装 Swift，也不改环境设置；规则用 node 按同一份考题验，标「Swift 未跑」。
> 8 分钟内先推第一版，以后每 8～10 分钟推一次。只开草稿 PR 到 `dice/app-dice-integ`，不加标签，不启动工作流。做完就停，不建任何定时任务。
> **网页看新的这一版**：`XXsocietyee/chengyin` 分支 `dice/web-zi` 的 `proto/run/src/`（共同规则里写的 `proto/dice-run` 是旧的，只拿它的说明文件）。以跑出来最后生效的样式为准，别抄被后面规则盖掉的那条。
> App 从 `dice/app-dice-integ` 最新的提交开分支（要包含 0fb6547）。另一个代理同时在改 `Dice/Duel/` 里别的函数，只动下面点名的，别顺手整理别处。

# A6-look 加成贴着骰子下沿、一个「+N」并进去；恢复球末世的压暗 · 分支 dice/a6-look

只能写：
- `Dice/Duel/SRDuelPieces.swift` 里的 `SRDuelRow`、`SRDuelFlying`、`SRDuelFlightLayer`
- `Dice/Duel/SRDuelDirector.swift` 里的 `addBonuses`、`fly`、`taken`、`hush`、`returnPieces`，和 `resume`、`settle` 里管加成的那几句
- `Dice/Duel/SRDuelStage.swift` 里 `foot` 摆那一排的地方；`Dice/Duel/SRDuelScene.swift` 里的 `SRDuelFlightModel`；`Dice/Duel/Logic/SRDuelLayout.swift` 里管那一排的几个（`rowWidths`、`rowGap`、`rowPiece`、`flightScale`）
- `Heal/`
- 测试 `Checks/dice/Tests/Duel/SRDuelRowTests.swift`（新）、`Tests/Heal/`、`node/DuelRow.mjs`（新）、`vectors/DuelRow.json`（新）；`node/Duel.mjs`、`SRDuelLayoutTests.swift` 里旧的那一排不再成立的几条可以改

不碰：`SRDuelActions`、`SRDuelStarButton`、`throwByButton`、`held`、`burn`、`Dice/Die/`、`Dice/Win/`、`Pet/`、`DiceShared.swift`。

## 1. 那一排
网页 `dice.js`：第 90 行起的 `ord`、`bon`；`seat`；`tag`、`dock`、`put`、`pop`、`got`、`merge`、`breath`；`back`。样式 `duel.css`：`.dz__row`、`.dz__b`、`.dz__i`、`.dz__slip`、`.dz__plus`。整段读完再写。
- **合并和次序**：几颗心合成一样东西（图标一个，点数是几颗的和）；次序是心、图、线索、支线。旁白念「几颗心，加几」。服务器给的 `DGBonus` 不改，只在显示的时候合。
- **摆哪**：贴着自己那颗骰子的下沿，跟着骰子现在的位置和大小走（`seat` 那条式子），不再占底下按钮上面那一行。骰子的屏幕位置用 `director.die.onScreen`。每样一格 58 宽，图 40 × 38，底边对齐；底下写「+N」，17 号、800 重。
- **飞过去**：每样飞到骰子右上角的一个「+N」里，它一颗一颗往上加，每到一颗弹一下；到齐以后「+N」缩着钻进骰子，骰子的数才换成总数。每一拍的毫秒数照网页（`BEAT`、`later`、`tween` 里的数），四套主题四种飞法（`PATH`）App 已经有的就接着用，没有的补上。
- **会越过门槛的那一下**：先停一口气再并进去（`breath`）；不会越过的、肯定过的，各走各的时间。
- **掷出 20**：那一排直接退掉，不飞。**幸运面**：一颗没动，和现在一样。
- **再掷**：飞走的那几样原路回来（`back`）。
- 开局没有加成，那一排不出现。加成很多（六样以上）时不出屏、不压骰子和下面的按钮；375 宽也一样。
- 减弱动态：不飞，数直接换好，步骤和旁白一步不少。
- 落在幸运面、断网重来、从中间接着看（`resume`）这几条路都走一遍，别留下没收掉的「+N」。

## 2. 恢复球
`ball.js` 的 `HIGH` 和 `--high`（再到样式里找它怎么用）：末世黄 .22、红 .34、蓝 .46 是天顶压暗的浓淡，压在返回按钮和上面那排心背后。先查 App 的 `Heal/` 有没有这层，没有就照样式补上，有就改成这三个数；别的主题和配色是 0。顺带把 `ball.js` 和 App 对一遍，另外差的只列在表里，不改。

## 3. 考题
`node/DuelRow.mjs`：`--export <proto/run/src>` 从网页源码抽出合并次序、`seat`、`dock`、`put` 和各种情况的时间表，存成 `vectors/DuelRow.json`；不带参数时按你的 Swift 规则重写一遍去对。至少要有：0～8 样加成 × 肯定过、刚好过、差一点、差很远 × 375、390、440 宽。带一个能把规则改坏后变红的反例。

**交**：PR 正文第一行 STATUS；改前、网页、改后的全表；要看图才知道的单列；没跑的写没跑，没并排看过图的不许写「一样」。
