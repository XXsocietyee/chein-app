import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(AuthenticationServices)
import AuthenticationServices
#endif
#if canImport(UIKit)
import UIKit
#endif

// ui-1 · st-data-copy (WIP, NOT COMPILED). 我的资料副本, page `my-data-copy`: design ui1-settings phones A2 (申请副本 +
// 确认是你) and A3 (可以下载了). Opened from 隐私与定位 → 你的数据 (lane st-privacy). Copy lives here as `CheinCopy`.

/// Neutral greys of the design (black, white, grey only). Private to this page; listed in the PR under "For U10".
enum MyDataCopyInk {
    static let ground = Color.black
    static let card = Color(white: 0.11)       // #1c1c1e
    static let well = Color(white: 0.17)       // #2c2c2e
    static let ink = Color.white
    static let ink2 = Color(white: 0.6)        // #98989d
    static let error = CheinColor.destructive  // red only for errors
    static let tileW: CGFloat = 112
    static let tileH: CGFloat = 146
    static let fanH: CGFloat = 176
    static let fanShift: CGFloat = 76
    /// `.dc-mid b`: 25 pt bold title.
    static let titleSize: CGFloat = 25
    /// `.dc-r`: 52 pt rows, 11 / 14 pt padding inside that height.
    static let rowHeight: CGFloat = 52
    static let footTop: CGFloat = 28
    /// `.dc-sk`: the list while it loads.
    static let loadingList: CGFloat = 208
    static let cardTop: CGFloat = 22
    /// `.dc-btn[aria-busy]`, `.dc-alt[aria-busy]`.
    static let busyOpacity: Double = 0.55
    static let boxW: CGFloat = 42
    static let boxH: CGFloat = 54
}

struct MyDataCopyScreen: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let state: String

    enum Phase: Equatable {
        case loading
        case signedOut
        case unavailable
        case failed
        case apply(offered: [AccountProofMethod])
        case ready(MyDataCopyStatus, offered: [AccountProofMethod])
    }

    struct Line: Equatable {
        var text: CheinCopy
        var isError: Bool
        var remedy: MyDataCopyErrorCode.Remedy = .none
    }

    struct SharedFile: Identifiable {
        let url: URL
        var id: String { url.path }
    }

    @State private var phase: Phase = .loading
    @State private var line: Line?
    @State private var verifying = false
    @State private var busy = false
    @State private var sharing: SharedFile?
    @State private var lastShared: URL?
    /// 30 天内最多申请 3 次: no 申请 button until the next visit.
    @State private var requestBlocked = false

    init(state: String) {
        self.state = state
    }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav()
            ScrollView {
                // The main button follows the list in the page (design `.dc-foot`), as in the HTML.
                VStack(spacing: 0) { content; footer }
                    .padding(.bottom, CheinSpace.sectionTop)
            }
            // The black ground sits inside AccountScreen (its paper ground would show a seam under the page).
            .background(MyDataCopyInk.ground.ignoresSafeArea())
        }
        .task { await load() }
        .sheet(isPresented: $verifying) {
            MyDataCopyVerifySheet(offered: offered, sampleState: state) { result in
                verifying = false
                apply(result)
            }
            .environmentObject(hub)
        }
        .sheet(item: $sharing, onDismiss: {
            // Swipe-down or the share sheet's own end: the file goes, whatever the person did with it.
            if let url = lastShared { closeShare(url) }
        }) { file in
            MyDataCopyShareSheet(url: file.url) { sharing = nil }
                .ignoresSafeArea()
        }
    }

    private var offered: [AccountProofMethod] {
        switch phase {
        case .apply(let offered), .ready(_, let offered): return offered
        default: return []
        }
    }

    // MARK: content

    @ViewBuilder private var content: some View {
        switch phase {
        case .loading:
            loadingView
        case .signedOut:
            L15SettingsPlainStatus(title: C("登录后申请资料副本", "Sign in to request a copy"),
                                   actionTitle: C("登录", "Sign in")) { hub.go("login") }
        case .unavailable:
            // Switch off or no proof this phone can give: the entry is hidden; a deep link lands here. Not an error.
            L15SettingsPlainStatus(title: C("暂不支持申请资料副本", "Data copies aren't available right now"))
        case .failed:
            L15SettingsPlainStatus(title: C("加载失败", "Couldn't load"),
                                   actionTitle: C("重试", "Retry")) { Task { await load() } }
        case .apply:
            fan(done: false)
            title(C("我的资料副本", "Copy of my data"))
            card(MyDataCopyCopy.contents.map { ($0, nil) })
            lineView
        case .ready(let status, _):
            fan(done: true)
            title(MyDataCopyCopy.title(for: status))
            card(rows(for: status))
            lineView
        }
    }

    @ViewBuilder private var footer: some View {
        if let action = mainAction {
            Button {
                run(action)
            } label: {
                Text(hub.text(action.title))
                    .font(.chein(.body, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum + CheinSpace.side / 2)
                    .padding(.horizontal, CheinSpace.side)
                    .foregroundStyle(Color.black)
                    .background(MyDataCopyInk.ink, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(AccountPressStyle())
            .opacity(busy ? MyDataCopyInk.busyOpacity : 1)
            .disabled(busy)
            .accessibilityValue(Text(hub.text(busy ? C("正在下载", "Downloading") : C("", ""))))
            .padding(.horizontal, CheinSpace.side)
            // `.dc-foot`: 28 pt under the list (or the line under it).
            .padding(.top, MyDataCopyInk.footTop)
        }
    }

    // MARK: pieces

    /// `.dc-sk`: one tile and the list as grey blocks.
    private var loadingView: some View {
        VStack(spacing: MyDataCopyInk.cardTop) {
            RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                .fill(MyDataCopyInk.card)
                .frame(width: MyDataCopyInk.tileW, height: MyDataCopyInk.tileH)
            RoundedRectangle(cornerRadius: AccountMetrics.glassListRadius, style: .continuous)
                .fill(MyDataCopyInk.card)
                .frame(maxWidth: .infinity)
                .frame(height: MyDataCopyInk.loadingList)
                .padding(.horizontal, CheinSpace.side)
        }
        .padding(.top, MyDataCopyInk.cardTop)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(hub.text(C("正在加载", "Loading"))))
    }

    private func fan(done: Bool) -> some View {
        let tile = { (path: String, grey: Bool) in
            CheinPicture(path)
                .grayscale(grey ? 1 : 0)
                .frame(width: MyDataCopyInk.tileW, height: MyDataCopyInk.tileH)
                .clipShape(RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous).stroke(MyDataCopyInk.well, lineWidth: 1))
                .shadow(color: .black.opacity(0.65), radius: 17, y: 14)
        }
        let shift: CGFloat = done ? 9 : MyDataCopyInk.fanShift
        let turn = done ? 3.0 : 9.0
        let drop: CGFloat = done ? 5 : 0
        // Left and right tiles behind, the centre tile on top (design .fn6).
        return Color.clear
            .frame(width: MyDataCopyInk.tileW, height: MyDataCopyInk.tileH)
            .overlay { tile("gameplay/map-9914601-dark.jpg", true).rotationEffect(.degrees(-turn)).offset(x: -shift, y: drop) }
            .overlay { tile("gameplay/ch-9914612.jpg", false).rotationEffect(.degrees(turn)).offset(x: shift, y: drop) }
            .overlay { tile("fe-night.jpg", false).offset(y: done ? 0 : -4) }
            .frame(maxWidth: .infinity, minHeight: MyDataCopyInk.fanH)
            .animation(reduceMotion ? nil : CheinMotion.pop, value: done)
            .padding(.top, CheinSpace.side / 2)
            .accessibilityHidden(true)
    }

    private func title(_ copy: CheinCopy) -> some View {
        Text(hub.text(copy))
            .font(.cheinFigure(MyDataCopyInk.titleSize, weight: .bold, relativeTo: .title2))
            .foregroundStyle(MyDataCopyInk.ink)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 28)
            .padding(.top, 14)
            .accessibilityAddTraits(.isHeader)
    }

    private func card(_ rows: [(CheinCopy, String?)]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 { Rectangle().fill(CheinPaper.line).frame(height: 1).accessibilityHidden(true) }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: CheinRadius.s) { label(row.0); Spacer(minLength: CheinRadius.s); value(row.1) }
                    VStack(alignment: .leading, spacing: 2) { label(row.0); value(row.1) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                // The padding counts inside the 52 pt (it was added on top: 74 pt rows).
                .frame(minHeight: MyDataCopyInk.rowHeight)
                .accessibilityElement(children: .combine)
            }
        }
        .background(MyDataCopyInk.card, in: RoundedRectangle(cornerRadius: AccountMetrics.glassListRadius, style: .continuous))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, MyDataCopyInk.cardTop)
    }

    private func label(_ copy: CheinCopy) -> some View {
        // `.dc-r`: 15.5 pt.
        Text(hub.text(copy)).font(.chein(.subhead)).foregroundStyle(MyDataCopyInk.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func value(_ text: String?) -> some View {
        if let text {
            Text(text).font(.chein(.subhead)).monospacedDigit().foregroundStyle(MyDataCopyInk.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var lineView: some View {
        if let line {
            // `.dc-line`: the action ends the line; where both do not fit it stands under the text, also at the trailing edge.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CheinRadius.xs) {
                    lineText(line).fixedSize()
                    Spacer(minLength: 0)
                    lineAction(line)
                }
                VStack(alignment: .leading, spacing: 0) {
                    lineText(line).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        lineAction(line)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, CheinRadius.s)
            .background(MyDataCopyInk.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 14)
            .accessibilityElement(children: .contain)
        }
    }

    private func lineText(_ line: Line) -> some View {
        Text(hub.text(line.text))
            .font(.chein(.subhead))
            .foregroundStyle(line.isError ? MyDataCopyInk.error : MyDataCopyInk.ink)
    }

    @ViewBuilder private func lineAction(_ line: Line) -> some View {
        switch line.remedy {
        case .signIn: lineButton(C("登录", "Sign in"), page: "login")
        case .contactSupport: lineButton(C("联系客服", "Contact support"), page: "complaint")
        case .none, .requestAgain: EmptyView()
        }
    }

    private func lineButton(_ title: CheinCopy, page: String) -> some View {
        Button { hub.go(page) } label: {
            Text(hub.text(title))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(MyDataCopyInk.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(AccountPressStyle())
    }

    private func rows(for status: MyDataCopyStatus) -> [(CheinCopy, String?)] {
        var out: [(CheinCopy, String?)] = []
        if let at = status.requestedAt { out.append((C("申请时间", "Requested"), MyDataCopyCopy.time(at, hub.lang))) }
        if let at = status.expiresAt { out.append((C("下载截止", "Download until"), MyDataCopyCopy.time(at, hub.lang))) }
        if status.state != .expired, let left = status.downloadsLeft {
            out.append((C("剩余下载次数", "Downloads left"), hub.text(C("\(left) 次", "\(left)"))))
        }
        out.append((C("格式", "Format"), hub.text(C("JSON 文本", "JSON text"))))
        return out
    }

    // MARK: actions

    enum MainAction { case request, download
        var title: CheinCopy {
            switch self {
            case .request: return C("申请副本", "Request a copy")
            case .download: return C("下载", "Download")
            }
        }
    }

    private var mainAction: MainAction? {
        switch phase {
        case .apply:
            return requestBlocked ? nil : .request
        case .ready(let status, _):
            if status.canDownload { return .download }
            return requestBlocked ? nil : .request
        default:
            return nil
        }
    }

    private func run(_ action: MainAction) {
        switch action {
        case .request:
            line = nil
            verifying = true
        case .download:
            guard case .ready(let status, let offered) = phase else { return }
            Task { await download(status, offered: offered) }
        }
    }

    private func apply(_ result: MyDataCopyVerifySheet.Outcome) {
        switch result {
        case .cancelled:
            break
        case .ready(let status):
            line = nil
            phase = .ready(status, offered: offered)
            hub.pulse(.success)
        case .failed(let failure):
            show(failure)
        }
    }

    private func download(_ status: MyDataCopyStatus, offered: [AccountProofMethod]) async {
        guard let data = MyDataCopySource.data else { sampleDownload(status, offered: offered); return }
        busy = true
        defer { busy = false }
        switch await data.dataCopyDownload(requestNo: status.requestNo) {
        case .file(let url, let complete, let next):
            if let next { phase = .ready(next, offered: offered) }
            line = complete ? nil : Line(text: C("文件不完整，请重新下载。", "The file is incomplete. You can download it again."), isError: true)
            hub.pulse(complete ? .success : .warning)
            lastShared = url
            sharing = SharedFile(url: url)
        case .failed(let failure):
            show(failure)
            // This copy can't be downloaded here: its server state is still READY, which would bring 下载 back.
            if failure?.known == .otherSession { return }
            if let fresh = await data.dataCopyGate().readyStatus { phase = .ready(fresh, offered: offered) }
        }
    }

    private func closeShare(_ url: URL) {
        if let data = MyDataCopySource.data { data.dataCopyShareClosed(url) } else { MyDataCopyFileStore.remove(url) }
        lastShared = nil
    }

    private func show(_ failure: MyDataCopyFailure?) {
        hub.pulse(.error)
        guard let code = failure?.known else {
            line = Line(text: C("操作失败，请稍后重试", "Something went wrong. Try again later."), isError: true)
            return
        }
        if code == .featureOff { phase = .unavailable; line = nil; return }
        if code == .loginRequired { phase = .signedOut; line = nil; return }
        line = Line(text: MyDataCopyCopy.line(code), isError: true, remedy: code.remedy)
        if code == .requestLimit { requestBlocked = true }
        if code == .otherSession, case .ready(_, let offered) = phase {
            // This copy belongs to another session: back to A2 with 申请副本, the line says why.
            phase = .apply(offered: offered)
            return
        }
        if code.remedy == .requestAgain, case .ready(let status, let offered) = phase, code != .requestIDInvalid,
           code != .smsFailed, code != .wechatFailed {
            // 重新申请 is the main button now.
            phase = .ready(MyDataCopyStatus(requestNo: status.requestNo, state: code == .expired ? .expired : .usedUp,
                                            requestedAt: status.requestedAt, expiresAt: status.expiresAt,
                                            maxDownloads: status.maxDownloads, downloadCount: status.downloadCount,
                                            downloadsLeft: code == .downloadLimit ? 0 : status.downloadsLeft), offered: offered)
        }
    }

    private func load() async {
        #if DEBUG
        // QA (#1226): the sheet as after a sent code, also in the live app; no code is asked for.
        if state == "code-sent" {
            phase = MyDataCopySample.phase("confirm")
            if case .apply = phase { verifying = true }
            return
        }
        #endif
        guard let data = MyDataCopySource.data else {
            phase = CheinData.showsSample("my-data-copy") ? MyDataCopySample.phase(state) : .unavailable
            if state == "request-limit" { line = Line(text: MyDataCopyCopy.line(.requestLimit), isError: true); requestBlocked = true }
            // CheinHost `confirm` (proto A2 → 确认是你) and `sms-failed`: the sample request with its system sheet already up.
            if state == "confirm" || state == "sms-failed", case .apply = phase { verifying = true }
            return
        }
        phase = .loading
        switch await data.dataCopyGate() {
        case .signedOut: phase = .signedOut
        case .unavailable: phase = .unavailable
        case .failed: phase = .failed
        case .ready(let status, let offered):
            if let status { phase = .ready(status, offered: offered) } else { phase = .apply(offered: offered) }
        }
    }

    /// DEBUG / CheinHost only: shows the flow without a file.
    private func sampleDownload(_ status: MyDataCopyStatus, offered: [AccountProofMethod]) {
        #if !DEBUG
        return
        #endif
        // proto too-large / download-limit / incomplete: the download ends with the server's line.
        switch state {
        case "too-large":
            show(MyDataCopyFailure(errorCode: MyDataCopyErrorCode.tooLarge.rawValue))
            return
        case "download-limit":
            show(MyDataCopyFailure(errorCode: MyDataCopyErrorCode.downloadLimit.rawValue))
            return
        case "incomplete":
            line = Line(text: C("文件不完整，请重新下载。", "The file is incomplete. You can download it again."), isError: true)
            hub.pulse(.warning)
            return
        default:
            break
        }
        let left = max(0, (status.downloadsLeft ?? 1) - 1)
        phase = .ready(MyDataCopyStatus(requestNo: status.requestNo, state: left > 0 ? .ready : .usedUp,
                                        requestedAt: status.requestedAt, expiresAt: status.expiresAt,
                                        maxDownloads: status.maxDownloads, downloadCount: (status.downloadCount ?? 0) + 1,
                                        downloadsLeft: left), offered: offered)
        hub.pulse(.success)
    }
}

private extension MyDataCopyGate {
    var readyStatus: MyDataCopyStatus? {
        if case .ready(let status, _) = self { return status }
        return nil
    }
}

// MARK: - copy

enum MyDataCopyCopy {
    /// What the first server version holds. Recorded walks are not in it yet.
    static let contents: [CheinCopy] = [
        C("账号和登录方式", "Account and sign-in methods"),
        C("订单和票", "Orders and tickets"),
        C("印章和去过的地方", "Stamps and places visited"),
        C("帖文、评论和私信", "Posts, comments and messages")
    ]

    static func title(for status: MyDataCopyStatus) -> CheinCopy {
        switch status.state {
        case .expired: return C("副本已过期", "This copy has expired")
        case .usedUp: return C("下载次数已用完", "No downloads left")
        case .ready: return status.canDownload ? C("可下载", "Ready to download") : C("下载次数已用完", "No downloads left")
        }
    }

    static func line(_ code: MyDataCopyErrorCode) -> CheinCopy {
        switch code {
        case .featureOff: return C("暂不支持申请资料副本", "Data copies aren't available right now")
        case .loginRequired: return C("请重新登录", "Please sign in again")
        case .requestIDInvalid: return C("申请提交失败，请重试", "The request didn't go through. Try again.")
        case .smsFailed: return C("验证码错误或已过期", "Incorrect or expired code")
        case .wechatFailed: return C("微信确认失败，请重试", "WeChat couldn't confirm it's you. Try again.")
        case .requestLimit: return C("30 天内最多申请 3 次", "Up to 3 requests in 30 days")
        case .notFound: return C("未找到该副本，请重新申请", "This copy wasn't found. Request a new one.")
        case .expired: return C("副本已过期", "This copy has expired")
        case .downloadLimit: return C("下载次数已用完", "No downloads left")
        case .tooLarge: return C("资料过大，无法直接下载，请联系客服", "Too much data to download here. Contact support.")
        case .otherSession: return C("仅可在申请时登录的设备上下载，请重新申请", "This copy can only be downloaded where it was requested. Request a new one.")
        }
    }

    static func time(_ date: Date, _ lang: CheinLang) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: lang == .en ? "en_US" : "zh_CN")
        f.setLocalizedDateFormatFromTemplate("MMMdHHmm")
        return f.string(from: date)
    }
}

// MARK: - samples (DEBUG previews / CheinHost only)

enum MyDataCopySample {
    static func phase(_ state: String) -> MyDataCopyScreen.Phase {
        #if DEBUG
        let at = Date(timeIntervalSince1970: 1_798_266_000) // 2026-12-22 14:20 +08:00
        let ready = MyDataCopyStatus(requestNo: "DC-SAMPLE", state: .ready, requestedAt: at, expiresAt: at.addingTimeInterval(7 * 86_400),
                                     maxDownloads: 3, downloadCount: 0, downloadsLeft: 3)
        switch state {
        case "loading": return .loading
        case "signed-out": return .signedOut
        case "error": return .failed
        case "unavailable": return .unavailable
        case "ready", "incomplete", "too-large", "download-limit": return .ready(ready, offered: [.sms])
        case "used-up": return .ready(MyDataCopyStatus(requestNo: "DC-SAMPLE", state: .usedUp, requestedAt: at, expiresAt: ready.expiresAt,
                                                        maxDownloads: 3, downloadCount: 3, downloadsLeft: 0), offered: [.sms])
        case "expired": return .ready(MyDataCopyStatus(requestNo: "DC-SAMPLE", state: .expired, requestedAt: at, expiresAt: ready.expiresAt,
                                                        maxDownloads: 3, downloadCount: 1, downloadsLeft: 2), offered: [.sms])
        case "wechat": return .apply(offered: [.wechatApp])
        default: return .apply(offered: [.sms])
        }
        #else
        return .unavailable
        #endif
    }
}

// MARK: - 确认是你

struct MyDataCopyVerifySheet: View {
    enum Outcome: Equatable {
        case cancelled
        case ready(MyDataCopyStatus)
        case failed(MyDataCopyFailure?)
    }

    @EnvironmentObject private var hub: AccountHub
    let offered: [AccountProofMethod]
    /// The review state (samples only): proto `sms-failed` refuses the first code.
    var sampleState: String = ""
    let finish: (Outcome) -> Void

    @State private var code = ""
    @State private var note: CheinCopy?
    @State private var noteIsError = false
    @State private var working = false
    @State private var rawNonce: String?
    /// When 重新发送 opens; nil before the first send and after the daily limit.
    @State private var resendAt: Date?
    /// One requestId per 申请副本; kept for a retry after a lost answer, replaced after a proof error.
    @State private var requestID = MyDataCopyRequestID.make()
    @FocusState private var focused: Bool
    /// Samples only: the `sms-failed` state has refused its one code.
    @State private var sampleRefused = false

    private var method: AccountProofMethod? { offered.first }

    /// DEBUG `my-data-copy?state=code-sent`: the sheet as after a sent code, with 重新发送; it never asks the server.
    private var showsSentCode: Bool {
        #if DEBUG
        return sampleState == "code-sent"
        #else
        return false
        #endif
    }
    private var source: MyDataCopyData? { showsSentCode ? nil : MyDataCopySource.data }
    private var showsResend: Bool { source != nil || showsSentCode }

    /// The design's small sheet (grabber, close, title, six boxes, one line): the kit's content-height presentation, as
    /// the other small sheets (`cheinSheetBody`). A sheet of its content's height rises with the keyboard, so it sits
    /// directly above it while the code is typed.
    var body: some View {
        CheinSheetRoot {
            VStack(spacing: 0) {
                switch method {
                case .sms?: smsBody
                case .wechatApp?: wechatBody
                case .apple?: appleBody
                default:
                    Text(hub.text(C("本机暂时无法验证身份，请在城瘾小程序中申请。", "This phone can't verify your identity. Request a copy in the Chein mini-program.")))
                        .font(.chein(.subhead)).foregroundStyle(MyDataCopyInk.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 26)
                }
                if method == .sms {
                    // The line and 重新发送 come after the server's answer, together with the keyboard. Their room is
                    // there from the start: a sheet that grows then stays behind the keyboard.
                    ZStack(alignment: .top) {
                        noteLine(C("验证码已发到尾号 0000", "Code sent to the number ending 0000")).hidden()
                        if let note { noteLine(note) }
                    }
                    .padding(.top, 14)
                    if showsResend {
                        resendButton(resendAt ?? .now)
                            .opacity(resendAt == nil ? 0 : 1)
                            .disabled(resendAt == nil)
                            .accessibilityHidden(resendAt == nil)
                    }
                } else if let note {
                    noteLine(note).padding(.top, CheinRadius.s)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinSpace.side)
            // QA-498: the number pad covers the foot of the sheet; with this room 重新发送 stays above it.
            .padding(.bottom, method == .sms ? CheinHit.minimum : CheinSpace.side)
            .cheinSheetBody()
            .cheinSheetBar(hub.text(C("身份验证", "Verify your identity"))) { finish(.cancelled) }
        }
        .cheinPresentation(.medium)
        .preferredColorScheme(.dark)
        .interactiveDismissDisabled(working)
        .task { await start() }
    }

    private func noteLine(_ copy: CheinCopy) -> some View {
        Text(hub.text(copy))
            .font(.chein(.subhead))
            .foregroundStyle(noteIsError ? MyDataCopyInk.error : MyDataCopyInk.ink2)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.updatesFrequently)
    }

    /// 重新发送 after 60 s, so a lost message is not a dead end (and closing the sheet is not the only way out).
    private func resendButton(_ at: Date) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = max(0, Int(at.timeIntervalSince(context.date).rounded(.up)))
            Button {
                Task { await sendCode() }
            } label: {
                // QA-505: at the largest text the countdown takes two lines and 重新发送 one. The room of both is always
                // there, so the sheet stays still when the countdown ends.
                ZStack(alignment: .top) {
                    resendLine(C("60 秒后可重新发送", "Resend in 60 s")).hidden()
                    resendLine(C("重新发送", "Resend code")).hidden()
                    resendLine(left > 0 ? C("\(left) 秒后可重新发送", "Resend in \(left) s") : C("重新发送", "Resend code"))
                        .foregroundStyle(left > 0 ? MyDataCopyInk.ink2 : MyDataCopyInk.ink)
                }
                .frame(minHeight: CheinHit.minimum)
                .padding(.horizontal, CheinSpace.side)
                .contentShape(Rectangle())
            }
            .buttonStyle(AccountPressStyle())
            .disabled(left > 0 || working)
            .padding(.top, CheinRadius.xs)
        }
    }

    private func resendLine(_ copy: CheinCopy) -> some View {
        Text(hub.text(copy))
            .font(.chein(.subhead, weight: .semibold))
            .monospacedDigit()
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func sendCode() async {
        guard let data = source else { return }
        working = true
        defer { working = false }
        switch await data.dataCopySendCode() {
        case .sent(let tail):
            note = tail.map { C("验证码已发到尾号 \($0)", "Code sent to the number ending \($0)") }
                ?? C("验证码已发送", "Code sent")
            noteIsError = false
            resendAt = Date().addingTimeInterval(60)
            focused = true
        case .limited(let daily):
            note = daily ? C("今日验证码次数已用完，请明天再试", "No more codes today. Try again tomorrow.")
                : C("验证码发送过于频繁，请稍后再试", "Too many codes. Try again later.")
            noteIsError = true
            resendAt = daily ? nil : Date().addingTimeInterval(60)
            hub.pulse(.error)
        case .signedOut:
            finish(.failed(MyDataCopyFailure(errorCode: MyDataCopyErrorCode.loginRequired.rawValue)))
        case .failed(let failure):
            note = failure?.known.map(MyDataCopyCopy.line) ?? C("验证码发送失败，请稍后重试", "Couldn't send the code. Try again later.")
            noteIsError = true
            resendAt = Date().addingTimeInterval(60)
            hub.pulse(.error)
        }
    }

    // SMS: six boxes over one one-time-code field; fills by itself from the message; sends when full.
    private var smsBody: some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                boxes(0..<6, spacing: 8)
                boxes(0..<6, spacing: 4)
                VStack(spacing: 8) { boxes(0..<3, spacing: 8); boxes(3..<6, spacing: 8) }
            }
            .overlay {
                TextField("", text: $code)
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    .textContentType(.oneTimeCode)
                    #endif
                    .focused($focused)
                    .opacity(0.02)
                    .accessibilityLabel(Text(hub.text(C("短信验证码", "SMS code"))))
            }
            .padding(.top, 26)
            .disabled(working)
        }
        .onChange(of: code) { _, next in
            let digits = String(next.filter(\.isNumber).prefix(6))
            if digits != next { code = digits; return }
            if digits.count == 6 { Task { await submit(.sms(code: digits)) } }
        }
    }

    private func boxes(_ range: Range<Int>, spacing: CGFloat) -> some View {
        HStack(spacing: spacing) {
            ForEach(range, id: \.self) { i in
                let chars = Array(code)
                Text(i < chars.count ? String(chars[i]) : " ")
                    .font(.cheinFigure(MyDataCopyInk.titleSize, weight: .semibold, relativeTo: .title2))
                    .foregroundStyle(MyDataCopyInk.ink)
                    .frame(minWidth: MyDataCopyInk.boxW, minHeight: MyDataCopyInk.boxH)
                    .background(MyDataCopyInk.well, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(MyDataCopyInk.ink, lineWidth: i == chars.count && focused ? 2 : 0)
                    }
            }
        }
        .accessibilityHidden(true)
    }

    private var wechatBody: some View {
        Button {
            Task {
                guard let data = source else { await submitSample(); return }
                working = true
                note = C("正在确认", "Confirming"); noteIsError = false
                guard let wx = await data.dataCopyWeChatCode() else { working = false; note = nil; return }
                await submit(.wechatApp(code: wx))
            }
        } label: {
            Text(hub.text(C("用微信确认", "Confirm with WeChat")))
                .font(.chein(.body, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum + CheinSpace.side / 2)
                .foregroundStyle(Color.black)
                .background(MyDataCopyInk.ink, in: Capsule())
        }
        .buttonStyle(AccountPressStyle())
        .opacity(working ? MyDataCopyInk.busyOpacity : 1)
        .disabled(working)
        .padding(.top, MyDataCopyInk.cardTop)
    }

    @ViewBuilder private var appleBody: some View {
        #if canImport(AuthenticationServices) && os(iOS)
        if let rawNonce {
            SignInWithAppleButton(.continue) { request in
                request.requestedScopes = []
                request.nonce = AccountProofNonce.sha256Hex(rawNonce)
            } onCompletion: { result in
                guard case .success(let auth) = result,
                      let credential = auth.credential as? ASAuthorizationAppleIDCredential,
                      let tokenData = credential.identityToken,
                      let token = String(data: tokenData, encoding: .utf8), !token.isEmpty else { return }
                let authCode = credential.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
                Task { await submit(.apple(identityToken: token, rawNonce: rawNonce, authorizationCode: authCode)) }
            }
            .signInWithAppleButtonStyle(.white)
            .frame(minHeight: CheinHit.minimum + CheinSpace.side / 2)
            .disabled(working)
            .padding(.top, 26)
        } else {
            ProgressView().padding(.top, 26)
        }
        #else
        EmptyView()
        #endif
    }

    private func start() async {
        guard let data = source else {
            #if DEBUG
            if method == .sms { note = C("验证码已发到尾号 0000", "Code sent to the number ending 0000") }
            if showsSentCode { resendAt = Date().addingTimeInterval(60) }
            if sampleState == "sms-failed" {
                // The sheet as after a refused code; the next code is taken.
                sampleRefused = true
                note = MyDataCopyCopy.line(.smsFailed)
                noteIsError = true
            }
            focused = method == .sms
            #endif
            return
        }
        switch method {
        case .sms?:
            await sendCode()
        case .apple?:
            rawNonce = await data.dataCopyAppleNonce()
            if rawNonce == nil {
                note = C("暂时不能通过 Apple 确认", "Apple can't confirm it right now"); noteIsError = true
            }
        default:
            break
        }
    }

    private func submit(_ proof: AccountProof) async {
        guard !working || proof.method != .sms else { return }
        guard let data = source else { await submitSample(); return }
        working = true
        note = C("正在确认", "Confirming"); noteIsError = false
        focused = false
        var result = await data.dataCopyRequest(requestID: requestID, proof: proof)
        if case .failed(nil) = result {
            // Lost answer: the same requestId again returns the same answer, so one retry is safe.
            result = await data.dataCopyRequest(requestID: requestID, proof: proof)
        }
        working = false
        switch result {
        case .ready(let status):
            finish(.ready(status))
        case .failed(let failure):
            if let code = failure?.known, [.smsFailed, .wechatFailed, .requestIDInvalid].contains(code) {
                // A new requestId and a new proof.
                requestID = MyDataCopyRequestID.make()
                self.code = ""
                note = MyDataCopyCopy.line(code)
                noteIsError = true
                hub.pulse(.error)
                if proof.method == .sms { focused = true }
                if proof.method == .apple { rawNonce = await data.dataCopyAppleNonce() }
            } else {
                finish(.failed(failure))
            }
        }
    }

    /// DEBUG / CheinHost only. Release has no provider-less path to this sheet (the page is unavailable).
    private func submitSample() async {
        #if DEBUG
        note = C("正在确认", "Confirming")
        noteIsError = false
        try? await Task.sleep(for: .milliseconds(500))
        if sampleState == "sms-failed", !sampleRefused {
            // proto sms-failed: the code is refused once; the boxes empty and the line says why.
            sampleRefused = true
            code = ""
            note = MyDataCopyCopy.line(.smsFailed)
            noteIsError = true
            hub.pulse(.error)
            focused = true
            return
        }
        let at = Date()
        finish(.ready(MyDataCopyStatus(requestNo: "DC-SAMPLE", state: .ready, requestedAt: at, expiresAt: at.addingTimeInterval(7 * 86_400),
                                       maxDownloads: 3, downloadCount: 0, downloadsLeft: 3)))
        #else
        finish(.cancelled)
        #endif
    }
}

// MARK: - share

#if canImport(UIKit)
/// The system share sheet for the protected temporary file. `onClose` runs when it is dismissed, after any save.
struct MyDataCopyShareSheet: UIViewControllerRepresentable {
    let url: URL
    let onClose: () -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        controller.completionWithItemsHandler = { _, _, _, _ in onClose() }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
#else
struct MyDataCopyShareSheet: View {
    let url: URL
    let onClose: () -> Void
    var body: some View { EmptyView().onAppear(perform: onClose) }
}
#endif

#if DEBUG
#Preview("my-data-copy · A2") { L15AccountScreen(pageID: "my-data-copy", state: "normal") }
#Preview("my-data-copy · A3") { L15AccountScreen(pageID: "my-data-copy", state: "ready") }
#Preview("my-data-copy · used-up") { L15AccountScreen(pageID: "my-data-copy", state: "used-up") }
#endif
