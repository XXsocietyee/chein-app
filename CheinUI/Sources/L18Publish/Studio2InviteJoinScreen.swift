import CheinDesign
import CheinRoute
import SwiftUI

/// studio2-invite-join · 试玩邀请, what the invited friend sees (ui2-1222 spec `#iv` phone 2).
///
/// A full-screen cover: who invites, the story, that it is not published yet, and who is already in (three faces and
/// `+N`). 加入 puts this person in; the button then waits for the author (the start signal is not in the contract yet).
/// A wrong, expired or withdrawn code is one answer: 这个码不能用了. After 5 wrong tries: 试得太多了, 15 minutes.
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
                .background(Color.black)
        case .unusable:
            stop(t("这个码不能用了", "This code no longer works"), symbol: "xmark.circle", detail: nil)
        case .blocked:
            stop(t("试得太多了", "Too many tries"), symbol: "hourglass",
                 detail: t("\(Studio2InviteRules.blockMinutes) 分钟后再来", "Try again in \(Studio2InviteRules.blockMinutes) minutes"))
        case .failed:
            ContentUnavailableView {
                Label(t("无法载入邀请", "Unable to load invitation"), systemImage: "exclamationmark.triangle")
            } actions: {
                Button(t("重试", "Try again")) { Task { await model.load() } }
                    .buttonStyle(.borderedProminent) // default-ok: black/white/grey only (AGENT-RULES Look); the kit palette is warm-tinted
                    .tint(Color.primary)
            }
            .background(Color.black)
        }
    }

    private func stop(_ title: String, symbol: String, detail: String?) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: symbol)
        } description: {
            if let detail { Text(detail) }
        } actions: {
            Button(t("好", "OK")) { leave() }
                .buttonStyle(.borderedProminent) // default-ok: black/white/grey only (AGENT-RULES Look); the kit palette is warm-tinted
                .tint(Color.primary)
        }
        .background(Color.black)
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
    @ScaledMetric(relativeTo: .title3) private var seat: CGFloat = 48
    @State private var confirmLeave = false
    @State private var notice: CheinCopy?

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    private var facts: String {
        var parts = [t("还没上线", "Not published yet"), t("\(invitation.chapters) 章", "\(invitation.chapters) chapters")]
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
        .foregroundStyle(.white)
        .background {
            ZStack {
                Color.black
                AsyncImage(url: invitation.coverURL) { $0.resizable().scaledToFill() } placeholder: { Color.black }
                LinearGradient(stops: [
                    .init(color: .black.opacity(0.45), location: 0),
                    .init(color: .black.opacity(0), location: 0.22),
                    .init(color: .black.opacity(0.1), location: 0.4),
                    .init(color: .black.opacity(0.92), location: 0.74),
                    .init(color: .black, location: 1),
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
            AccessibilityNotification.Announcement(t("你已加入，等\(invitation.author.name)开始", "You joined. Waiting for \(invitation.author.name)")).post()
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
            HStack(spacing: 9) {
                Studio2InviteAvatar(person: invitation.author, size: 30)
                    .accessibilityHidden(true)
                Text(t("\(invitation.author.name)请你试玩", "\(invitation.author.name) invites you"))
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
                .foregroundStyle(.secondary)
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
        if invitation.phase == .full { return t("人满了", "Full") }
        return t("\(count) 个人到了", "\(count) people are here")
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
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, CheinRadius.s - 2)
                        .frame(minWidth: seat, minHeight: seat)
                        .background(Color.gray.opacity(0.3), in: Capsule())
                        .overlay(Capsule().stroke(Color.black, lineWidth: 3))
                }
            }
            .accessibilityHidden(true)
            Text(line)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(.secondary)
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
                .overlay(Circle().stroke(Color.black, lineWidth: 3))
        case .me:
            Studio2InviteAvatar(person: Studio2InviteFriend(id: "me", name: t("我", "Me")), size: seat, me: true)
                .overlay(Circle().stroke(Color.black, lineWidth: 3))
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
                Text(t("等\(invitation.author.name)开始", "Waiting for \(invitation.author.name)"))
                    .font(.chein(.body, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            }
            .buttonStyle(.bordered) // default-ok: black/white/grey only (AGENT-RULES Look); the kit palette is warm-tinted
            .buttonBorderShape(.capsule)
            .tint(Color.gray)
            .accessibilityHint(Text(t("轻点可退出", "Tap to leave")))
        case .full:
            Button {} label: {
                Text(t("人满了", "Full"))
                    .font(.chein(.body, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            }
            .buttonStyle(.bordered) // default-ok: black/white/grey only (AGENT-RULES Look); the kit palette is warm-tinted
            .buttonBorderShape(.capsule)
            .disabled(true)
        case .signedOut:
            primary(t("登录后加入", "Sign in to join"), action: signIn)
        }
    }

    private func primary(_ title: String, busy: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.xs) {
                if busy { ProgressView().tint(.black) }
                Text(title).font(.chein(.body, weight: .semibold))
            }
            .foregroundStyle(Color.black)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
        }
        .buttonStyle(.borderedProminent) // default-ok: black/white/grey only (AGENT-RULES Look); the kit palette is warm-tinted
        .buttonBorderShape(.capsule)
        .tint(Color.white)
        .disabled(busy)
    }
}

private struct Studio2InviteJoinSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            Spacer(minLength: 0)
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.quaternary).frame(width: 150, height: 30)
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.quaternary).frame(width: 260, height: 50)
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.quaternary).frame(height: 84)
            Capsule().fill(.quaternary).frame(height: CheinSpace.cta)
        }
        .padding(.horizontal, CheinSpace.side + 4)
        .padding(.bottom, CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .background(Color.black)
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: "…"))
    }
}
