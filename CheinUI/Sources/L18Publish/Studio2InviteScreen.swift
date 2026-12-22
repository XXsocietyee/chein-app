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
            // Author look: light palette and ground, white round buttons, black primary (AGENT-RULES · Look). The
            // merchant side asks for light everywhere: status bar, bar buttons, menus, alerts, keyboard.
            .studio2AuthorSide()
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
        case .signedOut:
            L18Cuv(
                icon: "person.crop.circle",
                title: CheinCopy(zh: "登录后请人试玩", en: "Sign in to invite"),
                button: CheinCopy(zh: "登录", en: "Sign in")
            ) {
                pushed = L18Route("login")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        case .failed:
            L18Cuv.error(
                CheinCopy(zh: "无法载入邀请", en: "Unable to load invite"),
                icon: "exclamationmark.triangle",
                detail: nil,
                button: CheinCopy(zh: "重试", en: "Try again")
            ) {
                Task { await model.load() }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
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
    @Environment(\.cheinPalette) private var palette
    /// `.shr span` 50 pt round share target, larger with Dynamic Type.
    @ScaledMetric(relativeTo: .body) private var targetSide: CGFloat = 50
    /// `.avs > *` 38 pt faces, larger with Dynamic Type.
    @ScaledMetric(relativeTo: .subheadline) private var faceSide: CGFloat = 38
    @State private var notice: CheinCopy?
    @State private var noticeTick = 0

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    /// The link the QR and the share carry; nil while the app has no share base (then the QR carries the code alone).
    private var link: String? { CheinShareLink.link("t/\(lobby.code)") }
    private var qrText: String { link ?? lobby.code }
    /// The QR side only exists while there is a link to put in it: a bare code would lead nowhere when scanned.
    private var showsQR: Bool { model.flipped && link != nil && !model.isDead }
    private var shareText: String {
        t("\(lobby.author.name) 邀请你试玩\n\(lobby.storyTitle)\n邀请码 \(lobby.code)",
          "\(lobby.author.name) invites you to test\n\(lobby.storyTitle)\nInvite code \(lobby.code)")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap + 2) {
                card
                shareRow
                group
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinFormMetrics.fieldGap)
            .padding(.bottom, CheinSpace.sectionTop)
        }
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
            if let last = lobby.friends.last { announce(t("\(last.name) 已加入", "\(last.name) joined")) }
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
        // `.sd` 0 22px 50px rgba(0,0,0,.22): the card's lift on the light ground.
        .shadow(color: palette.textPrimary.opacity(0.22), radius: 25, y: 22)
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
                .frame(minHeight: Self.codeHeight)
                .background(palette.primaryText.opacity(0.11), in: CheinRadius.continuous(CheinRadius.fieldArea))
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
                .foregroundStyle(palette.primaryText.opacity(0.62))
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
        // The black card is the primary fill; everything on it is drawn in `primaryText`.
        .background(palette.primaryFill)
        .foregroundStyle(palette.primaryText)
        .clipShape(CheinRadius.continuous(CheinRadius.l))
    }

    /// `.cod` height 68: the code field on the card.
    private static let codeHeight: CGFloat = 68

    private func codeAction(_ title: String, run: @escaping () async -> Void) -> some View {
        Button {
            Task { await run() }
        } label: {
            Text(title).font(.chein(.footnote, weight: .semibold))
        }
        .buttonStyle(.plain)
        .foregroundStyle(palette.primaryText)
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
                palette.systemFillStrong
            }
            .frame(maxWidth: .infinity)
            .frame(height: 222)
            .clipped()
            .overlay {
                LinearGradient(colors: [palette.primaryFill.opacity(0), palette.primaryFill], startPoint: UnitPoint(x: 0.5, y: 0.4), endPoint: .bottom)
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: lobby.storyTitle)
                    .font(.chein(.title1, weight: .bold))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(t("第 \(lobby.version) 版 · 未上线", "Version \(lobby.version) · Not published"))
                    .font(.chein(.footnote))
                    .foregroundStyle(palette.primaryText.opacity(0.75))
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.bottom, CheinRadius.xs)
        }
    }

    private var back: some View {
        VStack(spacing: CheinSpace.side - 2) {
            Studio2InviteQRView(text: qrText, label: t("邀请二维码", "Invite QR code"))
            Text(t("扫码加入", "Scan to join"))
                .font(.chein(.subhead, weight: .semibold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.surface)
        .foregroundStyle(palette.textPrimary)
        .clipShape(CheinRadius.continuous(CheinRadius.l))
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
                .foregroundStyle(selected ? palette.primaryText : palette.textPrimary)
                .frame(width: targetSide, height: targetSide)
                .background(selected ? palette.primaryFill : palette.surface, in: Circle())
                .shadow(color: palette.textPrimary.opacity(0.07), radius: 9, y: 6)
                .accessibilityHidden(true)
            Text(title)
                .font(.chein(.caption))
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minWidth: 62, minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    // MARK: group

    private var seatLine: String {
        if lobby.isFull { return t("已满", "Full") }
        switch lobby.friends.count {
        case 0: return t("等待加入", "Waiting")
        default: return t("已加入 \(lobby.friends.count) 人", "\(lobby.friends.count) joined")
        }
    }

    private var group: some View {
        HStack(spacing: CheinRadius.s) {
            // The first three faces (author first), then +N; up to 36 testers per version.
            let faces = Studio2InviteRules.faces(lobby.people)
            HStack(spacing: -9) {
                ForEach(faces.shown) { person in
                    Studio2InviteAvatar(person: person, size: faceSide)
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.2).combined(with: .opacity))
                }
                if faces.more > 0 {
                    Text(verbatim: "+\(faces.more)")
                        .font(.chein(.caption, weight: .semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .padding(.horizontal, CheinRadius.xs)
                        .foregroundStyle(palette.textPrimary)
                        .frame(minWidth: faceSide, minHeight: faceSide)
                        .background(palette.strong, in: Capsule())
                        .overlay(Capsule().stroke(palette.ground, lineWidth: 2.5))
                } else if !lobby.isFull {
                    Image(systemName: "plus")
                        .font(.chein(.footnote))
                        .foregroundStyle(palette.textTertiary)
                        .frame(width: faceSide, height: faceSide)
                        .background(palette.raised, in: Circle())
                        .overlay(Circle().stroke(palette.ground, lineWidth: 2.5))
                }
            }
            .accessibilityHidden(true)
            Text(seatLine)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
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
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs)
        .background(palette.ground)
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

    @Environment(\.cheinPalette) private var palette

    /// A face without a photo: the author side draws it black (`.avs > *` #111), the player side dark grey
    /// (`.jn .avs > i` #3a3a3d); "me" is the white primary on the player side.
    private var fill: Color {
        if me { return palette.primaryFill }
        return palette.side == .player ? palette.strong : palette.primaryFill
    }

    private var ink: Color {
        if me { return palette.primaryText }
        return palette.side == .player ? palette.textPrimary : palette.primaryText
    }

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
        .overlay(Circle().stroke(palette.ground, lineWidth: 2.5))
    }

    private var initial: some View {
        Text(verbatim: person.initial)
            .font(.chein(.footnote, weight: .bold))
            .foregroundStyle(ink)
            .frame(width: size, height: size)
            .background(fill)
    }
}

private struct Studio2InviteSkeleton: View {
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        // `.skl` 372 pt card and `.skl.s2` 70 pt share row, #e6e7e7 on the ground.
        VStack(spacing: CheinSpace.cardGap) {
            CheinRadius.continuous(CheinRadius.l).fill(palette.raised).frame(height: 372)
            CheinRadius.continuous(CheinRadius.fieldArea).fill(palette.raised).frame(height: 70)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinFormMetrics.fieldGap)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: "…"))
        .accessibilityAddTraits(.updatesFrequently)
    }
}
