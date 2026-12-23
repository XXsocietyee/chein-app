分支：dice/app-story-integ　提交：0a39fd47417a154b55ccfc444f9bdbe2de22eb74　PR：没有
结论：改完再合（第 1、2 条）
跑过：
- `git merge-tree` 试合进 app-integ → 一个文件冲突：`Story/Page/StoryPageView.swift`，其余自动合上。
- `accept.sh`：这个分支过 19、没过 1（S14 改动范围，因为带进了题目组文件和 a2-k 获准改的 L19Games、Package.swift，不算越界）、未验 1（没有 swift）；app-integ 过 18、没过 1（S19：`StoryChapterRoute` 没有预览）、未验 2。
- 故意弄错：写死宠物名、写「示例文字」会报；把 `StoryCardView` 的参数名改错、用不存在的类型名、去掉「骰子挡结尾」的规则、离开页面不停说话，**都不报**。所以这份检查全绿不等于能编译、也不等于规则对。
- 名字核对脚本：在试合出来的那一棵上，总入口对故事组各画面的参数名、顺序都对得上，跨模块用到的都是 public。
没跑：Swift 编译、XCTest、真机。
行号：Host、StoryWeave、StoryHost 按 app-integ，其余按本分支。

### 1. [严重] 合进底座以后，第二站点「到了」卡片消失，题打不开
- 位置：CheinUI/Sources/L22StoryRun/Story/Page/StoryPageView.swift:138、360；CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Stop/StoryArrival.swift:37；总入口 StoryRunView.swift:132
- 触发：前两站都写了「到站的话」。做完第 1 站，到第 2 站点「到了」：站卡收走，话出来，题不开，也没有东西可点。离开这一页再进来才恢复。
- 应该：每一站说完都自动进题。
- 证据：说话的状态机进过一次题就停在 `.entered`，再叫 `begin` 一律 `.ignored`；只有 `page.paused` 变回 false 才复位，而总入口给的是 `isCovered`，从来不给 `paused`。把状态机照抄成脚本跑：第 1 站 telling，第 2 站 ignored；补上 paused 后两站都正常。
- 改法提示：盖着的东西收走（`covered` 变 false）时也 `pacer.reset()`。总入口自带的样例没有「到站的话」，演示里看不出来，建议给样例补上。
- 把握：脚本跑出来的，加读代码

### 2. [严重] 问话送的东西和答对送的东西认混，会丢错、用错
- 位置：CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Tools/StoryToolsRead.swift:46、142-144；CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Tools/StoryToolsBag.swift:66、76-77
- 触发：同一站两件都有（合同允许）。在背包里点问话送的那件按「放下」，服务器丢掉的是答对送的那件；两件编号一样，详情总显示前面那件；只有问话那件时，放下、装进背包都发不出去；作者给的图（`img`）也不显示。
- 应该：合同第 1 节 `item`「问话送的那件另外带 `from=ask`」、第 3 节「分开认」。
- 证据：`.item(stop: stop, .drop)` 没传 `asked: true`，默认是 false；认东西只看 `stop`。能编译过，但行为是错的。
- 把握：读代码追到的

### 3. [重要] 旧主题的选项题：新画面没起来时停在坏的画面上，退不回去
- 位置：CheinUI/Sources/L19Games/L19QuestionPage.swift:450-462（没接 `failed`）
- 触发：普通主题的选择题现在也走新题面。画面 3 秒没准备好，外壳会叫 `QZQuestionHost.failed`，这里没接，默认什么都不做；返回再进还是它。
- 应该：退回原来的弹层，一定能做完（a2-k 任务书第 5 条）。接 `failed` 到 `model.questionFellBack(open)`；`barColors` 也没接，返回钮和状态栏颜色不会跟着变。
- 说明：这是底座加了口子、这边没跟上，合起来才有的。**这个分支合进去以后，没开掷骰的旧主题选项题画面就会换新**。任务书里写着是业主定的，和「旧主题进来什么都不变」有出入，请组长再确认一次。
- 把握：读代码追到的

### 4. [重要] 普通主题逐项判题：露的字和大词都丢了，分类重进同样会卡
- 位置：CheinUI/Sources/L19Games/L19QuestionPage.swift:125-132（`judge` 只取五样，没取 `peek`；`words` 也没有地方进来）
- 触发：普通主题的排序题填了大词，排错、排对都没有字；三类以上的分类题做一轮后重进，和 dice__app-integ.md 第 1 条同一个原因交不上，要连着被拒两次才退回旧画面。
- 应该：合同第 9 节，没有掷骰的局也给 `peek` 和 `words`。
- 说明：nodeId、冷却、次数用完、交不了就退回，这边的接口都设计好了，但 App 里还没有人实现 `l19Question`，现在走不到；接的时候一起补。`enabled:false` 没有被当成关掉，这一点是对的。
- 把握：读代码追到的

### 5. [重要] 没写章的骰子不会跨到下一章，结语也被数进段落
- 位置：CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Host/StoryWeave.swift:47-53
- 触发：`afterStop` 是这一章最后一站、`afterKey` 指下一章开头那段、没写 `afterChapter`；骰子贴在这一站后面，不在作者指的那段。只写 `afterLine=2`、这一章只剩一段时，也停在这一章。
- 应该：合同第 2 节，没写章「就只在这一站到下一站之间找」，可以跨到下一章开头；`afterLine` 只数正文，不数结语。写了章的情况是对的。
- 证据：照抄成脚本跑出来的；`StoryHostTests.swift:136` 把相反的行为写成了预期。
- 把握：跑出来的

### 6. [重要] 正文没读到就点「出发」，进空白页，没有返回
- 位置：总入口 StoryRunView.swift:102、126（章节是空的时候没有另一支）、:71 附近（只看掷骰状态读没读到）
- 触发：掷骰状态读到了，正文没读到。点「出发」后什么都不画。
- 应该：留在读取页，给重试和返回。
- 把握：读代码追到的

### 7. [重要] 纪念卡和分享图上没有宠物，只有名字
- 位置：CheinUI/Sources/L22StoryRun/Card/StoryCardFaces.swift:327
- 触发：走到纪念卡，任何一只宠物。
- 应该：RULES 8.4，选中的那只要上纪念卡。
- 证据：代码找 `story-run/pet/<名字>.png`，包里只有一张 `peng-still.webp`；总入口也没传 `petPicture`。
- 把握：查过文件

### 8. [重要] 读章尾时杀掉重进，直接跳到下一章开头
- 位置：CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Host/StoryHost.swift:106；CheinUI/Sources/L22StoryRun/Story/Page/StoryPageModel.swift:48-55
- 触发：做完一章最后一站，还在读后面的字、骰子也没掷，杀掉再「接着上次」。没读的几段和骰子被跳过（骰子到最后会带你回去，不会永远丢）。
- 应该：网页存的是正在读的那一章。合同同时写了回到 `chapterId`，两边不同时听谁的，要组长定。
- 把握：读代码追到的

### 9. [重要] 整段换掉的结局图也没了
- 见 dice__app-integ.md 第 5 条；`StoryHostTests.swift:158` 把错的行为写成了预期。

### 记后补
- [一般] 「先听宠物说两句」那张卡出不来：总入口只传 `onGreet`，没传 `greeting`（StoryRunView.swift:98）。
- [一般] 剧情岔路还走旧弹层：L19QuestionPage.swift:35 写着等画面合进来就删，现在已经合进来了。
- [一般] 归零后杀掉重进，撞球时顶栏是透明的（StoryPageView.swift:72、95、188）。
- [一般] 章节封面的淡出看不到：总入口在回调里立刻换屏（StoryRunView.swift:105）。
- [一般] 出发页铺了两层整屏背景，城市主题会同时放两个循环视频（StoryRunView.swift:99）。
- [一般] 「边走边听」没接上，按钮不会出现。

### 待核实
- `CheinUI/Package.swift` 逐个列了六个着色器，没有 `Questions/Story/QZStory.metal`；下次在 Mac 上编译时看剧情选择的画面有没有着色器。
- 故事页被别的页盖住再回来，宠物和震动能不能接着动，要真机看。

### 看过没有问题的
恢复球（seq、断网重试、切后台）、没掷过的结局不接不提、支线回声多条、边缘返回锁都会放开、读到哪里按账号加局分开存、减弱动态和旁白名字。没有写死宠物名字，没有样例文字进产品，没有真实路线剧情。没细看：大图、显字和提示动作的界面，主题乘配色没有画图比。
