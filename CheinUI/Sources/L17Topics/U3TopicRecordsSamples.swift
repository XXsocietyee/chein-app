import Foundation

#if DEBUG
/// The drawing's runs and cards (handoff/u3b/topic-records.html). Previews, CheinHost and tests only: release builds
/// never compile this file's content, so no sample run can reach a person.
enum U3TopicRecordsSamples {
    /// The drawing's theme when the route carries no topic. p11 is not bundled in the app, so the sample uses p7.
    static let themeTitle = L17Copy("雨夜末班车", "Last Bus in the Rain")
    static let themePicture = "gameplay/cover-9914301.jpg"
    static let topicID = 9915101

    /// Phone 1, newest first: the open run, then two finished ones.
    static let drawn: [U3TopicRecordsRun] = [
        U3TopicRecordsRun(sessionID: 1043, scene: "第二幕 · 码头", outcome: .unfinished, summary: nil, endedOn: nil),
        U3TopicRecordsRun(sessionID: 1042, scene: "第三幕 · 终点站", outcome: .titled("末班车没有停"), summary: "你把车票留给了她，自己走回了家。",
                          endedOn: U3TopicRecordsDay(year: 2026, month: 12, day: 12)),
        U3TopicRecordsRun(sessionID: 1037, scene: "第三幕 · 终点站", outcome: .titled("站台上的伞"), summary: "雨停以前，没有人回来拿。",
                          endedOn: U3TopicRecordsDay(year: 2026, month: 11, day: 28)),
    ]

    /// 27 runs: a full first page (20), then 7 more.
    static let many: [U3TopicRecordsRun] = drawn + (0..<24).map { (i: Int) -> U3TopicRecordsRun in
        let endings = ["站台上的伞", "末班车没有停", "桥下的灯"]
        let scenes = ["第一幕 · 车站", "第二幕 · 码头", "第三幕 · 终点站"]
        let untitled = i % 7 == 3
        let day = Calendar(identifier: .gregorian).date(byAdding: .day, value: -3 * i, to: DateComponents(calendar: Calendar(identifier: .gregorian), year: 2026, month: 11, day: 20).date ?? Date()) ?? Date()
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: day)
        return U3TopicRecordsRun(sessionID: 1030 - i, scene: scenes[i % 3], outcome: untitled ? (i == 10 ? .ended : .finished) : .titled(endings[i % 3]),
                                 summary: untitled ? nil : "雨停以前，没有人回来拿。",
                                 endedOn: U3TopicRecordsDay(year: parts.year ?? 2026, month: parts.month ?? 11, day: parts.day ?? 1))
    }

    static func page(_ runs: [U3TopicRecordsRun], before: Int?) -> U3TopicRecordsPage {
        let start = before.flatMap { cursor in runs.firstIndex { $0.sessionID == cursor }.map { $0 + 1 } } ?? 0
        let slice = Array(runs.dropFirst(start).prefix(U3TopicRecordsList.pageSize))
        return U3TopicRecordsPage(runs: slice, hasMore: slice.count == U3TopicRecordsList.pageSize)
    }

    /// Phone 2: 末班车没有停 with three numbers and two found endings.
    static func card(_ sessionID: Int, full: Bool = false, untitled: Bool = false) -> U3TopicRecordsCard {
        if untitled {
            return U3TopicRecordsCard(title: nil, summary: nil,
                                      values: [.init(name: .server("信任"), value: "4"), .init(name: .server("线索"), value: "1")])
        }
        let reached = sessionID == 1037 ? "站台上的伞" : "末班车没有停"
        let summary = sessionID == 1037 ? "雨停以前，没有人回来拿。" : "你把车票留给了她，自己走回了家。"
        return U3TopicRecordsCard(
            title: reached, summary: summary,
            values: [.init(name: .server("信任"), value: "7"), .init(name: .server("线索"), value: "3"), .init(name: .server("勋章"), value: "2")],
            items: full ? [.init(name: "旧车票", quantity: 1), .init(name: "黑伞", quantity: 1), .init(name: "硬币", quantity: 3)] : [],
            medals: full ? [.init(name: "守约的人", quantity: 1), .init(name: "夜行者", quantity: 1)] : [],
            epilogues: full ? [.init(name: "她", line: "后来她在码头开了一家小店，门口总放着一把伞。")] : [],
            exhibits: full ? ["1998 年的末班车时刻表", "一张没有剪过的车票"] : [],
            knownEndings: ["末班车没有停", "站台上的伞"],
            showsDiscoveredEndings: true
        )
    }

    /// The reader a review state starts from. Failure states are presets on the store; their 重试 reads this script.
    static func script(for state: String) -> U3TopicRecordsScript {
        let runs: [U3TopicRecordsRun]
        switch state {
        case "many", "more-error": runs = many
        case "only-unfinished": runs = [drawn[0]]
        case "empty": runs = []
        default: runs = drawn
        }
        return U3TopicRecordsScript(
            history: { before in
                try await Task.sleep(for: .milliseconds(450))
                return page(runs, before: before)
            },
            card: { sessionID in
                try await Task.sleep(for: .milliseconds(350))
                return card(sessionID, full: state == "full", untitled: state == "untitled")
            },
            replay: {
                try? await Task.sleep(for: .milliseconds(900))
                return state != "replay-failed"
            }
        )
    }

    /// A loaded list for presets (offline, more-error).
    static func loaded(_ runs: [U3TopicRecordsRun]) -> U3TopicRecordsList {
        var list = U3TopicRecordsList()
        list.apply(page(runs, before: nil))
        return list
    }
}
#endif
