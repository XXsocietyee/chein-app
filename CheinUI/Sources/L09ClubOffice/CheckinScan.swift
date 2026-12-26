import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - 扫码签到 for theme tickets, from `club-checkin` (核销详情)
//
// The app gives the camera (the `NativeQRScanner` session: permission, refusal, torch) and the one write
// (`ClubScanClient`, theme tickets only) through `L09CheckinScanData`, which the same live object that serves
// `L09CheckinData` adopts (App/CheinDataL09ClubOfficeCheckinLive.swift). Without it, or without a China host, every
// control here stays hidden. Club meetups are not scanned: their leader marks 到场 in 本场管理.

/// What the camera can do right now.
public enum L09ScanPhase: Equatable, Sendable {
    case checking, askPermission, requesting, denied, restricted, unsupported, unavailable, ready, paused, finished
}

/// The camera behind the scan sheet. The app subclasses it; the base class has no camera.
@MainActor open class L09ScanEngine: ObservableObject {
    @Published public var phase: L09ScanPhase = .checking

    public init() {}

    open func begin(active: Bool) {}
    open func setActive(_ active: Bool) {}
    open func end() {}
    open func requestPermission() {}
    open func retry() {}
    /// The camera of the current attempt; `onCode` gets one payload, then the engine waits for `resume()`.
    open func camera(onCode: @escaping (String) -> Void) -> AnyView? { nil }
    open func resume() {}
    open var torchAvailable: Bool { false }
    /// True when the torch changed.
    open func setTorch(_ on: Bool) -> Bool { false }
    open func openSettings() {}
}

/// The server's answer to one scanned ticket code, in our own words (never the server's text).
public enum L09ScanAnswer: Equatable, Sendable {
    case checkedIn
    /// The ticket was accepted, but this record did not change: it was another player's ticket.
    case otherPlayer
    case alreadyUsed
    case expired
    case otherSession
    /// Not a theme ticket, or not a code at all: nothing was sent.
    case unknownCode
    case refused
    case signedOut
    /// No connection before sending: not checked in.
    case offline
    /// The answer was lost: the check-in may or may not have happened.
    case unconfirmed
    /// The account, club or record changed before the answer: it is dropped.
    case stale
}

/// The session a record belongs to. Reading a record grants neither: someone who only checks players in may not
/// manage the session's leads or write to its members.
public struct L09CheckinSession: Equatable, Sendable {
    public let activityID: Int
    public let managesLeads: Bool
    public let notifiesMembers: Bool

    public init(activityID: Int, managesLeads: Bool, notifiesMembers: Bool) {
        self.activityID = activityID
        self.managesLeads = managesLeads
        self.notifiesMembers = notifiesMembers
    }
}

/// Live scan for `club-checkin`.
@MainActor public protocol L09CheckinScanData: AnyObject {
    /// A China host that admits the ticket scan, and a signed-in account. False hides 扫码签到.
    var l09ScanOpen: Bool { get }
    /// The signed-in account's stamp: an answer for another stamp is dropped.
    var l09ScanAccount: String { get }
    func l09ScanEngine() -> L09ScanEngine
    /// One check-in request for `code` (a theme ticket only), answered after the server's reply.
    func l09ScanTicket(_ code: String, clubID: Int, registrationID: Int) async -> L09ScanAnswer
    /// The session (activity) of this registration with what the viewer may do for it; nil hides the session tools.
    func l09CheckinSession(clubID: Int, registrationID: Int) async -> L09CheckinSession?
    /// The roles and notice pages can act on one session (routes admitted on this host).
    var l09SessionToolsOpen: Bool { get }
}

enum L09CheckinScanLive {
    /// The scan provider, only when it is the registered check-in provider itself.
    @MainActor static var data: L09CheckinScanData? { L09CheckinLiveMap.data as? L09CheckinScanData }
}

/// Rules of the scan that hold without drawing.
public enum L09ScanRules {
    /// A code that may be sent, unchanged but trimmed: printable, not blank, at most 8192 bytes.
    static func accept(_ raw: String) -> String? {
        let code: String = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty, code.utf8.count <= 8192,
              !code.unicodeScalars.contains(where: { (scalar: Unicode.Scalar) -> Bool in scalar.value < 32 || scalar.value == 127 })
        else { return nil }
        return code
    }

    private static let usedMarks: [String] = ["已核销", "已签到", "已使用", "已入场", "已验票", "重复核销", "重复签到", "重复验票"]
    private static let expiredMarks: [String] = ["过期", "失效", "已结束", "超时"]
    private static let otherSessionMarks: [String] = ["非本场", "不是本场", "其他场次", "其它场次", "场次不符", "场次不匹配", "不属于"]
    private static let unknownMarks: [String] = ["无效", "不存在", "格式错误", "未找到", "无法识别", "不支持"]

    /// A refusal the server sent (business `code` and its sentence), as our own answer. The sentence is only read for
    /// these marks and never shown. A 500 that matches none may follow a committed check-in: unconfirmed.
    public static func refusal(code: Int, message: String?) -> L09ScanAnswer {
        if code == 401 { return .signedOut }
        let text: String = message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if usedMarks.contains(where: { (mark: String) -> Bool in text.contains(mark) }) { return .alreadyUsed }
        if otherSessionMarks.contains(where: { (mark: String) -> Bool in text.contains(mark) }) { return .otherSession }
        if expiredMarks.contains(where: { (mark: String) -> Bool in text.contains(mark) }) { return .expired }
        if unknownMarks.contains(where: { (mark: String) -> Bool in text.contains(mark) }) { return .unknownCode }
        if code == 403 { return .refused }
        if code >= 500 { return .unconfirmed }
        return .refused
    }

    /// The end of a code for the result line (`尾号 1A2B`); a short code shows nothing.
    static func tail(_ code: String) -> String {
        guard code.count >= 8 else { return "" }
        return String(code.suffix(4))
    }

    /// The page re-reads the record after every answer: a check-in that did not reach this record was another ticket.
    static func settled(_ answer: L09ScanAnswer, statusCode: String?) -> L09ScanAnswer {
        guard answer == .checkedIn, let statusCode else { return answer }
        return ["VERIFIED", "REVIEWED"].contains(statusCode) ? .checkedIn : .otherPlayer
    }

    /// The status a read again may settle an answer with; nil when that read did not answer (the server's yes stands).
    static func reread(answered: Bool, statusCode: String?) -> String? { answered ? statusCode : nil }

    /// A record that is checked in already needs no scan: another player's ticket would read as this one's.
    static func offersScan(refunded: Bool, statusCode: String) -> Bool {
        !refunded && !["VERIFIED", "REVIEWED"].contains(statusCode)
    }

    /// Our own short text for an answer.
    static func title(_ answer: L09ScanAnswer) -> CheinCopy {
        switch answer {
        case .checkedIn: return CheinCopy(zh: "已签到", en: "Checked in")
        case .otherPlayer: return CheinCopy(zh: "已为其他玩家签到", en: "Checked in another player")
        case .alreadyUsed: return CheinCopy(zh: "这张票已使用", en: "Ticket already used")
        case .expired: return CheinCopy(zh: "票码已过期", en: "Ticket code expired")
        case .otherSession: return CheinCopy(zh: "不是本场的票", en: "Ticket is for another session")
        case .unknownCode: return CheinCopy(zh: "无法识别的票码", en: "Unknown ticket code")
        case .refused: return CheinCopy(zh: "当前身份不能签到", en: "Your role can't check players in")
        case .signedOut: return CheinCopy(zh: "请重新登录", en: "Sign in again")
        case .offline: return CheinCopy(zh: "网络不可用，未签到", en: "Offline. Not checked in")
        case .unconfirmed: return CheinCopy(zh: "签到结果待确认", en: "Check-in not confirmed")
        case .stale: return CheinCopy(zh: "", en: "")
        }
    }

    static func detail(_ answer: L09ScanAnswer) -> CheinCopy? {
        switch answer {
        case .otherPlayer: return CheinCopy(zh: "这张票不属于当前玩家", en: "This ticket isn't for this player")
        case .expired: return CheinCopy(zh: "请玩家刷新票码后再扫", en: "Ask the player to refresh the code")
        case .otherSession: return CheinCopy(zh: "请核对场次后再扫", en: "Check the session and scan again")
        case .unknownCode: return CheinCopy(zh: "仅支持主题活动票码", en: "Only theme tickets can be scanned")
        case .unconfirmed: return CheinCopy(zh: "已重新读取记录，请勿重复扫码", en: "Record read again. Don't scan again")
        default: return nil
        }
    }

    static func isError(_ answer: L09ScanAnswer) -> Bool {
        switch answer {
        case .checkedIn, .otherPlayer, .unconfirmed, .stale: return false
        default: return true
        }
    }
}

/// 本场带队 and 通知本场成员 open the existing club-roles and club-notify pages for one session.
enum L09CheckinSessionLinks {
    static func roles(clubID: Int, activityID: Int) -> String {
        CheinLink.to("club-roles") + "?clubId=\(clubID)&activityId=\(activityID)"
    }

    static func notify(clubID: Int, activityID: Int) -> String {
        CheinLink.to("club-notify") + "?clubId=\(clubID)&activityId=\(activityID)"
    }
}

/// One request at a time: a code seen while an answer is pending does nothing, and an answer that comes back after
/// the account, club or record changed (or after `reset`) is dropped.
struct L09ScanGate {
    private var running: Int?
    private var runningScope: String = ""
    private var ticket: Int = 0

    var busy: Bool { running != nil }

    /// A ticket for the request, or nil while one is pending.
    mutating func start(scope: String) -> Int? {
        guard running == nil else { return nil }
        ticket += 1
        running = ticket
        runningScope = scope
        return ticket
    }

    /// True when the answer for `ticket` belongs on screen: still the pending request, same scope.
    mutating func finish(_ ticket: Int, scope: String) -> Bool {
        guard running == ticket else { return false }
        running = nil
        return runningScope == scope
    }

    mutating func reset() {
        running = nil
        ticket += 1
    }

    static func scope(account: String, clubID: Int, registrationID: Int) -> String {
        "\(account)|\(clubID)|\(registrationID)"
    }
}

/// The 扫码签到 sheet: the camera (or why there is none), the code by hand, and the last answer.
@MainActor struct L09CheckinScanSheet: View {
    let data: L09CheckinScanData
    let clubID: Int
    let registrationID: Int
    /// After every answer (also unconfirmed): the page reads the record again and returns its status code.
    let reread: @MainActor () async -> String?
    @StateObject private var engine: L09ScanEngine
    @State private var gate = L09ScanGate()
    @State private var typed = ""
    @State private var answer: L09ScanAnswer?
    @State private var answerTail = ""
    @State private var torchOn = false
    @State private var okTick = 0
    @State private var badTick = 0
    @Environment(\.cheinLang) private var lang
    @Environment(\.scenePhase) private var scenePhase

    init(data: L09CheckinScanData, clubID: Int, registrationID: Int, reread: @escaping @MainActor () async -> String?) {
        self.data = data
        self.clubID = clubID
        self.registrationID = registrationID
        self.reread = reread
        _engine = StateObject(wrappedValue: data.l09ScanEngine())
    }

    private var scope: String {
        L09ScanGate.scope(account: data.l09ScanAccount, clubID: clubID, registrationID: registrationID)
    }

    var body: some View {
        OfficeTallSheet(
            title: CheinCopy(zh: "扫码签到", en: "Scan ticket"),
            subtitle: CheinCopy(zh: "扫描玩家的主题票码", en: "Scan the player's theme ticket")
        ) {
            cameraBox
            if let answer, answer != .stale {
                result(answer)
            }
            handEntry
        } dock: {
            OfficeSheetCancel(filled: true)
        }
        .onAppear { engine.begin(active: scenePhase == .active) }
        .onChange(of: scenePhase) { _, next in engine.setActive(next == .active) }
        .onDisappear {
            gate.reset()
            engine.end()
        }
        .cheinHaptic(.success, trigger: okTick)
        .cheinHaptic(.error, trigger: badTick)
    }

    // MARK: Camera

    private var cameraBox: some View {
        ZStack {
            CheinColor.secondaryFill
            switch engine.phase {
            case .ready:
                if let camera = engine.camera(onCode: { (raw: String) in submit(raw, fromCamera: true) }) {
                    camera
                        .accessibilityLabel(Text(CheinCopy(zh: "相机取景框", en: "Camera viewfinder").text(lang)))
                }
                if engine.torchAvailable {
                    torchButton
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .padding(CheinSpace.side)
                }
            case .checking, .requesting:
                ProgressView()
                    .accessibilityLabel(Text(CheinCopy(zh: "正在打开相机", en: "Opening camera").text(lang)))
            case .askPermission:
                cameraNote(
                    CheinCopy(zh: "扫码需要使用相机", en: "Scanning needs the camera"),
                    detail: nil,
                    action: (CheinCopy(zh: "允许使用相机", en: "Allow camera"), { engine.requestPermission() })
                )
            case .denied:
                cameraNote(
                    CheinCopy(zh: "相机未开启", en: "Camera is off"),
                    detail: CheinCopy(zh: "可在设置中开启，或在下方输入票码", en: "Turn it on in Settings, or type the code below"),
                    action: (CheinCopy(zh: "前往设置", en: "Open Settings"), { engine.openSettings() })
                )
            case .restricted:
                cameraNote(
                    CheinCopy(zh: "相机受限", en: "Camera is restricted"),
                    detail: CheinCopy(zh: "请在下方输入票码", en: "Type the code below"),
                    action: nil
                )
            case .unsupported:
                cameraNote(
                    CheinCopy(zh: "此设备不能扫码", en: "This device can't scan"),
                    detail: CheinCopy(zh: "请在下方输入票码", en: "Type the code below"),
                    action: nil
                )
            case .unavailable:
                cameraNote(
                    CheinCopy(zh: "相机暂不可用", en: "Camera unavailable"),
                    detail: nil,
                    action: (CheinCopy(zh: "重试", en: "Retry"), { engine.retry() })
                )
            case .paused:
                cameraNote(CheinCopy(zh: "扫码已暂停", en: "Scanning paused"), detail: nil, action: nil)
            case .finished:
                if gate.busy {
                    ProgressView()
                        .accessibilityLabel(Text(CheinCopy(zh: "正在签到", en: "Checking in").text(lang)))
                } else {
                    cameraNote(
                        CheinCopy(zh: "已读取票码", en: "Code read"),
                        detail: nil,
                        action: (CheinCopy(zh: "继续扫码", en: "Scan next"), { resumeCamera() })
                    )
                }
            }
        }
        .frame(maxWidth: .infinity)
        .aspectRatio(1, contentMode: .fit)
        .clipShape(CheinRadius.continuous(CheinRadius.m))
    }

    private var torchButton: some View {
        Button {
            let next: Bool = !torchOn
            if engine.setTorch(next) { torchOn = next }
        } label: {
            Image(systemName: torchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.primaryFill, in: Circle())
        }
        .buttonStyle(OfficePressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "手电筒", en: "Flashlight").text(lang)))
        .accessibilityValue(Text(torchOn ? CheinCopy(zh: "已打开", en: "On").text(lang) : CheinCopy(zh: "已关闭", en: "Off").text(lang)))
    }

    private func cameraNote(_ title: CheinCopy, detail: CheinCopy?, action: (CheinCopy, () -> Void)?) -> some View {
        VStack(spacing: CheinSpace.side) {
            OfficeText(copy: title, style: .body, weight: .semibold, alignment: .center)
            if let detail {
                OfficeText(copy: detail, style: .footnote, color: CheinColor.textSecondary, alignment: .center)
            }
            if let action {
                OfficeMiniButton(title: action.0.text(lang), action: action.1)
            }
        }
        .padding(CheinSpace.side)
        .accessibilityElement(children: .contain)
    }

    // MARK: Answer and hand entry

    private func result(_ shown: L09ScanAnswer) -> some View {
        let error: Bool = L09ScanRules.isError(shown)
        let tone: Color = error ? CheinColor.destructive : CheinColor.textPrimary
        let tailText: String = answerTail.isEmpty ? "" : CheinCopy(zh: "尾号 \(answerTail)", en: "Ending \(answerTail)").text(lang)
        return HStack(alignment: .top, spacing: CheinSpace.side) {
            Image(systemName: shown == .checkedIn ? "checkmark.circle" : (error ? "exclamationmark.triangle" : "clock"))
                .font(.chein(.body))
                .foregroundStyle(tone)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                OfficeText(copy: L09ScanRules.title(shown), style: .body, weight: .semibold, color: tone)
                if let detail = L09ScanRules.detail(shown) {
                    OfficeText(copy: detail, style: .footnote, color: CheinColor.textSecondary)
                }
                if !tailText.isEmpty {
                    OfficeText(copy: CheinCopy(zh: tailText, en: tailText), style: .footnote, color: CheinColor.textTertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .accessibilityElement(children: .combine)
    }

    private var handEntry: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            OfficeFieldLabel(title: CheinCopy(zh: "手动输入票码", en: "Type the code"))
            CheinTextField(
                CheinCopy(zh: "票码", en: "Ticket code").text(lang),
                text: $typed,
                submitLabel: .done,
                onSubmit: { submitTyped() }
            )
            OfficeMiniButton(
                title: CheinCopy(zh: "签到", en: "Check in").text(lang),
                enabled: !gate.busy && L09ScanRules.accept(typed) != nil,
                action: { submitTyped() }
            )
        }
    }

    private func submitTyped() {
        let raw: String = typed
        guard L09ScanRules.accept(raw) != nil, !gate.busy else { return }
        typed = ""
        submit(raw, fromCamera: false)
    }

    private func resumeCamera() {
        guard !gate.busy else { return }
        engine.resume()
    }

    /// One request per code: while an answer is pending every other code (the same one included) does nothing.
    private func submit(_ raw: String, fromCamera: Bool) {
        guard let code = L09ScanRules.accept(raw) else {
            show(.unknownCode, tail: "")
            if fromCamera { engine.resume() }
            return
        }
        let startScope: String = scope
        guard let ticket = gate.start(scope: startScope) else { return }
        let tail: String = L09ScanRules.tail(code)
        Task { @MainActor in
            let sent: L09ScanAnswer = await data.l09ScanTicket(code, clubID: clubID, registrationID: registrationID)
            let applies: Bool = gate.finish(ticket, scope: scope)
            guard applies, sent != .stale else { return }
            // Every answer reads the record again; success shows only once the record agrees.
            let status: String? = await reread()
            guard !Task.isCancelled, scope == startScope else { return }
            show(L09ScanRules.settled(sent, statusCode: status), tail: tail)
        }
    }

    private func show(_ next: L09ScanAnswer, tail: String) {
        withAnimation(CheinMotion.glass) {
            answer = next
            answerTail = tail
        }
        if next == .checkedIn { okTick += 1 } else if L09ScanRules.isError(next) { badTick += 1 }
    }
}
