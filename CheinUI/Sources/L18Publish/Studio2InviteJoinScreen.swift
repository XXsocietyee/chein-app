import CheinDesign
import CheinRoute
import SwiftUI

/// studio2-invite-join · 试玩邀请, what the invited friend sees (ui2-1222 spec `#iv` phone 2).
///
/// A full-screen cover: who invites, the story, that it is not published yet, and who is already in (three faces and
/// `+N`). 加入 puts this person in; the button then waits for the author (the start signal is not in the contract yet).
/// A wrong, expired or withdrawn code is one answer: 这个码不能用了. After 5 wrong tries: 尝试次数过多, 15 minutes.
/// Player look: black ground, white primary.
///
/// Route params: `code` (from the link or QR). In a build without a server for invite codes the page shows only the
/// not-open state.
struct Studio2InviteJoinScreen: View {
    var state: String
    @StateObject private var model: Studio2InviteJoinModel
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @Environment(\.l18HasSystemBack) private var hasSystemBack
    @State private var pushed: L18Route?

    init(state: String, params: [String: String]) {
        self.state = state
        _model = StateObject(wrappedValue: Studio2InviteJoinModel(code: params["code"] ?? "", state: state))
    }

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        content
            .navigationTitle(t("试玩邀请", "Invitation"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            #endif
            .toolbar {
                if !hasSystemBack {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(t("关闭", "Close"), systemImage: "xmark") { leave() }
                    }
                }
            }
            .environment(\.colorScheme, .dark)
            // The invitee's page is on the player side (proto `.studio2-invite-join` #000): the dark palette, whatever
            // side the presenter is on.
            .environment(\.cheinPalette, .player)
            .l18Push($pushed)
            .task { await model.load() }
            .accessibilityIdentifier("studio2-invite-join")
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            Studio2InviteJoinSkeleton()
        case .ready:
            if let invitation = model.invitation {
                Studio2InviteCard(model: model, invitation: invitation, leave: leave) { pushed = L18Route("login") }
            }
        case .notOpen:
            CheinUnavailable(.notOpen, actionTitle: CheinCopy(zh: "返回", en: "Back")) { leave() }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(Studio2InviteJoinGround())
        case .unusable:
            stop(CheinCopy(zh: "这个码不能用了", en: "This code no longer works"), symbol: "xmark.circle", detail: nil)
        case .blocked:
            stop(CheinCopy(zh: "尝试次数过多", en: "Too many attempts"), symbol: "hourglass",
                 detail: CheinCopy(zh: "\(Studio2InviteRules.blockMinutes) 分钟后重试",
                                   en: "Try again in \(Studio2InviteRules.blockMinutes) minutes"))
        case .failed:
            L18Cuv.error(
                CheinCopy(zh: "无法载入邀请", en: "Unable to load invitation"),
                icon: "exclamationmark.triangle",
                detail: nil,
                button: CheinCopy(zh: "重试", en: "Try again")
            ) {
                Task { await model.load() }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Studio2InviteJoinGround())
        }
    }

    private func stop(_ title: CheinCopy, symbol: String, detail: CheinCopy?) -> some View {
        L18Cuv(icon: symbol, title: title, detail: detail, button: CheinCopy(zh: "好", en: "OK")) { leave() }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Studio2InviteJoinGround())
    }

    private func leave() { l18Leave(popAction, dismiss) }
}

private struct Studio2InviteCard: View {
    @ObservedObject var model: Studio2InviteJoinModel
    var invitation: Studio2InviteInvitation
    var leave: () -> Void
    var signIn: () -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinPalette) private var palette
    @ScaledMetric(relativeTo: .title3) private var seat: CGFloat = 48
    @State private var confirmLeave = false
    @State private var notice: CheinCopy?

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    private var facts: String {
        var parts = [t("未上线", "Not published"), t("\(invitation.chapters) 章", "\(invitation.chapters) chapters")]
        if let km = invitation.walkKilometres {
            let value = km.formatted(.number.precision(.fractionLength(0...1)))
            parts.append(t("步行约 \(value) 公里", "About \(value) km on foot"))
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        // Bottom-anchored like the spec; when the text is too tall (AX sizes) the same content scrolls.
        ViewThatFits(in: .vertical) {
            sheetContent.frame(maxHeight: .infinity, alignment: .bottom)
            ScrollView { sheetContent }
        }
        .foregroundStyle(palette.textPrimary)
        .background {
            // `.bg:after`: the cover fades into the page ground under the text.
            ZStack {
                palette.ground
                Studio2InviteCoverPicture(url: invitation.coverURL)
                LinearGradient(stops: [
                    .init(color: palette.ground.opacity(0.45), location: 0),
                    .init(color: palette.ground.opacity(0), location: 0.22),
                    .init(color: palette.ground.opacity(0.1), location: 0.4),
                    .init(color: palette.ground.opacity(0.92), location: 0.74),
                    .init(color: palette.ground, location: 1),
                ], startPoint: .top, endPoint: .bottom)
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
        }
        .overlay(alignment: .top) {
            if let notice {
                L18Toast(copy: notice).padding(.top, CheinRadius.s).transition(.opacity)
            }
        }
        .cheinHaptic(.success, trigger: model.joinedTick)
        .confirmationDialog(t("退出试玩？", "Leave the test?"), isPresented: $confirmLeave, titleVisibility: .visible) {
            Button(t("退出试玩", "Leave"), role: .destructive) { Task { await model.leave() } }
        }
        .onChange(of: model.joinedTick) { _, _ in
            AccessibilityNotification.Announcement(t("已加入 · 等待开始", "Joined · Waiting to start")).post()
        }
        .onChange(of: model.notice) { _, value in
            guard let value else { return }
            withAnimation { notice = value }
            model.notice = nil
            AccessibilityNotification.Announcement(value.text(lang)).post()
            Task {
                try? await Task.sleep(for: .seconds(4))
                withAnimation { notice = nil }
            }
        }
    }

    private var sheetContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: CheinRadius.xs) {
                Studio2InviteAvatar(person: invitation.author, size: 30)
                    .accessibilityHidden(true)
                Text(t("\(invitation.author.name) 邀请你试玩", "\(invitation.author.name) invites you to test"))
                    .font(.chein(.subhead, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(verbatim: invitation.storyTitle)
                .font(.chein(.largeTitle, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, CheinRadius.s)
                .accessibilityAddTraits(.isHeader)
            Text(facts)
                .font(.chein(.subhead))
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, CheinRadius.xs)
            lower
        }
        .padding(.horizontal, CheinSpace.side + 4)
        .padding(.bottom, CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var lower: some View {
        faces
            .padding(.top, CheinSpace.titleToContent - 2)
            .padding(.bottom, CheinSpace.side + 4)
        action
    }

    private var line: String {
        let count = invitation.people.count
        if invitation.phase == .full { return t("已满", "Full") }
        return t("已加入 \(count) 人", "\(count) joined")
    }

    /// Who is already in: up to three faces and `+N`.
    private var faces: some View {
        let people = invitation.people
        let shown = Studio2InviteRules.faces(people)
        return HStack(spacing: CheinSpace.side - 2) {
            HStack(spacing: -10) {
                ForEach(Array(shown.shown.enumerated()), id: \.offset) { _, face in
                    faceView(face)
                }
                if shown.more > 0 {
                    Text(verbatim: "+\(shown.more)")
                        .font(.chein(.footnote, weight: .semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(palette.textSecondary)
                        .padding(.horizontal, CheinRadius.s - 2)
                        .frame(minWidth: seat, minHeight: seat)
                        .background(palette.raised, in: Capsule())
                        .overlay(Capsule().stroke(palette.ground, lineWidth: 3))
                }
            }
            .accessibilityHidden(true)
            Text(line)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.55, dampingFraction: 0.65), value: invitation.joined)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(facesLabel(people)))
        .accessibilityValue(Text(line))
    }

    private func facesLabel(_ people: [Studio2InviteInvitation.Face]) -> String {
        let names = people.prefix(4).map { face -> String in
            switch face {
            case .person(let person): return person.name
            case .me: return t("我", "Me")
            }
        }
        let more = people.count > 4 ? t(" 等", " and others") : ""
        return t("\(people.count) 人：", "\(people.count) people: ") + names.joined(separator: "，") + more
    }

    @ViewBuilder
    private func faceView(_ face: Studio2InviteInvitation.Face) -> some View {
        switch face {
        case .person(let person):
            Studio2InviteAvatar(person: person, size: seat)
                .overlay(Circle().stroke(palette.ground, lineWidth: 3))
        case .me:
            Studio2InviteAvatar(person: Studio2InviteFriend(id: "me", name: t("我", "Me")), size: seat, me: true)
                .overlay(Circle().stroke(palette.ground, lineWidth: 3))
                .transition(reduceMotion ? .opacity : .scale(scale: 0.2).combined(with: .opacity))
        }
    }

    @ViewBuilder
    private var action: some View {
        switch invitation.phase {
        case .open:
            primary(model.working ? t("正在加入…", "Joining…") : t("加入", "Join"), busy: model.working) {
                Task { await model.join() }
            }
        case .joined:
            Button {
                confirmLeave = true
            } label: {
                Text(t("等待开始", "Waiting to start"))
            }
            .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
            .accessibilityHint(Text(t("轻点可退出", "Tap to leave")))
        case .full:
            Button {} label: {
                Text(t("已满", "Full"))
            }
            .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
            .disabled(true)
        case .signedOut:
            primary(t("登录后加入", "Sign in to join"), action: signIn)
        }
    }

    private func primary(_ title: String, busy: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.xs) {
                if busy { ProgressView() }
                Text(title)
            }
        }
        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
        .disabled(busy)
    }
}

private struct Studio2InviteJoinSkeleton: View {
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        // `.jn .skl i`: #1c1c1e bars at 14 pt corners on the black ground, bottom-anchored like the page.
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            Spacer(minLength: 0)
            CheinRadius.continuous(CheinRadius.s).fill(palette.surface).frame(width: 150, height: 30)
            CheinRadius.continuous(CheinRadius.s).fill(palette.surface).frame(width: 260, height: 50)
            CheinRadius.continuous(CheinRadius.s).fill(palette.surface).frame(height: 84)
            Capsule().fill(palette.surface).frame(height: CheinFormMetrics.buttonHeight)
        }
        .padding(.horizontal, CheinSpace.side + 4)
        .padding(.bottom, CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .background(Studio2InviteJoinGround())
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: "…"))
    }
}

/// The story's cover on the invite card and behind the join page: a web address through `CheinRemotePicture`, a
/// bundled picture by name (samples), as `L18LivePicture` draws them; nothing without a cover.
struct Studio2InviteCoverPicture: View {
    var url: URL?

    var body: some View {
        if let url {
            L18LivePicture(path: url.absoluteString)
        } else {
            Color.clear
        }
    }
}

/// The player ground behind the join page's states, edge to edge.
private struct Studio2InviteJoinGround: View {
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        palette.ground.ignoresSafeArea()
    }
}
