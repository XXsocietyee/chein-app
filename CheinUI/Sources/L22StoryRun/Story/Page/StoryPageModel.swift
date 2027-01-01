import Observation
import SRCore
import SRStory
import SwiftUI
#if os(iOS)
import UIKit
#endif

struct StoryPageMeasure: Equatable, Sendable { var offset: Double, content: Double }

/// 页面的滚动状态。滚动本身不重画整页：`progress`、`waiting`、`moves` 只有尾巴上的小视图读。
@MainActor @Observable final class StoryPageModel {
    static let nextID = StoryPageContext.nextCue

    private(set) var progress = 0.0
    private(set) var waiting = false
    private(set) var revealed: Set<String> = []
    /// 阅读位置变过几次；停下来 0.4 秒后存一次。
    private(set) var moves = 0
    /// 看得清的那几块（骰子算在它跟着的那句里）。进出屏幕才变。
    private(set) var visible: Set<String> = []
    /// 这一章已经往下读过了。
    private(set) var begun = false

    /// 背景跟着走的那个数，只有背景读。
    private(set) var shownOffset = 0.0
    private(set) var atEnd = false

    /// 正在往下读：「边走边听」收成小圆，停 0.9 秒再展开。
    private(set) var isReadingDown = false
    @ObservationIgnored private var calm: Task<Void, Never>?

    @ObservationIgnored private(set) var chapterID: String?
    @ObservationIgnored private(set) var scope: StoryPlaceScope?
    @ObservationIgnored private(set) var keeper = StoryPlaceKeeper(chapterID: "", saved: nil, layout: "")
    @ObservationIgnored private(set) var offset = 0.0
    /// 离开上一章时，那个名字停在屏幕的哪里。
    @ObservationIgnored private(set) var carryFrom: Double?
    /// 尽头那颗骰子在屏幕上的位置。
    @ObservationIgnored var dieSpot = CGRect.zero
    /// 尽头那个名字自己有多高；它在按钮里上下居中。
    @ObservationIgnored var nameHeight: Double?
    /// 上面盖着题目或别的东西。过一会儿再问时要最新的，所以记在这里。
    @ObservationIgnored var isCovered = false
    @ObservationIgnored let hand = StoryHand()
    @ObservationIgnored private var way = StoryPageWay(openedAt: 0, pending: nil)
    @ObservationIgnored private var frames: [String: [String: StoryRowFrame]] = [:]
    @ObservationIgnored private var content = 0.0
    @ObservationIgnored var history: [String] = []
    static let live = "story.live.heading"
    @ObservationIgnored private var seen: Set<String> = []

    private var now: Double { ProcessInfo.processInfo.systemUptime }

    /// 换章，或者换了账号、换了一局。`saved` 只在第一次进来和换人换局时读；接着滑进来的新一章从头开始。
    func open(_ chapter: StoryChapter, hold: Int?, scope next: StoryPlaceScope?, layout: String, saved: (StoryPlaceScope) -> StoryReadingPlace?) {
        guard chapter.id != chapterID || next != scope else { return }
        let place = chapterID == nil || next != scope ? next.flatMap(saved) : nil
        chapterID = chapter.id; scope = next; carryFrom = nil
        frames = frames.filter { $0.key == chapter.id }
        keeper = StoryPlaceKeeper(chapterID: chapter.id, saved: place, layout: layout)
        way.open(at: now, pending: hold)
        offset = 0; shownOffset = 0; atEnd = false; progress = 0; waiting = false; revealed = []; seen = []; visible = []; begun = false
    }

    private func moved(down: Bool) {
        if down, !isReadingDown { isReadingDown = true }
        guard isReadingDown else { return }
        calm?.cancel()
        calm = Task { [weak self] in
            guard (try? await Task.sleep(for: .milliseconds(900))) != nil else { return }
            self?.isReadingDown = false
        }
    }

    func setPending(_ id: Int?) { way.setPending(id) }

    /// 内容坐标里的位置。换章时新一章的行可能比 `open` 先量好，所以按章分开放。
    func measured(_ frame: StoryRowFrame, chapterID: String, layout: StoryPageLayout) {
        frames[chapterID, default: [:]][frame.id] = frame
        if chapterID == self.chapterID { reveal(layout) }
    }

    func frame(_ id: String) -> StoryRowFrame? { chapterID.flatMap { frames[$0]?[id] } }
    func ordered(_ rows: [StoryPageRow]) -> [StoryRowFrame] { history.compactMap { frame($0) } + rows.compactMap { frame($0.id) } }

    func scrolled(_ m: StoryPageMeasure, rows: [StoryPageRow], layout: StoryPageLayout, signature: String) {
        if m.offset != offset, begun { moved(down: m.offset > offset) }
        offset = m.offset; content = m.content
        atEnd = content > 0 && offset + layout.height >= content - 20
        if abs(shownOffset - offset) >= 0.5 { shownOffset = offset }
        if let next = frame(Self.nextID) {
            let end = content - layout.height
            let p = layout.progress(nextTop: next.top - offset, rest: next.top - end)
            way.scrolled(offset: offset, progress: p, atBottom: offset >= end - 3, touch: hand.touch, at: now)
            publish()
        }
        reveal(layout)
        if !begun, offset > 8 { begun = true }
        let now = Set(rows.filter { row in frame(row.id).map { layout.visible(top: $0.top, height: $0.height, offset: offset) } ?? false }.flatMap { [$0.id] + $0.tails.map(\.id) })
        if now != visible { visible = now }
        if keeper.scrolled(frames: ordered(rows), offset: offset, line: layout.line, layout: signature) { moves += 1 }
    }

    func restoreTarget(rows: [StoryPageRow], layout: StoryPageLayout, signature: String) -> Double? {
        keeper.relayout(signature)
        let frames = ordered(rows)
        guard content > 0, frames.count == history.count + rows.count else { return nil }
        if keeper.place.blockID == nil, let live = frame(Self.live) {
            return reachable(live.top, height: layout.height)
        }
        return keeper.settled(frames: frames, rows: history.count + rows.count, line: layout.line, maxOffset: content - layout.height)
    }
    func restored() { keeper.restored() }
    /// 滚得到的位置：不超过一章的头和尾。
    func reachable(_ y: Double, height: Double) -> Double { min(max(0, y), max(0, content - height)) }

    func tick(auto: Bool) -> StoryPageWay.Outcome? { note(way.tick(touch: hand.touch, auto: auto, at: now)) }
    func tap() -> StoryPageWay.Outcome? { note(way.tap(at: now)) }

    /// 刚好整颗进到屏幕当中、还没报过的骰子。
    func newlySeen(_ rows: [StoryPageRow], layout: StoryPageLayout) -> [String] {
        rows.flatMap { row -> [String] in
            guard let f = frame(row.id), layout.inFocus(top: f.top + f.height - layout.dieSlot, height: layout.dieSlot, offset: offset) else { return [] }
            return row.tails.compactMap { tail in
                guard case .entry = tail.kind, seen.insert(tail.id).inserted else { return nil }
                return tail.id
            }
        }
    }

    private func note(_ outcome: StoryPageWay.Outcome?) -> StoryPageWay.Outcome? {
        if outcome == .enter { carryFrom = frame(Self.nextID).map { StoryCarry.nameTop(rowTop: $0.top - offset, rowHeight: $0.height, nameHeight: nameHeight ?? $0.height) } }
        publish()
        return outcome
    }
    private func publish() {
        if abs(way.progress - progress) > 0.002 || way.progress == 1 && progress != 1 { progress = way.progress }
        if way.waiting != waiting { waiting = way.waiting }
    }
    private func reveal(_ layout: StoryPageLayout) {
        guard let chapterID, let all = frames[chapterID] else { return }
        let fresh = all.values.filter { !revealed.contains($0.id) && layout.revealed(top: $0.top, offset: offset) }.map(\.id)
        if !fresh.isEmpty { revealed.formUnion(fresh) }
    }
}

/// 手指在不在屏幕上。直接问系统的滚动视图，iOS 17 和 26 一个写法。
@MainActor final class StoryHand {
    #if os(iOS)
    weak var scroll: UIScrollView?
    var touch: StoryPageWay.Touch {
        guard let scroll else { return .none }
        return scroll.isTracking ? .finger : scroll.isDecelerating ? .coast : .none
    }
    /// 正滑着的马上停下。
    func stop() { if let scroll, scroll.isDecelerating || scroll.isDragging { scroll.setContentOffset(scroll.contentOffset, animated: false) } }
    #else
    var touch: StoryPageWay.Touch { .none }
    func stop() {}
    #endif
}

#if os(iOS)
/// 放在滚动内容背后，只用来找到外面那个滚动视图。不占位、不接触摸、旁白看不见。
struct StoryHandProbe: UIViewRepresentable {
    let hand: StoryHand
    func makeUIView(context: Context) -> StoryHandProbeView {
        let view = StoryHandProbeView()
        view.hand = hand
        view.isUserInteractionEnabled = false
        view.accessibilityElementsHidden = true
        return view
    }
    func updateUIView(_ view: StoryHandProbeView, context: Context) { view.hand = hand }
}

final class StoryHandProbeView: UIView {
    var hand: StoryHand?
    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        var up = superview
        while let view = up, !(view is UIScrollView) { up = view.superview }
        hand?.scroll = up as? UIScrollView
    }
}
#endif
