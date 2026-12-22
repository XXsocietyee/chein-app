import CheinDesign
import CheinRoute
import SwiftUI

/// studio2-invite · 请人试玩, the author's side (ui2-1222 spec `#iv` phone 1; HTML `proto/pages/studio2/zz-studio2-invite.js`).
///
/// A black card with the cover, the story, the version and the code. Tap the code to copy it; 二维码 turns the card over
/// (a cross-fade with Reduce Motion); 收回 strikes the code out and stops sharing until 换一个新码. Friends pop into the
/// row as they join; 开始试玩 is enabled once one friend is there.
///
/// Route params: `draftID`. In a build without a server for invite codes the page shows only the not-open state.
struct Studio2InviteScreen: View {
    var state: String
    @StateObject private var model: Studio2InviteModel
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @Environment(\.l18HasSystemBack) private var hasSystemBack
    @Environment(\.scenePhase) private var scenePhase
    @State private var pushed: L18Route?

    init(state: String, params: [String: String]) {
        self.state = state
        _model = StateObject(wrappedValue: Studio2InviteModel(draftID: params["draftID"] ?? "", state: state))
    }

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        content
            .navigationTitle(t("请人试玩", "Invite"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                if !hasSystemBack {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(t("关闭", "Close"), systemImage: "xmark") { leave() }
                    }
                }
            }
            // Author look: light ground, white round buttons, black primary (AGENT-RULES · Look). The app is dark by
            // default, so the page asks for light everywhere: status bar, bar buttons, menus, alerts, keyboard.
            .environment(\.colorScheme, .light)
            .cheinPageColorScheme(.light)
            .cheinRoleBoundary(fixed: .light)
            .preferredColorScheme(.light)
            .l18Push($pushed)
            .task { await model.load() }
            .onChange(of: scenePhase) { _, phase in
                // Friends who joined while the app was away (the arrival stream may have ended).
                if phase == .active { Task { await model.refresh() } }
            }
            .onDisappear { model.stop() }
            .accessibilityIdentifier("studio2-invite")
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            Studio2InviteSkeleton()
        case .ready:
            if let lobby = model.lobby {
                Studio2InviteAuthorPage(model: model, lobby: lobby, leave: leave)
            }
        case .notOpen:
            CheinUnavailable(.notOpen, actionTitle: CheinCopy(zh: "返回", en: "Back")) { leave() }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(.background.secondary)
        case .signedOut:
            unavailable(title: t("登录后请人试玩", "Sign in to invite"), symbol: "person.crop.circle", action: t("登录", "Sign in")) {
                pushed = L18Route("login")
            }
        case .failed:
            unavailable(title: t("无法载入邀请", "Unable to load invite"), symbol: "exclamationmark.triangle", action: t("重试", "Try again")) {
                Task { await model.load() }
            }
        }
    }

    private func unavailable(title: String, symbol: String, action: String, run: @escaping () -> Void) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: symbol)
        } actions: {
            Button(action, action: run)
                .buttonStyle(.cheinPrimary)
        }
        .background(.background.secondary)
    }

    private func leave() { l18Leave(popAction, dismiss) }
}

private struct Studio2InviteAuthorPage: View {
    @ObservedObject var model: Studio2InviteModel
    var lobby: Studio2InviteLobby
    var leave: () -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var notice: CheinCopy?
    @State private var noticeTick = 0

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    /// The link the QR and the share carry; nil while the app has no share base (then the QR carries the code alone).
    private var link: String? { CheinShareLink.link("t/\(lobby.code)") }
    private var qrText: String { link ?? lobby.code }
    /// The QR side only exists while there is a link to put in it: a bare code would lead nowhere when scanned.
    private var showsQR: Bool { model.flipped && link != nil && !model.isDead }
    private var shareText: String {
        t("\(lobby.author.name)请你试玩《\(lobby.storyTitle)》，邀请码 \(lobby.code)",
          "\(lobby.author.name) invites you to try “\(lobby.storyTitle)”. Code \(lobby.code)")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap + 2) {
                card
                shareRow
                group
            }
            .padding(.horizontal, CheinSpace.side - 2)
            .padding(.top, CheinRadius.s)
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .background(.background.secondary)
        .safeAreaInset(edge: .bottom) { startBar }
        .overlay(alignment: .bottom) {
            if let notice {
                L18Toast(copy: notice)
                    .padding(.bottom, CheinSpace.cta + CheinSpace.sectionTop)
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.7), value: lobby.friends)
        .cheinHaptic(.light, trigger: model.arrivedTick)
        .cheinHaptic(.success, trigger: model.copyTick)
        .onChange(of: model.arrivedTick) { _, _ in
            if let last = lobby.friends.last { announce(t("\(last.name)加入了", "\(last.name) joined")) }
        }
        .onChange(of: model.notice) { _, value in
            if let value {
                show(value)
                model.notice = nil
            }
        }
    }

    // MARK: card

    private var card: some View {
        Studio2InviteFlip(angle: reduceMotion ? 0 : (showsQR ? 180 : 0), fade: reduceMotion, showBack: showsQR) {
            front
        } back: {
            back
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(response: 0.7, dampingFraction: 0.86), value: showsQR)
        .shadow(color: .black.opacity(0.2), radius: 25, y: 22)
    }

    private var front: some View {
        VStack(alignment: .leading, spacing: 0) {
            cover
            Button(action: model.copyCode) {
                HStack {
                    Text(verbatim: lobby.code)
                        .font(.chein(.title1, weight: .bold))
                        .fontDesign(.monospaced)
                        .strikethrough(model.isDead)
                        .opacity(model.isDead ? 0.32 : 1)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CheinRadius.s)
                    Image(systemName: model.copied ? "checkmark" : "doc.on.doc")
                        .font(.chein(.body, weight: .semibold))
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: CheinHit.minimum + 4, height: CheinHit.minimum + 4)
                        .accessibilityHidden(true)
                }
                .padding(.leading, CheinSpace.side + 2)
                .padding(.trailing, CheinRadius.xs)
                .frame(minHeight: 68)
                .background(Color.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(model.isDead)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side + 4)
            .accessibilityLabel(Text(lobby.withdrawn ? t("邀请码已收回", "Code withdrawn") : model.isExpired ? t("邀请码已过期", "Code expired") : t("邀请码", "Invite code")))
            .accessibilityValue(Text(verbatim: Studio2InviteCode.spelled(lobby.code)).speechSpellsOutCharacters())
            .accessibilityHint(model.isDead ? Text("") : Text(t("轻点拷贝", "Tap to copy")))

            HStack {
                // From expiresAt (one day by default). The model's clock ticks each minute and when the code runs out,
                // so 今天 / 明天 stays right and the card turns to 已过期 by itself.
                Text(lobby.withdrawn ? t("这个码不能用了", "This code no longer works")
                     : model.isExpired ? t("已过期", "Expired")
                     : Studio2InviteRules.expiryText(lobby.expiresAt, now: model.now, english: lang == .en))
                .font(.chein(.footnote))
                .foregroundStyle(Color.white.opacity(0.62))
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinRadius.s)
                if model.isDead {
                    // Withdrawn or run out: one action, a new code.
                    codeAction(t("换一个新码", "New code")) { await model.renew() }
                } else {
                    // A live code keeps its letters; 延长 only moves its end.
                    codeAction(t("延长", "Extend")) { await model.renew() }
                    codeAction(t("收回", "Withdraw")) { await model.withdraw() }
                }
            }
            .padding(.horizontal, CheinSpace.side + 4)
            .padding(.bottom, CheinRadius.s)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.black)
        .foregroundStyle(.white)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
    }

    private func codeAction(_ title: String, run: @escaping () async -> Void) -> some View {
        Button {
            Task { await run() }
        } label: {
            Text(title).font(.chein(.footnote, weight: .semibold))
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
        .disabled(model.working)
        .opacity(model.working ? 0.5 : 1)
    }

    private var cover: some View {
        ZStack(alignment: .bottomLeading) {
            AsyncImage(url: lobby.coverURL) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Color.gray.opacity(0.35)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 222)
            .clipped()
            .overlay {
                LinearGradient(colors: [.black.opacity(0), .black], startPoint: UnitPoint(x: 0.5, y: 0.4), endPoint: .bottom)
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: lobby.storyTitle)
                    .font(.chein(.title1, weight: .bold))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(t("第 \(lobby.version) 版 · 没上线", "Version \(lobby.version) · Not published"))
                    .font(.chein(.footnote))
                    .foregroundStyle(Color.white.opacity(0.75))
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.bottom, CheinRadius.xs)
        }
    }

    private var back: some View {
        VStack(spacing: CheinSpace.side - 2) {
            Studio2InviteQRView(text: qrText, label: t("邀请二维码", "Invite QR code"))
            Text(t("用微信或相机扫一扫", "Scan with WeChat or Camera"))
                .font(.chein(.subhead, weight: .semibold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.white)
        .foregroundStyle(Color.black)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
    }

    // MARK: share row

    private var shareRow: some View {
        // 二维码 and 拷贝链接 only exist while the app has a share base: a bare code in a QR leads nowhere.
        let items = HStack(alignment: .top) {
            send
            if link != nil {
                Spacer(minLength: 0)
                qrButton
                Spacer(minLength: 0)
                copyLink
            }
            Spacer(minLength: 0)
            more
        }
        return Group {
            if typeSize.isAccessibilitySize {
                Grid(horizontalSpacing: CheinSpace.cardGap, verticalSpacing: CheinSpace.cardGap) {
                    if link != nil {
                        GridRow { send; qrButton }
                        GridRow { copyLink; more }
                    } else {
                        GridRow { send; more }
                    }
                }
                .frame(maxWidth: .infinity)
            } else {
                items.padding(.horizontal, CheinRadius.s)
            }
        }
        .opacity(model.isDead ? 0.3 : 1)
        .disabled(model.isDead)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(t("分享", "Share")))
    }

    /// The system share sheet (WeChat is offered there). Labelled 发送, not 微信: the repo has no WeChat share entry yet.
    private var send: some View {
        Group {
            if let link, let url = URL(string: link) {
                ShareLink(item: url, subject: Text(verbatim: lobby.storyTitle), message: Text(verbatim: shareText)) {
                    target("paperplane", t("发送", "Send"))
                }
            } else {
                ShareLink(item: shareText, subject: Text(verbatim: lobby.storyTitle)) {
                    target("paperplane", t("发送", "Send"))
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var qrButton: some View {
        Button {
            model.flipped.toggle()
            announce(model.flipped ? t("二维码", "QR code") : t("邀请码", "Invite code"))
        } label: {
            target("qrcode", t("二维码", "QR code"), selected: showsQR)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(showsQR ? .isSelected : [])
    }

    @ViewBuilder
    private var copyLink: some View {
        Button {
            guard let link else { return }
            CheinShareTargets.copy(link)
            show(CheinShareTargets.copied)
        } label: {
            target("link", t("拷贝链接", "Copy link"))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var more: some View {
        if link != nil, let image = Studio2InviteQR.image(for: qrText) {
            let qr = Image(decorative: image, scale: 1)
            ShareLink(item: qr, message: Text(verbatim: shareText), preview: SharePreview(lobby.storyTitle, image: qr)) {
                target("square.and.arrow.up", t("更多", "More"))
            }
            .buttonStyle(.plain)
        } else {
            ShareLink(item: shareText) { target("square.and.arrow.up", t("更多", "More")) }
                .buttonStyle(.plain)
        }
    }

    private func target(_ symbol: String, _ title: String, selected: Bool = false) -> some View {
        VStack(spacing: 7) {
            Image(systemName: symbol)
                .font(.chein(.body))
                .foregroundStyle(selected ? Color.white : Color.primary)
                .frame(width: 50, height: 50)
                .background(selected ? Color.black : Color.white, in: Circle())
                .shadow(color: .black.opacity(0.07), radius: 9, y: 6)
                .accessibilityHidden(true)
            Text(title)
                .font(.chein(.caption))
                .foregroundStyle(Color.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minWidth: 62, minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    // MARK: group

    private var seatLine: String {
        if lobby.isFull { return t("人满了", "Full") }
        switch lobby.friends.count {
        case 0: return t("等朋友加入", "Waiting for friends")
        case 1: return t("\(lobby.friends[0].name) 到了", "\(lobby.friends[0].name) is here")
        default: return t("\(lobby.friends.count) 个人到了", "\(lobby.friends.count) people are here")
        }
    }

    private var group: some View {
        HStack(spacing: CheinRadius.s) {
            // The first three faces (author first), then +N; up to 36 testers per version.
            let faces = Studio2InviteRules.faces(lobby.people)
            HStack(spacing: -9) {
                ForEach(faces.shown) { person in
                    Studio2InviteAvatar(person: person, size: 38)
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.2).combined(with: .opacity))
                }
                if faces.more > 0 {
                    Text(verbatim: "+\(faces.more)")
                        .font(.chein(.caption, weight: .semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .padding(.horizontal, CheinRadius.xs)
                        .frame(minWidth: 38, minHeight: 38)
                        .background(Color.gray.opacity(0.25), in: Capsule())
                        .overlay(Capsule().stroke(.background.secondary, lineWidth: 2.5))
                } else if !lobby.isFull {
                    Image(systemName: "plus")
                        .font(.chein(.footnote))
                        .foregroundStyle(.secondary)
                        .frame(width: 38, height: 38)
                        .background(Color.gray.opacity(0.18), in: Circle())
                        .overlay(Circle().stroke(.background.secondary, lineWidth: 2.5))
                }
            }
            .accessibilityHidden(true)
            Text(seatLine)
                .font(.chein(.subhead, weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, CheinRadius.xs - 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(t("\(lobby.people.count) 人：", "\(lobby.people.count) people: ") + lobby.people.prefix(4).map(\.name).joined(separator: "，") + (lobby.people.count > 4 ? t(" 等", " and others") : "")))
        .accessibilityValue(Text(seatLine))
    }

    private var startBar: some View {
        Button {
            Task { if await model.start() { leave() } }
        } label: {
            HStack(spacing: CheinRadius.xs) {
                if model.starting { ProgressView() }
                Text(model.starting ? t("正在开始…", "Starting…") : t("开始试玩", "Start"))
            }
        }
        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
        .disabled(!lobby.canStart || model.starting)
        .padding(.horizontal, CheinSpace.side - 2)
        .padding(.top, CheinRadius.xs)
        .background(.background.secondary)
    }

    // MARK: feedback

    private func show(_ copy: CheinCopy) {
        noticeTick += 1
        let tick = noticeTick
        withAnimation { notice = copy }
        announce(copy.text(lang))
        Task {
            try? await Task.sleep(for: .seconds(4))
            if tick == noticeTick { withAnimation { notice = nil } }
        }
    }

    private func announce(_ text: String) {
        AccessibilityNotification.Announcement(text).post()
    }
}

/// Turns the card over in 3D; with Reduce Motion the two sides cross-fade in place.
private struct Studio2InviteFlip<Front: View, Back: View>: View, Animatable {
    var angle: Double
    var fade: Bool
    var showBack: Bool
    @ViewBuilder var front: Front
    @ViewBuilder var back: Back

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    private var backVisible: Bool { fade ? showBack : angle >= 90 }

    var body: some View {
        ZStack {
            front
                .opacity(backVisible ? 0 : 1)
                .accessibilityHidden(showBack)
            back
                .rotation3DEffect(.degrees(fade ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                .opacity(backVisible ? 1 : 0)
                .accessibilityHidden(!showBack)
        }
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.35)
    }
}

struct Studio2InviteAvatar: View {
    var person: Studio2InviteFriend
    var size: CGFloat
    var me = false

    var body: some View {
        Group {
            if let url = person.avatarURL {
                AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { initial }
            } else {
                initial
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(.background.secondary, lineWidth: 2.5))
    }

    private var initial: some View {
        Text(verbatim: person.initial)
            .font(.chein(.footnote, weight: .bold))
            .foregroundStyle(me ? Color.black : Color.white)
            .frame(width: size, height: size)
            .background(me ? Color.white : Color.black)
    }
}

private struct Studio2InviteSkeleton: View {
    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            RoundedRectangle(cornerRadius: 30, style: .continuous).fill(.quaternary).frame(height: 372)
            RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.quaternary).frame(height: 70)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side - 2)
        .padding(.top, CheinRadius.s)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background.secondary)
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: "…"))
        .accessibilityAddTraits(.updatesFrequently)
    }
}
