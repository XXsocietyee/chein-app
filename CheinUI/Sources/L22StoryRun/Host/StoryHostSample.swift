#if DEBUG && canImport(UIKit)
import CheinDesign
import SRCore
import SRQuestions
import SRSamples
import SRSkins
import SRStory
import SwiftUI

/// 还没有画面的题：空着，只有一个「继续」，按下去就照服务器的规矩交一份对的。只在调试包里有。
/// 哪种题的画面合进来，就从 `kinds` 里拿掉；拿空了删这个。
struct StoryHostBlank: View {
    static let kinds: Set<QZKind> = [.choice, .image, .spell, .match, .sorting, .story]
    let kind: QZKind, skin: Skin, pass: () async -> Void
    @State private var isBusy = false
    var body: some View {
        VStack(spacing: 24) {
            Text(kind.rawValue).font(.footnote.monospaced()).foregroundStyle(Color(skin.dim))
            Button { isBusy = true; Task { await pass(); isBusy = false } } label: {
                Text("继续").font(.body.weight(.semibold)).foregroundStyle(Color(skin.proceed.ink)).frame(maxWidth: 240, minHeight: 50).background(Color(skin.proceed.fill), in: Capsule())
            }
            .buttonStyle(.plain).disabled(isBusy)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
    }
}

/// 《最后一件失物》八站，配假服务器。正文、题、答案都是样例。
@MainActor @Observable final class StoryHostSample: StoryRunSource {
    private(set) var page: StoryRunPage
    @ObservationIgnored let server: LocalRunServer
    private let pet: Pet
    private static let kinds: [QZKind] = [.image, .spell, .order, .sorting, .match, .choice, .choice, .story]
    private static let said = ["渡口", "末班船", "收音机、台灯、邮票、录音带", "写着名字的课本", "她以为带子没送到", "带子里的那句话"]

    init(dice: [Int], pet: Pet = .peng) {
        var config = LocalRun.Config()
        if case let .order(items, _) = QZSamples.short(.order).body { config.answers[3] = (.order, .array(items.map { .string($0.id) })) }
        server = LocalRunServer(config, dice: dice)
        self.pet = pet
        page = StoryRunPage(title: StorySample.title, subtitle: StorySample.subtitle, kicker: "城市剧情", facts: [StoryFact(.minutes, 90), StoryFact(.stops, 8)],
                            firstStop: StoryFirstStop(name: "没有签的那一件"), chapters: StorySample.chapters(pet), ending: StorySample.plainEnding(pet),
                            said: StorySample.said, account: "样例", run: UUID().uuidString)
    }

    func refresh() async {
        guard let road = (try? await server.state())?.run?.road else { return }
        for id in 1...8 where road.over || id < road.now { if !isDone(id) { set(id, .done(answer(id))) } }
        if !road.over, state(road.now) == .locked(StorySample.lockedReason) { set(road.now, .open) }
        page.isFinished = road.over
    }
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
    private let look: Look, palette: Palette, pet: Pet

    public init(look: Look = .stardust, palette: Palette = .standard, pet: Pet = .peng, dice: [Int] = [14, 19, 20]) {
        let source = StoryHostSample(dice: dice, pet: pet)
        _source = State(initialValue: source)
        _store = State(initialValue: RunStore(service: source.server))
        self.look = look; self.palette = palette; self.pet = pet
    }
    public var body: some View {
        StoryRunView(source: source, store: store, look: look, palette: palette, picked: pet.rawValue, outbox: QZMemoryOutbox(), actions: StoryRunActions(leave: {}))
    }
}

#Preview("星尘 一路赢") { StoryRunDemo() }
#Preview("纸本蓝 豆芽 一路输") { StoryRunDemo(look: .paper, palette: .blue, pet: .douya, dice: [3, 5, 6, 5, 6]) }
#Preview("末世 重掷翻盘") { StoryRunDemo(look: .survival, dice: [12, 6, 18, 7, 20]) }
#Preview("城市") { StoryRunDemo(look: .cyber) }
#endif
