分支：dice/a1-e　提交：335360617a2a9e61c239f5ace5049b0fcc9c39a7　PR：#974
结论：可以合
跑过：自写脚本把 `checks/shots.json` 和 `Preview/StoryRunShots.swift` 逐条对 → 144 条，编号、组、名字、样例、视图全部一致，样例名都在 samples.json 里；23 个视图名在代码里都有声明，画廊里都挂上了；`git merge-tree` 合进最新 app-integ → 没有冲突。没跑：Swift 编译；网页参考图没有重截。

没有发现会出错的行为。画廊整份包在 `#if DEBUG` 里，不进正式版。PR 里大部分内容已经在 app-integ，和 app-integ 比，真正剩下的只有 shots.json 里「骰子飞回去」那一格的走法一行。

### 记后补
- PR 正文写明：54 格还没有视图，画廊里是空底和编号；`CheinUI/Package.swift`、`CheinAppRoot.swift` 还没登记，所以画廊现在打不开。这是组长要接的，不挡这个 PR。

看过：`Preview/` 全部 7 个文件、`checks/shots.json`、`checks/shots.md`。
