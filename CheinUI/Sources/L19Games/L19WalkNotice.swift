import CheinDesign
import SwiftUI

// What the live play page says while the player walks (play-session.js, tools row 到点提醒: 快到下一站时轻震一下). The app
// follows the position (App/PlayLiveWalk.swift) and puts one line on `L19WalkBoard`; the page says it with its own
// outcome line (`L19Session.report`): one light tap that follows 触感反馈, read out by VoiceOver, no sound.

/// A stop the player still has to reach, and how far it is now.
public struct L19WalkStop: Equatable, Sendable {
    public let id: Int
    public let name: String
    public let meters: Double

    public init(id: Int, name: String, meters: Double) {
        self.id = id
        self.name = name
        self.meters = meters
    }
}

public struct L19WalkLine: Equatable, Sendable {
    /// The stop this line speaks of; nil for a line of the route itself.
    public let stopID: Int?
    public let text: CheinCopy

    public static func near(_ stop: L19WalkStop) -> L19WalkLine {
        let name = stop.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = name.isEmpty
            ? CheinCopy(zh: "快到下一站了", en: "Your next stop is close by")
            : CheinCopy(zh: "快到「\(name)」了", en: "\(name) is close by")
        return L19WalkLine(stopID: stop.id, text: text)
    }

    /// The author's own words for a place on the way; nil when there are none.
    public static func egg(_ words: String) -> L19WalkLine? {
        let trimmed = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let short = trimmed.count > longest ? String(trimmed.prefix(longest)) + "…" : trimmed
        return L19WalkLine(stopID: nil, text: CheinCopy(zh: short, en: short))
    }

    /// The line stands for a few seconds and must fit the page at the largest text.
    static let longest = 60
}

/// Which stops of a run were announced already: each one once, and never two within a minute.
public struct L19WalkMemory: Equatable, Sendable {
    static let pause: TimeInterval = 60
    private var run = ""
    private var told: Set<Int> = []
    private var lastAt: Date?

    public init() {}

    /// The nearest stop within `radius` that was not announced in this run; it counts as announced from now on.
    public mutating func next(run: String, stops: [L19WalkStop], radius: Double, now: Date) -> L19WalkStop? {
        if self.run != run {
            self.run = run
            told = []
            lastAt = nil
        }
        if let lastAt, now.timeIntervalSince(lastAt) < Self.pause { return nil }
        let near = stops.filter { $0.meters.isFinite && $0.meters >= 0 && $0.meters <= radius && !told.contains($0.id) }
        guard let stop = near.min(by: { $0.meters < $1.meters }) else { return nil }
        told.insert(stop.id)
        lastAt = now
        return stop
    }
}

/// The one line waiting for the page. Nothing new is put up while a line still waits.
@MainActor @Observable public final class L19WalkBoard {
    public static let shared = L19WalkBoard()
    public private(set) var line: L19WalkLine?

    init() {}

    public func post(_ next: L19WalkLine) {
        if line == nil { line = next }
    }

    public func clear() {
        if line != nil { line = nil }
    }
}

/// On the live play page: says the waiting line once nothing covers the page.
struct L19WalkNotices: ViewModifier {
    /// A sheet only the page knows of (the tools).
    let covered: Bool
    @EnvironmentObject private var model: L19Session

    private var ready: L19WalkLine? {
        guard !covered, model.liveStop == nil, model.liveChapter == nil, model.sheet == nil, model.dialog == nil,
              model.seal == nil, model.pushes.isEmpty, model.outcome == nil else { return nil }
        return L19WalkBoard.shared.line
    }

    func body(content: Content) -> some View {
        content.onChange(of: ready, initial: true) { _, line in
            guard let line else { return }
            model.report(line.text, haptic: .light)
            L19WalkBoard.shared.clear()
        }
    }
}
