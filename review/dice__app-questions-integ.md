分支：dice/app-questions-integ　提交：07038b36817d0b21d7e0aa292d8cdccce12381c1　PR：没有
结论：改完再合。产品代码现在和 dice/app-integ 完全一样，只多了验收用的测试和脚本，合进去没有冲突；下面的问题两边都有。
跑过：
- 规则对照 9 个脚本：8 个全过（竹简 48、分类 43、排序 36、外壳 20、句号 19、选字 15、选图 10、连线 7），剧情选择退出 1（见 dice__a5-6.md）。
- 着色器：竹简、选图、连线、选字全过；分类没跑完（到时限截断）。
- 新合进来的验收：`accept.sh` → 过 21、不过 1（两处写死颜色）、未到 82（要 Swift）；`layout.sh` → 版面过 8 不过 5，旁白过 22 不过 5。没跑：Swift 编译、XCTest、真机。
- 故意弄错：排序弹簧、句号进场、竹简弹簧等会报；「继续」的条件被放宽、整份回应被丢掉、选图画圈角度、两种题的宠物等待时间，都不报。

### 1. [严重] 逐项判不能用时没有退路，四种题永远交不上
- 见 dice__app-integ.md 第 2 条。外壳这一侧也没有这个能力：CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Shell/ShellCore.swift:5-11 只有判定、断网、没收三种结果，主机没法告诉它「改交整份」；连线、分类每次只交一小步，主机手里也凑不出整份。要外壳和总入口一起改。
- 同一处：没收时只念旁白，看得见的玩家不知道为什么弹回来；`DR_WAIT` 的等待秒数没有读出来。

### 2. [严重] 支线选择题答错，回执丢了又杀掉重进，多扣一颗心
- 位置：CheinUI/Sources/L22StoryRun/Host/StoryRunView.swift:38、250-252（支线的 seq 只记在内存里）；CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Shell/ShellOutbox.swift:12、17（存下来的那份没有 seq）
- 触发：支线的选择或选图答错，服务器收了，回应没回来，App 被杀；重进点「再交一次」。同一次答错扣两颗心、算两次错。
- 应该：合同第 4 节，重复的请求靠 `seq` 认；重交要用原来那个。
- 证据：用 rules.js 跑：`seq 0 → 4 颗`，重发 `seq 0 → 4 颗`，重进以后用新的 `seq 1 → 3 颗`。
- 把握：服务器一侧跑出来的，App 一侧读代码追到的

### 3. [严重] 次数用完、没做对，被演成答对，还可能给一颗星
- 位置：CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Shared/QuestionKit.swift:98（没做对也换成 `.ended`）、CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Shared/QuestionSession.swift:100-101（不算错）、CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Shell/ShellCore.swift:294-297、CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Choice/Dot/ChoiceDotDesk.swift:71、CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Image/ImageDesk.swift:51、CheinUI/Sources/L22StoryRun/Questions/Choice/Bamboo/QZChoiceBambooModel.swift:108
- 触发：选择或选图有次数上限，最后一次也答错。圆形句号和选图演成「对了」；竹简绷着抖 8 秒什么都不演。上限是一次时，宠物欢呼、给星，还告诉主机一次答对。真正的奖励仍是服务器定，没有多给。
- 应该：照答错演，不给星，再让玩家看回应、点「继续」。「剧情走到头」和「没做对就结束」要分成两个。
- 说明：组里自己的 `AcceptStateGapTests` 已经写了这条的复现，跑 Swift 就会红。
- 把握：读代码追到的

### 4. [严重] 三类以上的分类题重进后交不上；[重要] 排序的露字和大词出不来
- 见 dice__app-integ.md 第 1、4 条。露字这条另用 rules.js 把四条的全部错排跑了一遍，23 种里 App 只认 11 种，因为 `at` 只写每一截头一条。

### 5. [重要] 错过以后又做对一步，杀掉重进，又算成「一次答对」
- 位置：CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Shared/QuestionSession.swift:48-54（只看最后一次是不是错）
- 触发：连线错一次、对一次，杀掉重进做完：宠物欢呼、给星，但服务器没给幸运，两边对不上。
- 应该：看服务器的 `misses[站号]`，或拿 seq 减去认下的步数。
- 把握：读代码追到的；组里也已写了复现

### 6. [重要] 竹简答错，同一句回应写两遍，长题会压住第一句
- 位置：CheinUI/Sources/L22StoryRun/Questions/Shell/QZQuestionScreen.swift:275；CheinUI/Sources/L22StoryRun/Questions/Choice/Bamboo/QZChoiceBambooView.swift:112-127
- 触发：纸本、城市的选择题答错，服务器给了回应。应该只写在坏掉的那一句里（网页 kinds/choice/kind.js:121、131）。
- 把握：`layout.sh` 也报了这一条

### 7. [重要] 题收起来接着读故事，题的动画不停；末世的排序还会一直震
- 位置：CheinUI/Sources/L22StoryRun/Questions/Shell/QZQuestionScreen.swift:54（只是变透明）；CheinUI/Sources/L22StoryRun/Questions/Order/QZOrderModel.swift 的 `swept`（示范也发震动）；CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Shell/ShellCore.swift:190（只看题在不在，不看收没收）
- 触发：打开一道题没做完，点返回。末世主题的排序每五秒示范一次，读故事时手机就跟着震。
- 应该：收起来就暂停，不再转发震动。
- 把握：读代码追到的，耗电要真机看

### 8. [重要] 选图、选字、剧情选择起不来时不会退回现有画面
- 位置：CheinUI/Sources/L22StoryRun/Questions/Shell/QZQuestionBody.swift:29-30（这三种返回「不知道」，3 秒检查不算坏）
- 触发：底图做不出来（内存紧）。永远空白，没有退路。任务书 a5-12 第 1 条已列，还没做。
- 把握：读代码追到的

### 9. [重要] 支线剧情走到头、作者没写回应时，又念一遍上一段
- 位置：CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Shared/QuestionSide.swift:45-46；CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/Shell/ShellCore.swift:163-167
- 触发：支线剧情没写 `ok`（合同允许）。最后看到的是上一段正文，真正的最后一段看不到。
- 把握：读代码追到的

### 记后补
- [一般] 支线剧情每一段的小标题没读（QuestionSide.swift:22）。
- [一般] 杀掉重进、重交后才判错时，除选择题外看不出刚才错在哪。
- [一般] `layout.sh` 报的字太小、个别版面回应压字、分类出界和切字、排序和分类跟外壳抢着念，组里已在跟。

### 看过没有问题的
同一份重发用同一个编号和 seq；双击只算一次；逐项全对后整份没交成可以重交，杀掉重进会自动补交；分类空的类和最后一类；连线多出来的右项；选字的分隔符；选择题样子按主题分对了；连线、排序、分类都有代替拖拽的旁白操作；没有泄露答案，没有手机自己判对错。打字作答的选字（字池）后端的逐项判是收的。
