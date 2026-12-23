你是 App「掷骰一局」底座组的云端代理，编号 a1-f。工作目录里有两个公开仓库：chein-app（SwiftUI，写代码的地方）和 chengyin（只读参考）。

【先做】
1. chein-app：`git fetch origin dice/app-integ && git checkout -b dice/a1-f origin/dice/app-integ`（如果远端已经有 dice/a1-f，就接着它做）。先读 `CheinUI/Sources/L22StoryRun/README.md` 和 `StoryRunLogic/Sources/SRCore/`。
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
- 分支 `dice/a1-f`，提交信息用中文带 feat/fix/test/docs 前缀。
- 草稿 PR，目标分支 `dice/app-integ`，标题 `[a1-f] …`。正文第一行 `STATUS: DONE` 或 `STATUS: PARTIAL 还差…` 或 `STATUS: BLOCKED 因为…`；后面写：跑了什么命令和真实输出、网页对照表（网页里的元素 → 对应的 App 文件 → 做到没有 → 差在哪）、没验的列「未验」。PR 开不了就把这些写进 `CheinUI/Sources/L22StoryRun/reports/a1-f.md` 一起推上去。
- 最后用中文写三五句总结。

【你的活】
A1-f 五个宠物素材的接入（读取这一层，不做宠物的动作和走路，那归 app-dice 组）。
只能写：`StoryRunLogic/Sources/SRCore/Pets/`、`StoryRunLogic/Tests/SRCoreTests/Pets/`、`CheinUI/Sources/L22StoryRun/Core/PetSheets/`。
对应网页：`proto/run/site/pet.js`（格子、帧数、每秒几帧、显示大小、脚底位置怎么用）。清单 `CheinAssets/assets/story-run/pets.json` 由 A1-c 出（分支 `dice/a1-c`，会先推格式；没推之前你先按网页的数起草，然后对齐它的）。
1. `SRCore/Pets/`：清单的类型和读取；给「宠物＋动作＋时间」算出该显示第几张图、第几格、画在哪（脚底对齐，换谁都不挪位）；动作切换在脚落地的那一格接，不跳；只有 `ready` 的宠物才用自己的图，没好的退回默认那只的图，名字和台词仍是它自己的；13 套里缺某一套时退到 idle，并在测试里报出来。
2. `Core/PetSheets/`：图的加载。先看 `CheinAssets/CheinAssets.swift`、`CheinImagePipeline.swift` 现有的办法，能用就用。后台解码、只留当前和下一套动作、离开就放、收到内存警告就清；同时在内存里的图 ≤ 24 MB；一局里只留选中的那只。以后别的四只可能从网上下载而不进包：留好从本地缓存文件读的口子，但这次不写下载。
3. 「这一局是谁」：有局用 `RunState.pet`，没局用玩家在「我的资产」里选的；中途换了，下一局才生效；没选过默认阿蓬。写成纯函数并测。
4. 测试：五个宠物 × 13 套动作的取格；切换 30 次后留在内存里的张数不涨（用假加载器数）；缺图、坏清单、未知宠物代号不崩。
算完成：SRCoreTests 写齐并逐行核对过；node 那一版全过，输出贴进 PR；标「Swift 未跑」。
