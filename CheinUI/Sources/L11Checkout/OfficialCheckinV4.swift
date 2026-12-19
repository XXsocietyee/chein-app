import CheinDesign
import CheinRoute
import SwiftUI

// v4 (owner 12-19) · official-detail player event flow 报名 › 签到 › 开局 › 联系主办.
// Prototype: proto/pages/ticketing-a/activity.js (CK_STATES, flowStrip, checkinBlock, od-code sheet).
// Mini-program basis: pages/activity/components/event-attendance (playerView, showCode, rotate, contact).
// Gated by `CheinFeature.v4Review1219` (Debug on, Release off).

enum L11CheckinV4 {
    static let states = ["checkin-soon", "checkin-open", "checkin-code", "checked-in", "checkin-closed", "contact-host"]
    static var enabled: Bool { CheinFeature.v4Review1219 }
    /// States that show the step strip and the 集合与联系 / 到场签到 sections (prototype `ckOn`).
    static func shows(_ state: String) -> Bool {
        enabled && (state == "joined" || state == "wait-start" || states.contains(state))
    }
    static func isCheckinState(_ state: String) -> Bool { enabled && states.contains(state) }
    /// Prototype `ckStep`: 已签到 → 开局, 联系主办 → last step, otherwise 签到.
    static func step(_ state: String) -> Int {
        state == "checked-in" ? 2 : state == "contact-host" ? 3 : 1
    }
}

// MARK: Data

/// The player rows of 集合与联系 and 到场签到 (MP `playerView`). Never carries the host's phone number: the
/// number is only handed to the dialler after the A alert (MP B9 「只给拨打，号码不上屏」).
public struct L11Attendance: Equatable, Sendable {
    public enum Chip: Equatable, Sendable {
        /// Opens at Beijing `HH:mm`.
        case opensAt(String)
        case open
        /// Checked in at Beijing `HH:mm`.
        case done(String)
        case closed
    }

    /// 「12月20日 19:00 · 老码头广场」 without the 集合 suffix; empty when there is no meeting point.
    public var meetZh: String
    public var meetEn: String
    public var mapsURL: URL?
    /// 「城瘾官方」; empty when the host's club has no phone (MP: the whole row is hidden then).
    public var hostName: String
    public var hasPhone: Bool
    /// nil when check-in is not configured or the participation is not active (MP `checkin: null`).
    public var chip: Chip?
    /// 「12月20日 18:30 至 19:30」 (Beijing time).
    public var windowZh: String
    public var windowEn: String
    public var bib: String
    /// Server-rendered QR (`mine.qrImage`); empty → the sample drawing.
    public var qrImage: String
    public var hasCredential: Bool

    public init(meetZh: String, meetEn: String, mapsURL: URL?, hostName: String, hasPhone: Bool, chip: Chip?,
                windowZh: String, windowEn: String, bib: String, qrImage: String, hasCredential: Bool) {
        self.meetZh = meetZh; self.meetEn = meetEn; self.mapsURL = mapsURL; self.hostName = hostName
        self.hasPhone = hasPhone; self.chip = chip; self.windowZh = windowZh; self.windowEn = windowEn
        self.bib = bib; self.qrImage = qrImage; self.hasCredential = hasCredential
    }

    /// Debug-only sample for the review states (prototype words and numbers).
    static func sample(_ state: String) -> L11Attendance {
        let chip: Chip
        switch state {
        case "checked-in": chip = .done("18:52")
        case "checkin-closed": chip = .closed
        case "joined", "wait-start", "checkin-soon": chip = .opensAt("18:30")
        default: chip = .open
        }
        return L11Attendance(
            meetZh: "12月20日 19:00 · 老码头广场", meetEn: "Dec 20 19:00 · Old Dock Square", mapsURL: nil,
            hostName: "城瘾官方", hasPhone: true, chip: chip,
            windowZh: "12月20日 18:30 至 19:30", windowEn: "Dec 20 18:30–19:30",
            bib: "A-128", qrImage: "", hasCredential: true
        )
    }
}

public enum L11AttendanceWrite: Equatable, Sendable {
    case applied
    /// The backend's own sentence (MP: toast `receipt.message`).
    case rejected(String)
    case unknown
}

/// Live attendance for official-detail. Reads `GET /api/official/events/{id}/attendance` and `GET /api/play/contact`;
/// the only writes are the mini-program's own `attendance-claim` / `attendance-rotate` SIGNUP commands.
@MainActor
public protocol L11AttendanceData: AnyObject {
    func attendance(eventID: String) async -> CheinLoad<L11Attendance>
    func claimCode(eventID: String) async -> L11AttendanceWrite
    func rotateCode(eventID: String) async -> L11AttendanceWrite
    /// `tel:` for the host's club phone, read fresh; nil when there is none.
    func dialURL(eventID: String) async -> URL?
}

// MARK: Views

/// 报名 › 签到 › 开局 › 联系主办.
struct L11EventFlowStrip: View {
    @Environment(\.cheinLang) private var lang
    let step: Int

    var body: some View {
        let steps = [t("报名", "Sign up"), t("签到", "Check in"), t("开局", "Start"), t("联系主办", "Contact host")]
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { items(steps) }
            VStack(alignment: .leading, spacing: 6) { items(steps) }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(t("活动流程", "Event steps")))
    }

    @ViewBuilder
    private func items(_ steps: [String]) -> some View {
        ForEach(Array(steps.enumerated()), id: \.offset) { index, title in
            HStack(spacing: 5) {
                ZStack {
                    Circle().fill(index < step ? CheinColor.success : index == step ? CheinColor.primaryFill : CheinColor.secondaryFill)
                    if index < step {
                        Image(systemName: "checkmark").font(.chein(.caption, weight: .bold))
                    } else {
                        Text("\(index + 1)").font(.chein(.caption, weight: .bold))
                    }
                }
                .foregroundStyle(index <= step ? CheinColor.primaryText : CheinColor.textTertiary)
                .frame(width: 20, height: 20)
                Text(title)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(index <= step ? CheinColor.textPrimary : CheinColor.textTertiary)
                if index < steps.count - 1 {
                    Text("›").font(.chein(.footnote)).foregroundStyle(CheinColor.textTertiary).accessibilityHidden(true)
                }
            }
        }
    }

    private func t(_ zh: String, _ en: String) -> String { L11TextPair.text(lang, zh: zh, en: en) }
}

/// One row of the attendance card (prototype `.ticketing-a-mis`).
struct L11AttendanceRow: View {
    let systemImage: String
    let title: String
    var detail: String?
    let trailing: String
    var trailingColor: Color = CheinColor.accent
    var iconOK = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                ZStack {
                    Circle().fill(iconOK ? CheinColor.success : CheinColor.secondaryFill)
                    Image(systemName: systemImage)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(iconOK ? CheinColor.primaryText : CheinColor.textPrimary)
                }
                .frame(width: CheinRadius.l, height: CheinRadius.l)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    Text(title)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let detail, detail.isEmpty == false {
                        Text(detail)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: CheinRadius.xs)
                Text(trailing)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(trailingColor)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L11PressStyle())
    }
}

/// 集合与联系 + 到场签到 (prototype `checkinBlock`).
struct L11AttendanceSections: View {
    @Environment(\.cheinLang) private var lang
    let attendance: L11Attendance
    let onNavigate: () -> Void
    let onCall: () -> Void
    let onCheckinRow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if attendance.meetZh.isEmpty == false || attendance.hasPhone {
                L11Section(title: t("集合与联系", "Meeting and contact")) {
                    L11Card {
                        if attendance.meetZh.isEmpty == false {
                            L11AttendanceRow(systemImage: "mappin", title: lang == .en ? "\(attendance.meetEn) · meet here" : "\(attendance.meetZh)集合",
                                             trailing: t("导航", "Navigate"), action: onNavigate)
                        }
                        if attendance.hasPhone {
                            if attendance.meetZh.isEmpty == false { line }
                            L11AttendanceRow(systemImage: "phone", title: attendance.hostName.isEmpty ? t("联系主办", "Contact host") : t("联系主办 · \(attendance.hostName)", "Contact host · \(attendance.hostName)"),
                                             trailing: t("拨打", "Call"), action: onCall)
                        }
                    }
                    note(t("拨号不代表已接听或救援已受理；不上传你的位置。", "Dialling does not mean the call was answered or help is on the way. Your location is not uploaded."))
                }
            }
            if let chip = attendance.chip {
                L11Section(title: "") {
                    HStack(alignment: .firstTextBaseline) {
                        Text(t("到场签到", "Check-in"))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                        Spacer(minLength: CheinRadius.s)
                        chipView(chip)
                    }
                    Text(t("签到窗口：\(attendance.windowZh)（北京时间）", "Check-in window: \(attendance.windowEn) (Beijing time)"))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                    L11Card { row(chip) }
                    note(t("签到仅记录到场，不影响计时、成绩或奖励。", "Check-in only records that you were there. It never changes timing, score or rewards."))
                }
            }
        }
    }

    @ViewBuilder
    private func row(_ chip: L11Attendance.Chip) -> some View {
        switch chip {
        case .done(let at):
            L11AttendanceRow(systemImage: "checkmark", title: t("已签到 · \(attendance.windowZh.components(separatedBy: " ").first ?? "") \(at)", "Checked in · \(at)"),
                             detail: attendance.bib.isEmpty ? nil : t("号码布 \(attendance.bib)", "Bib \(attendance.bib)"),
                             trailing: t("已记录", "Recorded"), trailingColor: CheinColor.success, iconOK: true, action: onCheckinRow)
        case .closed:
            L11AttendanceRow(systemImage: "clock", title: t("签到已截止", "Check-in has closed"),
                             detail: t("没签到不影响你继续玩和领奖", "Missing check-in does not stop you playing or getting rewards"),
                             trailing: t("已截止", "Closed"), trailingColor: CheinColor.textTertiary, action: onCheckinRow)
        case .opensAt(let at):
            L11AttendanceRow(systemImage: "qrcode", title: t("出示我的签到码", "Show my check-in code"),
                             detail: t("\(at) 开放，到集合点给主办扫一下", "Opens at \(at) — let the host scan it at the meeting point"),
                             trailing: t("未开放", "Not open"), trailingColor: CheinColor.textTertiary, action: onCheckinRow)
        case .open:
            L11AttendanceRow(systemImage: "qrcode", title: t("出示我的签到码", "Show my check-in code"),
                             detail: t("到集合点给主办扫一下", "Let the host scan it at the meeting point"),
                             trailing: t("出示", "Show"), action: onCheckinRow)
        }
    }

    private func chipView(_ chip: L11Attendance.Chip) -> some View {
        let ok: Bool
        let text: String
        switch chip {
        case .done: ok = true; text = t("已签到", "Checked in")
        case .closed: ok = false; text = t("已截止", "Closed")
        case .opensAt(let at): ok = false; text = t("\(at) 开放", "Opens \(at)")
        case .open: ok = true; text = t("可签到", "Open")
        }
        return Text(text)
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(ok ? CheinColor.success : CheinColor.textSecondary)
            .padding(.horizontal, 9)
            .frame(minHeight: 24)
            .background((ok ? CheinColor.success : CheinColor.textPrimary).opacity(0.14), in: Capsule())
    }

    private var line: some View {
        Rectangle()
            .fill(CheinColor.textTertiary.opacity(0.35))
            .frame(height: 0.5)
            .padding(.leading, CheinSpace.side + CheinRadius.l + CheinRadius.s)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func t(_ zh: String, _ en: String) -> String { L11TextPair.text(lang, zh: zh, en: en) }
}

/// 我的签到码 · C sheet (.medium). The code redraws every 30 s with a countdown; 更换签到码 asks first (A alert).
struct L11CheckinCodeSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    let attendance: L11Attendance
    /// Live: re-reads the code (GET only). Sample: redraws locally.
    let refresh: () async -> Void
    /// Live: the MP `attendance-rotate` command. Sample: redraws locally.
    let rotate: () async -> L11AttendanceWrite
    /// Debug sample only: the prototype's 「模拟主办已扫码」 link.
    let simulateScan: (() -> Void)?
    let toast: (String) -> Void

    @State private var seed = 7
    @State private var left = 30
    @State private var askRotate = false
    @State private var rotating = false

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            HStack {
                Text(t("我的签到码", "My check-in code"))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer()
                CheinGlassClose { dismiss() }
            }
            .padding(.top, CheinSpace.side)
            qr
                .frame(width: 196, height: 196)
                .accessibilityLabel(Text(t("我的签到码", "My check-in code")))
            if attendance.bib.isEmpty == false {
                Text(t("号码布 \(attendance.bib)", "Bib \(attendance.bib)"))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            Text(t("每 30 秒自动刷新 · \(left) 秒", "Refreshes every 30 s · \(left) s"))
                .font(.chein(.caption))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textTertiary)
                .contentTransition(.numericText(countsDown: true))
                .accessibilityAddTraits(.updatesFrequently)
            Text(t("签到仅记录到场，不影响计时、成绩或奖励。截图无效，请出示本页。", "Check-in only records attendance; timing, score and rewards never change. Screenshots do not work — show this screen."))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(t("更换签到码", "Change check-in code")) { askRotate = true }
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.accent)
                .frame(minHeight: CheinHit.minimum)
                .disabled(rotating)
            if let simulateScan {
                Button(t("（原型）模拟主办已扫码", "(Prototype) simulate the host scanning"), action: simulateScan)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(minHeight: CheinHit.minimum)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
        .frame(maxWidth: .infinity)
        .background(CheinColor.ground.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .alert(t("更换签到码？", "Change the check-in code?"), isPresented: $askRotate) {
            Button(t("取消", "Cancel"), role: .cancel) {}
            Button(t("更换", "Change")) {
                rotating = true
                Task {
                    let result = await rotate()
                    rotating = false
                    switch result {
                    case .applied:
                        seed += 1; left = 30
                        toast(t("已更换，旧码已失效", "Changed — the old code no longer works"))
                    case .rejected(let message):
                        toast(message.isEmpty ? t("没有更换成功，请重试", "Not changed. Try again.") : message)
                    case .unknown:
                        toast(t("结果待确认，请稍后再看", "Result not confirmed yet. Check again shortly."))
                    }
                }
            }
        } message: {
            Text(t("旧码会失效，签到记录保留。", "The old code stops working; your check-in record stays."))
        }
        .task { await tick() }
    }

    @ViewBuilder
    private var qr: some View {
        if let url = URL(string: attendance.qrImage), attendance.qrImage.isEmpty == false {
            AsyncImage(url: url) { image in
                image.resizable().interpolation(.none).scaledToFit()
            } placeholder: {
                ProgressView()
            }
            .padding(CheinRadius.s)
            .background(Color.white, in: CheinRadius.continuous(14))
            .id(seed)
        } else {
            L11SampleQR(seed: seed)
        }
    }

    private func tick() async {
        while Task.isCancelled == false {
            try? await Task.sleep(for: .seconds(1))
            if Task.isCancelled { return }
            if left <= 1 {
                await refresh()
                seed += 1
                left = 30
            } else {
                withAnimation { left -= 1 }
            }
        }
    }

    private func t(_ zh: String, _ en: String) -> String { L11TextPair.text(lang, zh: zh, en: en) }
}

/// The prototype's drawn 21 × 21 code (`qrSvg`): three finder squares and seeded cells. Sample only.
struct L11SampleQR: View {
    let seed: Int

    var body: some View {
        Canvas { context, size in
            let n = 21
            let cell = min(size.width, size.height) / CGFloat(n + 2)
            var x = seed * 9301 + 49297
            func rnd() -> Double { x = (x * 9301 + 49297) % 233280; return Double(x) / 233280 }
            func finder(_ r: Int, _ c: Int) -> Bool {
                func f(_ a: Int, _ b: Int) -> Bool { r >= a && r < a + 7 && c >= b && c < b + 7 }
                return f(0, 0) || f(0, 14) || f(14, 0)
            }
            func finderOn(_ r: Int, _ c: Int) -> Bool {
                let rr = r >= 14 ? r - 14 : r, cc = c >= 14 ? c - 14 : c
                return max(abs(rr - 3), abs(cc - 3)) != 2
            }
            for r in 0..<n {
                for c in 0..<n {
                    let on = finder(r, c) ? finderOn(r, c) : rnd() > 0.52
                    if on {
                        let rect = CGRect(x: CGFloat(c + 1) * cell, y: CGFloat(r + 1) * cell, width: cell, height: cell)
                        context.fill(Path(rect), with: .color(Color(white: 0.07)))
                    }
                }
            }
        }
        .background(Color.white, in: CheinRadius.continuous(14))
    }
}
