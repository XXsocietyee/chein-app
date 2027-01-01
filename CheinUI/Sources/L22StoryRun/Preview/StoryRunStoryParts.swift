#if DEBUG
import SRCore
import SRStory
import SwiftUI

extension StoryRunGallery {
    static func story(_ shot: StoryRunShot, _ p: PartContext) -> AnyView? {
        let title = StorySample.title, id = shot.id
        switch shot.view {
        case "StoryFrontView":
            return dressed(p, StoryFrontView(title: title, subtitle: StorySample.subtitle, kicker: "出发前 · 白塔渡口", cover: nil,
                                             facts: [StoryFact(.minutes, 8), StoryFact(.kilometers, 0.6), StoryFact(.stops, 8), StoryFact(.year, 1987)],
                                             canResume: id == "story-front-resume", firstStop: StoryFirstStop(name: "没有签的那一件", address: "白塔渡口"),
                                             pet: p.pet, onGreet: {}, onStart: {}, onResume: {}))
        case "StoryChapterGate":
            return dressed(p, StoryChapterGate(chapter: moment("stop4-open", p).chapter, stopCount: 3, images: [], topicTitle: title, summary: "她来问过一次。", onOpen: {}))
        case "StoryPageView":
            return page(id, p)
        case "StoryImageView":
            return dressed(p, StoryImageView(url: nil, alt: "架子最里头", aspect: 1.5, revealKey: id))
        case "StoryLightbox":
            return dressed(p, StoryLightbox(url: StorySample.missingImage, alt: "架子最里头", isPresented: .constant(true)))
        case "StoryStopCard":
            let stop = StoryStop(id: 1, name: "没有签的那一件", state: .open)
            return dressed(p, StoryStopCard(stop: stop, distance: "160 米", map: nil, cued: true, onOpen: {}, onMap: {})
                .storyStopDetail(StoryStopDetail(number: 1, walk: "步行约 2 分钟", address: "白塔渡口")).padding(16))
        case "StoryStopTelling":
            return dressed(p, StoryRunTelling())
        case "StoryStopMark":
            let done = StorySample.everyStop.filter { stop in
                guard case .done(let answer) = stop.state else { return false }
                if case .said = answer { return id == "story-said" }
                return id != "story-said"
            }
            return dressed(p, ScrollView {
                VStack(alignment: .leading, spacing: 28) { ForEach(done) { StoryStopMark(stop: $0) } }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(28)
            })
        case "StorySideRow":
            return dressed(p, ScrollView {
                StorySideRow(side: StorySample.side(p.pet, done: id == "story-side-done"), cued: true) {}.padding(28)
            })
        case "StoryEndingView":
            let ending = shot.sample == "遗憾" ? StorySample.regret(p.pet) : StorySample.perfect(p.pet)
            return dressed(p, StoryEndingView(ending: ending, said: StorySample.said, roll: p.run.end, title: title) { _ in })
        case "StoryCardView":
            let ending = shot.sample == "遗憾" ? StorySample.regret(p.pet) : StorySample.perfect(p.pet)
            var rolls = [p.run.start, p.run.mid, p.run.end].compactMap { $0 }
            // 三种颜色都要在一张卡上看到，样例里没有幸运翻盘又走到结尾的
            if id == "story-card-regret" { rolls[1] = StorySample.midLucky }
            return dressed(p, StoryCardView(title: title, ending: ending, said: StorySample.said, sideSaid: StorySample.sideSaid(p.pet), rolls: rolls, pet: p.pet,
                                            extras: StoryCardExtras(place: "白塔渡口", date: "2026.12.23", serial: p.run.card?.serial), onAgain: {}, onRecord: {}))
        case "StoryBarView":
            let snapshot = shot.sample == "没开掷骰" ? StorySample.noDice : StoryRunSnapshot(.on(p.run), picked: nil, finished: false)
            return dressed(p, Color.clear.safeAreaInset(edge: .top, spacing: 0) {
                StoryBarView(title: title, snapshot: snapshot, dragging: false) { _ in }
            })
        case "StoryToolsSheet":
            let kind: StoryToolsKind = switch id {
            case "story-recap": .recap
            case "story-hint": .hints
            case "story-bag-clues", "story-hints-list": .clues
            default: .bag
            }
            return dressed(p, StoryToolsSheet(kind: kind, data: StoryToolsSample.read(shot.sample, over: kind == .recap, pet: p.pet)))
        case "StoryItemNotice":
            return dressed(p, Color.clear.overlay(alignment: .topTrailing) {
                StoryItemNotice(item: StoryThing(source: .run(stop: 1), name: "桂花糕", effect: .stat(.sta, 2)), loaded: true) {}
            })
        default:
            return nil
        }
    }

    private static func page(_ id: String, _ p: PartContext) -> AnyView {
        var at = switch id {
        case "story-die-idle", "story-cue": moment("roll-entry", p)
        case "story-die-won": moment("rolled", p)
        case "story-mid-miss": moment("rolled", p, .lost)
        case "story-next": moment("chapter1-end", p)
        case "story-end-die", "story-end-blocked": moment("chapter3-end", p)
        default: moment("stop1-open", p)
        }
        // 走到头了，路上那颗还没掷
        if id == "story-end-blocked" { at.snapshot.mid = nil; at.snapshot.rollable = .mid }
        let number = at.chapter.number
        let next = StorySample.walk(.won, pet: p.pet).first { $0.chapter.number == number + 1 }?.chapter
        return dressed(p, StoryPageView(chapter: at.chapter, snapshot: at.snapshot) { _ in }
            .storyPage(StoryPageContext(next: next.map { StoryPageContext.Next.chapter(number: $0.number, name: $0.name) } ?? .ending, theme: StorySample.title)))
    }

    private static func moment(_ name: String, _ p: PartContext, _ path: StorySample.Path = .won) -> StorySample.Moment {
        StorySample.walk(path, pet: p.pet).first { $0.id.hasSuffix("-" + name) }!
    }

    private static func dressed(_ p: PartContext, _ view: some View) -> AnyView {
        AnyView(view
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { SkinBackdrop(skin: p.skin, reducedMotion: p.reducedMotion) }
            .environment(\.storySkin, StorySkin(p.look, p.palette))
            .environment(\.storyStill, p.reducedMotion))
    }
}

/// 一打开就开始讲，不用先点站卡。
private struct StoryRunTelling: View {
    @StateObject private var pacer = StoryArrivalPacer()
    private let lines = ["架子上的东西都挂着签。", "只有最里头那一件，没有。"]

    var body: some View {
        StoryStopTelling(stopID: 1, lines: lines, pacer: pacer)
            .padding(28)
            .onAppear { pacer.begin(stop: 1, lines: lines) { _ in } }
            .storyArrivalSkips(pacer)
    }
}
#endif
