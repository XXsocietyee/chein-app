你是 App「掷骰一局」底座组的云端代理，编号 a1-e。工作目录里有两个公开仓库：chein-app（SwiftUI，写代码的地方）和 chengyin（只读参考）。

【先做】
1. chein-app：`git fetch origin dice/app-integ && git checkout -b dice/a1-e origin/dice/app-integ`（如果远端已经有 dice/a1-e，就接着它做）。先读 `CheinUI/Sources/L22StoryRun/README.md` 和 `StoryRunLogic/Sources/SRCore/`。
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
- 分支 `dice/a1-e`，提交信息用中文带 feat/fix/test/docs 前缀。
- 草稿 PR，目标分支 `dice/app-integ`，标题 `[a1-e] …`。正文第一行 `STATUS: DONE` 或 `STATUS: PARTIAL 还差…` 或 `STATUS: BLOCKED 因为…`；后面写：跑了什么命令和真实输出、网页对照表（网页里的元素 → 对应的 App 文件 → 做到没有 → 差在哪）、没验的列「未验」。PR 开不了就把这些写进 `CheinUI/Sources/L22StoryRun/reports/a1-e.md` 一起推上去。
- 最后用中文写三五句总结。

【你的活】
A1-e 预览入口与总验收清单（A7 的准备）。你不写产品组件，只把每一块能单独看的入口和「怎么算对」准备好，Mac 一能编译就能截图。
只能写：`CheinUI/Sources/L22StoryRun/Preview/`、`CheinUI/Sources/L22StoryRun/checks/shots.md`、`checks/shots.json`。
1. 用 Chromium 跑 `proto/run/site`（`python3 -m http.server`，390×844，2 倍），用控制台的 `RP.set` / `RP.go` / `RP.q` / `DICE.force` 走一遍：每个画面、每个状态。写出 `shots.json`：编号、归哪个组、网页怎么到这个状态、App 用哪份样例（`Samples.run("…")` 的名字）、主题、配色、宽度（375/393/402/440）、字号、减弱动态、要看什么。`shots.md` 是给人看的同一张表，外加七个走通剧本：全赢、全输、归零、断网、杀掉重进、换账号、来电话；再加旁白不看屏幕玩完一局、最大字号、减弱透明、帧数、内存、发热。
   网页里有的元素一样不能少（RULES 第 8 节第 1 条）：从 `proto/run/src/*.js`、`proto/kinds/*` 和真的跑起来的页面里数，列成「网页元素总表」，每条写明归哪个 App 组（story / dice / questions / base）。这张表是 A7 对账的底。
2. `Preview/StoryRunGallery.swift`：一个只在 DEBUG 下存在的画廊，读同一份清单（把 shots.json 里 App 需要的字段写成 Swift 常量，或当资源读），能选编号、主题、配色、宠物，直接显示那一块；还没做好的显示空底和编号，不写假画面。用 `PartContext`（`L22StoryRun/Core/PartContext.swift`）和 `Samples`。各组怎么把自己的视图挂上来，用一个简单的登记点，写在文件开头三行注释里。先看仓库里现有的截图机制（`grep -rn "launchArguments\|SnapshotHost\|CheinHost" CheinHost App tools .github/workflows/parity-shots.yml`），让画廊能用同样的启动参数直达某一格，不另造一套；要改公用文件才能接上的那一行，写进汇报，不自己改。
   界面在这里编译不了，逐个核对类型。
3. 网页参考图存成拼图（四主题一行），不进产品仓库的正式资源，放 PR 说明里或单独分支 `dice/a1-e-refs`，体积 ≤ 8 MB。
算完成：总表里每条都有主人和对应的截图编号；画廊覆盖 shots.json 里每一条。

【派出时的最新情况】
- `dice/app-integ` 已有：`Samples.run("状态名", pet: .gudu)` 换宠物；`Core/PetSheets` 的 `PetPicture` 画宠物；`run.road`、`run.judge`、`run.items` 等合同最新字段。合同状态 26 个，以 `dice/m2-contract` 的 samples.json 为准。
- 五只宠物的名字：阿蓬、豆芽、咕嘟、麻薯、绵绵。「我的资产」里有「我的伙伴」卡片和面板（`Sources/L22StoryRun/PetPick/`，pets5 组在做），清单里要有它，归 base。
- 各组分支：`dice/app-story-integ`、`dice/app-dice-integ`、`dice/app-questions-integ`，写清单时看它们已有哪些视图和名字，画廊按真名登记；还没有的写空底，不猜名字。
- 本机会用 iOS SDK 做类型检查，你这边跑不了，写「未编译」。
- 所有提交和 PR 标题都带 `[skip ci]`，草稿 PR 开到 `dice/app-integ`。
- 45 分钟内交；先把 `shots.json` 和网页元素总表推上去，再写画廊。
