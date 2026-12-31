import Foundation
import SRCore

/// pages/play/utils/story-continuous.js and chapter-trail.js.
/// A reader may move through earlier chapters without moving the live cursor.
public struct StoryTrail: Equatable, Sendable {
    public enum Selection: Equatable, Sendable { case close, review(String), locked }
    public struct Entry: Equatable, Identifiable, Sendable {
        public let id: String, number: Int, name: String, selection: Selection
    }
    public let entries: [Entry]
    public let prior: [StoryChapter]
    public let index: Int

    public init(_ chapters: [StoryChapter], current: String) {
        let at = chapters.firstIndex { $0.id == current }
        index = (at ?? -1) + 1
        var past: [StoryChapter] = []
        entries = chapters.enumerated().map { i, chapter in
            let action: Selection
            if i == at {
                action = .close
            } else if i < (at ?? 0), chapter.readable, !chapter.blocks.isEmpty,
                      chapter.blocks.compactMap(\.stop).allSatisfy(\.isDone) {
                past.append(chapter)
                action = .review(chapter.id)
            } else {
                action = .locked
            }
            return Entry(id: chapter.id, number: chapter.number,
                         name: action == .locked ? "" : chapter.name, selection: action)
        }
        prior = past
    }

    /// L19 appends two station-owned text blocks. Fold only those exact keys.
    /// Keep authored text, rolls and cards in their original order.
    public static func folded(_ chapter: StoryChapter) -> StoryChapter {
        var out = chapter
        out.blocks = []
        var owner: (index: Int, key: String)?
        for block in chapter.blocks {
            if let pair = owner, ["story", "passed", "story#2", "passed#2"].contains(where: { pair.key + $0 == block.id }),
               case .text(let line) = block.kind, case .stop(var stop) = out.blocks[pair.index].kind {
                stop.review.append(line)
                out.blocks[pair.index].kind = .stop(stop)
                out.blocks[pair.index].events += block.events
                out.blocks[pair.index].pickupIDs.formUnion(block.pickupIDs)
                continue
            }
            if block.stop != nil { owner = nil }
            if let stop = block.stop, stop.isDone, block.id.hasSuffix(".stop") {
                owner = (out.blocks.count, String(block.id.dropLast(4)))
            }
            out.blocks.append(block)
        }
        return out
    }

    /// Keep the complete list for ordering, but never mount a later stop, its text or its actions.
    public static func visible(_ chapter: StoryChapter, road: RunState.Road? = nil) -> StoryChapter {
        var out = chapter
        out.blocks = []
        for block in chapter.blocks {
            if let stop = block.stop, !stop.isDone {
                // An earlier branch may have been passed over, without being solved.
                if let road, road.over || stop.id < road.now { continue }
                if road == nil || road?.now == stop.id { out.blocks.append(block) }
                break
            }
            out.blocks.append(block)
        }
        return out
    }

    public static func active(topic: Int?, carol: Bool, preview: Bool = false, mock: Bool = false) -> Bool {
        guard !carol, !preview, !mock else { return false }
        guard let topic else { return true }
        return !(9_920_001...9_923_100).contains(topic) || (topic - 9_920_001) % 100 != 0
    }
}

public enum StoryStartMode: String, Sendable {
    case desk = "DESK", alt = "ALT"
    public init?(_ wire: String?) {
        self.init(rawValue: (wire ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased())
    }
}

/// A missing position alone never authorizes a remote task (dice-lead.js).
public struct StoryDestination: Equatable, Sendable {
    public let pin: StoryGeo?
    public let title: String
    public let anywhere: Bool
    public let minutes: Int?

    public init(name: String, address: String?, hidden: Bool, point: StoryGeo?, meters: Int?,
                locationRequired: Bool? = nil, validationMethod: Int? = nil, runStartMode: String? = nil) {
        let place = hidden ? "" : (address ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let valid = point.flatMap { p -> StoryGeo? in
            guard abs(p.latitude) <= 90, abs(p.longitude) <= 180, p.latitude != 0, p.longitude != 0 else { return nil }
            return p
        }
        anywhere = locationRequired == false && validationMethod != 4 && validationMethod != 5 && point == nil
        pin = valid
        title = valid != nil && !place.isEmpty ? place : name
        minutes = valid == nil || StoryStartMode(runStartMode) == .desk ? nil : meters.flatMap { (1...4800).contains($0) ? ($0 + 79) / 80 : nil }
    }
}

/// A choice is bound to the displayed step. An unresolved write can only be retried.
public enum StoryChoiceAction: Equatable, Sendable {
    case choose(String), retry
    public static func resolve(_ option: String?, options: [String], pending: Bool, busy: Bool,
                               current: Bool) -> Self? {
        guard current, !busy else { return nil }
        if pending { return option == nil ? .retry : nil }
        guard let option, !option.isEmpty, options.contains(option) else { return nil }
        return .choose(option)
    }
}
