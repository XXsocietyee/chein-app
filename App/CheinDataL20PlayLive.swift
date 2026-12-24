import Foundation
import CheinRoute
import L19Games
import L04Passport
import L20Play
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Live data for lane L20 (CheinUI `L20PlayData`), built from what the old `ChallengePOIHostView`
/// (`pages/play/poi-challenge`) used: `session.roamReader.roamNodeDetail(id:)` for the place,
/// `session.makeChallengePOIPhotoUploader(poiID:)` for the on-site photo, and
/// `ChallengePOISubmitModel` + `ChallengePOIWriterFactory.makeWriter()` with a one-shot GCJ-02 fix for
/// `POST /api/city/nodes/{id}/complete`. No new endpoints; the writer stays gated exactly as before.
@MainActor final class L20PlayLive: L20PlayData {
    private weak var session: AppSession?
    /// The last read of each place, so the complete call uses the same radius / option ids as the page.
    private var details: [Int: RoamNodeDetail] = [:]

    init(session: AppSession) {
        self.session = session
    }

    var l20SignedIn: Bool { session?.isSignedIn ?? false }

    /// citynode-code is open for this player (the same answer as the place detail's `codeOpen`).
    var l20CodeOpen: Bool { CheinData.resolve(L04CityCodeData.self)?.isOpen ?? false }

    // MARK: Place

    func l20PoiNode(id: Int) async -> CheinLoad<L20PoiNode> {
        guard let session, id > 0 else { return .empty }
        do {
            let detail: RoamNodeDetail = try await session.roamReader.roamNodeDetail(id: id)
            // MP `_load`: another node on a 200 is 地点暂时打不开 and a retry would not change it.
            guard detail.poiId == id else { return .empty }
            details[id] = detail
            return .loaded(Self.node(detail))
        } catch is CancellationError {
            return .failed(message: ChallengePOIRules.networkFailureNotice)
        } catch {
            if ChallengePOIRules.loadRetryable(error) {
                return .failed(message: ChallengePOIRules.networkFailureNotice)
            }
            return .empty
        }
    }

    private static func node(_ detail: RoamNodeDetail) -> L20PoiNode {
        let quiz: Bool = detail.isQuiz
        let availability: L20PoiAvailability
        if detail.status != 1 {
            availability = .notOpen
        } else if !quiz && !detail.photoRequired {
            availability = .notConfigured
        } else {
            availability = .open
        }
        let options: [L20PoiOption] = quiz ? detail.quizOptions.map { L20PoiOption(id: $0.id, text: $0.text) } : []
        let requirement: String? = detail.photoRequireDesc?.trimmingCharacters(in: .whitespacesAndNewlines)
        return L20PoiNode(
            id: detail.poiId,
            name: detail.name,
            address: (detail.merchantAddress ?? detail.description ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            photoRequired: detail.photoRequired,
            photoRequirement: (requirement?.isEmpty ?? true) ? nil : requirement,
            question: quiz ? (detail.questionName ?? "") : "",
            options: options,
            completed: detail.completed,
            availability: availability,
            latitude: detail.coordinate?.latitude,
            longitude: detail.coordinate?.longitude,
            badgeCode: detail.badgeCode
        )
    }

    // MARK: Photo

    func l20PoiUploadPhoto(id: Int, jpeg: Data, width: Int, height: Int) async -> L20PoiPhotoResult {
        // PLAYPOI-1: a photo only uploads where the matching complete is live.
        guard let session, ChallengePOIWriterFactory.isLive,
              let uploader = session.makeChallengePOIPhotoUploader(poiID: id),
              uploader.isConfigured, let scope = uploader.scope else { return .unavailable }
        do {
            let selection = try RetainedSelectedImage(jpeg: jpeg, width: width, height: height)
            let uploaded: RetainedUploadedImage = try await uploader.upload(RetainedImageUploadReview(scope: scope, selection: selection))
            return .uploaded(url: uploaded.url.absoluteString)
        } catch {
            // MP: 照片没有上传成功，请重拍
            return .failed(message: cheinLiveText("chein.live.play.photoUploadFailed"))
        }
    }

    // MARK: Complete

    func l20PoiSubmit(node: L20PoiNode, photoURL: String?, optionIndex: Int?) async -> L20PoiSubmitResult {
        guard let session else { return .unavailable }
        var detail: RoamNodeDetail? = details[node.id]
        if detail == nil {
            detail = try? await session.roamReader.roamNodeDetail(id: node.id)
        }
        guard let detail, detail.poiId == node.id else { return .failed(message: ChallengePOIRules.networkFailureNotice) }
        details[node.id] = detail

        let quiz: Bool = detail.isQuiz
        let coordinator = ChallengePOICoordinator(nodeId: detail.poiId)
        coordinator.applyLoadedNode(ChallengePOINode(
            id: detail.poiId, name: detail.name, title: detail.name, description: detail.description ?? "",
            latitude: detail.coordinate?.latitude, longitude: detail.coordinate?.longitude,
            radiusM: Double(detail.radiusM ?? 100), photoRequired: detail.photoRequired,
            question: quiz ? (detail.questionName ?? "") : "",
            options: quiz ? detail.quizOptions.map(\.text) : [],
            completed: detail.completed,
            optionIDs: quiz ? detail.quizOptions.map(\.id) : nil,
            photoRequireDesc: detail.photoRequireDesc, badgeCode: detail.badgeCode))
        if let photoURL, !photoURL.isEmpty {
            coordinator.confirmPhotoUploaded(photoURL)
        }
        coordinator.selectedOptionIndex = optionIndex

        let coords: (latitude: Double, longitude: Double)? = await currentGCJ02Coordinate(session)
        let submitModel = ChallengePOISubmitModel(writer: ChallengePOIWriterFactory.makeWriter())
        await submitModel.submit(coordinator: coordinator, userLat: coords?.latitude, userLon: coords?.longitude)

        switch submitModel.state {
        case .done:
            let name: String = coordinator.medal?.name ?? detail.name
            return .done(medalName: name, alreadyClaimed: coordinator.alreadyClaimed)
        case .invalid(let message):
            if !coordinator.withinRange {
                var gap: Int?
                if let distance = coordinator.distanceMeters {
                    gap = max(1, Int((Double(distance) - Double(detail.radiusM ?? 100)).rounded()))
                }
                return .tooFar(gapMeters: gap, message: message)
            }
            return .failed(message: message)
        case .rejected(let message):
            if let photoURL, !photoURL.isEmpty, coordinator.uploadedPhotoUrl.isEmpty {
                return .retakePhoto(message: message)
            }
            return .rejected(message: message)
        case .unconfirmed(let message):
            return .failed(message: message)
        case .unavailable:
            return .unavailable
        case .idle, .submitting:
            return .failed(message: ChallengePOIRules.unconfirmedNotice)
        }
    }

    // MARK: In-play scan (L05)

    func l20Scanner(onCode: @escaping (String) -> Void) -> AnyView? {
        AnyView(NativeQRScanner(onScan: onCode))
    }

    /// The station code goes through the L19 live run's journaled checkin, so a retry settles the
    /// original receipt instead of sending a second command.
    func l20PlayScan(activityID: Int?, topicID: Int?, nodeID: Int, code: String) async -> L20PlayScanResult {
        let scope: L19PlayScope
        if let activityID, activityID > 0 {
            scope = .activity(activityID)
        } else if let topicID, topicID > 0 {
            scope = .topic(topicID)
        } else {
            return .unavailable
        }
        guard let games = CheinData.resolve(L19GamesData.self) else { return .unavailable }
        switch await games.l19Scan(scope: scope, stationID: nodeID, code: code) {
        case .confirmed:
            return .confirmed
        case .rejected(let refusal, _):
            if case .server(let message) = refusal { return .refused(message: message) }
            return .refused(message: "")
        case .pending:
            return .pending
        case .unavailable:
            return .unavailable
        }
    }

    /// Same one-shot foreground fix as the old host view, projected to GCJ-02 for the server.
    private func currentGCJ02Coordinate(_ session: AppSession) async -> (latitude: Double, longitude: Double)? {
        let provider: PlayEmergencyLocationConformer = CloudB3SessionBridge.emergency(for: session)
        guard let raw = await provider.currentCoordinate(),
              let roam = RoamCoordinate(latitude: raw.latitude, longitude: raw.longitude) else {
            return nil
        }
        if let gcj = try? RuntimeLocationProjection.gcj02MapCenter(RuntimeLocationProjection.MapCenter(coordinate: roam, datum: .wgs84)) {
            return (gcj.coordinate.latitude, gcj.coordinate.longitude)
        }
        return raw
    }
}

@MainActor enum L20PlayLiveRegistration {
    static func register(_ session: AppSession) {
        CloudB3SessionBridge.installChallengePOIWriter(for: session)
        CheinData.register(L20PlayData.self, L20PlayLive(session: session))
        // #613: the walk kit's distance path waits for the usage agreement like every other location read.
        L20LocationAgreement.ensure = { await UsageConsentLocationGate.ensure() }
        // Wave 2: the L19 play lane registers with L20 so `CheinDataLiveRegistry` needs no new line.
        L19GamesLiveRegistration.register(session)
    }
}
