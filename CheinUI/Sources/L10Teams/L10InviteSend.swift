import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// SENT team invitations (`proto/pages/clubs-b/zz-invite-1219d.js` SENT): one system sheet with its own navigation
// stack, started only from the team's toolbar (＋, or ⋯ › 已发出的邀请). Close sits in the cancellation position on the
// root; the pushed views (邀请设置, the invitee's profile) get the system back.
//   people (search, seat bar, 推荐, 俱乐部成员, 已发出 with 撤回) → profile (push) → 邀请设置 (session, chapter,
//   message, what they'll see) → 发送邀请.        team-detail invite-send / invite-sent / invite-profile / invite-send-2

struct L10InvitePerson: Identifiable, Equatable {
    let id: String
    let name: CheinCopy
    let avatar: String
    let plays: Int
    let km: Int
    let together: Int
    let clubIDs: [String]
    let city: CheinCopy
    let seals: [String]
    /// 推荐 (played together / club mates) rather than the 俱乐部成员 list.
    let suggested: Bool
}

struct L10InviteClub: Identifiable, Equatable {
    let id: String
    let name: CheinCopy
    let logo: String
    let members: Int
}

struct L10SentInvite: Identifiable, Equatable {
    enum Status: Equatable { case pending, joined, declined, expired, withdrawn }
    let id: String
    let to: String
    var status: Status
    var when: CheinCopy
}

struct L10InviteSession: Identifiable, Equatable {
    let id: Int
    let date: CheinCopy
    let time: String
    let place: CheinCopy
}

/// Everything the send sheet shows: the team I lead, the people I can invite and the invitations already sent.
struct L10InviteSendData: Equatable {
    var teamName: CheinCopy
    var seats: Int
    var memberFaces: [String]
    var senderName: CheinCopy
    var senderAvatar: String
    var people: [L10InvitePerson]
    var clubs: [L10InviteClub]
    var sent: [L10SentInvite]
    var sessions: [L10InviteSession]
    /// Full chapter names (第一章 · 外白渡桥) and the short segment titles (第一章).
    var chapters: [CheinCopy]
    var chapterTitles: [CheinCopy]

    var openSeats: Int { max(0, seats - memberFaces.count) }
    var pendingCount: Int { sent.filter { $0.status == .pending }.count }

    func person(_ id: String) -> L10InvitePerson? { people.first { $0.id == id } }
    func club(_ id: String) -> L10InviteClub? { clubs.first { $0.id == id } }

    /// Preview only: the prototype's people, clubs and sent list (`PEOPLE`, `CLUBS`, `SENT`, `SESS_M`, `CHAPTERS`).
    static let sample = L10InviteSendData(
        teamName: CheinCopy(zh: "探索者的队伍", en: "Explorer’s team"),
        seats: 4,
        memberFaces: [L10Faces.me, "clubs-b/memoji-1.webp"],
        senderName: CheinCopy(zh: "探索者", en: "Explorer"),
        senderAvatar: L10Faces.me,
        people: [
            L10InvitePerson(id: "u1", name: CheinCopy(zh: "小满", en: "Xiaoman"), avatar: "clubs-b/memoji-2.webp", plays: 23, km: 64, together: 3,
                            clubIDs: ["c1", "c2"], city: CheinCopy(zh: "上海 · 虹口", en: "Shanghai · Hongkou"), seals: ["外", "滩", "渡", "园"], suggested: true),
            L10InvitePerson(id: "u2", name: CheinCopy(zh: "Kiki", en: "Kiki"), avatar: "treasure-hunter.jpg", plays: 11, km: 31, together: 2,
                            clubIDs: ["c1"], city: CheinCopy(zh: "上海 · 黄浦", en: "Shanghai · Huangpu"), seals: ["夜", "湾", "源"], suggested: true),
            L10InvitePerson(id: "u3", name: CheinCopy(zh: "周屿", en: "Zhou Yu"), avatar: "city-camera.jpg", plays: 37, km: 102, together: 1,
                            clubIDs: ["c2"], city: CheinCopy(zh: "上海 · 静安", en: "Shanghai · Jing’an"), seals: ["庙", "阁", "楼", "门"], suggested: true),
            L10InvitePerson(id: "u4", name: CheinCopy(zh: "许棠", en: "Xu Tang"), avatar: "flavor-tour.jpg", plays: 8, km: 19, together: 0,
                            clubIDs: ["c1"], city: CheinCopy(zh: "上海 · 徐汇", en: "Shanghai · Xuhui"), seals: ["香", "铺"], suggested: false),
            L10InvitePerson(id: "u5", name: CheinCopy(zh: "夜猫子", en: "Night Owl"), avatar: "fe-night.jpg", plays: 15, km: 40, together: 0,
                            clubIDs: ["c1"], city: CheinCopy(zh: "上海 · 普陀", en: "Shanghai · Putuo"), seals: ["夜", "行"], suggested: false),
            L10InvitePerson(id: "u6", name: CheinCopy(zh: "Leo", en: "Leo"), avatar: "clubs-b/d_profile.webp", plays: 4, km: 9, together: 0,
                            clubIDs: ["c1"], city: CheinCopy(zh: "上海 · 浦东", en: "Shanghai · Pudong"), seals: ["浜"], suggested: false)
        ],
        clubs: [
            L10InviteClub(id: "c1", name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), logo: "fe-night.jpg", members: 26),
            L10InviteClub(id: "c2", name: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), logo: "shanghai-slice.jpg", members: 58)
        ],
        sent: [
            L10SentInvite(id: "s1", to: "u1", status: .pending, when: CheinCopy(zh: "2 小时前", en: "2 h ago")),
            L10SentInvite(id: "s2", to: "u3", status: .pending, when: CheinCopy(zh: "昨天", en: "Yesterday")),
            L10SentInvite(id: "s3", to: "u2", status: .joined, when: CheinCopy(zh: "昨天", en: "Yesterday")),
            L10SentInvite(id: "s4", to: "u4", status: .declined, when: CheinCopy(zh: "12月14日", en: "Dec 14")),
            L10SentInvite(id: "s5", to: "u5", status: .expired, when: CheinCopy(zh: "12月10日", en: "Dec 10"))
        ],
        sessions: [
            L10InviteSession(id: 0, date: CheinCopy(zh: "12月13日 周日", en: "Sun, Dec 13"), time: "19:30", place: CheinCopy(zh: "外白渡桥北", en: "Garden Bridge north")),
            L10InviteSession(id: 1, date: CheinCopy(zh: "12月20日 周六", en: "Sat, Dec 20"), time: "19:30", place: CheinCopy(zh: "外白渡桥北", en: "Garden Bridge north")),
            L10InviteSession(id: 2, date: CheinCopy(zh: "12月27日 周六", en: "Sat, Dec 27"), time: "19:30", place: CheinCopy(zh: "苏河湾", en: "Suhe Bay"))
        ],
        chapters: [
            CheinCopy(zh: "第一章 · 外白渡桥", en: "Ch. 1 · Garden Bridge"),
            CheinCopy(zh: "第二章 · 苏河夜航", en: "Ch. 2 · Suhe by night"),
            CheinCopy(zh: "第三章 · 天后宫", en: "Ch. 3 · Tianhou Temple")
        ],
        chapterTitles: [
            CheinCopy(zh: "第一章", en: "Ch. 1"),
            CheinCopy(zh: "第二章", en: "Ch. 2"),
            CheinCopy(zh: "第三章", en: "Ch. 3")
        ]
    )
}

enum L10InviteRoute: Hashable {
    case details
    case profile(String)
}

/// Where the send sheet opens: the people list, scrolled to 已发出, a profile or 邀请设置 already pushed.
struct L10InviteSendStart: Identifiable, Equatable {
    let id: String
    var path: [L10InviteRoute] = []
    var selected: [String] = []
    var message: String = ""
    var showsSent = false

    static let people = L10InviteSendStart(id: "people")
    static let sentList = L10InviteSendStart(id: "sent", showsSent: true)

    /// zz-invite-1219d.js team-detail bind: invite-send / invite-sent / invite-profile (周屿, 小满 picked) /
    /// invite-send-2 (小满 and Kiki picked, a message typed).
    static func preview(_ state: String) -> L10InviteSendStart? {
        switch state {
        case "invite-send": return .people
        case "invite-sent": return .sentList
        case "invite-profile": return L10InviteSendStart(id: "profile", path: [.profile("u3")], selected: ["u1"])
        case "invite-send-2": return L10InviteSendStart(id: "details", path: [.details], selected: ["u1", "u2"], message: "周六晚上一起走外滩！")
        default: return nil
        }
    }
}

struct L10InviteSendSheet: View {
    let start: L10InviteSendStart
    let onShareLink: () -> Void
    let onSent: (Int) -> Void
    let onOpenClub: (L10InviteClub) -> Void
    let onFullProfile: (L10InvitePerson) -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @State private var data: L10InviteSendData
    @State private var path: [L10InviteRoute]
    @State private var selected: [String]
    @State private var message: String
    @State private var query = ""
    @State private var session = 0
    @State private var chapter = 1
    @State private var sent = false
    @State private var withdrawing: L10SentInvite?
    @State private var picks = 0

    init(
        start: L10InviteSendStart,
        data: L10InviteSendData,
        onShareLink: @escaping () -> Void,
        onSent: @escaping (Int) -> Void,
        onOpenClub: @escaping (L10InviteClub) -> Void,
        onFullProfile: @escaping (L10InvitePerson) -> Void
    ) {
        self.start = start
        self.onShareLink = onShareLink
        self.onSent = onSent
        self.onOpenClub = onOpenClub
        self.onFullProfile = onFullProfile
        _data = State(initialValue: data)
        _path = State(initialValue: start.path)
        _selected = State(initialValue: start.selected)
        _message = State(initialValue: start.message)
    }

    var body: some View {
        NavigationStack(path: $path) {
            peopleView
                .navigationDestination(for: L10InviteRoute.self) { route in
                    switch route {
                    case .details:
                        detailsView
                    case .profile(let id):
                        profileView(id)
                    }
                }
        }
        .cheinOwnsNavigation()
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinPaper.ground)
        .cheinHaptic(.selection, trigger: picks)
        .alert(withdrawTitle, isPresented: withdrawShown, presenting: withdrawing) { item in
            Button(role: .destructive) { withdraw(item) } label: {
                Text(CheinCopy(zh: "撤回", en: "Withdraw").text(lang))
            }
            Button(role: .cancel) { withdrawing = nil } label: {
                Text(CheinCopy(zh: "取消", en: "Cancel").text(lang))
            }
        } message: { _ in
            Text(CheinCopy(zh: "对方将无法再用它加入", en: "They won’t be able to join with it").text(lang))
        }
    }

    // MARK: People (root)

    private var peopleView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    seatBar
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, 8)
                    let suggested = shownPeople.filter(\.suggested)
                    if !suggested.isEmpty {
                        CheinPaperSection(CheinCopy(zh: "推荐", en: "Suggested").text(lang), side: CheinSpace.side)
                        personList(suggested)
                    }
                    let members = shownPeople.filter { !$0.suggested }
                    if !members.isEmpty {
                        CheinPaperSection(CheinCopy(zh: "俱乐部成员", en: "Club members").text(lang), side: CheinSpace.side)
                        personList(members)
                    }
                    if !data.sent.isEmpty {
                        CheinPaperSection(CheinCopy(zh: "已发出", en: "Sent").text(lang), side: CheinSpace.side) {
                            Text(CheinCopy(zh: "\(data.pendingCount) 待回复", en: "\(data.pendingCount) pending").text(lang))
                                .foregroundStyle(CheinPaper.ink2)
                        }
                        .id("sent")
                        CheinPaperList(side: CheinSpace.side) {
                            ForEach(Array(data.sent.enumerated()), id: \.element.id) { index, item in
                                sentRow(item, separator: index > 0)
                            }
                        }
                    }
                    shareRow
                        .padding(.top, 20)
                }
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.immediately)
            .onAppear {
                guard start.showsSent else { return }
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 450_000_000)
                    withAnimation(CheinMotion.push) { proxy.scrollTo("sent", anchor: .top) }
                }
            }
        }
        .background(CheinPaper.ground)
        .navigationTitle(CheinCopy(zh: "邀请队友", en: "Invite teammates").text(lang))
        .l10SendInlineTitle()
        .modifier(L10InviteSearch(query: $query, prompt: CheinCopy(zh: "搜索昵称", en: "Search by name").text(lang)))
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                if #available(iOS 26.0, macOS 26.0, *) {
                    Button(role: .close) { dismiss() }
                } else {
                    Button(CheinCopy(zh: "关闭", en: "Close").text(lang)) { dismiss() }
                        .foregroundStyle(CheinPaper.ink)
                }
            }
        }
        .cheinFormDock {
            CheinCapsuleButton(nextTitle) { path.append(.details) }
                .disabled(selected.isEmpty)
        }
    }

    private var nextTitle: String {
        selected.isEmpty
            ? CheinCopy(zh: "选择队友", en: "Pick teammates").text(lang)
            : CheinCopy(zh: "下一步 · \(selected.count) 人", en: "Next · \(selected.count)").text(lang)
    }

    private var shownPeople: [L10InvitePerson] {
        let key = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !key.isEmpty else { return data.people }
        return data.people.filter { "\($0.name.zh) \($0.name.en)".lowercased().contains(key) }
    }

    /// `.ivA-seatbar`: the team name, 还剩 n 个空位, and the seats (members, the picked people, dashed empty seats).
    private var seatBar: some View {
        let left = data.openSeats - selected.count
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(data.teamName.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                Text((left > 0
                    ? CheinCopy(zh: "还剩 \(left) 个空位", en: "\(left) open seat\(left == 1 ? "" : "s")")
                    : CheinCopy(zh: "空位已选满", en: "All seats picked")).text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            L10InviteSeats(faces: data.memberFaces + selected.compactMap { data.person($0)?.avatar }, seats: data.seats)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func personList(_ people: [L10InvitePerson]) -> some View {
        CheinPaperList(side: CheinSpace.side) {
            ForEach(Array(people.enumerated()), id: \.element.id) { index, person in
                personRow(person, separator: index > 0)
            }
        }
    }

    private func personSubtitle(_ person: L10InvitePerson) -> String {
        let club = person.clubIDs.first.flatMap { data.club($0) }?.name ?? CheinCopy(zh: "", en: "")
        if person.together > 0 {
            return CheinCopy(zh: "一起玩过 \(person.together) 次 · \(club.zh)", en: "Played together \(person.together)× · \(club.en)").text(lang)
        }
        return CheinCopy(zh: "\(person.plays) 场 · \(club.zh)", en: "\(person.plays) plays · \(club.en)").text(lang)
    }

    private func personRow(_ person: L10InvitePerson, separator: Bool) -> some View {
        let on = selected.contains(person.id)
        let full = !on && selected.count >= data.openSeats
        return HStack(spacing: 14) {
            Button { path.append(.profile(person.id)) } label: {
                L10Avatar(name: person.name.text(lang), diameter: 46, picture: person.avatar)
            }
            .buttonStyle(L10Press())
            .accessibilityLabel(Text(CheinCopy(zh: "查看\(person.name.zh)的主页", en: "Open \(person.name.en)’s profile").text(lang)))
            Button { toggle(person.id) } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(person.name.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                        Text(personSubtitle(person))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinPaper.ink3)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    CheinPaperRadio(isOn: on)
                }
                .padding(.vertical, 12)
                .padding(.trailing, 16)
                .contentShape(Rectangle())
                .overlay(alignment: .top) {
                    if separator { Rectangle().fill(CheinPaper.line).frame(height: 0.5).accessibilityHidden(true) }
                }
            }
            .buttonStyle(L10Press())
            .disabled(full)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(on ? [.isSelected] : [])
        }
        .padding(.leading, 16)
        .opacity(full ? 0.45 : 1)
    }

    private func sentRow(_ item: L10SentInvite, separator: Bool) -> some View {
        let person = data.person(item.to)
        return HStack(spacing: 14) {
            if let person {
                Button { path.append(.profile(person.id)) } label: {
                    L10Avatar(name: person.name.text(lang), diameter: 46, picture: person.avatar)
                }
                .buttonStyle(L10Press())
                .accessibilityLabel(Text(person.name.text(lang)))
            }
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(person?.name.text(lang) ?? "")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                    HStack(spacing: 6) {
                        L10DotWord(text: Self.statusWord(item.status).text(lang), color: Self.statusColor(item.status))
                        Text("·").font(.chein(.footnote)).foregroundStyle(CheinPaper.ink3)
                        Text(item.when.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinPaper.ink3)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                if item.status == .pending {
                    L10MiniButton(title: CheinCopy(zh: "撤回", en: "Withdraw").text(lang), teamMini: true) {
                        withdrawing = item
                    }
                }
            }
            .padding(.vertical, 12)
            .padding(.trailing, 16)
            .overlay(alignment: .top) {
                if separator { Rectangle().fill(CheinPaper.line).frame(height: 0.5).accessibilityHidden(true) }
            }
        }
        .padding(.leading, 16)
    }

    private var shareRow: some View {
        CheinPaperList(side: CheinSpace.side) {
            Button {
                dismiss()
                onShareLink()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.accent)
                    Text(CheinCopy(zh: "分享邀请链接", en: "Share invite link").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink3)
                }
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 56)
                .contentShape(Rectangle())
            }
            .buttonStyle(L10Press())
        }
    }

    static func statusWord(_ status: L10SentInvite.Status) -> CheinCopy {
        switch status {
        case .pending: CheinCopy(zh: "待回复", en: "Pending")
        case .joined: CheinCopy(zh: "已加入", en: "Joined")
        case .declined: CheinCopy(zh: "已婉拒", en: "Declined")
        case .expired: CheinCopy(zh: "已过期", en: "Expired")
        case .withdrawn: CheinCopy(zh: "已撤回", en: "Withdrawn")
        }
    }

    static func statusColor(_ status: L10SentInvite.Status) -> Color {
        switch status {
        case .pending: CheinPaper.warn
        case .joined: CheinPaper.ok
        case .declined, .expired, .withdrawn: CheinPaper.ink3
        }
    }

    // MARK: Profile (push)

    @ViewBuilder
    private func profileView(_ id: String) -> some View {
        if let person = data.person(id) {
            let on = selected.contains(person.id)
            let full = !on && selected.count >= data.openSeats
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    profileHead(person)
                    CheinPaperSection(CheinCopy(zh: "最近盖的印", en: "Recent seals").text(lang), side: CheinSpace.side)
                    sealsCard(person)
                    CheinPaperSection(CheinCopy(zh: "俱乐部", en: "Clubs").text(lang), side: CheinSpace.side)
                    CheinPaperList(side: CheinSpace.side) {
                        ForEach(Array(person.clubIDs.compactMap { data.club($0) }.enumerated()), id: \.element.id) { index, club in
                            clubRow(club, separator: index > 0)
                        }
                    }
                    CheinPaperList(side: CheinSpace.side) {
                        linkRow(CheinCopy(zh: "查看完整主页", en: "View full profile")) {
                            dismiss()
                            onFullProfile(person)
                        }
                    }
                    .padding(.top, 20)
                }
                .padding(.bottom, 24)
            }
            .background(CheinPaper.ground)
            .navigationTitle("")
            .l10SendInlineTitle()
            .cheinFormDock {
                CheinCapsuleButton(
                    pickTitle(on: on, full: full),
                    kind: on ? .secondary : .primary,
                    haptic: .selection
                ) { pick(person.id) }
                .disabled(full)
            }
        }
    }

    private func pickTitle(on: Bool, full: Bool) -> String {
        if full { return CheinCopy(zh: "没有空位了", en: "No seats left").text(lang) }
        return (on ? CheinCopy(zh: "取消选择", en: "Remove") : CheinCopy(zh: "选为队友", en: "Add to invite")).text(lang)
    }

    private func profileHead(_ person: L10InvitePerson) -> some View {
        VStack(spacing: 6) {
            L10Avatar(name: person.name.text(lang), diameter: 96, picture: person.avatar)
            Text(person.name.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .padding(.top, 10)
            Text(person.city.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
            HStack(spacing: 0) {
                profileStat("\(person.plays)", CheinCopy(zh: "场", en: "Plays"))
                profileStat("\(person.km)", CheinCopy(zh: "公里", en: "km"))
                profileStat("\(person.together)", CheinCopy(zh: "一起玩过", en: "Together"))
            }
            .padding(.top, 18)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
    }

    private func profileStat(_ value: String, _ label: CheinCopy) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.chein(.title1, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .monospacedDigit()
            Text(label.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink3)
        }
        .frame(maxWidth: .infinity)
    }

    private func sealsCard(_ person: L10InvitePerson) -> some View {
        let angles: [Double] = [-6, 4, -3, 7]
        return HStack(spacing: 14) {
            ForEach(Array(person.seals.enumerated()), id: \.offset) { index, glyph in
                CheinPaperSeal(glyph, size: 44, angle: angles[index % angles.count])
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(person.seals.joined(separator: " ")))
    }

    private func clubRow(_ club: L10InviteClub, separator: Bool) -> some View {
        Button {
            dismiss()
            onOpenClub(club)
        } label: {
            HStack(spacing: 12) {
                CheinPicture(club.logo)
                    .frame(width: 30, height: 30)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(club.name.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                    Text(CheinCopy(zh: "\(club.members) 位成员", en: "\(club.members) members").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .overlay(alignment: .top) {
                if separator { Rectangle().fill(CheinPaper.line).frame(height: 0.5).padding(.leading, 58).accessibilityHidden(true) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(L10Press())
    }

    private func linkRow(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(L10Press())
    }

    // MARK: 邀请设置 (push)

    private var detailsView: some View {
        let to: [L10InvitePerson] = selected.compactMap { data.person($0) }
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                recipients(to)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 4)
                CheinPaperSection(CheinCopy(zh: "场次", en: "Session").text(lang), top: 24, side: CheinSpace.side)
                CheinPaperList(side: CheinSpace.side) {
                    ForEach(data.sessions) { item in
                        CheinPaperChoiceRow(
                            "\(item.date.text(lang)) \(item.time)",
                            detail: item.place.text(lang),
                            isOn: session == item.id,
                            separator: false
                        ) { session = item.id }
                    }
                }
                CheinPaperSection(CheinCopy(zh: "章节", en: "Chapter").text(lang), side: CheinSpace.side)
                CheinPaperSegmented(data.chapterTitles.map { $0.text(lang) }, selected: chapter) { index in
                    chapter = index
                }
                .padding(.horizontal, CheinSpace.side)
                if data.chapters.indices.contains(chapter) {
                    Text(data.chapters[chapter].text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink3)
                        .padding(.horizontal, CheinSpace.side + 16)
                        .padding(.top, 8)
                }
                CheinPaperSection(CheinCopy(zh: "留言", en: "Message").text(lang), side: CheinSpace.side)
                CheinTextField(
                    CheinCopy(zh: "说一句话（可选）", en: "Add a note (optional)").text(lang),
                    text: $message,
                    limit: 50,
                    multiline: true,
                    submitLabel: .done
                )
                .padding(.horizontal, CheinSpace.side)
                CheinPaperSection(CheinCopy(zh: "对方看到的", en: "What they’ll see").text(lang), side: CheinSpace.side)
                previewCard
                    .padding(.horizontal, CheinSpace.side)
            }
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(CheinPaper.ground)
        .navigationTitle(CheinCopy(zh: "邀请设置", en: "Invitation").text(lang))
        .l10SendInlineTitle()
        .cheinFormDock {
            CheinCapsuleButton(
                sent
                    ? CheinCopy(zh: "已发出", en: "Sent").text(lang)
                    : CheinCopy(zh: "发送邀请 · \(to.count) 人", en: "Send · \(to.count)").text(lang),
                systemImage: sent ? "checkmark" : nil,
                haptic: .success
            ) { send(count: to.count) }
            .disabled(to.isEmpty)
        }
    }

    private func recipients(_ to: [L10InvitePerson]) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: -8) {
                ForEach(to) { person in
                    Button { path.append(.profile(person.id)) } label: {
                        L10Avatar(name: person.name.text(lang), diameter: 34, picture: person.avatar)
                            .overlay(Circle().strokeBorder(CheinPaper.ground, lineWidth: 2))
                    }
                    .buttonStyle(L10Press())
                    .accessibilityLabel(Text(person.name.text(lang)))
                }
            }
            Text(CheinCopy(
                zh: "发给 \(to.map(\.name.zh).joined(separator: "、"))",
                en: "To \(to.map(\.name.en).joined(separator: ", "))"
            ).text(lang))
            .font(.chein(.subhead))
            .foregroundStyle(CheinPaper.ink2)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// `.ivA-prev`: what the invitee will see — my face and name, the note, session and chapter, 婉拒 / 加入 (inert).
    private var previewCard: some View {
        let picked = data.sessions.first { $0.id == session }
        let note = message.trimmingCharacters(in: .whitespacesAndNewlines)
        return VStack(spacing: 12) {
            L10Avatar(name: data.senderName.text(lang), diameter: 56, picture: data.senderAvatar)
                .padding(3)
                .overlay(Circle().strokeBorder(CheinPaper.seal, lineWidth: 2))
            VStack(spacing: 3) {
                Text(data.senderName.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                Text(CheinCopy(zh: "邀请你加入「\(data.teamName.zh)」", en: "invited you to join \(data.teamName.en)").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
                    .multilineTextAlignment(.center)
            }
            if !note.isEmpty {
                Text(note)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(CheinPaper.raised, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            VStack(spacing: 0) {
                if let picked {
                    previewFact(CheinCopy(zh: "场次", en: "Session"), "\(picked.date.text(lang)) \(picked.time)")
                }
                if data.chapters.indices.contains(chapter) {
                    Rectangle().fill(CheinPaper.line).frame(height: 0.5).accessibilityHidden(true)
                    previewFact(CheinCopy(zh: "章节", en: "Chapter"), data.chapters[chapter].text(lang))
                }
            }
            .background(CheinPaper.raised, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            HStack(spacing: 10) {
                Text(CheinCopy(zh: "婉拒", en: "Decline").text(lang))
                    .foregroundStyle(CheinPaper.ink)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(CheinPaper.ink.opacity(0.12), in: Capsule())
                Text(CheinCopy(zh: "加入", en: "Join").text(lang))
                    .foregroundStyle(CheinPaper.onPrimary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(CheinPaper.primary, in: Capsule())
            }
            .font(.chein(.subhead, weight: .semibold))
            .opacity(0.6)
            .accessibilityHidden(true)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func previewFact(_ label: CheinCopy, _ value: String) -> some View {
        HStack(spacing: 10) {
            Text(label.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
            Spacer(minLength: 8)
            Text(value)
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(CheinPaper.ink)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
    }

    // MARK: Actions

    private var withdrawTitle: String {
        guard let item = withdrawing, let person = data.person(item.to) else {
            return CheinCopy(zh: "撤回邀请？", en: "Withdraw the invite?").text(lang)
        }
        return CheinCopy(zh: "撤回给\(person.name.zh)的邀请？", en: "Withdraw the invite to \(person.name.en)?").text(lang)
    }

    private var withdrawShown: Binding<Bool> {
        Binding(get: { withdrawing != nil }, set: { if !$0 { withdrawing = nil } })
    }

    private func withdraw(_ item: L10SentInvite) {
        withdrawing = nil
        guard let index = data.sent.firstIndex(where: { $0.id == item.id }) else { return }
        withAnimation(CheinMotion.push) {
            data.sent[index].status = .withdrawn
            data.sent[index].when = CheinCopy(zh: "刚刚", en: "Just now")
        }
    }

    private func toggle(_ id: String) {
        if let index = selected.firstIndex(of: id) {
            selected.remove(at: index)
        } else if selected.count < data.openSeats {
            selected.append(id)
        } else {
            return
        }
        picks += 1
    }

    /// 选为队友 / 取消选择 returns to 邀请设置 when the profile was opened from there (and someone is still picked),
    /// otherwise to the people list.
    private func pick(_ id: String) {
        toggle(id)
        let fromDetails = path.count >= 2 && path[path.count - 2] == .details
        if fromDetails && !selected.isEmpty {
            path.removeLast()
        } else {
            path = []
        }
    }

    private func send(count: Int) {
        guard !sent, count > 0 else { return }
        let now = selected.map { id in
            L10SentInvite(id: "new-\(id)", to: id, status: .pending, when: CheinCopy(zh: "刚刚", en: "Just now"))
        }
        data.sent.insert(contentsOf: now, at: 0)
        withAnimation(CheinMotion.glass) { sent = true }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            dismiss()
            onSent(count)
        }
    }
}

/// `.ivA-avs`: overlapping faces, then dashed empty seats.
struct L10InviteSeats: View {
    let faces: [String]
    let seats: Int

    var body: some View {
        let shown = Array(faces.prefix(seats))
        HStack(spacing: -6) {
            ForEach(Array(shown.enumerated()), id: \.offset) { _, face in
                L10Avatar(name: "", diameter: 34, picture: face)
                    .overlay(Circle().strokeBorder(CheinPaper.card, lineWidth: 2))
            }
            ForEach(0..<max(0, seats - shown.count), id: \.self) { _ in
                Circle()
                    .strokeBorder(CheinPaper.ink3, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                    .frame(width: 30, height: 30)
                    .padding(.leading, 10)
            }
        }
        .accessibilityHidden(true)
    }
}

/// `.ivA-dot` (kobra Badge): a coloured dot and one word.
struct L10DotWord: View {
    let text: String
    let color: Color
    var style: CheinTextStyle = .footnote

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
                .accessibilityHidden(true)
            Text(text)
                .font(.chein(style))
                .foregroundStyle(CheinPaper.ink2)
                .lineLimit(1)
        }
        .fixedSize()
    }
}

private struct L10InviteSearch: ViewModifier {
    @Binding var query: String
    let prompt: String

    func body(content: Content) -> some View {
        #if os(iOS)
        content.searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(prompt))
        #else
        content.searchable(text: $query, prompt: Text(prompt))
        #endif
    }
}

extension View {
    @ViewBuilder
    fileprivate func l10SendInlineTitle() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}

#Preview("team invite · send") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            L10InviteSendSheet(start: .people, data: .sample, onShareLink: {}, onSent: { _ in }, onOpenClub: { _ in }, onFullProfile: { _ in })
        }
        .background(CheinPaper.ground)
}
