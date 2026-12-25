import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - pickup-teams · my own team, after the game, and starting a team (spec r5-phones.html #tm, phones 2 and 3)

private enum L10TablesMineSheet: String, Identifiable {
    case safety, share
    var id: String { rawValue }
}

/// My own team (phone 2): the join code on the table, faces around it, 剩余 N 位, requests as 申请人 <name> with
/// no / yes, then 群聊 and 叫朋友. Live: /api/team/info for the table; the request row and 解散 appear only when
/// the data source has /applications, /handle and /disband (`L10TablesLeaderData`).
struct L10TablesLeader: View {
    let teamID: Int?
    let live: L10TeamsData?
    let sample: Bool
    /// The signed-in account changed: the page drops this team and starts again.
    var onAccountChange: (() -> Void)? = nil

    @EnvironmentObject private var session: L10Session
    @Environment(\.l10Router) private var router
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var account: String?

    private enum Phase: Equatable { case loading, ready, failed }

    @State private var phase: Phase = .loading
    @State private var title = ""
    @State private var size = 4
    @State private var people: [L10TablesMember] = []
    @State private var code: String?
    @State private var asking: [L10TablesApplicant] = []
    @State private var deciding: Int?
    /// ✓ or ✕ did not go through: 未成功，请重试 above the row, nothing changes.
    @State private var failedRow = false
    @State private var sheet: L10TablesMineSheet?
    @State private var disbandAsked = false
    /// Asks the server for the team's conversation before 群聊 opens it.
    @StateObject private var chatOpener = L10TeamChatOpener()

    private var leaderData: L10TablesLeaderData? { live?.tablesLeader }
    /// The request row is shown only where yes and no can really be sent.
    private var canDecide: Bool { sample || leaderData != nil }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button { sheet = .safety } label: { Label(CheinCopy(zh: "安全提示", en: "Safety").text(lang), systemImage: "lock") }
                        // Live: hidden until the report page takes a team (it reads only `memberID`).
                        if sample {
                            Button { router.to("report", params: teamParams) } label: { Label(CheinCopy(zh: "举报", en: "Report").text(lang), systemImage: "exclamationmark.bubble") }
                        }
                        if sample || leaderData != nil {
                            Button(role: .destructive) { disbandAsked = true } label: {
                                Label(L10TablesWords.disband.text(lang), systemImage: "person.3.sequence")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                    .accessibilityLabel(Text(CheinCopy(zh: "更多", en: "More").text(lang)))
                }
            }
            .sheet(item: $sheet) { item in
                Group {
                    switch item {
                    case .safety: L10PickupSafetySheet { sheet = nil }
                    case .share: L10PickupShareSheet(code: code ?? "") { sheet = nil }
                    }
                }
                .environmentObject(session)
            }
            .alert(CheinCopy(zh: "解散队伍？", en: "Disband team?").text(lang), isPresented: $disbandAsked) {
                Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
                Button(CheinCopy(zh: "解散", en: "Disband").text(lang), role: .destructive) { disband() }
            } message: {
                Text(L10TablesWords.ticketValid.text(lang))
            }
            .task { await load() }
            // New requests come in while the page is open: ask again every 15 s, and when the app becomes active.
            .task(id: teamID) { await poll() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await refresh() } }
            }
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .loading:
            ProgressView()
                .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
        case .failed:
            ContentUnavailableView {
                Label(CheinCopy(zh: "加载失败", en: "Couldn't load").text(lang), systemImage: "person.3")
            } actions: {
                Button(CheinCopy(zh: "重试", en: "Retry").text(lang)) { Task { await load() } }
                    .buttonStyle(CheinButtonStyle(.primary))
            }
        case .ready:
            ViewThatFits(in: .vertical) {
                column(fill: true)
                ScrollView { column(fill: false) }
            }
        }
    }

    private var teamParams: [String: String] { teamID.map { ["teamId": String($0)] } ?? [:] }

    private var seats: [L10TablesSeat] {
        let others = people.prefix(max(0, size - 1)).map { L10TablesSeat.member(name: $0.name, picture: $0.picture) }
        let free = Array(repeating: L10TablesSeat.next, count: max(0, size - 1 - others.count))
        return [L10TablesSeat.me(waiting: false)] + others + free
    }

    private func column(fill: Bool) -> some View {
        VStack(spacing: 0) {
            if fill { Spacer(minLength: 12) }
            L10TablesTableView(size: size, seats: seats, center: code.map { .code($0) } ?? .title(title), big: true, lit: true,
                               myPicture: sample ? L10Faces.me : nil)
            if fill { Spacer(minLength: 24) } else { Color.clear.frame(height: 24) }
            VStack(spacing: 4) {
                Text(L10TablesWords.missing(size - 1 - people.count).text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(Color.white)
                    .accessibilityAddTraits(.isHeader)
                Text(CheinCopy(zh: "\(title) · 队长", en: "\(title) · Captain").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(Color.white.opacity(0.64))
                    .multilineTextAlignment(.center)
                    // The code is drawn on the table (a picture); VoiceOver reads it with this line.
                    .accessibilityLabel(Text(spokenLine))
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 18)
            if canDecide {
                if failedRow, !asking.isEmpty {
                    Text(L10TablesWords.failed.text(lang))
                        .font(.chein(.subhead, weight: .medium))
                        .foregroundStyle(Color.white)
                        .padding(.bottom, 8)
                }
                ForEach(asking.prefix(1)) { person in request(person) }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 9) { chat; share }
                VStack(spacing: 9) { chat; share }
            }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 12)
    }

    private var spokenLine: String {
        let line = CheinCopy(zh: "\(title)，我是队长", en: "\(title), I'm the captain").text(lang)
        guard let code else { return line }
        let spelled = code.map(String.init).joined(separator: " ")
        return line + CheinCopy(zh: "，加入码 \(spelled)", en: ", join code \(spelled)").text(lang)
    }

    private func request(_ person: L10TablesApplicant) -> some View {
        let busy = deciding == person.id
        let face = L10Avatar(name: person.name, diameter: 44, picture: sample ? L10Faces.all[2] : nil)
            .grayscale(1) // not in yet: no colour
        let name = Text(L10TablesWords.applicant(person.name).text(lang))
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(Color.white)
        let buttons = HStack(spacing: 10) {
            Button { decide(person, accept: false) } label: {
                Image(systemName: "multiply")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(Color(white: 0.22), in: Circle())
            }
            .buttonStyle(CheinPressStyle(.pill))
            .accessibilityLabel(Text(CheinCopy(zh: "不同意\(person.name)", en: "Decline \(person.name)").text(lang)))
            Button { decide(person, accept: true) } label: {
                Group {
                    if busy { ProgressView().tint(Color.black) } else { Image(systemName: "checkmark") }
                }
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(Color.black)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(Color.white, in: Circle())
            }
            .buttonStyle(CheinPressStyle(.pill))
            .accessibilityLabel(Text(CheinCopy(zh: "同意\(person.name)", en: "Approve \(person.name)").text(lang)))
        }
        .disabled(deciding != nil)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 11) {
                face
                name.frame(maxWidth: .infinity, alignment: .leading)
                buttons
            }
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 11) { face; name }
                buttons
            }
        }
        .padding(.leading, 11)
        .padding(.trailing, 10)
        .padding(.vertical, 11)
        .background(Color(white: 0.11), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .padding(.bottom, 12)
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
    }

    @ViewBuilder private var chat: some View {
        if L10TeamChatOpener.offered(sample: sample, live: live) {
            let busy = chatOpener.asking != nil
            Button { openChat() } label: {
                if busy {
                    ProgressView()
                        .accessibilityLabel(Text(L10TablesWords.chatOpening.text(lang)))
                } else {
                    Label(L10TablesWords.chat.text(lang), systemImage: "bubble.left")
                }
            }
            .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
            .disabled(busy)
        }
    }

    /// 群聊, live: the server's conversation id first; the page moves on only once it is there.
    private func openChat() {
        guard !sample else {
            router.to("channel-chat", params: teamParams.merging(["name": title]) { first, _ in first })
            return
        }
        guard let live, live.opensTeamChat, let teamID, chatOpener.asking == nil else { return }
        let name = title
        Task { @MainActor in
            guard let answer = await chatOpener.open(live: live, teamID: teamID, name: name) else { return }
            switch answer {
            case .open(let params):
                guard phase == .ready else { return }
                router.to("channel-chat", params: params)
            case .notMember:
                session.feel(.error)
                session.say(L10TablesWords.chatFailed, lang)
                // Not in this team any more: read it again; nothing of it stays on the page.
                await load()
            case .failed(let copy):
                session.feel(.error)
                session.say(copy, lang)
            }
        }
    }

    @ViewBuilder private var share: some View {
        if code != nil {
            Button { sheet = .share } label: {
                Label(L10TablesWords.invite.text(lang), systemImage: "square.and.arrow.up")
            }
            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
        }
    }

    // MARK: data

    /// `quiet`: a refresh while the team is on screen. It never shows the spinner, and a failed read keeps what is shown.
    private func load(quiet: Bool = false) async {
        if sample {
            #if DEBUG
            title = CheinCopy(zh: "慢慢走拍照队", en: "Slow photo walk").text(lang)
            size = 4
            people = [L10TablesMember(name: "林夏", picture: L10Faces.all[0])]
            code = L10TablesSample.code
            asking = [L10TablesApplicant(id: 7, name: CheinCopy(zh: "阿哲", en: "Azhe").text(lang))]
            #endif
            phase = .ready
            return
        }
        let keep = quiet && phase == .ready
        guard let live, let teamID else {
            if !keep { phase = .failed }
            return
        }
        if !keep { phase = .loading }
        let read = await live.team(id: teamID)
        guard case .loaded(let detail) = read else {
            // Not a member any more (left, removed or disbanded elsewhere): the team and its 群聊 do not stay.
            if case .empty = read { phase = .failed } else if !keep { phase = .failed }
            return
        }
        title = detail.title
        size = L10TablesLayout.clamp(detail.maxMembers ?? L10TeamLimits.maxMembers)
        people = detail.members.filter { !$0.captain && !$0.isMe }.map { (member: L10TeamMemberData) -> L10TablesMember in
            L10TablesMember(name: L10LiveCopy.person(member.name).text(lang), picture: member.avatar?.absoluteString)
        }
        code = detail.inviteCode
        if let leaderData, case .loaded(let rows) = await leaderData.tablesApplicants(teamID: teamID) {
            asking = rows
        }
        phase = .ready
    }

    /// The account changed: hand back to the page. Otherwise read the team and its requests again.
    private func refresh() async {
        let now = L10TablesAccount.current()
        if account == nil { account = now }
        if now != account {
            account = now
            onAccountChange?()
            return
        }
        guard !sample, phase != .loading else { return }
        await load(quiet: true)
    }

    private func poll() async {
        account = L10TablesAccount.current()
        guard !sample, live != nil else { return }
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 15_000_000_000)
            guard !Task.isCancelled, deciding == nil else { continue }
            await refresh()
        }
    }

    private func decide(_ person: L10TablesApplicant, accept: Bool) {
        guard deciding == nil else { return }
        deciding = person.id
        Task { @MainActor in
            let result: L10TeamWriteResult
            if let leaderData, let teamID, !sample {
                result = await leaderData.tablesHandle(teamID: teamID, applicantID: person.id, accept: accept)
            } else {
                try? await Task.sleep(nanoseconds: 500_000_000)
                result = .done
            }
            deciding = nil
            guard result == .done else {
                failedRow = true
                session.feel(.error)
                AccessibilityNotification.Announcement(L10TablesWords.failed.text(lang)).post()
                return
            }
            failedRow = false
            withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.8)) {
                asking.removeAll { $0.id == person.id }
                if accept { people.append(L10TablesMember(name: person.name, picture: sample ? L10Faces.all[2] : nil)) }
            }
            session.feel(accept ? .success : .light)
            session.say(accept ? CheinCopy(zh: "已同意", en: "Approved") : CheinCopy(zh: "已拒绝", en: "Declined"), lang)
        }
    }

    private func disband() {
        Task { @MainActor in
            let result: L10TeamWriteResult
            if let leaderData, let teamID, !sample {
                result = await leaderData.tablesDisband(teamID: teamID)
            } else {
                result = .done
            }
            guard result == .done else {
                session.say(L10LiveCopy.writeFailure(result), lang)
                return
            }
            session.say(CheinCopy(zh: "已解散 · 票仍有效", en: "Disbanded · tickets stay valid"), lang)
            router.back()
        }
    }
}

// MARK: - after the game

/// The lamp over the table is off, 已结束; the faces stay (加好友 only in the review host: no call behind it yet). Time and distance only when the server
/// sent them.
struct L10TablesEnded: View {
    let title: String
    let size: Int
    let mates: [L10TablesMember]
    /// `1:46 · 3.2 km` from the server, or nil.
    let summary: String?
    let sample: Bool
    var teamID: Int? = nil

    @EnvironmentObject private var session: L10Session
    @Environment(\.l10Router) private var router
    @Environment(\.cheinLang) private var lang
    @State private var asked: Set<String> = []
    @State private var safety = false

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                L10TablesTableView(size: size, seats: seats, center: .ended(title), big: true, off: true,
                                   myPicture: sample ? L10Faces.me : nil)
                    .padding(.top, 12)
                    .padding(.bottom, 20)
                Text(L10TablesWords.ended.text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(Color.white)
                    .accessibilityAddTraits(.isHeader)
                if let summary {
                    Text(verbatim: summary)
                        .font(.chein(.subhead))
                        .monospacedDigit()
                        .foregroundStyle(Color.white.opacity(0.64))
                        .padding(.top, 4)
                }
                VStack(spacing: 6) {
                    ForEach(mates, id: \.name) { mate in row(mate) }
                }
                .padding(.top, 18)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 24)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button { safety = true } label: { Label(CheinCopy(zh: "安全提示", en: "Safety").text(lang), systemImage: "lock") }
                    // Live: hidden until the report page takes a team (it reads only `memberID`).
                    if sample {
                        Button { router.to("report", params: teamID.map { ["teamId": String($0)] } ?? [:]) } label: { Label(CheinCopy(zh: "举报队友", en: "Report a teammate").text(lang), systemImage: "exclamationmark.bubble") }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .accessibilityLabel(Text(CheinCopy(zh: "更多", en: "More").text(lang)))
            }
        }
        .sheet(isPresented: $safety) { L10PickupSafetySheet { safety = false } }
    }

    private var seats: [L10TablesSeat] {
        let others = mates.prefix(max(0, size - 1)).map { L10TablesSeat.member(name: $0.name, picture: $0.picture) }
        return others + [L10TablesSeat.me(waiting: false)] + Array(repeating: L10TablesSeat.free, count: max(0, size - 1 - others.count))
    }

    private func row(_ mate: L10TablesMember) -> some View {
        let done = asked.contains(mate.name)
        return HStack(spacing: 12) {
            Button { router.to("friend-profile", params: ["name": mate.name]) } label: {
                HStack(spacing: 12) {
                    L10Avatar(name: mate.name, diameter: 44, picture: mate.picture)
                    Text(verbatim: mate.name)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(CheinPressStyle(.card))
            // No friend request call behind this yet: the review host only.
            if sample {
                Button {
                    asked.insert(mate.name)
                    session.feel(.success)
                } label: {
                    Text(done ? CheinCopy(zh: "已申请", en: "Requested").text(lang) : CheinCopy(zh: "加好友", en: "Add friend").text(lang))
                }
                .buttonStyle(CheinButtonStyle(.secondary))
                .disabled(done)
                .accessibilityLabel(Text(done ? CheinCopy(zh: "已向\(mate.name)申请", en: "Requested \(mate.name)").text(lang)
                                             : CheinCopy(zh: "加\(mate.name)为好友", en: "Add \(mate.name) as a friend").text(lang)))
            }
        }
        .frame(minHeight: CheinHit.minimum + 12)
    }
}

// MARK: - start a team (phone 3)

struct L10TablesDraft: Equatable {
    var name = ""
    var size = 4
    /// 公开 (false = only people with the code).
    var visible = true
    var verifiedOnly = true
}

/// 2, 3 or 4 people (the seats move around the table), the name typed on the table, 公开 and 仅限实名,
/// then 创建. Live: the create call takes neither a name nor 仅限实名, so those two stay out and 创建 opens the
/// existing team-create page with the size and visibility.
struct L10TablesStartSheet: View {
    let sample: Bool
    let onClose: () -> Void
    let onStart: (L10TablesDraft) -> Void

    @Environment(\.cheinLang) private var lang
    @State private var draft = L10TablesDraft()
    @FocusState private var naming: Bool

    /// The create call has no name and no 实名 switch yet (see the PR's Needs from the server).
    private var namesTeams: Bool { sample }
    /// Never cut the name while it is typed (pinyin is composed in the field): show 13/12 and switch 创建 off.
    private var canStart: Bool { !namesTeams || L10TablesName.fits(draft.name) }
    private var nameCount: Int { L10TablesName.count(draft.name) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    ZStack {
                        L10TablesTableView(size: draft.size, seats: [.me(waiting: false)] + Array(repeating: .free, count: draft.size - 1),
                                           center: .blank, big: true, myPicture: sample ? L10Faces.me : nil)
                        if namesTeams {
                            TextField(CheinCopy(zh: "队伍名字", en: "Team name").text(lang), text: $draft.name, axis: .vertical)
                                .font(.chein(.title2, weight: .bold))
                                .foregroundStyle(Color.white)
                                .multilineTextAlignment(.center)
                                .lineLimit(1...3)
                                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                                .submitLabel(.done)
                                .focused($naming)
                                .frame(width: 170)
                        }
                    }
                    if namesTeams {
                        Text(verbatim: "\(nameCount)/\(L10TablesName.limit)")
                            .font(.chein(.footnote))
                            .monospacedDigit()
                            .foregroundStyle(Color.white.opacity(nameCount > L10TablesName.limit ? 1 : 0.64))
                            .accessibilityLabel(Text(CheinCopy(zh: "名字 \(nameCount) 个字，最多 \(L10TablesName.limit) 个",
                                                               en: "Name \(nameCount) of \(L10TablesName.limit) characters").text(lang)))
                    }
                    CheinSegmentedChoice(CheinCopy(zh: "几个人", en: "Team size").text(lang), selection: $draft.size,
                                         options: L10TablesLayout.sizes.map { ($0, CheinCopy(zh: "\($0) 人", en: "\($0)").text(lang)) })
                    VStack(spacing: 0) {
                        Toggle(CheinCopy(zh: "公开", en: "Public").text(lang), isOn: $draft.visible)
                            .toggleStyle(.chein)
                            .frame(minHeight: 50)
                        if namesTeams {
                            Toggle(CheinCopy(zh: "仅限实名", en: "Verified only").text(lang), isOn: $draft.verifiedOnly)
                                .toggleStyle(.chein)
                                .frame(minHeight: 50)
                        }
                    }
                    .font(.chein(.body))
                    .foregroundStyle(Color.white)
                    Button {
                        var sent = draft
                        sent.name = L10TablesName.clean(draft.name)
                        onStart(sent)
                    } label: { Text(CheinCopy(zh: "创建", en: "Create").text(lang)) }
                        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                        .disabled(!canStart)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.black.ignoresSafeArea())
            .navigationTitle(L10TablesWords.create.text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), action: onClose)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .environment(\.colorScheme, .dark)
        .cheinPageColorScheme(.dark)
        .cheinRoleBoundary(fixed: .dark)
        .preferredColorScheme(.dark)
        .onAppear {
            #if DEBUG
            if sample, draft.name.isEmpty { draft.name = CheinCopy(zh: "慢慢走拍照队", en: "Slow photo walk").text(lang) }
            #endif
        }
    }
}
