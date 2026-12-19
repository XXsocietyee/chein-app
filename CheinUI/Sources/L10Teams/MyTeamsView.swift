import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

struct MyTeamsView: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.l10Router) private var router
    @EnvironmentObject private var session: L10Session

    @State private var phase: String
    @State private var groups: [TeamGroup]
    @State private var nearby: [NearbyTeam]
    @State private var dialog: MyDialog?
    @State private var createTaps = 0
    @State private var retrying = false
    @State private var tab: Int
    @State private var doneTick = 0
    /// Live mode: the last nearby read failed for a reason other than location.
    @State private var nearbyFailed = false
    @State private var nearbyLoaded = false
    /// v4: 已通过 / 审核中 / 带队 / 未通过 counts are filter tabs (nil = all groups).
    @State private var filter: String?
    /// v4 本场招募 rows (/api/orient/team/lobby).
    @State private var lobby: [LobbyTeam]
    @State private var lobbyLoaded = false
    /// Nil in previews, CheinHost and tests: the prototype sample data stays.
    private let live: L10TeamsData?
    private let lobbyLive: L10TeamProgressData?
    /// v4: opened from topic-detail 「查看本场全部队伍 ›」 ({tab: recruit}): the second tab is 本场招募.
    private let lobbyMode: Bool
    private let lobbyOwner: (type: Int, id: Int)?
    private let lobbyScope: CheinCopy

    init(state: String, live: L10TeamsData? = nil, params: [String: String] = [:], lobbyLive: L10TeamProgressData? = nil) {
        self.live = live
        self.lobbyLive = lobbyLive
        let v4 = CheinFeature.v4Review1219
        let ownerType = params["ownerType"].flatMap(Int.init)
        let ownerID = params["ownerId"].flatMap(Int.init)
        var owner: (type: Int, id: Int)? = nil
        if let ownerType, let ownerID, [1, 2].contains(ownerType), ownerID > 0 { owner = (type: ownerType, id: ownerID) }
        lobbyOwner = owner
        // Live: the lobby needs a real owner; samples only need the tab.
        let wantsLobby = v4 && (params["tab"] == "recruit" || state.hasPrefix("recruit"))
        let lobbyOn = wantsLobby && (live == nil || owner != nil)
        lobbyMode = lobbyOn
        if let scope = params["scope"], !scope.isEmpty {
            lobbyScope = CheinCopy(zh: scope, en: scope)
        } else {
            lobbyScope = live == nil
                ? CheinCopy(zh: "外滩夜行 · 霓虹拾光 · 12月13日 19:30", en: "Bund Night Walk · Neon · Dec 13 19:30")
                : CheinCopy(zh: "本场", en: "This session")
        }
        var first = state
        if lobbyOn && !state.hasPrefix("recruit") && live == nil { first = "recruit" }
        if !lobbyOn && state.hasPrefix("recruit") { first = "normal" }
        _phase = State(initialValue: first)
        _groups = State(initialValue: live == nil ? TeamGroup.sample : TeamGroup.emptyGroups)
        _nearby = State(initialValue: live == nil ? NearbyTeam.sample : [])
        _lobby = State(initialValue: live == nil ? LobbyTeam.sample(guest: state == "recruit-guest") : [])
        _tab = State(initialValue: first.hasPrefix("nearby") || first.hasPrefix("recruit") || (lobbyOn && live != nil) ? 1 : 0)
        let filters = ["rows-ok": "ok", "rows-wait": "wait", "rows-lead": "lead", "rows-bad": "bad"]
        _filter = State(initialValue: v4 ? filters[state] : nil)
    }

    private var nearbyTab: Bool { phase.hasPrefix("nearby") || phase.hasPrefix("recruit") }

    var body: some View {
        L10Scaffold(title: nil, chrome: false, teamPage: true) {
            VStack(alignment: .leading, spacing: 0) {
                bar
                L10Text(copy: CheinCopy(zh: "我的队伍", en: "My teams"), style: .title1, weight: .bold)
                    .padding(.horizontal, CheinSpace.side)
                    // Prototype .clubs-b-pt: margin 4px 16px 14px.
                    .padding(.top, 4)
                    .padding(.bottom, 14)
                if showStats {
                    stats
                }
                L10Segment(
                    titles: [
                        CheinCopy(zh: "我的", en: "Mine"),
                        lobbyMode ? recruitTitle : nearbyTitle
                    ],
                    index: Binding(
                        get: { tab },
                        set: { index in switchTab(index) }
                    ),
                    teamStyle: true
                )
                .padding(.bottom, 6)
                pane
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .overlay {
            if let dialog {
                dialogView(dialog)
            }
        }
        .cheinHaptic(.success, trigger: doneTick)
        .task { await liveStart() }
    }

    // MARK: Live data

    private func liveStart() async {
        guard let live else { return }
        if lobbyMode {
            await liveLoadLobby()
            if live.isSignedIn { await liveLoadMine() }
            return
        }
        guard live.isSignedIn else {
            withAnimation(CheinMotion.push) { phase = tab == 1 ? phase : "signed-out" }
            if tab == 1 { await liveLoadNearby() }
            return
        }
        await liveLoadMine()
        if tab == 1 { await liveLoadNearby() }
    }

    private func liveLoadMine() async {
        guard let live else { return }
        guard live.isSignedIn else {
            if tab == 0 { withAnimation(CheinMotion.push) { phase = "signed-out" } }
            return
        }
        if tab == 0 { phase = "loading" }
        let result: CheinLoad<[L10TeamRowData]> = await live.myTeams()
        switch result {
        case .loading:
            return
        case .loaded(let rows):
            withAnimation(CheinMotion.push) {
                groups = TeamGroup.live(rows)
                if tab == 0 { phase = "normal" }
            }
        case .empty:
            withAnimation(CheinMotion.push) {
                groups = TeamGroup.emptyGroups
                if tab == 0 { phase = "empty" }
            }
        case .failed:
            withAnimation(CheinMotion.push) {
                if tab == 0 { phase = "error" }
            }
        }
    }

    private func liveLoadNearby() async {
        guard let live else { return }
        nearbyFailed = false
        if tab == 1 { phase = "nearby-loading" }
        let result: CheinLoad<[L10NearbyTeamData]> = await live.nearbyTeams()
        guard tab == 1 else { return }
        switch result {
        case .loading:
            return
        case .loaded(let rows):
            nearbyLoaded = true
            withAnimation(CheinMotion.push) {
                nearby = rows.map(NearbyTeam.init(live:))
                phase = "nearby"
            }
        case .empty:
            nearbyLoaded = true
            withAnimation(CheinMotion.push) {
                nearby = []
                phase = "nearby-empty"
            }
        case .failed(let message):
            nearbyFailed = message != L10TeamsDataMessage.locationNeeded
            withAnimation(CheinMotion.push) { phase = "nearby-error" }
        }
    }

    /// MP my-teams `loadLobby`: GET /api/orient/team/lobby; full teams are not listed.
    private func liveLoadLobby() async {
        guard let live, let lobbyOwner else { return }
        guard live.isSignedIn else {
            if tab == 1 { withAnimation(CheinMotion.push) { phase = "recruit-guest" } }
            return
        }
        guard let lobbyLive else {
            if tab == 1 { withAnimation(CheinMotion.push) { phase = "recruit-error" } }
            return
        }
        if tab == 1 { phase = "recruit-loading" }
        let result = await lobbyLive.sessionLobby(ownerType: lobbyOwner.type, ownerID: lobbyOwner.id)
        guard tab == 1 else { return }
        switch result {
        case .loading:
            return
        case .loaded(let rows):
            lobbyLoaded = true
            let open = rows.filter { !$0.isFull }.map(LobbyTeam.init(live:))
            withAnimation(CheinMotion.push) {
                lobby = open
                phase = open.isEmpty ? "recruit-empty" : "recruit"
            }
        case .empty:
            lobbyLoaded = true
            withAnimation(CheinMotion.push) {
                lobby = []
                phase = "recruit-empty"
            }
        case .failed(let message):
            withAnimation(CheinMotion.push) { phase = message == "team.signIn" ? "recruit-guest" : "recruit-error" }
        }
    }

    private func liveWithdraw(_ id: Int) async {
        guard let live else { return }
        let result: L10TeamWriteResult = await live.withdrawApplication(teamID: id)
        switch result {
        case .done:
            session.feel(.success)
            session.say(CheinCopy(zh: "已撤回申请", en: "Application withdrawn"), lang)
            withAnimation(CheinMotion.push) {
                if let index = groups.firstIndex(where: { $0.id == "wait" }) {
                    groups[index].rows.removeAll { $0.id == id }
                }
            }
        case .signedOut:
            router.to(CheinLink.to("login"))
        default:
            session.feel(.error)
            session.say(L10LiveCopy.writeFailure(result).text(lang))
        }
    }

    private func liveApply(_ id: Int) async {
        guard let live else { return }
        let result: L10TeamWriteResult = await live.applyToNearbyTeam(id: id)
        switch result {
        case .done:
            withAnimation(CheinMotion.pop) {
                if let index = nearby.firstIndex(where: { $0.id == id }) {
                    nearby[index].applied = true
                }
                if let index = lobby.firstIndex(where: { $0.id == id }) {
                    lobby[index].applied = true
                }
            }
            session.feel(.success)
            session.say(CheinCopy(zh: "已申请 · 队长同意后会通知你", en: "Requested · We'll notify you once the captain approves"), lang)
        case .signedOut:
            router.to(CheinLink.to("login"))
        default:
            session.feel(.error)
            session.say(L10LiveCopy.writeFailure(result).text(lang))
        }
    }

    /// Prototype `mtTab`: the thumb slides first, the pane re-renders 260 ms later.
    private func switchTab(_ index: Int) {
        guard tab != index else { return }
        tab = index
        let next = index == 1 ? (lobbyMode ? "recruit" : "nearby") : "normal"
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 260_000_000)
            guard tab == index else { return }
            if live != nil {
                if index == 1 && lobbyMode {
                    if lobbyLoaded {
                        withAnimation(CheinMotion.push) { phase = lobby.isEmpty ? "recruit-empty" : "recruit" }
                    } else {
                        await liveLoadLobby()
                    }
                } else if index == 1 {
                    if nearbyLoaded {
                        withAnimation(CheinMotion.push) { phase = nearby.isEmpty ? "nearby-empty" : "nearby" }
                    } else {
                        await liveLoadNearby()
                    }
                } else {
                    await liveLoadMine()
                }
                return
            }
            withAnimation(CheinMotion.push) { phase = next }
        }
    }

    private var bar: some View {
        HStack(spacing: CheinRadius.xs) {
            CheinBackButton { router.back() }
            Spacer(minLength: CheinRadius.xs)
            Button {
                router.to(CheinLink.to("team-join"), state: "code-entry")
            } label: {
                Text(CheinCopy(zh: "加入码", en: "Join code").text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 10)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .background(.ultraThinMaterial, in: Capsule())
            }
            .buttonStyle(L10Press())
            .l10GlassIn()
            .accessibilityLabel(Text(CheinCopy(zh: "输入加入码", en: "Enter a join code").text(lang)))
            Button {
                router.to(CheinLink.to("roam-map"))
            } label: {
                HStack(spacing: CheinRadius.xs) {
                    Image(systemName: "map")
                        .font(.chein(.body, weight: .semibold))
                    Text(CheinCopy(zh: "地图", en: "Map").text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, 10)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Capsule())
            }
            .buttonStyle(L10Press())
            .l10GlassIn()
            .accessibilityLabel(Text(CheinCopy(zh: "打开地图找队伍", en: "Open map to find teams").text(lang)))
        }
        .padding(.horizontal, CheinRadius.xs)
    }

    private var showStats: Bool {
        phase != "signed-out" && phase != "loading" && phase != "empty" && groups.contains { !$0.rows.isEmpty }
    }

    private var stats: some View {
        let order = ["ok", "wait", "lead", "bad"]
        let labels = [
            "ok": CheinCopy(zh: "已通过", en: "Approved"),
            "wait": CheinCopy(zh: "审核中", en: "Under review"),
            "lead": CheinCopy(zh: "带队", en: "Leading"),
            "bad": CheinCopy(zh: "未通过", en: "Not approved")
        ]
        if CheinFeature.v4Review1219 {
            return AnyView(statTabs(order: order, labels: labels))
        }
        return AnyView(HStack(alignment: .top, spacing: 0) {
            ForEach(order, id: \.self) { key in
                let count = groups.first { $0.id == key }?.rows.count ?? 0
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text("\(count)")
                        .font(.chein(.title1, weight: .black).italic())
                        .foregroundStyle(CheinColor.textPrimary)
                    if let label = labels[key] {
                        L10Text(copy: label, style: .footnote, color: CheinColor.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side))
    }

    /// v4 (team.js `.mt-stats`): tap a count to show only that group, tap it again for all.
    private func statTabs(order: [String], labels: [String: CheinCopy]) -> some View {
        HStack(alignment: .top, spacing: 6) {
            ForEach(order, id: \.self) { key in
                let count = groups.first { $0.id == key }?.rows.count ?? 0
                let on = filter == key
                Button {
                    session.feel(.selection)
                    if tab != 0 { switchTab(0) }
                    withAnimation(CheinMotion.push) { filter = on ? nil : key }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(count)")
                            .font(.chein(.title1, weight: .black).italic())
                            .foregroundStyle(CheinColor.textPrimary)
                        if let label = labels[key] {
                            L10Text(copy: label, style: .footnote, color: on ? CheinColor.textPrimary : CheinColor.textSecondary)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(on ? CheinColor.secondaryFill : Color.clear, in: CheinRadius.continuous(CheinRadius.s))
                    .contentShape(Rectangle())
                }
                .buttonStyle(L10Press())
                .accessibilityAddTraits(on ? [.isSelected] : [])
                .accessibilityLabel(Text("\(labels[key]?.text(lang) ?? key) \(count)"))
            }
        }
        .padding(.horizontal, CheinSpace.side - 8)
        .padding(.bottom, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "按状态看队伍", en: "Teams by status").text(lang)))
    }

    private var recruitTitle: CheinCopy {
        let count = phase == "recruit" || phase == "recruit-guest" ? lobby.count : 0
        if count == 0 { return CheinCopy(zh: "本场招募", en: "This session") }
        return CheinCopy(zh: "本场招募 · \(count)", en: "This session · \(count)")
    }

    private var nearbyTitle: CheinCopy {
        let count = phase == "nearby-empty" ? 0 : nearby.count
        if count == 0 {
            return CheinCopy(zh: "附近招募", en: "Nearby recruiting")
        }
        return CheinCopy(zh: "附近招募 · \(count)", en: "Nearby recruiting · \(count)")
    }

    @ViewBuilder
    private var pane: some View {
        if phase.hasPrefix("recruit") {
            recruitPane
        } else if nearbyTab {
            nearbyPane
        } else if phase == "signed-out" {
            L10Status(
                title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
                detail: CheinCopy(zh: "登录后查看你带的队、已加入和申请中的队伍", en: "Sign in to view teams you lead, have joined, or have applied to"),
                systemImage: "person",
                primary: L10Word.login,
                boxed: true,
                onPrimary: { router.to(CheinLink.to("login")) }
            )
        } else if phase == "loading" {
            L10Skeleton()
        } else if phase == "error" {
            Button {
                guard !retrying else { return }
                retrying = true
                Task { @MainActor in
                    if live != nil {
                        await liveLoadMine()
                        retrying = false
                        if phase != "error" { doneTick += 1 }
                        return
                    }
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    retrying = false
                    doneTick += 1
                    withAnimation(CheinMotion.push) { phase = "normal" }
                }
            } label: {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    if retrying {
                        ProgressView()
                            .tint(CheinColor.destructive)
                    } else {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.destructive)
                    }
                    L10Text(
                        copy: CheinCopy(zh: "队伍获取失败 · 轻点重试", en: "Couldn't get teams · Tap to retry"),
                        style: .footnote,
                        color: CheinColor.destructive
                    )
                }
                .padding(CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
            }
            .disabled(retrying)
            .buttonStyle(L10Press())
            .accessibilityLabel(Text(CheinCopy(zh: "队伍获取失败，轻点重试", en: "Couldn't get teams, tap to retry").text(lang)))
        } else if groups.allSatisfy({ $0.rows.isEmpty }) || phase == "empty" {
            L10Status(
                title: CheinCopy(zh: "还没有队伍", en: "No teams yet"),
                systemImage: "person.2",
                primary: CheinCopy(zh: "去地图找队伍", en: "Find teams on the map"),
                secondary: CheinCopy(zh: "发起组队", en: "Start a team"),
                boxed: true,
                onPrimary: { router.to(CheinLink.to("roam-map")) },
                onSecondary: { router.to(CheinLink.to("team-create")) }
            )
        } else {
            mineList
        }
    }

    private var mineList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(groups) { group in
                if !group.rows.isEmpty && (filter == nil || filter == group.id) {
                    L10Text(copy: group.title, style: .title3, weight: .bold)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, 22)
                        .padding(.bottom, 9)
                        .accessibilityAddTraits(.isHeader)
                    VStack(spacing: CheinRadius.s) {
                        ForEach(Array(group.rows.enumerated()), id: \.element.id) { index, row in
                            teamCard(row, group: group.id).l10Settle(index: index)
                        }
                    }
                }
            }
            Button {
                createTaps += 1
                router.to(CheinLink.to("team-create"))
            } label: {
                HStack(spacing: CheinRadius.xs) {
                    Image(systemName: "plus")
                        .font(.chein(.body, weight: .semibold))
                    Text(CheinCopy(zh: "发起组队", en: "Start a team").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(L10Press())
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .cheinHaptic(.light, trigger: createTaps)
        }
    }

    @ViewBuilder
    private var nearbyPane: some View {
        switch phase {
        case "nearby-loading":
            L10Foot(copy: CheinCopy(zh: "正在找附近的队伍…", en: "Finding nearby teams…"), align: .center)
                .padding(.top, CheinSpace.sectionTop)
            L10Skeleton()
        case "nearby-error":
            Button {
                if nearbyFailed {
                    Task { @MainActor in await liveLoadNearby() }
                } else {
                    dialog = .location
                }
            } label: {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    Image(systemName: nearbyFailed ? "exclamationmark.triangle" : "mappin")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.destructive)
                    L10Text(
                        copy: nearbyFailed
                            ? CheinCopy(zh: "附近队伍获取失败 · 轻点重试", en: "Couldn't get nearby teams · Tap to retry")
                            : CheinCopy(zh: "需要定位才能看附近的队伍 · 轻点重试", en: "Location needed to see nearby teams · Tap to retry"),
                        style: .footnote,
                        color: CheinColor.destructive
                    )
                }
                .padding(CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
            }
            .buttonStyle(L10Press())
            // Live read failures (not location) say what the banner shows.
            .accessibilityLabel(Text((nearbyFailed
                ? CheinCopy(zh: "附近队伍获取失败，轻点重试", en: "Couldn't get nearby teams, tap to retry")
                : CheinCopy(zh: "需要定位才能看附近的队伍，轻点重试", en: "Location needed to see nearby teams, tap to retry")).text(lang)))
        case "nearby-empty":
            L10Foot(copy: CheinCopy(zh: "附近暂时没有在招募的队伍", en: "No teams recruiting nearby right now"), align: .center)
                .padding(.top, CheinSpace.sectionTop + CheinRadius.s)
        default:
            VStack(spacing: CheinRadius.s) {
                ForEach(Array(nearby.enumerated()), id: \.element.id) { index, team in
                    nearbyCard(team).l10Settle(index: index)
                }
            }
            .padding(.top, CheinSpace.side)
        }
    }

    private func teamCard(_ row: MyTeam, group: String) -> some View {
        Button {
            open(row, group: group)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    faceStack(count: row.faceCount)
                    VStack(alignment: .leading, spacing: 2) {
                        L10Text(copy: row.name, style: .subhead, weight: .bold)
                        L10Text(copy: row.subtitle, style: .footnote, color: CheinColor.textSecondary)
                    }
                    Spacer(minLength: 0)
                    L10Badge(text: row.badge.text(lang), tone: row.tone)
                }
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    HStack(spacing: 4) {
                        L10Text(copy: row.members, style: .footnote, color: CheinColor.textSecondary)
                        if let pending = row.pending {
                            L10Text(copy: CheinCopy(zh: "·", en: "·"), style: .footnote, color: CheinColor.textSecondary)
                            L10Text(copy: pending, style: .footnote, color: CheinColor.warning)
                        }
                    }
                    Spacer(minLength: 0)
                    if row.action != nil {
                        Color.clear.frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 14)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L10Press())
        .overlay(alignment: .bottomTrailing) {
            if let action = row.action {
                L10MiniButton(title: action.text(lang), kind: row.actionPrimary ? .primary : .plain, teamMini: true) {
                    act(row, group: group)
                }
                .padding(.trailing, CheinSpace.side)
                .padding(.bottom, 8)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .transition(.opacity.combined(with: .move(edge: .trailing)))
        .accessibilityElement(children: .contain)
    }

    /// Prototype `mtApply`: the whole card asks to apply (or says 申请审核中); only 在地图上看 pushes the map.
    private func applyTapped(_ team: NearbyTeam) {
        if team.applied {
            session.feel(.light)
            session.say(CheinCopy(zh: "申请审核中", en: "Application under review"), lang)
        } else if !team.canApply {
            session.feel(.warning)
            session.say(CheinCopy(zh: "需要先买这一场的票", en: "Buy a ticket for this session first"), lang)
        } else {
            session.feel(.light)
            dialog = .apply(team.id)
        }
    }

    private func nearbyCard(_ team: NearbyTeam) -> some View {
        Button {
            applyTapped(team)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    faceStack(count: team.faceCount)
                    VStack(alignment: .leading, spacing: 2) {
                        L10Text(copy: team.name, style: .subhead, weight: .bold)
                        L10Text(copy: team.subtitle, style: .footnote, color: CheinColor.textSecondary)
                    }
                    Spacer(minLength: 0)
                    L10Badge(
                        text: (team.applied
                            ? CheinCopy(zh: "已申请", en: "Requested")
                            : CheinCopy(zh: "可申请", en: "Can apply")).text(lang),
                        tone: team.applied ? .warn : .neutral
                    )
                }
                HStack {
                    L10Text(copy: team.members, style: .footnote, color: CheinColor.textSecondary)
                    Spacer(minLength: 0)
                    Color.clear.frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 14)
            .padding(.bottom, 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L10Press())
        .overlay(alignment: .bottomTrailing) {
            Button {
                router.to(CheinLink.to("roam-map"))
            } label: {
                L10Text(copy: CheinCopy(zh: "在地图上看", en: "View on map"), style: .footnote, color: CheinColor.accent)
                    .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L10Press())
            .padding(.trailing, CheinSpace.side)
            .padding(.bottom, 2)
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
    }

    // MARK: v4 本场招募

    @ViewBuilder
    private var recruitPane: some View {
        L10Text(copy: lobbyScope, style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .padding(.bottom, CheinRadius.xs)
        switch phase {
        case "recruit-loading":
            L10Foot(copy: CheinCopy(zh: "正在加载…", en: "Loading…"), align: .center)
                .padding(.top, CheinSpace.side)
            L10Skeleton(rows: 3)
        case "recruit-error":
            Button {
                guard !retrying else { return }
                retrying = true
                Task { @MainActor in
                    if live != nil {
                        await liveLoadLobby()
                    } else {
                        try? await Task.sleep(nanoseconds: 900_000_000)
                        withAnimation(CheinMotion.push) { phase = "recruit" }
                    }
                    retrying = false
                }
            } label: {
                HStack(spacing: CheinRadius.s) {
                    if retrying {
                        ProgressView().tint(CheinColor.destructive)
                    } else {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.destructive)
                    }
                    L10Text(copy: CheinCopy(zh: "加载失败 · 轻点重试", en: "Couldn't load · Tap to retry"), style: .footnote, color: CheinColor.destructive)
                }
                .padding(CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
            }
            .buttonStyle(L10Press())
            .disabled(retrying)
            .accessibilityLabel(Text(CheinCopy(zh: "加载失败，轻点重试", en: "Couldn't load, tap to retry").text(lang)))
        case "recruit-empty":
            L10Foot(copy: CheinCopy(zh: "本场暂无招募中的队伍", en: "No teams recruiting in this session"), align: .center)
                .padding(.top, CheinSpace.sectionTop)
        case "recruit-guest" where live != nil:
            L10Status(
                title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
                detail: CheinCopy(zh: "登录后查看本场招募中的队伍", en: "Sign in to see the teams recruiting in this session"),
                systemImage: "person",
                primary: L10Word.login,
                boxed: true,
                onPrimary: { router.to(CheinLink.to("login")) }
            )
        default:
            VStack(spacing: CheinRadius.s) {
                ForEach(Array(lobby.enumerated()), id: \.element.id) { index, team in
                    lobbyCard(team).l10Settle(index: index)
                }
            }
            .padding(.top, 4)
            L10Foot(copy: CheinCopy(zh: "满员的队伍不列出。申请后队长同意才算加入。", en: "Full teams are not listed. You join once the leader accepts."),
                    align: .center)
                .padding(.top, 2)
        }
    }

    private func lobbyCard(_ team: LobbyTeam) -> some View {
        let badge: CheinCopy = team.joined ? CheinCopy(zh: "已加入", en: "Joined")
            : team.applied ? CheinCopy(zh: "已申请", en: "Requested") : CheinCopy(zh: "可申请", en: "Can apply")
        let go: CheinCopy = team.joined ? CheinCopy(zh: "进入队伍", en: "Open team")
            : team.applied ? CheinCopy(zh: "申请审核中", en: "Under review") : CheinCopy(zh: "申请加入", en: "Request to join")
        return Button { lobbyTapped(team) } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    faceStack(count: team.faceCount)
                    VStack(alignment: .leading, spacing: 2) {
                        L10Text(copy: team.name, style: .subhead, weight: .bold)
                        L10Text(copy: team.subtitle, style: .footnote, color: CheinColor.textSecondary)
                    }
                    Spacer(minLength: 0)
                    L10Badge(text: badge.text(lang), tone: team.joined ? .ok : team.applied ? .warn : .neutral)
                }
                HStack {
                    L10Text(copy: team.members, style: .footnote, color: CheinColor.textSecondary)
                    Spacer(minLength: 0)
                    L10Text(copy: go, style: .footnote, color: CheinColor.accent)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L10Press())
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(Text("\(team.name.text(lang))，\(badge.text(lang))"))
        .accessibilityHint(Text(go.text(lang)))
    }

    /// Prototype `mtLobby` / MP `openLobbyTeam`: joined → 队伍详情; guest → login; applied → toast; else ask to apply.
    private func lobbyTapped(_ team: LobbyTeam) {
        if team.joined && phase != "recruit-guest" {
            enter(MyTeam.lobbyEntry(team.id), state: live == nil && team.id == 31 ? "normal" : "member")
            return
        }
        if phase == "recruit-guest" || (live != nil && live?.isSignedIn == false) {
            router.to(CheinLink.to("login"))
            return
        }
        if team.applied {
            session.feel(.light)
            session.say(CheinCopy(zh: "申请审核中", en: "Application under review"), lang)
            return
        }
        session.feel(.light)
        dialog = .apply(team.id)
    }

    /// Prototype `faces(n)`: the first min(3, n) `B.AV` avatars in a 46 pt box — one 46 pt face, or 30 pt faces
    /// at (0,0) (16,8) (6,16) with a 2 pt card-coloured ring.
    private func faceStack(count: Int) -> some View {
        let shown: Int = min(3, max(count, 1))
        let box: CGFloat = CheinSpace.hit + CheinRadius.xs / 4
        let small: CGFloat = CheinSpace.titleToContent + CheinRadius.xs * 0.75
        let size: CGFloat = shown > 1 ? small : box
        let xs: [CGFloat] = [0, CheinRadius.m, CheinRadius.xs * 0.75]
        let ys: [CGFloat] = [0, CheinRadius.xs, CheinRadius.m]
        return ZStack(alignment: .topLeading) {
            ForEach(0..<shown, id: \.self) { index in
                CheinPicture(L10Faces.all[index])
                    .frame(width: size, height: size)
                    .background(CheinColor.secondaryFill)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(CheinColor.surface, lineWidth: CheinRadius.xs / 4))
                    .offset(x: xs[index], y: ys[index])
            }
        }
        .frame(width: box, height: box, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    private func open(_ row: MyTeam, group: String) {
        switch row.kind {
        case .nearby:
            router.to(CheinLink.to("roam-map"))
        case .withdraw:
            router.to(CheinLink.to("team-detail"), state: "visitor")
        case .enter:
            enter(row, state: group == "lead" ? "normal" : "member")
        }
    }

    private func enter(_ row: MyTeam, state: String) {
        if live != nil {
            router.to(CheinLink.to("team-detail"), state: state, params: ["teamId": String(row.id)])
        } else {
            router.to(CheinLink.to("team-detail"), state: state)
        }
    }

    private func act(_ row: MyTeam, group: String) {
        switch row.kind {
        case .enter:
            enter(row, state: group == "lead" || (live == nil && row.id == 31) ? "normal" : "member")
        case .nearby:
            switchTab(1)
        case .withdraw:
            dialog = .withdraw(row.id)
        }
    }

    @ViewBuilder
    private func dialogView(_ kind: MyDialog) -> some View {
        switch kind {
        case .withdraw(let id):
            L10Dialog(
                title: CheinCopy(zh: "撤回申请？", en: "Withdraw request?"),
                message: CheinCopy(zh: "撤回后可以重新申请。", en: "You can apply again after withdrawing."),
                confirm: CheinCopy(zh: "撤回", en: "Withdraw"),
                cancel: CheinCopy(zh: "不撤回", en: "Don't withdraw"),
                danger: true,
                onConfirm: {
                    dialog = nil
                    if live != nil {
                        Task { @MainActor in await liveWithdraw(id) }
                        return
                    }
                    session.say(CheinCopy(zh: "已撤回申请", en: "Application withdrawn"), lang)
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 350_000_000)
                        withAnimation(CheinMotion.push) {
                            if let index = groups.firstIndex(where: { $0.id == "wait" }) {
                                groups[index].rows.removeAll { $0.id == id }
                            }
                        }
                    }
                },
                onCancel: { dialog = nil }
            )
        case .apply(let id):
            L10Dialog(
                title: CheinCopy(zh: "申请加入这支队伍？", en: "Request to join this team?"),
                message: CheinCopy(zh: "队长同意后会通知你。", en: "We'll notify you once the captain agrees."),
                confirm: CheinCopy(zh: "申请", en: "Apply"),
                onConfirm: {
                    dialog = nil
                    if live != nil {
                        Task { @MainActor in await liveApply(id) }
                        return
                    }
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 350_000_000)
                        withAnimation(CheinMotion.pop) {
                            if let index = nearby.firstIndex(where: { $0.id == id }) {
                                nearby[index].applied = true
                            }
                            if let index = lobby.firstIndex(where: { $0.id == id }) {
                                lobby[index].applied = true
                            }
                        }
                    }
                    session.feel(.success)
                    session.say(CheinCopy(zh: "已申请 · 队长同意后会通知你", en: "Requested · We'll notify you once the captain approves"), lang)
                },
                onCancel: { dialog = nil }
            )
        case .location:
            L10Dialog(
                title: CheinCopy(zh: "允许城瘾使用你的位置？", en: "Allow Chein to use your location?"),
                message: CheinCopy(zh: "用于查找附近招募中的队伍", en: "Used to find nearby teams that are recruiting"),
                confirm: CheinCopy(zh: "允许", en: "Allow"),
                onConfirm: {
                    dialog = nil
                    if live != nil {
                        Task { @MainActor in await liveLoadNearby() }
                        return
                    }
                    session.feel(.success)
                    withAnimation(CheinMotion.push) { phase = "nearby" }
                },
                onCancel: { dialog = nil }
            )
        }
    }
}

private struct MyTeam: Identifiable, Equatable {
    enum Kind { case enter, withdraw, nearby }
    let id: Int
    let name: CheinCopy
    let subtitle: CheinCopy
    let badge: CheinCopy
    let tone: L10Badge.Tone
    let members: CheinCopy
    var pending: CheinCopy?
    var action: CheinCopy?
    var actionPrimary = false
    var kind: Kind
    var faceCount: Int

    static func live(_ row: L10TeamRowData) -> MyTeam {
        let name = CheinCopy(zh: row.title, en: row.title)
        let subtitle = CheinCopy(zh: row.subtitle, en: row.subtitle)
        let members: CheinCopy = L10LiveCopy.teamed(joined: row.joinedCount, max: row.maxMembers)
        let faces: Int = max(1, row.joinedCount ?? 1)
        switch row.group {
        case .lead:
            var pending: CheinCopy? = nil
            if row.applicantsUnread {
                pending = CheinCopy(zh: "申请数没读到", en: "Requests not loaded")
            } else if let count = row.pendingApplicants, count > 0 {
                pending = CheinCopy(zh: "\(count) 条入队申请", en: "\(count) join requests")
            }
            return MyTeam(id: row.id, name: name, subtitle: subtitle, badge: CheinCopy(zh: "队长", en: "Captain"), tone: .lead,
                          members: members, pending: pending, action: CheinCopy(zh: "进入队伍", en: "Open team"),
                          actionPrimary: true, kind: .enter, faceCount: faces)
        case .ok:
            return MyTeam(id: row.id, name: name, subtitle: subtitle, badge: CheinCopy(zh: "已通过", en: "Approved"), tone: .ok,
                          members: members, action: CheinCopy(zh: "进入队伍", en: "Open team"),
                          actionPrimary: true, kind: .enter, faceCount: faces)
        case .wait:
            return MyTeam(id: row.id, name: name, subtitle: subtitle, badge: CheinCopy(zh: "审核中", en: "Under review"), tone: .warn,
                          members: members, action: CheinCopy(zh: "撤回申请", en: "Withdraw request"),
                          kind: .withdraw, faceCount: faces)
        case .bad:
            return MyTeam(id: row.id, name: name,
                          subtitle: row.subtitle.isEmpty ? CheinCopy(zh: "不能再申请这支队伍", en: "You can't apply to this team again") : subtitle,
                          badge: CheinCopy(zh: "未通过", en: "Not approved"), tone: .danger,
                          members: members, action: CheinCopy(zh: "看附近队伍", en: "See nearby teams"),
                          kind: .nearby, faceCount: faces)
        }
    }
}

extension MyTeam {
    /// A 本场招募 row opened as one of the viewer's teams (only the id is used).
    static func lobbyEntry(_ id: Int) -> MyTeam {
        MyTeam(id: id, name: CheinCopy(zh: "", en: ""), subtitle: CheinCopy(zh: "", en: ""), badge: CheinCopy(zh: "", en: ""),
               tone: .ok, members: CheinCopy(zh: "", en: ""), kind: .enter, faceCount: 1)
    }
}

/// v4 本场招募 row.
private struct LobbyTeam: Identifiable {
    let id: Int
    let name: CheinCopy
    let subtitle: CheinCopy
    let members: CheinCopy
    var joined: Bool
    var applied = false
    var faceCount: Int

    init(id: Int, name: CheinCopy, subtitle: CheinCopy, members: CheinCopy, joined: Bool, faceCount: Int) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.members = members
        self.joined = joined
        self.faceCount = faceCount
    }

    init(live row: L10LobbyTeamData) {
        id = row.id
        name = CheinCopy(zh: row.title.isEmpty ? "玩家队伍" : row.title, en: row.title.isEmpty ? "Player team" : row.title)
        let leader = row.leaderName.isEmpty ? "玩家" : row.leaderName
        if let start = row.startText {
            subtitle = CheinCopy(zh: "队长 \(leader) · \(start) 出发", en: "Leader \(row.leaderName.isEmpty ? "Player" : row.leaderName) · starts \(start)")
        } else {
            subtitle = CheinCopy(zh: "队长 \(leader)", en: "Leader \(row.leaderName.isEmpty ? "Player" : row.leaderName)")
        }
        members = L10LiveCopy.teamed(joined: row.joinedCount, max: row.maxMembers)
        joined = row.joined
        faceCount = max(1, row.joinedCount ?? 1)
    }

    static func sample(guest: Bool) -> [LobbyTeam] {
        [
            LobbyTeam(id: 31, name: CheinCopy(zh: "探索者的队伍", en: "Explorer's team"),
                      subtitle: CheinCopy(zh: "队长 探索者 · 19:30 出发", en: "Leader Explorer · starts 19:30"),
                      members: CheinCopy(zh: "已组 2/4", en: "Teamed 2/4"), joined: !guest, faceCount: 2),
            LobbyTeam(id: 41, name: CheinCopy(zh: "霓虹一队", en: "Neon Team 1"),
                      subtitle: CheinCopy(zh: "队长 小鹿 · 19:30 出发", en: "Leader Xiao Lu · starts 19:30"),
                      members: CheinCopy(zh: "已组 3/4", en: "Teamed 3/4"), joined: false, faceCount: 3),
            LobbyTeam(id: 42, name: CheinCopy(zh: "老码头寻宝团", en: "Old Dock treasure hunt group"),
                      subtitle: CheinCopy(zh: "队长 Momo · 19:40 出发", en: "Leader Momo · starts 19:40"),
                      members: CheinCopy(zh: "已组 1/4", en: "Teamed 1/4"), joined: false, faceCount: 1)
        ]
    }
}

private struct TeamGroup: Identifiable {
    let id: String
    let title: CheinCopy
    var rows: [MyTeam]

    static var emptyGroups: [TeamGroup] { live([]) }

    /// Live rows in the mini-program grouping; every group is kept (empty ones draw nothing).
    static func live(_ rows: [L10TeamRowData]) -> [TeamGroup] {
        let kinds: [L10TeamGroupKind] = [.lead, .ok, .wait, .bad]
        return kinds.map { kind in
            let picked: [L10TeamRowData] = rows.filter { $0.group == kind }
            return TeamGroup(id: kind.rawValue, title: groupTitle(kind), rows: picked.map { MyTeam.live($0) })
        }
    }

    static func groupTitle(_ kind: L10TeamGroupKind) -> CheinCopy {
        switch kind {
        case .lead: return CheinCopy(zh: "我带的队", en: "Teams I lead")
        case .ok: return CheinCopy(zh: "已通过", en: "Approved")
        case .wait: return CheinCopy(zh: "审核中", en: "Under review")
        case .bad: return CheinCopy(zh: "未通过", en: "Not approved")
        }
    }

    static let sample: [TeamGroup] = [
        TeamGroup(id: "lead", title: CheinCopy(zh: "我带的队", en: "Teams I lead"), rows: [
            MyTeam(
                id: 31,
                name: CheinCopy(zh: "探索者的队伍", en: "Explorer's team"),
                subtitle: CheinCopy(zh: "12月13日 19:30 开始", en: "Starts Dec 13 19:30"),
                badge: CheinCopy(zh: "队长", en: "Captain"),
                tone: .lead,
                members: CheinCopy(zh: "已组 2/4", en: "Teamed 2/4"),
                pending: CheinCopy(zh: "2 条入队申请", en: "2 join requests"),
                action: CheinCopy(zh: "进入队伍", en: "Open team"),
                actionPrimary: true,
                kind: .enter,
                faceCount: 2
            )
        ]),
        TeamGroup(id: "ok", title: CheinCopy(zh: "已通过", en: "Approved"), rows: [
            MyTeam(
                id: 32,
                name: CheinCopy(zh: "一起出发的玩家队伍", en: "The team of players setting out together"),
                subtitle: CheinCopy(zh: "10/20 10:00 开始", en: "Starts Oct 20 10:00"),
                badge: CheinCopy(zh: "已通过", en: "Approved"),
                tone: .ok,
                members: CheinCopy(zh: "已组 2/4", en: "Teamed 2/4"),
                action: CheinCopy(zh: "进入队伍", en: "Open team"),
                actionPrimary: true,
                kind: .enter,
                faceCount: 2
            )
        ]),
        TeamGroup(id: "wait", title: CheinCopy(zh: "审核中", en: "Under review"), rows: [
            MyTeam(
                id: 33,
                name: CheinCopy(zh: "夜航小分队", en: "Night Flight Squad"),
                subtitle: CheinCopy(zh: "苏州河夜航", en: "Suzhou Creek night cruise"),
                badge: CheinCopy(zh: "审核中", en: "Under review"),
                tone: .warn,
                members: CheinCopy(zh: "已组 3/4", en: "Teamed 3/4"),
                action: CheinCopy(zh: "撤回申请", en: "Withdraw request"),
                kind: .withdraw,
                faceCount: 3
            )
        ]),
        TeamGroup(id: "bad", title: CheinCopy(zh: "未通过", en: "Not approved"), rows: [
            MyTeam(
                id: 34,
                name: CheinCopy(zh: "江边慢慢走", en: "Walk slowly by the river"),
                subtitle: CheinCopy(zh: "不能再申请这支队伍", en: "You can't apply to this team again"),
                badge: CheinCopy(zh: "未通过", en: "Not approved"),
                tone: .danger,
                members: CheinCopy(zh: "已组 4/4", en: "Teamed 4/4"),
                action: CheinCopy(zh: "看附近队伍", en: "See nearby teams"),
                kind: .nearby,
                faceCount: 4
            )
        ])
    ]
}

private struct NearbyTeam: Identifiable {
    let id: Int
    let name: CheinCopy
    let subtitle: CheinCopy
    let members: CheinCopy
    var applied = false
    var canApply = true
    var faceCount = 2

    init(id: Int, name: CheinCopy, subtitle: CheinCopy, members: CheinCopy, applied: Bool = false) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.members = members
        self.applied = applied
    }

    init(live row: L10NearbyTeamData) {
        id = row.id
        name = CheinCopy(zh: row.title, en: row.title)
        subtitle = row.leaderName.isEmpty
            ? CheinCopy(zh: "队长", en: "Captain")
            : CheinCopy(zh: "队长 \(row.leaderName)", en: "Captain \(row.leaderName)")
        let count: CheinCopy = L10LiveCopy.teamed(joined: row.joinedCount, max: row.maxMembers)
        if let distance = L10LiveCopy.distance(row.distanceMeters) {
            members = CheinCopy(zh: "\(count.zh) · \(distance)", en: "\(count.en) · \(distance)")
        } else {
            members = count
        }
        applied = row.applied
        canApply = row.canApply
        faceCount = max(1, row.joinedCount ?? 2)
    }

    static let sample: [NearbyTeam] = [
        NearbyTeam(
            id: 41,
            name: CheinCopy(zh: "霓虹一队", en: "Neon Team 1"),
            subtitle: CheinCopy(zh: "队长 小鹿", en: "Captain Xiao Lu"),
            members: CheinCopy(zh: "已组 2/4 · 1.2 km", en: "Teamed 2/4 · 1.2 km")
        ),
        NearbyTeam(
            id: 42,
            name: CheinCopy(zh: "老码头寻宝团", en: "Old Dock treasure hunt group"),
            subtitle: CheinCopy(zh: "队长 Momo", en: "Captain Momo"),
            members: CheinCopy(zh: "已组 3/5 · 2.6 km", en: "Teamed 3/5 · 2.6 km")
        )
    ]
}

private enum MyDialog: Identifiable {
    case withdraw(Int)
    case apply(Int)
    case location
    var id: String {
        switch self {
        case .withdraw(let value): "withdraw-\(value)"
        case .apply(let value): "apply-\(value)"
        case .location: "location"
        }
    }
}
