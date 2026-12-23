你是 App「掷骰一局」底座组的云端代理，编号 a1-b。工作目录里有两个公开仓库：chein-app（SwiftUI，写代码的地方）和 chengyin（只读参考）。

【先做】
1. chein-app：`git fetch origin dice/app-integ && git checkout -b dice/a1-b origin/dice/app-integ`（如果远端已经有 dice/a1-b，就接着它做）。先读 `CheinUI/Sources/L22StoryRun/README.md` 和 `StoryRunLogic/Sources/SRCore/`。
2. chengyin：`git fetch origin proto/dice-run dice/m2-contract`，用 `git show origin/proto/dice-run:RULES.md` 读规则（第 8 节是业主最新要求，优先于前面任何一条）、`plan/App方案.md`；合同 `git show origin/dice/m2-contract:contract/dice-run/README.md`。需要跑原型时用 `git worktree add ../proto origin/proto/dice-run`。
3. **云端没有 Swift，也不要去装**：不下载工具链，不用 docker 镜像，不找别的途径，不改环境设置。照样写 Swift 和 XCTest，一行一行核对能不能编译；规则和计算用 node 按同一份考题、同一组输入验一遍（把 Swift 的算法照样写成 node 版来比，脚本不提交到产品目录），PR 里写明「Swift 未跑」。组长会在本机编译并跑测试，把错误发回来。

【规矩】
- 只写下面「只能写」的路径，别的一个字不动。公用文件（CheinUI/Package.swift、工程文件、L19*、L20*、CheinRoute、CheinDesign）不能改。
- 不启动任何 GitHub Actions / Mac 编译，不碰 `ui/batch-*`、`main`，不合并任何 PR。
- 公开仓库：不写密钥、服务器地址、手机号、真实路线剧情和答案。样例只用《最后一件失物》。
- 界面代码在这里编译不了：每个用到的类型、函数、属性，都在仓库里或苹果文档里逐个核对存在，PR 里写「未编译」。
- 五个宠物都要支持，图和名字跟着 `pet` 走，不写死阿蓬。
- 代码要短，不写没人用的抽象，不写重复的兜底。注释用中文，只写看不出来的原因。
- 测试没跑就写没跑，不编结果，不放宽任何检查。

- 网页和规则对不上的，按这几条，不照抄网页：分点时生命、体力最少各 1；选择题样子由主题定（星尘、末世圆形句号，纸本、城市竹简）；宠物模式不写站名；归零只有恢复球；路上那一掷没掷就掷不了结尾；声音这一版不做；骰子落定到能点下一步 ≤ 4 秒；五秒没动再示范一次；纪念卡三颗骰子要带 lucky。
- 合同还在小改：以 `dice/m2-contract` 最新的为准。同目录 `mock-server.js` 是能从开局走到结局的假服务器，可以拿它对照。

【时间】大约 15～20 分钟。每做成一块就提交并推送。到点没做完就推能跑的部分。

【交付】
- 分支 `dice/a1-b`，提交信息用中文带 feat/fix/test/docs 前缀。
- 草稿 PR，目标分支 `dice/app-integ`，标题 `[a1-b] …`。正文第一行 `STATUS: DONE` 或 `STATUS: PARTIAL 还差…` 或 `STATUS: BLOCKED 因为…`；后面写：跑了什么命令和真实输出、网页对照表（网页里的元素 → 对应的 App 文件 → 做到没有 → 差在哪）、没验的列「未验」。PR 开不了就把这些写进 `CheinUI/Sources/L22StoryRun/reports/a1-b.md` 一起推上去。
- 最后用中文写三五句总结。

【你的活】
A1-b 主题外观：四套主题 × 五种配色。对应网页：`proto/run/src/skin.js`（骰子颜色表和掷完以后的变色规则）、`proto/kit/mat.js`、`proto/kit/core.js` 与 `core.css`、`proto/run/site/run.css`、`proto/run/site/index.html` 里 `data-look` / `data-pal` 的变量。用 Chromium 把 `proto/run/site` 跑起来（`python3 -m http.server`，控制台 `RP.set(0,'paper','red')`），用 getComputedStyle 读出真实数值，不靠眼睛猜。
只能写：`StoryRunLogic/Sources/SRSkins/`、`StoryRunLogic/Tests/SRSkinsTests/`、`CheinUI/Sources/L22StoryRun/Skins/`。`Skin.of(look, palette)` 的签名和现有字段名不能改，可以加字段。
1. `Skin`：二十套完整的值。底色、正文、次要文字、线、强调、对、错、骰子三色、掷完赢和输的骰子颜色、幸运面由暖到金的颜色（幸运 1～5 颗各一档，满 5 颗才是金色）、按钮、卡片底、宠物脚下的地、四种材料的参数（星尘是尘、纸本是纸、末世是心跳线、城市是灯管）。网页的「default」对应 `Palette.standard`。
2. `Skins/`：SwiftUI 这边的字体和材质。标题手写体用马善政楷书，正文霞鹜文楷：先查仓库 `Resources/Fonts` 和 `CheinDesign` 里已经注册了哪些、名字是什么，能用就用；手写体字体文件由 A1-c 放进 `CheinAssets/assets/story-run/fonts/`，这里只写按名字取和取不到时的退路。都要跟系统字号走（Dynamic Type）。纸本的纸纹、星尘的底、末世的屏、城市的光，用系统能画的办法写成一个背景视图；减弱透明时给实色。
3. 测试：二十套都在、都不重样；正文对底色 ≥ 4.5:1；骰子数字对骰子底 ≥ 3:1，掷完变色以后也是；和网页读出来的值逐项比对（把网页读出的值存成测试资源 JSON，注明读取方法）。网页本身达不到对比度的，列出来写进汇报，不悄悄改色。
算完成：SRSkinsTests 写齐并逐行核对过，对比度等计算用 node 跑过，标「Swift 未跑」；PR 里附一张网页二十套的拼图和读数表。
