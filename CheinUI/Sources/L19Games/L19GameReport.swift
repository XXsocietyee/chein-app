import CheinDesign
import CheinRoute
import Foundation
import SwiftUI

// G6 (docs/games/GAME-HOST-1222.md): report a problem with one of the owner's city games.
//
// One sheet: which game, what went wrong, an optional note, send. It sends `POST /api/support/ticket` (chengyin master
// `ApiSupportController`: form fields `type`, `contact`, `orderId`, `content`; guests allowed). The server
// (`CmsSupportTicketServiceImpl`) requires `contact` (1–120 characters) and `content` (1–2000), so the sheet asks for a
// way to reach the player and says why. `type` is `consult` (accepted: consult, refund, complaint, report).
// The answer's `ticketNo` is shown. Sending, failed (the text stays, try again) and sent are visible states; one tap
// sends at most once. The app sends through `L19GameReportSending` (App/CheinDataL19ReportLive.swift); nothing is
// logged.

/// The three city games a report can be about.
public enum L19ReportGame: String, CaseIterable, Sendable {
    case monopoly
    case mist
    case orienteering

    /// The game a page shows; nil for pages that are not one of the city games.
    public static func from(pageID: String?) -> L19ReportGame? {
        switch pageID {
        case "monopoly": return .monopoly
        case "city-fog": return .mist
        case "orienteering", "orient-world", "play-session": return .orienteering
        default: return nil
        }
    }

    public var title: CheinCopy {
        switch self {
        case .monopoly: return CheinCopy(zh: "城市大富翁", en: "City Monopoly")
        case .mist: return CheinCopy(zh: "城市迷雾", en: "City Fog")
        case .orienteering: return CheinCopy(zh: "城市定向", en: "City Orienteering")
        }
    }
}

public enum L19ReportReason: String, CaseIterable, Sendable {
    case wontOpen = "wont-open"
    case stuck
    case looksWrong = "looks-wrong"
    case soundWrong = "sound-wrong"
    case other

    public var title: CheinCopy {
        switch self {
        case .wontOpen: return CheinCopy(zh: "无法打开", en: "Won't open")
        case .stuck: return CheinCopy(zh: "无响应", en: "Not responding")
        case .looksWrong: return CheinCopy(zh: "画面异常", en: "Display problem")
        case .soundWrong: return CheinCopy(zh: "声音异常", en: "Sound problem")
        case .other: return CheinCopy(zh: "其他", en: "Other")
        }
    }
}

/// What the player filled in.
public struct L19ReportDraft: Sendable, Equatable {
    public var game: L19ReportGame?
    public var reason: L19ReportReason?
    public var note: String
    public var contact: String

    public init(game: L19ReportGame? = nil, reason: L19ReportReason? = nil, note: String = "", contact: String = "") {
        self.game = game
        self.reason = reason
        self.note = note
        self.contact = contact
    }
}

/// The first thing that keeps a draft from being sent.
public enum L19ReportMissing: Sendable, Equatable {
    case game
    case reason
    /// 其他 needs a note.
    case note
    case noteTooLong
    case contact
    case contactTooLong
}

public enum L19ReportPhase: Sendable, Equatable {
    case editing
    case sending
    case failed
    case sent(ticketNo: String)
}

/// The form the server reads (`@RequestParam`-style plain fields, urlencoded).
public struct L19GameReportTicket: Sendable, Equatable {
    public let type: String
    public let contact: String
    public let orderId: String
    public let content: String

    public init(type: String, contact: String, orderId: String, content: String) {
        self.type = type
        self.contact = contact
        self.orderId = orderId
        self.content = content
    }

    /// Fields in a fixed order.
    public var fields: [(name: String, value: String)] {
        [("type", type), ("contact", contact), ("orderId", orderId), ("content", content)]
    }

    /// `application/x-www-form-urlencoded` body; only RFC 3986 unreserved characters stay unescaped.
    public var formBody: String {
        fields.map { (field: (name: String, value: String)) -> String in
            L19GameReport.formEscape(field.name) + "=" + L19GameReport.formEscape(field.value)
        }.joined(separator: "&")
    }
}

public enum L19GameReportOutcome: Sendable, Equatable {
    case sent(ticketNo: String)
    case failed
}

/// Sends one report. The app registers the live sender (`CheinData.register((any L19GameReportSending).self, …)`).
@MainActor
public protocol L19GameReportSending: AnyObject {
    /// Called once per tap. `.sent` only when the server answered with a ticket number.
    func l19SendReport(_ ticket: L19GameReportTicket) async -> L19GameReportOutcome
}

public enum L19GameReport {
    public static let type = "consult"
    public static let noteLimit = 500
    public static let contactLimit = 120
    public static let contentLimit = 2000
    public static let ticketNoLimit = 40

    // MARK: Decisions

    public static func noteRequired(_ reason: L19ReportReason?) -> Bool { reason == .other }

    public static func cleaned(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func missing(_ draft: L19ReportDraft) -> L19ReportMissing? {
        if draft.game == nil { return .game }
        if draft.reason == nil { return .reason }
        let note = cleaned(draft.note)
        if noteRequired(draft.reason), note.isEmpty { return .note }
        if note.count > noteLimit { return .noteTooLong }
        let contact = cleaned(draft.contact)
        if contact.isEmpty { return .contact }
        // The server counts Java UTF-16 units.
        if contact.utf16.count > contactLimit || contact.contains(where: { $0.isNewline }) { return .contactTooLong }
        return nil
    }

    /// The send button works only for a complete draft that is not already sending or sent.
    public static func canSend(_ draft: L19ReportDraft, phase: L19ReportPhase) -> Bool {
        switch phase {
        case .editing, .failed: return missing(draft) == nil
        case .sending, .sent: return false
        }
    }

    /// The text the support team reads: game, page, reason, note, app and system version. Cut to the server's 2000
    /// UTF-16 units at a character boundary.
    public static func content(_ draft: L19ReportDraft, pageID: String?, topic: String? = nil, appVersion: String, system: String) -> String {
        var head: [String] = []
        if let game = draft.game { head.append("游戏 Game: \(game.title.zh) (\(game.rawValue))") }
        if let pageID, !pageID.isEmpty, pageID.count <= 40 { head.append("页面 Page: \(pageID)") }
        if let topic, !cleaned(topic).isEmpty { head.append("主题 Topic: \(cleaned(topic).prefix(80))") }
        if let reason = draft.reason { head.append("原因 Reason: \(reason.title.zh) (\(reason.rawValue))") }
        let tail: [String] = ["App: \(String(appVersion.prefix(40)))", "系统 OS: \(String(system.prefix(40)))"]
        let label = "说明 Note: "
        // The note gets what is left of the server's limit, so the game, reason and versions are never cut.
        let fixed = (head + tail).joined(separator: "\n").utf16.count + 1 + label.utf16.count
        let note = prefix(String(cleaned(draft.note).prefix(noteLimit)), utf16: max(0, contentLimit - fixed))
        let lines: [String] = head + (note.isEmpty ? [] : [label + note]) + tail
        return prefix(lines.joined(separator: "\n"), utf16: contentLimit)
    }

    /// The longest start of `text` (whole characters) that is at most `limit` UTF-16 units, as the server counts.
    public static func prefix(_ text: String, utf16 limit: Int) -> String {
        var units = 0
        var end = text.startIndex
        for index in text.indices {
            let next = text[index].utf16.count
            if units + next > limit { break }
            units += next
            end = text.index(after: index)
        }
        return String(text[text.startIndex..<end])
    }

    public static func ticket(_ draft: L19ReportDraft, pageID: String?, topic: String? = nil, appVersion: String, system: String) -> L19GameReportTicket {
        L19GameReportTicket(type: type, contact: cleaned(draft.contact), orderId: "",
                            content: content(draft, pageID: pageID, topic: topic, appVersion: appVersion, system: system))
    }

    /// `1.2.0 (345)` from the bundle's Info.plist values.
    public static func appVersion(short: Any?, build: Any?) -> String {
        let shortText = (short as? String).map(cleaned) ?? ""
        let buildText = (build as? String).map(cleaned) ?? ""
        switch (shortText.isEmpty, buildText.isEmpty) {
        case (false, false): return "\(shortText) (\(buildText))"
        case (false, true): return shortText
        case (true, false): return "(\(buildText))"
        case (true, true): return "?"
        }
    }

    public static func system(name: String, version: OperatingSystemVersion) -> String {
        "\(name) \(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
    }

    /// The ticket number in the server's answer `{"code":200,"msg":…,"data":{"ticketNo":"CK20261222-123456"}}`.
    /// nil for any other answer, a non-200 code, or a number that is empty, too long or has other characters.
    public static func ticketNo(from data: Data) -> String? {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let code = root["code"] as? NSNumber, CFGetTypeID(code) != CFBooleanGetTypeID(), code.intValue == 200,
              code.doubleValue == 200,
              let payload = root["data"] as? [String: Any],
              let raw = payload["ticketNo"] as? String else { return nil }
        let number = cleaned(raw)
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-")
        guard !number.isEmpty, number.count <= ticketNoLimit,
              number.unicodeScalars.allSatisfy({ (scalar: Unicode.Scalar) -> Bool in allowed.contains(scalar) }) else { return nil }
        return number
    }

    // MARK: Form encoding

    private static let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    public static func formEscape(_ text: String) -> String {
        text.addingPercentEncoding(withAllowedCharacters: unreserved) ?? ""
    }

    /// Reads an urlencoded body back into fields; nil when a pair is malformed or a name repeats.
    public static func formFields(_ body: String) -> [String: String]? {
        var fields: [String: String] = [:]
        for pair in body.split(separator: "&", omittingEmptySubsequences: false) {
            let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2,
                  let name = String(parts[0]).removingPercentEncoding,
                  let value = String(parts[1]).replacingOccurrences(of: "+", with: " ").removingPercentEncoding,
                  !name.isEmpty, fields[name] == nil else { return nil }
            fields[name] = value
        }
        return fields
    }

    // MARK: Sender

    /// The registered sender; in Debug previews and CheinHost (samples allowed) a sample that never leaves the device.
    @MainActor
    public static var sender: (any L19GameReportSending)? {
        if let live = CheinData.resolve((any L19GameReportSending).self) { return live }
        #if DEBUG
        if CheinData.samplesAllowed { return L19GameReportSample.shared }
        #endif
        return nil
    }

    /// The sheet for `CheinGameReportEntry` (About's row, where no game is chosen yet).
    @MainActor
    public static func sheet(pageID: String?, lang: CheinLang) -> AnyView {
        AnyView(L19GameReportSheet(pageID: pageID, lang: lang))
    }
}

/// Flow state for one sheet. `begin` is the only way into `.sending`, so a second tap while sending does nothing.
public struct L19ReportFlow: Sendable, Equatable {
    public private(set) var phase: L19ReportPhase = .editing

    public init() {}

    /// True when this tap may send `draft`; the phase is then `.sending`.
    public mutating func begin(_ draft: L19ReportDraft) -> Bool {
        guard L19GameReport.canSend(draft, phase: phase) else { return false }
        phase = .sending
        return true
    }

    /// Applies the sender's answer. Only a sending flow changes.
    public mutating func finish(_ outcome: L19GameReportOutcome) {
        guard phase == .sending else { return }
        switch outcome {
        case .sent(let number): phase = .sent(ticketNo: number)
        case .failed: phase = .failed
        }
    }
}

enum L19ReportCopy {
    static let title = CheinCopy(zh: "报告游戏问题", en: "Report a game problem")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let whichGame = CheinCopy(zh: "游戏", en: "Game")
    static let whatWrong = CheinCopy(zh: "问题类型", en: "Problem")
    static let noteLabel = CheinCopy(zh: "说明（选填）", en: "Note (optional)")
    static let noteLabelRequired = CheinCopy(zh: "说明（必填）", en: "Note (required)")
    static let notePlaceholder = CheinCopy(zh: "描述问题", en: "Describe the problem")
    static let noteTooLong = CheinCopy(zh: "最多 500 字", en: "Up to 500 characters")
    /// Phone or email only: both are declared in PrivacyInfo.xcprivacy. A WeChat ID would be a new declared data type.
    static let contactPlaceholder = CheinCopy(zh: "手机号或邮箱（必填）", en: "Phone or email (required)")
    /// Says what the phone number or email is used for; stays with the field.
    static let contactCaption = CheinCopy(zh: "仅用于回复", en: "Used only to reply")
    static let contactTooLong = CheinCopy(zh: "请输入手机号或邮箱", en: "Enter a phone number or email")
    static let send = CheinCopy(zh: "发送", en: "Send")
    static let sending = CheinCopy(zh: "发送中…", en: "Sending…")
    static let retry = CheinCopy(zh: "重试", en: "Try again")
    static let failed = CheinCopy(zh: "发送失败", en: "Not sent")
    static let sent = CheinCopy(zh: "已发送", en: "Sent")
    static let done = CheinCopy(zh: "完成", en: "Done")
    static let entry = CheinCopy(zh: "报告游戏问题", en: "Report a game problem")

    static func ticketNo(_ number: String) -> CheinCopy {
        CheinCopy(zh: "编号 \(number)", en: "Number \(number)")
    }

    /// What VoiceOver says when a send ends: the result is spoken, not only drawn.
    static func spoken(_ outcome: L19GameReportOutcome) -> CheinCopy {
        switch outcome {
        case .sent(let number):
            return CheinCopy(zh: "已发送，编号 \(number)", en: "Sent. Number \(number)")
        case .failed:
            return failed
        }
    }
}

/// The report sheet. `pageID` names the game when the player came from that game (recover-web); otherwise the sheet
/// asks which game.
@MainActor
struct L19GameReportSheet: View {
    let pageID: String?
    /// 从真的一局里来：是哪个主题、哪一场，写进内容。
    let topic: String?
    let lang: CheinLang
    @Environment(\.dismiss) private var dismiss
    @State private var draft: L19ReportDraft
    @State private var flow = L19ReportFlow()
    @State private var sentTick = 0
    @State private var failTick = 0
    private let fixedGame: L19ReportGame?

    init(pageID: String?, topic: String? = nil, lang: CheinLang) {
        self.pageID = pageID
        self.topic = topic
        self.lang = lang
        let game = L19ReportGame.from(pageID: pageID)
        fixedGame = game
        _draft = State(initialValue: L19ReportDraft(game: game))
    }

    private func t(_ copy: CheinCopy) -> String { copy.text(lang) }

    private var sending: Bool { flow.phase == .sending }

    var body: some View {
        NavigationStack {
            Group {
                if case .sent(let number) = flow.phase {
                    sentView(number)
                } else {
                    form
                }
            }
            .background(CheinPaper.ground)
            .navigationTitle(t(L19ReportCopy.title))
            .l19ReportInlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(t(L19ReportCopy.close)) { dismiss() }
                        .foregroundStyle(CheinPaper.ink)
                        .disabled(sending)
                }
            }
        }
        // A form with a text field opens full height (NATIVE-RULES §3.3 compose sheets; prototype rule owner 12-12).
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinPaper.ground)
        .interactiveDismissDisabled(sending)
        .environment(\.cheinLang, lang)
        .cheinHaptic(.success, trigger: sentTick)
        .cheinHaptic(.error, trigger: failTick)
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                if let fixedGame {
                    Text(t(fixedGame.title))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .accessibilityIdentifier("games.report.game")
                } else {
                    sectionTitle(L19ReportCopy.whichGame)
                    CheinPaperList(side: 0) {
                        ForEach(L19ReportGame.allCases, id: \.self) { (game: L19ReportGame) in
                            CheinPaperChoiceRow(t(game.title), isOn: draft.game == game, mark: .radio, separator: game != L19ReportGame.allCases.first) {
                                draft.game = game
                            }
                            .disabled(sending)
                            .accessibilityIdentifier("games.report.game.\(game.rawValue)")
                        }
                    }
                }
                sectionTitle(L19ReportCopy.whatWrong)
                CheinPaperList(side: 0) {
                    ForEach(L19ReportReason.allCases, id: \.self) { (reason: L19ReportReason) in
                        CheinPaperChoiceRow(t(reason.title), isOn: draft.reason == reason, mark: .radio, separator: reason != L19ReportReason.allCases.first) {
                            draft.reason = reason
                        }
                        .disabled(sending)
                        .accessibilityIdentifier("games.report.reason.\(reason.rawValue)")
                    }
                }
                Text(t(L19GameReport.noteRequired(draft.reason) ? L19ReportCopy.noteLabelRequired : L19ReportCopy.noteLabel))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink2)
                    .padding(.bottom, -CheinRadius.s)
                field(text: $draft.note,
                      placeholder: L19ReportCopy.notePlaceholder,
                      caption: noteIsError ? L19ReportCopy.noteTooLong : nil, captionIsError: noteIsError, lines: 4,
                      identifier: "games.report.note")
                field(text: $draft.contact, placeholder: L19ReportCopy.contactPlaceholder,
                      caption: contactCaption, captionIsError: L19GameReport.missing(draft) == .contactTooLong, lines: 1,
                      identifier: "games.report.contact")
                if flow.phase == .failed {
                    Label(t(L19ReportCopy.failed), systemImage: "exclamationmark.circle")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.destructive)
                        .accessibilityIdentifier("games.report.failed")
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
            .padding(.bottom, CheinSpace.cardGap)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(spacing: CheinRadius.xs) {
                if sending { ProgressView().tint(CheinPaper.ink) }
                CheinButton(t(buttonTitle), kind: canSend ? .primary : .secondary, enabled: canSend, haptic: .light,
                            identifier: "games.report.send", action: send)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.xs)
            // The bar's own top padding is CheinRadius.xs: the fade covers it first, then adds the rest of its band.
            .cheinBottomFade(overlapping: CheinRadius.xs)
        }
    }

    /// L19FitPage: centred while it fits, a scroll view at the largest text sizes, so 完成 is never cut.
    private func sentView(_ number: String) -> some View {
        L19FitPage {
            sentCard(number)
        }
    }

    private func sentCard(_ number: String) -> some View {
        VStack(spacing: CheinSpace.cardGap) {
            Spacer(minLength: 0)
            Image(systemName: "checkmark.circle.fill")
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinPaper.ink)
                .accessibilityHidden(true)
            Text(t(L19ReportCopy.sent))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
            Text(t(L19ReportCopy.ticketNo(number)))
                .font(.chein(.subhead))
                .monospacedDigit()
                .foregroundStyle(CheinPaper.ink2)
                .textSelection(.enabled)
                .accessibilityIdentifier("games.report.ticketNo")
            Spacer(minLength: 0)
            CheinButton(t(L19ReportCopy.done), haptic: .light, identifier: "games.report.done") { dismiss() }
        }
        .frame(maxWidth: .infinity)
        .padding(CheinSpace.side)
    }

    private var canSend: Bool { L19GameReport.canSend(draft, phase: flow.phase) }

    private var buttonTitle: CheinCopy {
        switch flow.phase {
        case .sending: return L19ReportCopy.sending
        case .failed: return L19ReportCopy.retry
        default: return L19ReportCopy.send
        }
    }

    private var noteIsError: Bool { L19GameReport.missing(draft) == .noteTooLong }

    private var contactCaption: CheinCopy {
        L19GameReport.missing(draft) == .contactTooLong ? L19ReportCopy.contactTooLong : L19ReportCopy.contactCaption
    }

    private func sectionTitle(_ copy: CheinCopy) -> some View {
        Text(t(copy))
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinPaper.ink2)
            .padding(.top, CheinRadius.xs)
            .accessibilityAddTraits(.isHeader)
    }

    private func field(text: Binding<String>, placeholder: CheinCopy, caption: CheinCopy?, captionIsError: Bool, lines: Int,
                       identifier: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            TextField(t(placeholder), text: text, axis: .vertical)
                .lineLimit(lines...(lines + 4))
                .font(.chein(.body))
                .foregroundStyle(CheinPaper.ink)
                .padding(CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.fieldHeight, alignment: .topLeading)
                .background(CheinPaper.fill, in: RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
                .disabled(sending)
                .accessibilityIdentifier(identifier)
            if let caption {
                Text(t(caption))
                    .font(.chein(.caption))
                    .foregroundStyle(captionIsError ? CheinColor.destructive : CheinPaper.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func send() {
        guard flow.begin(draft) else { return }
        let info = Bundle.main.infoDictionary
        #if os(iOS)
        let systemName = "iOS"
        #else
        let systemName = "macOS"
        #endif
        let ticket = L19GameReport.ticket(draft, pageID: pageID, topic: topic,
                                          appVersion: L19GameReport.appVersion(short: info?["CFBundleShortVersionString"], build: info?["CFBundleVersion"]),
                                          system: L19GameReport.system(name: systemName, version: ProcessInfo.processInfo.operatingSystemVersion))
        guard let sender = L19GameReport.sender else {
            flow.finish(.failed)
            failTick += 1
            speak(.failed)
            return
        }
        Task { @MainActor in
            let outcome = await sender.l19SendReport(ticket)
            flow.finish(outcome)
            if case .sent = outcome { sentTick += 1 } else { failTick += 1 }
            speak(outcome)
        }
    }

    private func speak(_ outcome: L19GameReportOutcome) {
        #if os(iOS)
        AccessibilityNotification.Announcement(L19ReportCopy.spoken(outcome).text(lang)).post()
        #endif
    }
}

/// `报告游戏问题` on the recover-web screen: the game is the page's game.
@MainActor
struct L19GameReportButton: View {
    let pageID: String
    @Environment(\.cheinLang) private var lang
    @State private var open = false

    var body: some View {
        if L19GameReport.sender != nil {
            CheinButton(L19ReportCopy.entry.text(lang), kind: .secondary, haptic: .light, identifier: "play.recover.report") { open = true }
                .sheet(isPresented: $open) { L19GameReportSheet(pageID: pageID, lang: lang) }
        }
    }
}

private extension View {
    @ViewBuilder
    func l19ReportInlineTitle() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}

#if DEBUG
/// Debug only: previews, CheinHost and `--fixture-world`. Never touches the network. A note containing `#fail` fails,
/// so the failed state can be seen; anything else answers a sample number after a short wait.
@MainActor
public final class L19GameReportSample: L19GameReportSending {
    public static let shared = L19GameReportSample()
    public private(set) var sent: [L19GameReportTicket] = []

    public init() {}

    public func l19SendReport(_ ticket: L19GameReportTicket) async -> L19GameReportOutcome {
        try? await Task.sleep(nanoseconds: 800_000_000)
        if ticket.content.contains("#fail") { return .failed }
        sent.append(ticket)
        return .sent(ticketNo: "SAMPLE-\(sent.count)")
    }
}

#Preview("Report · from About") {
    Color.clear.sheet(isPresented: .constant(true)) { L19GameReportSheet(pageID: nil, lang: .zh) }
}

#Preview("Report · from recover-web, English") {
    Color.clear.sheet(isPresented: .constant(true)) { L19GameReportSheet(pageID: "city-fog", lang: .en) }
}
#endif
