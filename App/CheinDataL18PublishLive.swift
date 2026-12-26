import CheinRoute
import Foundation
import L18Publish
import MapKit
import UIKit

/// Live data for the L18 publish pages, built from the same `AppSession` services the old screens used:
/// - 发布活动 gate: `PlayerGapService.publishPrecheck` (old `ActivityPublishPrecheckGate`).
/// - picker rows: `PublishingService.read` + `PublishingContracts.options` (old `ActivityPublishingView` pickers,
///   `ActivityTemplateSelectionView`, the topic editor's categories).
/// - 发布活动 submit: `PublishingService.prepareActivity` + `publishActivity` (the mini-program's route, one request id
///   until there is an event for it).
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
    /// 编辑活动: the event as it was read, by id, and a save whose answer never came.
    var l18ActivityEdits: [Int: L18ActivityEdit] = [:]
    /// `clubEventTimezone`, read as the club series page reads it.
    lazy var l18TimeFlags: ClubLoopFlags? = session.map { (owner: AppSession) -> ClubLoopFlags in ClubLoopFlags(session: owner) }

    /// 创建玩法: one template per editor visit, written to `api/template/draft` / `api/template/publish`.
    lazy var l18TemplateSaver = L18TemplateSaver(
        owner: { [weak self] in
            guard let session = self?.session, session.isSignedIn else { return nil }
            let identity: String = session.templateAuthoringViewIdentity
            return identity == "signed-out" ? nil : identity
        },
        send: { [weak self] write in await self?.l18SendTemplate(write) ?? .notSent }
    )

    /// 应用 / 复制为新模板: the journaled adoption into a draft of this account, then that draft in the editor visit.
    lazy var l18TemplateAdopter = L18TemplateAdopter()

    init(session: AppSession) {
        self.session = session
    }

    /// The signed-in session, for the provider's extensions in this file.
    var l18Session: AppSession? { session }

    var l18SignedIn: Bool { session?.isSignedIn ?? false }

    var l18StorefrontCountry: String? { RegionalLaunchConfiguration.storefrontMarket?.rawValue }

    /// The server's `clubEventTimezone` switch: only then do the times mean the place's and the zone go out.
    func l18PlaceTimes() async -> Bool {
        guard let flags = l18TimeFlags else { return false }
        return await flags.isOn(.clubEventTimezone)
    }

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
        if case .templateCategories = kind {
            // A stop game's categories (type 4), the old template editor's read, never the route categories (type 1).
            guard let session else { return .failed(message: "") }
            let request: DiscoveryReadRequest<[DiscoveryCategory]> = session.templateMetadataCategoriesRequest()
            do {
                let rows: [DiscoveryCategory] = try await request.read()
                let options: [L18PublishOption] = rows.filter { $0.id > 0 }.map { L18PublishOption(id: $0.id, name: $0.name) }
                return options.isEmpty ? .empty : .loaded(options)
            } catch {
                if (error as? APIError) == .unauthorized { request.onUnauthorized() }
                return .failed(message: "")
            }
        }
        guard let session, let service = session.publishingService, let account = session.publishingSession else {
            return .failed(message: "")
        }
        let query: PublishingRead
        switch kind {
        case .activityCategories:
            query = .categories(activity: true)
        case .topicCategories, .templateCategories:
            query = .categories(activity: false)
        case .templates(let keyword):
            query = .templates(keyword: keyword, scope: "")
        case .collaborators(let keyword):
            query = .collaborators(keyword: keyword)
        }
        do {
            let value: ProjectEditJSON = try await service.read(query, session: account)
            let options: [PublishingOption] = try PublishingContracts.options(value, kind: query)
            var rows: [L18PublishOption] = options.map { L18PublishOption(id: $0.id, name: $0.name, detail: $0.detail) }
            switch kind {
            case .templates:
                rows = rows.map { Self.l18TemplateOption($0, value: value) }
            case .collaborators:
                // No follow count is left out (never `—`); the page names a person without a nickname 城瘾玩家.
                rows = rows.map { option in
                    var next: L18PublishOption = option
                    if next.detail == "—" { next.detail = "" }
                    return next
                }
            default:
                break
            }
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch {
            return .failed(message: error.localizedDescription)
        }
    }

    /// 时长: the old template editor's duration dictionary (`TemplateAuthoringMetadataEditor`); only values that are
    /// whole minutes, once each, in the server's order.
    func l18TemplateDurations() async -> CheinLoad<[Int]> {
        guard let session else { return .failed(message: "") }
        let request: DiscoveryReadRequest<[TemplateMetadataOption]> = session.templateMetadataDictionaryRequest(kind: .duration)
        do {
            let rows: [TemplateMetadataOption] = try await request.read()
            var minutes: [Int] = []
            for row in rows {
                if let value = row.losslessDurationMinutes, value > 0, !minutes.contains(value) { minutes.append(value) }
            }
            return minutes.isEmpty ? .empty : .loaded(minutes)
        } catch {
            if (error as? APIError) == .unauthorized { request.onUnauthorized() }
            return .failed(message: "")
        }
    }

    /// 选择模板: the row's cover, players, minutes and 审核中 (`draftStatus 1` / `status 0`), as the old picker read them.
    static func l18TemplateOption(_ option: L18PublishOption, value: ProjectEditJSON) -> L18PublishOption {
        guard let row = (value.object?["rows"]?.array ?? []).compactMap({ $0.object }).first(where: { $0["id"]?.integer == option.id }) else {
            return option
        }
        var next: L18PublishOption = option
        next.picture = (row["imgUrl"]?.text ?? "").split(whereSeparator: { $0 == "," || $0 == ";" })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { $0.lowercased().hasPrefix("https://") && URL(string: $0)?.host != nil }
        next.detail = (row["players"]?.text ?? row["players"]?.integer.map(String.init) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if let duration = row["duration"]?.integer, duration > 0 { next.minutes = duration > 300 ? duration / 60 : duration }
        if let choice = try? ActivityTemplateChoice(.object(row)) { next.reviewing = choice.availability == .reviewing }
        return next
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
                                longitude: $0.place.longitude, countryCode: $0.countryCode, timeZone: $0.timeZone)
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

    /// The form as the event request reads it. The place keeps the address and coordinates MapKit gave (QA-446); no
    /// template stays no template (QA-445).
    static func l18ActivityWire(_ draft: L18ActivityDraft, coverURL: String) -> ActivityPublishDraft {
        var wire = ActivityPublishDraft()
        wire.name = draft.name
        wire.description = draft.about
        wire.coverURL = coverURL
        wire.addressName = draft.placeName
        if let place = draft.place, let latitude = place.latitude, let longitude = place.longitude {
            wire.place = try? PublishingPlace(id: "\(latitude):\(longitude)", name: place.name, address: place.address,
                                              latitude: latitude, longitude: longitude)
        }
        // Times picked at the place go out as China time with the zone; without a zone, as today.
        let zone: TimeZone? = CheinPlaceTime.zone(draft.timeZone)
        func sent(_ wall: String) -> String { zone.flatMap { CheinPlaceTime.chinaWall(wall, at: $0) } ?? wall }
        wire.start = sent(draft.start)
        wire.end = sent(draft.end)
        wire.timezone = zone?.identifier
        wire.playTemplateID = draft.templateID.flatMap { AuthoringPlayTemplateID(rawValue: $0) }
        wire.categoryIDs = draft.categoryIDs
        wire.collaboratorMemberIDs = draft.collaboratorIDs
        let (start, end): (String, String) = (wire.start, wire.end)
        wire.tickets = draft.tickets.map { (row: L18ActivityTicket) -> ActivityPublishTicket in
            var ticket = ActivityPublishTicket()
            ticket.name = row.name
            ticket.price = row.price
            ticket.stock = row.stock
            ticket.start = start
            ticket.end = end
            return ticket
        }
        return wire
    }

    /// The first field the event can't go out without, for a text that names it.
    static func l18ActivityMissing(_ wire: ActivityPublishDraft) -> String? {
        for step in 0...2 {
            if let field = ActivityPublishingWizard.blockingField(step, wire) { return field }
        }
        return wire.place == nil ? "addressName" : nil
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
        let wire: ActivityPublishDraft = Self.l18ActivityWire(draft, coverURL: coverURL)
        // An event never goes out without its map point: nearby lists, directions and the place check-in need it.
        if let missing = Self.l18ActivityMissing(wire) {
            let words = ActivityPublishingWizardValidationPresentation(locale: cheinLiveLocale)
            return .failed(message: words.message(for: missing))
        }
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
        let outcome: ActivityPublishOutcome = await service.publishActivity(review)
        switch outcome {
        case .published:
            return .published
        case .review:
            return .review
        case .signedOut:
            return .signedOut
        case .rejected(let message):
            return .failed(message: message)
        case .earlierCreated:
            return .earlierCreated
        case .notSent:
            return .failed(message: nil)
        case .unknown:
            return .unknown
        }
    }
}

/// One event open in 发布活动: what the server sent, the form made from it, and the save still without an answer.
struct L18ActivityEdit {
    let source: ActivityEditingSnapshot
    let seed: L18ActivityDraft
    var lost: (draft: ActivityEditingDraft, requestID: String)?
}

extension L18PublishLive {
    func l18LoadActivity(id: Int) async -> L18ActivityLoad {
        guard let session = l18Session, session.isSignedIn else { return .signedOut }
        guard let editing = session.activityEditingService() else { return .failed }
        do {
            let source: ActivityEditingSnapshot = try await editing.service.load(id: id, session: editing.session)
            guard ActivityEditingTicket.isComplete(source) else { return .failed }
            let placeTimes: Bool = await l18PlaceTimes()
            let seed: L18ActivitySeed = Self.l18ActivitySeed(source, placeTimes: placeTimes)
            l18ActivityEdits[id] = L18ActivityEdit(source: source, seed: seed.draft)
            return .loaded(seed)
        } catch {
            return .failed
        }
    }

    func l18SaveActivity(id: Int, draft: L18ActivityDraft) async -> L18PublishWriteResult {
        guard let session = l18Session, session.isSignedIn else { return .signedOut }
        guard let edit = l18ActivityEdits[id], let editing = session.activityEditingService() else { return .failed(message: nil) }
        var wire: ActivityEditingDraft = Self.l18ActivityEditDraft(draft, edit: edit)
        guard wire.changed else {
            // Nothing to send: saved when the event still is what the form shows.
            do {
                let latest: ActivityEditingSnapshot = try await editing.service.load(id: id, session: editing.session)
                return latest.revision != nil && latest.revision == edit.source.revision ? .published : .changed
            } catch {
                return .failed(message: nil)
            }
        }
        var requestID: String = "activity-edit-" + UUID().uuidString.lowercased()
        // The same form after a lost answer is the same request; a changed form is a new one.
        let again: Bool = edit.lost.map { $0.draft.inputs == wire.inputs && $0.draft.tickets == wire.tickets
            && $0.draft.collaborators == wire.collaborators && $0.draft.timezone == wire.timezone } ?? false
        if again, let lost = edit.lost { wire = lost.draft; requestID = lost.requestID }
        do {
            let outcome: PublishingWriteOutcome = try await editing.service.save(wire, requestID: requestID, again: again, session: editing.session)
            switch outcome {
            case .acknowledged:
                l18ActivityEdits[id] = nil
                NotificationCenter.default.post(name: .cyActivityEditSaved, object: nil, userInfo: ["id": id])
                return .published
            case .rejected(let message):
                l18ActivityEdits[id]?.lost = nil
                return .failed(message: message)
            case .unknown:
                l18ActivityEdits[id]?.lost = (wire, requestID)
                return .unknown
            case .notSent:
                return .failed(message: nil)
            }
        } catch let failure as PublishModesError {
            switch failure {
            case .conflict: return .changed
            case .invalidDraft: return .failed(message: cheinLiveText("chein.live.publish.incomplete"))
            case .rejected(let message): return .failed(message: message)
            default: return .failed(message: nil)
            }
        } catch {
            return .failed(message: nil)
        }
    }

    /// The form of an event as `api/activity/info` sends it (mini-program `applyExistingActivity`). With `placeTimes`
    /// and the event's own `timezone`, the times are the place's (from `startAtUtc` / `endAtUtc`, else the China text).
    static func l18ActivitySeed(_ source: ActivityEditingSnapshot, placeTimes: Bool = false) -> L18ActivitySeed {
        func trimmed(_ value: String?) -> String { (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        let zone: String? = placeTimes ? CheinPlaceTime.zone(source.raw["timezone"]?.text)?.identifier : nil
        func wall(_ field: ActivityEditingField, utc: String) -> String {
            let text: String = source.text(field)
            let shown: String = zone.flatMap { CheinPlaceTime.wallText(utc: source.raw[utc]?.text, chinaText: text, timezone: $0) } ?? text
            return String((ProjectEditValidation.dateTime(shown) ?? "").prefix(16))
        }
        func option(_ row: ProjectEditJSON, id: String, name: String) -> L18PublishOption? {
            guard let row = row.object, let value = row[id]?.integer, value > 0 else { return nil }
            return L18PublishOption(id: value, name: trimmed(row[name]?.text))
        }
        let categories: [L18PublishOption] = (source.raw["sysCategoryList"]?.array ?? [])
            .compactMap { option($0, id: "id", name: "categoryName") }.filter { !$0.name.isEmpty }
        let categoryIDs: [Int] = categories.isEmpty
            ? source.text(.categoryIds).split(separator: ",").compactMap { Int($0) }.filter { $0 > 0 }
            : categories.map(\.id)
        let partners: [L18PublishOption] = (source.raw["collaboratorsList"]?.array ?? [])
            .compactMap { option($0, id: "memberId", name: "memberNickname") }.filter { $0.id != source.ownerID }
        let templateID: Int? = Int(source.text(.templateId))
        let cover: String = source.text(.imgUrl)
        let placeName: String = source.text(.addressName)
        let place: L18PublishPlace? = placeName.isEmpty ? nil : L18PublishPlace(
            name: placeName, address: source.text(.address),
            latitude: Double(source.text(.latitude)), longitude: Double(source.text(.longitude)), timeZone: zone)
        var draft = L18ActivityDraft(
            name: source.text(.name), about: source.text(.description), placeName: placeName,
            start: wall(.startDate, utc: "startAtUtc"),
            end: wall(.endDate, utc: "endAtUtc"),
            categoryIDs: categoryIDs, templateID: templateID, collaboratorIDs: partners.map(\.id),
            tickets: ActivityEditingTicket.list(source).map {
                L18ActivityTicket(name: $0.name, price: $0.price, stock: $0.stock, serverID: $0.id)
            },
            coverURL: cover.isEmpty ? nil : cover, place: place)
        draft.timeZone = zone
        return L18ActivitySeed(draft: draft, categories: categories,
                               template: templateID.map { L18PublishOption(id: $0, name: trimmed(source.raw["templateName"]?.text)) },
                               collaborators: partners, locked: source.timeLocationLocked)
    }

    /// What 保存 sends. A field the form did not change keeps the server's own spelling (a picture list, coordinates,
    /// seconds). Tickets go out as a whole list only when one of them or the event's time changed (each then runs for the
    /// whole event), partners only when they changed; a list left out stays as the server has it.
    static func l18ActivityEditDraft(_ form: L18ActivityDraft, edit: L18ActivityEdit) -> ActivityEditingDraft {
        func trimmed(_ value: String) -> String { value.trimmingCharacters(in: .whitespacesAndNewlines) }
        let source: ActivityEditingSnapshot = edit.source
        let seed: L18ActivityDraft = edit.seed
        var wire = ActivityEditingDraft(source: source)
        if trimmed(form.name) != trimmed(seed.name) { wire.set(.name, trimmed(form.name)) }
        if trimmed(form.about) != trimmed(seed.about) { wire.set(.description, trimmed(form.about)) }
        if form.coverURL != seed.coverURL {
            wire.set(.imgUrl, form.coverURL ?? "")
            wire.set(.imgArr, form.coverURL ?? "")
        }
        if form.place != seed.place, let place = form.place {
            wire.set(.addressName, place.name)
            wire.set(.address, place.address)
            wire.set(.latitude, place.latitude.map { String($0) } ?? "")
            wire.set(.longitude, place.longitude.map { String($0) } ?? "")
        }
        // Times picked at the place go out as China time with the zone. A new zone keeps the clock and moves the moment.
        let zone: TimeZone? = CheinPlaceTime.zone(form.timeZone)
        func sent(_ wall: String) -> String {
            let china: String = zone.flatMap { CheinPlaceTime.chinaWall(wall, at: $0) } ?? wall
            return ProjectEditValidation.dateTime(china) ?? china
        }
        let rezoned: Bool = zone != nil && form.timeZone != seed.timeZone
        if form.start != seed.start || rezoned { wire.set(.startDate, sent(form.start)) }
        if form.end != seed.end || rezoned { wire.set(.endDate, sent(form.end)) }
        wire.timezone = zone?.identifier
        if Set(form.categoryIDs) != Set(seed.categoryIDs) {
            wire.set(.categoryIds, form.categoryIDs.map(String.init).joined(separator: ","))
        }
        if form.templateID != seed.templateID { wire.set(.templateId, form.templateID.map(String.init) ?? "") }
        let kept: [Int: ActivityEditingTicket] = Dictionary(
            ActivityEditingTicket.list(source).compactMap { ticket in ticket.id.map { ($0, ticket) } }, uniquingKeysWith: { first, _ in first })
        if form.tickets != seed.tickets || form.start != seed.start || form.end != seed.end || rezoned {
            wire.tickets = form.tickets.map { row in
                ActivityEditingTicket(id: row.serverID, name: row.name, price: row.price, stock: row.stock,
                                      note: row.serverID.flatMap { kept[$0]?.note } ?? "")
            }
        }
        // The owner's own row is not in the form; it goes back where the server had it.
        let rows: [ProjectEditJSON]? = source.raw["collaboratorsList"]?.array
        let owner: Bool = (rows ?? []).contains { $0.object?["memberId"]?.integer == source.ownerID }
        if form.collaboratorIDs != seed.collaboratorIDs {
            wire.collaborators = (owner ? [source.ownerID] : []) + form.collaboratorIDs.filter { $0 != source.ownerID }
        }
        return wire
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
        } catch {
            return .unavailable
        }
        let receipt: ActivityCoverReceipt
        do {
            receipt = try await service.upload(review, current: { [weak session] in session?.publishingSession == account })
        } catch ActivityCoverFailure.rejected(let message) {
            return .failed(message: message.isEmpty ? nil : message)
        } catch {
            // No clear answer: the page says 封面上传失败，请重试, and the next try is open (QA-440).
            return .failed(message: nil)
        }
        var applied: String?
        let ok: Bool = service.apply(receipt, current: { [weak session] in session?.publishingSession == account }, consume: { reference in
            applied = reference
            return true
        })
        guard ok, let url = applied else { return .failed(message: nil) }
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
        guard let wire = await l18Wire(draft, baseline: baseline, coordinator: coordinator, session: session) else {
            return .invalid(missing: [Self.l18Text("projectEdit.validation.references") ?? draft.name])
        }
        return await l18SubmitWire(wire, coordinator: coordinator)
    }

    /// The page's draft in the project editor's wire shape, on top of `baseline` (fields the page has no input for
    /// keep the baseline's values). Shared by 发布主题 and publish-topic's save / send (CheinDataL18TopicSendLive).
    /// Nil when a chapter refers to something it can't hold (`L18TopicEditWire.chapter`).
    func l18Wire(_ draft: L18TopicDraft, baseline: ProjectEditSnapshot, coordinator: ProjectEditCoordinator,
                 session: AppSession) async -> ProjectEditDraft? {
        let product: ProjectEditProduct = draft.freeExplore ? .freeExplore : .city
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
            guard let chapter = L18TopicEditWire.chapter(row, product: product) else { return nil }
            chapters.append(chapter)
        }
        wire.chapters = chapters
        wire.tickets = draft.tickets.map { L18TopicEditWire.ticket($0, product: product) }
        // 归属俱乐部: a club the author owns (a pass route needs one; `openClubPool` then goes out as 0).
        if let club = draft.clubID, club > 0 { wire.clubID = club }
        // 通行证 route (country not CN): no tickets, the pass price the server needs, the end of sale, no recruitDeadline.
        if draft.pass { L18TopicEditWire.applyPass(to: &wire) }
        return wire
    }

    private func l18SubmitWire(_ wire: ProjectEditDraft, coordinator: ProjectEditCoordinator) async -> L18TopicSubmitResult {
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
        var info = L18PartnerInfo(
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
        info.termsKnown = L18PartnerTerms.known(mode: terms.mode, share: share, fee: terms.fixedFee)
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
        case .templatePicture, .storyPicture:
            // 创建玩法 and 故事流 pictures: `api/common/uploadOSS` as they are (MP `chooseImage` → upload-client).
            // An upload without an answer leaves at most an unused file; the author picks again.
            guard let uploader = session.makePlayerContentImageUploader() else { return .unavailable }
            guard let jpeg = PlayerContentImageUploader.jpeg(from: image) else { return .failed(message: nil) }
            do {
                let url: String = try await uploader.upload(jpeg: jpeg, bizType: "image_free")
                return .uploaded(url: url)
            } catch PlayerContentImageUploader.Failure.notSignedIn {
                return .signedOut
            } catch {
                return .failed(message: nil)
            }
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

    /// 故事流 audio (MP `chooseDocument` → `api/common/uploadOSS`). An upload without an answer leaves at most an
    /// unused file; the author picks again.
    func l18UploadAudio(_ audio: Data, fileName: String) async -> L18CoverUploadResult {
        guard let session = l18Session, session.isSignedIn else { return .signedOut }
        guard L18TopicAudio.refusal(fileName: fileName, byteCount: audio.count) == nil,
              let fileType = L18TopicAudio.fileType(fileName) else { return .failed(message: nil) }
        guard let uploader = session.makePlayerContentImageUploader() else { return .unavailable }
        do {
            let url: String = try await uploader.upload(audio: audio, fileType: fileType, fileName: fileName,
                                                        mime: L18TopicAudio.mime(fileType))
            return .uploaded(url: url)
        } catch PlayerContentImageUploader.Failure.notSignedIn {
            return .signedOut
        } catch PlayerContentImageUploader.Failure.rejected(let message) {
            return .failed(message: message)
        } catch {
            return .failed(message: nil)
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
        case .ended: state = "closed"
        // An accepted co-op invite is hosting (合作已达成), not over; past the topic's end it is over.
        case .cooped: state = L18MerchantCoop.state(endDay: facts.endDate, today: facts.today)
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
        info.countsKnown = detail["totalOrderNum"].integer != nil && detail["verifiedNum"].integer != nil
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
        let photos: [String] = Self.l18MerchantShownPhotos(text("picUrl"))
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

    /// The stored `picUrl` as the edit form shows it: uploaded pictures only, in order.
    static func l18MerchantShownPhotos(_ picUrl: String) -> [String] {
        picUrl.split(separator: ",")
            .map { (part: Substring) -> String in part.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { (url: String) -> Bool in url.hasPrefix("http") }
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
        // Photos the user left alone go back exactly as the server has them (`wire` starts from the stored detail).
        if draft.photoURLs != Self.l18MerchantShownPhotos(wire.picUrl) {
            wire.picUrl = draft.photoURLs.prefix(MerchantApplyXcx.maximumPhotos).joined(separator: ",")
        }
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
        // A shelf that can't be read to its end is 模板加载失败, not an empty 我的模板.
        guard await reader.refreshAll(), session.account?.id == account else { return .failed(message: "") }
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
        // 序章 / 结局 as the mini-program sends them (`opening: true`; the one ending is the fallback).
        if product == .city, row.opening { chapter.preserved["opening"] = .bool(true) }
        if product == .city, row.ending, !row.opening { chapter.preserved["ending"] = .object(["fallback": .bool(true)]) }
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
        // One picture per stop: the uploaded or stored photo.
        if let url = stop.photoURL, !url.isEmpty { node.imgUrl = url }
        return node
    }

    /// Same kind, same order. Nil only for a node block whose stop is not in the chapter.
    static func block(_ item: L18TopicStoryBlock, nodeIDs: [String: String]) -> ProjectEditBlock? {
        switch item.kind {
        case .text:
            return ProjectEditBlock(kind: .text, content: item.content)
        case .node:
            guard let nodeID = nodeIDs[item.stopID] else { return nil }
            var block = ProjectEditBlock(kind: .node, nodeID: nodeID)
            // 序章 story game: played without reaching a place (template, no coordinates).
            if let required = item.locationRequired { block.setField("locationRequired", .bool(required)) }
            return block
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
            if !item.url.isEmpty { block.setField("audioUrl", .string(item.url)) }
            return block
        case .divider:
            return ProjectEditBlock(kind: .divider)
        }
    }

    /// `selfPlayPrice` of a pass route: an internal value the server needs; it is never shown on any page.
    static let passSelfPlayPrice = 29

    /// A 通行证 route: `tickets` empty, `selfPlay` 1, `selfPlayPrice` 29, `selfPlayQuota` left out, `saleEndAt` = the
    /// route's end, `recruitDeadline` empty (city routes never send it). Start and end stay as the author set them.
    static func applyPass(to wire: inout ProjectEditDraft) {
        wire.tickets = []
        wire.recruitDeadline = ""
        wire.preserved["selfPlay"] = .number(1)
        wire.preserved["selfPlayPrice"] = .number(Decimal(passSelfPlayPrice))
        wire.preserved.removeValue(forKey: "selfPlayQuota")
        if let end = ProjectEditValidation.dateTime(wire.endDate, endOfDay: true) {
            wire.preserved["saleEndAt"] = .string(end)
        } else {
            wire.preserved.removeValue(forKey: "saleEndAt")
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

// MARK: - 创建玩法 (`template-editor`)

/// The 创建玩法 form on the old template core: `TemplateAuthoringDraft` and its advanced sections. A form field the
/// core has no place for is listed in `unsupported` (and nothing is sent), never dropped.
enum L18TemplateWire {
    struct Mapped: Equatable {
        var draft: TemplateAuthoringDraft
        var unsupported: [String]
    }

    /// Editor game key → the core's advanced section. A game missing here has no section in the core.
    static let sections: [String: String] = [
        "qaText": "qa", "qaPick": "qa", "qaShot": "qa", "pricePair": "pricePair", "blindTaste": "blindTaste",
        "predict": "predict", "photoCheck": "photoCheck", "objectCard": "photoCheck", "coin": "coinFlip",
        "dice": "diceRoll", "random": "random", "check": "check", "d20": "diceRoll", "sort": "sort", "match": "match",
        "classify": "classify", "barter": "barter", "estimate": "estimate", "hidden": "hiddenObject",
        "profile": "profile", "mixer": "mixer", "note": "note", "dailySign": "dailySign", "album": "album",
        "steps": "steps", "react": "reaction", "shake": "ballShake", "quiet": "quietHold", "compass": "compass",
        "shout": "shout", "countdown": "countdown", "stopwatch": "stopwatch", "typeIn": "typeIn", "branch": "branch"
    ]

    /// 作答规则 次数上限 has a place only in these sections.
    static let triesSections: Set<String> = ["qa", "pricePair", "hiddenObject"]

    static func trim(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// An uploaded picture / file. Bundled samples and local files are not.
    static func remote(_ text: String) -> Bool {
        let value = trim(text).lowercased()
        return value.hasPrefix("https://") || value.hasPrefix("http://")
    }

    static func map(_ form: L18TemplateDraft, mode: L18TemplateSaveMode) -> Mapped {
        var missing: [String] = []
        func lost(_ key: String) { if !missing.contains(key) { missing.append(key) } }
        var d = TemplateAuthoringDraft(title: trim(form.title))
        d.description = trim(form.highlights)
        // MP `from=fabu`: a story's template is a draft that is not synced to the library.
        d.isSync = mode == .story ? 0 : 1
        // The page uploads every picture the user picked; one without a URL is an untouched sample and stays out.
        if remote(form.cover) { d.imgUrl = trim(form.cover) }
        // 玩法类别: the server's ids (`activityCategoryids`, the first one as `categoryId`). The page's own sample list
        // has no server ids.
        let categoryIDs = form.categoryIDs.filter { $0 > 0 }
        if !categoryIDs.isEmpty {
            d.activityCategoryids = categoryIDs.map(String.init).joined(separator: ",")
            d.categoryId = categoryIDs[0]
        } else if !form.categories.isEmpty {
            lost("categories")
        }
        let materials = trim(form.materials)
        if !materials.isEmpty { d.requiredMaterials = materials }
        if let minutes = form.minutes, minutes > 0 { d.duration = minutes }
        let rules = form.rules.map(trim).filter { !$0.isEmpty }
        if !rules.isEmpty { d.ruleInstructions = rules.joined(separator: "\n") }

        // 参与方式 is the core's completion method.
        switch form.join {
        case "direct": d.validationMethod = .manual
        case "scan": d.validationMethod = .scan
        default: d.validationMethod = .gps
        }
        if form.join == "scan" {
            d.advanced.setScanReplyEnabled(form.scanReply)
            if form.scanReply { d.advanced.set("scan", "reply", .string(trim(form.scanText))) }
        }

        let finish = form.modules.contains("finish") && !form.game.isEmpty
        d.finishEnabled = finish
        if finish {
            if let section = sections[form.game] {
                game(form, section: section, into: &d.advanced, lost: lost)
                // The form offers 内嵌故事流 (its default) for every game, but most games only play full screen
                // (`presentationRequiresFullscreen`); the core refuses those inline, so they go as 整屏.
                let fullscreen = form.present == "fullscreen" || d.advanced.presentationRequiresFullscreen
                d.advanced.setPresentation(fullscreen ? "fullscreen" : "inline")
                if form.tries != 0 {
                    if triesSections.contains(section) { d.advanced.set(section, "maxTries", .number(Double(form.tries))) } else { lost("tries") }
                }
            } else {
                lost(form.game)
            }
        }
        if form.questionAudio { lost("questionAudio") }

        // 提示: the core's three legacy hints (一级, 二级, 备用答案 as `answerReveal`), only on a location node.
        if form.hints, [form.hint1, form.hint2, form.hint3].contains(where: { !trim($0).isEmpty }) {
            if d.validationMethod == .gps {
                d.legacyHintsEnabled = true
                d.hint1 = trim(form.hint1)
                d.hint2 = trim(form.hint2)
                d.answerReveal = trim(form.hint3)
            } else {
                lost("hints")
            }
        }

        // 成功反馈 / 失败反馈 → `outcomeRules` (`TemplateR5Authoring`).
        for (key, on, text) in [("pass", form.feedbackPass, form.feedbackPassText), ("fail", form.feedbackFail, form.feedbackFailText)] where on && !trim(text).isEmpty {
            if let next = try? TemplateR5Authoring.replacing(["reply": .string(trim(text))], at: .outcome(key), in: d.advanced) {
                d.advanced = next
            } else {
                lost(key == "pass" ? "feedbackPass" : "feedbackFail")
            }
        }

        // 游戏工具: 语音讲解 rides on the voice module; the rest have no place.
        for tool in form.tools where tool != "voice" { lost(tool) }

        // 完成奖励.
        let reward = form.modules.contains("reward") && (form.rewardCoupon || form.rewardMedal)
        d.rewardEnabled = reward
        if reward {
            // The coupon picker lists sample coupons, not the account's own.
            if form.rewardCoupon { lost("coupon") }
            if form.rewardMedal {
                let name = trim(form.medalName)
                if !name.isEmpty { d.medalName = name }
                if remote(form.medalImage) { d.medalImg = trim(form.medalImage) }
                d.medalStyle = form.medalStyle == "enamel" ? "enamel" : "glow"
            }
        }

        // 剧情故事.
        if form.modules.contains("story") {
            var beats: [TemplateStoryBeat] = []
            for beat in form.beats {
                beats.append(TemplateStoryBeat(text: beat.text, tag: trim(beat.tag), imgs: beat.images.filter(remote)))
            }
            if beats.contains(where: { !trim($0.text).isEmpty || !$0.imgs.isEmpty }) {
                d.storyEnabled = true
                do { try d.setStory(beats) } catch { lost("story") }
            }
        }

        // 语音讲解.
        if form.modules.contains("voice"), !trim(form.voice).isEmpty {
            if remote(form.voice) { d.voiceEnabled = true; d.audioUrl = trim(form.voice) } else { lost("voice") }
        }

        // 发布 checks everything: what the form has no field for (人数, 时长, server categories) is listed.
        if mode == .publish {
            for issue in d.publishIssues {
                let key = String(issue.split(separator: ".").last ?? "")
                // A locked game part (own template) goes back as the server has it; its checks are the server's.
                if form.gameLocked, ["finish", "answer", "question", "choices", "correctAnswer"].contains(key) { continue }
                switch key {
                case "duration": lost("minutes")
                case "category": lost("categories")
                default: lost(key)
                }
            }
        }
        // What the core's own check refuses after the mapping (a section the form cannot fill) is not sent either.
        if missing.isEmpty, finish, !d.advanced.issues.isEmpty { lost(form.game) }
        return Mapped(draft: d, unsupported: missing)
    }

    /// The core's own rule for one game of the form (`presentationRequiresFullscreen`), so the page and the save agree.
    static func needsFullscreen(_ game: String) -> Bool {
        guard let section = sections[game] else { return false }
        var advanced = TemplateAdvancedDraft()
        advanced.set(section, "enabled", .bool(true))
        return advanced.presentationRequiresFullscreen
    }

    private static func game(_ form: L18TemplateDraft, section: String, into a: inout TemplateAdvancedDraft, lost: (String) -> Void) {
        func text(_ field: String, _ value: String) { a.set(section, field, .string(trim(value))) }
        a.set(section, "enabled", .bool(true))
        let options = form.options.filter { !trim($0.text).isEmpty }
        let keys = ["A", "B", "C", "D", "E", "F"]
        if remote(form.questionImage) {
            if section == "qa" { text("imageUrl", form.questionImage) } else { lost("questionImage") }
        }
        switch form.game {
        case "qaText":
            text("mode", "TYPE"); text("title", form.question); text("answerText", form.answer)
            a.set(section, "reveal", .bool(form.revealAnswer))
        case "qaPick":
            text("mode", "PICK"); text("title", form.question)
            a.set(section, "reveal", .bool(form.revealAnswer))
            a.set(section, "options", .array(options.enumerated().map { index, option in
                .object(["id": .string("opt_\(index + 1)"), "label": .string(trim(option.text)), "fb": .string(""), "correct": .bool(option.correct)])
            }))
        case "qaShot":
            text("mode", "SHOT"); text("title", form.question); text("answerText", form.answer); text("shotNote", form.photoPrompt)
        case "blindTaste":
            text("title", form.question)
            let rows = Array(options.prefix(keys.count).enumerated())
            a.set(section, "options", .array(rows.map { index, option in .object(["key": .string(keys[index]), "label": .string(trim(option.text))]) }))
            text("answerKey", rows.first(where: { $0.element.correct }).map { keys[$0.offset] } ?? "")
        case "predict":
            text("question", form.question)
            a.set(section, "options", .array(options.prefix(4).enumerated().map { index, option in
                .object(["key": .string(keys[index]), "label": .string(trim(option.text))])
            }))
        case "photoCheck", "objectCard":
            // The editor's only field is the photo requirement; the game's title is the template's title.
            // An own photo game keeps its own title when it has one (`gameTitle`).
            text("title", form.gameTitle.isEmpty ? form.title : form.gameTitle); text("requirement", form.photoPrompt)
            text("mode", form.game == "objectCard" ? "CARD" : "")
        case "coin":
            text("kicker", form.question)
            a.setNested(section, "heads", "action", trim(form.heads))
            a.setNested(section, "tails", "action", trim(form.tails))
        case "dice":
            text("kicker", form.question)
            for (index, face) in form.faces.prefix(6).enumerated() { a.setFace(index, trim(face)) }
        case "d20":
            a.setDiceMode("d20")
            text("kicker", form.question)
            a.set(section, "dc", .number(Double(form.dc)))
            a.set(section, "modifier", .number(Double(form.bonus)))
            text("rollMode", ["advantage", "disadvantage"].contains(form.roll) ? form.roll : "normal")
            text("successText", form.passText); text("failText", form.failText)
        case "check":
            text("tier", ["easy", "hard"].contains(form.tier) ? form.tier : "medium")
            text("successText", form.passText); text("failText", form.failText)
        case "random":
            let cards = form.cards.map(trim).filter { !$0.isEmpty }
            a.set(section, "items", .array(cards.enumerated().map { index, card in
                .object(["id": .string("card_\(index + 1)"), "label": .string(card), "weight": .number(1), "content": .string(card)])
            }))
        case "estimate":
            text("title", form.question)
            if let value = Double(trim(form.guess)) { a.set(section, "answer", .number(value)) } else if !trim(form.guess).isEmpty { lost("guess") }
        case "branch":
            branch(form, into: &a)
        default:
            // Games with no fields in the editor take the core's defaults; its own check decides.
            break
        }
    }
}

extension L18TemplateWire {
    /// 分支剧情 as the core's `branch` section: the opening step (the question and its scene) with one option per
    /// choice, each leading to its own ending. A choice read from the server keeps its ids and outcome code, and its
    /// ending's label and its option's score are not written (the save keeps the server's); a new one gets free ids
    /// and the defaults.
    static func branch(_ form: L18TemplateDraft, into a: inout TemplateAdvancedDraft) {
        let startID: String = trim(form.branchStart).isEmpty ? "start" : trim(form.branchStart)
        let choices: [L18TemplateBranchChoice] = form.branch.filter { (choice: L18TemplateBranchChoice) -> Bool in !trim(choice.label).isEmpty }
        var used: Set<String> = [startID]
        for choice in choices {
            if !choice.optionID.isEmpty { used.insert(choice.optionID) }
            if !choice.stepID.isEmpty { used.insert(choice.stepID) }
        }
        func fresh(_ stem: String) -> String {
            var number: Int = 1
            while used.contains(stem + "_" + String(number)) { number += 1 }
            let id: String = stem + "_" + String(number)
            used.insert(id)
            return id
        }
        var options: [TemplateAuthoringJSON] = []
        var endings: [TemplateAuthoringJSON] = []
        for choice in choices {
            let optionID: String = choice.optionID.isEmpty ? fresh("opt") : choice.optionID
            let stepID: String = choice.stepID.isEmpty ? fresh("end") : choice.stepID
            var option: [String: TemplateAuthoringJSON] = ["id": .string(optionID), "label": .string(trim(choice.label)), "nextStepId": .string(stepID)]
            if choice.optionID.isEmpty { option["score"] = .number(0) }
            options.append(.object(option))
            let outcome: String = choice.outcome.isEmpty ? "COMPLETED" : choice.outcome
            var ending: [String: TemplateAuthoringJSON] = ["id": .string(stepID), "title": .string(trim(choice.ending)),
                                                          "body": .string(trim(choice.endingText)), "terminal": .bool(true),
                                                          "outcomeCode": .string(outcome), "options": .array([])]
            if choice.stepID.isEmpty {
                ending["outcomeLabel"] = .string(trim(choice.ending).isEmpty ? TemplateBranchComposition.defaultOutcomeLabel : trim(choice.ending))
            }
            endings.append(.object(ending))
        }
        let start: [String: TemplateAuthoringJSON] = ["id": .string(startID), "title": .string(trim(form.question)),
                                                     "body": .string(trim(form.branchLead)), "terminal": .bool(false), "options": .array(options)]
        a.set("branch", "startStepId", .string(startID))
        a.set("branch", "steps", .array([.object(start)] + endings))
    }
}

/// One write on the server's own routes (`POST api/template/draft` / `api/template/publish`). The body is the old
/// core's `TemplateAuthoringContract.payload` (JSON fields such as `advancedConfigJson` / `storyJson` stay strings)
/// plus `requestId`, `status` 0 on a draft, and `id` when it updates a draft of this visit.
struct L18TemplateWrite: Equatable {
    let path: String
    let requestID: UUID
    let body: [String: TemplateAuthoringJSON]

    static func make(_ draft: TemplateAuthoringDraft, mode: L18TemplateSaveMode, requestID: UUID, templateID: Int?,
                     edit: L18TemplateEdit? = nil) throws -> Self {
        var body = try TemplateAuthoringContract.payload(draft)
        if let edit {
            // One of the author's own templates: the server's template, with only what the form changed.
            let before: [String: TemplateAuthoringJSON] = try TemplateAuthoringContract.payload(edit.loaded)
            body = L18TemplateEdit.patch(base: edit.base, before: before, after: body)
        }
        body["requestId"] = .string(requestID.uuidString.lowercased())
        if mode != .publish { body["status"] = .number(0) }
        if let templateID { body["id"] = .number(Double(templateID)) }
        return .init(path: mode == .publish ? "api/template/publish" : "api/template/draft", requestID: requestID, body: body)
    }

    func urlRequest(baseURL: URL, token: String) throws -> URLRequest {
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("1", forHTTPHeaderField: "X-Author-Exact-Ids")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        request.httpBody = try encoder.encode(body)
        return request
    }

    enum Answer: Equatable {
        case saved(Int)
        /// `code` other than 200 with the server's `msg` (rate limit, text check, …); nothing was saved.
        case refused(String?)
        case signedOut
        /// Not sent (no approved route in this build).
        case notSent
        /// Sent, no readable answer.
        case noAnswer
    }

    static func answer(_ data: Data, status: Int) -> Answer {
        if status == 401 { return .signedOut }
        guard let envelope = try? JSONDecoder().decode([String: TemplateAuthoringJSON].self, from: data),
              let code = envelope["code"]?.integer else {
            // A bare 403 is a refusal (a picture of another account): nothing was saved.
            return status == 403 ? .refused(nil) : .noAnswer
        }
        if code == 401 { return .signedOut }
        guard code == 200 else {
            let message = envelope["msg"]?.string?.trimmingCharacters(in: .whitespacesAndNewlines)
            return .refused(message?.isEmpty == false ? message : nil)
        }
        let raw = envelope["data"]?.object?["id"] ?? envelope["data"]
        guard let id = raw?.integer, id > 0 else { return .noAnswer }
        return .saved(id)
    }
}

/// One editor visit = one template: a new `requestId` per save, the same one for the same body sent again; a later
/// change updates the template with the id the server returned. One write at a time; dropped on account change.
@MainActor
final class L18TemplateSaver {
    struct Visit {
        let owner: String
        var templateID: Int?
        /// The form and mode of the last write.
        var form: TemplateAuthoringDraft?
        var mode: L18TemplateSaveMode?
        var write: L18TemplateWrite?
        /// The last write got no answer: it is sent again, unchanged, before anything else.
        var unanswered = false
        var refused = false
        var saved: L18TemplateSaveResult?
        var busy = false
        /// Editing one of the author's own templates (`l18LoadTemplate`): the template as the server sent it.
        var edit: L18TemplateEdit?
    }

    private let owner: () -> String?
    private let send: (L18TemplateWrite) async -> L18TemplateWrite.Answer
    private(set) var visits: [UUID: Visit] = [:]
    /// Visits of an earlier account: never sent again.
    private(set) var dropped: Set<UUID> = []

    init(owner: @escaping () -> String?, send: @escaping (L18TemplateWrite) async -> L18TemplateWrite.Answer) {
        self.owner = owner
        self.send = send
    }

    func end(_ visit: UUID) { visits[visit] = nil }

    /// A visit that edits one of the author's own templates: its id, the server's fields and the form as it was read.
    /// False when no account is signed in.
    func prime(_ id: UUID, templateID: Int, edit: L18TemplateEdit) -> Bool {
        guard let current = owner() else { return false }
        drop(except: current)
        var visit = Visit(owner: current)
        visit.templateID = templateID
        visit.edit = edit
        visits[id] = visit
        return true
    }

    private func drop(except owner: String?) {
        for (id, visit) in visits where visit.owner != owner {
            visits[id] = nil
            dropped.insert(id)
        }
    }

    func save(_ form: L18TemplateDraft, as mode: L18TemplateSaveMode, visit id: UUID) async -> L18TemplateSaveResult {
        guard let current = owner() else {
            drop(except: nil)
            return .signedOut
        }
        drop(except: current)
        guard !dropped.contains(id) else { return .notSent }
        if visits[id] == nil { visits[id] = Visit(owner: current) }
        guard visits[id]?.busy == false else { return .notSent }
        let mapped = L18TemplateWire.map(form, mode: mode)
        guard mapped.unsupported.isEmpty else { return .unsupported(mapped.unsupported) }

        // A write without an answer goes again first: the same body with the same requestId.
        if let visit = visits[id], visit.unanswered, let pending = visit.write {
            let again = await run(pending, visit: id, owner: current)
            let unchanged = visits[id]?.form == mapped.draft && visits[id]?.mode == mode
            switch again {
            case .saved, .rejected:
                // Saved: a change goes on as an update. Refused: nothing was saved, a change goes as a new write.
                if unchanged { return again }
            default:
                return again
            }
        }
        guard let visit = visits[id] else { return .notSent }
        let same = visit.form == mapped.draft && visit.mode == mode
        if same, let saved = visit.saved { return saved }
        let write: L18TemplateWrite
        if same, visit.refused, let previous = visit.write {
            // 完成 again after a refusal with nothing changed: the same requestId.
            write = previous
        } else {
            guard let made = try? L18TemplateWrite.make(mapped.draft, mode: mode, requestID: UUID(), templateID: visit.templateID,
                                                        edit: visit.edit) else { return .notSent }
            write = made
        }
        visits[id]?.form = mapped.draft
        visits[id]?.mode = mode
        visits[id]?.write = write
        visits[id]?.saved = nil
        visits[id]?.refused = false
        return await run(write, visit: id, owner: current)
    }

    private func run(_ write: L18TemplateWrite, visit id: UUID, owner current: String) async -> L18TemplateSaveResult {
        visits[id]?.busy = true
        visits[id]?.unanswered = true
        let answer = await send(write)
        guard owner() == current, visits[id] != nil else {
            drop(except: owner())
            return owner() == nil ? .signedOut : .notSent
        }
        visits[id]?.busy = false
        switch answer {
        case .saved(let templateID):
            visits[id]?.unanswered = false
            visits[id]?.templateID = templateID
            let draft = visits[id]?.form ?? TemplateAuthoringDraft()
            let result = L18TemplateSaveResult.saved(id: templateID, title: draft.title, cover: draft.imgUrl ?? "",
                players: draft.players ?? "", minutes: draft.duration, status: write.path == "api/template/publish" ? .review : .draft)
            visits[id]?.saved = result
            return result
        case .refused(let message):
            visits[id]?.unanswered = false
            visits[id]?.refused = true
            return .rejected(message: message)
        case .signedOut:
            visits[id]?.unanswered = false
            visits[id]?.write = nil
            return .signedOut
        case .notSent:
            visits[id]?.unanswered = false
            visits[id]?.write = nil
            return .notSent
        case .noAnswer:
            return .unknown
        }
    }
}

extension L18PublishLive {
    func l18GameNeedsFullscreen(_ game: String) -> Bool { L18TemplateWire.needsFullscreen(game) }

    func l18SaveTemplate(_ draft: L18TemplateDraft, as mode: L18TemplateSaveMode, visit: UUID) async -> L18TemplateSaveResult {
        guard let session = l18Session, session.isSignedIn else { return .signedOut }
        return await l18TemplateSaver.save(draft, as: mode, visit: visit)
    }

    func l18EndTemplateVisit(_ visit: UUID) {
        l18TemplateSaver.end(visit)
    }

    /// The approved, fenced sender for one template write (`MPFirstPublishApprovals.templateAuthoringSubmitPaths`).
    func l18SendTemplate(_ write: L18TemplateWrite) async -> L18TemplateWrite.Answer {
        guard let session = l18Session, session.isSignedIn, let context = session.currentRuntimeDependencyContext,
              let approval = session.composition.templateAuthoringOriginalSubmitApproval(context),
              let send = session.compositionTransport.makeL18TemplateWriteSend(context: context, approval: approval,
                  path: write.path, currentRuntime: { [weak session] in session?.currentRuntimeDependencyContext }),
              let request = try? write.urlRequest(baseURL: context.baseURL, token: context.session.token) else { return .notSent }
        do {
            let (data, status) = try await send(request)
            return L18TemplateWrite.answer(data, status: status)
        } catch {
            return .noAnswer
        }
    }
}

/// Editing one of the author's own templates: the template as `api/template/author-myinfo` sent it (its own fields
/// only), and the form as it was read, mapped. A save sends `base` with what the form changed since, field by field
/// (three-way, `merge`): every other field — 人数, 时长, 难度, 使用地点, 题目图片 / 音频, 拍照审核, 反馈, 优惠券, 剧情图片,
/// 音频时长, an option's `fb`, an item's `weight` / `content`, and the `advancedConfigJson` sections and keys no native
/// game writes — goes back exactly as the server had it.
struct L18TemplateEdit: Equatable {
    let base: [String: TemplateAuthoringJSON]
    let loaded: TemplateAuthoringDraft

    /// The template's own fields (`TemplateAuthoringContract` remote-writable keys); the server's bookkeeping
    /// (status, times, counts, owner) is not sent back.
    static let templateFields: Set<String> = [
        "title", "description", "imgUrl", "players", "usageLocation", "requiredMaterials", "difficulty",
        "ruleInstructions", "activityCategoryids", "questionName", "questionImg", "questionAudio", "questionAnswer", "questionA",
        "questionB", "questionC", "questionD", "correctAnswer", "questionOptionMediaJson", "hint1", "hint2", "answerReveal",
        "photoRequireDesc", "advancedConfigJson", "feedbackText", "medalImg", "medalName", "medalStyle", "storyText", "storyImg",
        "storyJson", "audioUrl", "originalTemplateId", "categoryId", "duration", "isSync", "validationMethod", "photoReview",
        "couponId", "audioDuration"
    ]

    /// Fields whose value is JSON in a string: merged inside, then written back as a string.
    static let embeddedFields: Set<String> = ["advancedConfigJson", "storyJson"]

    init(base raw: [String: TemplateAuthoringJSON], loaded: TemplateAuthoringDraft) {
        base = raw.filter { (entry: (key: String, value: TemplateAuthoringJSON)) -> Bool in
            Self.templateFields.contains(entry.key) && entry.value != .null
        }
        self.loaded = loaded
    }

    /// `base` with what changed between the read form's payload (`before`) and the saved form's (`after`).
    static func patch(base: [String: TemplateAuthoringJSON], before: [String: TemplateAuthoringJSON],
                      after: [String: TemplateAuthoringJSON]) -> [String: TemplateAuthoringJSON] {
        var body: [String: TemplateAuthoringJSON] = base
        var cleared: [String] = []
        let keys: Set<String> = Set(before.keys).union(after.keys)
        for key in keys.sorted() where before[key] != after[key] {
            var value: TemplateAuthoringJSON?
            if embeddedFields.contains(key) {
                value = embedded(base: base[key], before: before[key], after: after[key])
            } else {
                value = merge(base: base[key], before: before[key], after: after[key])
            }
            // The server updates only the fields it receives (CmsMemberTemplateMapper `<if test="x != null">`): a part
            // the author removed is sent empty, as the mini-program does (temp/index.js:3120-3170).
            if value == nil, let old = base[key] {
                if key == "storyImg" {
                    // Emptied through `clearFields` (template-author-fields.js:3, :16); the only name sent there.
                    cleared.append(key)
                } else if key == "couponId" {
                    value = .number(0)
                } else if old.string != nil {
                    value = .string("")
                } else {
                    // Other numbers keep the server's value.
                    value = old
                }
            }
            body[key] = value
        }
        // The story was removed: its picture goes with it, through `clearFields` as well.
        let hadStory: Bool = before["storyJson"] != nil || before["storyText"] != nil
        let hasStory: Bool = after["storyJson"] != nil || after["storyText"] != nil
        if hadStory, !hasStory, base["storyImg"]?.string?.isEmpty == false, !cleared.contains("storyImg") {
            cleared.append("storyImg")
            body["storyImg"] = nil
        }
        if !cleared.isEmpty { body["clearFields"] = .array(cleared.map { (name: String) -> TemplateAuthoringJSON in .string(name) }) }
        // The write's own required fields, only where the server's template has none.
        for key in ["title", "description", "isSync"] where body[key] == nil { body[key] = after[key] }
        return body
    }

    /// Three-way merge of one value: unchanged between `before` and `after` keeps `base`; objects merge key by key;
    /// arrays item by item (matched by `id` / `key`, else by position), so an item keeps the fields the form doesn't
    /// write; anything else takes `after` (nil removes it).
    static func merge(base: TemplateAuthoringJSON?, before: TemplateAuthoringJSON?, after: TemplateAuthoringJSON?) -> TemplateAuthoringJSON? {
        if before == after { return base }
        if let old = before?.object, let new = after?.object {
            var result: [String: TemplateAuthoringJSON] = base?.object ?? [:]
            let keys: Set<String> = Set(old.keys).union(new.keys)
            for key in keys {
                result[key] = merge(base: result[key], before: old[key], after: new[key])
            }
            // An answer stored as an item's key names the kept item's own key, not the form's A / B / C.
            if let answer = new["answerKey"]?.string, !answer.isEmpty, let written = new["options"]?.array,
               let merged = result["options"]?.array,
               let index = written.firstIndex(where: { (row: TemplateAuthoringJSON) -> Bool in row.object?["key"]?.string == answer }),
               merged.indices.contains(index), let own = merged[index].object?["key"] {
                result["answerKey"] = own
            }
            return .object(result)
        }
        if let old = before?.array, let new = after?.array {
            let kept: [TemplateAuthoringJSON] = base?.array ?? []
            let pairs: [Int?] = pairing(new, old)
            var rows: [TemplateAuthoringJSON] = []
            var taken: Set<String> = Set(kept.compactMap { (row: TemplateAuthoringJSON) -> String? in identity(row).map { token($0.value) } })
            for (index, row) in new.enumerated() {
                if let position = pairs[index] {
                    let original: TemplateAuthoringJSON? = kept.indices.contains(position) ? kept[position] : nil
                    var merged: TemplateAuthoringJSON = merge(base: original, before: old[position], after: row) ?? row
                    // The item keeps the server's own id / key (the form numbers its rows by position).
                    if let own = original.flatMap(identity), var object = merged.object {
                        object[own.field] = own.value
                        merged = .object(object)
                    }
                    rows.append(merged)
                } else {
                    // A new row takes nothing from an old one, and an id / key that isn't in use.
                    var fresh: TemplateAuthoringJSON = row
                    if let mine = identity(row), var object = row.object {
                        let stem: String = token(mine.value)
                        var candidate: String = stem
                        var counter: Int = 1
                        while taken.contains(candidate) {
                            counter += 1
                            candidate = stem + "_" + String(counter)
                        }
                        object[mine.field] = .string(candidate)
                        fresh = .object(object)
                        taken.insert(candidate)
                    }
                    rows.append(fresh)
                }
            }
            return .array(rows)
        }
        return after
    }

    /// `merge`, with every list of rows matched by the rows' own `id`: a row the form had keeps the server's fields the
    /// form doesn't write; a row with a new id is taken as the form wrote it.
    static func keyed(base: TemplateAuthoringJSON?, before: TemplateAuthoringJSON?, after: TemplateAuthoringJSON?) -> TemplateAuthoringJSON? {
        if before == after { return base }
        if let old = before?.object, let new = after?.object {
            var result: [String: TemplateAuthoringJSON] = base?.object ?? [:]
            let keys: Set<String> = Set(old.keys).union(new.keys)
            for key in keys {
                result[key] = keyed(base: result[key], before: old[key], after: new[key])
            }
            return .object(result)
        }
        if let old = before?.array, let new = after?.array {
            func id(_ row: TemplateAuthoringJSON) -> String? { row.object?["id"]?.string }
            guard new.allSatisfy({ (row: TemplateAuthoringJSON) -> Bool in id(row) != nil }) else { return after }
            let kept: [TemplateAuthoringJSON] = base?.array ?? []
            let rows: [TemplateAuthoringJSON] = new.map { (row: TemplateAuthoringJSON) -> TemplateAuthoringJSON in
                let own: String? = id(row)
                guard let previous = old.first(where: { (other: TemplateAuthoringJSON) -> Bool in id(other) == own }) else { return row }
                let original: TemplateAuthoringJSON? = kept.first { (other: TemplateAuthoringJSON) -> Bool in id(other) == own }
                return keyed(base: original, before: previous, after: row) ?? row
            }
            return .array(rows)
        }
        return after
    }

    /// For each row of `new`, the row of `old` it continues: the same visible text (label / name) not used yet,
    /// then the same position among the rows still unmatched. Nil: a new row.
    static func pairing(_ new: [TemplateAuthoringJSON], _ old: [TemplateAuthoringJSON]) -> [Int?] {
        func text(_ row: TemplateAuthoringJSON) -> String? {
            let value: String? = row.object?["label"]?.string ?? row.object?["name"]?.string
            guard let value, !value.isEmpty else { return nil }
            return value
        }
        var pairs: [Int?] = Array(repeating: nil, count: new.count)
        var used: Set<Int> = []
        for (index, row) in new.enumerated() {
            guard let label = text(row) else { continue }
            if let match = old.indices.first(where: { (other: Int) -> Bool in !used.contains(other) && text(old[other]) == label }) {
                pairs[index] = match
                used.insert(match)
            }
        }
        for index in new.indices where pairs[index] == nil && old.indices.contains(index) && !used.contains(index) {
            pairs[index] = index
            used.insert(index)
        }
        return pairs
    }

    /// A row's own `id` (or `key`), text or number.
    static func identity(_ row: TemplateAuthoringJSON) -> (field: String, value: TemplateAuthoringJSON)? {
        for field in ["id", "key"] {
            if let value = row.object?[field], value != .null { return (field, value) }
        }
        return nil
    }

    static func token(_ value: TemplateAuthoringJSON) -> String {
        if let text = value.string { return text }
        if let number = value.number { return String(number) }
        return ""
    }

    /// `merge` inside a JSON string field. A value that doesn't read as JSON is taken from `after` whole.
    static func embedded(base: TemplateAuthoringJSON?, before: TemplateAuthoringJSON?, after: TemplateAuthoringJSON?) -> TemplateAuthoringJSON? {
        func parse(_ value: TemplateAuthoringJSON?) -> (ok: Bool, value: TemplateAuthoringJSON?) {
            guard let text = value?.string, !text.isEmpty else { return (true, nil) }
            guard let json = try? JSONDecoder().decode(TemplateAuthoringJSON.self, from: Data(text.utf8)) else { return (false, nil) }
            return (true, json)
        }
        let old = parse(before), new = parse(after), kept = parse(base)
        guard old.ok, new.ok, kept.ok else { return after }
        guard var merged = merge(base: kept.value, before: old.value, after: new.value) else { return nil }
        // 分支剧情: steps and options point at each other by id, so they are matched by id, never by position.
        if let oldBranch = old.value?.object?["branch"], let newBranch = new.value?.object?["branch"], oldBranch != newBranch,
           var fields = merged.object {
            fields["branch"] = keyed(base: kept.value?.object?["branch"], before: oldBranch, after: newBranch)
            merged = .object(fields)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(merged), let text = String(data: data, encoding: .utf8) else { return after }
        return .string(text)
    }
}

/// `api/template/author-myinfo` → the 创建玩法 form: the reverse of `L18TemplateWire.map`, field by field and game by
/// game. A game part the form can't show (two games, a game the form has none for, an old question in the root fields)
/// is locked: the form shows none of it and sends none of it changed.
enum L18TemplateRead {
    /// Still a draft (`draftStatus` 0, as `TemplateAuthoringShelf`'s personal status reads it): 保存草稿 is safe. A
    /// published template or one in review is not saved as a draft (`/api/template/draft` would take it offline).
    static func isDraft(_ f: [String: TemplateAuthoringJSON]) -> Bool {
        if let value = f["draftStatus"]?.integer { return value == 0 }
        return f["draftStatus"]?.string == "0"
    }

    static func form(_ f: [String: TemplateAuthoringJSON]) -> L18TemplateDraft {
        func text(_ key: String) -> String { f[key]?.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" }
        var form = L18TemplateDraft(modules: [])
        form.title = text("title")
        form.highlights = text("description")
        if L18TemplateWire.remote(text("imgUrl")) { form.cover = text("imgUrl") }
        let ids: [Int] = text("activityCategoryids").split(separator: ",")
            .compactMap { (part: Substring) -> Int? in Int(part.trimmingCharacters(in: .whitespaces)) }
            .filter { $0 > 0 }
        if !ids.isEmpty {
            form.categoryIDs = ids
        } else if let id = f["categoryId"]?.integer, id > 0 {
            form.categoryIDs = [id]
        }
        form.materials = text("requiredMaterials")
        if let minutes = f["duration"]?.integer, minutes > 0 { form.minutes = minutes }
        form.rules = text("ruleInstructions").split(separator: "\n")
            .map { (line: Substring) -> String in line.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let method: Int = f["validationMethod"]?.integer ?? -1
        switch method {
        case TemplateAuthoringMethod.scan.rawValue: form.join = "scan"
        case TemplateAuthoringMethod.gps.rawValue: form.join = "gps"
        default: form.join = "direct"
        }
        // An old question in the root fields (文字 / 选择 / 拍照 completion) has no place in this form.
        let legacy: Bool = !text("questionName").isEmpty
            || [TemplateAuthoringMethod.text.rawValue, TemplateAuthoringMethod.choice.rawValue, TemplateAuthoringMethod.photo.rawValue].contains(method)
        let advanced: TemplateAdvancedDraft? = try? TemplateAdvancedDraft(raw: f["advancedConfigJson"]?.string)
        if f["advancedConfigJson"]?.string?.isEmpty == false, advanced == nil {
            form.gameLocked = true
        } else if let advanced {
            if legacy {
                form.gameLocked = true
            } else {
                form.gameLocked = !game(advanced, into: &form)
            }
            if !form.gameLocked {
                form.present = advanced.value["present"]?.string == "fullscreen" ? "fullscreen" : "inline"
                if form.join == "scan" {
                    form.scanReply = advanced.text("scan", "kind") == "TEXT"
                    form.scanText = advanced.text("scan", "reply")
                }
                let rules: [String: TemplateAuthoringJSON] = advanced.value["outcomeRules"]?.object ?? [:]
                if let pass = rules["pass"]?.object?["reply"]?.string, !pass.isEmpty {
                    form.feedbackPass = true
                    form.feedbackPassText = pass
                }
                if let fail = rules["fail"]?.object?["reply"]?.string, !fail.isEmpty {
                    form.feedbackFail = true
                    form.feedbackFailText = fail
                }
            }
        } else if legacy {
            form.gameLocked = true
        }
        if form.gameLocked {
            form.game = ""
        } else if !form.game.isEmpty {
            form.modules.append("finish")
            let hint1: String = text("hint1")
            let hint2: String = text("hint2")
            let hint3: String = text("answerReveal")
            if !hint1.isEmpty || !hint2.isEmpty || !hint3.isEmpty {
                form.hints = true
                form.hint1 = hint1
                form.hint2 = hint2
                form.hint3 = hint3
            }
        }
        let medalName: String = text("medalName")
        let medalImage: String = text("medalImg")
        if !medalName.isEmpty || L18TemplateWire.remote(medalImage) {
            form.modules.append("reward")
            form.rewardMedal = true
            form.medalName = medalName
            if L18TemplateWire.remote(medalImage) { form.medalImage = medalImage }
            form.medalStyle = text("medalStyle") == "enamel" ? "enamel" : "glow"
        }
        if let raw = f["storyJson"]?.string,
           let rows = try? JSONDecoder().decode([TemplateAuthoringJSON].self, from: Data(raw.utf8)) {
            let beats: [L18TemplateBeat] = rows.compactMap { (row: TemplateAuthoringJSON) -> L18TemplateBeat? in
                guard let item = row.object else { return nil }
                let images: [String] = (item["imgs"]?.array ?? []).compactMap { (image: TemplateAuthoringJSON) -> String? in image.string }
                return L18TemplateBeat(text: item["text"]?.string ?? "", tag: item["tag"]?.string ?? "", images: images)
            }
            if !beats.isEmpty {
                form.modules.append("story")
                form.beats = beats
            }
        }
        return form
    }

    /// 分支剧情 the form can show: one opening step with 2 to 4 choices, each choice leading to its own ending, and no
    /// other step. Anything else (deeper stories, a shared ending, a choice without a label) is locked.
    private static func branch(_ a: TemplateAdvancedDraft, into form: inout L18TemplateDraft) -> Bool {
        let fields: [String: TemplateAuthoringJSON] = a.value["branch"]?.object ?? [:]
        guard let startID = fields["startStepId"]?.string, !startID.isEmpty else { return false }
        let steps: [[String: TemplateAuthoringJSON]] = (fields["steps"]?.array ?? []).compactMap { (row: TemplateAuthoringJSON) -> [String: TemplateAuthoringJSON]? in row.object }
        func step(_ id: String) -> [String: TemplateAuthoringJSON]? { steps.first { (row: [String: TemplateAuthoringJSON]) -> Bool in row["id"]?.string == id } }
        func string(_ row: [String: TemplateAuthoringJSON], _ key: String) -> String { row[key]?.string ?? "" }
        guard steps.count == fields["steps"]?.array?.count, let start = step(startID), start["terminal"]?.bool == false else { return false }
        let options: [[String: TemplateAuthoringJSON]] = (start["options"]?.array ?? []).compactMap { (row: TemplateAuthoringJSON) -> [String: TemplateAuthoringJSON]? in row.object }
        guard (2...4).contains(options.count), options.count == start["options"]?.array?.count, steps.count == options.count + 1 else { return false }
        var choices: [L18TemplateBranchChoice] = []
        var targets: Set<String> = []
        for option in options {
            let optionID: String = string(option, "id")
            let target: String = string(option, "nextStepId")
            let label: String = string(option, "label")
            guard !optionID.isEmpty, target != startID, targets.insert(target).inserted, let ending = step(target),
                  ending["terminal"]?.bool == true, (ending["options"]?.array ?? []).isEmpty,
                  !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
            // The core checks every ending's outcome code: one it would refuse is not the form's to replace.
            let outcome: String = string(ending, "outcomeCode")
            guard outcome.range(of: TemplateCreatorSchema.keyPattern, options: .regularExpression) != nil else { return false }
            choices.append(L18TemplateBranchChoice(label: label, ending: string(ending, "title"), endingText: string(ending, "body"),
                                                   optionID: optionID, stepID: target, outcome: outcome))
        }
        form.question = string(start, "title")
        form.branchLead = string(start, "body")
        form.branchStart = startID
        form.branch = choices
        return true
    }

    /// Sections the form never treats as a game.
    private static let notGames: Set<String> = ["scan", "timer", "present", "outcomeRules", "interactionRules", "interactionTools", "schemaVersion"]

    /// The one game the template plays, decided by its section and the section's own `mode`, with every field
    /// `L18TemplateWire.game` writes. False when the form can't show it (no single game it has a key for).
    private static func game(_ a: TemplateAdvancedDraft, into form: inout L18TemplateDraft) -> Bool {
        let enabled: [String] = a.value.keys.filter { (key: String) -> Bool in !notGames.contains(key) && a.enabled(key) }.sorted()
        guard !enabled.isEmpty else { return true }
        guard enabled.count == 1, let section = enabled.first else { return false }
        func field(_ key: String) -> TemplateAuthoringJSON? { a.value[section]?.object?[key] }
        func text(_ key: String) -> String { a.text(section, key) }
        func number(_ key: String) -> Int? { field(key)?.integer }
        func rows(_ key: String) -> [[String: TemplateAuthoringJSON]] {
            (field(key)?.array ?? []).compactMap { (row: TemplateAuthoringJSON) -> [String: TemplateAuthoringJSON]? in row.object }
        }
        let key: String
        switch section {
        case "qa":
            switch text("mode") {
            case "TYPE": key = "qaText"
            case "PICK": key = "qaPick"
            case "SHOT": key = "qaShot"
            default: return false
            }
        case "diceRoll":
            key = text("mode") == "d20" ? "d20" : "dice"
        case "photoCheck":
            key = text("mode") == "CARD" ? "objectCard" : "photoCheck"
        default:
            let keys: [String] = L18TemplateWire.sections.filter { $0.value == section }.map { $0.key }
            guard keys.count == 1, let only = keys.first else { return false }
            key = only
        }
        form.game = key
        // The form's list must hold every row the server has: a row the write leaves out (no label, past the form's
        // limit) would shift the others' own fields. Such a game part is locked.
        func complete(_ field: String, limit: Int) -> Bool {
            let all = rows(field)
            return all.count <= limit && all.allSatisfy { (row: [String: TemplateAuthoringJSON]) -> Bool in
                !((row["label"]?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        switch key {
        case "qaPick": guard complete("options", limit: Int.max) else { return false }
        case "blindTaste": guard complete("options", limit: 6) else { return false }
        case "predict": guard complete("options", limit: 4) else { return false }
        case "random":
            guard complete("items", limit: Int.max) else { return false }
            // The write sends each card's label as its content: a card with its own content is not shown here.
            let own: Bool = rows("items").contains { (row: [String: TemplateAuthoringJSON]) -> Bool in
                guard let content = row["content"]?.string, !content.isEmpty else { return false }
                return content != (row["label"]?.string ?? "")
            }
            guard !own else { return false }
        case "photoCheck", "objectCard":
            let title: String = text("title")
            if !title.isEmpty, title != form.title { form.gameTitle = title }
        case "branch":
            guard branch(a, into: &form) else { return false }
        default:
            break
        }
        switch key {
        case "qaText":
            form.question = text("title"); form.answer = text("answerText")
            form.revealAnswer = field("reveal")?.bool ?? false
        case "qaPick":
            form.question = text("title")
            form.revealAnswer = field("reveal")?.bool ?? false
            form.options = rows("options").map { (row: [String: TemplateAuthoringJSON]) -> L18TemplateOption in
                L18TemplateOption(text: row["label"]?.string ?? "", correct: row["correct"]?.bool ?? false)
            }
        case "qaShot":
            form.question = text("title"); form.answer = text("answerText"); form.photoPrompt = text("shotNote")
        case "blindTaste":
            form.question = text("title")
            let answer: String = text("answerKey")
            form.options = rows("options").map { (row: [String: TemplateAuthoringJSON]) -> L18TemplateOption in
                L18TemplateOption(text: row["label"]?.string ?? "", correct: !answer.isEmpty && row["key"]?.string == answer)
            }
        case "predict":
            form.question = text("question")
            form.options = rows("options").map { (row: [String: TemplateAuthoringJSON]) -> L18TemplateOption in
                L18TemplateOption(text: row["label"]?.string ?? "", correct: false)
            }
        case "photoCheck", "objectCard":
            form.photoPrompt = text("requirement")
        case "coin":
            form.question = text("kicker")
            form.heads = field("heads")?.object?["action"]?.string ?? ""
            form.tails = field("tails")?.object?["action"]?.string ?? ""
        case "dice":
            form.question = text("kicker")
            var faces: [String] = (field("faces")?.array ?? []).prefix(6).map { (face: TemplateAuthoringJSON) -> String in face.string ?? "" }
            while faces.count < 6 { faces.append("") }
            form.faces = faces
        case "d20":
            form.question = text("kicker")
            form.dc = number("dc") ?? form.dc
            form.bonus = number("modifier") ?? form.bonus
            let roll: String = text("rollMode")
            form.roll = ["advantage", "disadvantage"].contains(roll) ? roll : "normal"
            form.passText = text("successText"); form.failText = text("failText")
        case "check":
            let tier: String = text("tier")
            form.tier = ["easy", "hard"].contains(tier) ? tier : "medium"
            form.passText = text("successText"); form.failText = text("failText")
        case "random":
            let cards: [String] = rows("items").map { (row: [String: TemplateAuthoringJSON]) -> String in row["label"]?.string ?? "" }
            if !cards.isEmpty { form.cards = cards }
        case "estimate":
            form.question = text("title")
            if field("answer")?.number != nil { form.guess = text("answer") }
        default:
            break
        }
        if section == "qa" {
            let image: String = text("imageUrl")
            if L18TemplateWire.remote(image) { form.questionImage = image }
        }
        if L18TemplateWire.triesSections.contains(section), let tries = number("maxTries"), tries > 0 { form.tries = tries }
        return true
    }
}

extension L18PublishLive {
    func l18LoadTemplate(id: Int, visit: UUID) async -> L18TemplateLoadResult {
        guard let session = l18Session, session.isSignedIn else { return .signedOut }
        guard id > 0, let client = session.playerCapabilityClient() else { return .failed }
        let raw: SquareGovernanceJSON
        do {
            raw = try await TemplateAdoptionService(client: client).authorDetail(templateID: id, myScope: "my")
        } catch let failure as PlayerCapabilityFailure {
            switch failure {
            case .signedOut: return .signedOut
            case .rejected: return .notOwn
            default: return .failed
            }
        } catch {
            return .failed
        }
        guard let bytes = try? JSONEncoder().encode(raw),
              let fields = try? JSONDecoder().decode([String: TemplateAuthoringJSON].self, from: bytes) else { return .failed }
        let form: L18TemplateDraft = L18TemplateRead.form(fields)
        let loaded: TemplateAuthoringDraft = L18TemplateWire.map(form, mode: .draft).draft
        guard l18TemplateSaver.prime(visit, templateID: id, edit: L18TemplateEdit(base: fields, loaded: loaded)) else { return .signedOut }
        return .loaded(form, isDraft: L18TemplateRead.isDraft(fields))
    }
}

/// 应用 a library template, 复制为新模板 an own one, in the native editor (`template-editor` with `from`): the server
/// copies the template into a draft of this account (`TemplateAdoptionService.adopt`, journaled per owner and source, so
/// a retry asks for the result of the same request first and never mints a second one), then the draft is primed into
/// the editor visit as `l18LoadTemplate` primes an own template: every later save is an update of that draft.
@MainActor
final class L18TemplateAdopter {
    /// The player scope of the old 「采用为我的草稿」 (`TemplateAdoptEntry`).
    static let scope = ""

    private let defaults: UserDefaults
    /// One adoption per owner and source at a time: a second open while one runs waits for the same answer.
    private var running: [String: Task<TemplateAdoptionService.Outcome, Never>] = [:]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func journal(owner: Int, sourceID: Int) -> TemplateAdoptionJournal {
        TemplateAdoptionJournal(owner: owner, scope: Self.scope, sourceID: sourceID, defaults: defaults)
    }

    func adopt(sourceID: Int, owner: Int, client: PlayerCapabilityClient, saver: L18TemplateSaver,
               visit: UUID) async -> L18TemplateAdoptResult {
        guard sourceID > 0 else { return .invalid }
        guard owner > 0 else { return .signedOut }
        let key: String = String(owner) + ":" + String(sourceID)
        let task: Task<TemplateAdoptionService.Outcome, Never>
        if let current = running[key] {
            task = current
        } else {
            let store: UserDefaults = self.defaults
            let scope: String = L18TemplateAdopter.scope
            task = Task { @MainActor in
                let journal = TemplateAdoptionJournal(owner: owner, scope: scope, sourceID: sourceID, defaults: store)
                return await TemplateAdoptionService(client: client).adopt(sourceID: sourceID, owner: owner, scope: scope,
                    load: { try journal.load() }, save: { try journal.save($0) }, clear: { journal.clear() })
            }
            running[key] = task
        }
        let outcome: TemplateAdoptionService.Outcome = await task.value
        if running[key] == task { running[key] = nil }
        let kept: Bool = (try? journal(owner: owner, sourceID: sourceID).load()) != nil
        switch outcome {
        case .ready(let detail):
            return Self.open(detail, saver: saver, visit: visit)
        case .rejected(let line):
            return Self.refusal(line)
        case .unconfirmed:
            // A journaled adoption has no known answer: the next open asks for its result. Nothing journaled: nothing
            // was started, trying again is safe.
            return kept ? .pending : .failed
        }
    }

    /// The service's line for `SOURCE_VERSION_CONFLICT`: the template exists, it only changed. The journal is already
    /// cleared, so 重新加载 adopts the present version. Every other refusal is no right.
    static let changedSourceLine = "采用未通过：来源已更改或下架，请重新选择"

    static func refusal(_ line: String) -> L18TemplateAdoptResult {
        line == changedSourceLine ? .failed : .refused
    }

    /// The adopted draft (`adoption-detail`) into the form, primed for the visit like an own draft.
    static func open(_ detail: SquareGovernanceJSON, saver: L18TemplateSaver, visit: UUID) -> L18TemplateAdoptResult {
        guard let id = TemplateAdoptionService.exactID(detail["id"]).flatMap({ (text: String) -> Int? in Int(text) }), id > 0,
              let bytes = try? JSONEncoder().encode(detail),
              let fields = try? JSONDecoder().decode([String: TemplateAuthoringJSON].self, from: bytes) else { return .failed }
        let form: L18TemplateDraft = L18TemplateRead.form(fields)
        let loaded: TemplateAuthoringDraft = L18TemplateWire.map(form, mode: .draft).draft
        guard saver.prime(visit, templateID: id, edit: L18TemplateEdit(base: fields, loaded: loaded)) else { return .signedOut }
        return .loaded(form, id: id)
    }
}

extension L18PublishLive {
    func l18AdoptTemplate(sourceID: Int, visit: UUID) async -> L18TemplateAdoptResult {
        guard let session = l18Session, session.isSignedIn, let owner = session.account?.id else { return .signedOut }
        guard let client = session.playerCapabilityClient() else { return .failed }
        let result: L18TemplateAdoptResult = await l18TemplateAdopter.adopt(sourceID: sourceID, owner: owner, client: client,
                                                                             saver: l18TemplateSaver, visit: visit)
        // Signed out meanwhile: the sign-in state, not a load failure (a journaled adoption goes on after sign-in).
        guard session.isSignedIn, session.account?.id == owner else { return .signedOut }
        return result
    }
}
