import CheinDesign
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// The team tools of the live play page (rows in `PlayLiveTools.swift`), on the app's existing team views and the run's
/// own `PlayExperienceCoordinator`.
enum PlayLiveTeamWords {
    /// 已到 n/N. A free-entry team never gathers, so it has no count (as in 游玩工具 队伍位置).
    static func arrived(_ lead: PlayLeadProgress) -> CheinCopy? {
        guard !lead.freeEntry, let here = lead.arrived else { return nil }
        let total = lead.total ?? lead.members.count
        return CheinCopy(zh: "已到 \(here)/\(total)", en: "\(here) of \(total) here")
    }

    static func done(_ stops: Int) -> CheinCopy {
        CheinCopy(zh: "完成 \(stops) 站", en: "\(stops) \(stops == 1 ? "stop" : "stops") done")
    }
}

/// Behind the live play page for as long as it holds the run (`L19GamesData.l19RunHost`): the two team reads
/// `PlayExperienceView` has on its page, one after each read of the play and the 4 s poll while a team exists.
@MainActor struct PlayLiveTeamHost: View {
    @ObservedObject var session: AppSession
    let scope: PlaySessionScope

    var body: some View {
        // A layout container that is always there: a view that draws nothing would never run the reads.
        ZStack {
            Color.clear
            if let runtime = session.playExperience(for: scope) {
                // Another sign-in or role has another coordinator, and with it a new run.
                PlayLiveTeamReads(model: runtime).id(ObjectIdentifier(runtime))
            }
        }
    }
}

@MainActor private struct PlayLiveTeamReads: View {
    let model: PlayExperienceCoordinator

    var body: some View {
        Color.clear
            .task(id: model.interactionContext) { await model.probeLead(context: model.interactionContext) }
            .modifier(PlayLeadProgressPollingModifier(model: model, context: model.interactionContext))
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

    private var busy: Bool { model.phase == .submitting || model.leadToolBusy }

    var body: some View {
        List {
            if model.phase == .failed, let issue = model.issue { refused(issue) }
            PlayLeadSection(model: model)
        }
        // The team trail belongs to the page behind this sheet (`PlayLiveTeamHost`), not to a row of this list.
        .environment(\.teamTrailHeldByPage, true)
        .scrollContentBackground(.hidden)
        .background(CYColor.bgPage)
        .navigationTitle(Text(verbatim: CheinCopy(zh: "带队", en: "Lead").text(lang)))
        .navigationBarTitleDisplayMode(.inline)
        // Closing the sheet reads the play again; a command on its way ends first.
        .interactiveDismissDisabled(busy)
        .accessibilityIdentifier("play.live.lead")
    }

    /// A refused command leaves the run to be read again before the next one. The server's sentence only when it is one
    /// for players (`PlayerSafeMessage`), never a code.
    private func refused(_ issue: PlayExperienceError) -> some View {
        Section {
            Group {
                if case .rejected(_, let message) = issue, let line = PlayerSafeMessage.display(message) {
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
