# L22StoryRun：掷骰一局

规则与样子：`XXsocietyee/chengyin` 分支 `proto/dice-run` 的 `RULES.md`、`plan/App方案.md`、`proto/`。接口：同仓库 `dice/m2-contract` 的 `contract/dice-run/`。

## 代码放哪
- **纯逻辑**（规则显示、状态机、节奏、几何、排版计算、颜色表）：`StoryRunLogic/Sources/SR<组>/`，测试 `StoryRunLogic/Tests/SR<组>Tests/`。不 `import SwiftUI/UIKit/CoreMotion/Metal`，要给界面用的写 `public`。
- **界面**：本目录下 `Story/ Dice/ Pet/ Questions/ Heal/ Feel/ Card/ Skins/`。全部属于一个模块 `L22StoryRun`，`import SRCore`、`import SR<组>`。没在 Mac 上编译过，PR 里写「未编译」。

| 目录（界面 ＋ 逻辑目标） | 谁写 |
|---|---|
| `Core/` ＋ `SRCore` `SRSamples`，`Skins/` ＋ `SRSkins`，`Package.swift` | app-base |
| `Story/` ＋ `SRStory`，`Card/` ＋ `SRCard` | app-story |
| `Dice/` ＋ `SRDice`，`Pet/` ＋ `SRPet`，`Heal/` ＋ `SRHeal`，`Feel/` ＋ `SRFeel` | app-dice |
| `Questions/` ＋ `SRQuestions`（各题一个子目录） | app-questions |

公用部分要改，找 app-base，不自己改。

## 大家共用的几样（`SRCore`）
- `RunSnapshot` / `RunState`：服务器给的一局，只读，字段和合同一字不差。
- `RunAct` / `RunService` / `RunFailure`：问服务器的事。界面只发 `RunAct`，不联网。
- `PartEvent`：`done` 演完、`act` 问服务器、`feel` 震动、`pet` 让宠物做什么。
- `FeelCue`、`PetAct`、`PetCue`、`QuestionPhase`、`Look`（含 `choiceStyle`）、`Palette`、`Pet`。
- 界面收一个 `PartContext`（`Core/PartContext.swift`）：主题、配色、宠物、一局状态、减弱动态、`send`。
- `RunStore`：一局的状态，界面只读它。`await store.send(act)` 发一件事：连点只发一次，还没轮到的不发；断网后先 `reload()` 再决定。答完题、到站以后也 `reload()`。
- `RunRules`：分点上下限、建议分法、加成清单、幸运面，只拿来显示；输赢看服务器的 `DieResult`。
- `LocalRunServer(dice: [14, 12, 16])`（`SRSamples`）：假服务器，指定点数，从开局走到结局；`fail(.dropped/.lost/.conflict)` 模拟断网、回应丢了、同时改。
- `PetAct.frame(at:)`、`PetSheet`、`Pet.current(run:picked:)`：该画第几格、图在哪、这一局是谁。界面用 `Core/PetSheets/` 的 `PetSheetStore`（下载、解码、限内存）和 `PetFrame`（画一格）。
- `Samples.run("路上险胜")`（`SRSamples`）：合同里每个状态的完整回应，预览和测试都用它。

## 怎么测
```sh
cd CheinUI/Sources/L22StoryRun/StoryRunLogic
swift test --filter SRDiceTests     # 只跑自己的
swift test                          # 全部
```
云端没有 Swift，也不要去装：照写 XCTest，规则用 node 按同一份考题验，标「Swift 未跑」，由组长在本机编译并跑。

## 约定
- 点数、输赢、结局只认服务器。没开掷骰（`.off`）走现在的 `L19LivePlay`，一点不变。
- 宠物的图和名字都跟 `pet` 走，台词写 `{pet}`，不写死阿蓬。
- 右上角没有微信胶囊，也不留空。
- `StoryRunLogic/Tests/SRCoreTests/Resources/dice-run-cases.json` 和 `SRSamples/Resources/samples.json` 是合同里那两份的原样拷贝，不手改。
