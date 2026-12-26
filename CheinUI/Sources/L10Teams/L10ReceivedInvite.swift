import CheinRoute
import CheinAssets
import CheinDesign
import SwiftUI

/// One team invitation the player received (`proto/pages/clubs-b/zz-invite-1219d.js` RECEIVED — never a page).
/// Live rows come from `L10TeamsData.lookUpInvite(code:)` for the code in the link the player opened; that read has no
/// inviter, session or chapter, so those lines stay hidden instead of showing sample words.
struct L10ReceivedInvite: Identifiable, Equatable {
    enum Status: Equatable { case open, expired, full, ticket, member }

    let id: String
    let teamID: Int
    let code: String
    let teamTitle: String
    var inviterName: String?
    var inviterAvatar: String?
    var message: String?
    /// `.ivA-den` on the stamp, e.g. 12·20 19:30.
    var dateBadge: String?
    var topicTitle: String?
    var sessionText: String?
    var chapterText: String?
    var joined: Int?
    var capacity: Int?
    var memberFaces: [String] = []
    var clubName: String?
    var clubLogo: String?
    var expiresText: String?
    /// Live: when the invitation runs out; the sheet counts down to it (`23 小时后过期` / `Expires in 23 h`).
    var expiresAt: Date?
    /// Live: the preview's members as faces (their pictures, else letters, else a neutral person).
    var memberMarks: [L10FaceMark] = []
    var sentText: String?
    var cover: String = "fe-night.jpg"
    var status: Status = .open
    /// The session the invitation is for, so 去买这一场的票 can open activity-detail. Live: `team.activityId` of the
    /// preview; an older server sends none: nil, no such button.
    var activityID: Int?

    /// 林夏邀请你加入 (fixture) / 邀请你加入 (live, inviter unknown): the row's second line names the team.
    var headline: CheinCopy {
        if let inviterName {
            return CheinCopy(zh: "\(inviterName)邀请你加入", en: "\(inviterName) invited you")
        }
        return CheinCopy(zh: "邀请你加入", en: "You’re invited")
    }

    /// The received sheet's opening height, without the bottom safe area (`zz-invite-1219d.js`: "inviter, team stamp and
    /// the two answers visible"): bar, face, stamp and buttons keep their size, each text line takes `line`.
    func openingHeight(line: CGFloat, hasCaption: Bool) -> CGFloat {
        var height: CGFloat = 383 + line
        if inviterName != nil { height += line + 8 }
        if message != nil { height += line + 38 }
        if hasCaption { height += line + 12 }
        return height
    }

    /// The expiry line: the sample's text, else the live countdown; nil without either or once it has passed.
    func expiry(_ lang: CheinLang, now: Date = Date()) -> String? {
        if let expiresText { return expiresText }
        guard let expiresAt else { return nil }
        let left: TimeInterval = expiresAt.timeIntervalSince(now)
        guard left > 0 else { return nil }
        let minutes: Int = max(1, Int(left / 60))
        let copy: CheinCopy
        if minutes < 60 {
            copy = CheinCopy(zh: "\(minutes) 分钟后过期", en: "Expires in \(minutes) min")
        } else if minutes < 24 * 60 {
            copy = CheinCopy(zh: "\(minutes / 60) 小时后过期", en: "Expires in \(minutes / 60) h")
        } else {
            let days: Int = minutes / (24 * 60)
            copy = CheinCopy(zh: "\(days) 天后过期", en: days == 1 ? "Expires in 1 day" : "Expires in \(days) days")
        }
        return copy.text(lang)
    }

    /// The invitation's status after the server refused the join: full, ended and ticket answers stop offering 加入.
    static func status(after result: L10TeamJoinResult) -> Status? {
        switch result {
        case .full: return .full
        case .ended: return .expired
        case .ticketRequired: return .ticket
        default: return nil
        }
    }

    var rowSubtitle: String {
        [teamTitle, sessionText].compactMap { $0 }.joined(separator: " · ")
    }

    static func live(_ found: L10InvitePreviewData) -> L10ReceivedInvite {
        let status: Status
        if found.status == .member {
            status = .member
        } else if found.expired || found.status == .ended {
            status = .expired
        } else if found.status == .full {
            status = .full
        } else {
            status = found.ticketRequired ? .ticket : .open
        }
        return L10ReceivedInvite(
            id: "live-\(found.teamID)-\(found.code)",
            teamID: found.teamID,
            code: found.code,
            teamTitle: found.title,
            joined: found.joinedCount,
            capacity: found.maxMembers,
            // A countdown from the read time, never the server's text as sent.
            expiresAt: found.inviteExpires,
            memberMarks: marks(found),
            cover: "clubs-a/club_cover_default.jpg",
            status: status,
            activityID: found.activityID
        )
    }

    /// The preview's members as seats, up to the joined count and four: picture, else letter, else a neutral person.
    static func marks(_ found: L10InvitePreviewData) -> [L10FaceMark] {
        let count: Int = min(L10TeamLimits.maxMembers, max(found.joinedCount ?? 0, found.members.count))
        return (0..<count).map { (index: Int) -> L10FaceMark in
            guard index < found.members.count else { return .person }
            let member: L10InviteMemberData = found.members[index]
            if let avatar = member.avatar { return .picture(avatar.absoluteString, name: member.name) }
            let name: String = member.name.trimmingCharacters(in: .whitespacesAndNewlines)
            return name.isEmpty ? .person : .letter(name)
        }
    }

    /// Preview only: 林夏's invitation from the prototype (`INV` in zz-invite-1219d.js).
    static let sample = L10ReceivedInvite(
        id: "inv-xia",
        teamID: 3,
        code: "SUHE-7Q",
        teamTitle: "三队 · 苏河",
        inviterName: "林夏",
        inviterAvatar: "clubs-b/memoji-3.webp",
        message: "周六晚上一起走外滩，缺一个会拍照的！",
        dateBadge: "12·20 19:30",
        topicTitle: "外滩夜行 · 霓虹拾光",
        sessionText: "12月20日 周六 19:30",
        chapterText: "第二章 · 苏河夜航",
        joined: 2,
        capacity: 4,
        memberFaces: ["clubs-b/memoji-3.webp", "clubs-b/memoji-1.webp"],
        clubName: "外滩夜行俱乐部",
        clubLogo: "fe-night.jpg",
        expiresText: "23 小时后过期",
        sentText: "10 分钟前"
    )
}

/// `.ivA-g` row on 我的队伍 › 收到的邀请: 46 pt face, headline, team · session, trailing ● 新邀请 and the time.
struct L10ReceivedInviteRow: View {
    let invite: L10ReceivedInvite
    let open: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: open) {
            HStack(alignment: .center, spacing: 14) {
                face
                VStack(alignment: .leading, spacing: 4) {
                    Text(invite.headline.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if !invite.rowSubtitle.isEmpty {
                        Text(invite.rowSubtitle)
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinPaper.ink3)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 4) {
                    HStack(spacing: 5) {
                        Circle().fill(CheinPaper.alert).frame(width: 7, height: 7)
                        Text(CheinCopy(zh: "新邀请", en: "New").text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinPaper.ink2)
                    }
                    if let sent = invite.sentText ?? invite.expiry(lang) {
                        Text(sent)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinPaper.ink3)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(L10Press())
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text(CheinCopy(zh: "打开组队邀请", en: "Opens the team invite").text(lang)))
    }

    @ViewBuilder private var face: some View {
        if let avatar = invite.inviterAvatar {
            L10Avatar(name: invite.inviterName ?? invite.teamTitle, diameter: 46, picture: avatar)
        } else {
            Image(systemName: "person.2.fill")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .frame(width: 46, height: 46)
                .background(CheinPaper.raised, in: Circle())
                .accessibilityHidden(true)
        }
    }
}

/// RECEIVED sheet (kit D): Close in the cancellation position, 组队邀请 title, ⋯ menu trailing; inviter face with a seal
/// ring, name, 邀请你加入「队名」, the quote bubble, the perforated team stamp, the facts card, then 婉拒 / 加入 docked.
struct L10ReceivedInviteSheet: View {
    let invite: L10ReceivedInvite
    var joining: Bool = false
    let onDecline: () -> Void
    let onJoin: () -> Void
    var onProfile: (() -> Void)?
    var onReport: (() -> Void)?
    /// 查看队伍 for a player already on the team.
    var onTeam: (() -> Void)?
    /// 去买这一场的票: opens the invitation's session; nil when the session is not known.
    var onTicket: (() -> Void)?

    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var line: CGFloat = 22
    @State private var shown = false

    /// Opens with the whole stamp above the two answers, drags to large; accessibility sizes open large.
    private var detents: Set<PresentationDetent> {
        if typeSize.isAccessibilitySize { return [.large] }
        return [.height(invite.openingHeight(line: line, hasCaption: caption != nil)), .large]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    from
                    if let message = invite.message {
                        Text(message)
                            .font(.chein(.body))
                            .foregroundStyle(CheinPaper.ink)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 12)
                            .background(CheinPaper.raised, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .padding(.horizontal, 28)
                            .padding(.top, 14)
                    }
                    stamp
                        .padding(.horizontal, 25)
                        .padding(.top, 16)
                    facts
                        .padding(.horizontal, 20)
                        .padding(.top, 23)
                }
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(CheinPaper.ground)
            .navigationTitle(CheinCopy(zh: "组队邀请", en: "Team invite").text(lang))
            .l10InlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if #available(iOS 26.0, macOS 26.0, *) {
                        Button(role: .close) { dismiss() }
                    } else {
                        Button(CheinCopy(zh: "关闭", en: "Close").text(lang)) { dismiss() }
                    }
                }
                if onProfile != nil || onReport != nil {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            if let onProfile, let name = invite.inviterName {
                                Button { onProfile() } label: {
                                    Label(CheinCopy(zh: "查看\(name)的主页", en: "View \(name)’s profile").text(lang), systemImage: "person.crop.circle")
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
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { dock }
        }
        .cheinOwnsNavigation()
        .presentationDetents(detents)
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinPaper.ground)
        .onAppear {
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : CheinMotion.pop) { shown = true }
        }
    }

    private var from: some View {
        VStack(spacing: 0) {
            Group {
                if let avatar = invite.inviterAvatar {
                    L10Avatar(name: invite.inviterName ?? invite.teamTitle, diameter: 76, picture: avatar)
                } else {
                    Image(systemName: "person.2.fill")
                        .font(.chein(.title2, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .frame(width: 76, height: 76)
                        .background(CheinPaper.raised, in: Circle())
                        .accessibilityHidden(true)
                }
            }
            .padding(3)
            .overlay(Circle().strokeBorder(CheinPaper.ink, lineWidth: 2))
            .scaleEffect(shown ? 1 : 0.86)
            .opacity(shown ? 1 : 0)
            if let name = invite.inviterName {
                Text(name)
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                    .padding(.top, 10)
            }
            Text(CheinCopy(zh: "邀请你加入「\(invite.teamTitle)」", en: "invited you to join \(invite.teamTitle)").text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
                .multilineTextAlignment(.center)
                .padding(.top, invite.inviterName == nil ? 12 : 4)
        }
        .padding(.top, 4)
        .padding(.horizontal, 20)
        .accessibilityElement(children: .combine)
    }

    /// `.ivA-stamp`: the team as a perforated stamp — cover with the date seal top-left, team and topic bottom-left.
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
                    if let badge = invite.dateBadge {
                        Text(badge)
                            .font(.cheinSerif(17, relativeTo: .headline))
                            .foregroundStyle(CheinPaper.onSeal)
                            .monospacedDigit()
                    }
                    Spacer(minLength: 12)
                    Text(invite.teamTitle)
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinPaper.onSeal)
                    if let topic = invite.topicTitle {
                        Text(topic)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinPaper.onSeal.opacity(0.9))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .frame(maxWidth: .infinity)
            // Grows with large text instead of clipping the team and topic.
            .frame(minHeight: 125)
        }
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
                Text(CheinCopy(zh: "队员", en: "Members").text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinPaper.ink2)
                Spacer(minLength: 8)
                seats
                if let joined = invite.joined, let capacity = invite.capacity {
                    Text("\(joined)/\(capacity)")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .monospacedDigit()
                }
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

    @ViewBuilder private var seats: some View {
        // The sample's portraits, else the live members (the read's pictures; letters or a person without one).
        let marks: [L10FaceMark] = invite.memberFaces.isEmpty
            ? invite.memberMarks
            : invite.memberFaces.map { (path: String) -> L10FaceMark in .portrait(path) }
        let faces = Array(marks.prefix(4))
        let open = max(0, (invite.capacity ?? 0) - max(invite.joined ?? 0, faces.count))
        HStack(spacing: -7) {
            ForEach(Array(faces.enumerated()), id: \.offset) { (_: Int, face: L10FaceMark) in
                L10InviteFace(mark: face, diameter: 30)
                    .overlay(Circle().strokeBorder(CheinPaper.card, lineWidth: 2))
            }
            ForEach(0..<min(open, 4), id: \.self) { _ in
                Circle()
                    .strokeBorder(CheinPaper.ink3, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                    .frame(width: 24, height: 24)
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
        .frame(minHeight: 50)
        .accessibilityElement(children: .combine)
    }

    /// `.ivA-acts`: 婉拒 (ink 12 % capsule) + 加入 (cream capsule), equal widths; or one disabled pill when it cannot be
    /// accepted; caption 23 小时后过期 · 10 分钟前.
    private var dock: some View {
        VStack(spacing: 12) {
            switch invite.status {
            case .member where onTeam != nil:
                // zz-invite-1219d.js:129 — 查看队伍, caption 已加入 · 开局前可在队伍里退出.
                Button { onTeam?() } label: {
                    Text(CheinCopy(zh: "查看队伍", en: "View team").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.onPrimary)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(CheinPaper.primary, in: Capsule())
                }
                .buttonStyle(L10Press())
            case .ticket:
                // zz-invite-1219d.js:131 — 婉拒 + 去买这一场的票 (only when the session is known), never 加入.
                HStack(spacing: 12) {
                    Button(action: onDecline) {
                        Text(CheinCopy(zh: "婉拒", en: "Decline").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                            .frame(maxWidth: .infinity, minHeight: 54)
                            .background(CheinPaper.ink.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(L10Press())
                    if let onTicket {
                        Button(action: onTicket) {
                            Text(CheinCopy(zh: "去买这一场的票", en: "Get a ticket").text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinPaper.onPrimary)
                                .frame(maxWidth: .infinity, minHeight: 54)
                                .background(CheinPaper.primary, in: Capsule())
                        }
                        .buttonStyle(L10Press())
                    }
                }
            case .open:
                HStack(spacing: 12) {
                    Button(action: onDecline) {
                        Text(CheinCopy(zh: "婉拒", en: "Decline").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                            .frame(maxWidth: .infinity, minHeight: 54)
                            .background(CheinPaper.ink.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(L10Press())
                    .disabled(joining)
                    Button(action: onJoin) {
                        ZStack {
                            if joining {
                                ProgressView().tint(CheinPaper.onPrimary)
                            } else {
                                Text(CheinCopy(zh: "加入", en: "Join").text(lang))
                            }
                        }
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.onPrimary)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(CheinPaper.primary, in: Capsule())
                    }
                    .buttonStyle(L10Press())
                    .disabled(joining)
                    .accessibilityLabel(Text(CheinCopy(zh: "加入\(invite.teamTitle)", en: "Join \(invite.teamTitle)").text(lang)))
                }
            case .expired, .full, .member:
                Text(disabledTitle.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(CheinPaper.ink.opacity(0.08), in: Capsule())
                    .accessibilityAddTraits(.isStaticText)
            }
            if let caption {
                Text(caption)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink3)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .cheinBottomFade(overlapping: 8)
    }

    private var disabledTitle: CheinCopy {
        switch invite.status {
        case .full: CheinCopy(zh: "队伍已满", en: "Team is full")
        case .member: CheinCopy(zh: "你已在队伍中", en: "You're on this team")
        default: CheinCopy(zh: "邀请已失效", en: "Invitation expired")
        }
    }

    private var caption: String? {
        switch invite.status {
        case .full: return CheinCopy(zh: "你可以在地图上找附近的队伍", en: "Find another team on the map").text(lang)
        case .expired:
            return invite.inviterName.map { CheinCopy(zh: "请让\($0)重新邀请", en: "Ask \($0) to invite you again").text(lang) }
        case .ticket: return CheinCopy(zh: "加入前需要这一场的票", en: "You need a ticket for this session").text(lang)
        case .member where onTeam != nil: return CheinCopy(zh: "已加入 · 开局前可在队伍里退出", en: "You’re in · you can leave before it starts").text(lang)
        default:
            let parts = [invite.expiry(lang), invite.sentText].compactMap { $0 }
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        }
    }
}

/// 输入加入码 (zz-invite-1219d.js `teamJoinCode`, was the team-join page): a C sheet with one capsule field, the hint or
/// the error under it, then 粘贴 / 查找队伍. Close sits in the cancellation position; a found team opens the RECEIVED sheet.
struct L10JoinCodeSheet: View {
    @Binding var code: String
    /// The refusal under the field (wrong code, network); nil shows the hint.
    var error: String?
    var busy: Bool = false
    let onPaste: () -> Void
    let onFind: () -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    private var hasCode: Bool { !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                CheinTextField(
                    CheinCopy(zh: "粘贴队长给的加入码", en: "Paste the captain’s code").text(lang),
                    text: $code,
                    helper: error == nil ? CheinCopy(zh: "也可以直接打开队长分享的链接", en: "Or open the link the captain shared").text(lang) : nil,
                    error: error,
                    keyboard: .capitals,
                    submitLabel: .search,
                    focus: $focused,
                    onSubmit: { if hasCode && !busy { onFind() } }
                )
                .onChange(of: code) { _, next in
                    if next.count > 40 { code = String(next.prefix(40)) }
                }
                HStack(spacing: 10) {
                    CheinCapsuleButton(CheinCopy(zh: "粘贴", en: "Paste").text(lang), kind: .secondary, haptic: .selection) {
                        onPaste()
                    }
                    CheinCapsuleButton(CheinCopy(zh: "查找队伍", en: "Find team").text(lang), isLoading: busy) {
                        onFind()
                    }
                    .disabled(!hasCode)
                }
                .padding(.top, 20)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 8)
            .frame(maxWidth: .infinity, alignment: .top)
            }
            // Large type: the field and both buttons scroll instead of being cut by the short detent.
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .background(CheinPaper.ground)
            .navigationTitle(CheinCopy(zh: "输入加入码", en: "Enter join code").text(lang))
            .l10InlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if #available(iOS 26.0, macOS 26.0, *) {
                        Button(role: .close) { dismiss() }
                    } else {
                        Button(CheinCopy(zh: "关闭", en: "Close").text(lang)) { dismiss() }
                    }
                }
            }
        }
        .cheinOwnsNavigation()
        .presentationDetents(typeSize.isAccessibilitySize ? [.medium, .large] : [.height(300), .medium])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinPaper.ground)
    }
}

extension View {
    @ViewBuilder
    fileprivate func l10InlineTitle() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}

#Preview("team invite · received") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            L10ReceivedInviteSheet(invite: .sample, onDecline: {}, onJoin: {}, onProfile: {}, onReport: {})
        }
        .background(CheinPaper.ground)
}

#Preview("team invite · expired") {
    var invite = L10ReceivedInvite.sample
    invite.status = .expired
    return Color.clear
        .sheet(isPresented: .constant(true)) {
            L10ReceivedInviteSheet(invite: invite, onDecline: {}, onJoin: {})
        }
        .background(CheinPaper.ground)
}

/// One face of the invitation's seats.
struct L10InviteFace: View {
    let mark: L10FaceMark
    let diameter: CGFloat

    var body: some View {
        switch mark {
        case .portrait(let path):
            L10Avatar(name: "", diameter: diameter, picture: path)
        case .picture(let address, let name):
            L10TeamFace(name: name, diameter: diameter, remote: URL(string: address))
        case .letter(let name):
            L10Avatar(name: name, diameter: diameter)
        case .person:
            Image(systemName: "person.fill")
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinPaper.ink3)
                .frame(width: diameter, height: diameter)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
        }
    }
}
