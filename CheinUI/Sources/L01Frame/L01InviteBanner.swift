import CheinAssets
import CheinDesign
import SwiftUI

/// `home@invite-banner` (`proto/pages/clubs-b/zz-invite-1219d.js` `showBanner`): a push-style glass banner drops over the
/// screen 700 ms after load; tapping it opens the received invitation as a centred modal card (`openReceived`);
/// swiping up dismisses it. L01 has no live invite source, so only the state path shows it (fixture below).
struct L01InviteFixture {
    let inviterName: String
    let inviterAvatar: String
    let teamTitle: CheinCopy
    let message: CheinCopy
    let dateBadge: String
    let topicTitle: CheinCopy
    let session: CheinCopy
    let chapter: CheinCopy
    let faces: [String]
    let capacity: Int
    let clubName: CheinCopy
    let clubLogo: String
    let cover: String
    let expires: CheinCopy
    let sent: CheinCopy

    /// 林夏's invitation (`INV` in zz-invite-1219d.js) — sample data for the state path only.
    static let sample = L01InviteFixture(
        inviterName: "林夏",
        inviterAvatar: "clubs-b/memoji-1.webp",
        teamTitle: CheinCopy(zh: "三队 · 苏河", en: "Team 3 · Suhe"),
        message: CheinCopy(zh: "周六晚上一起走外滩，缺一个会拍照的！", en: "Walking the Bund Saturday night — we need a photographer!"),
        dateBadge: "12·20 19:30",
        topicTitle: CheinCopy(zh: "外滩夜行 · 霓虹拾光", en: "Bund Night Walk · Neon"),
        session: CheinCopy(zh: "12月20日 周六 19:30", en: "Sat, Dec 20 19:30"),
        chapter: CheinCopy(zh: "第二章 · 苏河夜航", en: "Ch. 2 · Suhe by night"),
        faces: ["clubs-b/memoji-1.webp", "clubs-b/memoji-3.webp"],
        capacity: 4,
        clubName: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"),
        clubLogo: "fe-night.jpg",
        cover: "fe-night.jpg",
        expires: CheinCopy(zh: "23 小时后过期", en: "Expires in 23 h"),
        sent: CheinCopy(zh: "10 分钟前", en: "10 min ago")
    )
}

private enum L01InviteTiming {
    /// `later(root, () => showBanner(true), 700)`.
    static let arrive: UInt64 = 700_000_000
    /// `bannerT = setTimeout(hideBanner, 6000)` for a banner that is not pinned by the review state.
    static let autoHide: UInt64 = 6_000_000_000
    /// Card fade-out before the cover goes away.
    static let close = 0.22
    /// `data-busy` style wait before the join lands.
    static let join: UInt64 = 520_000_000
}

extension View {
    /// Shows the invitation banner over this screen when `isActive` (the `invite-banner` review state).
    /// `autoHide: false` keeps it up like the prototype's `showBanner(true)`.
    func l01InviteBanner(isActive: Bool, autoHide: Bool = false) -> some View {
        modifier(L01InviteBannerModifier(isActive: isActive, autoHide: autoHide))
    }
}

private struct L01InviteBannerModifier: ViewModifier {
    let isActive: Bool
    let autoHide: Bool
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var cardOpen = false
    @State private var lift: CGFloat = 0
    @State private var dragged = false
    @State private var arrivals = 0

    private let invite = L01InviteFixture.sample

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if shown {
                    banner
                        .offset(y: lift)
                        .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? .easeOut(duration: 0.2) : CheinMotion.pop, value: shown)
            .cheinHaptic(.light, trigger: arrivals)
            .task {
                guard isActive else { return }
                try? await Task.sleep(nanoseconds: L01InviteTiming.arrive)
                guard !Task.isCancelled else { return }
                shown = true
                if autoHide {
                    arrivals += 1
                    try? await Task.sleep(nanoseconds: L01InviteTiming.autoHide)
                    if !Task.isCancelled { shown = false }
                }
            }
            .l01InviteCover(isPresented: $cardOpen) {
                L01InviteCard(invite: invite) { outcome in
                    closeCard(then: outcome)
                }
                .environment(\.cheinLang, lang)
            }
    }

    // MARK: banner (`.ivA-ban`)

    private var banner: some View {
        Button {
            guard !dragged else { return }
            shown = false
            var instant = Transaction()
            instant.disablesAnimations = true
            withTransaction(instant) { cardOpen = true }
        } label: {
            HStack(spacing: 12) {
                L01Avatar(path: invite.inviterAvatar, size: 40)
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "person.2.fill")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinPaper.onSeal)
                            .frame(width: 18, height: 18)
                            .background(CheinPaper.seal, in: CheinRadius.continuous(6))
                            .overlay(CheinRadius.continuous(6).strokeBorder(CheinPaper.card, lineWidth: 1.5))
                            .offset(x: 3, y: 3)
                            .accessibilityHidden(true)
                    }
                VStack(alignment: .leading, spacing: 1) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(invite.inviterName)
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                        Spacer(minLength: 8)
                        Text(CheinCopy(zh: "现在", en: "now").text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinPaper.ink2)
                    }
                    Text(CheinCopy(zh: "邀请你加入「\(invite.teamTitle.zh)」", en: "Invited you to \(invite.teamTitle.en)").text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink)
                        .lineLimit(2)
                    Text(invite.message.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background {
                let shape = CheinRadius.continuous(26)
                shape.fill(.ultraThinMaterial)
                    .overlay(shape.fill(CheinPaper.card.opacity(0.72)))
                    .overlay(shape.strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5))
            }
            .shadow(color: .black.opacity(0.45), radius: 20, y: 14)
            .contentShape(CheinRadius.continuous(26))
        }
        .buttonStyle(L01HomeFadeStyle())
        .simultaneousGesture(swipeUp)
        .padding(.horizontal, 10)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(CheinCopy(zh: "通知：\(invite.inviterName)邀请你加入\(invite.teamTitle.zh)", en: "Notification: \(invite.inviterName) invited you to \(invite.teamTitle.en)").text(lang)))
        .accessibilityHint(Text(CheinCopy(zh: "打开组队邀请", en: "Opens the team invite").text(lang)))
        .accessibilityAction(named: Text(CheinCopy(zh: "关闭通知", en: "Dismiss notification").text(lang))) { shown = false }
        .accessibilityIdentifier("home.inviteBanner")
    }

    /// Swipe up (> 24 pt, or a quick flick) dismisses; anything shorter springs back.
    private var swipeUp: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                dragged = true
                lift = min(0, value.translation.height) + max(0, value.translation.height) * 0.15
            }
            .onEnded { value in
                let projected = value.translation.height + value.velocity.height * 0.2
                if value.translation.height < -24 || projected < -80 {
                    withAnimation(CheinMotion.glass) { shown = false }
                    lift = 0
                } else {
                    withAnimation(CheinMotion.pop) { lift = 0 }
                }
                DispatchQueue.main.async { dragged = false }
            }
    }

    private func closeCard(then outcome: L01InviteOutcome) {
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) { cardOpen = false }
        switch outcome {
        case .closed: break
        case .declined: session.toast(CheinCopy(zh: "已婉拒", en: "Declined"))
        case .viewTeam: session.open(CheinLink.to("my-teams"))
        }
    }
}

enum L01InviteOutcome {
    case closed
    case declined
    case viewTeam
}

extension View {
    /// A clear full-screen cover so the card's dim reaches over the tab dock and status bar (same pattern as the feed viewer).
    @ViewBuilder
    fileprivate func l01InviteCover<Cover: View>(isPresented: Binding<Bool>, @ViewBuilder cover: @escaping () -> Cover) -> some View {
        #if os(iOS)
        fullScreenCover(isPresented: isPresented) {
            cover().presentationBackground(.clear)
        }
        #else
        sheet(isPresented: isPresented) { cover() }
        #endif
    }
}

// MARK: - Invitation card (L10ReceivedInviteSheet's look as a centred modal card)

/// The received invitation as a centred card over a dim: inviter face with a seal ring, name, 邀请你加入「队名」, the
/// quote, the perforated team stamp, 场次 · 章节 · 队员 · club, then 婉拒 / 加入 and 23 小时后过期 · 10 分钟前.
/// 加入 lands as 已加入 with 查看队伍 (prototype `accept` → st `joined`).
struct L01InviteCard: View {
    let invite: L01InviteFixture
    let finish: (L01InviteOutcome) -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var joining = false
    @State private var joined = false
    @State private var joins = 0

    var body: some View {
        ZStack {
            Button { close(.closed) } label: {
                Color.black.opacity(shown ? 0.46 : 0)
                    .ignoresSafeArea()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
            ViewThatFits(in: .vertical) {
                card
                ScrollView { card }
                    .scrollBounceBehavior(.basedOnSize)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinSpace.side)
            .scaleEffect(shown || reduceMotion ? 1 : 0.92)
            .opacity(shown ? 1 : 0)
        }
        .cheinHaptic(.success, trigger: joins)
        .onAppear {
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : CheinMotion.pop) { shown = true }
        }
    }

    private var card: some View {
        VStack(spacing: 0) {
            from
            Text(invite.message.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinPaper.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(CheinPaper.raised, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, 12)
                .padding(.top, 12)
            stamp
                .padding(.horizontal, 6)
                .padding(.top, 14)
            facts
                .padding(.top, 16)
            actions
                .padding(.top, 18)
        }
        .padding(.horizontal, 18)
        .padding(.top, 22)
        .padding(.bottom, 18)
        .background(CheinPaper.ground, in: CheinRadius.continuous(CheinRadius.confirmCard))
        .overlay(CheinRadius.continuous(CheinRadius.confirmCard).strokeBorder(Color.white.opacity(0.1), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.4), radius: 30, y: 20)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityIdentifier("home.inviteCard")
    }

    private var from: some View {
        VStack(spacing: 0) {
            L01Avatar(path: invite.inviterAvatar, size: 68)
                .padding(3)
                .overlay(Circle().strokeBorder(CheinPaper.seal, lineWidth: 2))
            Text(invite.inviterName)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .padding(.top, 10)
            Text(CheinCopy(zh: "邀请你加入「\(invite.teamTitle.zh)」", en: "invited you to join \(invite.teamTitle.en)").text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
                .multilineTextAlignment(.center)
                .padding(.top, 4)
        }
        .accessibilityElement(children: .combine)
    }

    /// `.ivA-stamp`: the team as a perforated stamp — date top-left, team and topic bottom-left.
    private var stamp: some View {
        CheinPaperStamp(border: 8, hole: 3.2, pitch: 10) {
            ZStack(alignment: .bottomLeading) {
                CheinPicture(invite.cover)
                LinearGradient(
                    colors: [CheinPaper.ground.opacity(0.1), CheinPaper.ground.opacity(0.72)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                VStack(alignment: .leading, spacing: 0) {
                    Text(invite.dateBadge)
                        .font(.cheinSerif(17, relativeTo: .headline))
                        .foregroundStyle(CheinPaper.onSeal)
                        .monospacedDigit()
                    Spacer(minLength: 12)
                    Text(invite.teamTitle.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinPaper.onSeal)
                    Text(invite.topicTitle.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.onSeal.opacity(0.9))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 112)
        }
        .accessibilityElement(children: .combine)
    }

    /// `.ivA-facts`: 场次 · 章节 · 队员 n/m · club.
    private var facts: some View {
        CheinPaperGroup(fill: CheinPaper.card) {
            fact(CheinCopy(zh: "场次", en: "Session"), value: invite.session.text(lang))
            divider
            fact(CheinCopy(zh: "章节", en: "Chapter"), value: invite.chapter.text(lang))
            divider
            HStack(spacing: 10) {
                Text(CheinCopy(zh: "队员", en: "Members").text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinPaper.ink2)
                Spacer(minLength: 8)
                seats
                Text("\(seatCount)/\(invite.capacity)")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .monospacedDigit()
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 46)
            .accessibilityElement(children: .combine)
            divider
            HStack(spacing: 12) {
                CheinPicture(invite.clubLogo)
                    .frame(width: 28, height: 28)
                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
                    .accessibilityHidden(true)
                Text(invite.clubName.text(lang))
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinPaper.ink)
                Spacer(minLength: 8)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 50)
        }
    }

    private var faces: [String] { joined ? invite.faces + ["avatar.jpg"] : invite.faces }
    private var seatCount: Int { faces.count }

    private var seats: some View {
        HStack(spacing: -7) {
            ForEach(Array(faces.enumerated()), id: \.offset) { _, face in
                L01Avatar(path: face, size: 28)
                    .overlay(Circle().strokeBorder(CheinPaper.card, lineWidth: 2))
            }
            ForEach(0..<max(0, invite.capacity - faces.count), id: \.self) { _ in
                Circle()
                    .strokeBorder(CheinPaper.ink3, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                    .frame(width: 22, height: 22)
                    .padding(.leading, 10)
            }
        }
        .accessibilityHidden(true)
    }

    private var divider: some View {
        Rectangle().fill(CheinPaper.line).frame(height: 0.5).padding(.leading, 16)
    }

    private func fact(_ label: CheinCopy, value: String) -> some View {
        HStack(spacing: 10) {
            Text(label.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinPaper.ink2)
            Spacer(minLength: 8)
            Text(value)
                .font(.chein(.body, weight: .medium))
                .foregroundStyle(CheinPaper.ink)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 46)
        .accessibilityElement(children: .combine)
    }

    /// `.ivA-acts`: 婉拒 + 加入 side by side; after joining one 查看队伍 capsule; caption under them.
    private var actions: some View {
        VStack(spacing: 10) {
            if joined {
                CheinCapsuleButton(CheinCopy(zh: "查看队伍", en: "View team").text(lang)) { close(.viewTeam) }
                    .accessibilityIdentifier("home.invite.viewTeam")
            } else {
                HStack(spacing: 12) {
                    CheinCapsuleButton(CheinCopy(zh: "婉拒", en: "Decline").text(lang), kind: .secondary, haptic: .light) {
                        close(.declined)
                    }
                    .disabled(joining)
                    .accessibilityIdentifier("home.invite.decline")
                    CheinCapsuleButton(CheinCopy(zh: "加入", en: "Join").text(lang), isLoading: joining, haptic: .medium, action: join)
                        .accessibilityIdentifier("home.invite.join")
                }
            }
            Text(caption)
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink3)
                .multilineTextAlignment(.center)
        }
    }

    private var caption: String {
        let lead = joined
            ? CheinCopy(zh: "已加入 · 开局前可在队伍里退出", en: "You're in · you can leave before it starts").text(lang)
            : invite.expires.text(lang)
        return lead + " · " + invite.sent.text(lang)
    }

    private func join() {
        guard !joining, !joined else { return }
        joining = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: L01InviteTiming.join)
            joining = false
            withAnimation(CheinMotion.pop) { joined = true }
            joins += 1
        }
    }

    private func close(_ outcome: L01InviteOutcome) {
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : CheinMotion.glass) { shown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + L01InviteTiming.close) { finish(outcome) }
    }
}

#Preview("invite card") {
    L01InviteCard(invite: .sample) { _ in }
        .background(CheinPaper.ground)
        .preferredColorScheme(.dark)
}
