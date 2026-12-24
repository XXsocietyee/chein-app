# 掷骰一局：总验收清单

和 `shots.json` 是同一张表。网页怎么走到那一步（控制台脚本）在 json 的 `web` 里：先贴一次 `prelude`，再把 `L`、`P` 换成主题和配色跑那一条。App 用 `--page storyrun --state <编号> --look <主题>.<配色>` 直达；换宠物接 `+gudu`，减弱动态接 `+still`（只管收这个参数的视图，其余跟系统开关，所以减弱动态那一遍连系统开关一起开），最大字号接 `+ax3`。

- 截图 179 格：故事 51、掷骰 94、题 31、底座 3。标「只看 App」的网页没有这一步。
- 网页元素 189 条，每条都有主人和截图编号，见最后一张表。
- 没写宽度的看 393；写「四种宽」的是 375、393、402、440。「大字」加看 AX3，「减弱」加看减弱动态。
- 选择题的样子由主题定：星尘、末世是圆形句号，纸本、城市是竹简。

## 每一格都要过的

1. 右上角没有胶囊，也不留空；没有东西钻进灵动岛。
2. 能点的 ≥ 44 点；正文 ≥ 4.5 : 1，骰子数字 ≥ 3 : 1。
3. 一眼看得出现在该做的那一件事；五秒没动再示范一次。
4. 没有说明性小字，没有「示例文字」；宠物的图和名字跟着 pet 走。

## 截图：故事

| 编号 | 画面 | App 样例 | App 视图 | 主题 | 配色 | 另外看 | 看什么 |
|---|---|---|---|---|---|---|---|
| story-front | 出发画面 | 还没掷开局 | `StoryFrontView` | 全部 | 默认 | 大字 | 主题名、一句话、分钟／公里／站／年、第一站、出发、先听宠物说两句；宠物名跟着 pet |
| story-front-resume | 接着上次 | 走故事 | `StoryFrontView` | 全部 | 默认 | 大字 | 只有没走完时才多一个「接着上次」 |
| story-front-greet | 先听宠物说两句 | 还没掷开局 | 还没有 | 全部 | 默认 | 大字 | 弹层里是这一只宠物，话是写好的 |
| story-gate | 章节封面 | 走故事 | `StoryChapterGate` | 全部 | 默认 | 减弱 | 四主题四种封面；点一下直接到最后 |
| story-open | 第一章顶上 | 走故事 | `StoryPageView` | 全部 | 五种 | 四种宽、大字 | 标题、正文字体、行距、底色；右上角三个数，没有胶囊，也不留空 |
| story-image | 图片揭完 | 走故事 | `StoryImageView` | 全部 | 默认 | 减弱 | 揭开的边四主题四种；揭开就不再盖回去 |
| story-lightbox | 看大图 | 走故事 | `StoryLightbox` | 全部 | 默认 | — | 从原位放大；关掉回原位 |
| story-stop-next | 下一站的卡 | 走故事 | `StoryStopCard` | 全部 | 默认 | — | 站名、还有几米／我已到达、怎么走、要一起玩的东西 |
| story-stop-arrive | 到了，这一站的话 | 走故事 | `StoryStopTelling` | 全部 | 默认 | — | 一句句出来，点一下就不等 |
| story-stop-done | 做完的站收成记号 | 路上可以掷 | `StoryStopMark` | 全部 | 默认 | — | 小圆点在行首外面，后面是答案；选图题留那张图 |
| story-said | 写过的话回来 | 结尾可以掷 | `StoryStopMark` | 全部 | 默认 | 大字 | 同一支笔的手写体、断行、停过的墨点；读得出「你写的：……」 |
| story-die-idle | 句尾那颗骰子 | 路上可以掷 | `StoryPageView` | 全部 | 五种 | — | 跟在最后一个字后面，不另起一行，没有句号；最显眼的下一步是它 |
| story-die-won | 掷过了，点数留在字后面 | 路上险胜 | `StoryPageView` | 全部 | 默认 | — | 过了绿、没过红、幸运金，三种都要看 |
| story-mid-miss | 没掷过的那一句 | 没有幸运，没过就定了 | `StoryPageView` | 全部 | 默认 | — | 红色点数，下面多一句「没掷过」，故事照走 |
| story-side | 支线一行 | 路上险胜 | `StorySideRow` | 全部 | 默认 | 大字 | 一行字，不是方框；四主题四种线 |
| story-side-done | 支线做完 | 支线做完 | `StorySideRow` | 全部 | 默认 | 大字 | 写的话留着，后面多一段；宠物名跟着 pet |
| story-next | 一章的尽头 | 走故事 | `StoryPageView` | 全部 | 默认 | 大字、减弱 | 下一章的名字从底下升上来，停稳就进；还有站没做完就进不去 |
| story-next-blocked | 还有一站没到 | 走故事 | `StoryPageView` | 全部 | 默认 | 大字 | 提示一句，不前进 |
| story-end-die | 结局前那颗骰子 | 结尾可以掷 | `StoryPageView` | 全部 | 默认 | — | 路上那一掷没掷，就先带回去掷（和网页不同，按任务书） |
| story-end-blocked | 路上没掷，先回去掷（只看 App） | 路上可以掷 | `StoryPageView` | 全部 | 默认 | — | 结尾的骰子点不动，带回句尾那颗；网页没有这条，只看 App |
| story-whole-line | 圆满：那句话占一屏 | 圆满 | `StoryEndingView` | 全部 | 默认 | 减弱 | 当面再写一遍，快慢照当时 |
| story-whole-end | 圆满：最后几行 | 圆满 | `StoryEndingView` | 全部 | 默认 | — | 收在中间，骰子跟在末句后 |
| story-regret-line | 遗憾：没写成的一句 | 遗憾 | `StoryEndingView` | 全部 | 默认 | 减弱 | 最后几个字没写成 |
| story-regret-end | 遗憾：最后几行 | 遗憾 | `StoryEndingView` | 全部 | 默认 | — | 左对齐，越散越远 |
| story-finish | 收下纪念那一行 | 圆满 | `StoryEndingView` | 全部 | 默认 | — | 「收下最后一张签」，滑到底再滑一次才进 |
| story-card-front | 纪念卡正面 | 圆满 | `StoryCardView` | 全部 | 五种 | 四种宽、大字 | 那句话最大；三颗骰子的位置和角度；lucky 那颗金色；有这一局的宠物；一屏放下 |
| story-card-back | 纪念卡背面 | 圆满 | `StoryCardView` | 全部 | 默认 | 大字 | 地图、章名、编号；支线里写的话 |
| story-card-regret | 纪念卡：遗憾那版 | 遗憾 | `StoryCardView` | 全部 | 默认 | 大字 | 没过红、过了绿、幸运金都在一张卡上 |
| story-card-share | 分享出去的那张 | 圆满 | `StoryCardView` | 全部 | 默认 | 大字 | 就是卡的正面；App 走系统分享 |
| story-recap | 这一趟的记录 | 圆满 | `StoryToolsSheet` | 全部 | 默认 | 大字 | 分数、四格、三颗骰子（带幸运）、结局、宠物评语、成就、收藏 |
| story-bar | 顶栏 | 走故事 | `StoryBarView` | 全部 | 默认 | 大字 | 左返回；右边生命、体力、幸运；没开掷骰就空着 |
| story-bar-low | 顶栏：只剩一颗心 | 没体力了 | `StoryBarView` | 全部 | 默认 | 大字 | 只剩一颗时看得出急 |
| story-bar-gold | 顶栏：幸运满五 | 满幸运 | `StoryBarView` | 全部 | 默认 | 大字 | 满五颗才是金色，1～4 颗由暖变亮 |
| story-leave | 离开前问一句 | 走故事 | `StoryBarView` | 全部 | 默认 | 大字 | 返回、左边缘滑都问；拖题时左边缘不触发 |
| story-tools | 游玩工具 | 走故事 | 还没有 | 全部 | 默认 | 大字 | 每一行都能点开；举报入口在；分享在 |
| story-bag-items | 背包：物品 | 背包里有东西 | `StoryToolsSheet` | 全部 | 默认 | 大字 | 六格、已用几格、五件东西的立体图 |
| story-bag-empty | 背包：空的 | 走故事 | `StoryToolsSheet` | 全部 | 默认 | 大字 | 空的时候写什么 |
| story-bag-wait | 背包：待领取 | 背包里有东西 | `StoryToolsSheet` | 全部 | 默认 | 大字 | 满了放在待领取，写明效果 |
| story-bag-detail | 背包：一件东西 | 背包里有东西 | 还没有 | 全部 | 默认 | 大字 | 效果、占格、来自、丢弃、使用；纪念品只能收着 |
| story-bag-clues | 背包：线索 | 开局赢，等分点 | `StoryToolsSheet` | 全部 | 默认 | 大字 | 开局赢来的那条线索，谁给的写宠物名 |
| story-bag-tasks | 背包：任务 | 走故事 | 还没有 | 全部 | 默认 | 大字 | 已完成带答案、正在前往、还没到 |
| story-status | 我的状态 | 背包里有东西 | 还没有 | 全部 | 默认 | — | 雷达、三条、三格数字、最近四次变化 |
| story-item-got | 获得道具的小卡 | 背包里有东西 | `StoryItemNotice` | 全部 | 默认 | — | 右侧滑进来，2.6 秒后走；满了换一句；一次两件一件件来 |
| story-stamp | 盖印飞进背包 | 走故事 | 还没有 | 全部 | 默认 | — | 四主题四种收藏，盖一下、飞进背包 |
| story-hint | 要提示 | 用幸运换了提示 | `StoryToolsSheet` | 全部 | 默认 | 大字 | 一条条解锁；免费的、扣分的、用 1 点幸运的分开两个按钮；这一站现在能拿几分 |
| story-hints-list | 提示、线索、证据卡、奖励、记录、人物表 | 用幸运换了提示 | `StoryToolsSheet` | 全部 | 默认 | 大字 | 六张同样的清单都打得开，空的时候有话 |
| story-settings | 设置 | 走故事 | 还没有 | 全部 | 默认 | — | 动态效果、大字号跟系统；声音这一版不做，不放死开关 |
| story-map | 导航 | 走故事 | 还没有 | 全部 | 默认 | — | 还有几米、转弯、跟随／全段；App 用系统地图 |
| story-walk | 边走边听 | 走故事 | 还没有 | 全部 | 默认 | — | 箭头、几米、字幕、重听、下一段；声音这一版不做，只看字和箭头 |
| story-cue | 五秒没动再示范（只看 App） | 路上可以掷 | `StoryPageView` | 全部 | 默认 | 减弱 | 每个画面只示范当前那一件事，五秒一次，动了就停；网页只有恢复球和题有 |
| story-off | 没开掷骰的主题（只看 App） | 没开掷骰 | `StoryBarView` | 全部 | 默认 | — | 整页和今天一样，截图不变；画廊里右上角空着 |

## 截图：掷骰

| 编号 | 画面 | App 样例 | App 视图 | 主题 | 配色 | 另外看 | 看什么 |
|---|---|---|---|---|---|---|---|
| dice-lead | 开局第一句 | 还没掷开局 | `SRRunScene` | 全部 | 默认 | 减弱 | 两行字一个个落下来；掷出去就退。App 等 3 秒 |
| dice-ready | 等你拎 | 还没掷开局 | `SRRunScene` | 全部 | 五种 | 四种宽、减弱 | 宠物那颗亮着 11；宠物说一句；上箭头示范；五秒没动再来。App 等 3 秒 |
| dice-held | 拎在手里 | 还没掷开局 | `SRRunScene` | 全部 | 默认 | 减弱 | 跟手，越晃越亮，宠物盯着；左边缘返回关掉。App 等 4 秒 |
| dice-rolling | 在滚 | 还没掷开局 | `SRRunScene` | 全部 | 默认 | 减弱 | 点数没回来也在滚；点一下就赶到落点。App 等 4 秒 |
| dice-start-big | 开局大胜（18 对 11） | 开局赢，等分点 | `SRRunScene` | 全部 | 默认 | 减弱 | 光沿地面走过去压灭它那颗；数字变绿。App 等 10 秒 |
| dice-start-edge | 开局险胜（11 对 11） | 开局赢，等分点 | `SRRunScene` | 全部 | 默认 | 减弱 | 最后两格走得慢。App 等 10 秒 |
| dice-start-crit | 开局掷出 20 | 开局掷出 20 | `SRRunScene` | 全部 | 默认 | 减弱 | 静一口气再放开，二十道光。App 等 10 秒 |
| dice-start-lost | 开局没过（9 对 11） | 开局输，补到 6 | `SRRunScene` | 全部 | 默认 | 减弱 | 光停在半路退回去，差几格留在地上；宠物高兴；没有重掷。App 等 10 秒 |
| dice-clue | 宠物递来线索 | 开局赢，等分点 | `SRRunScene` | 全部 | 默认 | 大字、减弱 | 不情愿地推过来；「收进背包」最显眼。App 等 15 秒 |
| dice-tuck | 把线索塞回去 | 开局输，补到 6 | `SRRunScene` | 全部 | 默认 | 减弱 | 晃两下塞回屁股底下，说「先不给，路上再问我」。App 等 11 秒 |
| dice-share | 宠物分你几点 | 开局输，补到 6 | `SRRunScene` | 全部 | 默认 | 减弱 | 从它那颗飞过来，补到 6；「我分你 N 点」。App 等 11 秒 |
| dice-points | 分点数 | 开局输，补到 6 | `SRRunScene` | 全部 | 默认 | 四种宽、大字、减弱 | 点数落成横杠，两个把手，建议分法；生命、体力最少各 1；上限 5／10／5；「出发」。App 等 14 秒 |
| dice-points-gold | 分点数：幸运拖满 | 开局赢，等分点 | `SRRunScene` | 全部 | 默认 | 大字、减弱 | 骰子上 1～N 面变暖，满五颗才是金。App 等 18 秒 |
| dice-mid-fly | 骰子从字后面飞过来 | 路上可以掷 | `SRRunScene` | 全部 | 默认 | 减弱 | 故事页倒下去成了地面，四种倒法；骰子接着那个字飞进来。App 等 3 秒 |
| dice-mid-ready | 路上：加成排好 | 路上可以掷 | `SRRunScene` | 全部 | 五种 | 减弱 | 心、做成的事、线索纸条（+2）；它那颗 16；幸运面朝着你。App 等 4 秒 |
| dice-mid-bonus | 路上：加成飞进骰子 | 路上险胜 | `SRRunScene` | 全部 | 默认 | 减弱 | 一颗颗飞进去，数字跟着涨；四主题四种走法。App 等 8 秒 |
| dice-mid-leap | 路上：越过门槛的那一颗 | 路上险胜 | `SRRunScene` | 全部 | 默认 | 减弱 | 先停一口气，「等等……」，再飞。App 等 9 秒 |
| dice-mid-edge | 路上险胜 | 路上险胜 | `SRRunScene` | 全部 | 默认 | 减弱 | 落定到能点下一步 ≤ 4 秒。App 等 11 秒 |
| dice-mid-crit | 路上掷出 20 | 路上掷出 20 | `SRRunScene` | 全部 | 默认 | 减弱 | 加成收走，不用算。App 等 11 秒 |
| dice-mid-lucky | 路上落在幸运面 | 路上落在幸运面 | `SRRunScene` | 全部 | 默认 | 减弱 | 它先得意「才 2？」，停一口气，再翻成金的。App 等 11 秒 |
| dice-mid-ask | 没过，问要不要重掷 | 路上没过，问要不要重掷 | `SRRunScene` | 全部 | 默认 | 大字、减弱 | 「再掷」带着手里那几颗星，「认了」不显眼；它一步步来收骰子；没有时限。App 等 12 秒 |
| dice-burn | 幸运一次烧光 | 路上没过，问要不要重掷 | `SRRunScene` | 全部 | 默认 | 减弱 | 几颗一起扑进去，金色烧掉；加成还在。App 等 12 秒 |
| dice-reroll-won | 重掷翻盘 | 重掷翻盘 | `SRRunScene` | 全部 | 默认 | 减弱 | 加成按第一次的算。App 等 21 秒 |
| dice-reroll-lost | 重掷还是没过 | 重掷还是没过 | `SRRunScene` | 全部 | 默认 | 减弱 | 定了，不再问。App 等 21 秒 |
| dice-no-luck | 没有幸运，没过就定了 | 没有幸运，没过就定了 | `SRRunScene` | 全部 | 默认 | 减弱 | 不出现「再掷」。App 等 11 秒 |
| dice-back | 骰子飞回那个字后面 | 路上险胜 | `SRRunScene` | 全部 | 默认 | 减弱 | 页面立起来，骰子落回句尾。App 等 13 秒 |
| dice-end-ready | 结尾：等你拎 | 结尾可以掷 | `SRRunScene` | 全部 | 默认 | 减弱 | 宠物坐下来把自己那颗震亮，22；支线 +2 在里面，没有开局的线索；「这回，我可不让你」。App 等 4 秒 |
| dice-end-whole | 结尾过了 | 圆满 | `SRRunScene` | 全部 | 默认 | 减弱 | 三场里最重的一下。App 等 12 秒 |
| dice-end-regret | 结尾没过 | 遗憾 | `SRRunScene` | 全部 | 默认 | 减弱 | 光停在半路。App 等 12 秒 |
| dice-end-direct | 结尾：没有支线的加成 | 绕过骰子那一站，直接掷结尾 | `SRRunScene` | 全部 | 默认 | 减弱 | 只列服务器给的加成。App 等 4 秒 |
| dice-still | 减弱动态 | 路上没过，问要不要重掷 | `SRRunScene` | 全部 | 默认 | 只看减弱 | 直接出结果，一步不少，差几格看得清。App 等 5 秒 |
| dice-offline | 点数没回来（只看 App） | 还没掷开局 | `SRRunScene` | 全部 | 默认 | 减弱 | 断网：骰子回到手里，可以再扔，不会算两遍；网页没有服务器。App 等 8 秒 |
| feel-lose | HP 扣一点 | 走故事 | `SRFeelOverlay` | 全部 | 默认 | 减弱 | 顶上一颗实心的心加「HP 4/5」，正裂开一道；题不抖、不让开。App 等 1 秒 |
| feel-last | HP 只剩 1 | 没体力了 | `SRFeelOverlay` | 全部 | 默认 | 减弱 | 「HP 1/5」那颗跳得快；宠物换一句话。App 等 3 秒 |
| feel-luck | 一次答对得幸运 | 走故事 | `SRFeelOverlay` | 全部 | 默认 | 减弱 | 一颗星加「幸运 3/5」，胀一下、亮一下、转半圈；满了只胀一下。App 等 1 秒 |
| heal-hp | 没心了 | 没心了 | `SRHealView` | 全部 | 默认 | 减弱 | 字退下去，页面还是那页；两颗空心；「没心了。摇一摇，撞回来！」。App 等 2 秒 |
| heal-sta | 没体力了 | 没体力了 | `SRHealView` | 全部 | 默认 | 减弱 | 三格闪电；球是这主题的圆点。App 等 2 秒 |
| heal-fill | 撞满一格 | 没心了 | `SRHealView` | 全部 | 默认 | 减弱 | 四种填法；每格三下；一格格飞回顶上。App 等 6 秒 |
| heal-hand | 不会摇也能过 | 没心了 | `SRHealView` | 全部 | 默认 | 减弱 | 五秒没动提示「按住屏幕，来回晃！」；球停下宠物踢回来；平放也能玩完。App 等 7 秒 |
| heal-done | 活过来了 | 没心了 | `SRHealView` | 全部 | 默认 | 减弱 | 回到 2 颗心，接着刚才的地方走。App 等 8 秒 |
| pet-corner | 故事页角上的宠物 | 走故事 | `SRPetModeHost` | 全部 | 默认 | 减弱、五只宠物 | 滑动时走、停下来站、二十秒没动睡；头上顶着这一路的东西；五只都看；底下垫的几行字只看挡不挡；滑着走和二十秒后睡要手动看（等 5 秒） |
| pet-corner-say | 宠物说一句 | 路上可以掷 | `SRPetModeHost` | 全部 | 默认 | — | 「砸到我了！」；不说剧情、不说地点（等 4 秒） |
| pet-tuck | 收起来 | 走故事 | `SRPetModeHost` | 全部 | 默认 | — | 往右拨收起，点一下叫出来；收起后做题也不出来（等 4 秒） |
| pet-mode | 宠物模式 | 走故事 | `SRPetModeView` | 全部 | 默认 | — | 听故事／宠物模式两个标签；球、饼干、能问的话、按住说话；不写站名；AI 聊天关闭；打字、按住说话、能问的话按业主的意思没有做（等 5 秒） |
| pet-talk | 宠物模式：打字聊 | 走故事 | `SRPetModeView` | 全部 | 默认 | — | 只有写好的句子；App 没有打字聊天，这一格是戳它一下它说一句（等 7 秒） |
| pet-arrive | 宠物模式：到站 | 走故事 | `SRPetModeView` | 全部 | 默认 | — | 立着这一站的东西，缺的那块在手边；App 不写站名（和网页不同，按任务书）（等 7 秒） |
| pet-game-turn | 小游戏：摇 | 走故事 | `SRPetPlayView` | 星尘 | 默认 | — | 怎么玩靠它自己先动一下；输赢、几次看小点；赢了提示 +1 或幸运 +1；再来／回到故事；停在它自己示范的那一刻（等 5 秒） |
| pet-game-code | 小游戏：敲 | 走故事 | `SRPetPlayView` | 星尘 | 默认 | — | 怎么玩靠它自己先动一下；输赢、几次看小点；赢了提示 +1 或幸运 +1；再来／回到故事；停在它自己示范的那一刻（等 5 秒） |
| pet-game-strike | 小游戏：正点 | 走故事 | `SRPetPlayView` | 星尘 | 默认 | — | 怎么玩靠它自己先动一下；输赢、几次看小点；赢了提示 +1 或幸运 +1；再来／回到故事；停在它自己示范的那一刻（等 5 秒） |
| pet-game-toss | 小游戏：投 | 走故事 | `SRPetPlayView` | 星尘 | 默认 | — | 怎么玩靠它自己先动一下；输赢、几次看小点；赢了提示 +1 或幸运 +1；再来／回到故事；停在它自己示范的那一刻（等 5 秒） |
| pet-game-hop | 小游戏：跳 | 走故事 | `SRPetPlayView` | 星尘 | 默认 | — | 怎么玩靠它自己先动一下；输赢、几次看小点；赢了提示 +1 或幸运 +1；再来／回到故事；停在它自己示范的那一刻（等 5 秒） |
| pet-game-catch | 小游戏：接 | 走故事 | `SRPetPlayView` | 星尘 | 默认 | — | 怎么玩靠它自己先动一下；输赢、几次看小点；赢了提示 +1 或幸运 +1；再来／回到故事；停在它自己示范的那一刻（等 5 秒） |
| pet-game-hide | 小游戏：藏 | 走故事 | `SRPetPlayView` | 星尘 | 默认 | — | 怎么玩靠它自己先动一下；输赢、几次看小点；赢了提示 +1 或幸运 +1；再来／回到故事；停在它自己示范的那一刻（等 5 秒） |
| pet-game-pose | 小游戏：拍 | 走故事 | `SRPetPlayView` | 星尘 | 默认 | — | 怎么玩靠它自己先动一下；输赢、几次看小点；赢了提示 +1 或幸运 +1；再来／回到故事；停在它自己示范的那一刻（等 5 秒） |
| pet-game-fit | 小游戏：对 | 走故事 | `SRPetPlayView` | 星尘 | 默认 | — | 怎么玩靠它自己先动一下；输赢、几次看小点；赢了提示 +1 或幸运 +1；再来／回到故事；停在它自己示范的那一刻（等 6 秒） |
| pet-game-light | 小游戏：木头人 | 走故事 | `SRPetPlayView` | 星尘 | 默认 | — | 怎么玩靠它自己先动一下；输赢、几次看小点；赢了提示 +1 或幸运 +1；再来／回到故事；停在它自己示范的那一刻（等 5 秒） |
| pet-game-watch | 小游戏：数秒 | 走故事 | `SRPetPlayView` | 星尘 | 默认 | — | 怎么玩靠它自己先动一下；输赢、几次看小点；赢了提示 +1 或幸运 +1；再来／回到故事；停在它自己示范的那一刻（等 5 秒） |
| pet-game-dice | 小游戏：比大小 | 走故事 | `SRPetPlayView` | 星尘 | 默认 | — | 怎么玩靠它自己先动一下；输赢、几次看小点；赢了提示 +1 或幸运 +1；再来／回到故事；停在它自己示范的那一刻（等 5 秒） |
| pet-game-ask | 小游戏：问 | 走故事 | `SRPetPlayView` | 星尘 | 默认 | — | 只用写好的句子，AI 聊天关闭；赢了提示 +1 或幸运 +1；再来／回到故事；停在它刚开口（等 5 秒） |
| pet-stand | 没碰，站着 | 走故事 | `SRPetTouchView` | 全部 | 默认 | 五只宠物 | 脚踩在地上，影子在脚下；星尘里浮着、没有影子；五只个头不同，脚底齐（等 2 秒） |
| pet-press | 按住 150 毫秒 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 手指下面那一块往下陷，别处不动（等 3 秒） |
| pet-rub-right | 往右摸 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 肚子那一块毛跟着往右歪，头往手那边偏（等 3 秒） |
| pet-rub-up | 往上摸 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 那一块毛往上提（等 3 秒） |
| pet-rub-left | 往左摸 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 毛往左歪；摸满 90 点，闭上眼享受（等 3 秒） |
| pet-tuft | 掉毛 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 飞出一撮毛，颜色是它自己的（等 3 秒） |
| pet-rub-hold | 手停住 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 手还在身上没动，毛慢慢回正，眼睛还闭着（等 3 秒） |
| pet-release-33 | 松手 33 毫秒 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 刚松手，正往回弹（等 4 秒） |
| pet-release-100 | 松手 100 毫秒 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 弹过头，身子拉长，小跳一下（等 4 秒） |
| pet-release-200 | 松手 200 毫秒 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 在半空，欢呼（等 4 秒） |
| pet-release-still | 停稳 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 晃完了，稳稳站着（等 5 秒） |
| pet-tap-head | 点头 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 头往下一缩，说一句（等 3 秒） |
| pet-tap-belly-1 | 点肚子第 1 下 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 肚子往旁边一让，说第一句（等 3 秒） |
| pet-tap-belly-2 | 点肚子第 2 下 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 又一让；离上一句不到 0.7 秒，不抢话，气泡还是第一句（等 3 秒） |
| pet-tap-belly-3 | 点肚子第 3 下 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 跳起来躲，话换成「还来！」（等 4 秒） |
| pet-tap-belly-4 | 点肚子第 4 下 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 还在半空又被戳，再往上蹦一截；离上一句不到 0.7 秒，气泡还是第三下那句（等 5 秒） |
| pet-tap-foot | 点脚 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 痒得跳起来，影子留在地上、变小（等 3 秒） |
| pet-lift | 拎起来 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 被捏着头顶，身子垂在下面，两脚离地（等 3 秒） |
| pet-swing-right | 往右甩 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 往右走完停住，头顶被捏着，脚甩在左边（等 3 秒） |
| pet-swing-left | 往左甩 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 往左走完停住，脚甩到右边最高处（等 4 秒） |
| pet-land | 松手落地 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 轻轻落下，墩一下，扬一圈灰（等 5 秒） |
| pet-toss-1 | 扔出去 66 毫秒 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 八张连着看：往远处飞、变小、落地扬灰、说一句、自己跑回来（等 3 秒） |
| pet-toss-2 | 扔出去 0.25 秒 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 八张连着看：往远处飞、变小、落地扬灰、说一句、自己跑回来（等 3 秒） |
| pet-toss-3 | 扔出去 0.5 秒 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 八张连着看：往远处飞、变小、落地扬灰、说一句、自己跑回来（等 3 秒） |
| pet-toss-4 | 扔出去 0.8 秒 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 八张连着看：往远处飞、变小、落地扬灰、说一句、自己跑回来（等 4 秒） |
| pet-toss-5 | 扔出去 1 秒 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 八张连着看：往远处飞、变小、落地扬灰、说一句、自己跑回来（等 4 秒） |
| pet-toss-6 | 扔出去 1.6 秒 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 八张连着看：往远处飞、变小、落地扬灰、说一句、自己跑回来（等 5 秒） |
| pet-toss-7 | 扔出去 2.4 秒 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 八张连着看：往远处飞、变小、落地扬灰、说一句、自己跑回来（等 5 秒） |
| pet-toss-8 | 扔出去 3.4 秒 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 八张连着看：往远处飞、变小、落地扬灰、说一句、自己跑回来（等 6 秒） |
| pet-crash | 摔重了 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 从高处直直掉下来，摔疼了，垂着头（等 5 秒） |
| pet-sleep | 打瞌睡 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 四十秒没人碰，自己睡着；App 是真等满四十秒（等 45 秒） |
| pet-wake | 碰醒 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 手一按上来就睁眼，那一块往下陷（等 45 秒） |
| pet-wander | 溜达 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 背过身往远处走，越走越小；起步由画廊叫，不是等它随机起步（等 3 秒） |
| pet-say | 说话 | 走故事 | `SRPetTouchView` | 纸本 | 默认 | 五只宠物 | 嘴在动，五只各说各的，气泡尾巴指着头（等 3 秒） |
| pet-light | 轻：点脚以后 0.7 秒 | 走故事 | `SRPetTouchView` | 星尘、纸本 | 默认 | 五只宠物 | 同一刻：纸本已经站回地上，星尘还在半空，跳得慢落得慢（等 4 秒） |

## 截图：题

| 编号 | 画面 | App 样例 | App 视图 | 主题 | 配色 | 另外看 | 看什么 |
|---|---|---|---|---|---|---|---|
| q-image | 选图 | 走故事 | `QZQuestionScreen` | 全部 | 默认 | 四种宽、大字 | 手指绕着一张图画一圈；贴着看有放大镜；东西自己先动一下示范 |
| q-image-right | 选图：答对 | 走故事 | `QZQuestionScreen` | 全部 | 默认 | 大字、减弱 | 那一圈留在图上，一起带回故事；回复一句，「继续」最显眼；宠物跑进来接住那颗星 |
| q-image-wrong | 选图：答错 | 连线错了一对 | `QZQuestionScreen` | 全部 | 默认 | 大字、减弱 | 圈自己坏掉，那张暗下去；掉一颗心，不锁死；宠物低着头探出来 |
| q-spell | 选字 | 走故事 | `QZQuestionScreen` | 全部 | 五种 | 四种宽、大字 | 字块放进缺口，再摸一遍；画错的笔画接不上；东西自己先动一下示范 |
| q-spell-right | 选字：答对 | 走故事 | `QZQuestionScreen` | 全部 | 默认 | 大字、减弱 | 笔画亮起来，字飞回故事；回复一句，「继续」最显眼；宠物跑进来接住那颗星 |
| q-spell-wrong | 选字：答错 | 连线错了一对 | `QZQuestionScreen` | 全部 | 默认 | 大字、减弱 | 接不上的笔画抖一下，字可以拿下来；掉一颗心，不锁死；宠物低着头探出来 |
| q-order | 排序 | 走故事 | `QZQuestionScreen` | 全部 | 默认 | 四种宽、大字 | 上下拖换位，拿工具从头捋到尾，大词出来；东西自己先动一下示范 |
| q-order-right | 排序：答对 | 走故事 | `QZQuestionScreen` | 全部 | 默认 | 大字、减弱 | 大词写出来，成了答案；回复一句，「继续」最显眼；宠物跑进来接住那颗星 |
| q-order-wrong | 排序：答错 | 连线错了一对 | `QZQuestionScreen` | 全部 | 默认 | 大字、减弱 | 缝裂开，工具掉到右下角等着再捋；掉一颗心，不锁死；宠物低着头探出来 |
| q-match | 连线 | 走故事 | `QZQuestionScreen` | 全部 | 默认 | 四种宽、大字 | 右边一条推到左边的茬口，咬住长合；错的弹开；东西自己先动一下示范 |
| q-match-right | 连线：答对 | 走故事 | `QZQuestionScreen` | 全部 | 默认 | 大字、减弱 | 一圈灯／金线合上，两句接到一起；回复一句，「继续」最显眼；宠物跑进来接住那颗星 |
| q-match-wrong | 连线：答错 | 连线错了一对 | `QZQuestionScreen` | 全部 | 默认 | 大字、减弱 | 吃不住，手一松弹开；已经对的不动；掉一颗心，不锁死；宠物低着头探出来 |
| q-sorting | 分类 | 走故事 | `QZQuestionScreen` | 全部 | 默认 | 四种宽、大字 | 一笔从上划到下，再拉成两半；错的那句拽住；东西自己先动一下示范 |
| q-sorting-right | 分类：答对 | 走故事 | `QZQuestionScreen` | 全部 | 默认 | 大字、减弱 | 一拉就开，两边归位；回复一句，「继续」最显眼；宠物跑进来接住那颗星 |
| q-sorting-wrong | 分类：答错 | 连线错了一对 | `QZQuestionScreen` | 全部 | 默认 | 大字、减弱 | 拽不开的那句绷着；已经对的不动；掉一颗心，不锁死；宠物低着头探出来 |
| q-story | 剧情选择 | 走故事 | `QZQuestionScreen` | 全部 | 默认 | 四种宽、大字 | 顺着一句往右写，写到最后一个字就定；没有对错；东西自己先动一下示范 |
| q-story-right | 剧情选择：写完 | 走故事 | `QZQuestionScreen` | 全部 | 默认 | 大字、减弱 | 字一路变成手写的，下一段从句尾长出来；回复一句，「继续」最显眼；宠物走进来闻闻，不说话 |
| q-choice | 选择 · 竹简 | 走故事 | `QZQuestionScreen` | 纸本、城市 | 五种 | 四种宽、大字 | 往下、往上推，压到只剩一句再松手；东西自己先动一下示范 |
| q-choice-right | 选择 · 竹简：答对 | 走故事 | `QZQuestionScreen` | 纸本、城市 | 默认 | 大字、减弱 | 撑住，活过来；回复一句，「继续」最显眼；宠物跑进来接住那颗星 |
| q-choice-wrong | 选择 · 竹简：答错 | 连线错了一对 | `QZQuestionScreen` | 纸本、城市 | 默认 | 大字、减弱 | 被压扁弹开，坏在原地，写着它的回应；掉一颗心，不锁死；宠物低着头探出来 |
| q-choice-dot | 选择 · 圆形句号 | 走故事 | `QZQuestionScreen` | 星尘、末世 | 五种 | 四种宽、大字 | 把圆拨到最底下松手，圆胀开；东西自己先动一下示范 |
| q-choice-dot-right | 选择 · 圆形句号：答对 | 走故事 | `QZQuestionScreen` | 星尘、末世 | 默认 | 大字、减弱 | 胀破屏幕，整屏翻色排成一张海报；回复一句，「继续」最显眼；宠物跑进来接住那颗星 |
| q-choice-dot-wrong | 选择 · 圆形句号：答错 | 连线错了一对 | `QZQuestionScreen` | 星尘、末世 | 默认 | 大字、减弱 | 胀到一半瘪下去，缩成小句号，剩下的圆让开；掉一颗心，不锁死；宠物低着头探出来 |
| q-enter | 题从故事里长出来 | 走故事 | `QZShellEnterView` | 全部 | 默认 | 减弱 | 最后一句的字飞出来变成题；减弱动态时直接淡入 |
| q-hint | 题里的提示 | 用幸运换了提示 | `QZQuestionScreen` | 全部 | 默认 | 大字 | 提示在题里说一句；看过几条记着 |
| q-again | 同一题错两次 | 连线错了一对 | `QZQuestionScreen` | 全部 | 默认 | 大字 | 宠物留下来：「我闻到一条线索」，点它就给提示 |
| q-late | 试过才对 | 走故事 | `QZQuestionScreen` | 全部 | 默认 | 大字 | 不加幸运；宠物走进来点点头，换一句话 |
| q-back | 回到故事 | 走故事 | `QZQuestionScreen` | 全部 | 默认 | — | 答案缩回那一行，站收成记号；体力 -1、幸运 +1、道具一件件来 |
| q-match-step | 连线判对一对（重进）（只看 App） | 连线判对一对 | `QZQuestionScreen` | 全部 | 默认 | 大字 | 杀掉重进，已经对的还咬着；网页不存这一步 |
| q-sending | 交了，等结果（只看 App） | 走故事 | `QZQuestionScreen` | 全部 | 默认 | 大字 | 看得出在等；不能再交一次；网页当场判，没有这一步 |
| q-offline | 断网（只看 App） | 走故事 | `QZQuestionScreen` | 全部 | 默认 | 大字 | 答案还在，可以再交，不重复算、不多扣心 |

## 截图：底座

| 编号 | 画面 | App 样例 | App 视图 | 主题 | 配色 | 另外看 | 看什么 |
|---|---|---|---|---|---|---|---|
| base-pets | 五只宠物（只看 App） | 走故事 | `PetPicture` | 全部 | 默认 | 减弱、五只宠物 | 阿蓬、豆芽、咕嘟、麻薯、绵绵：脚底一样高，13 个动作；没网先画静止的阿蓬，有网自己换回 |
| base-petpick | 我的伙伴（只看 App） | 走故事 | `PetPickPanel` | 星尘 | 默认 | 大字、五只宠物 | 「我的资产」里的卡片和面板：现在是谁、换一只；这一局不变，下一局才生效 |
| base-skins | 四主题 × 五配色 | 走故事 | `SkinBackdrop` | 全部 | 五种 | — | 每一格的底、字、骰子三色和网页一样；正文 ≥ 4.5:1，骰子数字 ≥ 3:1 |

## 走通剧本

都用《最后一件失物》。点数用假服务器 `LocalRunServer(dice: [开局, 路上, 结尾])` 指定；重掷的那一次排在第一次后面。

| 剧本 | 怎么走 | 算过 |
|---|---|---|
| 1 全赢 | `[18, 14, 16]`，题全部一次答对，支线做完 | 线索、支线、圆满结局都到；纪念卡三颗骰子和服务器一致；落定到能点下一步 ≤ 4 秒 |
| 2 全输 | `[4, 3, 5, 3]`，每题先错一次；路上没过就重掷，还是没过 | 补到 6 点；没有支线；重掷后幸运为 0；遗憾结局；故事一路没卡住 |
| 3 归零 | 连错到生命 0，恢复后再走到体力 0；平放手机再来一次 | 生命回 2、体力回 3；接着刚才那道题做；次数不限，不收费 |
| 4 断网 | `fail(.dropped)`、`fail(.lost)`、`fail(.conflict)` 各用在掷骰、答题、恢复上 | 骰子回手里能再扔，点数不变；答案还在；不多扣心、不重复算；宠物先画静止图，有网自己换回 |
| 5 杀掉重进 | 在分点数、问要不要重掷、连线连了一半、结尾之前各杀一次 | 都回到那一步；已经对的还在；写过的话还在；掷过的点数不变 |
| 6 换账号 | 玩到第三站换号，再换回来 | 新号看不到上一个人的进度、写过的话、没送到的答案；换回来还在 |
| 7 来电话 | 拎着骰子时、拖着题时、恢复球时各来一次 | 骰子自己回手里；拖着的东西放回；球停住；回来能接着做；边缘返回恢复 |

## 无障碍和性能

| 项 | 怎么测 | 算过 |
|---|---|---|
| 旁白，不看屏幕玩完一局 | 打开旁白和屏幕帘，从出发走到纪念卡 | 骰子念得出点数、要够到几、过没过；分点、七种题、恢复球都有能用旁白做的办法；没有念不出名字的按钮 |
| 最大字号 | 系统字号 AX5，走一遍全赢；截图用 `+ax3` | 不截字、不压按钮、能读完一章；横杠和题还能拖 |
| 减弱动态 | 系统开关打开，走一遍全赢和全输 | 直接出结果，一步不少；示范换成不动的样子 |
| 减弱透明 | 系统开关打开，看顶栏、弹层、背景 | 换成实底，字照样看得清 |
| 帧数 | Instruments，掷骰、恢复球、竹简各 30 秒 | 120 帧机型平均 ≥ 110、不低于 60；其他 ≥ 58 |
| 内存 | 宠物动作换 30 次；三场骰子和七种题各进出 5 次 | 回到故事页后不比开始时多；宠物图解开的不超过 32 MB |
| 发热 | 连玩 20 分钟，看 `ProcessInfo.thermalState` | 不到 `.serious`；停在故事页不动时骰子和背景不再空画 |
| 数字 | 掷 1000 次，画面和服务器对 | 1000 次一致 |

## 网页元素总表

从 `proto/run/src/*.js`、`proto/kinds/*` 和真的跑起来的页面里数的。「不同」是故意和网页不一样的地方。

| 编号 | 归谁 | 元素 | 网页出处 | 截图 | 不同 |
|---|---|---|---|---|---|
| W001 | 故事 story | 出发：主题名、一句话、出发前那行字 | base.html showBrief | story-front |  |
| W002 | 故事 story | 出发：分钟、公里、站、年 | base.html showBrief | story-front |  |
| W003 | 故事 story | 出发：第一站 | base.html showBrief | story-front |  |
| W004 | 故事 story | 出发：「看路线，出发」「先听它说两句」 | base.html showBrief | story-front |  |
| W005 | 故事 story | 接着上次 | echo.js resume | story-front-resume |  |
| W006 | 故事 story | 先听宠物说两句的弹层 | base.html greet | story-front-greet | 网页放的是一只小猫，App 用这一局的宠物 |
| W007 | 故事 story | 弹层外壳：标题、正文、两个按钮、关闭 | base.html pop | story-leave、story-front-greet |  |
| W008 | 故事 story | 章节封面：四主题四种开场 | base.html chapterGate | story-gate |  |
| W009 | 故事 story | 整屏背景：星、纸、天气、夜光 | base.html World | story-open、base-skins |  |
| W010 | 故事 story | 城市：底下那条街和图的署名 | base.html World（城市） | story-front、base-skins | 用了谁的街景就照样写署名 |
| W011 | 故事 story | 章号和章名 | base.html openChapter | story-open |  |
| W012 | 故事 story | 本章要走几站的清单 | base.html chapterRoute | story-open |  |
| W013 | 故事 story | 正文一行一行出来（四种显字） | base.html .ln；四主题 @keyframes | story-open |  |
| W014 | 故事 story | 图片随手指揭开（四种边） | scroll.js | story-image |  |
| W015 | 故事 story | 图片在框里走得慢一点 | scroll.js tick | story-image |  |
| W016 | 故事 story | 看大图 | base.html lightbox | story-lightbox |  |
| W017 | 故事 story | 纸本折痕 | base.html .fold | story-image |  |
| W018 | 故事 story | 纸本：页角翘起、翻页 | base.html pcurl | story-open |  |
| W019 | 故事 story | 末世：隔着一层起雾的玻璃 | base.html showBrief | story-front |  |
| W020 | 故事 story | 站卡：站名、地址、步行几分钟 | base.html paintCard | story-stop-next |  |
| W021 | 故事 story | 站卡：还有几米／我已到达 | base.html near() | story-stop-next |  |
| W022 | 故事 story | 站卡：怎么走、地图、手记按钮 | base.html openStop | story-stop-next | App 用系统地图 |
| W023 | 故事 story | 站卡：这一站要一起玩的东西 | pet.js same | story-stop-next |  |
| W024 | 故事 story | 到了以后，这一站自己的话 | run.js playStop；core.js tell | story-stop-arrive |  |
| W025 | 故事 story | 做完的站：小圆记号（四种材料） | echo.js settle；dot.js face | story-stop-done | 「已完成」三个小字留不留由故事组长定 |
| W026 | 故事 story | 做完的站：你的答案 | echo.js answer | story-stop-done |  |
| W027 | 故事 story | 选图题留下那张图 | echo.js answer | story-stop-done |  |
| W028 | 故事 story | 写过的话回来：手写、断行、停顿 | echo.js INK | story-said |  |
| W029 | 故事 story | 句尾那颗骰子 | run.js mid | story-die-idle |  |
| W030 | 故事 story | 掷过的点数：绿、红、金 | run.js die；skin.js vars | story-die-won、story-mid-miss、story-card-regret |  |
| W031 | 故事 story | 没掷过的那一句 | run.js mid（miss） | story-mid-miss |  |
| W032 | 故事 story | 支线：一行字和箭头（四种线） | run.js side；echo.css | story-side |  |
| W033 | 故事 story | 支线做完：写的话和多出来的一段 | run.js gift | story-side-done |  |
| W034 | 故事 story | 一章尽头：下一章名字升上来 | echo.js endCard way | story-next |  |
| W035 | 故事 story | 名字自己走到下一页标题的位置 | echo.js carry | story-next |  |
| W036 | 故事 story | 还有一站没到 | run.js leaveChapter | story-next-blocked |  |
| W037 | 故事 story | 结局前那颗骰子 | echo.js endCard | story-end-die | 路上那一掷没掷就掷不了结尾，先带回去 |
| W038 | 故事 story | 结局：那句话占一屏，当面再写一遍 | echo.js epilogue | story-whole-line |  |
| W039 | 故事 story | 结局：没写成的最后几个字 | echo.js cutAt | story-regret-line |  |
| W040 | 故事 story | 结局最后几行：收在中间／越散越远 | echo.js epilogue | story-whole-end、story-regret-end |  |
| W041 | 故事 story | 收下纪念 | echo.js endCard | story-finish |  |
| W042 | 故事 story | 纪念卡：正面、图、主题名、结局名、编号日期 | base.html finale；echo.js card | story-card-front | 「示例文字」不进产品；没有胶囊；加这一局的宠物 |
| W043 | 故事 story | 纪念卡：写过的那句话最大 | echo.js card | story-card-front |  |
| W044 | 故事 story | 纪念卡：三颗骰子，位置和角度由点数定 | echo.js trio place | story-card-front、story-card-regret | 三颗都带 lucky |
| W045 | 故事 story | 纪念卡：跟手转、反光、箔 | base.html .sc | story-card-front |  |
| W046 | 故事 story | 纪念卡：背面的地图和章名 | base.html .sc__back | story-card-back |  |
| W047 | 故事 story | 纪念卡：背面支线写的话 | echo.js card | story-card-back |  |
| W048 | 故事 story | 分享出去的那张 | echo.js shareCard | story-card-share | App 走系统分享，不要二维码 |
| W049 | 故事 story | 三个按钮：分享、再走一条线、看记录 | base.html finale | story-card-front |  |
| W050 | 故事 story | 这一趟：分数、四格 | base.html recapSheet | story-recap |  |
| W051 | 故事 story | 这一趟：三颗骰子 | run.js recapSheet | story-recap | 网页这里漏了幸运金色，App 要带 |
| W052 | 故事 story | 这一趟：结局、宠物评语、成就 | base.html recapSheet | story-recap |  |
| W053 | 故事 story | 顶栏：返回、标题 | base.html storyHud | story-bar |  |
| W054 | 故事 story | 微信胶囊和系统状态栏 | base.html .cap | story-bar | App 没有胶囊，也不留空；那里放三个数 |
| W055 | 故事 story | 罗盘／雷达、还有几米 | base.html drawNav | story-map | 不进顶栏；几米写在站卡上 |
| W056 | 故事 story | 走了几站（3/8） | base.html storyHud | story-tools | 右上角让给三个数，进度收进菜单 |
| W057 | 故事 story | 背包按钮和件数 | base.html storyHud | story-item-got | 收进游玩菜单 |
| W058 | 故事 story | 角色按钮 | base.html storyHud；pet.js | pet-corner | 角上的宠物就是入口，不另放按钮 |
| W059 | 故事 story | 生命、体力、幸运三个数 | base.html statsStrip | story-bag-items、story-bar、story-bar-low、story-bar-gold | 网页放在背包里，App 放在右上角 |
| W060 | 故事 story | 离开前问一句 | base.html leaveConfirm | story-leave |  |
| W061 | 故事 story | 半屏弹层：把手、标题、关闭、往下拖 | base.html sheet | story-tools | App 用系统弹层 |
| W062 | 故事 story | 游玩工具每一行 | base.html openTools | story-tools |  |
| W063 | 故事 story | 旁白、音乐开关 | base.html audioSwitch | story-settings | 声音这一版不做，开关也不放 |
| W064 | 故事 story | 设置：动态效果、大字号 | base.html settings | story-settings | 跟系统设置走 |
| W065 | 故事 story | 背包：三格读数和收藏一行 | base.html openBag | story-bag-items |  |
| W066 | 故事 story | 背包：三个标签 | base.html openBag | story-bag-items |  |
| W067 | 故事 story | 背包：六格、已用几格 | base.html openBag | story-bag-items |  |
| W068 | 故事 story | 背包：五件东西的立体图 | base.html item3dModel | story-bag-items |  |
| W069 | 故事 story | 背包：待领取 | base.html openBag | story-bag-wait |  |
| W070 | 故事 story | 背包：空的 | base.html openBag | story-bag-empty |  |
| W071 | 故事 story | 背包：一件东西，丢弃／使用 | base.html detail | story-bag-detail |  |
| W072 | 故事 story | 背包：线索 | base.html openBag | story-bag-clues |  |
| W073 | 故事 story | 背包：任务 | base.html openBag | story-bag-tasks |  |
| W074 | 故事 story | 我的状态：雷达、三条、三格、最近变化 | base.html charCard | story-status |  |
| W075 | 故事 story | 获得道具小卡 | base.html rewardCard | story-item-got |  |
| W076 | 故事 story | 盖印／徽章／车票，飞进背包 | base.html stampIssue | story-stamp |  |
| W077 | 故事 story | 纸本顶上的印、末世的灯：走一站多一个 | base.html openChapter | story-die-won |  |
| W078 | 故事 story | 得到一个念头、伏笔揭晓 | base.html eggCard | story-item-got |  |
| W079 | 故事 story | 途中同伴说一句 | base.html near() | pet-corner-say | 由角上的宠物说，不另出气泡 |
| W080 | 故事 story | 延伸阅读 | base.html openChapter | story-open | 样例主题没有这种段落，截图里看不到 |
| W081 | 故事 story | 提示弹窗：一条条解锁、三种付法 | base.html hintPop | story-hint |  |
| W082 | 故事 story | 提示：点六下充能 | base.html hintPop | story-hint |  |
| W083 | 故事 story | 提示：这一站现在能拿几分 | base.html stopScore | story-hint |  |
| W084 | 故事 story | 线索、证据卡、奖励、记录、人物表清单 | base.html cluesList 等 | story-hints-list |  |
| W085 | 故事 story | 导航：转弯、地图、跟随／全段 | base.html mapPopup | story-map | App 用系统地图 |
| W086 | 故事 story | 边走边听的小圆钮 | base.html；stage.js | story-stop-done |  |
| W087 | 故事 story | 边走边听：箭头、几米、字幕、重听／下一段 | pet.js openWalk | story-walk | 声音这一版不做 |
| W088 | 故事 story | 听故事／宠物模式两个标签 | pet.js openWalk | story-walk、pet-mode |  |
| W089 | 掷骰 dice | 开局第一句，一个字一个字落下来 | dice.js open | dice-lead |  |
| W090 | 掷骰 dice | 故事页倒下去成了地面（四种倒法） | stage.js tip FALL | dice-mid-fly |  |
| W091 | 掷骰 dice | 地面：尘、纸、湿地和雪、石板 | stage.js FSH | dice-ready、dice-mid-ready |  |
| W092 | 掷骰 dice | 湿地上宠物的倒影 | stage.js floor | dice-ready |  |
| W093 | 掷骰 dice | 自己那颗二十面骰（四种材料） | die.js | dice-ready |  |
| W094 | 掷骰 dice | 宠物那颗：亮着要够到的数 | die.js rest | dice-ready |  |
| W095 | 掷骰 dice | 上箭头示范怎么扔 | dice.js arrow | dice-ready |  |
| W096 | 掷骰 dice | 宠物等你的时候：碰骰子、探头、摊手 | dice.js taunts | dice-ready |  |
| W097 | 掷骰 dice | 宠物的话（气泡） | dice.js say | dice-ready |  |
| W098 | 掷骰 dice | 拎起来、晃、甩出去 | dice.js grab | dice-held |  |
| W099 | 掷骰 dice | 滚、弹、停；宠物越来越坐不住 | die.js；dice.js cast | dice-rolling |  |
| W100 | 掷骰 dice | 骰子从故事那个字飞过来 | dice.js arrive | dice-mid-fly、dice-back |  |
| W101 | 掷骰 dice | 幸运面 1～N 变暖，满五颗才金 | die.js luck；skin.js | dice-points-gold、dice-mid-ready |  |
| W102 | 掷骰 dice | 加成一排：心、做成的事、线索、支线 | dice.js bon | dice-mid-ready、dice-end-ready、dice-end-direct |  |
| W103 | 掷骰 dice | 线索纸条和 +2 | dice.js bon | dice-mid-ready |  |
| W104 | 掷骰 dice | 加成飞进骰子（四种走法）和尾巴 | dice.js lob PATH | dice-mid-bonus |  |
| W105 | 掷骰 dice | 越过门槛的那一颗：先停一口气 | dice.js jump | dice-mid-leap |  |
| W106 | 掷骰 dice | 光从你那颗走到它那颗，几点几格 | win.js | dice-start-big、dice-mid-edge |  |
| W107 | 掷骰 dice | 输赢五档：20、大胜、赢、险胜、没过（差一点／差很多） | win.js TIME | dice-start-crit、dice-mid-crit、dice-start-big、dice-start-edge、dice-start-lost、dice-mid-edge |  |
| W108 | 掷骰 dice | 落在幸运面：先得意，再翻成金的 | dice.js land；win.js lucky | dice-mid-lucky |  |
| W109 | 掷骰 dice | 差几格留在地上 | win.js far near | dice-start-lost、dice-mid-ask |  |
| W110 | 掷骰 dice | 宠物：玩家赢它难过，玩家输它高兴 | win.js | dice-start-big、dice-start-lost |  |
| W111 | 掷骰 dice | 赢来的线索纸条，推过来 | open.js clue | dice-clue |  |
| W112 | 掷骰 dice | 输了：线索塞回去 | open.js tuck | dice-tuck |  |
| W113 | 掷骰 dice | 宠物分你几点 | open.js share | dice-share |  |
| W114 | 掷骰 dice | 分点数：横杠、三个数、两个把手 | open.js points | dice-points | 生命、体力最少各 1（网页可以拖到 0） |
| W115 | 掷骰 dice | 分点数：光一点点落成横杠 | open.js points | dice-points |  |
| W116 | 掷骰 dice | 按钮：掷、收进背包、出发 | dice.js btn | dice-points、dice-clue |  |
| W117 | 掷骰 dice | 重掷：带着几颗星；认了 | dice.js choose | dice-mid-ask、dice-no-luck |  |
| W118 | 掷骰 dice | 宠物一步步过来收骰子 | dice.js choose | dice-mid-ask |  |
| W119 | 掷骰 dice | 幸运一次烧光 | dice.js again | dice-burn、dice-reroll-won、dice-reroll-lost |  |
| W120 | 掷骰 dice | 骰子飞回那个字后面 | dice.js out | dice-back |  |
| W121 | 掷骰 dice | 结尾：宠物坐下来，把自己那颗震亮 | dice.js end | dice-end-ready |  |
| W122 | 掷骰 dice | 三场的轻重：开局轻、结尾重 | win.js LOUD | dice-start-big、dice-mid-edge、dice-end-whole、dice-end-regret |  |
| W123 | 掷骰 dice | 题里头顶那一排心 | feel.js strip | feel-lose |  |
| W124 | 掷骰 dice | 掉一颗心：四种碎法 | feel.js MAT | feel-lose |  |
| W125 | 掷骰 dice | 只剩一颗 | feel.js lose | feel-last |  |
| W126 | 掷骰 dice | 一次答对得一颗幸运 | feel.js gain | feel-luck |  |
| W127 | 掷骰 dice | 掷出 20：二十道光 | feel.js nova | dice-start-crit |  |
| W128 | 掷骰 dice | 震动：每件事怎么震 | feel.js；sfxmap.js | dice-start-big、feel-lose | 截图看不出，真机按 FeelCue 逐个摸 |
| W129 | 掷骰 dice | 恢复球：字退下去，句号变成球 | ball.js open | heal-hp |  |
| W130 | 掷骰 dice | 空着的心／闪电 | ball.js | heal-hp、heal-sta |  |
| W131 | 掷骰 dice | 撞满：四种填法、涟漪、拖尾 | ball.js FILL TRAIL | heal-fill |  |
| W132 | 掷骰 dice | 宠物在底下踢回来 | ball.js kick | heal-hand |  |
| W133 | 掷骰 dice | 按住屏幕来回晃 | ball.js hand | heal-hand |  |
| W134 | 掷骰 dice | 活过来了 | ball.js land | heal-done |  |
| W135 | 掷骰 dice | 角上的宠物：走、站、睡、闻、欢呼 | pet.js mount tick | pet-corner |  |
| W136 | 掷骰 dice | 头上顶着这一路的东西 | pet.js same | pet-corner |  |
| W137 | 掷骰 dice | 角上的宠物说一句 | pet.js say | pet-corner-say | 不说剧情、不说地点 |
| W138 | 掷骰 dice | 收起来／叫出来 | pet.js tuck | pet-tuck |  |
| W139 | 掷骰 dice | 做题时：答对跑进来、答错探出来、只剩一颗换一句 | buddy.js | q-image-right、q-spell-right、q-spell-wrong、feel-last、q-again |  |
| W140 | 掷骰 dice | 宠物模式：大宠物、戳一下 | pet.js openWalk | pet-mode |  |
| W141 | 掷骰 dice | 宠物模式：球、饼干 | pet.js thrower | pet-mode |  |
| W142 | 掷骰 dice | 宠物模式：能问的话 | pet.js chips | pet-mode |  |
| W143 | 掷骰 dice | 宠物模式：打字、按住说话 | pet.js mode | pet-mode | AI 自由聊天关闭，只用写好的句子 |
| W144 | 掷骰 dice | 宠物模式：对话记录 | pet.js put | pet-talk |  |
| W145 | 掷骰 dice | 到站：这一站的东西和缺的那块 | pet.js arrive；legs.js | pet-arrive | 不写站名 |
| W146 | 掷骰 dice | 小游戏：小点、长条、按住、按钮、再来 | pet.js start | pet-game-turn |  |
| W147 | 掷骰 dice | 小游戏：摇 | play3d.js GAMES turn | pet-game-turn |  |
| W148 | 掷骰 dice | 小游戏：敲 | play3d.js GAMES code | pet-game-code |  |
| W149 | 掷骰 dice | 小游戏：正点 | play3d.js GAMES strike | pet-game-strike |  |
| W150 | 掷骰 dice | 小游戏：投 | play3d.js GAMES toss | pet-game-toss |  |
| W151 | 掷骰 dice | 小游戏：跳 | play3d.js GAMES hop | pet-game-hop |  |
| W152 | 掷骰 dice | 小游戏：接 | play3d.js GAMES catch | pet-game-catch | 样例主题没用到，引擎里有 |
| W153 | 掷骰 dice | 小游戏：藏 | play3d.js GAMES hide | pet-game-hide | 样例主题没用到，引擎里有 |
| W154 | 掷骰 dice | 小游戏：拍 | play3d.js GAMES pose | pet-game-pose | 样例主题没用到，引擎里有 |
| W155 | 掷骰 dice | 小游戏：对 | play3d.js GAMES fit | pet-game-fit | 样例主题没用到，引擎里有 |
| W156 | 掷骰 dice | 小游戏：木头人 | play3d.js GAMES light | pet-game-light | 样例主题没用到，引擎里有 |
| W157 | 掷骰 dice | 小游戏：数秒 | play3d.js GAMES watch | pet-game-watch | 样例主题没用到，引擎里有 |
| W158 | 掷骰 dice | 小游戏：比大小 | play3d.js GAMES dice | pet-game-dice | 样例主题没用到，引擎里有 |
| W159 | 掷骰 dice | 小游戏：问 | play3d.js GAMES ask | pet-game-ask | 样例主题没用到，引擎里有 |
| W160 | 题 questions | 外壳：题面、返回、舞台 | core.js start | q-spell |  |
| W161 | 题 questions | 字从故事里飞出来 | entry.js；core.js enter | q-enter |  |
| W162 | 题 questions | 题里的提示 | core.js | q-hint |  |
| W163 | 题 questions | 回复和「继续」 | core.js read | q-spell-right |  |
| W164 | 题 questions | 做完的东西一起留在回应页 | core.js read | q-image-right |  |
| W165 | 题 questions | 回到故事：答案缩回那一行 | core.js done | q-back |  |
| W166 | 题 questions | 每种题开场自己示范一下 | kinds/*/kind.js demo | q-image、q-spell、q-order、q-match、q-sorting、q-story、q-choice、q-choice-dot |  |
| W167 | 题 questions | 提示完同一题再错：点宠物给提示 | buddy.js bad | q-again | 宠物本体归 dice，题这边给位置 |
| W168 | 题 questions | 试过才对 | buddy.js good | q-late |  |
| W169 | 题 questions | 选图：图、放大镜 | kinds/image | q-image |  |
| W170 | 题 questions | 选图：手画的圈，合上就是回答 | kinds/image | q-image-right、q-image-wrong |  |
| W171 | 题 questions | 选字：匾、缺口、摸出来的笔画 | kinds/spell | q-spell |  |
| W172 | 题 questions | 选字：字块盘 | kinds/spell | q-spell、q-spell-wrong |  |
| W173 | 题 questions | 排序：几条、撕口、拖动换位 | kinds/order | q-order |  |
| W174 | 题 questions | 排序：工具从头捋到尾，大词出来 | kinds/order | q-order-right、q-order-wrong |  |
| W175 | 题 questions | 连线：左边整张、右边几条、咬合 | kinds/match | q-match |  |
| W176 | 题 questions | 连线：对上长合，错的弹开 | kinds/match | q-match-right、q-match-wrong |  |
| W177 | 题 questions | 分类：一笔划开、往两边拉 | kinds/sorting | q-sorting |  |
| W178 | 题 questions | 分类：错的那句拽住 | kinds/sorting | q-sorting-right、q-sorting-wrong |  |
| W179 | 题 questions | 剧情选择：顺着写、停顿的墨点、没写的退掉 | kinds/story | q-story |  |
| W180 | 题 questions | 剧情选择：下一段从句尾长出来 | kinds/story | q-story-right |  |
| W181 | 题 questions | 选择 · 竹简：压扁、撑住、压坏 | kinds/choice/kind.js | q-choice、q-choice-right、q-choice-wrong | 纸本、城市用；样子由主题定 |
| W182 | 题 questions | 选择 · 圆形句号：拨、胀破、瘪下去 | kinds/choice/play/7-dot.js | q-choice-dot、q-choice-dot-right、q-choice-dot-wrong | 星尘、末世用；样子由主题定 |
| W183 | 底座 base | 四主题 × 五配色的底、字、点缀色 | base.html [data-look]；skin.js T | base-skins |  |
| W184 | 底座 base | 骰子三色跟着配色，过了绿、没过红 | skin.js T res | base-skins |  |
| W185 | 底座 base | 正文字体、手写体 | site/assets/fonts | story-open、story-said |  |
| W186 | 底座 base | 宠物的图：13 个动作 | site/pet/*.webp | base-pets |  |
| W187 | 底座 base | 五只宠物和「我的伙伴」 | RULES 第 8 节第 4 条，网页只有阿蓬 | base-petpick |  |
| W188 | 底座 base | 减弱动态：直接出结果，一步不少 | 各文件 still() | dice-still |  |
| W189 | 底座 base | 四套声音 | sfx.js；sfxmap.js | story-settings | 这一版不做 |
