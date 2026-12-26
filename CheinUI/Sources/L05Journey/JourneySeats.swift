import SwiftUI
import CheinRoute
import CheinDesign
import CheinAssets

struct JourneySeatsPage: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var mode = 0
    @State private var covers: [L05Cover] = []
    @State private var ask: L05Ask?
    @State private var toast: CheinCopy?

    private func present(_ kind: String, full: Bool, title: CheinCopy) {
        covers.append(L05Cover(kind: kind, full: full, title: title))
    }

    private func presentInvite() {
        present("invite", full: false, title: CheinCopy(zh: "邀请同行", en: "Invite a companion"))
    }

    private var solo: Bool { state == "solo" }
    private var showsLobby: Bool {
        switch state {
        case "normal", "solo", "invite-unknown", "invite-fail", "revoke-fail", "transfer-pending":
            return true
        default:
            return false
        }
    }
    private var actionNote: CheinCopy? {
        switch state {
        case "invite-unknown":
            return CheinCopy(zh: "结果还没确认，请稍后查询", en: "The result isn't confirmed yet. Check again shortly.")
        case "invite-fail":
            return CheinCopy(zh: "邀请失败", en: "Couldn't send invite")
        case "revoke-fail":
            return CheinCopy(zh: "撤销失败", en: "Couldn't undo that")
        default:
            return nil
        }
    }

    var body: some View {
        L05Screen(
            title: CheinCopy(zh: "开局大厅", en: "Round lobby"),
            trailing: showsLobby ? L05BarAction(symbol: "plus", label: CheinCopy(zh: "邀请同行", en: "Invite a companion"), action: presentInvite) : nil
        ) {
            if showsLobby {
                ScrollView {
                    live
                        .padding(.top, 4)
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    // The lobby here is the design's sample (a hosted journey-seats opens as missing-param,
                    // `L05Entry`): it carries no activity or topic id, so 去起点 exists only where samples do.
                    if CheinData.samplesAllowed {
                        L05InvCTA {
                            CheinButton(CheinCopy(zh: "去起点", en: "Go to start").text(lang)) {
                                l05.open(CheinLink.to("play-session"))
                            }
                        }
                    }
                }
            } else {
                ScrollView { blockedBody }
            }
        }
        .l05TitleGap()
        .overlay {
            L05SheetStack(covers: $covers) { cover in
                switch cover.kind {
                case "invite":
                    InviteSheet { toast = $0 }
                case "transfer":
                    TransferSheet(
                        nameSeed: state == "transfer-pending" ? CheinCopy(zh: "小北", en: "Xiao Bei").text(lang) : "",
                        // QA-139: never seed a phone number; the recipient types their own.
                        phoneSeed: "",
                        pendingNote: state == "transfer-pending" ? CheinCopy(zh: "结果还没确认，请再点一次", en: "The result isn't confirmed. Tap once more.") : nil,
                        notice: { toast = $0 }
                    ) { toast = $0 }
                default:
                    EditNameSheet { toast = $0 }
                }
            }
        }
        .l05AskOverlay($ask)
        .l05Toast($toast)
        .onAppear { openPendingTransfer() }
        .onChange(of: state) { _, _ in openPendingTransfer() }
    }

    private func openPendingTransfer() {
        guard state == "transfer-pending" else { return }
        guard !covers.contains(where: { $0.kind == "transfer" }) else { return }
        present("transfer", full: true, title: CheinCopy(zh: "转赠第 4 席", en: "Transfer seat 4"))
    }

    @ViewBuilder
    private var blockedBody: some View {
        switch state {
        case "loading":
            L05InvSkeleton(kind: .profile)
        case "missing-param":
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back"), boxed: true) { l05.back() }
            if sessionPage != nil {
                L05LinkButton(title: CheinCopy(zh: "查看我的订单", en: "View my orders")) {
                    l05.open(CheinLink.to("order-list"))
                }
            }
        case "no-permission":
            L05Status(symbol: "lock", title: CheinCopy(zh: "席位管理仅购票人可看", en: "Seat management is visible only to the ticket buyer"), boxed: true)
        case "signed-out":
            // State-gap lane (play): the lobby link is shared; seats, invites and transfers belong to an account.
            L05Status(symbol: "person", title: CheinCopy(zh: "登录后进入开局大厅", en: "Sign in to enter the lobby"), detail: CheinCopy(zh: "席位、邀请和转赠都跟着账号走", en: "Seats, invites and transfers stay with your account"), actionTitle: CheinCopy(zh: "登录", en: "Sign in"), boxed: true) { l05.open(CheinLink.to("login")) }
        case "error":
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "席位暂未加载", en: "Seats haven't loaded yet"), detail: CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later."), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), boxed: true, busy: true) { state = "normal" }
        default:
            EmptyView()
        }
    }

    private var live: some View {
        VStack(alignment: .leading, spacing: 0) {
            cover
            L05HitButton { present("editme", full: true, title: CheinCopy(zh: "以谁的身份游玩", en: "Play as")) } label: {
                L05Group(inset: 6) {
                    L05Cell(title: CheinCopy(zh: "以 探索者 身份游玩", en: "Play as Explorer"), value: CheinCopy(zh: "编辑", en: "Edit"))
                }
            }
            if !solo {
                company
            }
        }
        .padding(.bottom, CheinSpace.titleToContent)
    }

    /// 150 pt theme cover, darkened towards the bottom, title bottom-left.
    private var cover: some View {
        ZStack(alignment: .bottomLeading) {
            CheinPicture(L05Pic.cover(0))
            LinearGradient(
                colors: [CheinColor.settingsGround.opacity(0), CheinColor.settingsGround.opacity(0.8)],
                startPoint: .top,
                endPoint: .bottom
            )
            L05Text(copy: L05ReportData.theme, style: .title3, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.s + CheinRadius.xs / 4)
        }
        .frame(maxWidth: .infinity)
        .frame(height: CheinSpace.rowHeight * 2 + CheinSpace.titleToContent + CheinRadius.xs / 4)
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s + CheinRadius.xs / 4)
        .accessibilityElement(children: .combine)
    }

    private var company: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: CheinRadius.xs / 2) {
                L05Text(copy: CheinCopy(zh: "一起玩的人", en: "Who you play with"), style: .body, weight: .bold)
                L05Text(copy: CheinCopy(zh: "2/4", en: "2/4"), style: .body, weight: .medium, color: CheinColor.textSecondary)
                Spacer(minLength: CheinRadius.xs)
            }
            .frame(minHeight: CheinSpace.hit)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs / 2)
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                seat(
                    name: CheinCopy(zh: "探索者", en: "Explorer"),
                    mark: "探",
                    picture: L05Pic.memoji(2),
                    tag: CheinCopy(zh: "房主", en: "Host"),
                    open: false
                ) {
                    toast = CheinCopy(zh: "这是你", en: "This is you")
                }
                seat(name: CheinCopy(zh: "阿柚 · 第 2 席", en: "A-You · Seat 2"), mark: "柚", picture: L05Pic.memoji(0), tag: nil, open: false) {
                    l05.open(CheinLink.to("friend-profile"))
                }
                seat(name: CheinCopy(zh: "空位", en: "Open spot"), mark: "+", tag: nil, open: true) { presentInvite() }
                seat(name: CheinCopy(zh: "空位", en: "Open spot"), mark: "+", tag: nil, open: true) { presentInvite() }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.xs - CheinRadius.xs / 4)
            L05BlockTitle(title: CheinCopy(zh: "怎么玩", en: "How to play"), top: CheinSpace.cardGap)
            PlayModePicker(mode: $mode)
            L05InvGroupTitle(title: CheinCopy(zh: "已邀请", en: "Invited"), top: CheinSpace.side + CheinRadius.xs * 0.75)
            if let actionNote {
                L05NoteBanner(copy: actionNote)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.s)
            }
            L05Group(inset: 6) {
                HStack(spacing: CheinRadius.s) {
                    Text("3")
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.side + CheinRadius.xs / 4, alignment: .leading)
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                        L05Text(copy: CheinCopy(zh: "小北", en: "Xiao Bei"), style: .body, weight: .medium)
                        L05Text(copy: CheinCopy(zh: "链接 · 24 小时后过期", en: "Link · Expires in 24 hours"), style: .subhead, color: CheinColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    L05LinkButton(title: CheinCopy(zh: "撤回", en: "Withdraw"), danger: true) {
                        ask = L05Ask(
                            title: CheinCopy(zh: "撤回邀请？", en: "Withdraw invitation?"),
                            message: CheinCopy(zh: "小北将不能再用这个链接加入", en: "Xiao Bei can no longer join using this link"),
                            confirm: CheinCopy(zh: "撤回", en: "Withdraw"),
                            destructive: true
                        ) { toast = CheinCopy(zh: "已撤回", en: "Withdrawn") }
                    }
                }
                .padding(.leading, CheinSpace.side + 2)
                .padding(.trailing, CheinRadius.xs + 2)
                .padding(.vertical, CheinRadius.xs)
                .frame(minHeight: CheinSpace.rowHeight)
            }
            L05Group(inset: 6) {
                HStack(spacing: CheinRadius.s) {
                    Text("4")
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.side + CheinRadius.xs / 4, alignment: .leading)
                    L05Text(copy: CheinCopy(zh: "可转赠", en: "Transferable"), style: .body, weight: .medium)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    L05LinkButton(title: CheinCopy(zh: "转赠给同伴", en: "Transfer to a companion")) {
                        present("transfer", full: true, title: CheinCopy(zh: "转赠第 4 席", en: "Transfer seat 4"))
                    }
                }
                .padding(.leading, CheinSpace.side + 2)
                .padding(.trailing, CheinRadius.xs + 2)
                .padding(.vertical, CheinRadius.xs)
                .frame(minHeight: CheinSpace.rowHeight)
            }
        }
    }

    /// `.§seat` — 62 pt column, 56 pt circle (white memoji ground, or dashed + for an open spot), yellow tag over the
    /// bottom edge, 12 pt caption under it.
    private func seat(name: CheinCopy, mark: String, picture: String? = nil, tag: CheinCopy?, open: Bool, action: @escaping () -> Void) -> some View {
        L05HitButton(action: action) {
            VStack(spacing: CheinRadius.xs - CheinRadius.xs / 4) {
                ZStack(alignment: .bottom) {
                    ZStack {
                        if open {
                            Circle()
                                .strokeBorder(
                                    CheinColor.textPrimary.opacity(0.35),
                                    style: StrokeStyle(lineWidth: 1.5, dash: [CheinRadius.xs / 2 + 1, CheinRadius.xs / 2])
                                )
                            Text(mark)
                                .font(.chein(.title3, weight: .bold))
                                .foregroundStyle(CheinColor.textSecondary)
                        } else {
                            Circle().fill(CheinColor.primaryFill)
                            if let picture {
                                CheinPicture(picture, mode: .fit)
                                    .clipShape(Circle())
                            } else {
                                Text(mark)
                                    .font(.chein(.title3, weight: .bold))
                                    .foregroundStyle(CheinColor.primaryText)
                            }
                        }
                    }
                    .frame(width: L05InvSize.seatCircle, height: L05InvSize.seatCircle)
                    if let tag {
                        L05Text(copy: tag, style: .caption, weight: .semibold, color: CheinColor.textPrimary, align: .center)
                            .fixedSize()
                            .padding(.horizontal, CheinRadius.xs / 2 + 1)
                            .padding(.vertical, 1)
                            // 房主 chip: black, white and grey only (colour rule).
                            .background(CheinColor.settingsGround, in: CheinRadius.continuous(CheinRadius.xs / 2 + 1))
                            .offset(y: CheinRadius.xs / 2)
                    }
                }
                // `.§seat small` is centred while it fits one line; once it wraps the lines run flush-left (阿柚 · 第 2 / 席).
                L05Text(copy: name, style: .caption, color: CheinColor.textTertiary, align: .leading)
                    .frame(maxWidth: .infinity)
            }
            .frame(width: L05InvSize.seatColumn)
            .frame(minHeight: CheinSpace.hit)
            .contentShape(Rectangle())
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(tag.map { "\(name.text(lang)) · \($0.text(lang))" } ?? name.text(lang)))
    }
}

/// Sheet 邀请同行 — the shareable invite card (cover, dark scrim, QR top-right), 发给微信好友 and a busy 保存图片.
private struct InviteSheet: View {
    var outcome: (CheinCopy) -> Void
    @Environment(\.l05DismissSheet) private var dismissSheet
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            ZStack(alignment: .bottomLeading) {
                CheinPicture(L05Pic.cover(0))
                CheinColor.settingsGround.opacity(0.55)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    L05Text(copy: L05ReportData.theme, style: .title3, weight: .bold)
                    L05Text(copy: CheinCopy(zh: "探索者 邀请你 · 剩 2 席", en: "Explorer invites you · 2 spots left"), style: .footnote, color: CheinColor.textSecondary)
                }
                .padding(.leading, CheinSpace.side)
                .padding(.bottom, CheinRadius.s + CheinRadius.xs / 4)
                .padding(.trailing, CheinSpace.rowHeight + CheinSpace.side)
                Image(systemName: "qrcode")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(CheinRadius.xs * 0.75)
                    .frame(width: CheinSpace.rowHeight + CheinRadius.xs / 4, height: CheinSpace.rowHeight + CheinRadius.xs / 4)
                    .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                    .padding(CheinRadius.s + CheinRadius.xs / 4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .accessibilityLabel(Text(CheinCopy(zh: "邀请二维码", en: "Invite QR code").text(lang)))
            }
            .frame(maxWidth: .infinity)
            .frame(height: CheinSpace.rowHeight * 3 - CheinRadius.xs + CheinRadius.xs / 4)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            if CheinData.samplesAllowed {
                CheinButton(CheinCopy(zh: "发给微信好友", en: "Send to WeChat friends").text(lang)) {
                    dismissSheet()
                    outcome(CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend"))
                }
                L05BusyButton(title: CheinCopy(zh: "保存图片", en: "Save image"), kind: .secondary) {
                    outcome(CheinCopy(zh: "已保存到相册", en: "Saved to Photos"))
                }
            } else {
                // Release and live sessions: nothing above is sent or saved, so the system share sheet and a real copy instead.
                let name = CheinCopy(zh: "城瘾", en: "Chein").text(lang)
                CheinShareTargets(title: name, text: name, link: CheinShareLink.link()) {
                    dismissSheet()
                    outcome(CheinShareTargets.copied)
                }
            }
        }
        .padding(CheinSpace.side)
    }
}

/// Sheet 转赠第 4 席 (`rjact 'transfer'`): an empty 称呼 toasts 请填写称呼; a phone that isn't /^1\d{10}$/ turns the
/// field red with 手机号格式不对 (kept until the next try); a valid form spins 0.9 s, closes, and toasts the outcome.
struct TransferSheet: View {
    var pendingNote: CheinCopy? = nil
    var notice: (CheinCopy) -> Void
    var onDone: (CheinCopy) -> Void
    @Environment(\.l05DismissSheet) private var dismissSheet
    @Environment(\.cheinLang) private var lang
    @State private var name: String
    @State private var phone: String
    @State private var phoneError = false

    init(
        nameSeed: String = "",
        phoneSeed: String = "",
        pendingNote: CheinCopy? = nil,
        notice: @escaping (CheinCopy) -> Void,
        onDone: @escaping (CheinCopy) -> Void
    ) {
        self.pendingNote = pendingNote
        self.notice = notice
        self.onDone = onDone
        _name = State(initialValue: nameSeed)
        _phone = State(initialValue: phoneSeed)
    }
    @State private var spinning = false
    @State private var taps = 0
    @State private var warned = 0
    @State private var sent = 0

    private var phoneDigits: String { phone.filter(\.isNumber) }
    private var phoneOK: Bool { phoneDigits.count == 11 && phoneDigits.hasPrefix("1") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L05InsetField(
                    title: CheinCopy(zh: "称呼", en: "Name"),
                    prompt: CheinCopy(zh: "对方怎么称呼", en: "What to call them"),
                    text: $name,
                    limit: 20
                )
                L05InsetField(
                    title: CheinCopy(zh: "手机号", en: "Phone number"),
                    prompt: CheinCopy(zh: "11 位手机号", en: "11-digit phone number"),
                    text: $phone,
                    limit: 11,
                    digits: true,
                    error: phoneError,
                    hint: phoneError ? CheinCopy(zh: "手机号格式不对", en: "Enter a valid phone number") : nil
                )
                if let pendingNote {
                    L05NoteBanner(copy: pendingNote)
                }
                Button(action: submit) {
                    HStack(spacing: CheinRadius.xs) {
                        Text(CheinCopy(zh: "确认转赠", en: "Confirm transfer").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        if spinning {
                            ProgressView().controlSize(.small).tint(CheinColor.primaryText)
                        }
                    }
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .opacity(spinning ? 0.72 : 1)
                }
                .buttonStyle(L05PressStyle())
                .disabled(spinning)
                .cheinHaptic(.medium, trigger: taps)
                .cheinHaptic(.warning, trigger: warned)
                .cheinHaptic(.success, trigger: sent)
            }
            .padding(CheinSpace.side)
            .animation(CheinMotion.glass, value: phoneError)
        }
        #if os(iOS)
        .scrollDismissesKeyboard(.interactively)
        #endif
    }

    private func submit() {
        guard !spinning else { return }
        taps += 1
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            warned += 1
            notice(CheinCopy(zh: "请填写称呼", en: "Enter a name"))
            return
        }
        guard phoneOK else {
            warned += 1
            phoneError = true
            return
        }
        phoneError = false
        spinning = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            sent += 1
            dismissSheet()
            onDone(CheinCopy(zh: "已转赠，对方会收到短信", en: "Transferred. They'll get a text"))
        }
    }
}

/// Sheet 以谁的身份游玩 — 游戏内称呼 (12 chars, prefilled 探索者) and a busy 保存 that toasts 已保存.
struct EditNameSheet: View {
    var onDone: (CheinCopy) -> Void
    @Environment(\.cheinLang) private var lang
    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L05InsetField(
                title: CheinCopy(zh: "游戏内称呼", en: "In-game name"),
                prompt: CheinCopy(zh: "探索者", en: "Explorer"),
                text: $name,
                limit: 12
            )
            L05BusyButton(title: CheinCopy(zh: "保存", en: "Save")) {
                onDone(CheinCopy(zh: "已保存", en: "Saved"))
            }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .onAppear {
            if name.isEmpty { name = CheinCopy(zh: "探索者", en: "Explorer").text(lang) }
        }
    }
}

/// `.field` with the inset label (12 pt, 10 pt from the top, 18 pt in), 62 pt tall, 22 pt corners. Focus lifts the
/// ground; an error tints it red and shows the hint in red underneath.
struct L05InsetField: View {
    let title: CheinCopy
    let prompt: CheinCopy
    @Binding var text: String
    var limit: Int
    var digits: Bool = false
    var error: Bool = false
    var hint: CheinCopy? = nil
    @Environment(\.cheinLang) private var lang
    @FocusState private var focused: Bool

    private var ground: Color {
        if error { return CheinColor.destructive.opacity(0.2) }
        if focused { return CheinColor.secondaryFill }
        return CheinColor.surface
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            ZStack(alignment: .topLeading) {
                TextField("", text: $text, prompt: Text(prompt.text(lang)).foregroundStyle(CheinColor.textTertiary))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .focused($focused)
                    .padding(.top, CheinSpace.sectionTop)
                    .padding(.bottom, CheinRadius.s)
                    .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
                    .frame(minHeight: CheinSpace.rowHeight)
                    #if os(iOS)
                    .keyboardType(digits ? .numberPad : .default)
                    #endif
                L05Text(copy: title, style: .caption, weight: .medium, color: CheinColor.textTertiary)
                    .padding(.top, CheinRadius.xs + CheinRadius.xs / 4)
                    .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
                    .allowsHitTesting(false)
            }
            .background { L05FocusPad { focused = true } }
            .background(ground, in: CheinRadius.continuous(CheinRadius.card))
            .animation(CheinMotion.glass, value: focused)
            .animation(CheinMotion.glass, value: error)
            .onChange(of: text) { _, value in
                var next = value
                if digits { next = String(next.filter(\.isNumber)) }
                if next.count > limit { next = String(next.prefix(limit)) }
                if next != value { text = next }
            }
            if let hint {
                L05Text(copy: hint, style: .caption, color: error ? CheinColor.destructive : CheinColor.textTertiary)
                    .padding(.horizontal, CheinRadius.xs - CheinRadius.xs / 4)
                    .transition(.opacity)
            }
        }
    }
}
