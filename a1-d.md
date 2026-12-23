你是 App「掷骰一局」底座组的云端代理，编号 a1-d。工作目录里有两个公开仓库：chein-app（SwiftUI，写代码的地方）和 chengyin（只读参考）。

【先做】
1. chein-app：`git fetch origin dice/app-integ && git checkout -b dice/a1-d origin/dice/app-integ`（如果远端已经有 dice/a1-d，就接着它做）。先读 `CheinUI/Sources/L22StoryRun/README.md` 和 `StoryRunLogic/Sources/SRCore/`。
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
- 分支 `dice/a1-d`，提交信息用中文带 feat/fix/test/docs 前缀。
- 草稿 PR，目标分支 `dice/app-integ`，标题 `[a1-d] …`。正文第一行 `STATUS: DONE` 或 `STATUS: PARTIAL 还差…` 或 `STATUS: BLOCKED 因为…`；后面写：跑了什么命令和真实输出、网页对照表（网页里的元素 → 对应的 App 文件 → 做到没有 → 差在哪）、没验的列「未验」。PR 开不了就把这些写进 `CheinUI/Sources/L22StoryRun/reports/a1-d.md` 一起推上去。
- 最后用中文写三五句总结。

【你的活】
A1-d 请求、回应与一局状态。合同 `contract/dice-run/README.md` 第 1、2、4、5 节，样例 `samples.json`。
只能写：`StoryRunLogic/Sources/SRCore/Net/`、`StoryRunLogic/Tests/SRCoreTests/Net/`。`SRCore` 其余文件归 A1-a（`dice/a1-a`），你只用不改；现有类型对不上合同的，写进汇报。
1. `RunRequest`：把 `RunAct` 变成 方法＋路径＋表单参数，把回应（code、msg、errorCode、data）变成 `RunSnapshot` 或 `RunFailure`。不自己联网，留一个很小的传输协议，由 App 现有的网络层接。先看仓库里现有 `/api/play/check/` 的调用怎么写，参数风格保持一致。登录失效、非 JSON、缺 data 都要落到说得清的结果上。
2. `RunStore`：一局的状态放在这里，界面只读。同一件事在路上时不重复发；断网可以再来；`DR_CONFLICT` 只重新读 state，不自动重发；旧的 stateVersion 不能盖掉新的；答完题、到站以后重新读；换账号、换局清空；老版本字段缺失或多出字段时不崩。
3. 掷骰的一来一回写成可测的状态机：手里 → 滚着等点数 → 朝点数减速 → 落定；太久没回来，骰子回到手里，可以再扔，不算两遍；减弱动态直接出结果。时间由外面喂，不用真时钟。
4. 测试：samples.json 21 个状态逐个字段核对（和原始 JSON 反着比，不只看能解开）；连点十次只发一次；断网后重试；乱序回应；409；归零时不让掷；没开掷骰时一个请求都不发。
算完成：SRCoreTests 写齐并逐行核对过；node 那一版全过，输出贴进 PR；标「Swift 未跑」。
