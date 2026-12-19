import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// v4 (owner 12-19, `CheinFeature.v4Review1219`): `club-live-board` — 队伍与答题 for this session's director and leaders.
// Prototype: proto/pages/clubs-b/club-live-board.js (branch proto/integrated-1218, § R2-5 + C-2 matrix).
// States: normal, map, answers, member, ended, loading, empty, error, no-permission.
// Mini-program basis: pages/club/topic-detail/director.js teamView (PREPARING 未出发 / RUNNING 进行中 / COMPLETED 已完成),
// GET api/game/session/view?perspective=CLUB (teams[].completedNodes / totalNodes / status / members[]).
// Missing endpoints (handoff/NATIVE-V4-PLAY.md): per-member answers for the host, per-member live positions with consent.
// No live provider yet: the Debug review build shows the prototype sample; Release never lists the page.

/// What the board needs from the server. Not implemented by the app yet.
@MainActor
public protocol L09LiveBoardData: AnyObject {
    func l09LiveBoard(activityID: Int) async -> CheinLoad<L09LiveBoardRead>
}

public struct L09LiveBoardRead: Sendable, Equatable {
    public init() {}
}

enum L09LBStatus: CaseIterable {
    case notyet, moving, arrived, done

    var label: CheinCopy {
        switch self {
        case .notyet: CheinCopy(zh: "未出发", en: "Not started")
        case .moving: CheinCopy(zh: "进行中", en: "On the way")
        case .arrived: CheinCopy(zh: "已到站", en: "At a stop")
        case .done: CheinCopy(zh: "完成", en: "Finished")
        }
    }

    var color: Color {
        switch self {
        case .notyet: CheinColor.textSecondary
        case .moving: CheinColor.accent
        case .arrived: CheinColor.warning
        case .done: CheinColor.success
        }
    }
}

struct L09LBStop {
    let name: CheinCopy
    let question: CheinCopy
    let answer: CheinCopy?
    var wrong: CheinCopy?
    var photo = false
    var free = false
}

struct L09LBMember {
    let name: CheinCopy
    var leader = false
    var hidden = false
}

struct L09LBTeam: Identifiable {
    let id: String
    let name: CheinCopy
    let status: L09LBStatus
    let done: Int
    let at: Int
    let x: Double
    let y: Double
    let updated: String
    let members: [L09LBMember]
}

struct L09LBRecord {
    let answer: String
    let ok: Bool?
    let time: String
    let tries: Int
    var open = false
}

/// club-live-board.js STOPS / TEAMS / rec() — prototype sample (Debug review only).
enum L09LBSample {
    static let stops: [L09LBStop] = [
        L09LBStop(name: CheinCopy(zh: "外白渡桥", en: "Garden Bridge"), question: CheinCopy(zh: "桥上第几根灯柱是新换的？", en: "Which lamp post on the bridge is new?"),
                  answer: CheinCopy(zh: "第 7 根", en: "The 7th"), wrong: CheinCopy(zh: "第 6 根", en: "The 6th")),
        L09LBStop(name: CheinCopy(zh: "礼查饭店", en: "Astor House"), question: CheinCopy(zh: "门厅里的钟停在几点？", en: "What time is the lobby clock stopped at?"),
                  answer: CheinCopy(zh: "10:15", en: "10:15"), wrong: CheinCopy(zh: "10:05", en: "10:05")),
        L09LBStop(name: CheinCopy(zh: "上海大厦", en: "Broadway Mansions"), question: CheinCopy(zh: "拍一张大厦和桥同框的照片", en: "Take a photo of the mansion with the bridge"),
                  answer: nil, photo: true),
        L09LBStop(name: CheinCopy(zh: "邮政大楼", en: "Post Office Building"), question: CheinCopy(zh: "钟楼上的雕像一共有几座？", en: "How many statues are on the clock tower?"),
                  answer: CheinCopy(zh: "6 座", en: "6"), wrong: CheinCopy(zh: "5 座", en: "5")),
        L09LBStop(name: CheinCopy(zh: "四行仓库", en: "Sihang Warehouse"), question: CheinCopy(zh: "弹孔最多的那面墙朝哪个方向？", en: "Which wall has the most bullet holes?"),
                  answer: CheinCopy(zh: "西面", en: "West"), wrong: CheinCopy(zh: "东面", en: "East")),
        L09LBStop(name: CheinCopy(zh: "乍浦路桥", en: "Zhapu Road Bridge"), question: CheinCopy(zh: "站在桥上能看到几座老桥？", en: "How many old bridges can you see from here?"),
                  answer: CheinCopy(zh: "3 座", en: "3"), wrong: CheinCopy(zh: "2 座", en: "2")),
        L09LBStop(name: CheinCopy(zh: "苏河湾", en: "Suhe Bay"), question: CheinCopy(zh: "终点：写一句今晚的话", en: "Finish: write one line about tonight"),
                  answer: nil, free: true),
    ]
    static let pins: [(Double, Double)] = [(82, 22), (70, 26), (58, 34), (46, 41), (46, 55), (52, 68), (66, 74)]

    static let teams: [L09LBTeam] = [
        L09LBTeam(id: "t1", name: CheinCopy(zh: "一队 · 梧桐", en: "Team 1 · Plane Tree"), status: .done, done: 7, at: 6, x: 67, y: 76, updated: "14:29",
                  members: [L09LBMember(name: CheinCopy(zh: "林夏", en: "Lin Xia"), leader: true), L09LBMember(name: CheinCopy(zh: "周屿", en: "Zhou Yu")),
                            L09LBMember(name: CheinCopy(zh: "许棠", en: "Xu Tang"))]),
        L09LBTeam(id: "t2", name: CheinCopy(zh: "二队 · 霓虹", en: "Team 2 · Neon"), status: .arrived, done: 3, at: 3, x: 47, y: 43, updated: "14:31",
                  members: [L09LBMember(name: CheinCopy(zh: "阿柚", en: "Ayou"), leader: true), L09LBMember(name: CheinCopy(zh: "Kiki", en: "Kiki")),
                            L09LBMember(name: CheinCopy(zh: "小满", en: "Xiaoman")), L09LBMember(name: CheinCopy(zh: "Momo", en: "Momo"))]),
        L09LBTeam(id: "t3", name: CheinCopy(zh: "三队 · 苏河", en: "Team 3 · Suhe"), status: .moving, done: 2, at: 2, x: 63, y: 31, updated: "14:31",
                  members: [L09LBMember(name: CheinCopy(zh: "老周", en: "Lao Zhou"), leader: true), L09LBMember(name: CheinCopy(zh: "林小满", en: "Lin Xiaoman")),
                            L09LBMember(name: CheinCopy(zh: "阿KEN", en: "A-Ken"), hidden: true), L09LBMember(name: CheinCopy(zh: "小鹿", en: "Xiaolu")),
                            L09LBMember(name: CheinCopy(zh: "Leo", en: "Leo"))]),
        L09LBTeam(id: "t4", name: CheinCopy(zh: "四队 · 夜灯", en: "Team 4 · Night Lamp"), status: .notyet, done: 0, at: 0, x: 86, y: 18, updated: "14:30",
                  members: [L09LBMember(name: CheinCopy(zh: "豆豆", en: "Doudou"), leader: true), L09LBMember(name: CheinCopy(zh: "夜猫子", en: "Night Owl")),
                            L09LBMember(name: CheinCopy(zh: "周一一", en: "Zhou Yiyi")), L09LBMember(name: CheinCopy(zh: "阿哲", en: "A-Zhe"))]),
    ]

    static func hm(_ minutes: Int) -> String { "\(minutes / 60):" + String(format: "%02d", minutes % 60) }

    /// One member's record for a stop, or nil when the team has not answered it yet.
    static func record(_ team: L09LBTeam, _ member: Int, _ stop: Int, lang: CheinLang) -> L09LBRecord? {
        let s = stops[stop]
        let teamIndex = teams.firstIndex { $0.id == team.id } ?? 0
        if team.status == .arrived, stop == team.at, member == 1 {
            return L09LBRecord(answer: (s.wrong ?? CheinCopy(zh: "—", en: "—")).text(lang), ok: false, time: hm(14 * 60 + 30), tries: 1, open: true)
        }
        if stop >= team.done { return nil }
        let time = hm(13 * 60 + 12 + teamIndex * 3 + stop * 11 + member)
        if s.photo { return L09LBRecord(answer: CheinCopy(zh: "已提交照片", en: "Photo sent").text(lang), ok: nil, time: time, tries: 1) }
        if s.free {
            let lines = [CheinCopy(zh: "「桥上的灯一盏盏亮了」", en: "“The bridge lamps came on one by one”"),
                         CheinCopy(zh: "「走慢一点也没关系」", en: "“No rush tonight”"), CheinCopy(zh: "「下次还来」", en: "“Coming back again”")]
            return L09LBRecord(answer: lines[member % 3].text(lang), ok: nil, time: time, tries: 1)
        }
        if (member + stop + teamIndex) % 7 == 5 { return L09LBRecord(answer: (s.wrong ?? s.answer!).text(lang), ok: false, time: time, tries: 2) }
        if (member + stop) % 5 == 3 { return L09LBRecord(answer: (s.answer ?? s.question).text(lang), ok: true, time: time, tries: 2) }
        return L09LBRecord(answer: (s.answer ?? s.question).text(lang), ok: true, time: time, tries: 1)
    }
}

struct L09LBMemberRef: Identifiable, Equatable {
    let team: String
    let member: Int
    var id: String { "\(team)-\(member)" }
}

struct LiveBoardScreen: View {
    static let states = ["normal", "map", "answers", "member", "ended", "loading", "empty", "error", "no-permission"]

    @State private var state: String
    @State private var tab: Int
    @State private var filter: L09LBStatus?
    @State private var selected = "t3"
    @State private var stop = 1
    @State private var member: L09LBMemberRef?
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang

    init(state: String) {
        let known = LiveBoardScreen.states.contains(state) ? state : "normal"
        _state = State(initialValue: known)
        _tab = State(initialValue: known == "map" ? 1 : known == "answers" ? 2 : 0)
    }

    private var ended: Bool { state == "ended" }
    private var teams: [L09LBTeam] { L09LBSample.teams }

    var body: some View {
        OfficePage(
            title: CheinCopy(zh: "队伍与答题", en: "Teams & answers"),
            trailing: AnyView(OfficeIconButton(systemName: "arrow.clockwise", label: CheinCopy(zh: "刷新", en: "Refresh")) {
                office.report(CheinCopy(zh: "已刷新 · 14:32", en: "Refreshed · 14:32"), .selection)
            })
        ) {
            switch state {
            case "loading":
                OfficeLoading(label: CheinCopy(zh: "正在读取队伍", en: "Loading teams"))
            case "error":
                OfficeStatus(symbol: "wifi.exclamationmark", title: CheinCopy(zh: "队伍状态没读到", en: "Could not load the teams"),
                             detail: CheinCopy(zh: "网络开小差了，稍后再试", en: "Network trouble — try again"),
                             actionTitle: CheinCopy(zh: "重试", en: "Retry"), hugAction: true) { state = "normal" }
            case "empty":
                OfficeStatus(symbol: "person.3", title: CheinCopy(zh: "还没有队伍出发", en: "No team has started yet"),
                             detail: CheinCopy(zh: "玩家在集合点签到、组好队后，这里显示每队的状态、位置和答题。", en: "Once players check in and form teams, each team’s status, position and answers show here."))
            case "no-permission":
                OfficeStatus(symbol: "lock", title: CheinCopy(zh: "只有本场的导演和队长能看", en: "Only this session’s director and leaders can see this"),
                             detail: CheinCopy(zh: "队伍位置和答题记录只给本场负责的人看。", en: "Team positions and answers are only for the people running this session."))
            default:
                content
            }
        }
        .clubSheet(item: $member, kind: { _ in .tall }) { ref in
            L09LBMemberSheet(ref: ref, ended: ended)
        }
        .onAppear {
            if state == "member" { member = L09LBMemberRef(team: "t3", member: 1) }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(spacing: CheinRadius.s) {
                Circle().fill(ended ? CheinColor.textTertiary : CheinColor.success).frame(width: CheinRadius.s, height: CheinRadius.s)
                    .accessibilityHidden(true)
                OfficeText(copy: CheinCopy(zh: "外滩夜行 · 霓虹拾光", en: "Bund Night Walk · Neon"), style: .body, weight: .semibold)
                OfficeText(copy: ended ? CheinCopy(zh: "已结束 · 20:46", en: "Ended · 20:46") : CheinCopy(zh: "进行中 · 到场 16/18 人", en: "Running · 16/18 here"),
                           style: .footnote, color: CheinColor.textSecondary)
            }
            .accessibilityElement(children: .combine)
            Picker(CheinCopy(zh: "视图", en: "View").text(lang), selection: $tab) {
                Text(CheinCopy(zh: "队伍", en: "Teams").text(lang)).tag(0)
                Text(CheinCopy(zh: "地图", en: "Map").text(lang)).tag(1)
                Text(CheinCopy(zh: "答题", en: "Answers").text(lang)).tag(2)
            }
            .pickerStyle(.segmented)
            switch tab {
            case 1: mapPane
            case 2: answersPane
            default: teamsPane
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    // MARK: 队伍

    private var teamsPane: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: OfficeFilterChip.spacing) {
                    OfficeFilterChip("\(CheinCopy(zh: "全部", en: "All").text(lang)) \(teams.count)", isOn: filter == nil) { filter = nil }
                    ForEach(L09LBStatus.allCases, id: \.self) { status in
                        OfficeFilterChip("\(status.label.text(lang)) \(teams.filter { $0.status == status }.count)", isOn: filter == status) { filter = status }
                    }
                }
            }
            ForEach(teams.filter { filter == nil || $0.status == filter }) { team in
                teamCard(team)
            }
        }
    }

    private func where_(_ team: L09LBTeam) -> CheinCopy {
        let stop = stopName(team.at)
        if ended && team.status != .done { return CheinCopy(zh: "停在\(stopName(max(team.done - 1, 0)).zh)", en: "Stopped at \(stopName(max(team.done - 1, 0)).en)") }
        switch team.status {
        case .done: return CheinCopy(zh: "7 站全部完成 · 已到终点", en: "All 7 stops done · at the finish")
        case .notyet: return CheinCopy(zh: "在集合点 · 还没出发", en: "At the meeting point · not started")
        case .arrived: return CheinCopy(zh: "在\(stop.zh) · 正在答题", en: "At \(stop.en) · answering")
        case .moving: return CheinCopy(zh: "去往\(stop.zh) · 约 4 分钟", en: "Heading to \(stop.en) · about 4 min")
        }
    }

    private func stopName(_ index: Int) -> CheinCopy {
        let s = L09LBSample.stops[index]
        return CheinCopy(zh: "第 \(index + 1) 站 · \(s.name.zh)", en: "Stop \(index + 1) · \(s.name.en)")
    }

    private func pill(_ status: L09LBStatus) -> some View {
        Text(status.label.text(lang))
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(status.color)
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.xs / 2)
            .background(status.color.opacity(0.16), in: Capsule())
    }

    private func teamCard(_ team: L09LBTeam) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack {
                OfficeText(copy: team.name, style: .body, weight: .bold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                pill(team.status)
            }
            OfficeText(copy: where_(team), style: .footnote, color: CheinColor.textSecondary)
            HStack(spacing: CheinRadius.xs / 2) {
                ForEach(0..<L09LBSample.stops.count, id: \.self) { index in
                    Capsule()
                        .fill(index < team.done ? CheinColor.success : (index == team.at && team.status != .done && team.status != .notyet ? CheinColor.accent : CheinColor.secondaryFill))
                        .frame(height: CheinRadius.xs)
                }
                Text("\(team.done)/7").font(.chein(.caption).monospacedDigit()).foregroundStyle(CheinColor.textSecondary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "完成 \(team.done) / 7 站", en: "\(team.done) of 7 stops done").text(lang)))
            DisclosureGroup {
                L09LBMatrix(team: team, highlight: nil)
                ForEach(Array(team.members.enumerated()), id: \.offset) { index, person in
                    memberRow(team, index, person)
                }
            } label: {
                OfficeText(copy: CheinCopy(zh: "\(team.members.count) 位成员 · 队伍进度", en: "\(team.members.count) members · team progress"),
                           style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            }
            .tint(CheinColor.textSecondary)
            HStack(spacing: CheinRadius.s) {
                if !ended {
                    OfficeMiniButton(title: CheinCopy(zh: "在地图上看", en: "See on map").text(lang), prominent: false) {
                        selected = team.id
                        tab = 1
                    }
                }
                OfficeMiniButton(title: CheinCopy(zh: "看答题", en: "Answers").text(lang), prominent: false) {
                    stop = max(0, min(team.done - 1, L09LBSample.stops.count - 1))
                    tab = 2
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func memberRow(_ team: L09LBTeam, _ index: Int, _ person: L09LBMember) -> some View {
        let last = (0..<L09LBSample.stops.count).compactMap { L09LBSample.record(team, index, $0, lang: lang) }.last
        let location: CheinCopy = ended ? CheinCopy(zh: "本场已结束，不显示位置", en: "Session ended — no location")
            : person.hidden ? CheinCopy(zh: "未共享位置", en: "Location not shared")
            : CheinCopy(zh: "位置 \(team.updated)", en: "Location \(team.updated)")
        return Button {
            member = L09LBMemberRef(team: team.id, member: index)
        } label: {
            HStack(spacing: CheinRadius.s) {
                OfficeMark(name: String(person.name.text(lang).prefix(1)), diameter: CheinSpace.sectionTop)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    OfficeText(copy: person.leader ? CheinCopy(zh: "\(person.name.zh) · 队长", en: "\(person.name.en) · Leader") : person.name, style: .body, weight: .semibold)
                    OfficeText(copy: CheinCopy(zh: "\(last.map { "最近一题 \($0.time)" } ?? "还没答题") · \(location.zh)",
                                               en: "\(last.map { "Last answer \($0.time)" } ?? "No answers yet") · \(location.en)"),
                               style: .footnote, color: person.hidden && !ended ? CheinColor.warning : CheinColor.textTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.chein(.footnote)).foregroundStyle(CheinColor.textTertiary).accessibilityHidden(true)
            }
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(OfficePressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "查看\(person.name.zh)的答题记录", en: "Open \(person.name.en)’s answers").text(lang)))
    }

    // MARK: 地图

    @ViewBuilder private var mapPane: some View {
        if ended {
            VStack(spacing: CheinRadius.s) {
                Image(systemName: "lock").font(.chein(.title2)).foregroundStyle(CheinColor.textSecondary).accessibilityHidden(true)
                OfficeText(copy: CheinCopy(zh: "本场已结束，不再显示位置", en: "The session has ended — positions are no longer shown"), style: .body, weight: .semibold, alignment: .center)
                OfficeText(copy: CheinCopy(zh: "位置只在本场进行中显示，结束后不保留。队伍状态和答题记录还能看。", en: "Positions show only while the session runs and are not kept afterwards. Team status and answers stay available."),
                           style: .footnote, color: CheinColor.textSecondary, alignment: .center)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 5)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        } else {
            let team = teams.first { $0.id == selected } ?? teams[0]
            ZStack(alignment: .topLeading) {
                CheinPicture("gameplay/map-9914601-dark.jpg")
                GeometryReader { geo in
                    ForEach(Array(L09LBSample.pins.enumerated()), id: \.offset) { index, pin in
                        Text("\(index + 1)")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinSpace.side + CheinRadius.xs, height: CheinSpace.side + CheinRadius.xs)
                            .background(CheinColor.primaryFill.opacity(0.85), in: Circle())
                            .position(x: geo.size.width * pin.0 / 100, y: geo.size.height * pin.1 / 100)
                    }
                    ForEach(Array(teams.enumerated()), id: \.offset) { index, item in
                        let on = item.id == selected
                        Button { selected = item.id } label: {
                            Text("\(index + 1)")
                                .font(.chein(.footnote, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: on ? CheinHit.minimum : CheinSpace.sectionTop, height: on ? CheinHit.minimum : CheinSpace.sectionTop)
                                .background(item.status.color, in: Circle())
                                .overlay(Circle().stroke(CheinColor.textPrimary, lineWidth: on ? 3 : 2))
                        }
                        .buttonStyle(OfficePressStyle())
                        .position(x: geo.size.width * item.x / 100, y: geo.size.height * item.y / 100)
                        .accessibilityLabel(Text("\(item.name.text(lang))，\(item.status.label.text(lang))"))
                    }
                }
                Text(CheinCopy(zh: "实时 · 每 15 秒更新", en: "Live · every 15 s").text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinRadius.s)
                    .padding(.vertical, CheinRadius.xs / 2)
                    .background(CheinColor.success.opacity(0.9), in: Capsule())
                    .padding(CheinRadius.s)
            }
            .frame(height: CheinSpace.rowHeight * 5)
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: OfficeFilterChip.spacing) {
                    ForEach(teams) { item in
                        OfficeFilterChip(item.name.text(lang).components(separatedBy: " · ").first ?? "", isOn: item.id == selected) { selected = item.id }
                    }
                }
            }
            let shared = team.members.filter { !$0.hidden }.count
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                HStack {
                    OfficeText(copy: team.name, style: .body, weight: .bold).frame(maxWidth: .infinity, alignment: .leading)
                    pill(team.status)
                }
                OfficeText(copy: where_(team), style: .footnote, color: CheinColor.textSecondary)
                OfficeText(copy: CheinCopy(zh: "\(shared) 人共享位置\(team.members.count - shared > 0 ? " · \(team.members.count - shared) 人未共享" : "") · 更新于 \(team.updated)",
                                           en: "\(shared) sharing location\(team.members.count - shared > 0 ? " · \(team.members.count - shared) not sharing" : "") · updated \(team.updated)"),
                           style: .footnote, color: CheinColor.textTertiary)
                HStack(spacing: CheinRadius.s) {
                    OfficeMiniButton(title: CheinCopy(zh: "看答题", en: "Answers").text(lang), prominent: false) {
                        stop = max(0, min(team.done - 1, L09LBSample.stops.count - 1))
                        tab = 2
                    }
                    OfficeMiniButton(title: CheinCopy(zh: "成员", en: "Members").text(lang), prominent: false) {
                        member = L09LBMemberRef(team: team.id, member: 0)
                    }
                }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            privacy(CheinCopy(zh: "只在本场进行中显示，只给本场的导演和队长看；玩家出发前单独同意后才显示，随时可以关。",
                              en: "Shown only while this session runs, only to its director and leaders, and only for players who agreed before starting — they can turn it off any time."))
        }
    }

    // MARK: 答题

    private var answersPane: some View {
        let s = L09LBSample.stops[stop]
        var answered = 0, right = 0, wrong = 0, waiting = 0
        for team in teams {
            for index in team.members.indices {
                if let record = L09LBSample.record(team, index, stop, lang: lang) {
                    answered += 1
                    if record.ok == true { right += 1 }
                    if record.ok == false { wrong += 1 }
                } else {
                    waiting += 1
                }
            }
        }
        let answer = s.photo ? CheinCopy(zh: "拍照打卡 · 无答案", en: "Photo check-in · no answer")
            : s.free ? CheinCopy(zh: "自由回答 · 无标准答案", en: "Free answer · no fixed answer") : (s.answer ?? s.question)
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: OfficeFilterChip.spacing) {
                    ForEach(0..<L09LBSample.stops.count, id: \.self) { index in
                        OfficeFilterChip(CheinCopy(zh: "第 \(index + 1) 站", en: "Stop \(index + 1)").text(lang), isOn: index == stop) { stop = index }
                    }
                }
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                OfficeText(copy: stopName(stop), style: .caption, color: CheinColor.textTertiary)
                OfficeText(copy: s.question, style: .body, weight: .bold)
                OfficeText(copy: CheinCopy(zh: "答案：\(answer.zh)", en: "Answer: \(answer.en)"), style: .footnote, color: CheinColor.textSecondary)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            HStack(spacing: CheinRadius.xs) {
                OfficeStat(value: "\(answered)", label: CheinCopy(zh: "已答", en: "Answered").text(lang))
                OfficeStat(value: "\(right)", label: CheinCopy(zh: "答对", en: "Correct").text(lang))
                OfficeStat(value: "\(wrong)", label: CheinCopy(zh: "答错", en: "Wrong").text(lang))
                OfficeStat(value: "\(waiting)", label: CheinCopy(zh: "未到", en: "Not here").text(lang))
            }
            ForEach(teams) { team in
                answerGroup(team)
            }
            privacy(CheinCopy(zh: "答案只给主办方和这一站的接待方看，用于现场判定玩家能否通过。玩家只看得到自己的答题。",
                              en: "Answers are visible only to the host and this stop’s partner, to judge on site. Players see only their own answers."))
        }
    }

    private func answerGroup(_ team: L09LBTeam) -> some View {
        let answered = team.members.indices.filter { L09LBSample.record(team, $0, stop, lang: lang) != nil }
        return VStack(alignment: .leading, spacing: CheinRadius.xs) {
            HStack {
                OfficeText(copy: team.name, style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                if answered.isEmpty {
                    OfficeText(copy: team.status == .notyet ? CheinCopy(zh: "还没出发", en: "Not started") : CheinCopy(zh: "还没到这一站", en: "Not here yet"),
                               style: .footnote, color: CheinColor.textTertiary)
                }
            }
            if !answered.isEmpty {
                VStack(spacing: 0) {
                    ForEach(answered, id: \.self) { index in
                        answerRow(team, index)
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            }
        }
    }

    private func answerRow(_ team: L09LBTeam, _ index: Int) -> some View {
        let record = L09LBSample.record(team, index, stop, lang: lang)
        return Button { member = L09LBMemberRef(team: team.id, member: index) } label: {
            HStack(spacing: CheinRadius.s) {
                OfficeMark(name: String(team.members[index].name.text(lang).prefix(1)), diameter: CheinSpace.sectionTop)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    OfficeText(copy: team.members[index].name, style: .body, weight: .semibold)
                    Text(record?.answer ?? "").font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                L09LBMark(record: record)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(OfficePressStyle())
    }

    private func privacy(_ copy: CheinCopy) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.xs) {
            Image(systemName: "lock").font(.chein(.footnote)).foregroundStyle(CheinColor.textTertiary).accessibilityHidden(true)
            OfficeText(copy: copy, style: .footnote, color: CheinColor.textTertiary)
        }
    }
}

/// 正确 / 错误 / 答错 · 可再答 / 已提交 / 未答, with time and 第 n 次.
struct L09LBMark: View {
    let record: L09LBRecord?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .trailing, spacing: CheinRadius.xs / 2) {
            Text(label.text(lang))
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(color)
            if let record {
                Text(record.time + (record.tries > 1 ? " · " + CheinCopy(zh: "第 \(record.tries) 次", en: "try \(record.tries)").text(lang) : ""))
                    .font(.chein(.caption).monospacedDigit())
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
    }

    private var label: CheinCopy {
        guard let record else { return CheinCopy(zh: "未答", en: "Not yet") }
        switch record.ok {
        case .some(true): return CheinCopy(zh: "✓ 正确", en: "✓ Correct")
        case .some(false): return record.open ? CheinCopy(zh: "✕ 答错 · 可再答", en: "✕ Wrong · can retry") : CheinCopy(zh: "✕ 错误", en: "✕ Wrong")
        case .none: return CheinCopy(zh: "已提交", en: "Sent")
        }
    }

    private var color: Color {
        guard let record else { return CheinColor.textTertiary }
        switch record.ok {
        case .some(true): return CheinColor.success
        case .some(false): return CheinColor.destructive
        case .none: return CheinColor.textSecondary
        }
    }
}

/// 队伍进度 matrix: rows = members, columns = stops; a stop counts for a member once arrived and not answered wrong.
struct L09LBMatrix: View {
    let team: L09LBTeam
    let highlight: Int?
    @Environment(\.cheinLang) private var lang

    private func done(_ member: Int, _ stop: Int) -> Bool {
        guard let record = L09LBSample.record(team, member, stop, lang: lang) else { return false }
        return record.ok != false
    }

    var body: some View {
        let stops = L09LBSample.stops.count
        let onDuty = team.members.count
        let required = Int((0.5 * Double(onDuty)).rounded(.up))
        let teamDone = (0..<stops).filter { stop in team.members.indices.filter { done($0, stop) }.count >= required }.count
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Grid(alignment: .leading, horizontalSpacing: CheinRadius.xs, verticalSpacing: CheinRadius.xs) {
                GridRow {
                    Text("").gridColumnAlignment(.leading)
                    ForEach(0..<stops, id: \.self) { stop in
                        Text("\(stop + 1)").font(.chein(.caption).monospacedDigit()).foregroundStyle(CheinColor.textTertiary)
                    }
                }
                ForEach(Array(team.members.enumerated()), id: \.offset) { index, person in
                    GridRow {
                        Text(person.name.text(lang) + (person.leader ? " · " + CheinCopy(zh: "队长", en: "Leader").text(lang) : ""))
                            .font(.chein(.caption, weight: index == highlight ? .bold : .regular))
                            .foregroundStyle(CheinColor.textPrimary)
                            .lineLimit(1)
                        ForEach(0..<stops, id: \.self) { stop in
                            Circle()
                                .fill(done(index, stop) ? CheinColor.success : CheinColor.secondaryFill)
                                .frame(width: CheinRadius.s, height: CheinRadius.s)
                        }
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "全队已完成 \(teamDone) / \(stops) 个节点", en: "Team has finished \(teamDone) of \(stops) stops").text(lang)))
            OfficeText(copy: CheinCopy(zh: "全队已完成 \(teamDone) / \(stops) 个节点", en: "Team has finished \(teamDone) / \(stops) stops"), style: .footnote, weight: .semibold)
            OfficeText(copy: CheinCopy(zh: "当前在岗 \(onDuty) 人，每项需 \(required) 人完成", en: "\(onDuty) on duty now; each stop needs \(required) to finish"),
                       style: .caption, color: CheinColor.textTertiary)
        }
        .padding(.vertical, CheinRadius.xs)
    }
}

/// 成员答题记录 (D): status + location, the team matrix, and every stop's answer.
struct L09LBMemberSheet: View {
    let ref: L09LBMemberRef
    let ended: Bool
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let team = L09LBSample.teams.first { $0.id == ref.team } ?? L09LBSample.teams[0]
        let person = team.members[min(ref.member, team.members.count - 1)]
        let records = (0..<L09LBSample.stops.count).map { L09LBSample.record(team, ref.member, $0, lang: lang) }
        let answered = records.compactMap { $0 }
        let right = answered.filter { $0.ok == true }.count
        OfficeTallSheet(title: person.name,
                        subtitle: person.leader ? CheinCopy(zh: "\(team.name.zh) · 队长", en: "\(team.name.en) · Leader") : team.name) {
            HStack(spacing: CheinRadius.xs) {
                OfficeStat(value: "\(team.done)/7", label: CheinCopy(zh: "完成站点", en: "Stops done").text(lang))
                OfficeStat(value: "\(right)", label: CheinCopy(zh: "答对", en: "Correct").text(lang))
                OfficeStat(value: "\(answered.count - right)", label: CheinCopy(zh: "答错 / 无答案", en: "Wrong / open").text(lang))
            }
            L09DirGroupTitle(copy: CheinCopy(zh: "状态与位置", en: "Status and location"), inset: false)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                OfficeText(copy: team.status.label, style: .body, weight: .semibold)
                OfficeText(copy: ended ? CheinCopy(zh: "本场已结束，不再显示位置", en: "Session ended — no location shown")
                           : person.hidden ? CheinCopy(zh: "未共享位置：出发前没有同意「让导演和队长看到我的位置」", en: "Not shared: did not agree to “let the director and leaders see my location” before starting")
                           : CheinCopy(zh: "更新于 \(team.updated)", en: "Updated \(team.updated)"),
                           style: .footnote, color: CheinColor.textSecondary)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            L09DirGroupTitle(copy: CheinCopy(zh: "队伍进度", en: "Team progress"), inset: false)
            L09LBMatrix(team: team, highlight: ref.member)
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            L09DirGroupTitle(copy: CheinCopy(zh: "答题记录", en: "Answer record"), inset: false)
            VStack(spacing: 0) {
                ForEach(Array(L09LBSample.stops.enumerated()), id: \.offset) { index, stop in
                    let record = records[index]
                    HStack(alignment: .top, spacing: CheinRadius.s) {
                        Text("\(index + 1)")
                            .font(.chein(.caption, weight: .bold).monospacedDigit())
                            .foregroundStyle(record == nil ? CheinColor.textTertiary : CheinColor.textPrimary)
                            .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                            .background(record == nil ? CheinColor.secondaryFill : CheinColor.success.opacity(0.3), in: Circle())
                        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                            OfficeText(copy: stop.name, style: .body, weight: .semibold)
                            Text(record.map { CheinCopy(zh: "答：", en: "Answer: ").text(lang) + $0.answer }
                                 ?? CheinCopy(zh: "还没到这一站", en: "Not reached yet").text(lang))
                                .font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                            if let record, record.ok == false, let right = stop.answer {
                                Text(CheinCopy(zh: "答案：", en: "Answer: ").text(lang) + right.text(lang))
                                    .font(.chein(.footnote)).foregroundStyle(CheinColor.textTertiary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        L09LBMark(record: record)
                    }
                    .padding(CheinRadius.s)
                }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            OfficeText(copy: CheinCopy(zh: "只给本场的导演和队长看。成员退出本场后，这里不再显示他的位置。", en: "Only this session’s director and leaders see this. Once a member leaves the session, their location is no longer shown."),
                       style: .footnote, color: CheinColor.textTertiary)
        } dock: {
            EmptyView()
        }
    }
}

#Preview("club-live-board") {
    OfficeStateGallery(states: LiveBoardScreen.states) { LiveBoardScreen(state: $0) }
}
