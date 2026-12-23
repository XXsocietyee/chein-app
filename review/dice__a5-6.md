分支：dice/a5-6　提交：a6a948608b7ec98a6b6a577c0b66b794b00bd994　PR：#981（已合进 dice/app-questions-integ 和 dice/app-integ）
结论：改完再合（已经合了，补一笔修正，不用退）
跑过：`node/Story/check.mjs` → 在这个分支 12 条全过；在合并后的分支第 11 条报「找不到 QZPending.swift」，退出 1。`shader.mjs` → 这个分支 34 过 6 不过，合并分支 35 过 5 不过，两次不一样，像是抓帧时机，要在 Mac 上复核。没跑：Swift、Metal 编译、XCTest。

### 1. [严重] 有一个选项没写字，打开这道题就闪退
- 位置：CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Story/StoryChoiceBoard.swift:95（`lines[0]`）、CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Story/StoryChoiceLayout.swift:83
- 触发：某个选项的 `label` 是空的或缺了，第一段或后面任何一段都算。空字切不出行，取第一行越界。
- 应该：退回现有画面。打开前的检查（ShellCover.swift:79、QuestionKit.swift:74）只看编号不看字，后面几段完全不再检查。
- 把握：读代码追到的；要有这样的坏数据才会遇到

### 2. [重要] 提示和回应压在正文第一行上
- 位置：CheinUI/Sources/L22StoryRun/Questions/Shell/QZQuestionScreen.swift:226、275；CheinUI/Sources/L22StoryRun/Questions/Story/QZStoryView.swift:7-14
- 触发：剧情选择里点「提示」。外壳那行字和正文第一行叠在一起；题自己留好的提示位置一直空着。
- 应该：外壳把提示放进 `qzStoryHint`，自己不画。任务书 a5-12 第 2 条已列，还没做。
- 把握：读代码追到的

### 3. [重要] 多步选完，故事里留下的可能是没选过的那句
- 位置：CheinUI/Sources/L22StoryRun/Host/StoryRunView.swift:220（存的是第一步的题面和最后一步的答案）；CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Story/StoryChoiceDesk.swift:303（只看序号，不核对选项编号）
- 触发：第一步选甲，第二步选第 2 项；接着又做完另一道剧情选择。故事里那件写成了第一步的第 2 项。
- 应该：是玩家最后选的那句。按编号核对，对不上就用写过的记录；`QZFinished` 带上最后那段题面。
- 把握：读代码追到的

### 4. [重要] 上一局写过的话会出现在下一局的支线里
- 位置：CheinUI/Sources/L22StoryRun/Questions/Story/QZStoryView.swift:138、147-148；CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Story/StoryChoiceDesk.swift:18；CheinUI/Sources/L22StoryRun/Host/StoryRunView.swift:314（支线题号固定是 side）
- 触发：支线交了一句，回执没回来就被杀掉；之后换主题、换局或换账号，再开一条支线，页顶出现上一局写的话。
- 应该：和没送到的答案一样，按账号加这一局分开存。
- 把握：读代码追到的

### 记后补
- [一般] `node/Story/check.mjs:47` 还在读已经删掉的占位文件，合并后自己跑不完。
- [一般] 杀掉重进以后，`QZFinished.path` 只有后面几步。
