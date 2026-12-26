import CheinDesign
import L19Games
import SwiftUI
import UIKit
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// The team tools of the live play page (rows in `PlayLiveTools.swift`), on the app's existing team views and the run's
/// own `PlayExperienceCoordinator`.
enum PlayLiveTeamWords {
    static let lead = CheinCopy(zh: "带队", en: "Lead the team")

    /// 已到 n/N. A free-entry team never gathers, so it has no count (as in 游玩工具 队伍位置).
    static func arrived(_ lead: PlayLeadProgress) -> CheinCopy? {
        guard !lead.freeEntry, let here = lead.arrived else { return nil }
        let total = lead.total ?? lead.members.count
        return CheinCopy(zh: "已到 \(here)/\(total)", en: "\(here) of \(total) here")
    }

    static func done(_ stops: Int) -> CheinCopy {
        CheinCopy(zh: "完成 \(stops) 站", en: "\(stops) \(stops == 1 ? "stop" : "stops") done")
    }

    /// Members the leader can let past a stop now. Nil without one.
    static func waiting(_ members: Int) -> CheinCopy? {
        members > 0 ? CheinCopy(zh: "\(members) 人等待放行", en: "\(members) waiting for release") : nil
    }

    static func stuck(_ member: String?, at stop: String?) -> CheinCopy {
        CheinCopy(zh: "\(member ?? "队员")在「\(stop ?? "这一站")」等待放行", en: "\(member ?? "A teammate") is waiting for release at \(stop ?? "a stop")")
    }

    static func said(_ line: String) -> CheinCopy { CheinCopy(zh: "队长：\(line)", en: "Leader: \(line)") }
}

/// What the live page says when the team read brings something new (MP pages/play/index.js `loadTeamProgress`): a member
/// hears the leader's message and a released chapter, the leader hears who is stuck. Each is said once per launch.
@MainActor final class PlayLiveTeamCues {
    private static var known: [String: PlayLiveTeamCues] = [:]
    private var message: String?
    private var asked: Set<String> = []
    private var last: PlayLeadProgress?

    /// One per member and activity, so opening the page again repeats nothing.
    static func of(_ key: String) -> PlayLiveTeamCues {
        if let cues = known[key] { return cues }
        let created = PlayLiveTeamCues()
        known[key] = created
        return created
    }

    func take(_ lead: PlayLeadProgress?, stopName: (Int) -> String?) -> [CheinCopy] {
        guard let lead, lead.exists else { return [] }
        let previous = last
        last = lead
        if lead.isLeader {
            let fresh = lead.skipRequests.filter { !asked.contains($0.id) }
            asked.formUnion(fresh.map(\.id))
            return fresh.map { PlayLiveTeamWords.stuck($0.nickname, at: stopName($0.nodeID)) }
        }
        var news: [CheinCopy] = []
        let text = lead.broadcast?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !text.isEmpty, text != message { news.append(PlayLiveTeamWords.said(text)) }
        message = text
        if let cue = PlayLeadChapterHold.releaseCue(previous: previous, next: lead) { news.append(CheinCopy(zh: cue, en: cue)) }
        return news
    }
}

/// Behind the live play page for as long as it holds the run (`L19GamesData.l19RunHost`): the two team reads
/// `PlayExperienceView` has on its page (one after each read of the play, and the 4 s poll while a team exists), and the
/// team trail. The page owns the trail, so no row and no sheet can end it or start it again.
@MainActor struct PlayLiveTeamHost: View {
    @ObservedObject var session: AppSession
    let scope: PlaySessionScope

    var body: some View {
        // A layout container that is always there: a view that draws nothing would never run the reads.
        ZStack {
            Color.clear
            if case .activity(let activityID) = scope, let run = PlayLiveTools.of(session).run(scope), let runtime = run.runtime {
                // Another sign-in or role has another coordinator: the earlier visit ends and a new one begins.
                PlayLiveTeamVisit(session: session, run: run, model: runtime, activityID: activityID).id(ObjectIdentifier(runtime))
            }
        }
    }
}

@MainActor private struct PlayLiveTeamVisit: View {
    let session: AppSession
    let run: PlayLiveToolsRun
    let model: PlayExperienceCoordinator
    let activityID: Int
    @State private var trail = TeamTrailHost()

    var body: some View {
        PlayLiveVisitMark(opened: { [session, run, trail, model, activityID] in
            run.trail = trail
            trail.start(service: run.trailService(session), activityID: activityID, done: { [weak model] in
                guard let snapshot = model?.snapshot else { return 0 }
                return snapshot.visibleNodes.filter { snapshot.isDone($0) }.count
            })
        }, closed: { [run, trail] in
            // The player left the run: sharing ends now, and the stop goes to the server.
            trail.end()
            if run.trail === trail { run.trail = nil }
            L19TeamBoard.shared.clear()
        })
        .onChange(of: model.lead, initial: true) { _, lead in
            guard let owner = model.identity else { return }
            let snapshot = model.snapshot
            let news = PlayLiveTeamCues.of("\(owner)#\(activityID)").take(lead) { id in
                snapshot?.visibleNodes.first { $0.id == id }?.playerName
            }
            for line in news { L19TeamBoard.shared.post(line) }
        }
        .task(id: model.interactionContext) { await model.probeLead(context: model.interactionContext) }
        .modifier(PlayLeadProgressPollingModifier(model: model, context: model.interactionContext))
        .modifier(TeamTrailHosting(host: trail))
    }
}

/// The run map of `PlayExperienceView`: the page holds the team trail, so the dots follow each sync wherever its run panel
/// is scrolled, and go when sharing ends. The trail starts with a city orientation run of an activity and ends with the
/// page; `TeamTrailSection` below shows the same trail (`teamTrailOnPage`), so there is one sync loop.
@MainActor struct TeamTrailRunMap: ViewModifier {
    let model: PlayExperienceCoordinator
    @Binding var teams: [TeamTrailTeam]
    @Environment(\.playerGapService) private var service
    @State private var trail = TeamTrailHost()

    private var activityID: Int? {
        guard model.gameplayMode == .cityOrientation, case .activity(let id) = model.scope, id > 0 else { return nil }
        return id
    }

    func body(content: Content) -> some View {
        content
            .environment(\.teamTrailOnPage, trail)
            .background { PlayLiveVisitMark(opened: {}, closed: { [trail] in trail.end() }) }
            .modifier(TeamTrailHosting(host: trail))
            .onChange(of: activityID, initial: true) { _, id in
                // The mode is known only after the first read; a later read changes nothing (one visit, one run).
                guard let id else { return }
                trail.start(service: service, activityID: id, done: { [weak model] in
                    guard let snapshot = model?.snapshot else { return 0 }
                    return snapshot.visibleNodes.filter { snapshot.isDone($0) }.count
                })
            }
            .onChange(of: trail.shownTeams, initial: true) { _, shown in teams = shown }
    }
}

/// Open for exactly as long as the page exists. Not onAppear / onDisappear: those also fire when a full page covers this
/// one or another tab is shown, and the run is not left then (as `L19CityVisitMark`).
private struct PlayLiveVisitMark: UIViewRepresentable {
    let opened: @MainActor () -> Void
    let closed: @MainActor () -> Void

    @MainActor final class Visit {
        let closed: @MainActor () -> Void
        var over = false
        init(closed: @escaping @MainActor () -> Void) { self.closed = closed }
    }

    func makeCoordinator() -> Visit { Visit(closed: closed) }

    func makeUIView(context: Context) -> UIView {
        let visit = context.coordinator, begin = self.opened
        // The next turn of the main queue: a SwiftUI update must not write observed state.
        Task { @MainActor in if !visit.over { begin() } }
        let view = UIView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {}

    static func dismantleUIView(_ view: UIView, coordinator: Visit) {
        coordinator.over = true
        Task { @MainActor in coordinator.closed() }
    }
}

/// 队伍: who is in the team, who has arrived and how far each one is, then the member's own actions. The parts are those of
/// the old play page (`PlayLeadBar`, `PlayLeadGatherBlock`, `LeadMemberActionsSection`); leader commands are not here.
@MainActor struct PlayLiveTeamPage: View {
    let model: PlayExperienceCoordinator
    let activityID: Int
    @Environment(\.playerGapService) private var gapService
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        List {
            if let lead = model.lead, lead.exists {
                if lead.isGathering {
                    Section { PlayLeadGatherBlock(lead: lead) }
                }
                if let line = lead.broadcast, !line.isEmpty {
                    Section("playTools.team.broadcast") { Text(verbatim: line) }
                }
                Section {
                    ForEach(lead.members) { member($0) }
                }
                if gapService != nil, !lead.meArrived || !lead.isLeader {
                    Section {
                        LeadMemberActionsSection(activityID: activityID, meArrived: lead.meArrived, showsBroadcast: !lead.isLeader,
                                                 reload: { Task { await read() } })
                    }
                }
            } else {
                Text("playx.lead.notStarted")
            }
        }
        .scrollContentBackground(.hidden)
        .background(CYColor.bgPage)
        // 到场 n/N 人 · chapter, the chapter the leader released, and 重试 after a failed read.
        .safeAreaInset(edge: .top, spacing: 0) { PlayLeadBar(model: model) }
        .refreshable { await read() }
        .navigationTitle(Text(verbatim: CheinCopy(zh: "队伍", en: "Team").text(lang)))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("play.live.team")
    }

    private func read() async { await model.probeLead(context: model.interactionContext) }

    private func member(_ member: PlayLeadProgress.Member) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
        return layout {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    if let name = member.name, !name.isEmpty { Text(verbatim: name) } else { Text("playx.player.unnamed") }
                    Text(verbatim: state(member)).font(.footnote).foregroundStyle(CYColor.textSecondary)
                }
            } icon: {
                Image(systemName: member.arrived ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(member.arrived ? CYColor.textPrimary : CYColor.textTertiary)
                    .accessibilityHidden(true)
            }
            if !typeSize.isAccessibilitySize { Spacer() }
            if let done = member.done {
                Text(verbatim: PlayLiveTeamWords.done(done).text(lang)).monospacedDigit().foregroundStyle(CYColor.textSecondary)
            }
        }
        .frame(minHeight: CYSpacing.minTouchTarget)
        .accessibilityElement(children: .combine)
    }

    /// The state in words, so it never rests on the icon alone.
    private func state(_ member: PlayLeadProgress.Member) -> String {
        let arrived = member.arrived ? CheinCopy(zh: "已到", en: "Arrived") : CheinCopy(zh: "未到", en: "Not here yet")
        guard member.isLeader else { return arrived.text(lang) }
        return CheinCopy(zh: "队长 · \(arrived.zh)", en: "Leader · \(arrived.en)").text(lang)
    }
}

/// 带队: the lead section of the old play page as it stands (start, arrive, unlock a chapter, scan a ticket, release a
/// station, settle, the group code), with its review questions and its handling of an unknown result.
@MainActor struct PlayLiveLeadPage: View {
    let model: PlayExperienceCoordinator
    @Environment(\.cheinLang) private var lang
    @Environment(\.locale) private var locale

    private var busy: Bool { model.phase == .submitting || model.leadToolBusy }

    var body: some View {
        List {
            if model.phase == .failed, let issue = model.issue { refused(issue) }
            PlayLeadSection(model: model)
        }
        // The team trail belongs to the page behind this sheet (`PlayLiveTeamVisit`), not to a row of this list.
        .environment(\.teamTrailHeldByPage, true)
        .scrollContentBackground(.hidden)
        .background(CYColor.bgPage)
        .navigationTitle(Text(verbatim: PlayLiveTeamWords.lead.text(lang)))
        .navigationBarTitleDisplayMode(.inline)
        // Closing the sheet reads the play again; a command on its way ends first.
        .interactiveDismissDisabled(busy)
        .accessibilityIdentifier("play.live.lead")
    }

    /// A refused command leaves the run to be read again before the next one. The server's sentence only when it is one
    /// for players in the page's language (`PlayServerReason`), never a code.
    private func refused(_ issue: PlayExperienceError) -> some View {
        Section {
            Group {
                if case .rejected(_, let message) = issue, let line = PlayServerReason.sentence(message, locale: locale) {
                    Text(verbatim: line)
                } else {
                    Text("playx.error")
                }
            }
            .foregroundStyle(CYColor.dangerText)
            .accessibilityIdentifier("play.live.lead.refused")
            Button { Task { await model.load() } } label: {
                Label("playx.refresh", systemImage: "arrow.clockwise").frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .leading)
            }
            .accessibilityIdentifier("play.live.lead.reload")
        }
    }
}

/// 队友位置: the old page's trail section on the trail the live page holds. Closing it changes nothing about sharing.
@MainActor struct PlayLiveTrailPage: View {
    let run: PlayLiveToolsRun
    @Environment(\.cheinLang) private var lang

    var body: some View {
        List {
            if let trail = run.trail, trail.model?.state.available == true {
                TeamTrailRows(host: trail)
            } else {
                CYEmptyState(systemImage: "location",
                             verbatimTitle: CheinCopy(zh: "现在看不到队友位置", en: "Teammates' areas can't be shown right now").text(lang))
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("play.live.trail.none")
            }
        }
        .scrollContentBackground(.hidden)
        .background(CYColor.bgPage)
        .navigationTitle(Text("playerGap.trail.title"))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("play.live.trail")
    }
}
