import L19Games
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// A shop stop of a running play (free explore, mode 2): the store page `SessionPlayRuntimeView` hosts, opened from the
/// live run's station page. The page asks for this store's consent before the redemption code; the code is the one of
/// the registration the play was opened from (票夹 开始游戏), read through the ticket wallet's own code page.
@MainActor struct PlayLiveShopStop: View {
    @ObservedObject var session: AppSession
    let scope: PlaySessionScope
    let nodeID: Int
    let run: PlayExperienceCoordinator
    @Environment(\.l19PlayRegistration) private var registration
    @State private var model: PlayStoreDayCoordinator?
    @State private var resolved = false
    @State private var showingStation = false

    /// The rule of the older play page (`PlayExperienceView.freeStoreDestination`): every free-explore stop.
    static func isShop(mode: Int?) -> Bool { mode == 2 }

    /// Nil until the run was read. A locked stop keeps the station page, which says why it is locked.
    static func opens(nodeID: Int, in snapshot: PlaySnapshot?) -> Bool? {
        guard let snapshot else { return nil }
        guard isShop(mode: snapshot.result.mode), let node = snapshot.visibleNodes.first(where: { $0.id == nodeID }) else { return false }
        return !snapshot.isLocked(node) && !snapshot.isStoryLocked(node)
    }

    var body: some View {
        Group {
            if let model {
                PlayStoreDayMerchantView(model: model, makeExternalMaps: session.platformConsumers.mapsFactory,
                                         mediaScope: session.platformConsumers.scope,
                                         verificationCode: codePage, openStation: { showingStation = true })
            } else if resolved {
                // The store page is not available to this session: the station page still records the visit.
                PlayLiveStationPage(session: session, scope: scope, nodeID: nodeID, opensShop: false)
            } else {
                ProgressView()
            }
        }
        .navigationDestination(isPresented: $showingStation) {
            PlayLiveStationPage(session: session, scope: scope, nodeID: nodeID, opensShop: false)
        }
        .onAppear {
            guard !resolved else { return }
            model = session.playStoreDay(scope: scope, nodeID: nodeID, registrationID: registration ?? 0,
                evidence: PlayStoreDayDeviceEvidence(makeDevice: {
                    session.playDevice(scope: scope, nodeID: nodeID, lifetime: run.makeInteractionLifetime()) }))
            resolved = true
        }
        // The station page pushed over this one keeps the store page; it reads again when the player is back.
        .onDisappear { if !showingStation { model?.invalidate() } }
    }

    /// Nil without a registration: the store page then says where to open the play from.
    private var codePage: (@MainActor () -> AnyView)? {
        guard let registration else { return nil }
        return { AnyView(PlayLiveShopCode(model: session.makeVerificationCodeCoordinator(target: .init(kind: .ticket, id: registration)))) }
    }
}

/// The redemption code itself. The player tapped 出示核销码 and agreed, so the code is asked for at once.
@MainActor private struct PlayLiveShopCode: View {
    @State private var model: VerificationCodeCoordinator

    init(model: VerificationCodeCoordinator) {
        _model = State(initialValue: model)
    }

    var body: some View {
        VerificationCodeView(model: model)
            .task { if model.phase == .review { await model.present() } }
    }
}
