import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

// zz-invite-1219d.js (owner 12-19f): a team invitation that arrives in a chat is a Discord-invite-style card in the
// message flow (cover strip + seal, 组队邀请, team, topic · session, seats, 查看). Tapping it opens the RECEIVED sheet —
// a system sheet at the medium detent, Close in the cancellation position — never a page.

extension L06TeamInvite {
    /// Preview only: 林夏's invitation (`INV` / `TEAM` in zz-invite-1219d.js).
    static let sample = L06TeamInvite(
        id: "inv-xia",
        teamID: 31,
        teamName: "三队 · 苏河",
        inviterName: "林夏",
        inviterPicture: "clubs-b/memoji-1.webp",
        message: "周六晚上一起走外滩，缺一个会拍照的！",
        topicName: "外滩夜行 · 霓虹拾光",
        sessionText: "12月20日 周六 19:30",
        dateBadge: "12·20 19:30",
        chapterText: "第二章 · 苏河夜航",
        joined: 2,
        capacity: 4,
        memberPictures: ["clubs-b/memoji-1.webp", "clubs-b/memoji-3.webp"],
        clubName: "外滩夜行俱乐部",
        clubLogo: "fe-night.jpg",
        cover: "fe-night.jpg",
        seal: "夜",
        expiresText: "23 小时后过期",
        sentText: "10 分钟前"
    )

    /// The same sample in English for `--en` review shots (wave-1224 S1). Live invitations carry the server's text as is;
    /// names stay as written (TRANSLATION.md › Never translate).
    static let sampleEN: L06TeamInvite = {
        let copy = sample
        return L06TeamInvite(
            id: copy.id, teamID: copy.teamID, teamName: "Team 3 · Suhe", inviterName: copy.inviterName,
            inviterPicture: copy.inviterPicture, message: "Walking the Bund Saturday night — we need a photographer!",
            topicName: "Bund Night Walk · Neon", sessionText: "Sat, Dec 20, 7:30 PM", dateBadge: copy.dateBadge,
            chapterText: "Ch. 2 · Suhe by night", joined: copy.joined, capacity: copy.capacity,
            memberPictures: copy.memberPictures, clubName: "Bund Night Walk Club", clubLogo: copy.clubLogo,
            cover: copy.cover, seal: copy.seal, expiresText: "Expires in 23 h", sentText: "10 min ago", status: copy.status)
    }()

    /// 外滩夜行 · 霓虹拾光 · 12月20日 周六 19:30
    var cardLine: String {
        [topicName, sessionText].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// Seat faces, with the player's own face added once they joined (`seats(INV.st === 'joined' ? [ME.av] : [])`).
    /// QA-550: the own seat is the token `mySeat`, drawn by `L06MeFace`, so a live invitation never shows the sample face.
    var seatPictures: [String] {
        status == .joined ? memberPictures + [Self.mySeat] : memberPictures
    }

    /// The player's own seat among `seatPictures`: not a picture path.
    static let mySeat = L06People.me

    var seatCount: Int {
        let base = max(joined ?? memberPictures.count, memberPictures.count)
        return status == .joined ? base + 1 : base
    }
}

/// The invitation card plus its sheet, for any chat that shows a message carrying a team invitation.
/// The host supplies the writes: `onJoin` returns the invitation's status after the join (`.joined`, `.full`, …).
@MainActor
public struct L06TeamInviteMessage: View {
    private let invite: L06TeamInvite
    private let autoOpen: Bool
    private let onJoin: () async -> L06TeamInvite.Status
    private let onDecline: () async -> Void
    private let onOpenTeam: ((L06TeamInvite) -> Void)?
    private let onTicket: (() -> Void)?
    private let onProfile: (() -> Void)?
    private let onMute: (() -> Void)?
    private let onReport: (() -> Void)?

    @State private var status: L06TeamInvite.Status
    @State private var open = false
    @State private var joining = false
    @State private var stamps = 0
    @State private var didAutoOpen = false
    @Environment(\.cheinLang) private var lang

    public init(
        invite: L06TeamInvite,
        autoOpen: Bool = false,
        onJoin: @escaping () async -> L06TeamInvite.Status,
        onDecline: @escaping () async -> Void,
        onOpenTeam: ((L06TeamInvite) -> Void)? = nil,
        onTicket: (() -> Void)? = nil,
        onProfile: (() -> Void)? = nil,
        onMute: (() -> Void)? = nil,
        onReport: (() -> Void)? = nil
    ) {
        self.invite = invite
        self.autoOpen = autoOpen
        self.onJoin = onJoin
        self.onDecline = onDecline
        self.onOpenTeam = onOpenTeam
        self.onTicket = onTicket
        self.onProfile = onProfile
        self.onMute = onMute
        self.onReport = onReport
        _status = State(initialValue: invite.status)
    }

    private var shown: L06TeamInvite {
        var copy = lang == .en && invite.id == L06TeamInvite.sample.id ? L06TeamInvite.sampleEN : invite
        copy.status = status
        return copy
    }

    public var body: some View {
        L06TeamInviteCard(invite: shown) { open = true }
            .sheet(isPresented: $open) {
                L06TeamInviteSheet(
                    invite: shown,
                    joining: joining,
                    onDecline: { decline() },
                    onJoin: { join() },
                    onOpenTeam: openTeamAction,
                    onTicket: deferred(onTicket),
                    onProfile: deferred(onProfile),
                    onMute: onMute,
                    onReport: deferred(onReport)
                )
            }
            // A · team joined: the topic seal stamps the team stamp (heavy haptic, no sound).
            .cheinHaptic(.heavy, trigger: stamps)
            .onAppear {
                guard autoOpen, !didAutoOpen else { return }
                didAutoOpen = true
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(600))
                    open = true
                }
            }
    }

    private var openTeamAction: (() -> Void)? {
        guard let onOpenTeam else { return nil }
        let item = shown
        return { after { onOpenTeam(item) } }
    }

    private func deferred(_ action: (() -> Void)?) -> (() -> Void)? {
        guard let action else { return nil }
        return { after(action) }
    }

    /// Close the sheet first, then act (one sheet at a time; pushes happen under a settled page).
    private func after(_ action: @escaping () -> Void) {
        open = false
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            action()
        }
    }

    private func join() {
        guard !joining else { return }
        joining = true
        Task { @MainActor in
            let next = await onJoin()
            joining = false
            withAnimation(CheinMotion.pop) { status = next }
            if next == .joined { stamps += 1 }
        }
    }

    private func decline() {
        guard !joining else { return }
        Task { @MainActor in
            await onDecline()
            status = .declined
            open = false
        }
    }
}

/// `.ivA-chat`: cover strip with the seal, 组队邀请 / team / topic · session, seats + 查看 (or the status word).
struct L06TeamInviteCard: View {
    let invite: L06TeamInvite
    let open: () -> Void
    @Environment(\.cheinLang) private var lang

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 18, style: .continuous) }

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 0) {
                cover
                VStack(alignment: .leading, spacing: 4) {
                    Text(CheinCopy(zh: "组队邀请", en: "TEAM INVITE").text(lang))
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinPaper.ink)
                    Text(invite.teamName)
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if !invite.cardLine.isEmpty {
                        Text(invite.cardLine)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinPaper.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(spacing: 8) {
                        L06InviteSeats(invite: invite, size: 24)
                        Spacer(minLength: 8)
                        trailing
                    }
                    .padding(.top, 10)
                }
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 14)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinPaper.card, in: shape)
            .clipShape(shape)
            .overlay(shape.strokeBorder(CheinPaper.line, lineWidth: 0.5))
            .contentShape(shape)
        }
        .buttonStyle(L06PressStyle())
        .frame(maxWidth: 250, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "组队邀请：\(invite.teamName)", en: "Team invite: \(invite.teamName)").text(lang)))
        .accessibilityValue(Text(statusWord?.text(lang) ?? ""))
        .accessibilityHint(Text(CheinCopy(zh: "打开组队邀请", en: "Opens the team invite").text(lang)))
        .accessibilityAddTraits(.isButton)
    }

    private var cover: some View {
        ZStack(alignment: .bottomTrailing) {
            if let picture = invite.cover {
                CheinPicture(picture)
            } else {
                CheinPicturePlaceholder(.noAddress, fill: CheinPaper.card, ink: CheinPaper.ink2)
            }
            if let seal = invite.seal {
                CheinSeal(seal, size: 26, rotation: -6)
                    .padding(.trailing, 12)
                    .padding(.bottom, 8)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 92)
        .clipped()
    }

    @ViewBuilder private var trailing: some View {
        if let statusWord, let tone = statusTone {
            CheinSealDot(statusWord.text(lang), tone: tone)
        } else {
            Text(CheinCopy(zh: "查看", en: "View").text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinPaper.onPrimary)
                .padding(.horizontal, 16)
                .frame(minHeight: 32)
                .background(CheinPaper.primary, in: Capsule())
        }
    }

    /// `invStatus()`: nil while pending (the card shows 查看).
    private var statusWord: CheinCopy? {
        switch invite.status {
        case .pending: nil
        case .joined: CheinCopy(zh: "已加入", en: "Joined")
        case .declined: CheinCopy(zh: "已婉拒", en: "Declined")
        case .expired: CheinCopy(zh: "已过期", en: "Expired")
        case .full: CheinCopy(zh: "队伍已满", en: "Full")
        case .ticketRequired: CheinCopy(zh: "需要票", en: "Needs ticket")
        }
    }

    private var statusTone: Color? {
        switch invite.status {
        case .pending: nil
        case .joined: CheinColor.success
        case .ticketRequired: CheinColor.warning
        case .declined, .expired, .full: CheinPaper.ink3
        }
    }
}

/// `.ivA-avs` (bencho Avatar group): member faces overlapping, dashed empty seats, n/m.
struct L06InviteSeats: View {
    let invite: L06TeamInvite
    var size: CGFloat = 24

    var body: some View {
        let faces = Array(invite.seatPictures.prefix(4))
        let capacity = invite.capacity
        let open = max(0, min(capacity ?? 0, 4) - faces.count)
        HStack(spacing: 8) {
            HStack(spacing: -6) {
                ForEach(Array(faces.enumerated()), id: \.offset) { _, face in
                    Group {
                        if face == L06TeamInvite.mySeat {
                            L06MeFace(size: size)
                        } else {
                            CheinPicture(face)
                                .frame(width: size, height: size)
                                .background(CheinPaper.card)
                                .clipShape(Circle())
                        }
                    }
                    .overlay(Circle().strokeBorder(CheinPaper.card, lineWidth: 1.5))
                }
                ForEach(0..<open, id: \.self) { _ in
                    Circle()
                        .strokeBorder(CheinPaper.ink3, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                        .frame(width: size, height: size)
                        .padding(.leading, 8)
                }
            }
            if let capacity {
                Text(verbatim: "\(invite.seatCount)/\(capacity)")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink2)
                    .monospacedDigit()
                    .fixedSize()
                    .layoutPriority(1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(capacity.map { "\(invite.seatCount)/\($0)" } ?? ""))
    }
}

/// RECEIVED sheet (kit D): Close leading, 组队邀请, ⋯ trailing; inviter face with a seal ring, name, 邀请你加入「队名」,
/// the quote, the perforated team stamp, the facts card; 婉拒 / 加入 docked with the expiry caption.
@MainActor
struct L06TeamInviteSheet: View {
    let invite: L06TeamInvite
    let joining: Bool
    let onDecline: () -> Void
    let onJoin: () -> Void
    let onOpenTeam: (() -> Void)?
    let onTicket: (() -> Void)?
    let onProfile: (() -> Void)?
    let onMute: (() -> Void)?
    let onReport: (() -> Void)?

    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The measured opening height: inviter, quote, the top of the stamp and the two answers (`medium: true` in the
    /// prototype draws ~62 % of the screen).
    static let opened = PresentationDetent.fraction(0.62)
    @State private var detent: PresentationDetent = L06TeamInviteSheet.opened
    @State private var shown = false

    private var joined: Bool { invite.status == .joined }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    from
                    if let message = invite.message, !message.isEmpty {
                        Text(message)
                            .font(.chein(.body))
                            .foregroundStyle(CheinPaper.ink)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            // `.ivA-quote` wraps at ~250 pt (two lines for 林夏's note).
                            .frame(maxWidth: 250)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 12)
                            .background(CheinPaper.raised, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
                            .padding(.horizontal, 28)
                            .padding(.top, 14)
                    }
                    stamp
                        .padding(.horizontal, 25)
                        .padding(.top, 16)
                    facts
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, 23)
                }
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(CheinPaper.ground)
            .navigationTitle(CheinCopy(zh: "组队邀请", en: "Team invite").text(lang))
            .l06TitleMode(large: false)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if #available(iOS 26.0, macOS 26.0, *) {
                        Button(role: .close) { dismiss() }
                    } else {
                        Button(CheinCopy(zh: "关闭", en: "Close").text(lang)) { dismiss() }
                    }
                }
                if onProfile != nil || onMute != nil || onReport != nil {
                    ToolbarItem(placement: .primaryAction) { moreMenu }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { dock }
        }
        // Close / ⋯ in ink, not the app accent.
        .tint(CheinPaper.ink)
        .cheinOwnsNavigation()
        .presentationDetents([Self.opened, .large], selection: $detent)
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinPaper.ground)
        .onAppear {
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : CheinMotion.pop) { shown = true }
        }
        .onChange(of: joining) { _, now in
            // The seal moment needs the stamp on screen: the sheet goes to the large detent first.
            if now { withAnimation(CheinMotion.sheet) { detent = .large } }
        }
    }

    private var moreMenu: some View {
        Menu {
            if let onProfile, let name = invite.inviterName {
                Button { onProfile() } label: {
                    Label(CheinCopy(zh: "查看\(name)的主页", en: "View \(name)’s profile").text(lang), systemImage: "person.crop.circle")
                }
            }
            if let onMute {
                Button { onMute() } label: {
                    Label(CheinCopy(zh: "不再接收邀请", en: "Mute invites").text(lang), systemImage: "bell.slash")
                }
            }
            if let onReport {
                Button(role: .destructive) { onReport() } label: {
                    Label(CheinCopy(zh: "举报", en: "Report").text(lang), systemImage: "exclamationmark.bubble")
                }
            }
        } label: {
            Image(systemName: "ellipsis")
        }
        .accessibilityLabel(Text(CheinCopy(zh: "更多", en: "More").text(lang)))
    }

    private var from: some View {
        VStack(spacing: 0) {
            face
                .padding(3)
                .overlay(Circle().strokeBorder(CheinPaper.ink, lineWidth: 2))
                .scaleEffect(shown ? 1 : 0.86)
                .opacity(shown ? 1 : 0)
            if let name = invite.inviterName {
                Text(name)
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                    .padding(.top, 10)
            }
            Text(CheinCopy(zh: "邀请你加入「\(invite.teamName)」", en: "invited you to join \(invite.teamName)").text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
                .multilineTextAlignment(.center)
                .padding(.top, invite.inviterName == nil ? 12 : 4)
        }
        .padding(.top, 4)
        .padding(.horizontal, 20)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var face: some View {
        if let picture = invite.inviterPicture {
            CheinPicture(picture)
                .frame(width: 76, height: 76)
                .background(CheinPaper.card)
                .clipShape(Circle())
                .accessibilityHidden(true)
        } else {
            Text(String((invite.inviterName ?? invite.teamName).prefix(1)))
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .frame(minWidth: 76, minHeight: 76)
                .background(CheinPaper.raised, in: Circle())
                .accessibilityHidden(true)
        }
    }

    /// `.ivA-stamp`: the team as a perforated stamp — cover, date line, team and topic; joining stamps the seal on it.
    private var stamp: some View {
        CheinPaperStamp(border: 8, hole: 3.2, pitch: 10) {
            ZStack(alignment: .bottomLeading) {
                if let cover = invite.cover {
                    CheinPicture(cover)
                } else {
                    CheinPicturePlaceholder(.noAddress, fill: CheinPaper.card, ink: CheinPaper.ink2)
                }
                LinearGradient(colors: [CheinPaper.ground.opacity(0.1), CheinPaper.ground.opacity(0.72)], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 0) {
                    if let badge = invite.dateBadge {
                        Text(badge)
                            .font(.cheinSerif(17, relativeTo: .headline))
                            .foregroundStyle(CheinPaper.onSeal)
                            .monospacedDigit()
                    }
                    Spacer(minLength: 12)
                    Text(invite.teamName)
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinPaper.onSeal)
                    if let topic = invite.topicName {
                        Text(topic)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinPaper.onSeal.opacity(0.9))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            // Grows with Dynamic Type instead of clipping the team name.
            .frame(maxWidth: .infinity, minHeight: 125)
        }
        .overlay(alignment: .bottomTrailing) {
            if joined, let seal = invite.seal {
                CheinSeal(seal, size: 46, rotation: -8)
                    .padding(.trailing, 18)
                    .padding(.bottom, 14)
                    .transition(.scale(scale: reduceMotion ? 1 : 1.8).combined(with: .opacity))
            }
        }
        .animation(CheinMotion.pop, value: joined)
    }

    /// `.ivA-facts`: 场次 · 章节 · 队员 n/m · club row.
    private var facts: some View {
        CheinPaperGroup {
            if let session = invite.sessionText {
                fact(CheinCopy(zh: "场次", en: "Session"), value: session)
                divider
            }
            if let chapter = invite.chapterText {
                fact(CheinCopy(zh: "章节", en: "Chapter"), value: chapter)
                divider
            }
            HStack(spacing: 10) {
                Text(CheinCopy(zh: "队员", en: "Team").text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinPaper.ink2)
                Spacer(minLength: 8)
                L06InviteSeats(invite: invite, size: 28)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 50)
            .accessibilityElement(children: .combine)
            if let club = invite.clubName {
                divider
                HStack(spacing: 12) {
                    if let logo = invite.clubLogo {
                        CheinPicture(logo)
                            .frame(width: 30, height: 30)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .accessibilityHidden(true)
                    }
                    Text(club)
                        .font(.chein(.body, weight: .medium))
                        .foregroundStyle(CheinPaper.ink)
                    Spacer(minLength: 8)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 56)
            }
        }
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
        .frame(minHeight: 50)
        .accessibilityElement(children: .combine)
    }

    /// `.ivA-acts`: 婉拒 + 加入 equal widths; 查看队伍 once joined; one disabled pill when it cannot be accepted.
    private var dock: some View {
        VStack(spacing: 12) {
            actions
            if let caption {
                Text(caption)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink3)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .cheinBottomFade(overlapping: 8)
    }

    /// Accessibility sizes: two answers stack, each at full width, instead of wrapping in half a row.
    private var answerRow: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
    }

    @ViewBuilder private var actions: some View {
        switch invite.status {
        case .pending, .declined:
            answerRow {
                CheinCapsuleButton(CheinCopy(zh: "婉拒", en: "Decline").text(lang), kind: .secondary, haptic: .light) { onDecline() }
                    .disabled(joining)
                CheinCapsuleButton(CheinCopy(zh: "加入", en: "Join").text(lang), isLoading: joining, haptic: .medium) { onJoin() }
                    .accessibilityIdentifier("im-chat.invite.join")
            }
        case .ticketRequired:
            answerRow {
                CheinCapsuleButton(CheinCopy(zh: "婉拒", en: "Decline").text(lang), kind: .secondary, haptic: .light) { onDecline() }
                if let onTicket {
                    CheinCapsuleButton(CheinCopy(zh: "去买这一场的票", en: "Get a ticket").text(lang)) { onTicket() }
                }
            }
        case .joined:
            if let onOpenTeam {
                CheinCapsuleButton(CheinCopy(zh: "查看队伍", en: "View team").text(lang), haptic: .success) { onOpenTeam() }
            }
        case .expired, .full:
            CheinCapsuleButton((invite.status == .full ? CheinCopy(zh: "队伍已满", en: "Team is full") : CheinCopy(zh: "邀请已失效", en: "Invitation expired")).text(lang), kind: .secondary) {}
                .disabled(true)
        }
    }

    private var caption: String? {
        let when = invite.sentText
        let lead: String?
        switch invite.status {
        case .joined: lead = CheinCopy(zh: "已加入 · 开局前可在队伍里退出", en: "You’re in · you can leave before it starts").text(lang)
        case .full: lead = CheinCopy(zh: "你可以在地图上找附近的队伍", en: "Find another team on the map").text(lang)
        case .expired: lead = invite.inviterName.map { CheinCopy(zh: "请让\($0)重新邀请", en: "Ask \($0) to invite you again").text(lang) }
        case .ticketRequired: lead = CheinCopy(zh: "加入前需要这一场的票", en: "You need a ticket for this session").text(lang)
        case .pending, .declined: lead = invite.expiresText
        }
        let parts = [lead, when].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

// MARK: - im-chat row

extension L06ChatView {
    /// A message carrying a team invitation: face + name, then the invitation card (zz-invite-1219d.js `CH.msgHtml`).
    func inviteRow(_ bubble: L06Bubble) -> some View {
        VStack(spacing: CheinRadius.xs) {
            timeStamp(bubble)
            HStack(alignment: .top, spacing: 4) {
                profileFace(bubble, size: 34, label: name(bubble.author))
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    whoLine(bubble)
                    if let invite = bubble.invite {
                        inviteMessage(invite, author: bubble.author)
                    }
                }
                .frame(maxWidth: L06ChatView.columnWidth, alignment: .leading)
                Spacer(minLength: CheinSpace.sectionTop)
            }
            .padding(.leading, -5)
        }
        .padding(.horizontal, 14)
    }

    /// The scripted conversation's invitation (preview presentation only): join answers after a beat.
    private func inviteMessage(_ invite: L06TeamInvite, author: String) -> some View {
        L06TeamInviteMessage(
            invite: invite,
            autoOpen: route.state == "invite-open",
            onJoin: {
                try? await Task.sleep(for: .milliseconds(520))
                return .joined
            },
            onDecline: {
                session.toast("已婉拒", "Declined", haptic: .light)
            },
            onOpenTeam: { item in
                session.go("team-detail", state: "member", context: ["teamId": String(item.teamID ?? 0)])
            },
            onTicket: {
                session.go("activity-detail", context: ["id": "a1"])
            },
            onProfile: {
                openProfile(author)
            },
            onMute: {
                session.toast("已静音", "Muted", haptic: .light)
            },
            onReport: {
                session.report(CheinCopy(zh: "邀请", en: "invitation"))
            }
        )
    }
}
