import SwiftUI
import CheinDesign
import CheinAssets

/// The one team invitation the player received, as the prototype draws it (`proto/pages/clubs-b/zz-invite-1219d.js`
/// RECEIVED, `INV` + `TEAM`). Lane L03 cannot read L10's invite type, so the roam map carries its own copy of the card.
struct L03TeamInvite: Equatable {
    var inviterName: CheinCopy
    var inviterAvatar: String
    var teamTitle: CheinCopy
    var topicTitle: CheinCopy
    var message: CheinCopy?
    /// `.ivA-den` printed on the stamp, e.g. 12·20 19:30.
    var dateBadge: String
    var session: CheinCopy
    var chapter: CheinCopy
    var faces: [String]
    var capacity: Int
    var club: CheinCopy
    var clubLogo: String
    var cover: String
    var seal: String
    var expires: CheinCopy
    var sent: CheinCopy

    /// Fixture only (CheinHost `roam-map?state=team-invite` / `team-invite-open`): 林夏's invitation from the prototype.
    static let sample = L03TeamInvite(
        inviterName: CheinCopy(zh: "林夏", en: "Lin Xia"),
        inviterAvatar: "clubs-b/memoji-1.webp",
        teamTitle: CheinCopy(zh: "三队 · 苏河", en: "Team 3 · Suhe"),
        topicTitle: CheinCopy(zh: "外滩夜行 · 霓虹拾光", en: "Bund Night Walk · Neon"),
        message: CheinCopy(zh: "周六晚上一起走外滩，缺一个会拍照的！", en: "Walking the Bund Saturday night — we need a photographer!"),
        dateBadge: "12·20 19:30",
        session: CheinCopy(zh: "12月20日 周六 19:30", en: "Sat, Dec 20 19:30"),
        chapter: CheinCopy(zh: "第二章 · 苏河夜航", en: "Ch. 2 · Suhe by night"),
        faces: ["clubs-b/memoji-1.webp", "clubs-b/memoji-3.webp"],
        capacity: 4,
        club: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"),
        clubLogo: "fe-night.jpg",
        cover: "fe-night.jpg",
        seal: "夜",
        expires: CheinCopy(zh: "23 小时后过期", en: "Expires in 23 h"),
        sent: CheinCopy(zh: "10 分钟前", en: "10 min ago")
    )

    /// `.ivA-pin .lb small`: where and when the team meets (SESSIONS[0]).
    static let sampleMeet = CheinCopy(zh: "外白渡桥北 · 19:30", en: "Garden Bridge north · 19:30")
}

private enum L03InviteMetric {
    static let avatar: CGFloat = 76
    static let cover: CGFloat = 118
    static let face: CGFloat = 26
    static let openSeat: CGFloat = 22
    static let action: CGFloat = 54
    static let cardWidth: CGFloat = 370
    static let joinBeat: UInt64 = 520_000_000
}

/// The RECEIVED invitation as a centred modal card over the dimmed roam map: tap outside, 稍后 or the VoiceOver escape
/// gesture dismisses it; it springs in (fade + scale), Reduce Motion fades only. Inside, the look of the L10 sheet:
/// 组队邀请 title with ⋯ (system menu), inviter face with the seal ring, name, 邀请你加入「队名」, the quote bubble, the
/// perforated team stamp, the facts card, then 婉拒 / 加入 and the 23 小时后过期 · 10 分钟前 caption.
struct L03InviteCardLayer: View {
    let invite: L03TeamInvite
    @Binding var isPresented: Bool
    let onDecline: () -> Void
    let onViewTeam: () -> Void
    let onProfile: () -> Void
    let onMute: () -> Void
    let onReport: () -> Void
    var onJoined: () -> Void = {}

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Phase { case open, joining, joined }
    @State private var phase: Phase = .open
    @State private var stampTick = 0
    @State private var joinedTick = 0

    var body: some View {
        ZStack {
            if isPresented {
                Button { close() } label: {
                    CheinPaper.ground.opacity(0.62)
                        .ignoresSafeArea()
                }
                .buttonStyle(L03InviteScrimStyle())
                .ignoresSafeArea()
                .accessibilityHidden(true)
                .transition(.opacity)
                card
                    .padding(.horizontal, CheinSpace.side)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.9).combined(with: .opacity))
                    .zIndex(1)
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.15) : CheinMotion.pop, value: isPresented)
        .cheinHaptic(.heavy, trigger: stampTick)
        .cheinHaptic(.success, trigger: joinedTick)
    }

    private func close() {
        isPresented = false
    }

    private var card: some View {
        VStack(spacing: 0) {
            header
            ViewThatFits(in: .vertical) {
                content
                ScrollView { content }
                    .scrollBounceBehavior(.basedOnSize)
            }
            dock
        }
        .frame(maxWidth: L03InviteMetric.cardWidth)
        .background(CheinPaper.ground, in: RoundedRectangle(cornerRadius: CheinRadius.l, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: CheinRadius.l, style: .continuous).strokeBorder(CheinPaper.line, lineWidth: 0.5))
        .shadow(color: .black.opacity(0.45), radius: 28, y: 14)
        .padding(.vertical, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { close() }
    }

    /// `.ivA-hd`: the title centred, ⋯ trailing (查看主页 / 不再接收她的邀请 / 举报).
    private var header: some View {
        HStack(spacing: CheinRadius.xs) {
            Color.clear
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .accessibilityHidden(true)
            Text(CheinCopy(zh: "组队邀请", en: "Team invite").text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            Menu {
                Button { close(); onProfile() } label: {
                    Label(CheinCopy(zh: "查看\(invite.inviterName.zh)的主页", en: "View \(invite.inviterName.en)’s profile").text(lang), systemImage: "person.crop.circle")
                }
                Button { onMute() } label: {
                    Label(CheinCopy(zh: "不再接收她的邀请", en: "Mute invites from her").text(lang), systemImage: "bell.slash")
                }
                Button(role: .destructive) { close(); onReport() } label: {
                    Label(CheinCopy(zh: "举报", en: "Report").text(lang), systemImage: "exclamationmark.bubble")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinPaper.glass, in: Circle())
                    .overlay(Circle().strokeBorder(CheinPaper.line, lineWidth: 0.5))
                    .contentShape(Circle())
            }
            .accessibilityLabel(Text(CheinCopy(zh: "更多", en: "More").text(lang)))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinRadius.xs / 2)
    }

    private var content: some View {
        VStack(spacing: 0) {
            from
            if let message = invite.message {
                Text(message.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinPaper.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, 11)
                    .background(CheinPaper.raised, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
                    .padding(.horizontal, 28)
                    .padding(.top, 14)
            }
            stamp
                .padding(.horizontal, 26)
                .padding(.top, CheinRadius.card)
            facts
                .padding(.horizontal, CheinRadius.card)
                .padding(.top, 26)
        }
        .padding(.bottom, CheinSpace.side)
    }

    private var from: some View {
        VStack(spacing: 0) {
            CheinPicture(invite.inviterAvatar)
                .frame(width: L03InviteMetric.avatar, height: L03InviteMetric.avatar)
                .background(CheinPaper.raised)
                .clipShape(Circle())
                .padding(3)
                .overlay(Circle().strokeBorder(CheinPaper.seal, lineWidth: 1.5))
                .accessibilityHidden(true)
            Text(invite.inviterName.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .padding(.top, 10)
            Text(CheinCopy(zh: "邀请你加入「\(invite.teamTitle.zh)」", en: "invited you to join \(invite.teamTitle.en)").text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
                .multilineTextAlignment(.center)
                .padding(.top, 4)
        }
        .padding(.horizontal, CheinRadius.card)
        .accessibilityElement(children: .combine)
    }

    /// `.ivA-stamp`: the team as a perforated postage stamp tilted −1.2°; joining stamps the topic seal on it.
    private var stamp: some View {
        CheinPaperStamp(border: 8, hole: 3.6, pitch: 10) {
            ZStack(alignment: .bottomLeading) {
                CheinPicture(invite.cover)
                LinearGradient(colors: [.black.opacity(0), .black.opacity(0.72)], startPoint: UnitPoint(x: 0.5, y: 0.35), endPoint: .bottom)
                VStack(alignment: .leading, spacing: 0) {
                    Text(invite.dateBadge)
                        .font(.cheinSerif(17, relativeTo: .headline))
                        .foregroundStyle(CheinPaper.onSeal)
                        .monospacedDigit()
                        .shadow(color: .black.opacity(0.5), radius: 3, y: 1)
                    Spacer(minLength: CheinRadius.s)
                    Text(invite.teamTitle.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinPaper.onSeal)
                        .lineLimit(1)
                    Text(invite.topicTitle.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.onSeal.opacity(0.82))
                        .lineLimit(1)
                }
                .padding(.leading, 14)
                .padding(.trailing, 60)
                .padding(.top, 10)
                .padding(.bottom, 11)
            }
            .frame(maxWidth: .infinity)
            .frame(height: L03InviteMetric.cover)
        }
        .overlay(alignment: .bottomTrailing) {
            if phase == .joined {
                CheinPaperSeal(invite.seal, size: 46, angle: -8)
                    .shadow(color: .black.opacity(0.4), radius: 7, y: 6)
                    .offset(x: -10, y: 14)
                    .transition(reduceMotion ? .opacity : .scale(scale: 1.7).combined(with: .opacity))
            }
        }
        .rotationEffect(.degrees(-1.2))
        .animation(reduceMotion ? .easeOut(duration: 0.15) : CheinMotion.pop, value: phase == .joined)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: invite.teamTitle.text(lang) + (lang == .en ? ", " : "，") + invite.topicTitle.text(lang)))
    }

    /// `.ivA-facts`: 场次 · 章节 · 队员 n/4 · the club.
    private var facts: some View {
        CheinPaperGroup {
            fact(CheinCopy(zh: "场次", en: "Session"), value: invite.session.text(lang))
            divider
            fact(CheinCopy(zh: "章节", en: "Chapter"), value: invite.chapter.text(lang))
            divider
            HStack(spacing: 10) {
                Text(CheinCopy(zh: "队员", en: "Team").text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinPaper.ink2)
                Spacer(minLength: CheinRadius.xs)
                seats
                Text("\(seatCount)/\(invite.capacity)")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: 50)
            .accessibilityElement(children: .combine)
            divider
            HStack(spacing: CheinRadius.s) {
                CheinPicture(invite.clubLogo)
                    .frame(width: 30, height: 30)
                    .clipShape(RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous))
                    .accessibilityHidden(true)
                Text(invite.club.text(lang))
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinPaper.ink)
                Spacer(minLength: CheinRadius.xs)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: 56)
            .accessibilityElement(children: .combine)
        }
    }

    private var seatCount: Int { invite.faces.count + (phase == .joined ? 1 : 0) }

    private var seats: some View {
        let open = max(0, invite.capacity - seatCount)
        return HStack(spacing: -7) {
            ForEach(Array(invite.faces.enumerated()), id: \.offset) { _, face in
                CheinPicture(face)
                    .frame(width: L03InviteMetric.face, height: L03InviteMetric.face)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(CheinPaper.card, lineWidth: 2))
            }
            if phase == .joined {
                Image(systemName: "person.fill")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinPaper.onSeal)
                    .frame(width: L03InviteMetric.face, height: L03InviteMetric.face)
                    .background(CheinPaper.seal, in: Circle())
                    .overlay(Circle().strokeBorder(CheinPaper.card, lineWidth: 2))
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            }
            ForEach(0..<open, id: \.self) { _ in
                Circle()
                    .strokeBorder(CheinPaper.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                    .frame(width: L03InviteMetric.openSeat, height: L03InviteMetric.openSeat)
                    .padding(.leading, 10)
            }
        }
        .animation(CheinMotion.pop, value: phase == .joined)
        .accessibilityHidden(true)
    }

    private var divider: some View {
        Rectangle().fill(CheinPaper.line).frame(height: 0.5).padding(.leading, CheinSpace.side)
    }

    private func fact(_ label: CheinCopy, value: String) -> some View {
        HStack(spacing: 10) {
            Text(label.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinPaper.ink2)
            Spacer(minLength: CheinRadius.xs)
            Text(value)
                .font(.chein(.body, weight: .medium))
                .foregroundStyle(CheinPaper.ink)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: 50)
        .accessibilityElement(children: .combine)
    }

    /// `.ivA-acts`: 婉拒 (ink 12 %) + 加入 (cream), equal widths; once joined one 查看队伍 pill. 稍后 closes the card.
    private var dock: some View {
        VStack(spacing: 0) {
            if phase == .joined {
                Button { close(); onViewTeam() } label: {
                    Text(CheinCopy(zh: "查看队伍", en: "View team").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.onPrimary)
                        .frame(maxWidth: .infinity, minHeight: L03InviteMetric.action)
                        .background(CheinPaper.primary, in: Capsule())
                }
                .buttonStyle(CheinPressStyle(.pill))
            } else {
                HStack(spacing: CheinRadius.s) {
                    Button { close(); onDecline() } label: {
                        Text(CheinCopy(zh: "婉拒", en: "Decline").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                            .frame(maxWidth: .infinity, minHeight: L03InviteMetric.action)
                            .background(CheinPaper.ink.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(CheinPressStyle(.pill))
                    .disabled(phase == .joining)
                    Button { join() } label: {
                        ZStack {
                            if phase == .joining {
                                ProgressView().tint(CheinPaper.onPrimary)
                            } else {
                                Text(CheinCopy(zh: "加入", en: "Join").text(lang))
                            }
                        }
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.onPrimary)
                        .frame(maxWidth: .infinity, minHeight: L03InviteMetric.action)
                        .background(CheinPaper.primary, in: Capsule())
                    }
                    .buttonStyle(CheinPressStyle(.pill))
                    .disabled(phase == .joining)
                    .accessibilityLabel(Text(CheinCopy(zh: "加入\(invite.teamTitle.zh)", en: "Join \(invite.teamTitle.en)").text(lang)))
                }
            }
            Text(caption)
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink3)
                .multilineTextAlignment(.center)
                .padding(.top, CheinRadius.s)
            Button { close() } label: {
                Text(CheinCopy(zh: "稍后", en: "Later").text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink2)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(CheinPressStyle(.row))
            .padding(.top, CheinRadius.xs / 2)
        }
        .padding(.horizontal, CheinRadius.card)
        .padding(.top, CheinRadius.xs)
        .padding(.bottom, CheinRadius.xs)
    }

    private var caption: String {
        if phase == .joined {
            return CheinCopy(zh: "已加入 · 开局前可在队伍里退出", en: "You’re in · you can leave before it starts").text(lang)
                + " · " + invite.sent.text(lang)
        }
        return invite.expires.text(lang) + " · " + invite.sent.text(lang)
    }

    private func join() {
        guard phase == .open else { return }
        phase = .joining
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: L03InviteMetric.joinBeat)
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : CheinMotion.pop) { phase = .joined }
            // A · team joined: the seal lands on the stamp (heavy), then the success tap.
            stampTick += 1
            try? await Task.sleep(nanoseconds: 260_000_000)
            joinedTick += 1
            onJoined()
        }
    }
}

/// The dimmed page behind the card: a plain hit area, no press highlight.
private struct L03InviteScrimStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
    }
}

/// `.ivA-pin`: the inviter's face in a coral teardrop where the team meets, the mini 夜 seal on its shoulder and the
/// glass label above (林夏 · 组队邀请 / 外白渡桥北 · 19:30). It drops in with a spring; a tap opens the card.
struct L03TeamInvitePin: View {
    let invite: L03TeamInvite
    let meet: CheinCopy
    let open: () -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false

    private static let drop: CGFloat = 54
    private static let face: CGFloat = 46

    var body: some View {
        Button(action: open) {
            VStack(spacing: 6) {
                VStack(spacing: 1) {
                    Text(CheinCopy(zh: "\(invite.inviterName.zh) · 组队邀请", en: "\(invite.inviterName.en) · team invite").text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                    Text(meet.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinPaper.ink2)
                }
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, CheinRadius.s)
                .padding(.vertical, 7)
                .background {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(CheinPaper.ground.opacity(0.82)))
                }
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(CheinPaper.line, lineWidth: 0.5))
                ZStack {
                    UnevenRoundedRectangle(
                        topLeadingRadius: Self.drop / 2,
                        bottomLeadingRadius: 4,
                        bottomTrailingRadius: Self.drop / 2,
                        topTrailingRadius: Self.drop / 2,
                        style: .continuous
                    )
                    .fill(CheinPaper.accent)
                    .frame(width: Self.drop, height: Self.drop)
                    .rotationEffect(.degrees(-45))
                    .shadow(color: .black.opacity(0.45), radius: 9, y: 8)
                    CheinPicture(invite.inviterAvatar)
                        .frame(width: Self.face, height: Self.face)
                        .background(CheinPaper.raised)
                        .clipShape(Circle())
                }
                .overlay(alignment: .topTrailing) {
                    CheinPaperSeal(invite.seal, size: 20, angle: -8)
                        .offset(x: 8, y: -8)
                }
                .background(alignment: .bottom) {
                    Ellipse()
                        .fill(Color.black.opacity(0.35))
                        .frame(width: 18, height: 6)
                        .blur(radius: 2)
                        .offset(y: 14)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinPressStyle(.card))
        .scaleEffect(landed || reduceMotion ? 1 : 0.6, anchor: .bottom)
        .offset(y: landed || reduceMotion ? 0 : -24)
        .opacity(landed ? 1 : 0)
        .onAppear {
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : CheinMotion.pop.delay(0.3)) { landed = true }
        }
        .accessibilityLabel(Text(CheinCopy(
            zh: "\(invite.inviterName.zh)邀请你组队 · \(meet.zh)",
            en: "\(invite.inviterName.en) invited you · \(meet.en)"
        ).text(lang)))
        .accessibilityHint(Text(CheinCopy(zh: "打开组队邀请", en: "Opens the team invite").text(lang)))
    }
}

#Preview("地图 · 组队邀请") {
    L03InviteCardLayer(
        invite: .sample,
        isPresented: .constant(true),
        onDecline: {},
        onViewTeam: {},
        onProfile: {},
        onMute: {},
        onReport: {}
    )
    .background(CheinPaper.card)
}
