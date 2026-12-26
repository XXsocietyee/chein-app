import CheinRoute
import SwiftUI
import UIKit

/// G7/G8 player routes. Each section renders nothing unless the shipped China composition
/// built the player grant for this viewer. Money and club host-only routes have no view here.
private struct PlayerGapServiceKey: EnvironmentKey { static let defaultValue: PlayerGapService? = nil }
extension EnvironmentValues {
    /// Injected once by `SessionRootView`; fixtures and non-China builds leave it nil, so every gap section hides.
    var playerGapService: PlayerGapService? {
        get { self[PlayerGapServiceKey.self] }
        set { self[PlayerGapServiceKey.self] = newValue }
    }
}

extension AppSession {
    var playerGapService: PlayerGapService? {
        guard let context = currentRuntimeDependencyContext, composition.playerWriteGrant(context) != nil else { return nil }
        let epoch = context.session.epoch, account = context.session.accountID
        return PlayerGapService(baseURL: context.baseURL, accountID: account, token: { [weak self] in
            guard let now = self?.currentRuntimeDependencyContext, now.session.epoch == epoch,
                  now.session.accountID == account else { return nil }
            return now.session.token
        }, transport: runtimeHTTPTransport)
    }
}

// MARK: official events

/// Which half of the signup command a host draws. `.all` keeps the single-section layout (fixtures, sheets).
enum OfficialSignupCommandPart: Equatable {
    case all, action, recovery

    func shows(_ phase: OfficialSignupCommandFlow.Phase) -> Bool {
        switch self {
        case .all: return true
        case .recovery: return OfficialSignupCommandPart.isRecovery(phase)
        case .action: return !OfficialSignupCommandPart.isRecovery(phase)
        }
    }

    /// MP `recoveryShown`: an UNKNOWN request or a terminal result not yet confirmed.
    static func isRecovery(_ phase: OfficialSignupCommandFlow.Phase) -> Bool {
        switch phase {
        case .unknown, .settled: return true
        case .idle, .busy, .storageError: return false
        }
    }
}

/// `official-detail` doSignup through the SIGNUP command with a kept request id.
struct OfficialSignupCommandSection: View {
    @Environment(\.playerGapService) private var service
    let eventID: Int
    var onSettled: () -> Void = {}
    /// PC-C-4-1: false while a 安全须知 is shown and not yet checked (MP toast 请先勾选安全须知).
    var consented = true
    /// K50-P03: the detail page draws the recovery card at the top (MP od-root first child) and the
    /// signup button in 参与情况; both parts share the page's flow so they show one request.
    var part: OfficialSignupCommandPart = .all
    var sharedFlow: OfficialSignupCommandFlow? = nil
    @Environment(\.locale) private var locale
    @State private var ownFlow: OfficialSignupCommandFlow?
    private var flow: OfficialSignupCommandFlow? { sharedFlow ?? ownFlow }
    /// Counts server-settled outcomes so the haptic follows the confirmed result, never the tap.
    @State private var appliedCount = 0
    @State private var rejectedCount = 0

    var body: some View {
        Group {
            if let flow {
                content(flow)
            }
        }
        .cyHaptic(.success, trigger: appliedCount)
        .cyHaptic(.warning, trigger: rejectedCount)
        .task(id: eventID) {
            guard sharedFlow == nil else { ownFlow = nil; return }
            guard let service = service, let account = service.accountID else { ownFlow = nil; return }
            ownFlow = OfficialSignupCommandFlow(service: service, store: OfficialSignupCommandDefaultsStore(), accountID: account, eventID: eventID)
        }
    }

    @ViewBuilder private func content(_ flow: OfficialSignupCommandFlow) -> some View {
        if part.shows(flow.phase) {
            phaseContent(flow)
        } else if part == .action {
            // The request card sits at the top of the page; say so instead of leaving 参与情况 empty.
            Text("official.signupRecovery.pointer")
                .font(.footnote).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("gap.signup.recoveryPointer")
        }
    }

    @ViewBuilder private func phaseContent(_ flow: OfficialSignupCommandFlow) -> some View {
        let copy = CoreLoopCopy(locale: locale)
        VStack(alignment: .leading, spacing: 8) {
            switch flow.phase {
            case .idle:
                Button("playerGap.signup.submit") { run { await flow.start() } }
                    .buttonStyle(CYPillButtonStyle(style: .primary, fullWidth: true))
                    .disabled(!consented)
                    .accessibilityIdentifier("gap.signup.submit")
                if !consented {
                    Text("official.safetyNotice.required").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                }
            case .busy:
                // mp-states r3: MP official-detail keeps the 报名 button busy while the SIGNUP command runs; say what is happening.
                ProgressView { Text("playerGap.signup.busy") }
                    .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                    .accessibilityIdentifier("gap.signup.busy")
            case .unknown:
                requestIDRow(flow.requestID, copy: copy)
                if let message = flow.failureMessage, !message.isEmpty {
                    Text(verbatim: message).cyText(.meta).foregroundStyle(CYColor.dangerText)
                        .accessibilityIdentifier("gap.signup.serverMessage")
                }
                Text("playerGap.signup.unknown").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                VStack(alignment: .leading, spacing: 8) {
                    Button { run { await flow.query() } } label: { Text("playerGap.signup.queryOriginal") }
                        .accessibilityIdentifier("gap.signup.query")
                    Button { run { await flow.retry() } } label: { Text("playerGap.signup.retryOriginal") }
                        .accessibilityIdentifier("gap.signup.retry")
                    Button(role: .destructive) { run { await flow.cancel() } } label: {
                        Text("playerGap.signup.stopOriginal")
                    }
                    .accessibilityIdentifier("gap.signup.cancel")
                    Text("playerGap.signup.stopNote")
                        .font(.footnote).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("gap.signup.cancelNote")
                }
                .buttonStyle(CYPillButtonStyle(style: .secondary))
            case .settled(let state, let message):
                requestIDRow(flow.requestID, copy: copy)
                settled(state, message: message)
                if flow.safetyBlocked { Text("playerGap.signup.safetyBlocked").cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                Button { flow.acknowledge() } label: { Text("playerGap.signup.acknowledge") }
                    .buttonStyle(CYPillButtonStyle(style: .secondary, fullWidth: true))
                    .accessibilityIdentifier("gap.signup.acknowledge")
            case .storageError:
                Text("playerGap.signup.storageError").cyText(.meta).foregroundStyle(CYColor.dangerText)
            }
        }
    }

    /// Recovery card: the kept request id, and a local-only copy of it.
    @ViewBuilder private func requestIDRow(_ id: String?, copy: CoreLoopCopy) -> some View {
        if let id, !id.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: id)
                    .font(.footnote.monospaced())
                    .textSelection(.enabled)
                    .accessibilityIdentifier("gap.signup.requestId")
                Button {
                    UIPasteboard.general.setItems([["public.utf8-plain-text": id]],
                                                  options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
                } label: {
                    Text("playerGap.signup.copyRequest")
                }
                .buttonStyle(CYPillButtonStyle(style: .secondary, fullWidth: true))
                .accessibilityIdentifier("gap.signup.copyRequest")
            }
        }
    }

    @ViewBuilder private func settled(_ state: OfficialSignupReceipt.State, message: String?) -> some View {
        switch state {
        case .applied: Label("playerGap.signup.applied", systemImage: "checkmark.circle.fill").foregroundStyle(CYColor.successText)
        case .cancelled: Text("playerGap.signup.cancelled").foregroundStyle(CYColor.textSecondary)
        case .rejected:
            if let message, !message.isEmpty { Text(verbatim: message).foregroundStyle(CYColor.dangerText) }
            else { Text("playerGap.signup.rejected").foregroundStyle(CYColor.dangerText) }
        }
    }

    private func run(_ work: @escaping @MainActor () async -> OfficialSignupReceipt.State?) {
        Task {
            guard let state = await work() else { return }
            if case .applied = state { appliedCount += 1 }
            if case .rejected = state { rejectedCount += 1 }
            // R7-PC-C4-4: MP official-detail/index.js:604-610 asks to be reminded of the activity start right after
            // a successful signup. iOS asks for notification permission once, only while it is still undetermined.
            if case .applied = state { try? await NativeNotificationPermissionAdapter().requestFromUserAction() }
            onSettled()
        }
    }
}

/// BL-41 roam passport official-events card. `onPassportPlayTap('event')`: one open event navigates to
/// `official-detail?id=`; several open the roam official-task list (`openRoamTasks`).
struct OfficialRoamActiveCardView: View {
    @Environment(\.playerGapService) private var service
    /// Host-supplied destination for the card's tap; nil keeps the card as a plain label.
    var destination: ((Int?) -> AnyView)? = nil
    @State private var card: OfficialRoamActiveCard?

    var body: some View {
        Group {
            if let card {
                if let destination {
                    NavigationLink { destination(card.eventID) } label: { label(card) }
                        .accessibilityIdentifier("gap.roamEvents")
                } else {
                    label(card).accessibilityIdentifier("gap.roamEvents")
                }
            }
        }
        .task { card = await service?.activeOfficialForRoam() }
    }

    private func label(_ card: OfficialRoamActiveCard) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("playerGap.roamEvents.title").cyText(.cardTitle)
            if card.count > 1 { Text("playerGap.roamEvents.many \(card.firstTitle) \(card.count)").cyText(.meta) }
            else { Text("playerGap.roamEvents.one \(card.firstTitle)").cyText(.meta) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Where the BL-41 card leads: the one open event's detail, or (several open) the roam official-task list.
/// Same session-reader guard as `RoamOfficialTasksDestination`; a stale reader shows the changed state.
@MainActor struct RoamActiveOfficialEventDestination: View {
    @EnvironmentObject private var session: AppSession
    let roamReader: any RoamExperienceReading
    let eventID: Int?
    var body: some View {
        if let eventID {
            if ObjectIdentifier(roamReader) == ObjectIdentifier(session.roamExperienceReader), roamReader.identity != nil {
                OfficialEventDetailView(id: eventID, reader: session.officialEventReader, actions: session.officialActionCoordinator)
                    .id(session.sessionRevision)
            } else { RouteUnavailableState(identifier: "roam.tasks.changed", title: Text("roam.tasks.changed")) }
        } else {
            RoamOfficialTasksDestination(roamReader: roamReader)
        }
    }
}

/// QA-259 (owner 12-19 #1): the CheinUI roam passport 官方活动 tile (`CheinSessionPage.roamOfficialEvent`). As MP
/// `pages/roam/index.js` onPassportPlayTap('event'): a live `api/official/active-for-roam` read; one open event opens its
/// official detail, otherwise the 官方活动 list. ui-3 standard (12-23): both are the native pages, `official-detail`
/// with the event id (L11 live read) and `activity-list` (HTML home-search/zzz-a1-1219f.js :227-239), never the old
/// mini-program screens. Pushed in the passport's lane stack, they join it and keep its back and swipe-back.
@MainActor struct RoamPassportOfficialEventEntry: View {
    @EnvironmentObject private var session: AppSession
    private enum Phase: Equatable { case loading, event(Int), list }
    @State private var phase: Phase = .loading

    var body: some View {
        Group {
            switch phase {
            case .loading:
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            case .event(let id):
                CheinRoutedPage(id: "official-detail", params: ["id": String(id)])
            case .list:
                CheinRoutedPage(id: "activity-list")
            }
        }
        .task(id: session.sessionRevision) {
            let card = await session.playerGapService?.activeOfficialForRoam()
            guard !Task.isCancelled else { return }
            if let id = card?.eventID { phase = .event(id) } else { phase = .list }
        }
    }
}

// MARK: team

/// l-misc team invite mini-program code. Only for a member of a recruiting team.
struct TeamInviteQRSection: View {
    @Environment(\.playerGapService) private var service
    let teamID: Int
    /// C-D10: the team-detail sheet reads the code as it opens (MP openInviteQr); the inline section waits for a tap.
    var loadsOnAppear = false
    @State private var view: TeamInviteQRView?
    @State private var loading = false
    @State private var imageAttempt = 0
    @State private var copiedToast: String?

    var body: some View {
        if service != nil {
            VStack(alignment: .leading, spacing: 8) {
                switch view {
                case .ready(let qr, let code)?:
                    // mp-states r3: the code image resolves; a failed image is the MP inline 加载失败 · 重试, never an endless spinner.
                    CYAsyncImage(url: qr) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFit()
                        } else if phase.error != nil {
                            CYSectionFailure {
                                Text("playerGap.teamQR.failed")
                            } actions: {
                                Button("action.retry") { imageAttempt += 1 }
                                    .accessibilityIdentifier("gap.teamQR.imageRetry")
                            }
                        } else {
                            ProgressView { Text("cy.state.loading") }
                        }
                    }
                        .id(imageAttempt)
                        .frame(maxWidth: 180, maxHeight: 180)
                        .accessibilityLabel(G1TJ.text("g1tj.team.qrImage"))  // MP aria-label 队伍小程序码
                    // r8 C-D11-r7 (MP team/detail 邀请卡 保存图片): in-page notice, then add to Photos.
                    TeamInviteImageSaveRow(imageURL: qr)
                    codeLine(code)
                case .code(let code)?:
                    codeLine(code)
                case .error(let message)?:
                    // mp-states r3: reason and retry in one row (MP cy-inline-error), not a grey line above a separate button.
                    CYSectionFailure {
                        if let message, !message.isEmpty { Text(verbatim: message) } else { Text("playerGap.teamQR.failed") }
                    } actions: {
                        Button("action.retry") { load() }
                            .disabled(loading)
                            .accessibilityIdentifier("gap.teamQR.retry")
                    }
                case nil:
                    EmptyView()
                }
                if loading, view == nil {
                    // k60-states #176 (P42): the invite card's own placeholder while the code is read, not a centred spinner.
                    CYSkeleton(variant: .card, label: "cy.state.loading")
                        .accessibilityIdentifier("gap.teamQR.loading")
                }
                if !failed, !loadsOnAppear || view == nil {
                    Button("playerGap.teamQR.load") { load() }
                    .disabled(loading)
                    .buttonStyle(CYPillButtonStyle(style: .secondary, fullWidth: true))
                    .accessibilityIdentifier("gap.teamQR.load")
                }
            }
            .task { if loadsOnAppear, view == nil { load() } }
        }
    }

    private var failed: Bool { if case .error? = view { return true }; return false }

    private func load() {
        guard !loading, let service = service else { return }
        loading = true
        Task { view = await service.teamInviteQRCode(teamID: teamID); loading = false }
    }

    /// MP team/detail `tm-qr__code`: 加入码 · code · 复制; a tap copies it and toasts 加入码已复制.
    private func codeLine(_ code: String) -> some View {
        Button {
            UIPasteboard.general.setItems([["public.utf8-plain-text": code]],
                                          options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(300)])
            copiedToast = G1TJ.string("g1tj.team.codeCopied")
        } label: {
            LabeledContent {
                HStack(spacing: CYSpacing.sm) {
                    Text(verbatim: code).cyText(.numericBody)
                    G1TJ.text("g1tj.team.copy").foregroundStyle(.tint)
                }
            } label: { Text("playerGap.teamQR.code") }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(G1TJ.text("g1tj.team.copyCode \(code)"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("gap.teamQR.copyCode")
        .cyToast(verbatimMessage: $copiedToast)
    }
}

private struct TeamTrailHeldByPageKey: EnvironmentKey { static let defaultValue = false }
private struct TeamTrailOnPageKey: EnvironmentKey { static let defaultValue: TeamTrailHost? = nil }
extension EnvironmentValues {
    /// The trail a page with a run map holds (`TeamTrailRunMap`): the section on that page shows it and runs none of its own.
    var teamTrailOnPage: TeamTrailHost? {
        get { self[TeamTrailOnPageKey.self] }
        set { self[TeamTrailOnPageKey.self] = newValue }
    }
    /// The page itself holds the team trail and shows it in its own place, so a section on that page neither draws nor
    /// runs a second one.
    var teamTrailHeldByPage: Bool {
        get { self[TeamTrailHeldByPageKey.self] }
        set { self[TeamTrailHeldByPageKey.self] = newValue }
    }
}

/// Round 9 m2 #2, narrowed: teammates only (never other teams on the activity). Consent first; polling only
/// while the player shares, the app is foreground, and location is already granted. Each sync uploads at most
/// one coarse 500 m area, and only while a teammate also shares.
///
/// As a section of its own it also holds its trail (`TeamTrailHost`), so leaving the screen ends it. A page that holds the
/// trail itself sets `teamTrailHeldByPage` and shows `TeamTrailRows` where it wants, or hands its trail over in
/// `teamTrailOnPage` and leaves the rows here.
struct TeamTrailSection: View {
    @Environment(\.playerGapService) private var service
    @Environment(\.teamTrailHeldByPage) private var heldByPage
    @Environment(\.teamTrailOnPage) private var pageTrail
    let activityID: Int
    /// Count of done nodes on the run (`team-trail.js` `done()`).
    var done: () -> Int = { 0 }
    @State private var host = TeamTrailHost()

    var body: some View {
        if !heldByPage {
            if let pageTrail {
                TeamTrailRows(host: pageTrail)
            } else {
                TeamTrailRows(host: host)
                    .task(id: activityID) { await host.run(service: service, activityID: activityID, done: done) }
                    .modifier(TeamTrailHosting(host: host))
                    .onDisappear { host.end() }
            }
        }
    }
}

/// What `TeamTrailHost` samples with. The app's is `TeamTrailForegroundRecorder`.
@MainActor protocol TeamTrailRecording: AnyObject {
    var points: [TeamTrailPoint] { get }
    func start()
    func stop()
}

extension TeamTrailForegroundRecorder: TeamTrailRecording {}

/// One visit's team trail: its read, its recorder, the sync loop and the end of sharing. Whoever holds the visit owns it
/// (the live play page, or the section that stands alone); the rows only show it, so a row or a sheet that goes away
/// changes nothing here.
@MainActor @Observable final class TeamTrailHost {
    private(set) var model: TeamTrailModel?
    /// O5: the player left the team; nothing more is uploaded from this visit.
    private(set) var left = false
    /// The consent sheet opened by itself on this visit (see `TeamTrailRows`).
    @ObservationIgnored var consentAsked = false
    private var sceneActive = false
    @ObservationIgnored private let recorder: any TeamTrailRecording
    @ObservationIgnored private let access: () -> LocationAccess
    @ObservationIgnored private var visit: Task<Void, Never>?

    init(recorder: (any TeamTrailRecording)? = nil, access: (() -> LocationAccess)? = nil) {
        self.recorder = recorder ?? TeamTrailForegroundRecorder()
        self.access = access ?? { TeamTrailForegroundRecorder.access }
    }

    /// L01-039: never upload for a player who has not decided, even when the server's default says share.
    var recording: Bool { sceneActive && !left && model?.canRun == true && model?.needsConsent == false }

    /// The teammates a map may show now: only while this player shares.
    var shownTeams: [TeamTrailTeam] {
        guard !left, let model, model.canRun else { return [] }
        return model.teams
    }

    /// A page's visit: runs until `end()`, whatever is on the screen meanwhile. One visit, one run.
    func start(service: PlayerGapService?, activityID: Int, done: @escaping () -> Int) {
        guard visit == nil else { return }
        visit = Task { [weak self] in await self?.run(service: service, activityID: activityID, done: done) }
    }

    /// Reads the trail, then syncs until the task that runs it is cancelled.
    func run(service: PlayerGapService?, activityID: Int, done: @escaping () -> Int) async {
        guard !Task.isCancelled else { return }
        guard activityID > 0, let service else { model = nil; return }
        let trail = TeamTrailModel(service: service, activityID: activityID, access: access)
        model = trail
        await trail.load()
        var wait = TeamTrailModel.interval
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(wait))
            // O9: no isAuthorized guard here — a revoked permission or an expiry must reach `tick`, which ends
            // sharing and revokes on the server; `wantsTick` also keeps a pending revoke retrying.
            // O5: nothing more after leaving the team (leaving calls `finish()`).
            // A revoke still owed (for example after the time ran out and the row asks again) keeps retrying.
            guard !Task.isCancelled, !left, sceneActive,
                  trail.session.revokePending || (trail.wantsTick && !trail.needsConsent) else { continue }
            let ok = await trail.tick(points: recorder.points, done: done())
            // Also without a view on screen to see the change: sampling ends with the sharing it was for.
            if !recording { recorder.stop() }
            wait = ok ? TeamTrailModel.interval : min(wait * 2, TeamTrailModel.maxInterval)
        }
    }

    /// Sampling follows `recording`.
    func follow() { if recording { recorder.start() } else { recorder.stop() } }

    /// The model dropped what it held; the sampler drops its points with it.
    func purge() { recorder.stop() }

    func scene(active: Bool) {
        sceneActive = active
        // Back from Settings with location turned off: stop sharing now, not on the next 12 s tick.
        guard active, let model, model.canRun else { return }
        if !access().isGranted {
            recorder.stop()
            Task { await model.stopSharing(.permissionRevoked) }
        } else if model.remaining() == 0 {
            // The time ran out while the app was away: end now too. An expired `tick` sends only the stop.
            recorder.stop()
            Task { await model.tick(points: [], done: 0) }
        }
    }

    func teamLeft() {
        guard !left else { return }
        left = true
        finish()
    }

    /// The visit is over: the page of the run has gone, or the section that stood alone.
    func end() {
        visit?.cancel()
        finish()
    }

    private func finish() {
        recorder.stop()
        if let model { Task { await model.finish() } }
    }
}

/// What a `TeamTrailHost` hears from the app, on the view that holds it: never on a row of a page-held trail.
struct TeamTrailHosting: ViewModifier {
    let host: TeamTrailHost
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onChange(of: scenePhase, initial: true) { _, phase in host.scene(active: phase == .active) }
            .onChange(of: host.recording, initial: true) { _, _ in host.follow() }
            .onChange(of: host.model?.purgeGeneration ?? 0) { _, _ in host.purge() }
            .onReceive(NotificationCenter.default.publisher(for: .cheinTeamLeft)) { _ in host.teamLeft() }
    }
}

/// The trail as the player sees it: the consent question, the indicator, the teammates and the share buttons.
struct TeamTrailRows: View {
    let host: TeamTrailHost
    /// PLAY-r8-1 (MP AUDIT-1122 L01-039): the share switch starts off; only the player's own choice turns it on.
    @State private var share = false
    /// Native r2 city run map: mirrors this section's last team read onto the map (no extra request).
    @Environment(\.cityOrientationTeamsSink) private var teamsSink

    /// mp-journey r3: the consent sheet (`teamConsent`), opened by itself at most once per entry and only before the
    /// player has decided; later (time ran out) only the row asks.
    @State private var consentShown = false
    /// G8 tools_popups #25 (MP index.js:5875-5889): closing the sheet without 开始 decides nothing, so it asks again.
    @State private var consentDecided = false

    var body: some View {
        let model = host.model
        Group {
            if let model, model.state.available {
                VStack(alignment: .leading, spacing: 8) {
                    if model.needsConsent {
                        // mp-journey r3: MP m-consent is a popup; the row only reopens it.
                        Button { share = false; consentShown = true } label: {
                            Label("playerGap.trail.title", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                        }
                        .accessibilityIdentifier("gap.trail.open")
                    } else if model.state.share {
                        if !TeamTrailForegroundRecorder.isAuthorized {
                            Text("playerGap.trail.needsLocation").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                        }
                        if model.showsSharingIndicator {
                            // O9: visible while anything is recorded or shared; minutes left until it ends by itself.
                            TimelineView(.periodic(from: .now, by: 30)) { _ in
                                Label {
                                    Text("playerGap.trail.sharingArea \(Int(((model.remaining() ?? 0) / 60).rounded(.up)))")
                                } icon: { Image(systemName: "location.fill") }
                                .cyText(.meta).foregroundStyle(CYColor.textSecondary)
                            }
                            .accessibilityIdentifier("gap.trail.sharingIndicator")
                        }
                        ForEach(model.teams) { team in
                            HStack {
                                Text(verbatim: Self.initial(team)).cyText(.label)
                                Text(verbatim: team.name).cyText(.meta)
                                Spacer()
                                if team.done > 0 { Text("playerGap.trail.done \(team.done)").cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                            }
                        }
                        Button("playerGap.trail.stop") { Task { await model.consent(false) } }
                            .buttonStyle(CYPillButtonStyle(style: .tertiary))
                    } else {
                        Button("playerGap.trail.start") { Task { if await UsageConsentLocationGate.ensure() { await model.consent(true) } } }
                            .buttonStyle(CYPillButtonStyle(style: .secondary))
                    }
                }
            }
        }
        .onChange(of: model?.needsConsent == true, initial: true) { _, needs in
            // Mid-run (the player already chose on this entry) the row asks; the sheet never opens by itself.
            guard needs, !host.consentAsked, model?.decidedThisEntry != true else { return }
            host.consentAsked = true
            consentShown = true
        }
        .onAppear {
            // Back on the page with the choice still open: ask again (MP resets `_teamConsentAsked` on close).
            if !host.consentAsked, model?.needsConsent == true, model?.decidedThisEntry != true { host.consentAsked = true; consentShown = true }
        }
        .sheet(isPresented: $consentShown, onDismiss: {
            if !consentDecided { host.consentAsked = false }
            consentDecided = false
            share = false // the switch starts off every time the sheet opens
        }) {
            if let model { consentSheet(model) }
        }
        .onChange(of: model?.state.share == true ? (model?.teams ?? []) : [], initial: true) { _, teams in teamsSink?(teams) }
    }

    /// The teammate's avatar initial: the first character of the nickname (the row has no avatar image).
    static func initial(_ team: TeamTrailTeam) -> String {
        if !team.initial.isEmpty { return team.initial }
        return team.name.trimmingCharacters(in: .whitespaces).first.map(String.init) ?? "·"
    }

    /// MP `team-consent`, teammates only: title 队友位置 · 让队友看到我的大致位置 switch (off) · 开始.
    /// Dragging it away decides nothing.
    private func consentSheet(_ model: TeamTrailModel) -> some View {
        NavigationStack {
            ScrollView {
                CYGroupedCard {
                    Toggle("playerGap.trail.share", isOn: $share)
                        .accessibilityIdentifier("gap.trail.share")
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x4)
            }
            .cyLiquidCanvas()
            .navigationTitle(Text("playerGap.trail.title"))
            .navigationBarTitleDisplayMode(.inline)
            .cyBottomCTA {
                Button {
                    consentDecided = true
                    consentShown = false
                    // Read before the sheet closes: closing it sets the switch back to off.
                    let choice = share
                    Task {
                        if choice, await !UsageConsentLocationGate.ensure() { return }
                        await model.consent(choice)
                    }
                } label: {
                    Text("playerGap.trail.confirm")
                }
                .buttonStyle(CYDSButtonStyle(kind: .primary))
                .accessibilityIdentifier("gap.trail.confirm")
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}

// MARK: club lead (member)

/// `leadArrive` and the member broadcast. Leader tools (start, unlock, release, scan, settle) stay hidden.
struct LeadMemberActionsSection: View {
    @Environment(\.playerGapService) private var service
    @Environment(\.locale) private var locale
    let activityID: Int
    let meArrived: Bool
    /// The leader has its own broadcast in the lead section, so it gets only the located check-in.
    var showsBroadcast = true
    var reload: () -> Void = {}
    @State private var askLocation = false
    @State private var busy = false
    @State private var text = ""
    @State private var message: String?

    var body: some View {
        if service != nil, activityID > 0 {
            VStack(alignment: .leading, spacing: 8) {
                if !meArrived {
                    Button("playerGap.lead.arrive") { askLocation = true }
                        .disabled(busy)
                        .buttonStyle(CYPillButtonStyle(style: .primary, fullWidth: true))
                        .accessibilityIdentifier("gap.lead.arrive")
                }
                if showsBroadcast {
                    TextField("playerGap.lead.broadcastPlaceholder", text: $text, axis: .vertical)
                    Button("playerGap.lead.broadcast") { broadcast() }
                        .disabled(busy || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .buttonStyle(CYPillButtonStyle(style: .secondary, fullWidth: true))
                }
                if let message { Text(verbatim: message).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
            }
            .cyDialogSheet("playerGap.lead.arriveTitle", isPresented: $askLocation, titleVisibility: .visible) {
                Button("playerGap.lead.arriveConfirm") { arrive() }
            } message: { Text("playerGap.lead.arriveMessage") }
        }
    }

    private func arrive() {
        guard let service = service, !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            let provider = RuntimeNativeLocationProvider(enabled: true)
            guard let fix = try? await RoamDeviceFixGCJ.currentGCJ02Fix(provider: provider) else {
                message = appLocalized("playerGap.lead.noLocation", locale: locale); return
            }
            let reply = await service.leadArrive(activityID: activityID, latitude: fix.coordinate.latitude, longitude: fix.coordinate.longitude)
            message = PlayServerReason.line(reply.message, own: appLocalized(reply.data != nil ? "playerGap.lead.arrived" : "playerGap.lead.retry", locale: locale), locale: locale)
            if reply.data != nil { reload() }
        }
    }

    private func broadcast() {
        guard let service = service, !busy else { return }
        busy = true
        let sent = text
        Task {
            defer { busy = false }
            let reply = await service.leadBroadcast(activityID: activityID, text: sent)
            message = PlayServerReason.line(reply.message, own: appLocalized(reply.data != nil ? "playerGap.lead.broadcasted" : "playerGap.lead.retry", locale: locale), locale: locale)
            if reply.data != nil { text = ""; reload() }
        }
    }
}

// MARK: profile

/// BL-71 personal invite code from `data.qr` only, plus the latest join record.
struct PlayerCodeAndJoinSection: View {
    @Environment(\.playerGapService) private var service
    @Environment(\.locale) private var locale
    @State private var qr: URL?
    @State private var join: RegistrationJoinInfo?
    @State private var loading = false
    @State private var failed = false
    @State private var showInviteCard = false

    var body: some View {
        if service != nil {
            VStack(alignment: .leading, spacing: 8) {
                if let join, join.hasJoin {
                    LabeledContent("playerGap.join.title") { Text(verbatim: join.title ?? "#\(join.id)") }
                }
                codeState
                inviteCopy
            }
            .task {
                guard let service = service else { return }
                if qr == nil && !loading { await loadCode() }
                if let account = service.accountID { join = await service.joinInfo(memberID: account) }
            }
        } else {
            // mp-states r3: MP scene-share-invite cy-empty 二维码暂时不可用 when no code source exists.
            CYEmptyState(systemImage: "qrcode", "playerGap.playerCode.unavailable")
                .accessibilityIdentifier("gap.playerCode.unavailable")
        }
    }

    /// mp-states r3: MP `subpackageMember/components/cy/scene-share-invite/index.wxml:4-21` — the code loads on
    /// open (正在加载邀请二维码 · 加载完成后即可扫码邀请好友), a failed read is cy-error 个人码加载失败 · 重新生成.
    @ViewBuilder private var codeState: some View {
        if let qr {
            // mp-states r3: MP scene-share-invite wxml:17-19 — a code image that will not load is
            // cy-error 二维码加载失败 · 重新生成 (was an endless spinner).
            CYAsyncImage(url: qr) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFit()
                        .frame(maxWidth: 180, maxHeight: 180)
                        .accessibilityLabel(Text("playerGap.playerCode.image"))
                } else if phase.error != nil {
                    ContentUnavailableView {
                        Label("playerGap.playerCode.imageFailed", systemImage: "qrcode")
                    } description: {
                        Text("playerGap.playerCode.failedHint")
                    } actions: { CYStateActions {
                        Button(action: regenerate) { Text("playerGap.playerCode.retry") }
                            .buttonStyle(.cy(.secondary, fullWidth: false))
                            .accessibilityIdentifier("gap.playerCode.regenerate")
                    } }
                    .accessibilityIdentifier("gap.playerCode.imageFailed")
                } else {
                    ProgressView { Text("playerGap.playerCode.loading") }
                        .frame(maxWidth: 180, maxHeight: 180)
                }
            }
        } else if failed && !loading {
            ContentUnavailableView {
                Label("playerGap.playerCode.failed", systemImage: "qrcode")
            } description: {
                Text("playerGap.playerCode.failedHint")
            } actions: { CYStateActions {
                Button(action: retry) { Text("playerGap.playerCode.retry") }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .accessibilityIdentifier("gap.playerCode.load")
            } }
            .accessibilityIdentifier("gap.playerCode.failed")
        } else {
            VStack(spacing: 4) {
                ProgressView { Text("playerGap.playerCode.loading") }
                Text("playerGap.playerCode.loadingHint")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("gap.playerCode.loading")
        }
    }

    /// mp-mine-b r3: MP `scene-share-invite/index.wxml:23-28` — under the code, 邀请好友一起探索城市 ·
    /// 分享城瘾给你的好友，一起发现城市里的新玩法。 then 分享链接. The app shares the personal code once it is ready.
    @ViewBuilder private var inviteCopy: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("playerGap.invite.title")
                .font(.headline)
            Text("playerGap.invite.description")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        if let scan = inviteScanURL {
            // The server image above can be a WeChat code from `/api/user/player-code`.
            // This local QR is the one an iPhone camera can scan (`pages/index/index?inviter=`).
            TopicShareScanMark(shareURLString: scan.absoluteString)
            Button { showInviteCard = true } label: {
                Label("playerGap.invite.share", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.secondary))
            .accessibilityIdentifier("gap.playerCode.share")
            .cyLayeredSheet(isPresented: $showInviteCard, detents: [.large]) {
                PlayerShareCardSheet(
                    content: inviteCard(scan),
                    titleKey: "playerGap.invite.title",
                    saveKey: "playerShare.session.save",
                    backKey: "action.done",
                    showsCopy: true
                )
            }
        }
    }

    /// MP `subpackageMember` profile `goInvite` / `scene-share-invite`. The saved card uses this URL, not the server image.
    private var inviteScanURL: URL? {
        guard let service, let account = service.accountID, let link = MemberInviteShareLink(userID: String(account)) else { return nil }
        return PlayerShareScanLink.https(link.path)
    }

    private func inviteCard(_ scan: URL) -> CYShareCardContent {
        CYShareCardContent(
            kind: .activity,
            eyebrow: appLocalized("playerShare.inviteEyebrow", locale: locale),
            title: appLocalized("playerGap.invite.title", locale: locale),
            subtitle: appLocalized("playerGap.invite.description", locale: locale),
            showsPlace: false,
            artSeed: scan.absoluteString,
            artSymbol: "person.badge.plus",
            brand: appLocalized("share.card.brand", locale: locale),
            mpRouteArt: true,
            scanURL: scan
        )
    }

    private func retry() {
        guard !loading else { return }
        Task { await loadCode() }
    }

    private func regenerate() {
        guard !loading else { return }
        qr = nil
        Task { await loadCode() }
    }

    private func loadCode() async {
        guard let service = service else { return }
        loading = true
        failed = false
        let code = await service.playerCode()
        qr = code
        failed = code == nil
        loading = false
    }
}

// MARK: city

/// OFF-FAV-01 favorites "nodes" tab: one full read.
struct CityFavoriteNodesSection: View {
    @Environment(\.playerGapService) private var service
    @State private var nodes: [CityFavoriteNode]?
    @State private var failed = false
    /// MP mylike 据点 (A4-01): 取消收藏 asks first, then drops the row only when the server says `favorited == false`.
    @State private var pendingRemoval: CityFavoriteNode?
    @State private var removing: Int?
    @State private var removalFailed: Int?
    @State private var removalMessage: String?

    var body: some View {
        if service != nil {
            Section("playerGap.cityFavorites.title") {
                if let nodes {
                    // mp-settings r3: MP mylike.wxml 据点 — cy-empty 暂无收藏的据点 (system empty view), list, then 已加载全部据点.
                    if nodes.isEmpty {
                        CYEmptyState(systemImage: "mappin.slash", "playerGap.cityFavorites.empty")
                            .accessibilityIdentifier("playerGap.cityFavorites.empty")
                    }
                    ForEach(nodes) { node in
                        // r8 A4-01 (MP mylike.wxml:43 bindtap goNode → subpackageRoam/poi-detail?poiId=): the row opens the place.
                        NavigationLink {
                            MPReviewedPageScreen(page: "subpackageRoam/poi-detail/index", query: ["poiId": String(node.id), "name": node.name])
                        } label: { row(node) }
                            .accessibilityHint(Text("fixr8.favorites.node.openHint"))
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button("playerGap.cityFavorites.remove", role: .destructive) { pendingRemoval = node }
                                    .disabled(removing != nil)
                            }
                            .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                // r9 A4-04b: MP mylike.wxml:49-53 分享据点 (open-type="share").
                                R9PublicShareButton(url: PublicContentShareLink.poi(id: node.id),
                                                    copyText: PublicContentShareLink.poiCopyText(id: node.id),
                                                    identifier: "favorites.node.share")
                            }
                            .contextMenu {
                                R9PublicShareButton(url: PublicContentShareLink.poi(id: node.id),
                                                    copyText: PublicContentShareLink.poiCopyText(id: node.id),
                                                    identifier: "favorites.node.share")
                                Button("playerGap.cityFavorites.remove", systemImage: "star.slash", role: .destructive) { pendingRemoval = node }
                                    .disabled(removing != nil)
                            }
                    }
                    if !nodes.isEmpty {
                        Text("playerGap.cityFavorites.end").font(.footnote).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .accessibilityIdentifier("playerGap.cityFavorites.end")
                    }
                } else if failed {
                    // Missing state: say what failed, then 重试 (44 pt). ds-consistency r3 run 68: the kit section error.
                    CYInlineError(text: Text("playerGap.cityFavorites.loadFailed"), retryTitle: "playerGap.retry", retryIdentifier: "playerGap.cityFavorites.retry") { Task { await load() } }
                        .accessibilityIdentifier("playerGap.cityFavorites.failed")
                } else {
                    // k60-states #176 (P42): first load is the section's own row skeleton.
                    CYSkeleton(variant: .row, label: "playerGap.cityFavorites.loading")
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier("playerGap.cityFavorites.loading")
                }
            }
            .task { await load() }
            .cyDialogSheet(Text("playerGap.cityFavorites.removeTitle"), isPresented: Binding(get: { pendingRemoval != nil }, set: { if !$0 { pendingRemoval = nil } }),
                                titleVisibility: .visible, presenting: pendingRemoval) { node in
                Button("playerGap.cityFavorites.remove", role: .destructive) { Task { await remove(node) } }
                Button("action.cancel", role: .cancel) { pendingRemoval = nil }
            } message: { node in Text(verbatim: node.name) }
        }
    }

    private func row(_ node: CityFavoriteNode) -> some View {
        HStack(spacing: CYSpacing.md) {
            Group {
                if let cover = node.cover.flatMap(URL.init(string:)), cover.scheme == "https" {
                    CYAsyncImage(url: cover) { $0.resizable().scaledToFill() } placeholder: { CYColor.bgSurfaceSubtle }
                } else {
                    // MP mylike.wxml:42 cover default `/pages/mylike/images/mer1.jpg`.
                    MPAsset.BannerCover.pagesMylikeImagesMer1.resizable().scaledToFill()
                }
            }
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: node.name.isEmpty ? "—" : node.name).cyText(.cardTitle).cyWrapText()
                if let address = node.address, !address.isEmpty { Text(verbatim: address).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                if removing == node.id { ProgressView().controlSize(.small) }
                if removalFailed == node.id {
                    if let removalMessage, !removalMessage.isEmpty {
                        Text(verbatim: removalMessage).cyText(.meta).foregroundStyle(CYColor.dangerText)
                            .accessibilityIdentifier("playerGap.cityFavorites.serverMessage")
                    } else {
                        Text("playerGap.cityFavorites.removeFailed").cyText(.meta).foregroundStyle(CYColor.dangerText)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("playerGap.cityFavorites.row.\(node.id)")
    }

    private func load() async {
        failed = false
        let read = await service?.favoriteCityNodes()
        nodes = read; failed = read == nil
    }

    private func remove(_ node: CityFavoriteNode) async {
        pendingRemoval = nil
        guard removing == nil, let service else { return }
        removing = node.id; removalFailed = nil; removalMessage = nil
        let reply = await service.postCityNodeFavorite(poiID: node.id)
        removing = nil
        if case .ok(let data, _) = reply, let favorited = data["favorited"].bool {
            if favorited == false { nodes?.removeAll { $0.id == node.id } }
            else { await load() }
        } else {
            removalFailed = node.id
            removalMessage = reply.message
        }
    }
}

/// BL-69 merchant public page node with its favorite toggle; no node hides the block.
struct MerchantCityNodeFavoriteRow: View {
    @Environment(\.playerGapService) private var service
    let merchantID: Int
    @State private var node: CityMerchantNode?
    @State private var favorited = false
    @State private var busy = false
    @State private var failed = false
    @State private var failureMessage: String?

    var body: some View {
        Group {
            if let node {
                HStack {
                    Label { Text(verbatim: node.name) } icon: { Image(systemName: "mappin.circle") }
                    Spacer()
                    Button { toggle(node.poiID) } label: {
                        Image(systemName: favorited ? "star.fill" : "star")
                            .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(busy)
                    .accessibilityLabel(Text(favorited ? "playerGap.node.unfavorite" : "playerGap.node.favorite"))
                }
                if failed {
                    if let failureMessage, !failureMessage.isEmpty {
                        Text(verbatim: failureMessage).cyText(.meta).foregroundStyle(CYColor.dangerText)
                            .accessibilityIdentifier("playerGap.node.serverMessage")
                    } else {
                        Text("playerGap.node.failed").cyText(.meta).foregroundStyle(CYColor.dangerText)
                    }
                }
            }
        }
        .task(id: merchantID) {
            node = await service?.merchantCityNode(merchantID: merchantID)
            favorited = node?.favorited ?? false
        }
    }

    private func toggle(_ poiID: Int) {
        guard let service = service, !busy else { return }
        busy = true; failed = false; failureMessage = nil
        Task {
            let reply = await service.postCityNodeFavorite(poiID: poiID)
            if case .ok(let data, _) = reply, let value = data["favorited"].bool {
                favorited = value
            } else {
                failed = true
                failureMessage = reply.message
            }
            busy = false
        }
    }
}

// MARK: media, cards, publish, club

/// U02-05 node image credit: attribution only; a failed or unreviewed read draws nothing.
struct AssetCreditText: View {
    @Environment(\.playerGapService) private var service
    let reference: String
    @State private var credit: String?

    var body: some View {
        Group {
            if let credit { Text(verbatim: credit).cyText(.caption).foregroundStyle(CYColor.textSecondary) }
        }
        .task(id: reference) { credit = await service?.assetCredit(reference: reference) }
    }
}

/// BL-79 object-card rename. MP `onRenameSubmit`: a refused save shows the server sentence, or
/// 改名没成功，请稍后重试 when there is none and on `successStatusAbnormal`. A dropped request (`fail`)
/// is 网络异常，请重试. Success stays 已改名.
struct ObjectCardRenameButton: View {
    @Environment(\.playerGapService) private var service
    @Environment(\.locale) private var locale
    let cardID: Int
    let title: String
    var renamed: (String) -> Void = { _ in }
    @State private var editing = false
    @State private var draft = ""
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        if service != nil, cardID > 0 {
            Button { draft = title; error = nil; editing = true } label: { Image(systemName: "pencil") }
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
                .accessibilityLabel(Text("playerGap.card.rename"))
                // OCARDS-4 (MP object-cards wxml:91 改名 sheet): 64-char field with count, inline server error, 保存.
                .cyLayeredSheet(isPresented: $editing) {
                    ObjectCardRenameSheetView(initialName: draft, errorMessage: error, isSaving: busy,
                                              onSave: { save($0) }, onClose: { editing = false })
                }
        }
    }

    private func save(_ text: String) {
        guard let service = service, !busy else { return }
        draft = text
        error = nil
        busy = true
        Task {
            defer { busy = false }
            switch await service.renameObjectCard(id: cardID, title: text) {
            case .renamed(let saved): renamed(saved); editing = false
            case .dropped:
                error = appLocalized("playerGap.card.renameNetwork", locale: locale)
            case .failed(let message):
                let sentence = message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                error = sentence.isEmpty ? appLocalized("playerGap.card.renameFailed", locale: locale) : sentence
            }
        }
    }
}

/// Activity publish entry gate: 200 allows; 403 shows the server reason.
struct ActivityPublishPrecheckGate<Content: View>: View {
    @Environment(\.playerGapService) private var service
    var merchantHost = false
    @ViewBuilder let content: () -> Content
    @State private var result: ActivityPublishPrecheck?
    @State private var showsSignIn = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Group {
            if service == nil { content() }
            else {
                switch result {
                case .allowed?: content()
                case .denied(let reason)?:
                    // MP `pages/publish/activity/index.wxml:16` cy-empty 暂时不能发布活动 · deniedReason · cta 返回.
                    ContentUnavailableView { Label("playerGap.publish.denied", systemImage: "lock") } description: {
                        if let reason, !reason.isEmpty { Text(verbatim: reason) }
                    } actions: { CYStateActions {
                        Button("action.back") { dismiss() }
                            .buttonStyle(.cy(.secondary, fullWidth: false))
                            .accessibilityIdentifier("playerGap.publish.back")
                    } }
                case .signInRequired?:
                    // C-A5: MP 登录后发布活动 + 去登录.
                    ContentUnavailableView {
                        Label("playerGap.publish.signIn", systemImage: "person.crop.circle")
                    } actions: { CYStateActions {
                        Button("action.goSignIn") { showsSignIn = true }.buttonStyle(.cyPrimary)
                            .accessibilityIdentifier("playerGap.publish.goSignIn")
                    } }
                    .cySheet(isPresented: $showsSignIn) { Group { LoginView(intent: .player) }.cySheet(detents: [.large]) }
                case .failed(let message)?:
                    ContentUnavailableView { Label("playerGap.publish.failed", systemImage: "exclamationmark.triangle") } description: {
                        if let message, !message.isEmpty { Text(verbatim: message) }
                    } actions: { CYStateActions {
                        // MP `:13` cy-error load-failure 暂时无法确认身份 · accessError · 重试.
                        Button("playerGap.retry") { Task { await check() } }
                            .buttonStyle(.cy(.secondary, fullWidth: false))
                            .accessibilityIdentifier("playerGap.publish.retry")
                    } }
                case nil:
                    ProgressView { Text("cy.state.loading") }
                }
            }
        }
        .task { await check() }
    }

    private func check() async {
        guard let service = service else { return }
        result = nil
        result = await service.publishPrecheck(merchantHost: merchantHost)
    }
}

/// Club post like readback after a like whose outcome was not confirmed.
struct ClubPostLikeStateButton: View {
    @Environment(\.playerGapService) private var service
    let postID: Int
    let clubID: Int
    var resolved: (ClubPostLikeState) -> Void = { _ in }
    @State private var message: LocalizedStringKey?
    @State private var busy = false

    var body: some View {
        if service != nil {
            VStack(alignment: .leading, spacing: 4) {
                Button("playerGap.like.check") {
                    guard let service = service, !busy else { return }
                    busy = true
                    Task {
                        defer { busy = false }
                        if let state = await service.clubPostLikeState(postID: postID, clubID: clubID) {
                            message = state.isLiked ? "playerGap.like.liked" : "playerGap.like.notLiked"; resolved(state)
                        } else { message = "playerGap.like.unresolved" }
                    }
                }
                .disabled(busy)
                .accessibilityIdentifier("gap.like.check")
                if let message { Text(message).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
            }
        }
    }
}

/// §27.6 request a host for a waitlisted ticket. The result is the reread reservation state.
struct ClubHostRequestButton: View {
    @Environment(\.playerGapService) private var service
    @Environment(\.locale) private var locale
    let activityID: Int
    let ticketID: Int
    var reload: () -> Void = {}
    @State private var busy = false
    @State private var message: String?

    var body: some View {
        if service != nil, activityID > 0, ticketID > 0 {
            VStack(alignment: .leading, spacing: 4) {
                Button("playerGap.host.request") {
                    guard let service = service, !busy else { return }
                    busy = true
                    Task {
                        let reply = await service.requestHost(activityID: activityID, ticketID: ticketID)
                        if reply.data == nil { message = reply.message ?? appLocalized("playerGap.host.unavailable", locale: locale) }
                        busy = false; reload()
                    }
                }
                .disabled(busy)
                .buttonStyle(CYPillButtonStyle(style: .secondary, fullWidth: true))
                .accessibilityIdentifier("gap.host.request")
                if let message { Text(verbatim: message).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
            }
        }
    }
}
