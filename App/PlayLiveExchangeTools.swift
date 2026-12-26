import CheinDesign
import L19Games
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// The tools of a run that concern the other teams (`PlayLiveTools.swift` lists them, `L19LiveTools.swift` draws the rows).
/// Every page is the app's existing view on its existing coordinator. A row stands only after the server's answer for
/// this run names what its page shows.
extension PlayLiveTools {
    // MARK: 物资交换

    /// Only while the team's run names another team or an exchange.
    func tradeTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard run.exchange.hasTrade else { return nil }
        return L19LiveTool(id: .trade, title: Self.words("playTeam.trade"), symbol: "arrow.left.arrow.right")
    }

    func tradePage(_ session: AppSession, _ run: PlayLiveToolsRun) -> AnyView? {
        AnyView(PlayLiveTradePage(page: run.exchange.team, imageReader: session.journeyNarrativeImageReader))
    }

    // MARK: 共同方案

    /// Only while the team's run shares its world with other teams and names a plan.
    func plansTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard run.exchange.hasPlans else { return nil }
        return L19LiveTool(id: .plans, title: Self.words("共同方案"), symbol: "checklist")
    }

    func plansPage(_ session: AppSession, _ run: PlayLiveToolsRun, _ runtime: PlayExperienceCoordinator) -> AnyView? {
        guard case .activity(let activityID) = run.scope else { return nil }
        return AnyView(PlayLiveSharedPlansPage { [weak session, weak runtime] shown in
            session?.playSharedPlanLifecycle(activityID: activityID, presentationCurrent: {
                shown() && runtime?.available == true && runtime?.hasCurrentMediaSnapshot == true
            })
        })
    }

    // MARK: 我的角色卡

    /// As the old 游玩工具 row: only a route that gives the player attributes, and only where the session may read the card.
    func characterTool(_ session: AppSession, _ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard let snapshot = run.runtime?.snapshot, !PlayJournal.attributes(in: snapshot).isEmpty,
              Self.characterCard(session, run) != nil else { return nil }
        return L19LiveTool(id: .character, title: Self.words("characterCard.title"), symbol: "person.crop.circle")
    }

    func characterPage(_ session: AppSession, _ run: PlayLiveToolsRun) -> AnyView? {
        Self.characterCard(session, run).map { AnyView(PlayLiveCharacterPage(session: session, card: $0)) }
    }

    /// The factory call of `SessionPlayRuntimeView` (`characterReadback`).
    private static func characterCard(_ session: AppSession, _ run: PlayLiveToolsRun) -> CharacterCardReadback? {
        guard let topicID = run.topicID, topicID > 0 else { return nil }
        var activityID: Int?
        if case .activity(let id) = run.scope { activityID = id }
        return session.characterCardReadback(topicID: topicID, activityID: activityID, scope: run.scope)
    }

    // MARK: 联系主办 / 联系商家

    /// Only while the server gives a number for this run. The server says whose it is: the host's, or the shop's of the
    /// current stop. The number itself is never shown.
    func contactTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard let contact = run.exchange.contact else { return nil }
        return L19LiveTool(id: .contact, title: Self.contactTitle(contact),
                           subtitle: contact.name.isEmpty ? nil : CheinCopy(zh: contact.name, en: contact.name), symbol: "phone")
    }

    func contactPage(_ run: PlayLiveToolsRun) -> AnyView? {
        AnyView(PlayLiveContactPage(run: run.exchange))
    }

    static func contactTitle(_ contact: PlayContact) -> CheinCopy {
        contact.merchant ? words("playTools.contact.merchant") : words("playTools.contact.host")
    }
}

/// What these tools know about one run. `look` is called once per read of the play and asks again, because offers
/// appear while the run goes on. The reads are the ones the hosted views make themselves.
@MainActor @Observable final class PlayLiveExchangeRun {
    /// The team's state of the run (`GET api/game/session/view`), shared with the exchange page.
    let team = PlayTeamBackpackPage()
    /// The session can open the plans of this run (its reads and its safe storage are there).
    private(set) var plansOpen = false
    /// Who the player may call (`GET api/play/contact`). Nil when the server gives no number.
    private(set) var contact: PlayContact?
    @ObservationIgnored private var contactStop: Int?
    @ObservationIgnored private var tradeSeen = false
    @ObservationIgnored private var plansSeen = false

    /// The team's things of this run. Nil for a run that is not a team's; a failed read keeps the last one.
    var teamBag: PlayThemeBackpack? { if case .loaded(let snapshot) = team.read { return snapshot.backpack }; return nil }

    /// A failed read keeps the row, and the page says what failed.
    var hasTrade: Bool {
        switch team.read {
        case .loaded(let snapshot):
            let trade = snapshot.trade
            tradeSeen = !trade.tradeTargets.isEmpty || !trade.tradeRows.isEmpty
        case .hidden: tradeSeen = false
        case .failed: break
        }
        return tradeSeen
    }

    /// The plans of a shared world only: other runs have no such page.
    var hasPlans: Bool {
        switch team.read {
        case .loaded(let snapshot):
            plansSeen = Self.sharesPlans(snapshot)
        case .hidden: plansSeen = false
        case .failed: break
        }
        return plansSeen && plansOpen
    }

    private static func sharesPlans(_ snapshot: PlayTeamBackpackSnapshot) -> Bool {
        snapshot.view["worldMode"].text == "WORLD_SHARED" && snapshot.view["world"]["plans"].array?.isEmpty == false
    }

    /// Called while a view draws: nothing observed is written before the task runs.
    func look(session: AppSession, scope: PlaySessionScope, snapshot: PlaySnapshot) {
        let gap = PlayRuntimeGapBridge.binding(session: session, scope: scope, topicID: snapshot.result.topicID)
        let stop = PlayTaskSummaryPresentation(snapshot: snapshot).currentNodeID ?? 0
        // As `PlayContactReader`: one read per current stop. Without a number it is asked again with the next read.
        if stop != contactStop || contact == nil { Task { await readContact(gap, stop: stop) } }
        if case .activity(let activityID) = scope {
            team.stops = snapshot.visibleNodes.compactMap { (node: PlayNode) -> PlayThemeRouteNodeRef? in
                node.playerName.map { PlayThemeRouteNodeRef(nodeId: node.id, name: $0) }
            }
            Task {
                await team.reload(gap)
                guard case .loaded(let snapshot) = team.read, Self.sharesPlans(snapshot) else { return }
                plansOpen = session.playSharedPlanLifecycle(activityID: activityID, presentationCurrent: { true }) != nil
            }
        }
    }

    private func readContact(_ gap: PlayRuntimeGapProduction?, stop: Int) async {
        // The shop of the stop before is not offered while the new one is asked for.
        if stop != contactStop { contact = nil }
        contactStop = stop
        guard let gap, let client = gap.client() else { return }
        let answer = await PlayContact.read(client: client, scope: gap.scope, currentNodeID: stop)
        guard contactStop == stop else { return }
        // A text without a digit is no number to call.
        contact = answer.flatMap { $0.phone.contains(where: \.isNumber) ? $0 : nil }
    }
}

/// `PlayTeamBackpackSections` with its host, as `PlayThemeBackpackView` mounts them: the team's things, the hints of its
/// tasks, the other teams, the exchanges and their preview.
@MainActor private struct PlayLiveTradePage: View {
    let page: PlayTeamBackpackPage
    let imageReader: (any RetainedPublicImageReading)?
    @Environment(\.playRuntimeGap) private var runtimeGap
    @Environment(\.cheinLang) private var lang

    var body: some View {
        List {
            if case .hidden = page.read {
                CYEmptyState(systemImage: "arrow.left.arrow.right",
                             verbatimTitle: CheinCopy(zh: "现在没有可以交换的队伍", en: "No team to exchange with right now").text(lang))
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("play.live.trade.none")
            }
            PlayTeamBackpackSections(page: page, imageReader: imageReader)
        }
        .modifier(PlayTeamBackpackHost(page: page))
        .scrollContentBackground(.hidden)
        .background(CYColor.bgPage)
        .refreshable { await page.reload(runtimeGap) }
        .cyPageTitle("playTeam.trade")
        .accessibilityIdentifier("play.live.trade")
    }
}

/// `PlaySharedPlanLifecycleView` on the session's own coordinator, with the visits of `PlaySharedPlanLifecycleEntry`: leaving
/// the page or the app ends the visit, coming back reads again. That entry's page for a missing coordinator names
/// technical conditions, so the page says here in plain words that the plans cannot be shown.
/// The session opens these plans for reading only (`playSharedPlanLifecycle`, `canWrite`), so no task page is handed over.
@MainActor private struct PlayLiveSharedPlansPage: View {
    let make: (_ shown: @escaping () -> Bool) -> PlaySharedPlanLifecycle?
    @Environment(\.scenePhase) private var scenePhase
    @State private var visit: UUID?
    @State private var flow: PlaySharedPlanLifecycle?

    var body: some View {
        Group {
            if let flow, let visit, flow.isCurrent {
                PlaySharedPlanLifecycleView(model: flow).id(visit)
            } else if visit != nil {
                CYEmptyState(systemImage: "person.3", "共同方案暂不可用", messageIdentifier: "play.live.plans.unavailable",
                             actionTitle: "playx.backpack.retry", actionIdentifier: "play.live.plans.retry", kind: .failure) { begin() }
            } else {
                CYSkeleton(variant: .row, label: "sharedPlan.loading").padding(.horizontal, CYSpacing.pageHorizontal)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CYColor.bgPage)
        .cyPageTitle("共同方案")
        .onAppear { if scenePhase == .active { begin() } }
        .onChange(of: scenePhase) { _, phase in if phase == .active { begin() } else { end() } }
        .onDisappear { end() }
    }

    private func begin() {
        end()
        let issued = UUID()
        visit = issued
        flow = make { visit == issued }
    }

    private func end() {
        visit = nil
        flow?.suspend()
        flow = nil
    }
}

/// `CharacterCardReadbackView` keeps the card it was opened with: the view reads once, and ends that card when it goes,
/// so a redraw must not hand it another one.
@MainActor private struct PlayLiveCharacterPage: View {
    let session: AppSession
    @State private var card: CharacterCardReadback

    init(session: AppSession, card: CharacterCardReadback) {
        self.session = session
        _card = State(initialValue: card)
    }

    var body: some View { CharacterCardReadbackView(session: session, model: card) }
}

/// `PlayToolsContactSection`, the row of the old 游玩工具: it asks first, then hands the call to the phone.
@MainActor private struct PlayLiveContactPage: View {
    let run: PlayLiveExchangeRun
    @Environment(\.cheinLang) private var lang

    var body: some View {
        List {
            if let contact = run.contact {
                PlayToolsContactSection(contact: contact)
            } else {
                CYEmptyState(systemImage: "phone",
                             verbatimTitle: CheinCopy(zh: "现在没有可以拨打的电话", en: "No number to call right now").text(lang))
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("play.live.contact.none")
            }
        }
        .scrollContentBackground(.hidden)
        .background(CYColor.bgPage)
        .navigationTitle(Text(verbatim: (run.contact.map { PlayLiveTools.contactTitle($0) } ?? CheinCopy(zh: "联系", en: "Contact")).text(lang)))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("play.live.contact")
    }
}
