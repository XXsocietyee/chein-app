#if DEBUG && canImport(UIKit)
import CheinDesign
import SRCore
import SRQuestions
import SRSamples
import SRSkins
import SRStory
import SwiftUI

/// 《最后一件失物》八站，配假服务器。正文、题、答案都是样例。
@MainActor @Observable final class StoryHostSample: StoryRunSource {
    private(set) var page: StoryRunPage
    @ObservationIgnored let server: LocalRunServer
    private let pet: Pet
    private static let kinds: [QZKind] = [.image, .spell, .order, .sorting, .match, .choice, .choice, .story]
    private static let said = ["渡口", "末班船", "收音机、台灯、邮票、录音带", "写着名字的课本", "她以为带子没送到", "带子里的那句话"]

    init(dice: [Int], pet: Pet = .peng) {
        var config = LocalRun.Config()
        // 两站有得玩：收音机的旋钮，信箱的邮票
        config.petStops = [1: .object(["thing": .string("radio"), "part": .string("knob"), "play": .string("turn")]), 2: .object(["thing": .string("mailbox"), "part": .string("stamp"), "play": .string("toss"), "count": .number(3)])]
        if case let .order(items, word) = QZSamples.short(.order).body { config.answers[3] = (.order, .array(items.map { .string($0.id) })); config.words[3] = word }
        server = LocalRunServer(config, dice: dice)
        self.pet = pet
        page = StoryRunPage(title: StorySample.title, subtitle: StorySample.subtitle, kicker: "城市剧情", facts: [StoryFact(.minutes, 90), StoryFact(.stops, 8)],
                            firstStop: StoryFirstStop(name: "没有签的那一件"), greeting: CheinCopy(zh: "我叫{pet}。路我熟，就是偶尔会走丢。", en: "I'm {pet}. I know the way. Mostly."), chapters: StorySample.chapters(pet), ending: StorySample.plainEnding(pet),
                            said: StorySample.said, account: "样例", run: UUID().uuidString)
    }

    func refresh() async {
        guard let run = (try? await server.state())?.run else { return }
        let road = run.road
        for id in 1...8 where road.over || id < road.now { if !isDone(id) { set(id, .done(answer(id))) } }
        if !road.over, state(road.now) == .locked(StorySample.lockedReason) { set(road.now, .open) }
        page.isFinished = road.over
        var stops: [StoryToolsStop] = []
        for chapter in page.chapters {
            for case .stop(let s) in chapter.blocks.map(\.kind) { stops.append(StoryToolsStop(id: s.id, name: s.name, chapterID: chapter.id, done: isDone(s.id))) }
        }
        page.tools = StoryToolsRead(scope: "样例", topic: StorySample.title, stops: stops, run: run, pet: pet)
    }
    func metersLeft(_ stop: Int) -> Int? { 140 }
    func bearing(_ stop: Int) -> Double? { 35 }
    func radar(_ stop: Int) -> StoryRadarSpot? { .sample() }
    func guide(_ stop: Int) -> StoryNavGuide? { StoryNavGuide(turn: StoryNavTurn(.right, metres: 82, street: "渡口街"), metres: 140, minutes: 2) }
    func arrive(_ stop: Int) async {
        set(stop, .checking)
        try? await Task.sleep(for: .seconds(0.6))
        set(stop, .arrived)
    }
    func question(_ stop: Int) -> StoryRunQuestion? {
        let q = QZSamples.short(Self.kinds[stop - 1])
        return StoryRunQuestion(QZQuestion(id: "stop-\(stop)", title: q.title, body: q.body, canHint: q.canHint))
    }
    func openOther(_ stop: Int) {}
    func submit(_ stop: Int, _ request: QZSession.Request) async -> QZSubmitResult {
        let kind = Self.kinds[stop - 1]
        do { try await server.change { try $0.arrive(stop: stop, kind: kind.rawValue, clean: true) } } catch { return .refused(retryAt: 0) }
        return .verdict(QZVerdict(kind == .story ? .ended : .right, reply: "灯又亮了。\n楼下没有人。"))
    }
    func hint(_ stop: Int) async -> String? { "先看灯" }
    func finished(_ stop: Int, _ result: QZFinished) { if stop == 0 { page.sideSaid = StorySample.sideSaid(pet) } }

    private func answer(_ id: Int) -> StoryAnswer { id == 8 ? .said([StorySample.said]) : id == 1 ? .none : .text(Self.said[id - 2]) }
    private func state(_ id: Int) -> StoryStop.State? {
        page.chapters.lazy.flatMap(\.blocks).compactMap { if case .stop(let s) = $0.kind, s.id == id { s.state } else { nil } }.first
    }
    private func isDone(_ id: Int) -> Bool { if case .done? = state(id) { true } else { false } }
    private func set(_ id: Int, _ state: StoryStop.State) {
        for c in page.chapters.indices { for b in page.chapters[c].blocks.indices {
            if case .stop(var s) = page.chapters[c].blocks[b].kind, s.id == id { s.state = state; page.chapters[c].blocks[b].kind = .stop(s) }
        } }
    }
}

/// 从出发走到纪念卡，不联网。`dice` 按顺序给点数，用完随机。
public struct StoryRunDemo: View {
    @State private var source: StoryHostSample
    @State private var store: RunStore
    @State private var isBagOpen = false
    private let look: Look, palette: Palette, pet: Pet

    public init(look: Look = .stardust, palette: Palette = .standard, pet: Pet = .peng, dice: [Int] = [14, 19, 20]) {
        let source = StoryHostSample(dice: dice, pet: pet)
        _source = State(initialValue: source)
        _store = State(initialValue: RunStore(service: source.server))
        self.look = look; self.palette = palette; self.pet = pet
    }
    public var body: some View {
        StoryRunView(source: source, store: store, look: look, palette: palette, picked: pet.rawValue, outbox: QZMemoryOutbox(), actions: StoryRunActions(leave: {}, bag: { isBagOpen = true }))
            .petBubbles(look)
            .sheet(isPresented: $isBagOpen) {
                StoryToolsSheet(kind: .bag, data: source.page.tools, onClose: { isBagOpen = false }).environment(\.storySkin, StorySkin(look, palette))
            }
    }
}

#Preview("星尘 一路赢") { StoryRunDemo() }
#Preview("纸本蓝 豆芽 一路输") { StoryRunDemo(look: .paper, palette: .blue, pet: .douya, dice: [3, 5, 6, 5, 6]) }
#Preview("末世 重掷翻盘") { StoryRunDemo(look: .survival, dice: [12, 6, 18, 7, 20]) }
#Preview("城市") { StoryRunDemo(look: .cyber) }
#endif
