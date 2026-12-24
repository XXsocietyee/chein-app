import CoreLocation
import SwiftUI
import UIKit

/// Fills the existing `PlayThemePresentationReading`. Look tokens become `CYThemeLook`;
/// an unknown style stays nil, which is the legacy look.
@MainActor final class PlayThemeFactsStore: PlayThemePresentationReading {
    struct Owner: Equatable { let accountID: Int; let epoch: UInt64 }
    private let currentOwner: () -> Owner?
    private var owner: Owner?
    private var byTopic: [Int: PlayThemePresentationFacts] = [:]

    init(currentOwner: @escaping () -> Owner?) { self.currentOwner = currentOwner }

    func accept(_ result: PlayNodesResult) {
        guard let owner = currentOwner() else { self.owner = nil; byTopic.removeAll(); return }
        if self.owner != owner { byTopic.removeAll(); self.owner = owner }
        guard let topicID = result.topicID, topicID > 0 else { return }
        byTopic[topicID] = PlayThemePresentationFacts(server: result.themeFacts)
    }

    func facts(topicID: Int) -> PlayThemePresentationFacts? {
        guard topicID > 0, currentOwner() == owner else { return nil }
        return byTopic[topicID]
    }
}

extension AppSession: OrientScoreEntryProviding {
    func orientScoreLoader(topicID: Int, activityID: Int) -> (() async throws -> OrientSessionScore?)? {
        CloudB3SessionBridge.orientLoader(session: self, topicID: topicID, activityID: activityID)
    }

    func orientScoreRoundsLoader(topicID: Int, activityID: Int) -> ((Int?) async throws -> OrientScoreLoad)? {
        CloudB3SessionBridge.orientRoundsLoader(session: self, topicID: topicID, activityID: activityID)
    }
}

/// Holds the per-session readers outside `AppSession` so that glue file does not grow.
@MainActor enum CloudB3SessionBridge {
    @MainActor private final class Slot {
        weak var session: AppSession?
        let facts: PlayThemeFactsStore
        let emergency: PlayEmergencyLocationConformer
        let reviewAudit: IMReviewAuditSessionReader
        let routeMap: SquareRouteMapProvider
        init(session: AppSession) {
            self.session = session
            reviewAudit = IMReviewAuditSessionReader(session: session)
            facts = PlayThemeFactsStore(currentOwner: { [weak session] in
                guard let session, let account = session.account else { return nil }
                return PlayThemeFactsStore.Owner(accountID: account.id, epoch: session.sessionRevision)
            })
            emergency = PlayEmergencyLocationConformer()
            routeMap = SquareRouteMapProvider { [weak session] id in
                guard let session else { throw CancellationError() }
                return try await session.topicReader.topicDetailDocument(id: id)
            }
        }
    }
    private static var slots: [Slot] = []

    private static func slot(for session: AppSession) -> Slot {
        slots.removeAll { $0.session == nil }
        if let existing = slots.first(where: { $0.session === session }) { return existing }
        let created = Slot(session: session)
        slots.append(created)
        return created
    }

    static func routeMap(for session: AppSession) -> SquareRouteMapProvider { slot(for: session).routeMap }

    static func acceptNodes(_ result: PlayNodesResult, session: AppSession) {
        slot(for: session).facts.accept(result)
    }

    static func facts(for session: AppSession) -> PlayThemeFactsStore { slot(for: session).facts }

    static func emergency(for session: AppSession) -> PlayEmergencyLocationConformer { slot(for: session).emergency }

    static func reviewAudit(for session: AppSession) -> IMReviewAuditSessionReader { slot(for: session).reviewAudit }

    static func filingNumber(_ session: AppSession) async -> String? {
        let owner = session.account?.id
        do {
            let value = try await session.squareReader.aigcFilingNumber()
            guard session.account?.id == owner else { return nil }
            return value
        } catch {
            return nil
        }
    }

    static func reportUnread(_ session: AppSession) async -> Int? {
        guard let service = session.squareGovernance()?.service else { return nil }
        let access = session.squareGovernanceAccess()
        return await ReportProgressUnreadReader(service: service, token: { access.token }, accountID: { session.account?.id }).unreadCount()
    }

    static func orientLoader(session: AppSession, topicID: Int, activityID: Int) -> (() async throws -> OrientSessionScore?)? {
        guard let configuration = session.regionalConfiguration?.apiConfiguration else { return nil }
        let service = OrientSessionService(configuration: configuration, transport: session.runtimeHTTPTransport, contract: .currentC6)
        let access = session.squareGovernanceAccess()
        return OrientScoreEntryProvider(service: service, token: { access.token }).orientScoreLoader(topicID: topicID, activityID: activityID)
    }

    static func orientRoundsLoader(session: AppSession, topicID: Int, activityID: Int) -> ((Int?) async throws -> OrientScoreLoad)? {
        guard let configuration = session.regionalConfiguration?.apiConfiguration else { return nil }
        let service = OrientSessionService(configuration: configuration, transport: session.runtimeHTTPTransport, contract: .currentC6)
        let access = session.squareGovernanceAccess()
        return OrientScoreEntryProvider(service: service, token: { access.token }).orientScoreRoundsLoader(topicID: topicID, activityID: activityID)
    }

    /// `/api/city/nodes/{id}/complete`, gated by role, market and the regional route table.
    static func installChallengePOIWriter(for session: AppSession) {
        ChallengePOIWriterFactory.makeWriter = {
            ChallengePOIHTTPWriter(
                configuration: { await MainActor.run { session.regionalConfiguration?.apiConfiguration } },
                transport: session.runtimeHTTPTransport,
                tokenProvider: { await MainActor.run { session.token } },
                isRouteOpen: { await MainActor.run {
                    session.isSignedIn
                        && session.regionalConfiguration?.market == .china
                        && (session.account?.role == "player" || session.account?.role == "club")
                        && session.regionalConfiguration?.showsRoute("/api/city/nodes/{}/complete") == true
                } }
            )
        }
    }

    /// 我的项目 writes (上架 / 下架 / 删除, template library, host cancel). Installed by `L17TopicsLiveRegistration`. The
    /// factory answers with the HTTP writer only while this session is signed in, with its own token at send time;
    /// signed out (or another account's session gone) it answers the gated writer, so nothing is sent and the pages
    /// offer no write.
    static func installMyProjectMutator(for session: AppSession) {
        MyProjectMutationFactory.makeMutator = { [weak session] in
            let current: AppSession? = session
            return MyProjectMutatorInstall.mutator(signedIn: current?.isSignedIn ?? false) { () -> MyProjectMutating in
                guard let current else { return GatedMyProjectMutator() }
                return MyProjectHTTPMutator(
                    configuration: { await MainActor.run { current.regionalConfiguration?.apiConfiguration } },
                    transport: current.runtimeHTTPTransport,
                    tokenProvider: { await MainActor.run { current.isSignedIn ? current.token : nil } },
                    allowsCancelActivity: { await MainActor.run { MyProjectMutatorInstall.cancelOpen(current) } }
                )
            }
        }
    }
}

/// The pure rules behind `installMyProjectMutator` (unit-tested without a session).
@MainActor enum MyProjectMutatorInstall {
    /// The writer for the current account: `make()` while signed in, the gated writer otherwise.
    static func mutator(signedIn: Bool, make: () -> MyProjectMutating) -> MyProjectMutating {
        signedIn ? make() : GatedMyProjectMutator()
    }

    /// 取消活动 (a refund): China only, on the reviewed host, behind the refund money switch.
    static func allowsCancelActivity(market: RegionalMarket?, apiHost: String?) -> Bool {
        market == .china
            && ReviewedAreaSwitch.hostCancelRefund(apiHost: apiHost)
            && !ReleaseMoneyWriteSwitch.blocks("/api/activity/cancel")
    }

    static func cancelOpen(_ session: AppSession?) -> Bool {
        guard let session, session.isSignedIn else { return false }
        let market: RegionalMarket? = USLaunchPresentation.market(storefront: RegionalLaunchConfiguration.storefrontMarket,
                                                                  deployment: session.regionalConfiguration?.market)
        return allowsCancelActivity(market: market, apiHost: session.regionalConfiguration?.apiConfiguration?.baseURL.host)
    }
}

/// Foreground, one-shot location for the SOS copy row. It never calls
/// `requestWhenInUseAuthorization` or `startUpdatingLocation`. Not-yet-authorized returns nil.
@MainActor final class PlayEmergencyLocationConformer: NSObject, PlayEmergencyLocationProviding, @preconcurrency CLLocationManagerDelegate {
    var heldFix: () -> (latitude: Double, longitude: Double)? = { nil }
    private var manager: CLLocationManager?
    private var pending: CheckedContinuation<(latitude: Double, longitude: Double)?, Never>?
    private var pendingID: UUID?
    private var timeout: Task<Void, Never>?

    func currentCoordinate() async -> (latitude: Double, longitude: Double)? {
        if let held = heldFix(), Self.usable(held) { return held }
        guard UIApplication.shared.applicationState == .active, pending == nil,
              let purpose = Bundle.main.object(forInfoDictionaryKey: "NSLocationWhenInUseUsageDescription") as? String,
              !purpose.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              CLLocationManager.locationServicesEnabled() else { return nil }
        switch CLLocationManager.authorizationStatus() {
        case .authorizedAlways, .authorizedWhenInUse: break
        default: return nil
        }
        let id = UUID()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { reply in
                pending = reply
                pendingID = id
                let manager = CLLocationManager()
                self.manager = manager
                manager.delegate = self
                manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
                timeout = Task { [weak self] in
                    try? await Task.sleep(for: .seconds(12))
                    if self?.pendingID == id { self?.finish(nil) }
                }
                manager.requestLocation()
            }
        } onCancel: {
            Task { @MainActor [weak self] in if self?.pendingID == id { self?.finish(nil) } }
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard self.manager === manager else { return }
        guard UIApplication.shared.applicationState == .active else { finish(nil); return }
        guard let value = locations.last else { finish(nil); return }
        let coordinate = (latitude: value.coordinate.latitude, longitude: value.coordinate.longitude)
        finish(Self.usable(coordinate) ? coordinate : nil)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError _: Error) {
        guard self.manager === manager else { return }
        finish(nil)
    }

    private func finish(_ value: (latitude: Double, longitude: Double)?) {
        let reply = pending
        pending = nil
        pendingID = nil
        timeout?.cancel()
        timeout = nil
        manager?.delegate = nil
        manager = nil
        reply?.resume(returning: value)
    }

    private static func usable(_ value: (latitude: Double, longitude: Double)) -> Bool {
        value.latitude.isFinite && value.longitude.isFinite && !(value.latitude == 0 && value.longitude == 0)
    }
}
