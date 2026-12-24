#if DEBUG
import SRCore

/// 截图清单里 App 要用的几项，和 `checks/shots.json` 一条对一条；改了那边就照着改这里。
struct StoryRunShot: Identifiable {
    enum Owner: String, CaseIterable { case story, dice, questions, base }
    let id: String, owner: Owner, name: String
    /// `Samples.run` 的名字。
    let sample: String
    /// 各组视图的真名；还没有的是空的。
    let view: String
    let looks: [Look]
    /// 这一格本来就要看减弱动态。
    let still: Bool

    static let all: [StoryRunShot] = table.split(separator: "\n").map { line in
        let f = line.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        let looks = f[5].split(separator: " ").compactMap { Look(rawValue: String($0)) }
        return StoryRunShot(id: f[0], owner: Owner(rawValue: f[1])!, name: f[2], sample: f[3], view: f[4],
                            looks: looks.isEmpty ? Look.allCases : looks, still: f[6] == "still")
    }

    // 编号|组|名字|样例|视图|主题（空着是四套）|减弱动态。写成一段字，不拖慢编译。
    private static let table = """
    story-front|story|出发画面|还没掷开局|StoryFrontView||
    story-front-resume|story|接着上次|走故事|StoryFrontView||
    story-front-greet|story|先听宠物说两句|还没掷开局|||
    story-gate|story|章节封面|走故事|StoryChapterGate||
    story-open|story|第一章顶上|走故事|StoryPageView||
    story-image|story|图片揭完|走故事|StoryImageView||
    story-lightbox|story|看大图|走故事|StoryLightbox||
    story-stop-next|story|下一站的卡|走故事|StoryStopCard||
    story-stop-arrive|story|到了，这一站的话|走故事|StoryStopTelling||
    story-stop-done|story|做完的站收成记号|路上可以掷|StoryStopMark||
    story-said|story|写过的话回来|结尾可以掷|StoryStopMark||
    story-die-idle|story|句尾那颗骰子|路上可以掷|StoryPageView||
    story-die-won|story|掷过了，点数留在字后面|路上险胜|StoryPageView||
    story-mid-miss|story|没掷过的那一句|没有幸运，没过就定了|StoryPageView||
    story-side|story|支线一行|路上险胜|StorySideRow||
    story-side-done|story|支线做完|支线做完|StorySideRow||
    story-next|story|一章的尽头|走故事|StoryPageView||
    story-next-blocked|story|还有一站没到|走故事|StoryPageView||
    story-end-die|story|结局前那颗骰子|结尾可以掷|StoryPageView||
    story-end-blocked|story|路上没掷，先回去掷|路上可以掷|StoryPageView||
    story-whole-line|story|圆满：那句话占一屏|圆满|StoryEndingView||
    story-whole-end|story|圆满：最后几行|圆满|StoryEndingView||
    story-regret-line|story|遗憾：没写成的一句|遗憾|StoryEndingView||
    story-regret-end|story|遗憾：最后几行|遗憾|StoryEndingView||
    story-finish|story|收下纪念那一行|圆满|StoryEndingView||
    story-card-front|story|纪念卡正面|圆满|StoryCardView||
    story-card-back|story|纪念卡背面|圆满|StoryCardView||
    story-card-regret|story|纪念卡：遗憾那版|遗憾|StoryCardView||
    story-card-share|story|分享出去的那张|圆满|StoryCardView||
    story-recap|story|这一趟的记录|圆满|StoryToolsSheet||
    story-bar|story|顶栏|走故事|StoryBarView||
    story-bar-low|story|顶栏：只剩一颗心|没体力了|StoryBarView||
    story-bar-gold|story|顶栏：幸运满五|满幸运|StoryBarView||
    story-leave|story|离开前问一句|走故事|StoryBarView||
    story-tools|story|游玩工具|走故事|||
    story-bag-items|story|背包：物品|背包里有东西|StoryToolsSheet||
    story-bag-empty|story|背包：空的|走故事|StoryToolsSheet||
    story-bag-wait|story|背包：待领取|背包里有东西|StoryToolsSheet||
    story-bag-detail|story|背包：一件东西|背包里有东西|||
    story-bag-clues|story|背包：线索|开局赢，等分点|StoryToolsSheet||
    story-bag-tasks|story|背包：任务|走故事|||
    story-status|story|我的状态|背包里有东西|||
    story-item-got|story|获得道具的小卡|背包里有东西|StoryItemNotice||
    story-stamp|story|盖印飞进背包|走故事|||
    story-hint|story|要提示|用幸运换了提示|StoryToolsSheet||
    story-hints-list|story|提示、线索、证据卡、奖励、记录、人物表|用幸运换了提示|StoryToolsSheet||
    story-settings|story|设置|走故事|||
    story-map|story|导航|走故事|||
    story-walk|story|边走边听|走故事|||
    story-cue|story|五秒没动再示范|路上可以掷|StoryPageView||
    story-off|story|没开掷骰的主题|没开掷骰|StoryBarView||
    dice-lead|dice|开局第一句|还没掷开局|SRRunScene||
    dice-ready|dice|等你拎|还没掷开局|SRRunScene||
    dice-held|dice|拎在手里|还没掷开局|SRRunScene||
    dice-rolling|dice|在滚|还没掷开局|SRRunScene||
    dice-start-big|dice|开局大胜（18 对 11）|开局赢，等分点|SRRunScene||
    dice-start-edge|dice|开局险胜（11 对 11）|开局赢，等分点|SRRunScene||
    dice-start-crit|dice|开局掷出 20|开局掷出 20|SRRunScene||
    dice-start-lost|dice|开局没过（9 对 11）|开局输，补到 6|SRRunScene||
    dice-clue|dice|宠物递来线索|开局赢，等分点|SRRunScene||
    dice-tuck|dice|把线索塞回去|开局输，补到 6|SRRunScene||
    dice-share|dice|宠物分你几点|开局输，补到 6|SRRunScene||
    dice-points|dice|分点数|开局输，补到 6|SRRunScene||
    dice-points-gold|dice|分点数：幸运拖满|开局赢，等分点|SRRunScene||
    dice-mid-fly|dice|骰子从字后面飞过来|路上可以掷|SRRunScene||
    dice-mid-ready|dice|路上：加成排好|路上可以掷|SRRunScene||
    dice-mid-bonus|dice|路上：加成飞进骰子|路上险胜|SRRunScene||
    dice-mid-leap|dice|路上：越过门槛的那一颗|路上险胜|SRRunScene||
    dice-mid-edge|dice|路上险胜|路上险胜|SRRunScene||
    dice-mid-crit|dice|路上掷出 20|路上掷出 20|SRRunScene||
    dice-mid-lucky|dice|路上落在幸运面|路上落在幸运面|SRRunScene||
    dice-mid-ask|dice|没过，问要不要重掷|路上没过，问要不要重掷|SRRunScene||
    dice-burn|dice|幸运一次烧光|路上没过，问要不要重掷|SRRunScene||
    dice-reroll-won|dice|重掷翻盘|重掷翻盘|SRRunScene||
    dice-reroll-lost|dice|重掷还是没过|重掷还是没过|SRRunScene||
    dice-no-luck|dice|没有幸运，没过就定了|没有幸运，没过就定了|SRRunScene||
    dice-back|dice|骰子飞回那个字后面|路上险胜|SRRunScene||
    dice-end-ready|dice|结尾：等你拎|结尾可以掷|SRRunScene||
    dice-end-whole|dice|结尾过了|圆满|SRRunScene||
    dice-end-regret|dice|结尾没过|遗憾|SRRunScene||
    dice-end-direct|dice|结尾：没有支线的加成|绕过骰子那一站，直接掷结尾|SRRunScene||
    dice-still|dice|减弱动态|路上没过，问要不要重掷|SRRunScene||still
    dice-offline|dice|点数没回来|还没掷开局|SRRunScene||
    feel-lose|dice|HP 扣一点|走故事|SRFeelOverlay||
    feel-last|dice|HP 只剩 1|没体力了|SRFeelOverlay||
    feel-luck|dice|一次答对得幸运|走故事|SRFeelOverlay||
    heal-hp|dice|没心了|没心了|SRHealView||
    heal-sta|dice|没体力了|没体力了|SRHealView||
    heal-fill|dice|撞满一格|没心了|SRHealView||
    heal-hand|dice|不会摇也能过|没心了|SRHealView||
    heal-done|dice|活过来了|没心了|SRHealView||
    pet-corner|dice|故事页角上的宠物|走故事|SRPetModeHost||
    pet-corner-say|dice|宠物说一句|路上可以掷|SRPetModeHost||
    pet-tuck|dice|收起来|走故事|SRPetModeHost||
    pet-mode|dice|宠物模式|走故事|SRPetModeView||
    pet-talk|dice|宠物模式：打字聊|走故事|SRPetModeView||
    pet-arrive|dice|宠物模式：到站|走故事|SRPetModeView||
    pet-game-turn|dice|小游戏：摇|走故事|SRPetPlayView|stardust|
    pet-game-code|dice|小游戏：敲|走故事|SRPetPlayView|stardust|
    pet-game-strike|dice|小游戏：正点|走故事|SRPetPlayView|stardust|
    pet-game-toss|dice|小游戏：投|走故事|SRPetPlayView|stardust|
    pet-game-hop|dice|小游戏：跳|走故事|SRPetPlayView|stardust|
    pet-game-catch|dice|小游戏：接|走故事|SRPetPlayView|stardust|
    pet-game-hide|dice|小游戏：藏|走故事|SRPetPlayView|stardust|
    pet-game-pose|dice|小游戏：拍|走故事|SRPetPlayView|stardust|
    pet-game-fit|dice|小游戏：对|走故事|SRPetPlayView|stardust|
    pet-game-light|dice|小游戏：木头人|走故事|SRPetPlayView|stardust|
    pet-game-watch|dice|小游戏：数秒|走故事|SRPetPlayView|stardust|
    pet-game-dice|dice|小游戏：比大小|走故事|SRPetPlayView|stardust|
    pet-game-ask|dice|小游戏：问|走故事|SRPetPlayView|stardust|
    pet-stand|dice|没碰，站着|走故事|SRPetTouchView||
    pet-press|dice|按住 150 毫秒|走故事|SRPetTouchView|paper|
    pet-rub-right|dice|往右摸|走故事|SRPetTouchView|paper|
    pet-rub-up|dice|往上摸|走故事|SRPetTouchView|paper|
    pet-rub-left|dice|往左摸|走故事|SRPetTouchView|paper|
    pet-tuft|dice|掉毛|走故事|SRPetTouchView|paper|
    pet-rub-hold|dice|手停住|走故事|SRPetTouchView|paper|
    pet-release-33|dice|松手 33 毫秒|走故事|SRPetTouchView|paper|
    pet-release-100|dice|松手 100 毫秒|走故事|SRPetTouchView|paper|
    pet-release-200|dice|松手 200 毫秒|走故事|SRPetTouchView|paper|
    pet-release-still|dice|停稳|走故事|SRPetTouchView|paper|
    pet-tap-head|dice|点头|走故事|SRPetTouchView|paper|
    pet-tap-belly-1|dice|点肚子第 1 下|走故事|SRPetTouchView|paper|
    pet-tap-belly-2|dice|点肚子第 2 下|走故事|SRPetTouchView|paper|
    pet-tap-belly-3|dice|点肚子第 3 下|走故事|SRPetTouchView|paper|
    pet-tap-belly-4|dice|点肚子第 4 下|走故事|SRPetTouchView|paper|
    pet-tap-foot|dice|点脚|走故事|SRPetTouchView|paper|
    pet-lift|dice|拎起来|走故事|SRPetTouchView|paper|
    pet-swing-right|dice|往右甩|走故事|SRPetTouchView|paper|
    pet-swing-left|dice|往左甩|走故事|SRPetTouchView|paper|
    pet-land|dice|松手落地|走故事|SRPetTouchView|paper|
    pet-toss-1|dice|扔出去 66 毫秒|走故事|SRPetTouchView|paper|
    pet-toss-2|dice|扔出去 0.25 秒|走故事|SRPetTouchView|paper|
    pet-toss-3|dice|扔出去 0.5 秒|走故事|SRPetTouchView|paper|
    pet-toss-4|dice|扔出去 0.8 秒|走故事|SRPetTouchView|paper|
    pet-toss-5|dice|扔出去 1 秒|走故事|SRPetTouchView|paper|
    pet-toss-6|dice|扔出去 1.6 秒|走故事|SRPetTouchView|paper|
    pet-toss-7|dice|扔出去 2.4 秒|走故事|SRPetTouchView|paper|
    pet-toss-8|dice|扔出去 3.4 秒|走故事|SRPetTouchView|paper|
    pet-crash|dice|摔重了|走故事|SRPetTouchView|paper|
    pet-sleep|dice|打瞌睡|走故事|SRPetTouchView|paper|
    pet-wake|dice|碰醒|走故事|SRPetTouchView|paper|
    pet-wander|dice|溜达|走故事|SRPetTouchView|paper|
    pet-say|dice|说话|走故事|SRPetTouchView|paper|
    pet-light|dice|轻：点脚以后 0.7 秒|走故事|SRPetTouchView|stardust paper|
    q-image|questions|选图|走故事|QZQuestionScreen||
    q-image-right|questions|选图：答对|走故事|QZQuestionScreen||
    q-image-wrong|questions|选图：答错|连线错了一对|QZQuestionScreen||
    q-spell|questions|选字|走故事|QZQuestionScreen||
    q-spell-right|questions|选字：答对|走故事|QZQuestionScreen||
    q-spell-wrong|questions|选字：答错|连线错了一对|QZQuestionScreen||
    q-order|questions|排序|走故事|QZQuestionScreen||
    q-order-right|questions|排序：答对|走故事|QZQuestionScreen||
    q-order-wrong|questions|排序：答错|连线错了一对|QZQuestionScreen||
    q-match|questions|连线|走故事|QZQuestionScreen||
    q-match-right|questions|连线：答对|走故事|QZQuestionScreen||
    q-match-wrong|questions|连线：答错|连线错了一对|QZQuestionScreen||
    q-sorting|questions|分类|走故事|QZQuestionScreen||
    q-sorting-right|questions|分类：答对|走故事|QZQuestionScreen||
    q-sorting-wrong|questions|分类：答错|连线错了一对|QZQuestionScreen||
    q-story|questions|剧情选择|走故事|QZQuestionScreen||
    q-story-right|questions|剧情选择：写完|走故事|QZQuestionScreen||
    q-choice|questions|选择 · 竹简|走故事|QZQuestionScreen|paper cyber|
    q-choice-right|questions|选择 · 竹简：答对|走故事|QZQuestionScreen|paper cyber|
    q-choice-wrong|questions|选择 · 竹简：答错|连线错了一对|QZQuestionScreen|paper cyber|
    q-choice-dot|questions|选择 · 圆形句号|走故事|QZQuestionScreen|stardust survival|
    q-choice-dot-right|questions|选择 · 圆形句号：答对|走故事|QZQuestionScreen|stardust survival|
    q-choice-dot-wrong|questions|选择 · 圆形句号：答错|连线错了一对|QZQuestionScreen|stardust survival|
    q-enter|questions|题从故事里长出来|走故事|QZShellEnterView||
    q-hint|questions|题里的提示|用幸运换了提示|QZQuestionScreen||
    q-again|questions|同一题错两次|连线错了一对|QZQuestionScreen||
    q-late|questions|试过才对|走故事|QZQuestionScreen||
    q-back|questions|回到故事|走故事|QZQuestionScreen||
    q-match-step|questions|连线判对一对（重进）|连线判对一对|QZQuestionScreen||
    q-sending|questions|交了，等结果|走故事|QZQuestionScreen||
    q-offline|questions|断网|走故事|QZQuestionScreen||
    base-pets|base|五只宠物|走故事|PetPicture||
    base-petpick|base|我的伙伴|走故事|PetPickPanel|stardust|
    base-skins|base|四主题 × 五配色|走故事|SkinBackdrop||
    """
}
#endif
