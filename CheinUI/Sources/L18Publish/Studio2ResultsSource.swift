import CheinRoute
import Foundation

// studio2-results · where the page reads from. None of these routes are on the server yet (R2-RULES § Server):
// the live source reports "not open yet", the sample source exists in DEBUG only, and re-test plans stay on the device.
// There is no server comparison of two versions: the page reads each version's week and compares on the device.

public enum Studio2ResultsFailure: Error, Equatable, Sendable {
    /// The results route is not on the server yet.
    case notOpenYet
    case signedOut
    case unavailable
}

/// What studio2-results needs from the server, per draft (story) and version.
public protocol Studio2ResultsSource: Sendable {
    /// Account whose drafts and plans this device may read; nil when signed out.
    var accountID: String? { get }
    /// Published versions, oldest first. Empty when nothing is published.
    func versions(draftID: String) async throws -> [Int]
    /// The version's latest closed week, or nil when it has none yet.
    func week(draftID: String, version: Int) async throws -> Studio2ResultsWeek?
}

/// The app's registered source (`CheinData.register(Studio2ResultsSourceBox.self, …)`), when there is one.
public final class Studio2ResultsSourceBox: @unchecked Sendable {
    public let source: any Studio2ResultsSource

    public init(_ source: any Studio2ResultsSource) {
        self.source = source
    }
}

/// The real build until the server has the routes: every read says not open yet.
public struct Studio2ResultsLiveSource: Studio2ResultsSource {
    public init() {}

    public var accountID: String? { nil }

    public func versions(draftID: String) async throws -> [Int] {
        throw Studio2ResultsFailure.notOpenYet
    }

    public func week(draftID: String, version: Int) async throws -> Studio2ResultsWeek? {
        throw Studio2ResultsFailure.notOpenYet
    }
}

/// Re-test plans for one account, one JSON file per draft, next to the drafts.
public struct Studio2ResultsPlanStore: Sendable {
    private let folder: URL

    public init(accountID: String, root: URL? = nil) throws {
        let base = try root ?? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        guard Self.plain(accountID) else { throw Studio2DraftStore.Failure.invalidIdentifier }
        folder = base.appendingPathComponent("Studio2Results", isDirectory: true).appendingPathComponent(accountID, isDirectory: true)
    }

    public func plans(draftID: String) throws -> [Studio2ResultsPlan] {
        let url = try file(draftID)
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        return try JSONDecoder().decode([Studio2ResultsPlan].self, from: Data(contentsOf: url))
    }

    /// Adds the plan, or replaces the one with the same id.
    public func save(_ plan: Studio2ResultsPlan, draftID: String) throws {
        var all = try plans(draftID: draftID)
        if let i = all.firstIndex(where: { $0.id == plan.id }) { all[i] = plan } else { all.append(plan) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(all).write(to: try file(draftID), options: .atomic)
    }

    private func file(_ id: String) throws -> URL {
        guard Self.plain(id) else { throw Studio2DraftStore.Failure.invalidIdentifier }
        return folder.appendingPathComponent(id).appendingPathExtension("json")
    }

    private static func plain(_ id: String) -> Bool {
        !id.isEmpty && id.unicodeScalars.allSatisfy { $0.isASCII && (CharacterSet.alphanumerics.contains($0) || $0 == "-" || $0 == "_") }
    }
}

#if DEBUG
/// Previews, CheinHost and unit tests only. Never reachable in a Release build.
public struct Studio2ResultsSampleSource: Studio2ResultsSource {
    /// Which comparison the sample plan shows: reached, not reached, or a pending second version.
    public enum Comparison: Sendable { case reached, notReached, pending }

    public var comparison: Comparison
    public var published: Bool

    public init(comparison: Comparison = .reached, published: Bool = true) {
        self.comparison = comparison
        self.published = published
    }

    public var accountID: String? { "sample" }

    public static let draftID = "sample-bund"

    public static let draft = Studio2Draft(id: draftID, title: "外滩的信", chapters: [
        Studio2Chapter(id: "c1", title: "外滩源", blocks: [.text(Studio2Paragraph(runs: [Studio2Run("雨停的时候，你在外滩源 33 号门口捡到一封信。")])), .game(Studio2GameRef(templateID: 101, title: "密封信笺"))]),
        Studio2Chapter(id: "c2", title: "钟楼下", blocks: [.text(Studio2Paragraph(runs: [Studio2Run("信封里只有一张旧船票。")])), .game(Studio2GameRef(templateID: 102, title: "钟面数字"))]),
        Studio2Chapter(id: "c3", title: "靠窗的位子", blocks: [.text(Studio2Paragraph(runs: [Studio2Run("二楼靠窗的位子上，有人留了一杯还温着的茶。")])), .game(Studio2GameRef(templateID: 103, title: "九宫格拼图"))]),
        Studio2Chapter(id: "c4", title: "外白渡桥", blocks: [.text(Studio2Paragraph(runs: [Studio2Run("桥上的风很大。")])), .game(Studio2GameRef(templateID: 104, title: "拍照打卡"))]),
    ])

    public func plan() -> Studio2ResultsPlan {
        Studio2ResultsPlan(id: "sample-plan", chapterID: "c3", observedVersion: 2, observed: .few, change: .game,
                           beforeText: "寻找票根", afterText: "九宫格拼图",
                           targetVersion: 3, goal: comparison == .notReached ? .most : .half)
    }

    public func versions(draftID: String) async throws -> [Int] { published ? [1, 2, 3] : [] }

    public func week(draftID: String, version: Int) async throws -> Studio2ResultsWeek? {
        typealias C = Studio2ResultsChapterStats
        switch version {
        case 1:
            return Studio2ResultsWeek(version: 1, monday: "2026-11-30", started: .under5, finished: .pending,
                                      chapters: ["c1", "c2", "c3", "c4"].map { C(chapterID: $0) })
        case 2:
            return Studio2ResultsWeek(version: 2, monday: "2026-12-07", started: .from10, finished: .pending, chapters: [
                C(chapterID: "c1", passed: .most, wrong: .few, slow: .few, left: .noData, deepHint: .noData),
                C(chapterID: "c2", passed: .most, wrong: .few, slow: .few, left: .noData, deepHint: .noData),
                C(chapterID: "c3", passed: .few, wrong: .half, slow: .half, left: .few, deepHint: .noData),
                C(chapterID: "c4"),
            ])
        case 3:
            let third: Studio2ResultsShare = comparison == .pending ? .pending : .half
            return Studio2ResultsWeek(version: 3, monday: "2026-12-14", started: .from25, finished: .few, chapters: [
                // Chapter 1 is a sealed note: nobody can answer it wrong, so there is no wrong value.
                C(chapterID: "c1", passed: .most, wrong: nil, slow: .few, left: .noData, deepHint: Studio2ResultsShare.none),
                C(chapterID: "c2", passed: .most, wrong: .few, slow: .few, left: .noData, deepHint: .few),
                C(chapterID: "c3", passed: third, wrong: .few, slow: .few, left: .few, deepHint: .few),
                C(chapterID: "c4", passed: .half, wrong: .few, slow: .few, left: .noData, deepHint: .noData),
            ])
        default:
            return nil
        }
    }
}
#endif
