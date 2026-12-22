import CheinRoute
import Foundation
import L18Publish
import MapKit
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
    /// One topic-media visit per provider (the `ProjectTopicMediaContext.visit` fence).
    let l18TopicMediaVisit: UUID = UUID()
    /// 商家报名: the `.chapters(topicID:)` coordinator per topic, kept so the review / journal lock survive
    /// between the page's read and its submit.
    var l18ApplyCoordinators: [Int: MerchantContentCoordinator] = [:]
    /// 修改报名: the `.registration(id:)` coordinator per registration (same reason).
    var l18EditCoordinators: [Int: MerchantContentCoordinator] = [:]

    init(session: AppSession) {
        self.session = session
    }

    /// The signed-in session, for the provider's extensions in this file.
    var l18Session: AppSession? { session }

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

    func l18SearchPlaces(_ query: String) async -> CheinLoad<[L18PublishPlace]> {
        do {
            let rows = try await PublishingMapKitAdapter.playerPublishing.searchWithCountry(query)
            // Latitude / longitude exactly as MapKit gave them; the country is the placemark's ISO code (or nil).
            let places: [L18PublishPlace] = rows.map {
                L18PublishPlace(name: $0.place.name, address: $0.place.address, latitude: $0.place.latitude,
                                longitude: $0.place.longitude, countryCode: $0.countryCode)
            }
            return places.isEmpty ? .empty : .loaded(places)
        } catch let error as MKError where error.code == .placemarkNotFound {
            return .empty
        } catch let error as MKError where error.code == .serverFailure {
            return .failed(message: L18PublishPlace.networkFailure)
        } catch is URLError {
            return .failed(message: L18PublishPlace.networkFailure)
        } catch {
            return .failed(message: "")
        }
    }

    func l18SubmitActivity(_ draft: L18ActivityDraft) async -> L18PublishWriteResult {
        guard let session, session.isSignedIn else { return .signedOut }
        guard let service = session.publishingService, let account = session.publishingSession else {
            return .failed(message: nil)
        }
        // The native cover picker holds a local picture; the activity request needs an uploaded cover URL.
        guard let coverURL = draft.coverURL, !coverURL.isEmpty else {
            return .failed(message: cheinLiveText("chein.live.publish.coverMissing"))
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
                return .failed(message: cheinLiveText("chein.live.publish.incomplete"))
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
            return .failed(message: cheinLiveText("chein.live.publish.coverRejected"))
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
        let gallery: [String] = draft.galleryURLs.filter { !$0.isEmpty && !$0.contains(",") && !$0.contains(";") }
        if !gallery.isEmpty {
            wire.imgArr = gallery.prefix(9).joined(separator: ",")
        }
        wire.categoryIDs = draft.categoryIDs
        wire.startDate = draft.start
        wire.endDate = draft.end
        wire.recruitDeadline = draft.freeExplore ? draft.recruitDeadline : ""
        // Chapters, stops (coordinates, template), story blocks and tickets (meeting point): `L18TopicEditWire` below.
        var chapters: [ProjectEditChapter] = []
        for row in draft.chapters {
            guard let chapter = L18TopicEditWire.chapter(row, product: product) else {
                return .invalid(missing: [Self.l18Text("projectEdit.validation.references") ?? row.title])
            }
            chapters.append(chapter)
        }
        wire.chapters = chapters
        wire.tickets = draft.tickets.map { L18TopicEditWire.ticket($0, product: product) }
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
        guard let session, session.isSignedIn else { return .failed(message: cheinLiveText("chein.live.publish.signInPartner")) }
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

extension L18PublishLive {
    func l18UploadImage(_ image: Data, use: L18ImageUse) async -> L18CoverUploadResult {
        guard let session = l18Session, session.isSignedIn else { return .signedOut }
        switch use {
        case .topicCover:
            return await l18UploadTopicImage(image, field: .cover, session: session)
        case .topicGallery:
            return await l18UploadTopicImage(image, field: .gallery, session: session)
        case .merchantPhoto:
            // MP merchantapply `chooseImage` → `api/common/uploadOSS` (old MerchantContentEditor photo row).
            guard let uploader = session.makePlayerContentImageUploader() else { return .unavailable }
            guard let jpeg = PlayerContentImageUploader.jpeg(from: image, aspect: (width: 5, height: 3)) else {
                return .failed(message: cheinLiveText("chein.live.publish.photoRejected"))
            }
            do {
                let url: String = try await uploader.upload(jpeg: jpeg, bizType: "image_free")
                return .uploaded(url: url)
            } catch PlayerContentImageUploader.Failure.notSignedIn {
                return .signedOut
            } catch PlayerContentImageUploader.Failure.rejected(let message) {
                return .failed(message: message)
            } catch {
                return .failed(message: nil)
            }
        }
    }

    /// 竖版 / 横版封面 through the project editor's own topic image source (the old `ProjectTopicMediaPresentation`
    /// upload: its approval, origins, policy and one-attempt fence apply; nothing uploads when it is not configured).
    private func l18UploadTopicImage(_ image: Data, field: ProjectTopicImageField, session: AppSession) async -> L18CoverUploadResult {
        guard session.projectEditorIsConfigured else { return .unavailable }
        let coordinator: ProjectEditCoordinator = session.projectEditor(product: .city)
        if coordinator.snapshot == nil {
            await coordinator.load()
        }
        guard let source = coordinator.topicImageSource, let editSession = coordinator.session,
              let identity = coordinator.identity, let snapshot = coordinator.snapshot else { return .unavailable }
        let mode: String = snapshot.draft.preserved["publishMode"]?.text ?? "pro"
        let context: ProjectTopicMediaContext
        do {
            context = try ProjectTopicMediaContext(session: editSession, identity: identity, product: snapshot.draft.product,
                                                   owner: .personal, publishMode: mode, editScope: snapshot.scope,
                                                   draftRevision: 0, visit: l18TopicMediaVisit)
        } catch {
            return .unavailable
        }
        guard let policy = source.policy(context: context, field: field), let limit = policy.kinds.first else { return .unavailable }
        let maxBytes: Int = Int(min(policy.maximumTotalBytes, limit.maximumBytes, UInt64(RetainedSelectedImage.maximumBytes)))
        guard let selected: RetainedSelectedImage = Self.l18Crop(image, widthUnits: field.widthUnits, heightUnits: field.heightUnits,
                                                                maxWidth: Int(min(limit.maximumWidth, 1920)),
                                                                maxHeight: Int(min(limit.maximumHeight, 2560)), maxBytes: maxBytes) else {
            return .failed(message: cheinLiveText("chein.live.publish.coverRejected"))
        }
        do {
            let receipt: ProjectTopicUploadedImage = try await source.upload(selected, attemptID: UUID(), context: context, field: field)
            guard let url = source.permittedURL(receipt, context: context, field: field) else { return .failed(message: nil) }
            return .uploaded(url: url)
        } catch ProjectTopicImageFailure.outcomeUnknown {
            return .locked
        } catch APIError.unauthorized {
            return .signedOut
        } catch ProjectTopicImageFailure.notConfigured {
            return .unavailable
        } catch {
            return .failed(message: nil)
        }
    }

    /// Centre-crops to exactly `widthUnits:heightUnits`, within the size limits, re-encoded as JPEG without metadata.
    static func l18Crop(_ data: Data, widthUnits: Int, heightUnits: Int, maxWidth: Int, maxHeight: Int, maxBytes: Int) -> RetainedSelectedImage? {
        guard widthUnits > 0, heightUnits > 0, let image = UIImage(data: data) else { return nil }
        let size: CGSize = image.size
        let wu: CGFloat = CGFloat(widthUnits)
        let hu: CGFloat = CGFloat(heightUnits)
        guard size.width >= wu, size.height >= hu else { return nil }
        var crop = CGRect(origin: .zero, size: size)
        if size.width * hu > size.height * wu {
            let width: CGFloat = size.height * wu / hu
            crop = CGRect(x: (size.width - width) / 2, y: 0, width: width, height: size.height)
        } else {
            let height: CGFloat = size.width * hu / wu
            crop = CGRect(x: 0, y: (size.height - height) / 2, width: size.width, height: height)
        }
        let byWidth: Int = max(1, maxWidth / widthUnits)
        let byHeight: Int = max(1, maxHeight / heightUnits)
        let units: Int = max(1, min(byWidth, byHeight, Int(crop.width / wu)))
        let width: Int = units * widthUnits
        let height: Int = units * heightUnits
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
        for quality in [0.9, 0.75, 0.55, 0.4] {
            if let bytes = output.jpegData(compressionQuality: quality), bytes.count <= maxBytes {
                return try? RetainedSelectedImage(jpeg: bytes, width: width, height: height)
            }
        }
        return nil
    }
}

extension L18PublishLive {
    func l18MerchantTopic(topicID: Int) async -> CheinLoad<L18MerchantTopicInfo> {
        guard let session = l18Session, session.isSignedIn else { return .failed(message: cheinLiveText("chein.live.publish.signInTopics")) }
        guard topicID > 0 else { return .empty }
        let service: MerchantContentService = session.merchantContentService
        let snapshot: MerchantContentSnapshot
        do {
            snapshot = try await service.load(.project(topicID: topicID))
        } catch let failure as MerchantContentFailure {
            if failure == .denied { return .empty }
            return .failed(message: Self.l18Text(failure.key) ?? "")
        } catch {
            return .failed(message: "")
        }
        let home: MerchantContentValue = snapshot.value
        // The old merchantinfo join facts (state, dates, counts) over the `project/home` registration projection.
        let facts = MerchantInfoJoinFacts(home: home, detail: nil)
        // Not a merchant on this topic (no station, chapter application or co-op invite): 只对受邀商家开放.
        guard facts.registrationID != nil || facts.isChapterProject || facts.coopOnly else { return .empty }
        let state: String
        switch facts.state {
        case .pending: state = "normal"
        case .rejected: state = "rejected"
        case .confirmed, .running: state = "done"
        case .ended, .cooped: state = "closed"
        }
        let detail: MerchantContentValue = facts.detail
        func text(_ value: MerchantContentValue) -> String {
            (value.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        func day(_ value: String) -> String { String(value.prefix(10)) }
        let start: String = day(text(detail["topicStartDate"]).isEmpty ? text(home["topic"]["startDate"]) : text(detail["topicStartDate"]))
        let end: String = day(text(detail["topicEndDate"]).isEmpty ? text(home["topic"]["endDate"]) : text(detail["topicEndDate"]))
        let nodeName: String = text(detail["nodeName"]).isEmpty ? text(detail["addressName"]) : text(detail["nodeName"])
        var info = L18MerchantTopicInfo(
            topicID: topicID,
            title: facts.name ?? "",
            about: text(home["topic"]["description"]),
            coverURL: facts.coverURL?.absoluteString ?? "",
            start: start,
            end: end,
            state: state,
            reason: facts.state == .rejected ? text(detail["reason"]) : "",
            chapterTitle: text(detail["chapterName"]),
            nodeName: nodeName,
            nodeAddress: text(detail["address"]),
            nodeID: facts.nodeID ?? 0,
            total: facts.total,
            verified: facts.verified
        )
        info.registrationID = facts.registrationID ?? 0
        info.canResubmit = facts.registrationID != nil
            && MerchantRegistrationEditEligibility.allows(status: facts.status, auditStatus: detail["auditStatus"].integer)
        return .loaded(info)
    }

    func l18MerchantApplyTarget(topicID: Int, nodeID: Int) async -> CheinLoad<L18MerchantApplyTarget> {
        guard let session = l18Session, session.isSignedIn else { return .failed(message: cheinLiveText("chein.live.publish.signInRegister")) }
        guard topicID > 0, nodeID > 0 else { return .empty }
        let coordinator = MerchantContentCoordinator(service: session.merchantContentService, query: .chapters(topicID: topicID))
        l18ApplyCoordinators[topicID] = coordinator
        await coordinator.load()
        guard let snapshot = coordinator.snapshot else {
            if coordinator.issue == "merchant.content.denied" { return .empty }
            return .failed(message: Self.l18Text(coordinator.issue) ?? "")
        }
        let value: MerchantContentValue = snapshot.value
        // Only a registration-mode topic the merchant has not registered for yet (the `.register` validation).
        guard value["mode"].text == "registration", value["registered"].flag != true else { return .empty }
        var chapterTitle: String = ""
        var node: MerchantContentValue = .null
        for chapter in value["topic"]["chaptersList"].array ?? [] {
            for row in chapter["nodes"].array ?? [] where row["id"].integer == nodeID {
                chapterTitle = chapter["name"].text ?? ""
                node = row
            }
        }
        guard node != .null else { return .empty }
        var places: [L18MerchantPlace] = []
        var shop: L18MerchantPlace?
        var hours: String = ""
        var shopCover: String = ""
        if let gap = session.makeMerchantApplyShopService() {
            let reply: PlayerGapReply = await gap.fetchMerchantPrefillInfo()
            if case .ok(let data, _) = reply {
                let row = MerchantApplyShop(data)
                if !row.isEmpty {
                    let place = L18MerchantPlace(name: row.name, address: row.address,
                                                 latitude: row.latitude.map { String($0) } ?? "",
                                                 longitude: row.longitude.map { String($0) } ?? "")
                    shop = place
                    hours = row.businessTime
                    shopCover = row.cover?.absoluteString ?? ""
                    if !row.address.isEmpty { places.append(place) }
                }
            }
        }
        let nodeAddress: String = (node["address"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let nodeName: String = (node["name"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !nodeAddress.isEmpty {
            places.append(L18MerchantPlace(name: nodeName.isEmpty ? nodeAddress : nodeName, address: nodeAddress,
                                           latitude: node["latitude"].display ?? "", longitude: node["longitude"].display ?? ""))
        }
        let target = L18MerchantApplyTarget(
            topicID: topicID,
            nodeID: nodeID,
            topicTitle: value["topic"]["name"].text ?? "",
            chapterTitle: chapterTitle,
            nodeName: nodeName,
            shop: shop,
            shopHours: hours,
            shopCoverURL: shopCover,
            places: places
        )
        return .loaded(target)
    }

    func l18SubmitMerchantApply(_ draft: L18MerchantApplyDraft) async -> L18MerchantApplyResult {
        guard let session = l18Session, session.isSignedIn else { return .signedOut }
        guard let coordinator = l18ApplyCoordinators[draft.topicID], let snapshot = coordinator.snapshot else {
            return .failed(message: cheinLiveText("chein.live.publish.registrationExpired"))
        }
        if coordinator.locked { return .unknown }
        // MP merchantapply `validateForm` (source order, first message).
        let missing: [MerchantApplyXcx.Failure] = MerchantApplyXcx.allMissing(
            address: draft.place.address, startDay: draft.startDay, endDay: draft.endDay,
            cooperateDate: draft.cooperateDate, description: draft.note, photoCount: draft.photoURLs.count)
        if let first = missing.first { return .invalid(message: first.message) }
        var wire = MerchantRegistrationContentDraft()
        wire.addressName = draft.place.name
        wire.address = draft.place.address
        wire.latitude = draft.place.latitude
        wire.longitude = draft.place.longitude
        wire.activityDesc = draft.note
        wire.picUrl = draft.photoURLs.prefix(MerchantApplyXcx.maximumPhotos).joined(separator: ",")
        wire.limitNum = draft.limit
        wire.createStartDay = draft.startDay
        wire.createEndDay = draft.endDay
        let command: MerchantContentCommand = .register(topicID: draft.topicID, nodeID: draft.nodeID, draft: wire,
                                                        cooperateDate: draft.cooperateDate)
        coordinator.prepare(command)
        guard let review = coordinator.review, review.baseline == snapshot else {
            if coordinator.issue == "merchant.content.signedOut" { return .signedOut }
            return .invalid(message: Self.l18Text(coordinator.issue) ?? coordinator.serverMessage)
        }
        await coordinator.confirm(review)
        if coordinator.receipt != nil {
            return .submitted(message: coordinator.serverMessage)
        }
        if coordinator.locked { return .unknown }
        if coordinator.issue == "merchant.content.signedOut" { return .signedOut }
        return .failed(message: coordinator.serverMessage ?? Self.l18Text(coordinator.issue))
    }
}

extension L18PublishLive {
    func l18MerchantEditSeed(registrationID: Int) async -> CheinLoad<L18MerchantEditSeed> {
        guard let session = l18Session, session.isSignedIn else { return .failed(message: cheinLiveText("chein.live.publish.signInEditRegistration")) }
        guard registrationID > 0 else { return .empty }
        let coordinator = MerchantContentCoordinator(service: session.merchantContentService, query: .registration(id: registrationID))
        l18EditCoordinators[registrationID] = coordinator
        await coordinator.load()
        guard let snapshot = coordinator.snapshot else {
            if coordinator.issue == "merchant.content.denied" { return .empty }
            return .failed(message: Self.l18Text(coordinator.issue) ?? "")
        }
        let value: MerchantContentValue = snapshot.value
        // MP merchantapply edit gate (the old `MerchantContentEditView(.registrationEdit)`); the server re-checks on save.
        guard MerchantRegistrationEditEligibility.allows(status: value["status"].integer, auditStatus: value["auditStatus"].integer),
              let topicID: Int = value["topicId"].integer, topicID > 0 else { return .empty }
        func text(_ key: String) -> String { (value[key].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        let registered = L18MerchantPlace(name: text("addressName").isEmpty ? text("address") : text("addressName"),
                                          address: text("address"),
                                          latitude: value["latitude"].display ?? "",
                                          longitude: value["longitude"].display ?? "")
        var places: [L18MerchantPlace] = []
        if !registered.address.isEmpty { places.append(registered) }
        var shop: L18MerchantPlace?
        var hours: String = ""
        var shopCover: String = ""
        if let gap = session.makeMerchantApplyShopService() {
            let reply: PlayerGapReply = await gap.fetchMerchantPrefillInfo()
            if case .ok(let data, _) = reply {
                let row = MerchantApplyShop(data)
                if !row.isEmpty {
                    let place = L18MerchantPlace(name: row.name, address: row.address,
                                                 latitude: row.latitude.map { String($0) } ?? "",
                                                 longitude: row.longitude.map { String($0) } ?? "")
                    shop = place
                    hours = row.businessTime
                    shopCover = row.cover?.absoluteString ?? ""
                    if !row.address.isEmpty, row.address != registered.address { places.append(place) }
                }
            }
        }
        let target = L18MerchantApplyTarget(
            topicID: topicID,
            nodeID: value["nodeId"].integer ?? 0,
            topicTitle: text("topicName"),
            chapterTitle: text("chapterName"),
            nodeName: text("nodeName"),
            shop: shop,
            shopHours: hours,
            shopCoverURL: shopCover,
            places: places
        )
        let photos: [String] = text("picUrl").split(separator: ",")
            .map { (part: Substring) -> String in part.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { (url: String) -> Bool in url.hasPrefix("http") }
        let seed = L18MerchantEditSeed(
            registrationID: registrationID,
            target: target,
            place: registered,
            note: text("activityDesc"),
            photoURLs: photos,
            limit: (value["limitNum"].integer ?? 0) > 0 ? String(value["limitNum"].integer ?? 0) : "",
            startDay: String((value["startDate"].text ?? text("topicStartDate")).prefix(10)),
            endDay: String((value["endDate"].text ?? text("topicEndDate")).prefix(10))
        )
        return .loaded(seed)
    }

    func l18SubmitMerchantEdit(registrationID: Int, draft: L18MerchantApplyDraft) async -> L18MerchantApplyResult {
        guard let session = l18Session, session.isSignedIn else { return .signedOut }
        guard let coordinator = l18EditCoordinators[registrationID], let snapshot = coordinator.snapshot,
              let topicID: Int = snapshot.value["topicId"].integer else {
            return .failed(message: cheinLiveText("chein.live.publish.registrationExpired"))
        }
        if coordinator.locked { return .unknown }
        // The registration's own values, with the edited fields on top (dates / availability are left as the server has them).
        var wire = MerchantRegistrationContentDraft(detail: snapshot.value)
        wire.addressName = draft.place.name
        wire.address = draft.place.address
        wire.latitude = draft.place.latitude
        wire.longitude = draft.place.longitude
        wire.activityDesc = draft.note
        wire.picUrl = draft.photoURLs.prefix(MerchantApplyXcx.maximumPhotos).joined(separator: ",")
        wire.limitNum = draft.limit
        if wire.address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return .invalid(message: cheinLiveText("chein.live.publish.pickVenue")) }
        if wire.activityDesc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return .invalid(message: cheinLiveText("chein.live.publish.venueDetails")) }
        if draft.photoURLs.isEmpty { return .invalid(message: cheinLiveText("chein.live.publish.venuePhoto")) }
        let command: MerchantContentCommand = .updateRegistration(id: registrationID, topicID: topicID, draft: wire)
        coordinator.prepare(command)
        guard let review = coordinator.review, review.baseline == snapshot else {
            if coordinator.issue == "merchant.content.signedOut" { return .signedOut }
            return .invalid(message: Self.l18Text(coordinator.issue) ?? coordinator.serverMessage)
        }
        await coordinator.confirm(review)
        if coordinator.receipt != nil {
            return .submitted(message: coordinator.serverMessage)
        }
        if coordinator.locked { return .unknown }
        if coordinator.issue == "merchant.content.signedOut" { return .signedOut }
        return .failed(message: coordinator.serverMessage ?? Self.l18Text(coordinator.issue))
    }
}

/// 我的模板 for studio2-editor's 玩法 sheet: the own shelf the old app reads (`/api/template/my-list`), read only.
/// Every page is read before the list is shown: a list that is cut short would look complete.
@MainActor
final class Studio2TemplatesLive: Studio2TemplatesData {
    private weak var session: AppSession?

    init(session: AppSession) { self.session = session }

    func studio2Templates() async -> CheinLoad<[Studio2GameRef]> {
        guard let session, session.isSignedIn, let account = session.account?.id else { return .failed(message: "") }
        let reader: TemplateOwnShelfReader = session.templateShelfCoordinator().shelfReader
        reader.operationScope = nil
        await reader.refresh()
        while reader.hasMore, !Task.isCancelled {
            let page: Int = reader.page
            await reader.loadMore()
            // The next page failed: the sheet offers 重试.
            guard reader.page > page else { return .failed(message: "") }
        }
        guard !Task.isCancelled, session.account?.id == account else { return .failed(message: "") }
        // `pageLimit` = the most the shelf reads; every other key except `empty` is a failed read.
        switch reader.messageKey {
        case nil, "templateAuthor.shelf.empty", "templateAuthor.shelf.pageLimit": break
        default: return .failed(message: "")
        }
        var games: [Studio2GameRef] = []
        for row in reader.rows {
            guard let status = Self.status(reader.rowStates[row.id]?.personal ?? .unknown) else { continue }
            games.append(Studio2GameRef(templateID: row.id, title: row.title,
                                        cover: QuestifyCardArtwork.safeURL(row.imgUrl)?.absoluteString,
                                        players: row.playersRange, minutes: row.durationMinutes, status: status))
        }
        return games.isEmpty ? .empty : .loaded(games)
    }

    /// Nil = not offered: a rejected template can't go into a story. Without a state from the server the row shows no word.
    private static func status(_ personal: TemplateOwnShelfStateProjection.Personal) -> Studio2GameRef.Status? {
        switch personal {
        case .approved, .unknown: return .ready
        case .draft: return .draft
        case .reviewing: return .review
        case .rejected: return nil
        }
    }
}

@MainActor
enum L18PublishLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L18PublishData.self, L18PublishLive(session: session))
        CheinData.register(Studio2TemplatesData.self, Studio2TemplatesLive(session: session))
        CheinData.register(Studio2Account.self, Studio2Account(
            id: { [weak session] in
                guard let session, session.isSignedIn, let account = session.account else { return nil }
                return String(account.id)
            },
            locationAllowed: { UsageConsentLocationGate.allows },
            askForLocation: { await UsageConsentLocationGate.ensure() }
        ))
    }
}

/// publish-topic content → the project editor's draft. The page has already listed anything that can not be sent
/// (L18TopicStoryWire.swift); this only copies, in order, and the editor's own validation still runs.
enum L18TopicEditWire {
    /// One chapter: stops become nodes (coordinates as MapKit gave them, `templateId`), and on a city route the
    /// story flow becomes `blocks` with every node block pointing at its node. Nil when a node block names a stop
    /// the chapter does not have (never sent with a block missing).
    static func chapter(_ row: L18TopicChapter, product: ProjectEditProduct) -> ProjectEditChapter? {
        var chapter = ProjectEditChapter()
        chapter.name = row.title
        chapter.description = row.story
        var nodeIDs: [String: String] = [:]
        var nodes: [ProjectEditNode] = []
        for stop in row.stops {
            let node = Self.node(stop)
            if !stop.id.isEmpty { nodeIDs[stop.id] = node.id }
            nodes.append(node)
        }
        chapter.nodes = nodes
        if product == .city, !row.blocks.isEmpty {
            var blocks: [ProjectEditBlock] = []
            for item in row.blocks {
                guard let block = Self.block(item, nodeIDs: nodeIDs) else { return nil }
                blocks.append(block)
            }
            chapter.blocks = blocks
        }
        // 章节奖励: the editor's own setter (clipped to 24, never on opening / ending chapters).
        ProjectEditChapterAuthoring.setReward(row.reward, on: &chapter)
        return chapter
    }

    static func node(_ stop: L18TopicStop) -> ProjectEditNode {
        var node = ProjectEditNode()
        node.name = stop.name
        node.address = stop.address
        node.description = stop.about
        node.nodeTime = stop.minutes
        // Empty when no place was picked for the stop; the editor's own check then reports 坐标.
        node.latitude = stop.latitudeText
        node.longitude = stop.longitudeText
        if let id = stop.templateID, id > 0 { node.templateID = id }
        return node
    }

    /// Same kind, same order. Nil only for a node block whose stop is not in the chapter.
    static func block(_ item: L18TopicStoryBlock, nodeIDs: [String: String]) -> ProjectEditBlock? {
        switch item.kind {
        case .text:
            return ProjectEditBlock(kind: .text, content: item.content)
        case .node:
            guard let nodeID = nodeIDs[item.stopID] else { return nil }
            return ProjectEditBlock(kind: .node, nodeID: nodeID)
        case .image:
            return ProjectEditBlock(kind: .image, url: item.url)
        case .audio:
            return ProjectEditBlock(kind: .audio, url: item.url)
        case .branch:
            var block = ProjectEditBlock(kind: .branch, content: item.content)
            block.setField("options", .array(item.options.map { .object(["text": .string($0.text), "to": .string($0.to)]) }))
            return block
        case .line:
            var block = ProjectEditBlock(kind: .line, content: item.content)
            block.setField("speaker", .string(item.speaker))
            return block
        case .divider:
            return ProjectEditBlock(kind: .divider)
        }
    }

    /// 集合地点 through `ProjectTicketMeetingPoint` (name only; no coordinates are invented). City routes only.
    static func ticket(_ row: L18TopicTicket, product: ProjectEditProduct) -> ProjectEditTicket {
        var ticket = ProjectEditTicket()
        ticket.name = row.name
        ticket.price = row.price
        ticket.totalStock = row.stock
        ticket.saleStartTime = row.saleStart
        ticket.saleEndTime = row.saleEnd
        ticket.description = row.note
        let name = row.meetingPoint.trimmingCharacters(in: .whitespacesAndNewlines)
        if product == .city, !name.isEmpty {
            var point = ProjectTicketMeetingPoint(ticket: ticket)
            point.name = name
            // Empty stays empty: the editor's validation reports 集合地点.
            if let applied = try? point.applying(to: ticket) { ticket = applied }
        }
        return ticket
    }
}
