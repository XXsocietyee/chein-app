> 先读 `00-共同规则.md`。云端不许用任何办法装 Swift，也不改环境设置；规则用 node 按同一份考题验，标「Swift 未跑」。
> 8 分钟内先推第一版，以后每 8～10 分钟推一次。只开草稿 PR 到 `dice/app-dice-integ`，不加标签，不启动工作流。做完就停，不建任何定时任务。
> **网页看新的这一版**：`XXsocietyee/chengyin` 分支 `dice/web-zi` 的 `proto/run/src/`（共同规则里写的 `proto/dice-run` 是旧的，只拿它的说明文件）。以跑出来最后生效的样式为准，别抄被后面规则盖掉的那条。
> App 从 `dice/app-dice-integ` 最新的提交开分支（要包含 0fb6547）。另一个代理同时在改 `Dice/Duel/` 里别的函数，只动下面点名的，别顺手整理别处。

# A6-shake 晃手机就掷；拎着停稳松手是放回去；再掷那颗按钮写清要花什么 · 分支 dice/a6-shake

只能写：
- 新文件 `Dice/Duel/SRDuelShake.swift`（读传感器）、`Dice/Duel/Logic/SRDuelShakeRule.swift`（判定，只 import Foundation）
- `Dice/Duel/SRDuelStage.swift` 里的 `SRDuelActions`、`SRDuelStarButton`、`SRDuelWaiting`，和主视图里接传感器的地方
- `Dice/Duel/SRDuelDirector.swift` 里的 `held`、`tossed`、`throwByButton`、`askAgain`、`burn`（只动星星从哪飞起），和一个新的「按方向掷」的函数
- `Dice/Die/SRDieView.swift` 的手势、`Dice/Die/Logic/SRDieHand.swift`、`SRDieController.swift`；`Dice/Die/Logic/SRDieMotion.swift` 只许加「灯被晃了一下」这一个函数
- 测试 `Checks/dice/Tests/Duel/SRDuelShakeTests.swift`（新）、`Tests/Die/` 里跟手势有关的、`node/DuelShake.mjs`（新）、`vectors/DuelShake.json`（新）；`node/Duel.mjs` 里旧按钮的几条不再成立的可以改

不碰：`SRDuelRow`、`addBonuses`、`fly`、`taken`、`returnPieces`、`Heal/`、`Dice/Win/`、`Pet/`、`DiceShared.swift`、`Host/`、着色器。

## 1. 晃手机
网页 `dice.js` 的 `SHAKE` 整段，和 `me.shake`、`me.slosh`、`me.busy`。
- 晃一下就是一掷：过了门槛以后等 60 毫秒，取这一段里同方向最大的那一下定方向和力气；往回甩的不算；掷完 700 毫秒内不再认。没到掷的力气，肚子里那盏灯跟着晃（`slosh`）。所有的数照网页。
- **方向的正负**：网页用的是米每二次方秒，在苹果手机上还把三个轴反了一次。`CMDeviceMotion.userAcceleration` 的单位是 g，正负和苹果浏览器给网页的一样，所以要乘 9.81 再反号。把这一步写成一个纯函数，考题里要有。
- 只在等你掷的时候听：拎着、正在问服务器、滚着、结算、分点数时一律不认；晃的时候阿蓬还在问你，先算听完再掷。认了以后走的是和手扔同一条路，点数仍旧由服务器定。
- 传感器只在这一场开着、App 在前台时开；离开、切后台、结束立刻停。手机没有传感器、模拟器里，照常能用手扔。仓库里 `Heal/SRHealMotion.swift` 已经有一份读法，照它的开关写，不改它。
- 外面传进来的 `shake: Int`（摇一摇加一）留着，别让一次晃动掷两次。
- 减弱动态时照样能晃。旁白那颗「掷」不变。

## 2. 拎着停稳再松手，是放回去
网页 `g.up` 里 `still1`、`back0`、`long` 那几句，和 `lay`：松手时几乎没动、离按下的地方不到 70 点、按住超过 320 毫秒，就直着落下回到手里，不算掷；其余照旧是掷。放回以后幸运那面转回来、宠物回原位、箭头再出来。只是点一下仍旧是掷。系统把手指抢走时，照现在那样自己回去。

## 3. 再掷那颗按钮
网页 `choose` 和 `duel.css` 的 `.is-ask`、`.dz__quit`、`.dz__star2`、`.dz__cost`、`.dz__star`、`.dz__no`、`.dz__to`（四颗、五颗时另有一条缩小的规则）。
- 一排两颗：左「认了」占 1 份，右「再掷」占 2.2 份，都是 76 高、圆角 26，中间隔 10。
- 「再掷」里写清代价：左边几颗实的星，一个箭头，右边同样多的空位。
- 旁白念「再掷一次，花光几颗幸运，剩 0 颗」。
- 点下去以后星星从这颗按钮里原来的位置飞向骰子（`again` 那段），别从旧位置起飞。
- 375 宽、五颗星、最大字号都不出界，不压到加成那一排。

## 4. 考题
`node/DuelShake.mjs`：`--export <proto/run/src>` 把 `hear`、`fire` 从源码里抽出来，喂进几段晃动（轻晃、一下猛的、来回甩、连着两下、正拎着时晃、抖动噪声），记下它掷没掷、方向和力气，存成 `vectors/DuelShake.json`；不带参数时按你的 Swift 规则重写一遍去对。松手的判定同样做：时长、距离、速度各取边界两侧。带一个把规则改坏后变红的反例。

**交**：PR 正文第一行 STATUS；改前、网页、改后的全表；只有真机才验得了的单列（方向正负、门槛手感、耗电）；没跑的写没跑，没并排看过图的不许写「一样」。
