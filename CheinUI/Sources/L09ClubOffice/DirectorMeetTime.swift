import CheinDesign
import CheinRoute
import Foundation
import SwiftUI

/// 集合时间 on the live console, as the mini-program's topic director has it (pages/club/topic-detail
/// `openOpsTimeSheet` / `confirmOpsTime`): the row shows the session's meeting time while the session has not ended;
/// 修改 opens the system date and time pickers in the place's zone; 保存 sends one request. The row is locked once
/// the session has sign-ups or the server said it is sold. The page never changes the time itself: after an answer
/// it reads the event again.

/// The session's meeting time as the event read gives it.
public struct L09DirMeetTime: Sendable, Equatable {
    public let instant: Date
    /// The place's zone (`L09EventOpsZone.displayZone`); the pickers and the row use it, never the phone's.
    public let zone: TimeZone
    /// Sign-ups on the event read; nil when it sends none.
    public let registrations: Int?

    public init(instant: Date, zone: TimeZone, registrations: Int?) {
        self.instant = instant
        self.zone = zone
        self.registrations = registrations
    }
}

/// Whether the organizer heard about the change, from the server's receipt.
public enum L09DirMeetNotice: Sendable, Equatable {
    /// Saved and logged; the organizer was not notified.
    case loggedOnly
    /// The receipt does not say.
    case unconfirmed
}

public enum L09DirMeetOutcome: Sendable, Equatable {
    case saved(L09DirMeetNotice)
    /// The server refused it; `message` is its short Chinese sentence when it is safe to show.
    case refused(message: String?)
    /// Refused because the session is sold: the row locks.
    case sold(message: String?)
    /// The answer got lost: the change may or may not be saved.
    case unclear
    /// Nothing was sent (signed out, another account, the route is closed, a request still running).
    case unavailable
}

@MainActor public protocol L09DirectorMeetTime: AnyObject {
    /// The meeting time of this session; nil when the read fails or carries no time.
    func l09MeetRead(activityID: Int) async -> L09DirMeetTime?
    /// Sends `startDate` (`yyyy-MM-dd HH:mm:ss`, China time) for this session: one request.
    func l09MeetSave(activityID: Int, startDate: String) async -> L09DirMeetOutcome
}

/// The rules of the row, without drawing (tested in `DirectorMeetTimeTests`).
public enum L09DirMeetPlan {
    static let soldCode: String = "CLUB_OPS_SOLD_LOCKED"
    static let loggedOnly: String = "LOGGED_ONLY"

    /// Shown only while the session has not ended and the read has a time.
    static func shows(_ stage: L09DirStage?, meet: L09DirMeetTime?) -> Bool {
        guard let stage, stage != .ended else { return false }
        return meet != nil
    }

    /// 已有报名，时间地点不可改: sign-ups on the read, or the server said it is sold.
    static func locked(_ meet: L09DirMeetTime, soldSaid: Bool) -> Bool {
        if soldSaid { return true }
        let count: Int = meet.registrations ?? 0
        return count > 0
    }

    /// The server reads `startDate` as China wall time, whatever the place's zone is.
    static func wire(_ instant: Date) -> String {
        let parts: (date: String, time: String) = L09EventOpsZone.civil(instant, in: L09EventOpsZone.china)
        return parts.date + " " + parts.time + ":00"
    }

    /// A picked day and clock time at the place, as an instant (nil for a time the place's clock skips).
    static func instant(date: String, time: String, zone: TimeZone) -> Date? {
        L09EventOpsZone.instant(date: date, time: time, zone: zone)
    }

    /// The row's value: 「1月5日 周二 10:00」 at the place, with the zone's short name when it is not the phone's.
    static func shown(_ meet: L09DirMeetTime, phone: TimeZone = .current) -> CheinCopy {
        let text: (zh: String, en: String) = L09EventOpsZone.sessionText(meet.instant, zone: meet.zone, phone: phone)
        return CheinCopy(zh: text.zh, en: text.en)
    }

    /// The answer to the one request. A 2xx envelope with code 200 is saved; another code, or a 4xx other than 408,
    /// is a refusal; anything else may have been saved.
    public static func outcome(status: Int, code: Int?, errorCode: String?, message: String?,
                        organizerNotified: Bool?, noticeReceipt: String?) -> L09DirMeetOutcome {
        if status == 401 || code == 401 { return .unavailable }
        let definite: Bool = (400..<500).contains(status) && status != 408
        if (200..<300).contains(status) {
            guard let code else { return .unclear }
            if code == 200 {
                let logged: Bool = organizerNotified == false && noticeReceipt == loggedOnly
                return .saved(logged ? .loggedOnly : .unconfirmed)
            }
        } else if !definite {
            return .unclear
        }
        let line: String? = refusalLine(message)
        return errorCode == soldCode ? .sold(message: line) : .refused(message: line)
    }

    /// The server's sentence when it is short Chinese text with no engineering words, else nil.
    static func refusalLine(_ raw: String?) -> String? {
        let text: String = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= 80,
              text.range(of: #"(?:/api/|exception|\.java\b|\bselect\b|[A-Z][A-Z0-9]*_[A-Z0-9_]+|\d{3,})"#,
                         options: [.regularExpression, .caseInsensitive]) == nil,
              text.unicodeScalars.contains(where: { (scalar: Unicode.Scalar) -> Bool in (0x4E00...0x9FFF).contains(scalar.value) }) else { return nil }
        return text
    }

    /// The toast and the line under the row; nil when nothing is said.
    static func report(_ outcome: L09DirMeetOutcome) -> (title: CheinCopy, line: CheinCopy?, haptic: CheinHaptic) {
        switch outcome {
        case .saved(.loggedOnly):
            return (CheinCopy(zh: "集合时间已更新", en: "Meeting time updated"),
                    CheinCopy(zh: "已保存并留痕，未通知发起人", en: "Saved and logged. The organizer wasn't notified"), .success)
        case .saved(.unconfirmed):
            return (CheinCopy(zh: "集合时间已更新", en: "Meeting time updated"),
                    CheinCopy(zh: "已保存，通知状态未确认", en: "Saved. Notice status not confirmed"), .success)
        case .refused(let message), .sold(let message):
            return (CheinCopy(zh: "集合时间没改成", en: "Meeting time not changed"),
                    CheinCopy(zh: message ?? "请稍后再试", en: "The change wasn't accepted"), .warning)
        case .unclear:
            return (CheinCopy(zh: "结果未确认", en: "Outcome unknown"),
                    CheinCopy(zh: "已重新读取当前时间", en: "The current time was read again"), .warning)
        case .unavailable:
            return (CheinCopy(zh: "当前不能修改", en: "Can't change it now"), nil, .warning)
        }
    }

    /// After these answers the row reads the event again.
    static func readsAgain(_ outcome: L09DirMeetOutcome) -> Bool {
        switch outcome {
        case .saved, .sold, .unclear: return true
        case .refused, .unavailable: return false
        }
    }
}

/// The 集合时间 row and its sheet. Hidden while the read has no time or the session has ended.
struct L09DirMeetSection: View {
    let source: L09DirectorMeetTime
    let activityID: Int
    let stage: L09DirStage
    /// The console's own write is open (sending or lost): nothing here may be sent meanwhile.
    let consoleLocked: Bool
    /// Reads the console again after an answer.
    let onAnswered: () async -> Void

    @State private var meet: L09DirMeetTime?
    @State private var soldSaid = false
    @State private var editing = false
    @State private var draft = Date()
    @State private var busy = false
    @State private var line: CheinCopy?
    @State private var lineIsError = false

    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang

    var body: some View {
        // A container that is there before the first read, so its read starts.
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: 0)
            if let meet, L09DirMeetPlan.shows(stage, meet: meet) {
                row(meet)
            }
        }
        .task(id: activityID) { await load() }
        .clubSheet(isPresented: $editing) { sheet }
    }

    private func load() async {
        let next: L09DirMeetTime? = await source.l09MeetRead(activityID: activityID)
        withAnimation(CheinMotion.push) { meet = next }
    }

    private func row(_ meet: L09DirMeetTime) -> some View {
        let locked: Bool = L09DirMeetPlan.locked(meet, soldSaid: soldSaid)
        let blocked: Bool = locked || busy || consoleLocked
        return VStack(alignment: .leading, spacing: 0) {
            L09DirSection(title: CheinCopy(zh: "集合时间", en: "Meeting time"))
            OfficeCard {
                OfficeLine(title: L09DirMeetPlan.shown(meet).text(lang),
                           subtitle: locked ? CheinCopy(zh: "已有报名，时间地点不可改", en: "Sign-ups exist. Time and place are locked").text(lang) : nil,
                           value: locked ? nil : CheinCopy(zh: "修改", en: "Edit").text(lang),
                           action: blocked ? nil : { open(meet) })
            }
            if let line {
                OfficeText(copy: line, style: .footnote, color: lineIsError ? CheinColor.destructive : CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.s)
            }
        }
    }

    private func open(_ meet: L09DirMeetTime) {
        guard !busy, !consoleLocked, !L09DirMeetPlan.locked(meet, soldSaid: soldSaid) else { return }
        draft = meet.instant
        line = nil
        editing = true
    }

    private var sheet: some View {
        let zone: TimeZone = meet?.zone ?? L09EventOpsZone.china
        let changed: Bool = meet.map { (current: L09DirMeetTime) -> Bool in
            L09DirMeetPlan.wire(current.instant) != L09DirMeetPlan.wire(draft)
        } ?? false
        return OfficeTallSheet(title: CheinCopy(zh: "修改集合时间", en: "Change meeting time")) {
            DatePicker(CheinCopy(zh: "集合日期", en: "Date").text(lang), selection: $draft, displayedComponents: .date)
                .frame(minHeight: CheinHit.minimum)
                .tint(CheinColor.textPrimary)
            DatePicker(CheinCopy(zh: "集合时间", en: "Time").text(lang), selection: $draft, displayedComponents: .hourAndMinute)
                .frame(minHeight: CheinHit.minimum)
                .tint(CheinColor.textPrimary)
            if zone.identifier != TimeZone.current.identifier {
                OfficeText(copy: CheinCopy(zh: "当地时间 \(zone.identifier)", en: "Local time, \(zone.identifier)"),
                           style: .footnote, color: CheinColor.textSecondary)
            }
        } dock: {
            CheinButton(busy ? CheinCopy(zh: "正在保存", en: "Saving").text(lang) : CheinCopy(zh: "保存", en: "Save").text(lang),
                        enabled: changed && !busy && !consoleLocked, haptic: .light) {
                save()
            }
        }
        .environment(\.timeZone, zone)
    }

    private func save() {
        guard !busy, !consoleLocked else { return }
        let startDate: String = L09DirMeetPlan.wire(draft)
        busy = true
        Task { @MainActor in
            let outcome: L09DirMeetOutcome = await source.l09MeetSave(activityID: activityID, startDate: startDate)
            busy = false
            if case .sold = outcome { soldSaid = true }
            let said: (title: CheinCopy, line: CheinCopy?, haptic: CheinHaptic) = L09DirMeetPlan.report(outcome)
            editing = false
            line = said.line
            switch outcome {
            case .refused, .sold: lineIsError = true
            default: lineIsError = false
            }
            office.report(said.title, said.haptic)
            if L09DirMeetPlan.readsAgain(outcome) {
                await onAnswered()
                await load()
            }
        }
    }
}
