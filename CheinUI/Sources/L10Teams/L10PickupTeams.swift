import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(CoreImage)
import CoreImage
import CoreImage.CIFilterBuiltins
#endif
#if canImport(VisionKit) && os(iOS)
import VisionKit
#endif

// MARK: - pickup-teams (找队友) — proto zz-bets-clubs/pickup.js · reference parity-ref-1220/all/pickup-teams.jpg
//
// Open teams of 2–4 on one game session; join / leave; the team dissolves when the game ends. Live: the account's
// nearby recruiting teams (`L10TeamsData.nearbyTeams`), apply (`applyToNearbyTeam`), join by code (`lookUpInvite` +
// `joinTeam`) and 发起一队 through the existing team-create page. The review host shows the prototype fixtures.

struct L10PickupTeam: Identifiable, Equatable {
    let id: Int
    var name: CheinCopy
    var lead: CheinCopy
    var leadFace: String?
    var size: Int
    var have: Int
    var tags: [CheinCopy]
    /// Nil when the server does not say (live): the badge is then hidden, never guessed.
    var verified: Bool?
    var applied = false
    var canApply = true
    var distance: String?

    var full: Bool { have >= size }
}

enum L10PickupFixture {
    static let game = (title: CheinCopy(zh: "外滩夜行档案", en: "Bund Night Files"),
                       sub: CheinCopy(zh: "城市定向 · 5 站 · 12月20日 19:30 场", en: "City orienteering · 5 stops · Dec 20, 19:30"),
                       cover: "fe-night.jpg")

    static let teams: [L10PickupTeam] = [
        L10PickupTeam(id: 1, name: CheinCopy(zh: "慢慢走拍照队", en: "Slow photo walk"), lead: CheinCopy(zh: "小鹿", en: "Xiaolu"),
                      leadFace: L10Faces.all[1], size: 4, have: 2,
                      tags: [CheinCopy(zh: "新手友好", en: "Beginner friendly"), CheinCopy(zh: "拍照党", en: "Photo lovers")], verified: true),
        L10PickupTeam(id: 2, name: CheinCopy(zh: "冲榜小分队", en: "Leaderboard squad"), lead: CheinCopy(zh: "Leo", en: "Leo"),
                      leadFace: L10Faces.all[2], size: 4, have: 3,
                      tags: [CheinCopy(zh: "想冲排名", en: "Going for rank")], verified: true),
        L10PickupTeam(id: 3, name: CheinCopy(zh: "下班顺路组", en: "After-work crew"), lead: CheinCopy(zh: "豆豆", en: "Doudou"),
                      leadFace: L10Faces.all[0], size: 3, have: 2,
                      tags: [CheinCopy(zh: "慢慢走", en: "Easy pace")], verified: false),
        L10PickupTeam(id: 4, name: CheinCopy(zh: "老码头集合", en: "Old Dock meetup"), lead: CheinCopy(zh: "Momo", en: "Momo"),
                      leadFace: L10Faces.all[1], size: 4, have: 4, tags: [], verified: true)
    ]

    static let mates: [String] = ["小鹿", "阿哲", "林夏"]
}

private enum L10PickupSheet: String, Identifiable {
    case create, code, safety, share
    var id: String { rawValue }
}

struct PickupTeamsView: View {
    let state: String
    var live: L10TeamsData?
    /// The app hosts this page (a provider may still be missing): never fixtures.
    var hosted = false

    @EnvironmentObject private var session: L10Session
    @Environment(\.l10Router) private var router
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPushedPage) private var pushed

    @State private var shown = ""
    @State private var liveTeams: [L10PickupTeam] = []
    @State private var sheet: L10PickupSheet?
    @State private var verifyAsked = false
    @State private var leaveAsked = false
    @State private var busyTeam: Int?

    private var current: String { shown.isEmpty ? state : shown }
    private var sample: Bool { live == nil && !hosted }
    private var mine: Bool { current == "joined" || current == "leader" }

    var body: some View {
        page
            .background(CheinPaper.ground.ignoresSafeArea())
            .navigationTitle(CheinCopy(zh: "找队友", en: "Find teammates").text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.large)
            #endif
            .toolbar {
                if !pushed && CheinRoute.hasExit {
                    ToolbarItem(placement: .topBarLeading) { CheinBackButton { router.back() } }
                }
                if !["ended", "no-ticket", "unavailable"].contains(current) {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { sheet = .code } label: {
                            Image(systemName: "qrcode")
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink)
                        }
                        .accessibilityLabel(Text(CheinCopy(zh: "输入加入码", en: "Enter join code").text(lang)))
                    }
                }
            }
            .task { await load() }
            .refreshable { await load() }
            .sheet(item: $sheet) { item in sheetBody(item).environmentObject(session) }
            .alert(CheinCopy(zh: "先完成实名认证", en: "Verify your ID first").text(lang), isPresented: $verifyAsked) {
                Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
                Button(CheinCopy(zh: "去认证", en: "Verify").text(lang)) { router.to("verify") }
            } message: {
                Text(CheinCopy(zh: "加入陌生人的队伍前，需要完成一次认证。", en: "Verify once before joining a stranger's team.").text(lang))
            }
            .alert(leaveTitle.text(lang), isPresented: $leaveAsked) {
                Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
                Button(current == "leader" ? CheinCopy(zh: "解散", en: "Disband").text(lang) : CheinCopy(zh: "退出", en: "Leave").text(lang), role: .destructive) {
                    let lead = current == "leader"
                    shown = "normal"
                    session.say(lead ? CheinCopy(zh: "队伍已解散 · 队员已收到通知", en: "Team disbanded · members notified")
                                     : CheinCopy(zh: "已退出队伍", en: "You left the team"), lang)
                }
            } message: {
                Text(current == "leader"
                     ? CheinCopy(zh: "队员会收到通知，大家的票都仍然有效。", en: "Members are notified; everyone's tickets stay valid.").text(lang)
                     : CheinCopy(zh: "退队不会同步退票，你的票仍然有效。", en: "Leaving doesn't refund your ticket; it stays valid.").text(lang))
            }
    }

    private var leaveTitle: CheinCopy {
        current == "leader" ? CheinCopy(zh: "解散这支队伍？", en: "Disband this team?") : CheinCopy(zh: "退出这支队伍？", en: "Leave this team?")
    }

    // MARK: data

    private func load() async {
        guard !sample else { return }
        guard let live else {
            shown = "unavailable"
            return
        }
        guard live.isSignedIn else {
            shown = "signed-out"
            return
        }
        if liveTeams.isEmpty { shown = "loading" }
        switch await live.nearbyTeams() {
        case .loaded(let rows):
            liveTeams = rows.map(Self.team)
            shown = liveTeams.contains(where: { !$0.full }) ? "normal" : "all-full"
        case .empty:
            liveTeams = []
            shown = "empty"
        case .failed(let message):
            shown = message == L10TeamsDataMessage.locationNeeded ? "no-area" : "error"
        case .loading:
            shown = "loading"
        }
    }

    private static func team(_ row: L10NearbyTeamData) -> L10PickupTeam {
        let size = row.maxMembers ?? L10TeamLimits.maxMembers
        return L10PickupTeam(
            id: row.id,
            name: CheinCopy(zh: row.title, en: row.title),
            lead: CheinCopy(zh: row.leaderName, en: row.leaderName),
            leadFace: nil,
            size: size,
            have: row.joinedCount ?? 0,
            tags: [],
            verified: nil,
            applied: row.applied,
            canApply: row.canApply,
            distance: L10LiveCopy.distance(row.distanceMeters)
        )
    }

    private var teams: [L10PickupTeam] {
        if !sample { return liveTeams }
        if current == "all-full" { return L10PickupFixture.teams.map { team in var full = team; full.have = team.size; return full } }
        return L10PickupFixture.teams
    }

    // MARK: layout

    @ViewBuilder private var page: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                switch current {
                case "unavailable":
                    CheinUnavailable()
                case "loading":
                    L10PickupSkeleton()
                case "signed-out":
                    stateBox(symbol: "person.crop.circle", CheinCopy(zh: "登录后找队友", en: "Log in to find teammates"), nil,
                          action: CheinCopy(zh: "登录", en: "Log in")) { router.to("login") }
                case "error":
                    stateBox(symbol: "exclamationmark.triangle", CheinCopy(zh: "队伍没能加载", en: "Couldn't load teams"), nil,
                          action: CheinCopy(zh: "重试", en: "Retry")) { Task { await load() } }
                case "no-area":
                    stateBox(symbol: "location", CheinCopy(zh: "先开始漫游", en: "Start a roam first"),
                          CheinCopy(zh: "附近的公开队伍按你的漫游区域查找", en: "Open teams are found around your roam area"),
                          action: CheinCopy(zh: "去漫游", en: "Go roam")) { router.to("roam") }
                case "no-ticket":
                    if sample { game }
                    stateBox(symbol: "ticket", CheinCopy(zh: "先报名这一场", en: "Sign up for this session first"),
                          CheinCopy(zh: "持本场票才能找队友", en: "Hold a ticket for this session to find teammates"),
                          action: CheinCopy(zh: "去报名", en: "Sign up")) {
                        router.to("topic-detail", state: "club-session", params: ["via": "session"])
                    }
                case "ended":
                    ended
                default:
                    open
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private func stateBox(symbol: String, _ title: CheinCopy, _ detail: CheinCopy?, action: CheinCopy?, run: (() -> Void)?) -> some View {
        CheinPaperUnavailable(symbol: symbol, title: title.text(lang), detail: detail?.text(lang),
                              actionTitle: action?.text(lang), action: run)
    }

    private var game: some View {
        Button { router.to("topic-detail", state: "club-session", params: ["via": "session"]) } label: {
            HStack(spacing: 14) {
                CheinPicture(L10PickupFixture.game.cover)
                    .frame(width: 52, height: 52)
                    .clipShape(CheinRadius.continuous(14))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10PickupFixture.game.title.text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinPaper.ink)
                    Text(L10PickupFixture.game.sub.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, 14)
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinPressStyle(.card))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 4)
    }

    @ViewBuilder private var open: some View {
        if sample { game }
        if mine { mineCard }
        if current == "unverified" { unverifiedBanner }
        let free = teams.filter { !$0.full }.count
        L10PickupHeader(title: CheinCopy(zh: "公开队伍", en: "Open teams"),
                        trailing: CheinCopy(zh: "\(free) 支有空位", en: "\(free) with spots"))
        if teams.isEmpty {
            stateBox(symbol: "person.3", CheinCopy(zh: "附近还没有公开队伍", en: "No open teams nearby yet"),
                  CheinCopy(zh: "可以自己发起一队", en: "Start one yourself"), action: nil, run: nil)
        }
        VStack(spacing: CheinRadius.s) {
            ForEach(teams) { team in teamCard(team) }
        }
        .padding(.horizontal, CheinSpace.side)
        if current == "all-full" {
            note("person.2", CheinCopy(zh: "暂无空位，可以自己发起一队", en: "No spots left — start a team"))
        }
        if !mine {
            Button { createTeam() } label: {
                Label(CheinCopy(zh: "发起一队", en: "Start a team").text(lang), systemImage: "plus")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinPaper.raised, in: Capsule())
            }
            .buttonStyle(CheinPressStyle(.pill))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 14)
        }
        VStack(spacing: 0) {
            CheinPaperRow(CheinCopy(zh: "安全提示", en: "Safety").text(lang), action: { sheet = .safety }) {
                CheinPaperLeadIcon("lock.fill", tint: CheinPaper.ink)
            }
        }
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 28)
    }

    private func note(_ symbol: String, _ copy: CheinCopy) -> some View {
        Label(copy.text(lang), systemImage: symbol)
            .font(.chein(.footnote))
            .foregroundStyle(CheinPaper.ink3)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
    }

    private var unverifiedBanner: some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            Image(systemName: "lock.fill")
                .font(.chein(.body))
                .foregroundStyle(CheinPaper.ink)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(CheinCopy(zh: "实名认证后可加入公开队伍", en: "Verify your ID to join open teams").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                Text(CheinCopy(zh: "好友用加入码组队无需认证", en: "Friends with a code skip verification").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 14)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }

    private func teamCard(_ team: L10PickupTeam) -> some View {
        let inIt = current == "joined" && team.id == 1
        return VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack {
                Text(team.name.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                    .opacity(team.full ? 0.55 : 1)
                Spacer(minLength: 8)
                Text(verbatim: "\(team.have)/\(team.size)")
                    .font(.chein(.body, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink3)
            }
            Button { router.to("friend-profile", params: ["name": team.lead.zh]) } label: {
                HStack(spacing: 6) {
                    L10Avatar(name: team.lead.text(lang), diameter: 20, picture: team.leadFace)
                    Text(CheinCopy(zh: "队长 \(team.lead.zh)", en: "Lead \(team.lead.en)").text(lang))
                    if team.verified == true { verifiedBadge }
                    let line = ([team.distance].compactMap { $0 } + team.tags.map { $0.text(lang) }).joined(separator: " · ")
                    if !line.isEmpty {
                        Text(verbatim: "· \(line)").lineLimit(1)
                    }
                }
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink3)
                .frame(minHeight: 24)
                .contentShape(Rectangle())
            }
            .buttonStyle(L10Press())
            HStack(spacing: 10) {
                seats(have: team.have, size: team.size, me: false)
                    .opacity(team.full ? 0.55 : 1)
                Spacer(minLength: 8)
                if inIt {
                    CheinPaperDot(CheinCopy(zh: "你在这一队", en: "You're in").text(lang), color: CheinPaper.jade)
                } else if team.applied {
                    CheinPaperDot(CheinCopy(zh: "审核中", en: "Pending").text(lang), color: CheinPaper.warn)
                } else if team.full {
                    CheinPaperDot(CheinCopy(zh: "已满", en: "Full").text(lang), color: CheinPaper.ink3)
                } else {
                    Button { join(team) } label: {
                        Group {
                            if busyTeam == team.id {
                                ProgressView().tint(CheinPaper.onPrimary)
                            } else {
                                Text(CheinCopy(zh: "加入", en: "Join").text(lang))
                            }
                        }
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinPaper.onPrimary)
                        .padding(.horizontal, 22)
                        .frame(minHeight: 36)
                        .background(CheinPaper.primary, in: Capsule())
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(CheinPressStyle(.pill))
                    .disabled(busyTeam != nil || (!sample && !team.canApply))
                    .accessibilityLabel(Text(CheinCopy(zh: "加入\(team.name.zh)", en: "Join \(team.name.en)").text(lang)))
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
    }

    private var verifiedBadge: some View {
        HStack(spacing: 2) {
            Image(systemName: "checkmark").font(.chein(.caption, weight: .bold))
            Text(CheinCopy(zh: "已实名", en: "Verified").text(lang)).font(.chein(.caption, weight: .semibold))
        }
        .foregroundStyle(CheinPaper.jade)
    }

    private func seats(have: Int, size: Int, me: Bool) -> some View {
        HStack(spacing: 6) {
            ForEach(0..<max(size, 1), id: \.self) { index in
                if index < have {
                    L10Avatar(name: "", diameter: 36, picture: sample ? L10Faces.all[index % L10Faces.all.count] : nil)
                } else if index == have && me {
                    L10Avatar(name: "", diameter: 36, picture: L10Faces.me)
                        .overlay(Circle().strokeBorder(CheinPaper.accent, lineWidth: 2).padding(-3))
                } else {
                    Circle()
                        .strokeBorder(CheinPaper.ink3.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                        .frame(width: 36, height: 36)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "\(have)/\(size) 人", en: "\(have) of \(size)").text(lang)))
    }

    private var mineCard: some View {
        let lead = current == "leader"
        let team = lead
            ? L10PickupTeam(id: 0, name: CheinCopy(zh: "探索者的队", en: "Explorer's team"), lead: CheinCopy(zh: "探索者", en: "Explorer"),
                            leadFace: L10Faces.me, size: 4, have: 1, tags: [], verified: true)
            : L10PickupFixture.teams[0]
        return VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack {
                Text(team.name.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                Spacer(minLength: 8)
                CheinPaperDot(lead ? CheinCopy(zh: "你是队长", en: "You lead").text(lang) : CheinCopy(zh: "已加入", en: "Joined").text(lang), color: CheinPaper.jade)
            }
            seats(have: team.have, size: team.size, me: !lead)
            Text(lead
                 ? CheinCopy(zh: "1/\(team.size) · 还差 \(team.size - 1) 人 · 公开招募", en: "1/\(team.size) · \(team.size - 1) to go · open").text(lang)
                 : CheinCopy(zh: "\(team.have + 1)/\(team.size) · 队长 \(team.lead.zh)", en: "\(team.have + 1)/\(team.size) · lead \(team.lead.en)").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink3)
            HStack(spacing: 8) {
                smallAction(CheinCopy(zh: "队伍群聊", en: "Team chat")) { router.to("channel-chat", params: ["name": team.name.zh]) }
                smallAction(CheinCopy(zh: "加入码", en: "Join code")) { sheet = .share }
                smallAction(lead ? CheinCopy(zh: "解散", en: "Disband") : CheinCopy(zh: "退出", en: "Leave"), danger: true) { leaveAsked = true }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinPaper.jade.opacity(0.35), lineWidth: 1))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    private func smallAction(_ title: CheinCopy, danger: Bool = false, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(title.text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(danger ? CheinPaper.danger : CheinPaper.ink)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(CheinPaper.raised, in: Capsule())
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(CheinPressStyle(.pill))
    }

    // MARK: ended

    @ViewBuilder private var ended: some View {
        if sample { game }
        stateBox(symbol: "person.3", CheinCopy(zh: "队伍已解散", en: "Team disbanded"),
              CheinCopy(zh: "本场结束，群聊已关闭", en: "Session over · group chat closed"), action: nil, run: nil)
        HStack(alignment: .top, spacing: 0) {
            stat("4/4", CheinCopy(zh: "一起完成", en: "Finished together"))
            stat("3.2", CheinCopy(zh: "距离", en: "Distance"), unit: "km")
            stat("1:46", CheinCopy(zh: "用时", en: "Time"))
        }
        .padding(.horizontal, CheinSpace.side)
        L10PickupHeader(title: CheinCopy(zh: "这次的队友", en: "This time's teammates"), trailing: nil)
        VStack(spacing: 0) {
            ForEach(Array(L10PickupFixture.mates.enumerated()), id: \.offset) { index, name in
                HStack(spacing: 14) {
                    Button { router.to("friend-profile", params: ["name": name]) } label: {
                        HStack(spacing: 14) {
                            L10Avatar(name: name, diameter: 44, picture: L10Faces.all[index])
                            Text(verbatim: name).font(.chein(.body, weight: .medium)).foregroundStyle(CheinPaper.ink)
                            verifiedBadge
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L10Press())
                    Button {
                        session.say(CheinCopy(zh: "已向 \(name) 发出好友申请", en: "Friend request sent to \(name)"), lang)
                    } label: {
                        Text(CheinCopy(zh: "加好友", en: "Add friend").text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 34)
                            .background(CheinPaper.raised, in: Capsule())
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(CheinPressStyle(.pill))
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: 64)
                .overlay(alignment: .top) { if index > 0 { CheinPaperHairline(inset: 74) } }
            }
        }
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        VStack(spacing: 0) {
            CheinPaperRow(CheinCopy(zh: "举报队友", en: "Report a teammate").text(lang), action: { router.to("report") }) {
                CheinPaperLeadIcon("exclamationmark.triangle", tint: CheinPaper.ink)
            }
        }
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        CheinButton(CheinCopy(zh: "看下一场", en: "See the next event").text(lang)) { router.to("club-calendar") }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 14)
    }

    private func stat(_ value: String, _ label: CheinCopy, unit: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(verbatim: value).font(.cheinNumber(28, relativeTo: .title)).monospacedDigit().foregroundStyle(CheinPaper.ink)
                if let unit { Text(verbatim: unit).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinPaper.ink2) }
            }
            Text(label.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinPaper.ink2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: actions

    private func join(_ team: L10PickupTeam) {
        if sample {
            if current == "unverified" {
                verifyAsked = true
            } else if mine {
                session.say(CheinCopy(zh: "你已经在一支队伍里了", en: "You're already on a team"), lang)
            } else {
                shown = "joined"
                session.feel(.success)
                session.say(CheinCopy(zh: "已加入队伍", en: "Joined the team"), lang)
            }
            return
        }
        guard let live else { return }
        busyTeam = team.id
        Task { @MainActor in
            let result = await live.applyToNearbyTeam(id: team.id)
            busyTeam = nil
            switch result {
            case .done:
                session.feel(.success)
                session.say(CheinCopy(zh: "已申请 · 等队长通过", en: "Applied · waiting for the lead"), lang)
                await load()
            case .rejected(let message):
                session.say(message ?? CheinCopy(zh: "没能加入这支队伍", en: "Couldn't join this team").text(lang))
            case .signedOut:
                shown = "signed-out"
            case .notSent, .unknown:
                session.say(CheinCopy(zh: "网络开小差了，请重试", en: "Network hiccup, try again"), lang)
            }
        }
    }

    private func createTeam() {
        if sample {
            sheet = .create
        } else {
            router.to("team-create")
        }
    }

    @ViewBuilder private func sheetBody(_ item: L10PickupSheet) -> some View {
        switch item {
        case .create:
            L10PickupCreateSheet { sheet = nil } onCreate: {
                sheet = nil
                shown = "leader"
                session.feel(.success)
                session.say(CheinCopy(zh: "队伍已发起 · 附近持票的玩家能看到", en: "Team started · nearby ticket holders can see it"), lang)
            }
        case .code:
            L10PickupCodeSheet(live: live, onClose: { sheet = nil }) { joinedID in
                sheet = nil
                if let joinedID {
                    router.to("team-detail", state: "member", params: ["teamId": String(joinedID)])
                } else {
                    shown = "joined"
                }
                session.say(CheinCopy(zh: "已加入队伍", en: "Joined the team"), lang)
            }
        case .safety:
            L10PickupSafetySheet { sheet = nil }
        case .share:
            L10PickupShareSheet(code: "7K3Q9M") { sheet = nil }
        }
    }
}

// MARK: - Sheets (system sheets, Close leading)

private struct L10PickupSheetFrame<Content: View>: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    let onClose: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinRadius.s) { content() }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 8)
                    .padding(.bottom, CheinSpace.side)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(CheinPaper.ground.ignoresSafeArea())
            .navigationTitle(title.text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(CheinCopy(zh: "关闭", en: "Close").text(lang), action: onClose)
                        .foregroundStyle(CheinPaper.ink)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinPaper.ground)
    }
}

private struct L10PickupCreateSheet: View {
    @Environment(\.cheinLang) private var lang
    let onClose: () -> Void
    let onCreate: () -> Void
    @State private var size = 4
    @State private var verifiedOnly = true
    @State private var open = true
    @State private var tag = 0
    private static let tags = [CheinCopy(zh: "新手友好", en: "Beginner friendly"), CheinCopy(zh: "慢慢走", en: "Easy pace"),
                        CheinCopy(zh: "拍照党", en: "Photo lovers"), CheinCopy(zh: "想冲排名", en: "Going for rank")]

    var body: some View {
        L10PickupSheetFrame(title: CheinCopy(zh: "发起一队", en: "Start a team"), onClose: onClose) {
            Stepper(value: $size, in: L10TeamLimits.sizes.first!...L10TeamLimits.maxMembers) {
                HStack {
                    Text(CheinCopy(zh: "队伍人数", en: "Team size").text(lang)).foregroundStyle(CheinPaper.ink)
                    Spacer()
                    Text(verbatim: "\(size)").font(.chein(.body, weight: .bold)).monospacedDigit().foregroundStyle(CheinPaper.ink)
                }
                .font(.chein(.body))
            }
            .tint(CheinPaper.accent)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: 58)
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
            VStack(spacing: 0) {
                Toggle(CheinCopy(zh: "只让已认证的人加入", en: "Verified players only").text(lang), isOn: $verifiedOnly)
                    .toggleStyle(.chein)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: 58)
                CheinPaperHairline(inset: CheinSpace.side)
                Toggle(CheinCopy(zh: "公开招募", en: "Open recruiting").text(lang), isOn: $open)
                    .toggleStyle(.chein)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: 58)
            }
            .font(.chein(.body))
            .foregroundStyle(CheinPaper.ink)
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
            L10Wrap {
                ForEach(Array(Self.tags.enumerated()), id: \.offset) { index, item in
                    CheinPaperChip(item.text(lang), isOn: tag == index) { tag = index }
                }
            }
            Text(CheinCopy(zh: "最多 4 人 · 本场结束后自动解散", en: "Up to 4 · ends with the session").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink3)
                .frame(maxWidth: .infinity)
            CheinButton(CheinCopy(zh: "发起", en: "Start").text(lang), haptic: .success, action: onCreate)
        }
    }
}

private struct L10PickupCodeSheet: View {
    @Environment(\.cheinLang) private var lang
    let live: L10TeamsData?
    let onClose: () -> Void
    /// The joined team id (live), or nil for the review host.
    let onJoined: (Int?) -> Void
    @State private var code = ""
    @State private var error: String?
    @State private var busy = false
    @State private var scanning = false

    var body: some View {
        L10PickupSheetFrame(title: CheinCopy(zh: "输入加入码", en: "Enter join code"), onClose: onClose) {
            CheinTextField(CheinCopy(zh: "队长给你的 6 位加入码", en: "6-character code from the lead").text(lang),
                           text: $code, error: error, keyboard: .capitals, submitLabel: .join, onSubmit: submit)
            CheinButton(busy ? CheinCopy(zh: "正在加入…", en: "Joining…").text(lang) : CheinCopy(zh: "加入", en: "Join").text(lang),
                        enabled: !busy && code.trimmingCharacters(in: .whitespaces).count >= 4, action: submit)
            if L10PickupScanner.isReady {
                CheinButton(CheinCopy(zh: "扫队长的二维码", en: "Scan the lead's QR code").text(lang), kind: .secondary, haptic: .light) {
                    scanning = true
                }
            }
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $scanning) {
            NavigationStack {
                L10PickupScannerView { value in
                    scanning = false
                    code = String(value.suffix(6)).uppercased()
                    submit()
                }
                .ignoresSafeArea()
                .navigationTitle(CheinCopy(zh: "扫队长的二维码", en: "Scan the lead's QR code").text(lang))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(CheinCopy(zh: "关闭", en: "Close").text(lang)) { scanning = false }
                    }
                }
            }
        }
        #endif
    }

    private func submit() {
        let value = code.trimmingCharacters(in: .whitespaces).uppercased()
        guard !value.isEmpty, !busy else { return }
        guard let live else {
            onJoined(nil)
            return
        }
        busy = true
        error = nil
        Task { @MainActor in
            defer { busy = false }
            switch await live.lookUpInvite(code: value) {
            case .found(let preview):
                switch await live.joinTeam(teamID: preview.teamID, code: preview.code) {
                case .joined(let id): onJoined(id)
                case .ticketRequired: error = CheinCopy(zh: "先报名这一场才能加入", en: "Sign up for this session first").text(lang)
                case .full: error = CheinCopy(zh: "这支队伍已满", en: "This team is full").text(lang)
                case .ended: error = CheinCopy(zh: "这场已经结束", en: "This session has ended").text(lang)
                case .rejected(let message): error = message ?? CheinCopy(zh: "没能加入", en: "Couldn't join").text(lang)
                default: error = CheinCopy(zh: "网络开小差了，请重试", en: "Network hiccup, try again").text(lang)
                }
            case .wrongCode(let message):
                error = message ?? CheinCopy(zh: "加入码不对", en: "That code doesn't match").text(lang)
            default:
                error = CheinCopy(zh: "网络开小差了，请重试", en: "Network hiccup, try again").text(lang)
            }
        }
    }
}

private struct L10PickupSafetySheet: View {
    @Environment(\.cheinLang) private var lang
    let onClose: () -> Void
    private static let rows: [(String, CheinCopy)] = [
        ("person.2", CheinCopy(zh: "第一次见面，约在集合点等人多的公共场所", en: "Meet first at the meeting point or another busy public place")),
        ("ticket", CheinCopy(zh: "不要转账、代买票或私下交易", en: "No transfers, proxy ticket buying or private deals")),
        ("exclamationmark.triangle", CheinCopy(zh: "感觉不对就点「举报」，城瘾安全团队 24 小时处理", en: "If something feels off, tap Report — the safety team responds 24/7")),
        ("clock", CheinCopy(zh: "队伍只在这一场游戏里有效，结束后自动解散", en: "Teams last for this game only and dissolve when it ends"))
    ]

    var body: some View {
        L10PickupSheetFrame(title: CheinCopy(zh: "安全提示", en: "Safety"), onClose: onClose) {
            VStack(spacing: 0) {
                ForEach(Array(Self.rows.enumerated()), id: \.offset) { index, row in
                    CheinPaperRow(row.1.text(lang), chevron: false, separator: index == 0 ? nil : 70) {
                        CheinPaperLeadIcon(row.0, tint: CheinPaper.ink)
                    }
                }
            }
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        }
    }
}

private struct L10PickupShareSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L10Session
    let code: String
    let onClose: () -> Void

    var body: some View {
        L10PickupSheetFrame(title: CheinCopy(zh: "加入码", en: "Join code"), onClose: onClose) {
            VStack(spacing: CheinRadius.s) {
                Text(verbatim: code)
                    .font(.cheinNumber(34, relativeTo: .largeTitle))
                    .monospaced()
                    .tracking(6)
                    .foregroundStyle(CheinPaper.ink)
                L10PickupQR(text: code)
                    .frame(width: 160, height: 160)
                CheinButton(CheinCopy(zh: "复制加入码", en: "Copy join code").text(lang)) {
                    L10Pasteboard.copy(code)
                    session.say(CheinCopy(zh: "已复制加入码", en: "Join code copied"), lang)
                }
                ShareLink(item: code) {
                    Text(CheinCopy(zh: "分享", en: "Share").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinPaper.raised, in: Capsule())
                }
                .buttonStyle(CheinPressStyle(.pill))
            }
            .frame(maxWidth: .infinity)
        }
    }
}

/// A real QR code for the join code (Core Image), black on white for scanners.
private struct L10PickupQR: View {
    let text: String

    var body: some View {
        Group {
            #if canImport(UIKit) && canImport(CoreImage)
            if let image = Self.image(text) {
                Image(uiImage: image).interpolation(.none).resizable().scaledToFit().padding(14)
            } else {
                Image(systemName: "qrcode").resizable().scaledToFit().padding(20)
            }
            #else
            Image(systemName: "qrcode").resizable().scaledToFit().padding(20)
            #endif
        }
        .foregroundStyle(CheinPaper.onPrimary)
        .background(CheinPaper.stampPaper, in: CheinRadius.continuous(CheinRadius.card))
        .accessibilityLabel(Text(verbatim: "QR"))
    }

    #if canImport(UIKit) && canImport(CoreImage)
    private static func image(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
              let cg = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
    #endif
}

// MARK: - Small private kit

private struct L10PickupHeader: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    let trailing: CheinCopy?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CheinSpace.side)
            if let trailing {
                Text(trailing.text(lang)).font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
        .padding(.bottom, CheinRadius.s)
    }
}

private struct L10PickupSkeleton: View {
    @Environment(\.cheinLang) private var lang
    var body: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<4, id: \.self) { _ in
                CheinRadius.continuous(CheinRadius.card).fill(CheinPaper.card).frame(height: 132)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }
}

/// The system code scanner (VisionKit). Kit request: one shared scanner wrapper in CheinDesign (L08 has the same).
enum L10PickupScanner {
    @MainActor static var isReady: Bool {
        #if canImport(VisionKit) && os(iOS)
        return DataScannerViewController.isSupported && DataScannerViewController.isAvailable
        #else
        return false
        #endif
    }
}

#if canImport(VisionKit) && os(iOS)
private struct L10PickupScannerView: UIViewControllerRepresentable {
    let onCode: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let controller = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])], isHighlightingEnabled: true)
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {
        guard !context.coordinator.started else { return }
        context.coordinator.started = true
        try? controller.startScanning()
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void
        var started = false
        private var delivered = false
        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !delivered else { return }
            for item in addedItems {
                if case .barcode(let code) = item, let value = code.payloadStringValue, !value.isEmpty {
                    delivered = true
                    onCode(value)
                    return
                }
            }
        }
    }
}
#endif

// MARK: - Previews (one per prototype state)

#Preview("pickup-teams normal") { L10TeamsRoot(pageID: "pickup-teams", state: "normal") }
#Preview("pickup-teams unverified") { L10TeamsRoot(pageID: "pickup-teams", state: "unverified") }
#Preview("pickup-teams joined") { L10TeamsRoot(pageID: "pickup-teams", state: "joined") }
#Preview("pickup-teams leader") { L10TeamsRoot(pageID: "pickup-teams", state: "leader") }
#Preview("pickup-teams all-full") { L10TeamsRoot(pageID: "pickup-teams", state: "all-full") }
#Preview("pickup-teams ended") { L10TeamsRoot(pageID: "pickup-teams", state: "ended") }
#Preview("pickup-teams no-ticket") { L10TeamsRoot(pageID: "pickup-teams", state: "no-ticket") }
