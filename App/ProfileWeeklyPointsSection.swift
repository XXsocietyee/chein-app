import SwiftUI
import Observation

@MainActor struct ProfileWeeklyPointsAccess {
    let reader: any ProfileWeeklyPointsReading
    let owner: SocialAccountIdentity
    func owns(memberID: Int, accountReader: any SocialAccountReading, isCurrent: Bool) -> Bool {
        memberID > 0 && owner.accountID == memberID && accountReader.identity == owner && isCurrent
    }
}

@MainActor @Observable final class ProfileWeeklyPointsScreenModel {
    enum State: Equatable { case unavailable, loading, failed, signInFailed, signIn, changed, content(ProfileWeeklyPoints) }
    private let reader: any ProfileWeeklyPointsReading
    private let isCurrent: @MainActor () -> Bool
    private var loadedIdentity: ProfileReadIdentity?
    private var storedState: State = .loading
    private var generation: UInt64 = 0
    private(set) var visible = false
    private var active = true
    @ObservationIgnored private var task: Task<Void, Never>?
    var identity: ProfileReadIdentity? { reader.identity }
    var state: State {
        guard visible, active, isCurrent() else { return .changed }
        guard reader.identity != nil else { return .signIn }
        guard reader.isConfigured else { return .unavailable }
        guard loadedIdentity == reader.identity else { return .loading }
        return storedState
    }
    init(reader: any ProfileWeeklyPointsReading, isCurrent: @escaping @MainActor () -> Bool) {
        self.reader = reader; self.isCurrent = isCurrent
    }
    func appear(active: Bool) {
        if visible {
            if self.active != active { sceneChanged(active: active) }
            return
        }
        visible = true; self.active = active; refresh()
    }
    func disappear() { visible = false; retire() }
    func sceneChanged(active: Bool) {
        self.active = active
        if active && visible { refresh() } else { retire() }
    }
    func refresh() {
        guard visible, active else { return }
        task?.cancel()
        task = Task { @MainActor [weak self] in await self?.reload() }
    }
    private func retire() {
        generation &+= 1; task?.cancel(); task = nil; loadedIdentity = nil; storedState = .loading
    }
    func reload() async {
        guard !Task.isCancelled, visible, active, isCurrent() else { return }
        generation &+= 1; let capturedGeneration = generation
        loadedIdentity = nil; storedState = .loading
        guard let captured = reader.identity, reader.isConfigured else { return }
        func current() -> Bool {
            !Task.isCancelled && visible && active && isCurrent() && generation == capturedGeneration &&
                reader.isConfigured && reader.identity == captured
        }
        do {
            let value = try await reader.weeklyPoints()
            guard current() else { return }
            loadedIdentity = captured; storedState = .content(value)
        } catch {
            guard current(), !(error is CancellationError) else { return }
            loadedIdentity = captured
            // A 401 on this read is the metrics error 登录未成功, not the page sign-in gate.
            storedState = error as? APIError == .unauthorized ? .signInFailed : .failed
        }
    }
}

@MainActor struct ProfileWeeklyPointsEntry: View {
    let memberID: Int
    let accountReader: any SocialAccountReading
    let access: ProfileWeeklyPointsAccess
    let isCurrent: @MainActor () -> Bool
    var body: some View {
        if access.owns(memberID: memberID, accountReader: accountReader, isCurrent: isCurrent()) {
            let revision = accountReader.presentationRevision
            ProfileWeeklyPointsSection(reader: access.reader, isCurrent: {
                isCurrent() && accountReader.identity == access.owner &&
                    accountReader.presentationRevision == revision && access.reader.identity?.accountID == memberID &&
                    access.reader.identity?.epoch == access.owner.epoch
            }).id("\(memberID)-\(access.owner.epoch)-\(revision)-\(ObjectIdentifier(access.reader))")
        }
    }
}

@MainActor struct ProfileWeeklyPointsSection: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    /// Signed out 登录: the sign-in sheet over the page (nil = no dead button).
    private var signInAction: (() -> Void)? { rootSignIn.signedOutAction(fallback: rootTabSwitch) }
    @State private var model: ProfileWeeklyPointsScreenModel
    init(reader: any ProfileWeeklyPointsReading, isCurrent: @escaping @MainActor () -> Bool) {
        _model = State(initialValue: .init(reader: reader, isCurrent: isCurrent))
    }
    var body: some View {
        Section {
            // One stable child owns the lifecycle, including loading and unavailable states.
            VStack(alignment: .leading, spacing: 10) {
                switch model.state {
                case .loading:
                    CYSkeleton(variant: .row, label: "profile.loading")
                        .accessibilityIdentifier("profile.weekly.loading")
                case .unavailable:
                    ContentUnavailableView("profile.weekly.unavailable", systemImage: "exclamationmark.circle")
                        .accessibilityIdentifier("profile.weekly.unavailable")
                case .signIn:
                    // pages/member/index: signed out is 登录后查看我的主页, cta 登录.
                    ContentUnavailableView {
                        Label("fixr9.ap.mine.signedOutTitle", systemImage: "person.crop.circle")
                    } actions: { CYStateActions {
                        if let signIn = signInAction {
                            Button("mp.common.signIn", action: signIn)
                                .buttonStyle(.cy(.primary))
                                .accessibilityIdentifier("profile.weekly.signIn.action")
                        }
                    } }
                    .accessibilityIdentifier("profile.weekly.signIn")
                case .changed:
                    ContentUnavailableView("social.changed", systemImage: "arrow.triangle.2.circlepath")
                        .accessibilityIdentifier("profile.weekly.changed")
                case .signInFailed:
                    ContentUnavailableView {
                        Label("profile.selfOrders.signIn.title", systemImage: "exclamationmark.triangle")
                            .accessibilityIdentifier("profile.weekly.error")
                    } description: {
                        Text(verbatim: locale.pick("请重新进入小程序", "Open the mini program again."))
                    } actions: { CYStateActions {
                        Button("growth.retry") { model.refresh() }
                            .buttonStyle(.cy(.secondary))
                            .accessibilityIdentifier("profile.weekly.retry")
                    } }
                case .failed:
                    ContentUnavailableView {
                        Label("profile.selfGrowth.failed", systemImage: "exclamationmark.triangle")
                            .accessibilityIdentifier("profile.weekly.error")
                    } description: {
                        EmptyView()
                    } actions: { CYStateActions {
                        Button("growth.retry") { model.refresh() }
                            .buttonStyle(.cy(.secondary))
                            .accessibilityIdentifier("profile.weekly.retry")
                    } }
                case .content(let value):
                    statistics(value)
                }
            }
            .onAppear { model.appear(active: scenePhase == .active) }
            .onDisappear { model.disappear() }
            .onChange(of: scenePhase) { _, phase in model.sceneChanged(active: phase == .active) }
            .onChange(of: model.identity) { _, _ in model.refresh() }
        }
    }

    /// Achievements at de13d8e3: title 总积分排名, then 本周获得 +N.
    /// TOP0% or userRank 0 paints 0. A blank percentage stays blank. A real week total of 0 stays +0.
    @ViewBuilder private func statistics(_ value: ProfileWeeklyPoints) -> some View {
        LabeledContent {
            Text(verbatim: rankLine(value)).monospacedDigit()
        } label: {
            Text("总积分排名")
        }
        .accessibilityIdentifier("profile.weekly.rank")
        LabeledContent {
            Text(verbatim: pointsLine(value.weekPoints)).monospacedDigit()
        } label: {
            Text(verbatim: locale.pick("本周获得", "Earned this week"))
        }
        .accessibilityIdentifier("profile.weekly.points")
    }

    /// Live sheet: `+{{pointsStat.weekPoints}}`. A negative count is not a real week total, so it stays blank.
    private func pointsLine(_ weekPoints: Int) -> String {
        weekPoints < 0 ? "" : "+\(weekPoints)"
    }

    /// Live `rankDisplay.no`: blank stays blank; the unranked sentinel paints 0; any other percentage is shown as sent.
    private func rankLine(_ value: ProfileWeeklyPoints) -> String {
        let rank = value.rankPercentage.trimmingCharacters(in: .whitespacesAndNewlines)
        if rank.isEmpty { return "" }
        if rank == "TOP0%" || value.userRank == 0 { return "0" }
        return rank
    }
}
