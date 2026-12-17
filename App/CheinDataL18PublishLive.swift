import CheinRoute
import Foundation
import L18Publish
import UIKit

/// Live data for the L18 publish pages, built from the same `AppSession` services the old screens used:
/// - 发布活动 gate: `PlayerGapService.publishPrecheck` (old `ActivityPublishPrecheckGate`).
/// - picker rows: `PublishingService.read` + `PublishingContracts.options` (old `ActivityPublishingView` pickers,
///   `ActivityTemplateSelectionView`, the topic editor's categories).
/// - 发布活动 submit: `PublishingService.prepareActivity` + `submit` (old `ActivityPublishingSubmissionOwner`).
/// - merchant topic pages: `PlayerLaunch.merchantCenterEnabled` and the account's effective role.
/// - 活动封面 upload: `AppSession.makeActivityCoverService()` prepare → upload → apply (old `ActivityCoverAuthoringOwner`).
@MainActor
final class L18PublishLive: L18PublishData {
    private weak var session: AppSession?
    /// The new-activity cover target, one per provider like the old form's `draftID`.
    private let l18CoverDraftID: UUID = UUID()

    init(session: AppSession) {
        self.session = session
    }

    var l18SignedIn: Bool { session?.isSignedIn ?? false }

    func l18ActivityAccess() async -> L18PublishAccess {
        guard let session, session.isSignedIn else { return .signedOut }
        // The old gate showed the form when the player-gap service is not built for this composition.
        guard let service = session.playerGapService else { return .allowed }
        let merchantHost: Bool = PlayerLaunch.merchantCenterEnabled && session.account?.effectiveRole == "merchant"
        let result: ActivityPublishPrecheck = await service.publishPrecheck(merchantHost: merchantHost)
        switch result {
        case .allowed:
            return .allowed
        case .signInRequired:
            return .signedOut
        case .denied(let reason):
            return .denied(reason: reason)
        case .failed(let message):
            return .failed(message: message)
        }
    }

    func l18Options(_ kind: L18PublishOptionKind) async -> CheinLoad<[L18PublishOption]> {
        guard let session, let service = session.publishingService, let account = session.publishingSession else {
            return .failed(message: "")
        }
        let query: PublishingRead
        switch kind {
        case .activityCategories:
            query = .categories(activity: true)
        case .topicCategories:
            query = .categories(activity: false)
        case .templates(let keyword):
            query = .templates(keyword: keyword, scope: "")
        case .collaborators(let keyword):
            query = .collaborators(keyword: keyword)
        }
        do {
            let value: ProjectEditJSON = try await service.read(query, session: account)
            let options: [PublishingOption] = try PublishingContracts.options(value, kind: query)
            let rows: [L18PublishOption] = options.map { L18PublishOption(id: $0.id, name: $0.name, detail: $0.detail) }
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch {
            return .failed(message: error.localizedDescription)
        }
    }

    func l18MerchantAccess() async -> L18MerchantAccess {
        guard PlayerLaunch.merchantCenterEnabled else { return .unavailable }
        guard let session, session.isSignedIn else { return .signedOut }
        return session.account?.effectiveRole == "merchant" ? .allowed : .notMerchant
    }

    func l18SubmitActivity(_ draft: L18ActivityDraft) async -> L18PublishWriteResult {
        guard let session, session.isSignedIn else { return .signedOut }
        guard let service = session.publishingService, let account = session.publishingSession else {
            return .failed(message: nil)
        }
        // The native cover picker holds a local picture; the activity request needs an uploaded cover URL.
        guard let coverURL = draft.coverURL, !coverURL.isEmpty else {
            return .failed(message: "封面还没有上传，活动未发布。")
        }
        var wire = ActivityPublishDraft()
        wire.name = draft.name
        wire.description = draft.about
        wire.coverURL = coverURL
        wire.addressName = draft.placeName
        wire.start = draft.start
        wire.end = draft.end
        wire.playTemplateID = draft.templateID.flatMap { AuthoringPlayTemplateID(rawValue: $0) }
        wire.categoryIDs = draft.categoryIDs
        wire.collaboratorMemberIDs = draft.collaboratorIDs
        var tickets: [ActivityPublishTicket] = []
        for row in draft.tickets {
            var ticket = ActivityPublishTicket()
            ticket.name = row.name
            ticket.price = row.price
            ticket.stock = row.stock
            ticket.start = draft.start
            ticket.end = draft.end
            tickets.append(ticket)
        }
        wire.tickets = tickets
        let review: PublishingReview
        do {
            review = try await service.prepareActivity(wire, session: account)
        } catch let failure as PublishModesError {
            switch failure {
            case .forbidden:
                return .denied(reason: nil)
            case .invalidDraft:
                return .failed(message: "活动信息还不完整，请检查后再发布。")
            case .rejected(let message):
                return .failed(message: message)
            default:
                return .failed(message: nil)
            }
        } catch {
            return .failed(message: nil)
        }
        let outcome: PublishingWriteOutcome = await service.submit(review)
        switch outcome {
        case .acknowledged:
            return .published
        case .rejected(let message):
            return .failed(message: message)
        case .notSent:
            return .failed(message: nil)
        case .unknown:
            return .unknown
        }
    }
}

extension L18PublishLive {
    func l18UploadActivityCover(_ image: Data) async -> L18CoverUploadResult {
        guard let session, session.isSignedIn else { return .signedOut }
        guard let service = session.makeActivityCoverService(), let account = session.publishingSession,
              service.permitsPicker(account) else { return .unavailable }
        guard let selected: RetainedSelectedImage = Self.l18Cover16x9(image) else {
            return .failed(message: "这张照片无法用作封面，请换一张。")
        }
        let target: ActivityCoverTarget = .newDraft(l18CoverDraftID)
        let review: ActivityCoverReview
        do {
            review = try service.prepare(selected, target: target, session: account)
        } catch ActivityCoverFailure.locked {
            return .locked
        } catch {
            return .unavailable
        }
        let receipt: ActivityCoverReceipt
        do {
            receipt = try await service.upload(review, current: { [weak session] in session?.publishingSession == account })
        } catch ActivityCoverFailure.rejected(let message) {
            return .failed(message: message.isEmpty ? nil : message)
        } catch ActivityCoverFailure.locked {
            return .locked
        } catch {
            // Ambiguous response: the service keeps the target locked (old 上传结果未确认).
            return .locked
        }
        var applied: String?
        let ok: Bool = service.apply(receipt, current: { [weak session] in session?.publishingSession == account }, consume: { reference in
            applied = reference
            return true
        })
        guard ok, let url = applied else { return .locked }
        return .uploaded(url: url)
    }

    /// Centre-crops to 16:9 (the service only takes exact 16:9 JPEGs), at most 1920 px wide, re-encoded without metadata.
    static func l18Cover16x9(_ data: Data) -> RetainedSelectedImage? {
        guard let image = UIImage(data: data) else { return nil }
        let size: CGSize = image.size
        guard size.width >= 16, size.height >= 9 else { return nil }
        var crop = CGRect(origin: .zero, size: size)
        if size.width * 9 > size.height * 16 {
            let width: CGFloat = size.height * 16 / 9
            crop = CGRect(x: (size.width - width) / 2, y: 0, width: width, height: size.height)
        } else {
            let height: CGFloat = size.width * 9 / 16
            crop = CGRect(x: 0, y: (size.height - height) / 2, width: size.width, height: height)
        }
        let units: Int = max(1, min(120, Int(crop.width / 16)))
        let width: Int = units * 16
        let height: Int = units * 9
        let target = CGSize(width: width, height: height)
        let scale: CGFloat = target.width / crop.width
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let output: UIImage = UIGraphicsImageRenderer(size: target, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: target))
            image.draw(in: CGRect(x: -crop.minX * scale, y: -crop.minY * scale,
                                  width: size.width * scale, height: size.height * scale))
        }
        for quality in [0.9, 0.75, 0.55] {
            if let bytes = output.jpegData(compressionQuality: quality), bytes.count <= RetainedSelectedImage.maximumBytes {
                return try? RetainedSelectedImage(jpeg: bytes, width: width, height: height)
            }
        }
        return nil
    }
}

@MainActor
enum L18PublishLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L18PublishData.self, L18PublishLive(session: session))
    }
}
