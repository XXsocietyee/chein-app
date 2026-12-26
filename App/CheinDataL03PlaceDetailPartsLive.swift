import Foundation
import Combine
import Observation
import SwiftUI
import UIKit
import CheinRoute
import L03RoamLive
import L04Passport
import L11Checkout
import L13Orders
import L20Play
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// The parts of the native `poi-detail` beyond the node (CheinUI `L03PlaceDetailParts`, std-poi-detail-1223), built
/// from what the old screen `RoamItemDetailView` used:
/// - merchant: `roamReader.roamMerchantDetail(id:)` (`api/merchant/public-detail`; the public whitelist has no phone);
/// - 我的进度: `RoamPOIActionModel` + `session.makeRoamPOIActions()` (`api/city/nodes/{id}/complete`, the pending
///   journal, one GCJ-02 fix), the photo through `makeChallengePOIPhotoUploader` and the code through the
///   `NativeQRScanner` session, both drawn by the module's covers (`CheinDataL03CaptureLive.swift`);
/// - reviews and sources: `RoamPlaceExtrasProduction` (the reads behind `RoamPlaceExtrasMount`); report and block are
///   the native row's (`CheinSafety.data`: `api/comment/report`, the same block call), `UGCBlockedFilterContainer`
///   still hides a blocked author;
/// - entries: 投一张 only through `CheinCityStampGate` (the flag behind `l04CityStampEnabled`), 出示据点核销码 only with
///   the city-voucher issue grant, the share link from `PublicContentShareLink.poi(id:)`.
/// No new endpoint.
@MainActor final class L03PlaceDetailPartsLive: L03PlaceDetailParts {
    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    func merchant(id: Int) async -> L03PartRead<L03LiveMerchant> {
        guard let session, id > 0 else { return .empty }
        do {
            let detail: RoamMerchantDetail = try await session.roamReader.roamMerchantDetail(id: id)
            guard detail.merchant.id == id else { return .empty }
            return .loaded(Self.merchant(detail))
        } catch is CancellationError {
            return .failed
        } catch {
            if error as? APIError == .httpStatus(404) { return .empty }
            return .failed
        }
    }

    static func merchant(_ detail: RoamMerchantDetail) -> L03LiveMerchant {
        let source: RoamPublicMerchant = detail.merchant
        let business: L03LiveMerchant.Business
        switch source.businessState {
        case .open: business = .open
        case .closed: business = .closed
        case .unknown: business = .unknown
        }
        let charge: L03LiveMerchant.Charge
        switch source.chargeType {
        case 1: charge = .paid
        case 0: charge = .free
        default: charge = .unknown
        }
        // Only the merchant's explicit feature is a destination (RoamFeaturedActivityTarget / CouponWalletTarget).
        let featured: L03LiveMerchant.Featured
        if detail.featured?.featuredType == 1, let activity = detail.featured?.featuredId, activity > 0 {
            featured = .activity(activity)
        } else if detail.featured?.featuredType == 2 {
            featured = .couponWallet
        } else {
            featured = .nothing
        }
        let photos: [URL] = source.gallery.compactMap { raw in
            RoamPOIMediaPresentation.sanitizeHTTPSURL(raw).flatMap { URL(string: $0) }
        }
        return L03LiveMerchant(
            id: source.id, name: source.name, business: business, hours: source.businessTime, cityRole: source.cityRole,
            tags: source.tags, categories: source.categories, charge: charge, address: source.address, photos: photos,
            storyTitle: source.storyTitle, story: source.description, featuredName: detail.featured?.name, featured: featured
        )
    }

    func progress(poiID: Int) -> L03PlaceProgress? {
        guard let session, session.account != nil, let actions = session.makeRoamPOIActions() else { return nil }
        return L03PlaceProgressLive(session: session, actions: actions, poiID: poiID)
    }

    func extras(poiID: Int) -> L03PlaceExtras? {
        guard let session, session.account != nil, poiID > 0 else { return nil }
        return L03PlaceExtrasLive(session: session, poiID: poiID)
    }

    /// The native poi-challenge reads the place and sends the answer and photo (`L20PlayLive.l20PoiSubmit`).
    var challengeOpen: Bool { session?.account != nil && CheinData.resolve(L20PlayData.self) != nil }

    var codeOpen: Bool { CheinData.resolve(L04CityCodeData.self)?.isOpen ?? false }

    var activityOpen: Bool { CheinData.resolve(L11CheckoutData.self) != nil }

    var couponWalletOpen: Bool { session?.account != nil && CheinData.resolve(L13OrdersData.self) != nil }

    func shareURL(poiID: Int) -> URL? { PublicContentShareLink.poi(id: poiID) }
}

// MARK: 我的进度

/// `RoamPOIActionModel` behind the module's check-in base: every published change of the model becomes one snapshot.
@MainActor final class L03PlaceProgressLive: L03PlaceProgress {
    private weak var session: AppSession?
    private let actions: RoamPOIActions
    private let poiID: Int
    private let model: RoamPOIActionModel
    private var changes: AnyCancellable?

    init(session: AppSession, actions: RoamPOIActions, poiID: Int) {
        self.session = session
        self.actions = actions
        self.poiID = poiID
        self.model = RoamPOIActionModel()
        super.init()
        // RPOI-3: the pending journal belongs to the signed-in owner (`RoamItemDetailView.checkInOwnerID`).
        model.adopt(ownerID: session.account.map { String($0.id) }, poiID: poiID)
        changes = model.objectWillChange.sink { [weak self] _ in
            // `objectWillChange` fires before the value changes: read it on the next turn.
            Task { @MainActor [weak self] in self?.publish() }
        }
        publish()
    }

    private func publish() {
        let failure: L03CheckInFailure?
        switch model.checkInPhase {
        case .failed(let reason): failure = Self.failure(reason)
        case .idle, .working: failure = nil
        }
        let receipt: L03CheckInReceipt?
        if let success = model.checkInSuccess {
            receipt = success.needRedeem ? .needRedeem : (success.alreadyClaimed ? .already : .done)
        } else {
            receipt = nil
        }
        let next = L03ProgressSnapshot(
            completed: model.completedOverride,
            needRedeem: model.needRedeemOverride,
            working: model.checkInPhase == .working,
            failure: failure,
            receipt: receipt,
            pending: model.pending != nil,
            storageFailed: model.storageFailed,
            pendingNotShown: model.pendingNotShown,
            recovered: model.pendingRecovered
        )
        if next != snapshot { snapshot = next }
    }

    /// The server's refusals of the photo itself (`RoamPendingCheckInJournal.prewriteRejections`): the MP's retake set
    /// and the two about a missing or foreign address.
    private static let photoRefusals: Set<String> = ChallengePOICoordinator.photoRejections
        .union(["请上传拍照打卡照片", "照片地址不合法，请重新上传"])

    private static func failure(_ reason: RoamPOIActionModel.Failure) -> L03CheckInFailure {
        switch reason {
        case .locationDenied: return .locationDenied
        case .locationUnavailable: return .locationUnavailable
        case .rejected(let message): return photoRefusals.contains(message) ? .photoRejected(message) : .rejected(message)
        case .network: return .network
        case .signIn: return .signIn
        }
    }

    override func checkIn(_ evidence: L03CheckInEvidence) {
        model.checkIn(poiID: poiID, evidence: RoamPOICheckInEvidence(answer: evidence.answer, photoURL: evidence.photoURL, code: evidence.code), actions: actions)
    }

    override func retry() {
        model.checkIn(poiID: poiID, evidence: model.lastEvidence, actions: actions)
    }

    override func armReverify() { model.armReverify() }

    override func disarmReverify() { model.disarmReverify() }

    override func noteReloaded(completed: Bool, needRedeem: Bool) {
        model.noteReloaded(poiID: poiID, completed: completed, needRedeem: needRedeem)
    }

    override var photoAvailable: Bool {
        guard let uploader = session?.makeChallengePOIPhotoUploader(poiID: poiID) else { return false }
        return uploader.isConfigured && uploader.scope != nil
    }

    override var scannerAvailable: Bool { true }

    /// The module's photo cover over the same scoped uploader and stamp camera as `ChallengePOIPhotoCapture`.
    override func photoEngine() -> L03PhotoEngine? {
        guard let uploader = session?.makeChallengePOIPhotoUploader(poiID: poiID), uploader.isConfigured,
              uploader.scope != nil else { return nil }
        return L03PhotoEngineLive(uploader: uploader)
    }

    /// The module's scanner cover over the same `NativeQRScanner` session and camera.
    override func scanEngine() -> L03ScanEngine? { L03ScanEngineLive(session: QRScannerSession()) }

    override func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

// MARK: 玩家评价 · 资料来源

/// `RoamPlaceExtrasProduction` behind the module's extras base: observed through Observation, one snapshot per change.
@MainActor final class L03PlaceExtrasLive: L03PlaceExtras {
    private weak var session: AppSession?
    private let poiID: Int
    /// Made anew after a deleted review: the old one keeps "already reviewed" for good.
    private var production: RoamPlaceExtrasProduction
    private var sent = false
    private var wasReviewed = false
    private var publishedCount = 0

    init(session: AppSession, poiID: Int) {
        self.session = session
        self.poiID = poiID
        self.production = RoamPlaceExtrasProduction(poiID: poiID, session: session)
        super.init()
        track()
    }

    private func track() {
        withObservationTracking {
            _ = production.extras
        } onChange: { [weak self, weak watched = production] in
            Task { @MainActor [weak self, weak watched] in
                // A late change of a replaced read is not this page's any more.
                guard let self, let watched, self.production === watched else { return }
                self.refresh()
                self.track()
            }
        }
    }

    private func refresh() {
        guard let extras = production.extras else {
            snapshot = nil
            return
        }
        // MP onReviewSubmit: 评价已发布 only after the server accepted it (the read then shows `reviewed`).
        if sent, extras.reviewed, !wasReviewed {
            publishedCount += 1
            sent = false
        }
        wasReviewed = extras.reviewed
        snapshot = L03ExtrasSnapshot(
            reviews: extras.reviews.map {
                L03LiveReview(id: $0.id, memberID: $0.memberID, name: $0.name, time: $0.timeText, stars: $0.stars, text: $0.text)
            },
            reviewsLoaded: extras.reviewsLoaded,
            reviewsFailed: extras.reviewsFailed,
            canWrite: extras.game?.completed == true && !extras.reviewed,
            busy: extras.reviewBusy,
            error: extras.reviewError,
            published: publishedCount,
            sources: extras.sources.compactMap { URL(string: $0) },
            credit: extras.photoCredit,
            quotes: extras.quotes.compactMap { quote in
                URL(string: quote.url).map { L03LiveQuote(url: $0, text: quote.text, source: quote.sourceLabel) }
            }
        )
    }

    override func load() {
        production.load()
    }

    override func publish(stars: Int, text: String) {
        sent = true
        production.publishReview(stars: stars, text: text)
    }

    override var canDeleteReviews: Bool { session?.account != nil }

    /// `POST api/comment/delete` through the reader the old square's own comments use; the server checks the owner.
    override func delete(_ review: L03LiveReview) async -> CheinSafetyResult {
        guard let session, let viewer = session.account?.id, viewer > 0 else { return .signedOut }
        guard let id = Int(review.id), id > 0, review.memberID == viewer else { return .failed(message: nil) }
        do {
            try await session.squareReader.deleteOwnLegacyComment(commentID: id)
        } catch {
            if error as? APIError == .unauthorized { return .signedOut }
            guard error is CancellationError || CheinSafety.isUnconfirmed(error) else { return .failed(message: nil) }
            // It may have arrived: the list is read again and shows it.
            production.load()
            return .unconfirmed
        }
        guard session.account?.id == viewer else { return .done }
        snapshot?.reviews.removeAll { $0.id == review.id }
        sent = false
        wasReviewed = false
        production = RoamPlaceExtrasProduction(poiID: poiID, session: session)
        track()
        production.load()
        return .done
    }

    /// The native row carries ⋯ 屏蔽 / 举报 (CheinUI `L03ReviewMore`, through `CheinSafety.data`). The app keeps only the
    /// old filter around it: it syncs the server's block list once and also hides an author blocked by name.
    override func review(_ review: L03LiveReview, card: AnyView) -> AnyView {
        AnyView(UGCBlockedFilterContainer(memberID: review.memberID, authorName: review.name) { card })
    }
}
