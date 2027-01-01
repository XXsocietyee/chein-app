import SRCore
import SRStory
import SwiftUI
import CheinDesign

/// 点「到了」之后的那一段。页面拿一个 `StoryArrivalPacer`：
/// 点了到了就 `begin`，把 `StoryStopTelling` 接在正文后面，整页加 `.storyArrivalSkips(pacer)`，`onEnter` 里开题；题收起来时 `reset`。
@MainActor public final class StoryArrivalPacer: ObservableObject {
    /// 正在说话的站；没有就是 nil。
    @Published public private(set) var telling: Int?
    /// 可以点一下跳过了。
    @Published public private(set) var canSkip = false

    private var machine = StoryArrival()
    private var clock: Task<Void, Never>?
    private var onEnter: ((Int) -> Void)?

    public init() {}

    /// `waitsForTap`：旁白开着时传 true，念完由玩家自己往下走。已经有一站在走时什么都不做。
    public func begin(stop: Int, lines: [String], waitsForTap: Bool = false, onEnter: @escaping (Int) -> Void) {
        switch machine.begin(stop: stop, lines: lines, waitsForTap: waitsForTap, at: now) {
        case .ignored: return
        case .enter: onEnter(stop)
        case .telling:
            self.onEnter = onEnter
            telling = stop
            let stay = StoryArrival.stay(StoryArrival.spoken(lines))
            clock = Task { [weak self] in
                do {
                    try await Task.sleep(for: .seconds(StoryArrival.deafness))
                    self?.canSkip = true
                    guard !waitsForTap else { return }
                    try await Task.sleep(for: .seconds(stay - StoryArrival.deafness))
                    // 睡醒可能比钟早一点点，没到就再等一下。
                    while let self, self.telling == stop {
                        self.take(self.machine.tick(at: self.now))
                        try await Task.sleep(for: .milliseconds(30))
                    }
                } catch {}
            }
        }
    }

    public func skip() { take(machine.tap(at: now)) }
    /// 这几句早听过了，不用等。
    public func enter() { take(machine.enter()) }

    /// 题收起来了，或者离开了这一页（离开时还没进题，就不再进了）。
    public func reset() {
        clock?.cancel(); clock = nil; onEnter = nil
        machine.reset()
        telling = nil; canSkip = false
    }

    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    private func take(_ outcome: StoryArrival.Outcome) {
        guard case .enter(let stop) = outcome else { return }
        clock?.cancel()
        telling = nil; canSkip = false
        let enter = onEnter
        onEnter = nil
        clock = Task {
            do { try await Task.sleep(for: .seconds(StoryArrival.settle)) } catch { return }
            enter?(stop)
        }
    }
}

/// 这一站自己的话，接在正文后面，一句一句淡入。进题之后留在原处，仍是正文。
public struct StoryStopTelling: View {
    private let stopID: Int
    private let lines: [String]
    @ObservedObject private var pacer: StoryArrivalPacer
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 轮到第几句了。
    @State private var turn = 0
    @AccessibilityFocusState private var focused: Bool

    public init(stopID: Int, lines: [String], pacer: StoryArrivalPacer) {
        self.stopID = stopID; self.lines = StoryArrival.spoken(lines); self.pacer = pacer
    }

    /// 滚动到这一句：`proxy.scrollTo(StoryStopTelling.lastLine(id), anchor: StoryStopTelling.rest)`。
    public static func lastLine(_ stopID: Int) -> String { "story-stop-\(stopID)-last" }
    public static let rest = UnitPoint(x: 0.5, y: StoryArrival.rest)

    private var live: Bool { pacer.telling == stopID }

    public var body: some View {
        VStack(alignment: .leading, spacing: StoryTextMetrics(look: skin.look, pal: skin.pal).gap) {
            ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                StoryTextView(text: line, revealed: false)
                    .environment(\.storyTextPace, i < turn ? .reading : .hold)
                    .id(i == lines.count - 1 ? Self.lastLine(stopID) : "story-stop-\(stopID)-\(i)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityFocused($focused)
        .accessibilityAddTraits(live ? .isButton : [])
        .accessibilityAction { pacer.skip() }
        .accessibilityAction(named: Text(StoryStopCopy.goOn.text(lang))) { pacer.skip() }
        .onAppear {
            if live { focused = true }
        }
        .task {
            guard !reduceMotion else { turn = lines.count; return }
            for i in lines.indices {
                turn = i + 1
                guard (try? await Task.sleep(for: .seconds(StoryArrival.lineGap))) != nil else { return }
            }
        }
    }
}

public extension View {
    /// 说话的时候，碰一下页面任何地方就不等了；这一碰不会落到底下的东西上。顶栏放在这一层外面，照常能点。
    func storyArrivalSkips(_ pacer: StoryArrivalPacer) -> some View { modifier(StoryArrivalSkips(pacer: pacer)) }
}

private struct StoryArrivalSkips: ViewModifier {
    @ObservedObject var pacer: StoryArrivalPacer
    func body(content: Content) -> some View {
        content.overlay {
            if pacer.canSkip {
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).onChanged { _ in pacer.skip() })
                    .accessibilityHidden(true)
            }
        }
    }
}
