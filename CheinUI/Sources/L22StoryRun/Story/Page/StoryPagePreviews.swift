#if DEBUG
import SRCore
import SRStory
import SwiftUI

/// 样例《最后一件失物》，和网页原型同一份字，好并排比。
@MainActor
enum StoryPageSample {
    static let start = DieResult(shown: 15, need: 11, ok: true, lucky: false, kind: .start)

    private static func text(_ id: String, _ words: String) -> StoryBlock { StoryBlock(id: id, kind: .text(words)) }
    private static func stop(_ id: Int, _ name: String, _ state: StoryStop.State) -> StoryBlock { StoryBlock(id: "s\(id)", kind: .stop(StoryStop(id: id, name: name, state: state))) }

    private static let names = ["没有签的那一件", "洇开的两个字", "断成四截的带子"]
    private static func state(_ n: Int, _ done: Int) -> StoryStop.State {
        n <= done ? .done(.text(["寄给妈妈", "渡口", "末班船"][n - 1])) : n == done + 1 ? .open : .locked("")
    }

    /// 第一章。`done` 是走完几站。
    static func first(done: Int = 0) -> StoryChapter {
        func state(_ n: Int) -> StoryStop.State { self.state(n, done) }
        var blocks = [text("a", "今晚是失物招领处的最后一夜。\n明早八点，搬东西的车就到。"),
                      text("b", "你只要做一件事：天亮以前，把架子上的东西送走。\n阿蓬说它也能帮忙。它挑了最轻的那把伞。"),
                      stop(1, "没有签的那一件", state(1))]
        if done >= 1 { blocks += [text("c", "是个姑娘的声音，后面全是沙沙声。\n阿蓬把耳朵贴上去，一动不动。"), stop(2, "洇开的两个字", state(2))] }
        if done >= 2 { blocks += [text("d", "你把录音机拎到柜台中间。\n它比看上去沉，底下还粘着一点干了的水草。"), stop(3, "断成四截的带子", state(3))] }
        if done >= 3 { blocks += [text("e", "架子顶上轻轻响了一声，有张纸条飘下来，落在阿蓬头上。"), StoryBlock(id: "die", kind: .rollEntry(label: "掷一颗骰子"))] }
        return StoryChapter(id: "c1", number: 1, name: "最后一夜", blocks: blocks)
    }

    static func route(done: Int) -> [StoryStop] {
        names.enumerated().map { StoryStop(id: $0.offset + 1, name: $0.element, state: state($0.offset + 1, done)) }
    }

    static func page(_ look: Look, _ palette: Palette = .standard, done: Int = 0, hp: Int = 5) -> some View {
        let run = StoryRunSnapshot(vitals: RunStats(hp: hp, sta: 8, luck: 2), start: start, rollable: done >= 3 ? .mid : nil)
        return StoryPageView(chapter: first(done: done), snapshot: run) { print($0) }
            .storyPage(StoryPageContext(next: .chapter(number: 2, name: "簿子上的名字"), theme: "最后一件失物", minutes: 9, stopsDone: done, stops: route(done: done), onListen: {},
                                        stop: { StoryStopExtra(distance: $0.id == done + 1 ? "320 米" : nil) }))
            .environment(\.storySkin, StorySkin(look, palette))
            .preferredColorScheme(StorySkin(look, palette).isLight ? .light : .dark)
    }
}

/// 站点列表：走完一站、正在第二站。上面是页面用的，下面是章节标题里那一份。
private struct StoryRoutePreview: View {
    let look: Look
    var pal: Palette = .standard

    var body: some View {
        let skin = StorySkin(look, pal), stops = StoryPageSample.route(done: 1)
        VStack(alignment: .leading, spacing: 40) {
            StoryPageRoute(stops: stops, minutes: 9)
            StoryChapterRoute(stops: stops, minutes: 9)
        }
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(skin.ground)
        .environment(\.storySkin, skin)
        .preferredColorScheme(skin.isLight ? .light : .dark)
    }
}

#Preview("站点列表 星尘") { StoryRoutePreview(look: .stardust) }
#Preview("站点列表 纸本") { StoryRoutePreview(look: .paper) }
#Preview("站点列表 末世") { StoryRoutePreview(look: .survival) }
#Preview("站点列表 城市") { StoryRoutePreview(look: .cyber) }
#Preview("站点列表 浅色纸本") { StoryRoutePreview(look: .paper, pal: .red) }
#Preview("站点列表 最大字号") { StoryRoutePreview(look: .stardust).dynamicTypeSize(.accessibility5) }
#Preview("故事 星尘") { StoryPageSample.page(.stardust) }
#Preview("故事 纸本") { StoryPageSample.page(.paper, .yellow, done: 1) }
#Preview("故事 末世") { StoryPageSample.page(.survival, done: 3) }
#Preview("故事 城市") { StoryPageSample.page(.cyber, done: 2) }
#Preview("故事 只剩一颗心，最大字号") { StoryPageSample.page(.stardust, hp: 1).dynamicTypeSize(.accessibility5) }
#Preview("故事 减弱动态看设备设置") { StoryPageSample.page(.paper, .yellow) }
#endif
