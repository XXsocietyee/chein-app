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
/// - 发布主题 submit: `AppSession.projectEditor(product:)` → `ProjectEditCoordinator` load / prepare / confirm
///   (old topicadd → fabu path; validation, preflight, durable lock unchanged).
/// - 合作方: `publisherLifecycleContext.client.partner` (old `PublisherPartnerView`).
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

extension L18PublishLive {
    func l18SubmitTopic(_ draft: L18TopicDraft) async -> L18TopicSubmitResult {
        guard let session, session.isSignedIn else { return .signedOut }
        guard session.projectEditorIsConfigured else {
            return .blocked(message: Self.l18Text("projectEdit.unconfigured"))
        }
        let product: ProjectEditProduct = draft.freeExplore ? .freeExplore : .city
        let coordinator: ProjectEditCoordinator = session.projectEditor(product: product)
        if coordinator.snapshot == nil {
            await coordinator.load()
        }
        // An earlier send whose outcome is unknown keeps the editor locked: never send a second create.
        if coordinator.isLocked { return .unknown }
        guard let baseline = coordinator.snapshot else { return .failed(message: Self.l18Text(coordinator.messageKey)) }
        var wire: ProjectEditDraft = baseline.draft
        wire.name = draft.name
        wire.description = draft.about
        wire.imgUrl = draft.coverURL ?? ""
        wire.categoryIDs = draft.categoryIDs
        wire.startDate = draft.start
        wire.endDate = draft.end
        wire.recruitDeadline = draft.freeExplore ? draft.recruitDeadline : ""
        var chapters: [ProjectEditChapter] = []
        for row in draft.chapters {
            var chapter = ProjectEditChapter()
            chapter.name = row.title
            chapter.description = row.story
            var nodes: [ProjectEditNode] = []
            for stop in row.stops {
                var node = ProjectEditNode()
                node.name = stop.name
                node.address = stop.address
                node.description = stop.about
                node.nodeTime = stop.minutes
                // The native stop picker has no map coordinates yet; the editor's own check reports them.
                nodes.append(node)
            }
            chapter.nodes = nodes
            chapters.append(chapter)
        }
        wire.chapters = chapters
        var tickets: [ProjectEditTicket] = []
        for row in draft.tickets {
            var ticket = ProjectEditTicket()
            ticket.name = row.name
            ticket.price = row.price
            ticket.totalStock = row.stock
            ticket.saleStartTime = row.saleStart
            ticket.saleEndTime = row.saleEnd
            ticket.description = row.note
            tickets.append(ticket)
        }
        wire.tickets = tickets
        coordinator.prepare(wire)
        if !coordinator.issues.isEmpty {
            var labels: [String] = []
            for issue in coordinator.issues {
                let label: String = Self.l18Text(issue.key) ?? issue.id
                if !labels.contains(label) { labels.append(label) }
            }
            return .invalid(missing: labels)
        }
        guard let confirmation = coordinator.confirmation else {
            return .blocked(message: Self.l18Text(coordinator.messageKey))
        }
        await coordinator.confirm(confirmation)
        switch coordinator.state {
        case .acknowledged:
            return .review
        case .blocked:
            return .blocked(message: Self.l18Text(coordinator.messageKey))
        case .rejected, .notSent:
            return .failed(message: Self.l18Text(coordinator.messageKey))
        case .simulated:
            // Fixture service only (debug synthetic authority): nothing reached the server.
            return .failed(message: Self.l18Text(coordinator.messageKey))
        case .unknown, .submitting, .reviewing, .loading, .idle:
            return .unknown
        }
    }

    /// The editor's message / validation keys resolve from the app's Localizable catalogue.
    static func l18Text(_ key: String?) -> String? {
        guard let key, !key.isEmpty else { return nil }
        let text: String = NSLocalizedString(key, comment: "")
        return text == key ? nil : text
    }
}

extension L18PublishLive {
    func l18Partner(topicID: Int, type: String, partnerID: Int) async -> CheinLoad<L18PartnerInfo> {
        guard let session, session.isSignedIn else { return .failed(message: "登录后查看合作信息。") }
        guard topicID > 0, partnerID > 0, type == "club" || type == "merchant" else { return .empty }
        guard let context = session.publisherLifecycleContext else { return .failed(message: "") }
        let inspection: PublisherPartnerInspection
        do {
            inspection = try await context.client.partner(topicID: topicID, type: type, id: partnerID)
        } catch let failure as PublisherLifecycleError {
            if case .rejected(let message) = failure { return .failed(message: message) }
            return .failed(message: "")
        } catch {
            return .failed(message: "")
        }
        let club: Bool = type == "club"
        let profile: [String: ProjectEditJSON] = inspection.profile.object ?? [:]
        let name: String = Self.l18Trim(profile["name"]?.text)
        let about: String = Self.l18Trim(profile["description"]?.text)
        var rows: [L18PartnerRow] = []
        func add(_ key: String, _ value: String?) {
            if let value { rows.append(L18PartnerRow(label: Self.l18Text(key) ?? key, value: value)) }
        }
        if club {
            add("publisherPricing.leader", Self.l18Flat(profile["leaderName"]))
            add("publisherPricing.city", Self.l18Flat(profile["city"]) ?? Self.l18Flat(profile["address"]))
            add("publisherPricing.clubType", Self.l18Flat(profile["clubType"]))
            add("publisherPricing.members", Self.l18Flat(profile["memberCount"]).map { $0 + (Self.l18Text("publisherPricing.people") ?? "人") })
            add("publisherPricing.level", Self.l18Flat(profile["levelText"]))
        } else {
            add("publisherPricing.category", Self.l18Flat(profile["sysCategoryList"]))
            add("publisherPricing.capacity", Self.l18Flat(profile["capacity"]).map { $0 + (Self.l18Text("publisherPricing.people") ?? "人") })
            add("publisherPricing.suitableRoutes", Self.l18Flat(profile["suitActivityTypes"]))
            add("publisherPricing.availableTimes", Self.l18Flat(profile["availableTime"]))
            if let charge = profile["chargeType"], charge != .null {
                let paid: Bool = Self.l18Flat(charge) == "1"
                add("publisherPricing.charging", Self.l18Text(paid ? "publisherPricing.paidHosting" : "publisherPricing.freeHosting"))
            }
            add("publisherPricing.partnershipNeeds", Self.l18Flat(profile["demand"]))
            add("publisherPricing.openingHours", Self.l18Flat(profile["businessTime"]))
            if let address = Self.l18Flat(profile["address"]) {
                let lat: Double = Self.l18Number(profile["latitude"]) ?? 0
                let lng: Double = Self.l18Number(profile["longitude"]) ?? 0
                rows.append(L18PartnerRow(label: Self.l18Text("publisherPricing.address") ?? "地址", value: address, mapLink: lat != 0 && lng != 0))
            }
        }
        if name.isEmpty && about.isEmpty && rows.isEmpty { return .empty }
        let terms: PublisherLineup = inspection.terms
        let share: String = terms.shareRate?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let footKey: String
        switch terms.mode {
        case 1: footKey = "publisherPricing.termsFreezeWhenSalesOpenSettlement"
        case 2: footKey = "publisherPricing.termsFreezeWhenSalesOpenSettlement44"
        default: footKey = "publisherPricing.theLineupFreezesWhenSalesOpen"
        }
        let info = L18PartnerInfo(
            partnerID: partnerID,
            club: club,
            name: name,
            about: about,
            rows: rows,
            mode: terms.mode,
            shareRate: Double(share) ?? 0,
            fixedFee: Double(terms.fixedFee ?? "") ?? 0,
            foot: Self.l18Text(footKey) ?? ""
        )
        return .loaded(info)
    }

    static func l18Trim(_ value: String?) -> String {
        let text: String = (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return text == "null" ? "" : text
    }

    /// Profile values may be strings, numbers, arrays or objects (flattened by name/title/label), as the old view.
    static func l18Flat(_ value: ProjectEditJSON?) -> String? {
        guard let value else { return nil }
        if case .number(let number) = value { return NSDecimalNumber(decimal: number).stringValue }
        if let array = value.array {
            let parts: [String] = array.compactMap { l18Flat($0) }
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        }
        if let object = value.object {
            for key in ["name", "title", "label", "address", "categoryName"] {
                if let text = object[key]?.text { return text }
            }
            return nil
        }
        guard let text = value.text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty, text != "null" else { return nil }
        return text
    }

    static func l18Number(_ value: ProjectEditJSON?) -> Double? {
        if case .number(let decimal)? = value {
            let parsed: Double = NSDecimalNumber(decimal: decimal).doubleValue
            return parsed.isFinite ? parsed : nil
        }
        if let text = value?.text, let parsed = Double(text), parsed.isFinite { return parsed }
        return nil
    }
}

@MainActor
enum L18PublishLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L18PublishData.self, L18PublishLive(session: session))
    }
}
