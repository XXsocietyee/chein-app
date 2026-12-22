import CheinDesign
import CheinRoute
import Foundation

// MARK: - lead-group (带队) — data seam
//
// What exists on the server today (read, not called): `GET api/official/events/{id}/attendance/manage` gives the
// organizer the duty phone (`config.phone`, `config.role`), the check-in window and `serverNow`;
// `attendance-verify` checks one person in by their code; `GET api/play/contact?activityId=` gives the host contact.
// Core reads these in `OfficialAttendanceService`. What does not exist: the group's roster with first names and
// who checked in, the three counts, the evening's steps, and the message 原地等我 to the whole group.
// So no live source is registered: `CheinData.source` returns `.unavailable` and the page shows 还没开放 once, with a
// way back. The app registers a `LeadGroupSource` when the server has these (PR body, ## Needs from the server).

/// The page's data. One app file connects it to the server later.
@MainActor public protocol LeadGroupSource: AnyObject {
    /// The evening for `eventID`. Failures use `LeadGroupMessage` / `L09LoadMessage`.
    func leadGroupEvening(eventID: Int) async -> CheinLoad<LeadGroupEvening>
    /// One change, carrying its own id so a resend is taken once.
    func leadGroupSend(eventID: Int, _ item: LeadGroupEnvelope) async -> LeadGroupSendResult
    /// The signed-in account, so waiting changes are stored per account. Nil: nothing is stored on the phone.
    var leadGroupAccountID: String? { get }
}

public enum LeadGroupMessage {
    public static let signedOut = "lead-group.signed-out"
    public static let notOpen = "lead-group.not-open"
}

enum LeadGroupData {
    static let pageID = "lead-group"
}

#if DEBUG
/// Previews, CheinHost and unit tests only. Names are samples.
@MainActor final class LeadGroupSampleSource: LeadGroupSource {
    let state: String
    private(set) var sent: [LeadGroupEnvelope] = []

    init(state: String) { self.state = state }

    /// Samples never store anything.
    var leadGroupAccountID: String? { nil }

    static let names = ["林然", "乔乔", "周也", "小满", "阿宁", "老陈", "一一", "木子", "可可", "大山", "思远", "云朵"]
    static let selfIn: Set<Int> = [0, 1, 4, 5, 6, 7, 8, 9]

    static var people: [LeadGroupPerson] {
        names.enumerated().map { LeadGroupPerson(id: "p\($0.offset)", name: $0.element, selfCheckedIn: selfIn.contains($0.offset)) }
    }

    static let steps: [LeadGroupStep] = [
        LeadGroupStep(id: "s1", at: "19:00", title: "集合点名", note: "外白渡桥南侧", count: .gather),
        LeadGroupStep(id: "s2", at: "19:20", title: "讲安全", note: "跟紧，过马路一起走"),
        LeadGroupStep(id: "s3", at: "19:30", title: "出发", note: "12 人，周屿走最后"),
        LeadGroupStep(id: "s4", at: "20:10", title: "第 3 站", note: "街角酒馆，先进店再点名", count: .stop),
        LeadGroupStep(id: "s5", at: "21:10", title: "散场点名", note: "地铁口，看着大家进站", count: .end),
    ]

    static func evening(for state: String) -> LeadGroupEvening {
        let all = Set(people.map(\.id))
        let selfIDs = Set(people.filter(\.selfCheckedIn).map(\.id))
        var here: [LeadGroupCount: Set<String>] = [.gather: selfIDs.union(["p10", "p11"]), .stop: [], .end: []]
        var done = 1
        switch state {
        case "all-here": here[.gather] = all
        case "last-count": here = [.gather: all, .stop: all, .end: all]; done = 4
        case "plan", "stop", "holding", "no-duty-phone": here[.gather] = all; done = 2
        case "stopped", "stop-failed": here[.gather] = all; done = 3
        case "plan-done": here = [.gather: all, .stop: all, .end: all]; done = steps.count
        case "before-start": here[.gather] = selfIDs; done = 0
        case "offline": here[.gather]?.remove("p11")
        default: break
        }
        return LeadGroupEvening(eventID: 1, people: people, steps: steps, stopNumber: 3, here: here, done: done,
                                dutyName: state == "no-duty-phone" ? nil : "周屿",
                                dutyPhone: state == "no-duty-phone" ? nil : "+86 000 0000 0000",
                                region: "CN")
    }

    /// The sample clock, so each state reads like the drawing.
    static func now(for state: String) -> Int? {
        switch state {
        case "before-start": return LeadGroupClock.minutes("18:40")
        case "last-count": return LeadGroupClock.minutes("21:12")
        case "plan-done": return LeadGroupClock.minutes("21:20")
        case "stopped", "stop-failed": return LeadGroupClock.minutes("19:52")
        default: return LeadGroupClock.minutes("19:24")
        }
    }

    func leadGroupEvening(eventID: Int) async -> CheinLoad<LeadGroupEvening> {
        switch state {
        case "loading": return .loading
        case "error": return .failed(message: "")
        case "no-permission": return .failed(message: L09LoadMessage.noPermission)
        case "signed-out": return .failed(message: LeadGroupMessage.signedOut)
        case "not-open": return .failed(message: LeadGroupMessage.notOpen)
        default: return .loaded(Self.evening(for: state))
        }
    }

    func leadGroupSend(eventID: Int, _ item: LeadGroupEnvelope) async -> LeadGroupSendResult {
        if state == "offline" || state == "stop-failed" { return .offline }
        sent.append(item)
        if case .stop = item.change { return .sent(recipients: Self.names.count) }
        return .sent(recipients: nil)
    }
}
#endif
