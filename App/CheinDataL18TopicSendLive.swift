import Foundation
import SwiftUI
import CoreLocation
import PhotosUI
import UIKit
import CheinRoute
import L18Publish

/// publish-topic (ui2 1222): how the page's route is saved and sent, through the project editor's own coordinators
/// (`AppSession.projectEditor(product:)` for a new route, `projectEditor(target:)` for its cloud draft or an existing
/// route). The coordinator keeps its durable send record, its double-send lock and its unknown-outcome state; nothing
/// here sends a second create for the same draft.
///
/// - 保存草稿: the coordinator's local store first (per account, survives the app closing), then the cloud draft
///   (`.saveCloudDraft`, `saveDraft = 1`) when the route has a cover and may have one.
/// - 发布 (new route): the cloud draft, then the country (`TopicPlaceCountry`), then the draft's publish
///   (`.submitServerDraft`, `saveDraft = 0`). Each step's failure keeps the draft; a retry continues from that step.
/// - 发布 (existing route): the country, then the change (`.ordinary`, or `.submitServerDraft` for a cloud draft).
/// - 发布者实名: `PublisherIdentityRegistrationService` (status, then registration with explicit consent). The name and
///   the ID number are passed through once and never kept, logged or put into a message.
extension L18PublishLive {
    /// The page's own form inside a local envelope. Local only: `ProjectEditContract.payload` copies listed keys only.
    static let l18PageKey = "_l18TopicPage"
    /// Marks a kept page form the server already has (the copy written after a cloud save). Local only, like the form.
    static let l18PageSavedKey = "_l18TopicPageSaved"
    /// Page row id → stored row key, kept with the page form. The server gives chapters and stops new ids at every save,
    /// so a page restored after a restart can't name its stored rows without it (QA-515). Local only, like the form.
    static let l18PageRowsKey = "_l18TopicPageRows"

    var l18AccountKey: String? {
        guard let session = l18Session, session.isSignedIn, let account = session.account else { return nil }
        return "\(account.id):\(session.sessionRevision)"
    }

    // MARK: 发布者实名

    func l18PublisherIdentity() async -> L18PublisherIdentityStatus {
        guard let session = l18Session, session.isSignedIn, session.publishingSession != nil else { return .unavailable }
        guard let service = session.makePublisherIdentityRegistrationService() else { return .unavailable }
        service.activate()
        defer { service.retire() }
        guard service.configured else { return .unavailable }
        do {
            if try await service.status() { return .registered }
            return (try? service.pending()) == nil ? .unregistered : .unconfirmed
        } catch {
            if (try? service.pending()) != nil { return .unconfirmed }
            return .failed(network: Self.l18IsNetwork(error))
        }
    }

    func l18PublisherConsentText() -> L18PublisherConsent {
        guard let zh = Self.l18RegistrationText("consent", language: "zh-Hans"),
              let en = Self.l18RegistrationText("consent", language: "en") else { return .standard }
        return L18PublisherConsent(text: .init(zh: zh, en: en))
    }

    func l18RegisterPublisher(_ registration: L18PublisherRegistration) async -> L18PublisherRegisterResult {
        guard let session = l18Session, session.isSignedIn else { return .signedOut }
        guard registration.consent else { return .rejected }
        guard session.publishingSession != nil, let service = session.makePublisherIdentityRegistrationService() else { return .unavailable }
        service.activate()
        defer { service.retire() }
        guard service.configured else { return .unavailable }
        let year: Int = Calendar(identifier: .gregorian).component(.year, from: Date())
        let review: PublishingAuxiliaryReview
        do {
            review = try service.prepare(name: registration.name, idCard: registration.idNumber, consent: true, currentYear: year)
        } catch {
            return (try? service.pending()) == nil ? .rejected : .unconfirmed
        }
        switch await service.submit(review) {
        case .acknowledged:
            return ((try? await service.status()) ?? false) ? .registered : .unconfirmed
        case .unknown:
            return .unconfirmed
        case .rejected, .unavailable:
            return .rejected
        case .notSent:
            return (try? service.pending()) == nil ? .failed(network: false) : .unconfirmed
        }
    }

    /// The server's rule when a route is published (`publish-draft`), for every account and whatever the country:
    /// registration is needed unless every ticket is free and no self-play price is set. A cloud draft never needs it.
    func l18TopicNeedsIdentity(_ draft: L18TopicDraft) -> Bool {
        guard let session = l18Session, session.publishingSession != nil else { return false }
        return Self.l18IdentityRequired(draft)
    }

    /// `ProjectEditIdentityRule.requiresIdentity` on the tickets and self-play fields this page sends: no tickets
    /// (a pass route has none), a ticket without a price or with a price other than 0, or self-play with a price.
    static func l18IdentityRequired(_ draft: L18TopicDraft) -> Bool {
        var wire = ProjectEditDraft(product: draft.freeExplore ? .freeExplore : .city)
        wire.endDate = draft.end
        wire.tickets = draft.tickets.map { L18TopicEditWire.ticket($0, product: wire.product) }
        if draft.pass { L18TopicEditWire.applyPass(to: &wire) }
        return ProjectEditIdentityRule.requiresIdentity(wire)
    }

    // MARK: 归属俱乐部

    func l18OwnedClubs() async -> CheinLoad<[L18PublishOption]> {
        guard let session = l18Session, session.isSignedIn, let configuration = session.regionalConfiguration?.apiConfiguration,
              let token = session.token else { return .failed(message: "") }
        do {
            let clubs: [ClubRecord] = try await ClubService(configuration: configuration, transport: session.runtimeHTTPTransport).owned(token: token)
            return clubs.isEmpty ? .empty : .loaded(clubs.map { L18PublishOption(id: $0.id, name: $0.name) })
        } catch {
            return .failed(message: "")
        }
    }

    /// 去创建俱乐部 only where creating a club is open: club-mine's own check.
    func l18ClubCreation() async -> L18ClubCreation {
        switch await L08ClubCreationCheck.closed() {
        case .some(true): return .closed
        case .some(false): return .allowed
        case .none: return .unknown
        }
    }

    // MARK: drafts

    func l18SavedTopicDraft() async -> L18TopicSavedDraft? {
        guard let session = l18Session, session.isSignedIn, session.projectEditorIsConfigured else { return nil }
        var found: [(Date, L18TopicSavedDraft)] = []
        for product in [ProjectEditProduct.city, .freeExplore] {
            let editor: ProjectEditCoordinator = await l18Loaded(session.projectEditor(product: product))
            // A create whose answer was lost: the same request again (same `requestId`), so its topic is offered as
            // the cloud draft instead of being continued by a different route later.
            if editor.isLocked, editor.canReplayOriginalCreate { await editor.replayOriginalCreate() }
            if editor.isLocked, editor.canCheckOutcome { await editor.checkOutcome() }
            if let topicID = Self.l18CloudDraftID(editor), let target = await l18Target(session, topicID: topicID),
               let baseline = target.snapshot, baseline.isServerDraft == true {
                var saved = L18TopicSavedDraft(page: nil, draft: Self.l18Draft(from: baseline.draft), place: .cloud, topicID: topicID)
                var when = Date.distantPast
                if case .ready(let envelope) = target.restore {
                    l18RecallRows(envelope.draft, topicID: topicID, session: session)
                    saved.page = Self.l18Page(envelope.draft)
                    if saved.page != nil && !Self.l18PageSaved(envelope.draft) { saved.place = .device }
                    when = envelope.savedAt
                }
                found.append((when, saved))
            } else if editor.pending == nil, case .ready(let envelope) = editor.restore, !Self.l18IsBlank(envelope.draft) {
                // Only a draft nothing was sent for: an acknowledged create's envelope belongs to that topic.
                found.append((envelope.savedAt, L18TopicSavedDraft(page: Self.l18Page(envelope.draft), draft: Self.l18Draft(from: envelope.draft),
                                                                  place: .device, topicID: nil)))
            }
        }
        return found.max(by: { $0.0 < $1.0 })?.1
    }

    func l18SaveTopicDraft(_ draft: L18TopicDraft, page: Data, topicID: Int?, loaded: L18TopicDraft?) async -> L18TopicDraftSaveResult {
        guard let session = l18Session, session.isSignedIn else { return .signedOut }
        guard session.projectEditorIsConfigured else { return .failed }
        if let topicID {
            guard let target = await l18Target(session, topicID: topicID) else { return .failed }
            let memory: String = l18MemoryKey(topicID, session)
            Self.l18NoteUnsure(memory, target)
            if target.isLocked { await target.resolveStaleUpdate() }
            await l18ContinueIfAcknowledged(target)
            guard let baseline = target.snapshot, !target.isReadOnly, !target.isLocked else { return .failed }
            guard var wire = await l18Compose(draft, loaded: loaded, baseline: baseline, coordinator: target, session: session) else { return .failed }
            Self.l18Dates(&wire, keepRecruitDeadline: baseline.isServerDraft != true)
            wire.preserved[Self.l18PageKey] = .string(page.base64EncodedString())
            wire.preserved[Self.l18PageSavedKey] = nil
            l18KeepRows(&wire, topicID: topicID, session: session)
            guard l18SaveLocal(wire, on: target) else { return .failed }
            // A pass route needs its owned club (the server refuses it at the first save); registration is not needed
            // for a cloud draft.
            guard !(draft.pass && draft.clubID == nil), await l18SaveCloud(wire, on: target) else {
                Self.l18NoteUnsure(memory, target)
                return .saved(.device, topicID: topicID)
            }
            await l18ContinueIfAcknowledged(target)
            if let fresh = target.snapshot {
                l18Remember(draft, sent: wire, topicID: topicID, stored: fresh.draft, session: session)
                // Keep this device's copy on the fresh revision, so reopening restores it without a conflict.
                wire.baseRevision = fresh.draft.baseRevision
                wire.preserved[Self.l18PageSavedKey] = .string("1")
                l18KeepRows(&wire, topicID: topicID, session: session)
                _ = l18SaveLocal(wire, on: target)
            }
            return .saved(.cloud, topicID: topicID)
        }
        let editor: ProjectEditCoordinator = await l18Loaded(session.projectEditor(product: draft.freeExplore ? .freeExplore : .city))
        // An earlier cloud save whose answer is unknown: nothing new is written until it is read.
        guard !editor.isLocked else { return .failed }
        // topicID nil = the page starts a new route; an earlier acknowledged one stays on the server.
        if editor.state == .acknowledged { _ = editor.startNextNewTopic() }
        guard let baseline = editor.snapshot else { return .failed }
        guard var wire = await l18Wire(draft, baseline: baseline, coordinator: editor, session: session) else { return .failed }
        Self.l18UseV2(&wire)
        Self.l18Dates(&wire)
        wire.preserved[Self.l18PageKey] = .string(page.base64EncodedString())
        wire.preserved[Self.l18PageSavedKey] = nil
        guard l18SaveLocal(wire, on: editor) else { return .failed }
        // A pass route needs its owned club (the server refuses it at the first save), so without one the draft stays
        // on this device. Registration is not needed for a cloud draft.
        guard !(draft.pass && draft.clubID == nil), await l18SaveCloud(wire, on: editor), let created = Self.l18CloudDraftID(editor) else { return .saved(.device, topicID: nil) }
        await l18KeepPage(draft, page: page, onCloudDraft: created, written: true, session: session)
        return .saved(.cloud, topicID: created)
    }

    func l18DiscardSavedTopicDraft(topicID: Int?) async {
        guard let session = l18Session, session.isSignedIn, session.projectEditorIsConfigured else { return }
        if let topicID {
            await l18Target(session, topicID: topicID)?.discardLocalDraft()
            return
        }
        for product in [ProjectEditProduct.city, .freeExplore] {
            let editor: ProjectEditCoordinator = await l18Loaded(session.projectEditor(product: product))
            if editor.pending == nil { editor.discardLocalDraft() }
        }
    }

    // MARK: 发布

    func l18SendTopic(_ draft: L18TopicDraft, page: Data, countryCode: String?, topicID: Int?,
                      loaded: L18TopicDraft?) async -> L18TopicSendResult {
        guard let session = l18Session, session.isSignedIn else { return .signedOut }
        guard session.projectEditorIsConfigured else { return .blocked(message: Self.l18Text("projectEdit.unconfigured")) }
        // 0. 发布者实名: once per publisher, before anything is created, when the server's rule asks for it.
        if l18TopicNeedsIdentity(draft) {
            switch await l18PublisherIdentity() {
            case .registered, .notRequired: break
            case .unregistered: return .identityNeeded
            case .unconfirmed: return .unconfirmed(step: .identity, topicID: topicID)
            case .failed(let network): return .failed(step: .identity, topicID: topicID, network: network, message: nil)
            case .unavailable: return .failed(step: .identity, topicID: topicID, network: false, message: nil)
            }
        }
        // A pass route needs a club the author owns; without one the server keeps it in review for ever.
        if draft.pass, draft.clubID == nil {
            return .problems([L18TopicProblem(code: L18TopicProblem.clubCode)], topicID: topicID)
        }
        if let topicID {
            return await l18Publish(draft, page: page, countryCode: countryCode, topicID: topicID, loaded: loaded,
                                    justCreated: false, session: session)
        }
        // 1. A new route: `v2/create` with `saveDraft = 1` and its own `requestId`.
        let editor: ProjectEditCoordinator = await l18Loaded(session.projectEditor(product: draft.freeExplore ? .freeExplore : .city))
        let wasLocked: Bool = editor.isLocked
        if editor.isLocked, editor.canReplayOriginalCreate { await editor.replayOriginalCreate() }
        if editor.isLocked, editor.canCheckOutcome { await editor.checkOutcome() }
        if editor.isLocked { return .unconfirmed(step: .draft, topicID: nil) }
        var createdID: Int?
        var continued = false
        if wasLocked, let resolved = Self.l18CloudDraftID(editor),
           Self.l18ContinuesLockedCreate(kept: Self.l18KeptPage(editor), page: page) {
            // The earlier create of this very page was answered on the replay: continue with that topic.
            createdID = resolved
            continued = true
        } else {
            // Otherwise an answered earlier create stays a cloud draft of its own, and this page starts a new route.
            if editor.state == .acknowledged { _ = editor.startNextNewTopic() }
            guard let baseline = editor.snapshot else {
                return .failed(step: .draft, topicID: nil, network: false, message: Self.l18Text(editor.messageKey))
            }
            guard var wire = await l18Wire(draft, baseline: baseline, coordinator: editor, session: session) else {
                return .invalid(missing: [Self.l18Text("projectEdit.validation.references") ?? draft.name])
            }
            Self.l18UseV2(&wire)
            Self.l18Dates(&wire)
            wire.preserved[Self.l18PageKey] = .string(page.base64EncodedString())
            // Publishable before a cloud draft is created for it (the server refuses one without a cover).
            let missing: [String] = Self.l18Labels(ProjectEditSubmissionIntent.ordinary.issues(wire, scope: baseline.scope, baseline: baseline)
                .filter { $0.id != "deadline" })
            guard missing.isEmpty else { return .invalid(missing: missing) }
            _ = l18SaveLocal(wire, on: editor)
            editor.prepare(wire, intent: .saveCloudDraft)
            if !editor.issues.isEmpty { return .invalid(missing: Self.l18Labels(editor.issues)) }
            guard let confirmation = editor.confirmation else { return .blocked(message: Self.l18Text(editor.messageKey)) }
            await editor.confirm(confirmation)
            createdID = Self.l18CloudDraftID(editor)
        }
        guard let created = createdID else {
            switch editor.state {
            case .blocked: return Self.l18Blocked(editor.messageKey, step: .draft, topicID: nil)
            case .rejected, .notSent, .simulated:
                return .failed(step: .draft, topicID: nil, network: false, message: editor.rejectionMessage ?? Self.l18Text(editor.messageKey))
            case .acknowledged, .unknown, .submitting, .reviewing, .loading, .idle:
                return .unconfirmed(step: .draft, topicID: nil)
            }
        }
        // A create continued from an earlier try may hold older text than the page does now.
        await l18KeepPage(draft, page: page, onCloudDraft: created, written: !continued, session: session)
        return await l18Publish(draft, page: page, countryCode: countryCode, topicID: created, loaded: nil,
                                justCreated: !continued, session: session)
    }

    /// A blocked editor after a send: a failed check before sending (offline) is that step not completed, to retry;
    /// only the editor's other refusals are 当前账号无法发布 with their message.
    static func l18Blocked(_ messageKey: String?, step: L18TopicStep, topicID: Int?) -> L18TopicSendResult {
        if messageKey == "projectEdit.preflightFailed" {
            return .failed(step: step, topicID: topicID, network: false, message: nil)
        }
        return .blocked(message: l18Text(messageKey))
    }

    /// The page kept with the editor's draft (saved on this device just before its create went out).
    static func l18KeptPage(_ editor: ProjectEditCoordinator) -> Data? {
        guard case .ready(let envelope) = editor.restore else { return nil }
        return l18Page(envelope.draft)
    }

    /// A create answered only on its replay is continued by this send only when it was this page's own route: the
    /// page kept with it has the same route id as the page being sent (its content may have changed since; the change
    /// goes out as the update). Another id, or none, never writes over it.
    static func l18ContinuesLockedCreate(kept: Data?, page: Data) -> Bool {
        guard let id = L18TopicPage.routeID(kept) else { return false }
        return id == L18TopicPage.routeID(page)
    }

    /// On a stored topic: the change (`v2/update`; a draft keeps `saveDraft = 1`, never 0), the country, and for a draft
    /// `publish-check` then `publish-draft`. The result is read from `publish-status`.
    private func l18Publish(_ draft: L18TopicDraft, page: Data, countryCode: String?, topicID: Int, loaded: L18TopicDraft?,
                            justCreated: Bool, session: AppSession) async -> L18TopicSendResult {
        guard let target = await l18Target(session, topicID: topicID) else {
            return .failed(step: .publish, topicID: topicID, network: false, message: Self.l18Text("projectRemote.stale"))
        }
        let memory: String = l18MemoryKey(topicID, session)
        Self.l18NoteUnsure(memory, target)
        if target.isLocked, target.canCheckOutcome { await target.checkOutcome() }
        // An update without an answer (production has no request read-back): settled by reading the topic again.
        if target.isLocked { await target.resolveStaleUpdate() }
        if target.isLocked { return .unconfirmed(step: loaded == nil ? .draft : .publish, topicID: topicID) }
        // 查看结果 after a lost publish-draft answer: look first, then compare the page with the form that request sent.
        let pageHash: String = ProjectEditRequestContract.digest(page)
        if let kept = l18KeptRequest(topicID: topicID, session: session) {
            let status: TopicPublicationStatus? = target.supportsPublicationStatus ? (try? await target.readPublicationStatus(topicID: topicID)) : nil
            switch Self.l18KeptRequestStep(status, keptHash: kept.hash, pageHash: pageHash) {
            case .resend:
                // Unchanged and still a draft: the same request again, nothing else.
                return await l18PublishDraft(target, topicID: topicID, session: session, pageHash: pageHash)
            case .update:
                // Changed and still a draft: update, country, check, then publish-draft with the kept id.
                break
            case .unconfirmed:
                // Changed, and the status can't be read: the first request may have arrived. Nothing is written.
                return .unconfirmed(step: .publish, topicID: topicID)
            case .sent(let keepLocal):
                _ = l18Keep(nil, topicID: topicID, session: session)
                // Changed after the send: the newer text exists only on this phone, so it stays there.
                if !keepLocal { target.discardLocalDraft() }
                return await l18Result(target, topicID: topicID, session: session)
            }
        }
        await l18ContinueIfAcknowledged(target)
        guard let baseline = target.snapshot else {
            return .failed(step: .publish, topicID: topicID, network: false, message: Self.l18Text(target.messageKey))
        }
        if target.isReadOnly { return .readOnly }
        let isDraft: Bool = baseline.isServerDraft == true
        // a. The change. Right after the create the stored draft already is the page's draft.
        if !justCreated {
            guard var wire = await l18Compose(draft, loaded: loaded, baseline: baseline, coordinator: target, session: session) else {
                return .invalid(missing: [Self.l18Text("projectEdit.validation.references") ?? draft.name])
            }
            Self.l18Dates(&wire, keepRecruitDeadline: !isDraft)
            wire.preserved[Self.l18PageKey] = .string(page.base64EncodedString())
            l18KeepRows(&wire, topicID: topicID, session: session)
            _ = l18SaveLocal(wire, on: target)
            let step: L18TopicStep = isDraft ? .draft : .publish
            target.prepare(wire, intent: isDraft && target.canSaveCloudDraft ? .saveCloudDraft : .ordinary)
            if !target.issues.isEmpty { return .invalid(missing: Self.l18Labels(target.issues)) }
            guard let confirmation = target.confirmation else { return .blocked(message: Self.l18Text(target.messageKey)) }
            await target.confirm(confirmation)
            Self.l18NoteUnsure(memory, target)
            switch target.state {
            case .acknowledged:
                await l18ContinueIfAcknowledged(target)
                if let stored = target.snapshot?.draft { l18Remember(draft, sent: wire, topicID: topicID, stored: stored, session: session) }
                // The stored draft now is this page: a kept request id goes on with this page's hash.
                if var kept = l18KeptRequest(topicID: topicID, session: session) {
                    kept.hash = pageHash
                    _ = l18Keep(kept, topicID: topicID, session: session)
                }
            case .blocked: return Self.l18Blocked(target.messageKey, step: step, topicID: topicID)
            case .rejected, .notSent, .simulated:
                return .failed(step: step, topicID: topicID, network: false, message: target.rejectionMessage ?? Self.l18Text(target.messageKey))
            case .unknown, .submitting, .reviewing, .loading, .idle:
                return .unconfirmed(step: step, topicID: topicID)
            }
        }
        // b. The country (one for the whole route).
        if Self.l18SendsCountry(countryCode, justCreated: justCreated), let code = countryCode {
            // The first stop's zone goes with it only while the server takes one (`clubEventTimezone`).
            let zone: String? = await l18PlaceTimes() ? Self.l18RouteZone(draft) : nil
            switch await l18SendCountry(code, timezone: zone, topicID: topicID, session: session) {
            case .saved: break
            case .unauthorized: return .signedOut
            case .rejected(let message): return .failed(step: .country, topicID: topicID, network: false, message: message)
            case .unconfirmed: return .failed(step: .country, topicID: topicID, network: false, message: nil)
            case .network: return .failed(step: .country, topicID: topicID, network: true, message: nil)
            }
        }
        // An existing route that is not a draft goes to review again by itself after its update.
        guard isDraft else {
            target.discardLocalDraft()
            return await l18Result(target, topicID: topicID, session: session)
        }
        // c. publish-check: decided by `code`. For a pass route the sale and place codes stop it even at level `warn`.
        //    The sale dates are the page's own: set again, saved, and checked once more.
        if target.supportsPublishCheck {
            var problems: [L18TopicProblem]
            do { problems = try await l18Check(target, topicID: topicID, pass: draft.pass) } catch {
                return .failed(step: .publish, topicID: topicID, network: Self.l18IsNetwork(error), message: nil)
            }
            if problems.contains(where: { Self.l18DateCodes.contains($0.code ?? "") }) {
                guard await l18RefreshDates(target, topicID: topicID, session: session) else {
                    return .problems([L18TopicProblem(code: L18TopicProblem.datesCode)], topicID: topicID)
                }
                do { problems = try await l18Check(target, topicID: topicID, pass: draft.pass) } catch {
                    return .failed(step: .publish, topicID: topicID, network: Self.l18IsNetwork(error), message: nil)
                }
                if problems.contains(where: { Self.l18DateCodes.contains($0.code ?? "") }) {
                    problems = problems.filter { !Self.l18DateCodes.contains($0.code ?? "") } + [L18TopicProblem(code: L18TopicProblem.datesCode)]
                }
            }
            // A route whose stops came back without country or zone: the first placed stop is looked up once.
            if problems.contains(where: { $0.code == Self.l18ZoneCode }), await l18PlaceTimes() {
                let retry: L18ZoneRetry
                do {
                    retry = try await Self.l18RetryZone(
                        problems, draft: draft, countryCode: countryCode, lookUp: Self.l18LookUpPlace,
                        send: { code, zone in await self.l18SendCountry(code, timezone: zone, topicID: topicID, session: session) },
                        check: { try await self.l18Check(target, topicID: topicID, pass: draft.pass) })
                } catch {
                    return .failed(step: .publish, topicID: topicID, network: Self.l18IsNetwork(error), message: nil)
                }
                switch retry {
                case .problems(let next): problems = next
                case .country(.unauthorized): return .signedOut
                case .country(.rejected(let message)): return .failed(step: .country, topicID: topicID, network: false, message: message)
                case .country(.network): return .failed(step: .country, topicID: topicID, network: true, message: nil)
                case .country: return .failed(step: .country, topicID: topicID, network: false, message: nil)
                }
            }
            if !problems.isEmpty { return .problems(problems, topicID: topicID) }
        }
        return await l18PublishDraft(target, topicID: topicID, session: session, pageHash: pageHash)
    }

    static let l18DateCodes: Set<String> = ["SALE_DATES_MISSING", "SALE_END_MISSING", "SALE_END_AFTER_ROUTE_END", "SALE_END_PASSED"]
    static let l18PassStopCodes: Set<String> = l18DateCodes.union([L18TopicProblem.clubCode, "NODE_COUNTRY_REQUIRED",
                                                                   "NODE_POSITION_OUTSIDE_COUNTRY", "NODE_POSITION_INVALID",
                                                                   "QUESTION_UNANSWERABLE", l18ZoneCode])
    static let l18ZoneCode = "NODE_TIMEZONE_REQUIRED"

    enum L18ZoneRetry: Equatable { case problems([L18TopicProblem]), country(L18CountryOutcome) }

    /// The first stop with a picked place, when its position is usable (never 0/0). A later stop never stands in.
    static func l18FirstPlacedPoint(_ draft: L18TopicDraft) -> (latitude: Double, longitude: Double)? {
        guard let stop = draft.chapters.flatMap(\.stops).first(where: { $0.latitude != nil && $0.longitude != nil }),
              let latitude = stop.latitude, let longitude = stop.longitude, latitude.isFinite, longitude.isFinite,
              latitude != 0, longitude != 0, (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        return (latitude, longitude)
    }

    /// `NODE_TIMEZONE_REQUIRED`: the first placed stop is looked up once; its zone, with the known country or else the
    /// looked-up one, goes out through place-country, and publish-check runs once more. No look-up for a known CN
    /// route or without a placed stop; no zone from the look-up: the problems stay. Never the phone's zone.
    static func l18RetryZone(_ problems: [L18TopicProblem], draft: L18TopicDraft, countryCode: String?,
                             lookUp: (Double, Double) async -> (country: String?, zone: String?),
                             send: (String, String) async -> L18CountryOutcome,
                             check: () async throws -> [L18TopicProblem]) async throws -> L18ZoneRetry {
        guard problems.contains(where: { $0.code == l18ZoneCode }) else { return .problems(problems) }
        func code(_ raw: String?) -> String? { raw.flatMap { TopicPlaceCountry.normalized($0) }.flatMap { $0.isEmpty ? nil : $0 } }
        let known: String? = code(countryCode)
        guard known != "CN", let point = l18FirstPlacedPoint(draft) else { return .problems(problems) }
        let found = await lookUp(point.latitude, point.longitude)
        guard let zone = TopicPlaceCountry.zone(found.zone), let country = known ?? code(found.country) else { return .problems(problems) }
        let outcome: L18CountryOutcome = await send(country, zone)
        guard outcome == .saved else { return .country(outcome) }
        return .problems(try await check())
    }

    /// Apple's reverse geocoding of a stop: its country and zone, nil when Apple gives none.
    static func l18LookUpPlace(_ latitude: Double, _ longitude: Double) async -> (country: String?, zone: String?) {
        guard let mark = try? await CLGeocoder().reverseGeocodeLocation(CLLocation(latitude: latitude, longitude: longitude)).first else {
            return (nil, nil)
        }
        return (mark.isoCountryCode, mark.timeZone?.identifier)
    }

    /// The check lines that stop publishing: level `error`, and for a pass route also the listed codes at `warn`.
    static func l18Problems(_ report: TopicPublishCheckReport, pass: Bool) -> [L18TopicProblem] {
        var out: [L18TopicProblem] = []
        for issue in report.issues where issue.blocks || (pass && l18PassStopCodes.contains(issue.code ?? "")) {
            let problem = L18TopicProblem(code: issue.code, stopID: issue.nodeID.map { "s\($0)" }, message: issue.message)
            if !out.contains(problem) { out.append(problem) }
        }
        return out
    }

    /// Files the check only warns about: no source on record.
    static func l18SourceNotes(_ report: TopicPublishCheckReport) -> Int {
        Set(report.advisory.filter { $0.code == "ASSET_LICENSE_MISSING" }.map(\.message)).count
    }

    func l18SourceNotes(topicID: Int) async -> Int {
        guard let session = l18Session, let target = await l18Target(session, topicID: topicID), target.supportsPublishCheck,
              let report = try? await target.readPublishCheck(topicID: topicID) else { return 0 }
        return Self.l18SourceNotes(report)
    }

    private func l18Check(_ target: ProjectEditCoordinator, topicID: Int, pass: Bool) async throws -> [L18TopicProblem] {
        Self.l18Problems(try await target.readPublishCheck(topicID: topicID), pass: pass)
    }

    /// The sale dates set again on the stored draft (China time) and saved as the draft; false when that save failed.
    private func l18RefreshDates(_ target: ProjectEditCoordinator, topicID: Int, session: AppSession) async -> Bool {
        await l18ContinueIfAcknowledged(target)
        guard let baseline = target.snapshot, target.canSaveCloudDraft else { return false }
        var wire = baseline.draft
        Self.l18Dates(&wire, force: true)
        guard await l18SaveCloud(wire, on: target) else {
            Self.l18NoteUnsure(l18MemoryKey(topicID, session), target)
            return false
        }
        // This save numbers the rows again too.
        await l18ContinueIfAcknowledged(target)
        if let stored = target.snapshot?.draft {
            l18NoteRows(Self.l18Learn(page: Self.l18Draft(from: wire), sent: wire, stored: stored), topicID: topicID, session: session)
        }
        return true
    }

    /// What a kept `publishRequestId` means once `publish-status` is read and the page is compared with the form that
    /// request sent (`keptHash`; nil on an older record = unchanged):
    /// - still a draft (or no status to read), unchanged → the same request again, nothing else;
    /// - still a draft, changed → update, country, check, then publish-draft with the same id;
    /// - no longer a draft → it arrived; a changed page keeps its device copy.
    enum L18KeptRequestStep: Equatable { case resend, update, sent(keepLocal: Bool), unconfirmed }

    /// No status and an unchanged page: the same request again (the server answers one id once). No status and a
    /// changed page: the first request may have arrived, so nothing is written until the status can be read.
    static func l18KeptRequestStep(_ status: TopicPublicationStatus?, keptHash: String?, pageHash: String) -> L18KeptRequestStep {
        let unchanged: Bool = keptHash == nil || keptHash == pageHash
        guard let status else { return unchanged ? .resend : .unconfirmed }
        let draft: Bool = status.draft?.isDraft == true || status.review?.state == "DRAFT"
        if draft { return unchanged ? .resend : .update }
        return .sent(keepLocal: !unchanged)
    }

    /// After publish-draft refused (该主题不是草稿，无法发布): true when `publish-status` shows the route is no longer a
    /// draft, i.e. the first request finished in between.
    static func l18PublishedMeanwhile(_ status: TopicPublicationStatus?) -> Bool {
        guard let status else { return false }
        if status.draft?.isDraft == true || status.review?.state == "DRAFT" { return false }
        return status.draft?.isDraft == false || status.review?.state != nil
    }

    /// publish-draft (form fields `id`, `publishRequestId`). The id is kept until the server answers, so a send after a
    /// timeout repeats it and the server answers it once.
    private func l18PublishDraft(_ target: ProjectEditCoordinator, topicID: Int, session: AppSession,
                                 pageHash: String) async -> L18TopicSendResult {
        guard let editorService = CreatorEditorProduction.topicEditor(session: session) else {
            return .failed(step: .publish, topicID: topicID, network: false, message: Self.l18Text("projectEdit.unconfigured"))
        }
        // The kept id (with the hash of the form it sends), or a new one, stored before the request goes out.
        var request: L18KeptRequest = l18KeptRequest(topicID: topicID, session: session)
            ?? L18KeptRequest(id: UUID().uuidString.lowercased(), hash: pageHash)
        if request.hash == nil { request.hash = pageHash }
        guard l18Keep(request, topicID: topicID, session: session) else {
            return .failed(step: .publish, topicID: topicID, network: false, message: nil)
        }
        do {
            _ = try await editorService.publishDraft(topicID: Int64(topicID), configVersion: nil, registryVersion: nil, publishRequestID: request.id)
        } catch TopicCreatorEditorIssue.outcomeUnknown {
            return .unconfirmed(step: .publish, topicID: topicID)
        } catch TopicCreatorEditorIssue.unauthorized {
            return .signedOut
        } catch TopicCreatorEditorIssue.rejected(let message) {
            // 该主题不是草稿: the first request may have finished between the status read and this one. Look once.
            let status: TopicPublicationStatus? = target.supportsPublicationStatus ? (try? await target.readPublicationStatus(topicID: topicID)) : nil
            _ = l18Keep(nil, topicID: topicID, session: session)
            if Self.l18PublishedMeanwhile(status) {
                if request.hash == pageHash { target.discardLocalDraft() }
                return await l18Result(target, topicID: topicID, session: session)
            }
            return .failed(step: .publish, topicID: topicID, network: false, message: message.isEmpty ? nil : message)
        } catch {
            _ = l18Keep(nil, topicID: topicID, session: session)
            return .failed(step: .publish, topicID: topicID, network: Self.l18IsNetwork(error), message: nil)
        }
        _ = l18Keep(nil, topicID: topicID, session: session)
        target.discardLocalDraft()
        return await l18Result(target, topicID: topicID, session: session)
    }


    /// Every new route of this page goes through `v2/create`, which carries `requestId`: a 自由探索 chapter without a
    /// story flow gets the editor's own legacy-shaped one (its text, then its stops), marked as a stored flow
    /// (`_nativeStoredStoryFlow`, local only), so `ProjectEditStoryContract.path` selects v2. City routes already do.
    static func l18UseV2(_ wire: inout ProjectEditDraft) {
        guard wire.product == .freeExplore else { return }
        for index in wire.chapters.indices where wire.chapters[index].blocks == nil {
            var blocks: [ProjectEditBlock] = [ProjectEditBlock(kind: .text, content: wire.chapters[index].description)]
            blocks += wire.chapters[index].nodes.map { ProjectEditBlock(kind: .node, nodeID: $0.id) }
            wire.chapters[index].blocks = blocks
            wire.chapters[index].preserved["_nativeStoredStoryFlow"] = .bool(true)
        }
    }

    /// After sending: `publish-status`. 已发布 only when the route is public and on sale; refused with the server's reason;
    /// everything else (also hidden because a check could not run, or public but not on sale yet) is in review.
    private func l18Result(_ target: ProjectEditCoordinator, topicID: Int, session: AppSession) async -> L18TopicSendResult {
        guard target.supportsPublicationStatus, let status = try? await target.readPublicationStatus(topicID: topicID) else {
            return .sent(.inReview, topicID: topicID)
        }
        switch Self.l18Outcome(status) {
        case .refused(let reason): return .refused(reason: reason, topicID: topicID)
        case .published: return .sent(.published, topicID: topicID)
        case .inReview: return .sent(.inReview, topicID: topicID)
        case .pricingNeeded: return .sent(.pricingNeeded, topicID: topicID)
        case .recruiting: return .sent(.recruiting, topicID: topicID)
        }
    }

    enum L18StatusOutcome: Equatable { case published, inReview, pricingNeeded, recruiting, refused(String?) }

    static func l18Outcome(_ status: TopicPublicationStatus) -> L18StatusOutcome {
        if status.review?.state == "REJECTED" {
            let reason: String? = [status.review?.detail, status.review?.label, status.draft?.editBlockedReason]
                .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty }
            return .refused(reason)
        }
        // `sale.onSale` alone decides 已发布 (never `review.passed`); the next step names the rest.
        if status.sale?.onSale == true { return .published }
        switch status.sale?.nextStepCode ?? "" {
        case "PRICING_NEEDED": return .pricingNeeded
        case "RECRUITING": return .recruiting
        default: return .inReview
        }
    }

    /// A `publishRequestId` kept until the server answers, with the hash of the page form it sends (or, after an
    /// acknowledged update, of the form that update stored).
    struct L18KeptRequest: Codable, Equatable {
        var id: String
        var hash: String?
    }

    private func l18RequestKey(topicID: Int, session: AppSession) -> String? {
        session.account.map { "l18PublishRequest:\($0.id):\(topicID)" }
    }

    /// The kept request for this topic (an older record holds the id alone).
    func l18KeptRequest(topicID: Int, session: AppSession) -> L18KeptRequest? {
        guard let key = l18RequestKey(topicID: topicID, session: session) else { return nil }
        let storage: any ProjectEditDataStorage = session.composition.storage.projectEditStorage(scope: session.storageScope)
        guard let data = try? storage.read(key), !data.isEmpty else { return nil }
        if let value = try? JSONDecoder().decode(L18KeptRequest.self, from: data), !value.id.isEmpty { return value }
        guard let id = String(data: data, encoding: .utf8), !id.isEmpty else { return nil }
        return L18KeptRequest(id: id, hash: nil)
    }

    /// Keeps `request` (nil removes it). False when it could not be written.
    @discardableResult
    func l18Keep(_ request: L18KeptRequest?, topicID: Int, session: AppSession) -> Bool {
        guard let key = l18RequestKey(topicID: topicID, session: session) else { return false }
        let storage: any ProjectEditDataStorage = session.composition.storage.projectEditStorage(scope: session.storageScope)
        do {
            if let request { try storage.write(try JSONEncoder().encode(request), key: key) } else { try storage.remove(key) }
            return true
        } catch { return false }
    }

    /// The server's dates are China time (GMT+8), whatever the phone's time zone is.
    static let l18ChinaTime: TimeZone = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone(secondsFromGMT: 8 * 3600)!

    /// Dates go with create / update: start and end (now and one year later, in China time, when the page has none),
    /// `saleEndAt` after now and not after the end, and no `recruitDeadline` (an existing non-draft route keeps its
    /// own). `force` sets start and end again when the end is not ahead (publish-check said the sale dates are wrong).
    static func l18Dates(_ wire: inout ProjectEditDraft, keepRecruitDeadline: Bool = false, force: Bool = false, now: Date = Date()) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = l18ChinaTime
        let minutes = DateFormatter()
        minutes.locale = Locale(identifier: "en_US_POSIX"); minutes.calendar = calendar; minutes.timeZone = calendar.timeZone
        minutes.dateFormat = "yyyy-MM-dd HH:mm"
        let seconds = DateFormatter()
        seconds.locale = minutes.locale; seconds.calendar = calendar; seconds.timeZone = calendar.timeZone
        seconds.dateFormat = "yyyy-MM-dd HH:mm:ss"
        if !keepRecruitDeadline { wire.recruitDeadline = "" }
        let current: String = seconds.string(from: now)
        let endAhead: Bool = ProjectEditValidation.dateTime(wire.endDate, endOfDay: true).map { $0 > current } ?? false
        if force, !endAhead {
            wire.startDate = ""
            wire.endDate = ""
        }
        if wire.startDate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { wire.startDate = minutes.string(from: now) }
        if wire.endDate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           let year = calendar.date(byAdding: .year, value: 1, to: now) { wire.endDate = minutes.string(from: year) }
        guard let end = ProjectEditValidation.dateTime(wire.endDate, endOfDay: true) else { return }
        let kept: String? = wire.preserved["saleEndAt"]?.text.flatMap { ProjectEditValidation.dateTime($0) }
        if !force, let kept, kept > current, kept <= end { return }
        wire.preserved["saleEndAt"] = .string(end)
    }

    // MARK: 编辑

    func l18TopicEditSeed(topicID: Int) async -> CheinLoad<L18TopicEditSeed> {
        guard let session = l18Session, session.isSignedIn else { return .failed(message: "") }
        let stale: String = Self.l18Text("projectRemote.stale") ?? ""
        guard session.projectEditorIsConfigured,
              let remote = ProjectEditRemoteTarget(topicID: topicID, owner: .personal, readerScope: session.creatorContentReader.scope),
              let editor = session.projectEditor(target: remote) else { return .failed(message: stale) }
        editor.synchronizeSession()
        let readBefore: Bool = editor.snapshot != nil && editor.state != .blocked
        let target: ProjectEditCoordinator = await l18Loaded(editor)
        let memory: String = l18MemoryKey(topicID, session)
        Self.l18NoteUnsure(memory, target)
        // A change whose answer was lost is settled first; then the page opens on the server's own copy, never on the
        // one read earlier in this app run (QA-485).
        if target.isLocked, target.canCheckOutcome { await target.checkOutcome() }
        if target.isLocked { await target.resolveStaleUpdate() }
        if target.state == .acknowledged {
            await l18ContinueIfAcknowledged(target)
        } else if readBefore {
            await target.load()
            if target.state == .blocked { return .failed(message: Self.l18Text(target.messageKey) ?? "") }
        }
        guard let baseline = target.snapshot else { return .failed(message: Self.l18Text(target.messageKey) ?? "") }
        let readOnly: Bool = target.isReadOnly || baseline.draft.owner != .personal || !Self.l18Representable(baseline.draft)
        var seed = L18TopicEditSeed(topicID: topicID, draft: Self.l18Draft(from: baseline.draft),
                                    isCloudDraft: baseline.isServerDraft == true, readOnly: readOnly,
                                    limited: baseline.scope == .whitelist)
        if !readOnly, case .ready(let envelope) = target.restore {
            l18RecallRows(envelope.draft, topicID: topicID, session: session)
            seed.page = Self.l18Page(envelope.draft)
            seed.pageSaved = Self.l18PageSaved(envelope.draft)
        }
        // The page starts again from what the server has; a change still unsettled keeps the next save on the stored copy.
        L18TopicRowMemory.written[memory] = nil
        if !target.isLocked, target.state != .acknowledged { L18TopicRowMemory.unsure.remove(memory) }
        return .loaded(seed)
    }
}

// MARK: - helpers

/// Per account and topic, for this app run (see `l18Remember`).
@MainActor enum L18TopicRowMemory {
    /// Page row id → stored row key. It also travels with the phone's copy of the page (`l18KeepRows`) and is read back
    /// from there after a restart (`l18RecallRows`).
    static var maps: [String: [String: String]] = [:]
    /// The page as the server last acknowledged it in this visit: what the next save compares with, so a value set
    /// back to the one the page opened with is a change again. Opening the page clears it.
    static var written: [String: L18TopicDraft] = [:]
    /// Topics with a write whose outcome was unknown (it may have arrived) since the page last wrote with an answer or
    /// was opened fresh: the next save compares the page with the stored copy, not with `written` or `loaded`.
    static var unsure: Set<String> = []
}

extension L18PublishLive {
    enum L18CountryOutcome: Equatable { case saved, unauthorized, rejected(String?), unconfirmed, network }

    /// Loads a retained editor for the current account (a changed account resets it first).
    func l18Loaded(_ editor: ProjectEditCoordinator) async -> ProjectEditCoordinator {
        await Self.l18Ready(editor)
    }

    /// A blocked editor (failed check while offline, revision conflict) is left and read again, so one failed tap
    /// doesn't block 保存草稿 for the rest of the app run. An unread editor is read.
    @discardableResult
    static func l18Ready(_ editor: ProjectEditCoordinator) async -> ProjectEditCoordinator {
        editor.synchronizeSession()
        guard !editor.isBusy else { return editor }
        if editor.state == .blocked {
            editor.leaveScreen()
            await editor.load()
        } else if editor.snapshot == nil {
            await editor.load()
        }
        return editor
    }

    /// The editor of an existing topic (a cloud draft this page created, or a route opened with its id).
    func l18Target(_ session: AppSession, topicID: Int) async -> ProjectEditCoordinator? {
        guard let target = ProjectEditRemoteTarget(topicID: topicID, owner: .personal, readerScope: session.creatorContentReader.scope),
              let editor = session.projectEditor(target: target) else { return nil }
        return await l18Loaded(editor)
    }

    /// An acknowledged earlier change on an existing topic: a fresh read starts the next one.
    func l18ContinueIfAcknowledged(_ editor: ProjectEditCoordinator) async {
        guard editor.state == .acknowledged, let capture = editor.acknowledgedContinuation else { return }
        _ = await editor.continueAcknowledged(capture)
    }

    func l18MemoryKey(_ topicID: Int, _ session: AppSession) -> String { "\(session.account?.id ?? 0):\(topicID)" }

    /// Page row id → stored row key for one topic, learned after each write in this app run (per account). A stop is
    /// entered by its key, a chapter and a ticket by `l18ChapterRow` / `l18TicketRow`.
    func l18Rows(topicID: Int, session: AppSession) -> [String: String] {
        L18TopicRowMemory.maps[l18MemoryKey(topicID, session)] ?? [:]
    }

    /// After an acknowledged write: `draft` is the page, `sent` the form that went out, `stored` the server's answer.
    /// `written` is false when the acknowledged write may hold older text than the page.
    func l18Remember(_ draft: L18TopicDraft, sent: ProjectEditDraft, topicID: Int, stored: ProjectEditDraft, session: AppSession,
                     written: Bool = true) {
        let keyed: L18TopicDraft = Self.l18Rekeyed(draft, l18Rows(topicID: topicID, session: session))
        l18NoteRows(Self.l18Learn(page: keyed, sent: sent, stored: stored), topicID: topicID, session: session)
        if written {
            L18TopicRowMemory.written[l18MemoryKey(topicID, session)] = draft
            L18TopicRowMemory.unsure.remove(l18MemoryKey(topicID, session))
        }
    }

    /// Marks `key` when `editor` holds a write without a known outcome. Settling it later (`resolveStaleUpdate`,
    /// `checkOutcome`) leaves the mark: the settled write may hold other text than the page compares with.
    static func l18NoteUnsure(_ key: String, _ editor: ProjectEditCoordinator) {
        if editor.isLocked || editor.state == .unknown { L18TopicRowMemory.unsure.insert(key) }
    }

    /// What a save compares the page with, under the stored rows' keys: the page this visit last wrote, else `loaded`,
    /// else (and always while an outcome was unknown) the stored draft read back in the page's shape.
    static func l18Reference(written: L18TopicDraft?, loaded: L18TopicDraft?, unsure: Bool, stored: ProjectEditDraft,
                             rows: [String: String], settled: [String: String]) -> L18TopicDraft {
        guard !unsure, let visit = written ?? loaded else { return l18Draft(from: stored) }
        return l18Rekeyed(l18Rekeyed(visit, rows), settled)
    }

    func l18NoteRows(_ learned: [String: String], topicID: Int, session: AppSession) {
        guard !learned.isEmpty else { return }
        L18TopicRowMemory.maps[l18MemoryKey(topicID, session)] = Self.l18Chained(l18Rows(topicID: topicID, session: session), learned)
    }

    /// The row map after new keys were learned: an earlier page id follows its row to the new key.
    static func l18Chained(_ map: [String: String], _ learned: [String: String]) -> [String: String] {
        map.mapValues { learned[$0] ?? $0 }.merging(learned) { (_: String, new: String) in new }
    }

    /// Writes the row map next to the page form in a local copy.
    func l18KeepRows(_ wire: inout ProjectEditDraft, topicID: Int, session: AppSession) {
        wire.preserved[Self.l18PageRowsKey] = Self.l18RowsValue(l18Rows(topicID: topicID, session: session))
    }

    /// Reads the row map back from a local copy after a restart. This app run's own map is newer and stays.
    func l18RecallRows(_ wire: ProjectEditDraft, topicID: Int, session: AppSession) {
        let key = l18MemoryKey(topicID, session)
        guard L18TopicRowMemory.maps[key] == nil, let map = Self.l18RowsMap(wire) else { return }
        L18TopicRowMemory.maps[key] = map
    }

    static func l18RowsValue(_ map: [String: String]) -> ProjectEditJSON? {
        guard !map.isEmpty, let data = try? JSONEncoder().encode(map) else { return nil }
        return .string(data.base64EncodedString())
    }

    static func l18RowsMap(_ wire: ProjectEditDraft) -> [String: String]? {
        guard let text = wire.preserved[l18PageRowsKey]?.text, let data = Data(base64Encoded: text) else { return nil }
        return try? JSONDecoder().decode([String: String].self, from: data)
    }

    /// The page's rows on the stored rows' keys. A row id of an earlier save (`s<number>`) the stored route no longer has
    /// is matched by the server's own order: it numbers the rows of a save one after another, so the n-th old number is
    /// the n-th stored row nothing else names. Counts that disagree, or old rows in another order than their numbers
    /// (in the stop list or in the story flow, whichever was sent), give nil: such a row must never go out as a new one or as another row, because the server would fill what the
    /// page doesn't show with its defaults (QA-515).
    static func l18Settled(_ page: L18TopicDraft, stored: ProjectEditDraft) -> [String: String]? {
        func number(_ key: String) -> Int? { key.hasPrefix("s") ? Int(key.dropFirst()) : nil }
        func match(_ pageIDs: [String], _ keys: [String]) -> [String: String]? {
            let named: Set<String> = Set(pageIDs)
            let known: Set<String> = Set(keys)
            let gone: [String] = pageIDs.filter { number($0) != nil && !known.contains($0) }
            guard !gone.isEmpty else { return [:] }
            let numbers: [Int] = gone.compactMap { number($0) }
            guard zip(numbers, numbers.dropFirst()).allSatisfy({ $0.0 < $0.1 }) else { return nil }
            let free: [String] = known.subtracting(named).filter { number($0) != nil }
                .sorted { (number($0) ?? 0) < (number($1) ?? 0) }
            guard gone.count == free.count else { return nil }
            return Dictionary(uniqueKeysWithValues: zip(gone, free))
        }
        guard let chapters = match(page.chapters.map(\.id), stored.chapters.map { l18Key($0) }),
              let stops = match(page.chapters.flatMap { $0.stops.map(\.id) }, stored.chapters.flatMap { $0.nodes.map { l18Key($0) } }),
              let flow = match(page.chapters.flatMap { l18FlowStops($0) }, stored.chapters.flatMap { $0.nodes.map { l18Key($0) } }),
              flow == stops,
              let tickets = match(page.tickets.map(\.id), stored.tickets.map { l18Key($0) }) else { return nil }
        var all: [String: String] = stops
        for (id, key) in chapters { all[l18ChapterRow(id)] = l18ChapterRow(key) }
        for (id, key) in tickets { all[l18TicketRow(id)] = l18TicketRow(key) }
        return all
    }

    /// The server numbers chapters, stops and tickets each on their own, so a chapter and its first stop can both be 12.
    /// In the one row map a chapter and a ticket carry their kind; without it such a stop took the chapter's new key and
    /// went out as a new stop (QA-595).
    static func l18ChapterRow(_ key: String) -> String { "chapter/" + key }
    static func l18TicketRow(_ key: String) -> String { "ticket/" + key }

    /// A page chapter's stops in story-flow order: the ones its blocks name first, then the rest.
    static func l18FlowStops(_ chapter: L18TopicChapter) -> [String] {
        let ids: [String] = chapter.stops.map(\.id)
        let named: [String] = chapter.blocks.filter { $0.kind == .node && ids.contains($0.stopID) }.map(\.stopID)
        return named + ids.filter { !named.contains($0) }
    }

    /// A chapter's stops in the order the request sends them (`ProjectEditContract.chapterPayload`), which is the order
    /// the server stores and numbers them in.
    static func l18SentNodes(_ chapter: ProjectEditChapter) -> [ProjectEditNode] {
        let ids: [String] = (chapter.blocks ?? []).filter { $0.kind == .node }.map(\.nodeID)
        let first: [ProjectEditNode] = ids.compactMap { id in chapter.nodes.first { $0.id == id } }
        return first + chapter.nodes.filter { !ids.contains($0.id) }
    }

    /// The cloud draft a new-route editor created: its acknowledged `saveDraft = 1` record.
    static func l18CloudDraftID(_ editor: ProjectEditCoordinator) -> Int? {
        guard editor.state == .acknowledged, let pending = editor.pending, pending.serverAcknowledged == true,
              pending.payload["saveDraft"] == .number(1), let id = pending.completedTopicID, id > 0 else { return nil }
        return id
    }

    /// The coordinator's local store, replacing the draft it offered (the user saves over it).
    func l18SaveLocal(_ wire: ProjectEditDraft, on editor: ProjectEditCoordinator) -> Bool {
        switch editor.restore {
        case .missing: break
        case .ready: _ = editor.restoredDraft()
        case .revisionConflict, .incompatible, .unavailable, .memberMismatch: editor.discardLocalDraft()
        }
        if case .missing = editor.restore {} else { editor.discardLocalDraft() }
        return editor.saveLocal(wire)
    }

    /// The cloud draft intent. False when the route can't have one here (no cover, not a draft, not configured) or the
    /// answer was not an acknowledgment.
    func l18SaveCloud(_ wire: ProjectEditDraft, on editor: ProjectEditCoordinator) async -> Bool {
        guard !wire.imgUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, editor.canSaveCloudDraft, editor.canSubmit else { return false }
        editor.prepare(wire, intent: .saveCloudDraft)
        guard editor.issues.isEmpty, let confirmation = editor.confirmation else { return false }
        await editor.confirm(confirmation)
        return editor.state == .acknowledged
    }

    /// The page form travels with the cloud draft: its editor's local copy, on the server draft's own revision.
    func l18KeepPage(_ draft: L18TopicDraft, page: Data, onCloudDraft topicID: Int, written: Bool, session: AppSession) async {
        guard let target = await l18Target(session, topicID: topicID), let baseline = target.snapshot, !target.isLocked else { return }
        guard var wire = await l18Wire(draft, baseline: baseline, coordinator: target, session: session) else { return }
        l18Remember(draft, sent: wire, topicID: topicID, stored: baseline.draft, session: session, written: written)
        wire.preserved[Self.l18PageKey] = .string(page.base64EncodedString())
        wire.preserved[Self.l18PageSavedKey] = .string("1")
        l18KeepRows(&wire, topicID: topicID, session: session)
        _ = l18SaveLocal(wire, on: target)
    }

    /// The page's change on a stored route: every stored value whose page field still equals what the page loaded is
    /// kept, so content the page can't show (or shows rounded) is never overwritten and unchanged chapters, stops and
    /// tickets keep their server ids. The page is compared with what this visit last wrote, else with `loaded`, the page's
    /// own echo of an opened route, else with the stored draft read back in the page's shape. After a write whose outcome
    /// was unknown it is always the stored draft (the server's copy once that write is settled), until the next write
    /// with an answer or a fresh opening.
    func l18Compose(_ draft: L18TopicDraft, loaded: L18TopicDraft?, baseline: ProjectEditSnapshot,
                    coordinator: ProjectEditCoordinator, session: AppSession) async -> ProjectEditDraft? {
        let rows: [String: String] = baseline.topicID.map { l18Rows(topicID: $0, session: session) } ?? [:]
        let named: L18TopicDraft = Self.l18Rekeyed(draft, rows)
        guard let settled = Self.l18Settled(named, stored: baseline.draft) else { return nil }
        let keyed: L18TopicDraft = Self.l18Rekeyed(named, settled)
        if let topicID = baseline.topicID { l18NoteRows(settled, topicID: topicID, session: session) }
        guard let fresh = await l18Wire(keyed, baseline: baseline, coordinator: coordinator, session: session) else { return nil }
        // Under the same keys, so an unchanged row still reads as unchanged after a save.
        let memory: String? = baseline.topicID.map { l18MemoryKey($0, session) }
        let written: L18TopicDraft? = memory.flatMap { L18TopicRowMemory.written[$0] }
        let unsure: Bool = memory.map { L18TopicRowMemory.unsure.contains($0) } ?? false
        let reference: L18TopicDraft = Self.l18Reference(written: written, loaded: loaded, unsure: unsure, stored: baseline.draft,
                                                         rows: rows, settled: settled)
        return Self.l18Merge(page: keyed, loaded: reference, baseline: baseline.draft, fresh: fresh)
    }

    static func l18Merge(page: L18TopicDraft, loaded: L18TopicDraft, baseline: ProjectEditDraft, fresh: ProjectEditDraft) -> ProjectEditDraft {
        var out = baseline
        if page.storyMembers != loaded.storyMembers || page.storyCastEnabled != loaded.storyCastEnabled {
            out.preserved["castConfig"] = fresh.preserved["castConfig"]
        }
        if page.chapters.flatMap(\.voices) != loaded.chapters.flatMap(\.voices) {
            out.preserved["journeyStory"] = fresh.preserved["journeyStory"]
        }
        if page.name != loaded.name { out.name = fresh.name }
        if page.about != loaded.about { out.description = fresh.description }
        if page.coverURL != loaded.coverURL { out.imgUrl = fresh.imgUrl }
        if page.galleryURLs != loaded.galleryURLs { out.imgArr = page.galleryURLs.isEmpty ? "" : fresh.imgArr }
        if page.categoryIDs != loaded.categoryIDs { out.categoryIDs = fresh.categoryIDs }
        // A changed mode reaches the editor, which refuses it for an existing topic (never silently dropped).
        if page.freeExplore != loaded.freeExplore { out.product = fresh.product }
        if page.start != loaded.start { out.startDate = fresh.startDate }
        if page.end != loaded.end { out.endDate = fresh.endDate }
        if page.recruitDeadline != loaded.recruitDeadline { out.recruitDeadline = fresh.recruitDeadline }
        if page.clubID != loaded.clubID { out.clubID = fresh.clubID }
        if page.pass != loaded.pass {
            out.tickets = fresh.tickets
            for key in ["selfPlay", "selfPlayPrice", "selfPlayQuota", "saleEndAt"] { out.preserved[key] = fresh.preserved[key] }
        }
        if page.chapters != loaded.chapters {
            out.chapters = l18MergeChapters(page: page.chapters, loaded: loaded.chapters, baseline: baseline.chapters, fresh: fresh.chapters)
        }
        if page.tickets != loaded.tickets {
            out.tickets = l18MergeTickets(page: page.tickets, loaded: loaded.tickets, baseline: baseline.tickets, fresh: fresh.tickets)
        }
        return out
    }

    /// Rows are matched by id, never by position: the page deletes and reorders chapters, stops and tickets. A page
    /// row whose id is stored keeps that stored row (position, template, server id, blocks) and takes the fields the page
    /// changed; an id that is not stored is a new row; a stored id the page no longer has is removed. The page's order
    /// wins. `loaded` rows give what the page showed; a stored row without one takes every page field.
    static func l18MergeChapters(page: [L18TopicChapter], loaded: [L18TopicChapter], baseline: [ProjectEditChapter],
                                 fresh: [ProjectEditChapter]) -> [ProjectEditChapter] {
        var stored: [String: ProjectEditChapter] = [:]
        var storedNodes: [String: ProjectEditNode] = [:]
        for chapter in baseline {
            stored[l18Key(chapter)] = chapter
            for node in chapter.nodes { storedNodes[l18Key(node)] = node }
        }
        var before: [String: L18TopicChapter] = [:]
        var beforeStops: [String: L18TopicStop] = [:]
        for chapter in loaded {
            if !chapter.id.isEmpty { before[chapter.id] = chapter }
            for stop in chapter.stops where !stop.id.isEmpty { beforeStops[stop.id] = stop }
        }
        var out: [ProjectEditChapter] = []
        for (index, row) in page.enumerated() {
            let made: ProjectEditChapter? = index < fresh.count ? fresh[index] : nil
            guard !row.id.isEmpty, var chapter = stored[row.id] else {
                if let made { out.append(made) }
                continue
            }
            let was: L18TopicChapter? = before[row.id]
            if row.atmosphere != was?.atmosphere { chapter.preserved["atmospherePreset"] = made?.preserved["atmospherePreset"] }
            if row.castOn != was?.castOn { chapter.preserved["castOn"] = made?.preserved["castOn"] }
            if row.castIds != was?.castIds { chapter.preserved["castIds"] = made?.preserved["castIds"] }
            if was == nil || row.title != was?.title { chapter.name = made?.name ?? row.title }
            if was == nil || row.story != was?.story {
                chapter.description = made?.description ?? row.story
                if var blocks = chapter.blocks {
                    let head: Int = blocks.firstIndex(where: { $0.kind == .node }) ?? blocks.count
                    if let text = blocks[..<head].firstIndex(where: { $0.kind == .text }) {
                        blocks[text].content = row.story
                    } else {
                        blocks.insert(ProjectEditBlock(kind: .text, content: row.story), at: 0)
                    }
                    chapter.blocks = blocks
                }
            }
            if was == nil || row.opening != was?.opening || row.ending != was?.ending {
                // 序章 / 结局 as the page now has them (the builder sets them for city routes only).
                chapter.preserved["opening"] = made?.preserved["opening"]
                chapter.preserved["ending"] = made?.preserved["ending"]
            }
            if was == nil || row.reward != was?.reward { ProjectEditChapterAuthoring.setReward(row.reward, on: &chapter) }
            var nodes: [ProjectEditNode] = []
            var builtToFinal: [String: String] = [:]
            for (stopIndex, stop) in row.stops.enumerated() {
                let built: ProjectEditNode? = made.flatMap { stopIndex < $0.nodes.count ? $0.nodes[stopIndex] : nil }
                if !stop.id.isEmpty, var node = storedNodes[stop.id] {
                    let prior: L18TopicStop? = beforeStops[stop.id]
                    if prior == nil || stop.name != prior?.name { node.name = built?.name ?? stop.name }
                    if prior == nil || stop.address != prior?.address { node.address = built?.address ?? stop.address }
                    if prior == nil || stop.about != prior?.about { node.description = built?.description ?? stop.about }
                    if prior == nil || stop.minutes != prior?.minutes { node.nodeTime = built?.nodeTime ?? stop.minutes }
                    let placeChanged: Bool = prior == nil || stop.latitude != prior?.latitude || stop.longitude != prior?.longitude
                    if placeChanged {
                        node.latitude = built?.latitude ?? ""
                        node.longitude = built?.longitude ?? ""
                    } else if stop.address != prior?.address {
                        // A new address without a newly picked place: the old position no longer belongs to it.
                        node.latitude = ""
                        node.longitude = ""
                    }
                    if prior == nil || stop.templateID != prior?.templateID { node.templateID = built?.templateID }
                    if prior == nil || stop.photoURL != prior?.photoURL { node.imgUrl = built?.imgUrl ?? (stop.photoURL ?? "") }
                    if let built { builtToFinal[built.id] = node.id }
                    nodes.append(node)
                } else if let built {
                    builtToFinal[built.id] = built.id
                    nodes.append(built)
                }
            }
            if row.blocks.isEmpty, was?.blocks.isEmpty == false {
                // Clearing the final block is an edit. The builder represents an empty flow with nil.
                chapter.blocks = nil
            } else if was == nil || row.blocks != was?.blocks, let flow = made?.blocks {
                // The page's story flow, its node blocks pointing at the kept stored nodes.
                chapter.blocks = flow.map { block in
                    var copy = block
                    if copy.kind == .node, let final = builtToFinal[copy.nodeID] { copy.nodeID = final }
                    return copy
                }
            } else if var blocks = chapter.blocks {
                let kept: Set<String> = Set(nodes.map(\.id))
                for node in chapter.nodes where !kept.contains(node.id) {
                    blocks.removeAll { ($0.kind == .node || $0.isNarrative) && $0.nodeID == node.id }
                }
                let present: Set<String> = Set(blocks.filter { $0.kind == .node }.map(\.nodeID))
                for node in nodes where !present.contains(node.id) { blocks.append(ProjectEditBlock(kind: .node, nodeID: node.id)) }
                // Stops moved in the stop list take their blocks with them; the text around them stays where it is.
                // Otherwise the stored flow keeps its own order.
                let ids: [String] = row.stops.map(\.id)
                let earlier: [String] = was?.stops.map(\.id) ?? []
                let unmoved: Bool = was != nil && ids == earlier.filter { ids.contains($0) } + ids.filter { !earlier.contains($0) }
                var byNode: [String: ProjectEditBlock] = [:]
                for block in blocks where block.kind == .node { byNode[block.nodeID] = block }
                let slots: [Int] = blocks.indices.filter { blocks[$0].kind == .node }
                let order: [ProjectEditBlock] = unmoved ? [] : nodes.compactMap { byNode[$0.id] }
                for (slot, position) in slots.enumerated() where slot < order.count { blocks[position] = order[slot] }
                chapter.blocks = blocks
            }
            chapter.nodes = nodes
            out.append(chapter)
        }
        return out
    }

    static func l18MergeTickets(page: [L18TopicTicket], loaded: [L18TopicTicket], baseline: [ProjectEditTicket],
                                fresh: [ProjectEditTicket]) -> [ProjectEditTicket] {
        var stored: [String: ProjectEditTicket] = [:]
        for ticket in baseline { stored[l18Key(ticket)] = ticket }
        var before: [String: L18TopicTicket] = [:]
        for ticket in loaded where !ticket.id.isEmpty { before[ticket.id] = ticket }
        var out: [ProjectEditTicket] = []
        for (index, row) in page.enumerated() {
            let made: ProjectEditTicket? = index < fresh.count ? fresh[index] : nil
            guard !row.id.isEmpty, var ticket = stored[row.id] else {
                if let made { out.append(made) }
                continue
            }
            let was: L18TopicTicket? = before[row.id]
            if was == nil || row.name != was?.name { ticket.name = made?.name ?? row.name }
            if was == nil || row.price != was?.price { ticket.price = made?.price ?? row.price }
            if was == nil || row.stock != was?.stock { ticket.totalStock = made?.totalStock ?? row.stock }
            if was == nil || row.saleStart != was?.saleStart { ticket.saleStartTime = made?.saleStartTime ?? row.saleStart }
            if was == nil || row.saleEnd != was?.saleEnd { ticket.saleEndTime = made?.saleEndTime ?? row.saleEnd }
            if was == nil || row.note != was?.note { ticket.description = made?.description ?? row.note }
            if was == nil || row.meetingPoint != was?.meetingPoint {
                var point = ProjectTicketMeetingPoint(ticket: ticket)
                point.name = row.meetingPoint.trimmingCharacters(in: .whitespacesAndNewlines)
                if let applied = try? point.applying(to: ticket) { ticket = applied } else { ticket.meetingPoint = point.name }
            }
            out.append(ticket)
        }
        return out
    }

    /// A stored row's key: its server id when it has one (stable across reads), else the editor's local id.
    static func l18Key(_ chapter: ProjectEditChapter) -> String { chapter.preserved["id"]?.integer.map { "s\($0)" } ?? chapter.id }
    static func l18Key(_ node: ProjectEditNode) -> String { node.localMetadata["id"]?.integer.map { "s\($0)" } ?? node.id }
    static func l18Key(_ ticket: ProjectEditTicket) -> String { ticket.localMetadata["id"]?.integer.map { "s\($0)" } ?? ticket.id }

    /// After a write, the stored rows are in the order they were sent: page row id → stored key, for rows whose list
    /// lengths agree (any doubt maps nothing, and the row stays new). `page` carries the keys `sent` was built with; a
    /// stop is found in `sent` by its key, a new one by its place among the new ones.
    static func l18Learn(page: L18TopicDraft, sent: ProjectEditDraft, stored: ProjectEditDraft) -> [String: String] {
        var map: [String: String] = [:]
        if page.chapters.count == stored.chapters.count, sent.chapters.count == stored.chapters.count {
            for (index, row) in page.chapters.enumerated() {
                let form: ProjectEditChapter = sent.chapters[index]
                let chapter: ProjectEditChapter = stored.chapters[index]
                if !row.id.isEmpty { map[l18ChapterRow(row.id)] = l18ChapterRow(l18Key(chapter)) }
                guard row.stops.count == chapter.nodes.count, form.nodes.count == chapter.nodes.count else { continue }
                let pageIDs: [String] = row.stops.map(\.id)
                let keys: Set<String> = Set(form.nodes.map { l18Key($0) })
                let unnamed: [String] = pageIDs.filter { !keys.contains($0) }
                let added: [ProjectEditNode] = form.nodes.filter { !pageIDs.contains(l18Key($0)) }
                guard unnamed.count == added.count else { continue }
                let new: [String: String] = Dictionary(zip(added.map(\.id), unnamed), uniquingKeysWith: { (first: String, _: String) in first })
                for (node, answer) in zip(l18SentNodes(form), chapter.nodes) {
                    let pageID: String = new[node.id] ?? l18Key(node)
                    if !pageID.isEmpty { map[pageID] = l18Key(answer) }
                }
            }
        }
        if page.tickets.count == stored.tickets.count {
            for (row, ticket) in zip(page.tickets, stored.tickets) where !row.id.isEmpty {
                map[l18TicketRow(row.id)] = l18TicketRow(l18Key(ticket))
            }
        }
        return map
    }

    static func l18Rekeyed(_ draft: L18TopicDraft, _ map: [String: String]) -> L18TopicDraft {
        guard !map.isEmpty else { return draft }
        var out = draft
        for index in out.chapters.indices {
            if let key = map[l18ChapterRow(out.chapters[index].id)] {
                out.chapters[index].id = String(key.dropFirst(l18ChapterRow("").count))
            }
            for voice in out.chapters[index].voices.indices {
                if let old = out.chapters[index].voices[voice].nodeId, let key = map["s\(old)"],
                   let id = L18StoryEditing.station(key) { out.chapters[index].voices[voice].nodeId = id }
            }
            for stop in out.chapters[index].stops.indices {
                if let key = map[out.chapters[index].stops[stop].id] { out.chapters[index].stops[stop].id = key }
            }
            for block in out.chapters[index].blocks.indices where out.chapters[index].blocks[block].kind == .node {
                if let key = map[out.chapters[index].blocks[block].stopID] { out.chapters[index].blocks[block].stopID = key }
            }
        }
        for index in out.tickets.indices {
            if let key = map[l18TicketRow(out.tickets[index].id)] {
                out.tickets[index].id = String(key.dropFirst(l18TicketRow("").count))
            }
        }
        return out
    }

    /// The page can show and send back everything in this stored route. View only when it holds:
    /// - a story block kind the page has no block for (mood, thought, voice, odd, reveal), a narrative
    ///   text tied to a stop, or a block naming a stop the chapter doesn't have;
    /// - a name over 30, a description over 200, a chapter title over 30 or a story over 500 characters;
    /// - a price with cents or a stock that isn't a whole number.
    static func l18Representable(_ draft: ProjectEditDraft) -> Bool {
        if draft.name.count > 30 || draft.description.count > 200 { return false }
        for ticket in draft.tickets {
            let price = ticket.price.trimmingCharacters(in: .whitespacesAndNewlines)
            if !price.isEmpty, Int(price) == nil { return false }
            let stock = ticket.totalStock.trimmingCharacters(in: .whitespacesAndNewlines)
            if !stock.isEmpty, Int(stock) == nil { return false }
        }
        for chapter in draft.chapters {
            if chapter.name.count > 30 || chapter.story.count > 500 { return false }
            var keys: [String: String] = [:]
            for node in chapter.nodes { keys[node.id] = l18Key(node) }
            for block in chapter.blocks ?? [] where l18StoryBlock(block, stopKeys: keys) == nil { return false }
        }
        return true
    }

    /// A stored route in the page's wire shape (the reverse of `l18Wire` / `L18TopicEditWire`): stops with their
    /// coordinates and template, the story flow with its forks, 序章 / 结局 and 集合地点. Rows carry their stored keys.
    static func l18Draft(from wire: ProjectEditDraft) -> L18TopicDraft {
        var chapters: [L18TopicChapter] = []
        for chapter in wire.chapters {
            var stops: [L18TopicStop] = []
            var stopKeys: [String: String] = [:]
            for node in chapter.nodes {
                let key = l18Key(node)
                stopKeys[node.id] = key
                stops.append(L18TopicStop(name: node.name, address: node.address, about: node.description, minutes: node.nodeTime,
                                          id: key, latitude: Double(node.latitude), longitude: Double(node.longitude),
                                          countryCode: nil, templateID: node.templateID,
                                          photoURL: node.imgUrl.isEmpty ? nil : node.imgUrl))
            }
            let blocks: [L18TopicStoryBlock] = (chapter.blocks ?? []).compactMap { l18StoryBlock($0, stopKeys: stopKeys) }
            let opening: Bool = chapter.preserved["opening"] == .bool(true)
            // 结局 is an object (`{fallback: true}`), as ProjectEditDetailForms reads it; a stored `false` is not an ending.
            let ending: Bool = chapter.preserved["ending"]?.object != nil && !opening
            chapters.append(L18TopicChapter(title: chapter.name, story: chapter.story, stops: stops,
                                            reward: ProjectEditChapterAuthoring.rewardText(in: chapter), blocks: blocks,
                                            opening: opening, ending: ending, id: l18Key(chapter)))
            let index = chapters.count - 1
            if chapter.preserved["atmospherePreset"]?.text != nil {
                chapters[index].atmosphere = ProjectChapterAtmosphere.selected(in: chapter)?.rawValue
            }
            if case .bool(let on)? = chapter.preserved["castOn"] { chapters[index].castOn = on }
            chapters[index].castIds = chapter.preserved["castIds"]?.array?.compactMap(\.text)
        }
        var tickets: [L18TopicTicket] = []
        for ticket in wire.tickets {
            tickets.append(L18TopicTicket(name: ticket.name, price: ticket.price, stock: ticket.totalStock,
                                          saleStart: ticket.saleStartTime, saleEnd: ticket.saleEndTime, note: ticket.description,
                                          meetingPoint: ticket.meetingPoint, id: l18Key(ticket)))
        }
        let gallery: [String] = wire.imgArr.split(separator: ",").map(String.init).filter { !$0.isEmpty }
        var draft = L18TopicDraft(name: wire.name, about: wire.description, categoryIDs: wire.categoryIDs,
                                  coverURL: wire.imgUrl.isEmpty ? nil : wire.imgUrl, freeExplore: wire.product == .freeExplore,
                                  start: wire.startDate, end: wire.endDate, recruitDeadline: wire.recruitDeadline,
                                  chapters: chapters, tickets: tickets, galleryURLs: gallery)
        draft.pass = wire.tickets.isEmpty && (wire.preserved["selfPlay"] == .number(1) || wire.preserved["selfPlay"] == .bool(true))
        draft.clubID = wire.clubID
        let look = ProjectEditCastClues.root(wire.preserved["look"])
        draft.storyStyle = look?["style"]?.text
        draft.storyPalette = look?["palette"]?.text
        l18ReadStorySettings(wire, into: &draft)
        return draft
    }

    /// One stored block in the page's shape; nil for a kind the page has no block for (`l18Representable` opens such a
    /// route view only).
    static func l18StoryBlock(_ block: ProjectEditBlock, stopKeys: [String: String]) -> L18TopicStoryBlock? {
        switch block.kind {
        case .text:
            return block.isNarrative ? nil : L18TopicStoryBlock(kind: .text, content: block.content)
        case .node:
            guard let key = stopKeys[block.nodeID] else { return nil }
            let required: Bool? = block.sourceFields?["locationRequired"].flatMap { $0 == .bool(false) ? false : ($0 == .bool(true) ? true : nil) }
            return L18TopicStoryBlock(kind: .node, stopID: key, locationRequired: required)
        case .image:
            return L18TopicStoryBlock(kind: .image, url: block.url)
        case .audio:
            return L18TopicStoryBlock(kind: .audio, url: block.url)
        case .branch:
            let options: [L18TopicStoryBlock.Option] = (block.sourceFields?["options"]?.array ?? []).compactMap { raw in
                guard let row = raw.object else { return nil }
                return L18TopicStoryBlock.Option(text: row["text"]?.text ?? "", to: row["to"]?.text ?? "continue")
            }
            return L18TopicStoryBlock(kind: .branch, content: block.content, options: options)
        case .line:
            var line = L18TopicStoryBlock(kind: .line, content: block.content, url: block.sourceFields?["audioUrl"]?.text ?? "",
                                          speaker: block.sourceFields?["speaker"]?.text ?? "")
            line.replies = block.sourceFields?["replies"]?.array?.compactMap(\.text) ?? []
            return line
        case .gallery, .dream:
            let album = block.kind == .dream
            var group = L18TopicStoryBlock(kind: album ? .dream : .gallery,
                                           content: block.sourceFields?[album ? "title" : "altText"]?.text ?? "")
            group.layout = block.sourceFields?["layout"]?.integer
            group.images = block.dreamImages.map { L18StoryPhoto(url: $0["url"]?.text ?? "", line: $0["line"]?.text ?? "") }
            guard !group.images.isEmpty, group.images.count <= (album ? 6 : group.layout ?? 0) else { return nil }
            return group
        case .divider:
            return L18TopicStoryBlock(kind: .divider)
        case .mood, .thought, .voice, .odd, .reveal:
            return nil
        }
    }

    static func l18Page(_ wire: ProjectEditDraft) -> Data? {
        guard let text = wire.preserved[l18PageKey]?.text else { return nil }
        return Data(base64Encoded: text)
    }

    static func l18PageSaved(_ wire: ProjectEditDraft) -> Bool { wire.preserved[l18PageSavedKey]?.text == "1" }

    /// A blank new-route envelope (only the active-draft pointer's placeholder) is not a draft to offer.
    static func l18IsBlank(_ wire: ProjectEditDraft) -> Bool {
        wire.preserved[l18PageKey] == nil && wire.name.isEmpty && wire.description.isEmpty && wire.chapters.isEmpty && wire.tickets.isEmpty
    }

    static func l18Labels(_ issues: [ProjectEditIssue]) -> [String] {
        var labels: [String] = []
        for issue in issues {
            let label: String = l18Text(issue.key) ?? issue.id
            if !labels.contains(label) { labels.append(label) }
        }
        return labels
    }

    /// `api/template/topic-template/place-country` through the project editor's write grant (`.projectWrite`).
    /// Only a topic created by this very send skips CN (the server has no country yet). Every topic that already
    /// existed gets its code, so a route sent once with US places can go back to China.
    static func l18SendsCountry(_ code: String?, justCreated: Bool) -> Bool {
        TopicPlaceCountry.shouldSend(code, newRoute: justCreated)
    }

    /// `placeTimezone`: the zone of the route's first stop with a picked place; nil when that stop has none (no later
    /// stop stands in for it).
    static func l18RouteZone(_ draft: L18TopicDraft) -> String? {
        let first: L18TopicStop? = draft.chapters.flatMap(\.stops).first(where: { $0.latitude != nil && $0.longitude != nil })
        return TopicPlaceCountry.zone(first?.timeZone)
    }

    func l18SendCountry(_ code: String, timezone: String? = nil, topicID: Int, session: AppSession) async -> L18CountryOutcome {
        guard let api = session.regionalConfiguration?.apiConfiguration, let context = session.currentRuntimeDependencyContext,
              let configuration = session.composition.sessionDependencies(context).businessConfiguration, configuration.matches(context),
              let factory = BusinessRuntimeFactory(configuration: configuration, api: api, transport: session.runtimeHTTPTransport,
                                                   current: { [weak session] in session?.currentRuntimeDependencyContext }),
              factory.routes([.projectWrite]).contains(where: { $0.method == "POST" && $0.path == TopicPlaceCountry.path }),
              let token = session.token,
              let request = try? TopicPlaceCountry.request(baseURL: api.baseURL, topicID: topicID, code: code, timezone: timezone, token: token) else {
            return .rejected(nil)
        }
        do {
            let (data, status) = try await factory.client([.projectWrite]).send(request)
            switch TopicPlaceCountry.decode(data, status: status) {
            case .saved: return .saved
            case .unauthorized: return .unauthorized
            case .rejected(let message): return .rejected(message)
            case .unconfirmed: return .unconfirmed
            }
        } catch {
            return Self.l18IsNetwork(error) ? .network : .unconfirmed
        }
    }

    static func l18IsNetwork(_ error: Error) -> Bool {
        error is URLError || (error as NSError).domain == NSURLErrorDomain
    }

    /// One string of Resources/PublisherIdentityRegistration.xcstrings in `language`, whatever the app's language is.
    static func l18RegistrationText(_ key: String, language: String) -> String? {
        guard let path = Bundle.main.path(forResource: language, ofType: "lproj"), let bundle = Bundle(path: path) else { return nil }
        let text: String = bundle.localizedString(forKey: key, value: nil, table: "PublisherIdentityRegistration")
        return text == key || text.isEmpty ? nil : text
    }
}

// Only project the fields changed by the chapter sheet. Keep unrelated cast, clue and journey data.
extension L18PublishLive {
    static func l18ReadStorySettings(_ wire: ProjectEditDraft, into draft: inout L18TopicDraft) {
        if let root = ProjectEditCastClues.root(wire.preserved["castConfig"]) {
            draft.storyCastEnabled = root["enabled"] == .bool(true)
            draft.storyMembers = root["cast"]?.array?.compactMap { item in
                guard let row = item.object, let id = row["id"]?.text else { return nil }
                return L18StoryMember(id: id, name: row["name"]?.text ?? "", identity: row["identity"]?.text ?? "",
                                      color: row["color"]?.text ?? L18StoryEditing.colors[0])
            }
        }
        let story = ProjectEditCastClues.root(wire.preserved["journeyStory"])
        let stations = draft.chapters.map { $0.stops.compactMap { L18StoryEditing.station($0.id) } }
        let chapters = draft.chapters.map { L18StoryEditing.station($0.id) }
        for item in story?["corridorBeats"]?.array ?? [] {
            guard let row = item.object, let id = row["id"]?.text else { continue }
            let index = L18StoryEditing.owner(node: row["nodeId"]?.integer, chapter: row["chapterId"]?.integer,
                                              stations: stations, chapters: chapters)
            guard draft.chapters.indices.contains(index) else { continue }
            func number(_ key: String) -> Double? {
                guard case .number(let n)? = row[key] else { return nil }
                return NSDecimalNumber(decimal: n).doubleValue
            }
            var beat = L18StoryBeat(id: id)
            beat.nodeId = row["nodeId"]?.integer
            beat.triggerType = row["triggerType"]?.text ?? "LANDMARK"
            beat.phase = row["phase"]?.text
            beat.lat = number("lat")
            beat.lng = number("lng")
            beat.radiusM = number("radiusM") ?? (beat.triggerType == "PROGRESS" ? nil : 35)
            beat.dwellSec = number("dwellSec")
            beat.text = row["text"]?.text ?? ""
            beat.castId = row["castId"]?.text ?? ""
            beat.speaker = row["speaker"]?.text ?? ""
            beat.audioUrl = row["audioUrl"]?.text ?? ""
            if case .bool(let ai)? = row["aiVoice"] { beat.aiVoice = ai }
            draft.chapters[index].voices.append(beat)
        }
    }

    static func l18WriteStorySettings(_ draft: L18TopicDraft, into wire: inout ProjectEditDraft) -> Bool {
        typealias JSON = ProjectEditJSON
        func root(_ key: String) -> [String: JSON]? {
            let value = wire.preserved[key]
            if value == nil || value == .null || value == .string("") { return [:] }
            return ProjectEditCastClues.root(value)
        }
        if let members = draft.storyMembers {
            guard var config = root("castConfig"), members.count <= L18StoryEditing.maxCast else { return false }
            let old = config["cast"]?.array?.compactMap(\.object) ?? []
            config["enabled"] = .bool(draft.storyCastEnabled == true)
            if config["playerName"] == nil { config["playerName"] = .bool(true) }
            if config["playerIdentity"] == nil { config["playerIdentity"] = .bool(false) }
            if config["identities"] == nil { config["identities"] = .array([]) }
            config["cast"] = .array(members.map { member in
                var row = old.first { $0["id"]?.text == member.id } ?? [
                    "id": .string(member.id), "voice": .object(["mode": .string("none")]), "clues": .array([]),
                    "avatarUrl": .string(""), "gender": .string(""), "endingLines": .object([:])
                ]
                row["name"] = .string(member.name)
                row["identity"] = .string(member.identity)
                row["color"] = .string(member.color)
                return .object(row)
            })
            wire.preserved["castConfig"] = .object(config)
        }
        guard wire.product == .city else { return true }
        let beats = draft.chapters.flatMap(\.voices)
        guard var journey = root("journeyStory") else { return beats.isEmpty }
        let previous = journey["corridorBeats"]?.array ?? []
        if beats.isEmpty && previous.isEmpty { return true }
        guard beats.count <= L18StoryEditing.maxVoices, beats.allSatisfy({ $0.issues.isEmpty }),
              previous.allSatisfy({ $0.object?["id"]?.text != nil }), Set(beats.map(\.id)).count == beats.count else { return false }
        var rows = [JSON]()
        for beat in beats {
            var row = previous.first { $0.object?["id"]?.text == beat.id }?.object ?? [:]
            for key in ["nodeId", "phase", "lat", "lng", "radiusM", "dwellSec", "castId", "speaker", "audioUrl", "aiVoice"] {
                row[key] = nil
            }
            row["id"] = .string(beat.id)
            row["text"] = .string(beat.text.trimmingCharacters(in: .whitespacesAndNewlines))
            row["triggerType"] = .string(beat.triggerType)
            if let node = beat.nodeId { row["nodeId"] = .number(Decimal(node)) }
            if let phase = beat.phase { row["phase"] = .string(phase) }
            if let lat = beat.lat, let lng = beat.lng { row["lat"] = .number(Decimal(lat)); row["lng"] = .number(Decimal(lng)) }
            if let radius = beat.radiusM { row["radiusM"] = .number(Decimal(radius)) }
            if let dwell = beat.dwellSec, dwell > 0 { row["dwellSec"] = .number(Decimal(dwell)) }
            if !beat.castId.isEmpty { row["castId"] = .string(beat.castId) }
            if !beat.speaker.isEmpty, !beat.castId.hasPrefix("c_") { row["speaker"] = .string(beat.speaker) }
            if !beat.audioUrl.isEmpty {
                row["audioUrl"] = .string(beat.audioUrl)
                if let ai = beat.aiVoice { row["aiVoice"] = .bool(ai) }
            }
            rows.append(.object(row))
        }
        journey["corridorBeats"] = rows.isEmpty ? nil : .array(rows)
        journey["schemaVersion"] = .number(1)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(journey), data.count <= 32 * 1024 else { return false }
        wire.preserved["journeyStory"] = .string(journey.count == 1 ? "" : String(decoding: data, as: UTF8.self))
        return true
    }
}

// Render the current draft with the same chapter surfaces as ChapterStoryView.
// This host has no play service, answer state, navigation or completion writer.
extension L18PublishLive: L18StoryPreviewProviding {
    private func storyPrompt(_ id: Int) async -> L18StoryPrompt? {
        guard let account = l18AccountKey, let session = l18Session, session.isSignedIn, id > 0, let client = session.playerCapabilityClient(),
              let detail = try? await TemplateAdoptionService(client: client).authorDetail(templateID: id, myScope: "my"),
              let bytes = try? JSONEncoder().encode(detail),
              let fields = try? JSONDecoder().decode([String: TemplateAuthoringJSON].self, from: bytes),
              account == l18AccountKey, !Task.isCancelled else { return nil }
        return L18StoryPrompt(id: id, fields: fields)
    }

    func storyTemplateRequiresPlace(_ id: Int) async -> Bool? {
        await storyPrompt(id)?.requiresPlace
    }

    func storyStation(_ key: String, topicID: Int?) -> Int? {
        guard let session = l18Session, let topicID else { return L18StoryEditing.station(key) }
        return L18StoryEditing.station(l18Rows(topicID: topicID, session: session)[key] ?? key)
    }

    func storyPreview(_ chapter: L18TopicChapter, members: [L18StoryMember], number: Int,
                      total: Int, style: String, palette: String) -> AnyView {
        let owner = l18AccountKey
        return AnyView(L18ChapterReader(chapter: chapter, members: members, number: number, total: total,
                                 prompt: { [weak self] id in
                                     guard let self, let owner, owner == self.l18AccountKey else { return nil }
                                     return await self.storyPrompt(id)
                                 }, look: CYThemeLook(style: style, palette: palette),
                                 approvedHosts: l18Session?.playKitArtworkHosts ?? [],
                                 mediaScope: l18Session?.platformConsumers.scope ?? UUID(),
                                 makeAudio: l18Session?.platformConsumers.audioFactory))
    }
}

@MainActor private struct L18ChapterReader: View {
    let chapter: L18TopicChapter
    let members: [L18StoryMember]
    let number: Int
    let total: Int
    let prompt: @MainActor (Int) async -> L18StoryPrompt?
    let look: CYThemeLook?
    let approvedHosts: Set<String>
    let mediaScope: UUID
    let makeAudio: (@MainActor () -> PlatformAudioPlayback)?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected: String?
    @State private var request = 0
    @State private var through = -1
    @State private var finishedAt: Int?
    @State private var game: Game?
    private struct Game: Identifiable {
        let id: Int
        let template: Int
        let title: String
    }

    private func voices(_ block: L18TopicStoryBlock, index: Int) -> [L18StoryBeat] {
        guard block.kind == .node, let station = L18StoryEditing.station(block.stopID) else { return [] }
        return chapter.voices.filter { $0.nodeId == station && ($0.phase != "after" || through >= index) }
    }

    private var visible: [L18TopicStoryBlock] {
        let count = L18StoryEditing.visibleCount(chapter.blocks.map(\.kind.rawValue), through: through)
        return Array(chapter.blocks.prefix(finishedAt.map { $0 + 1 } ?? count))
    }

    var body: some View {
        let blocks = visible
        let loose = chapter.voices.filter { $0.nodeId == nil }
        let narration = loose + blocks.enumerated().flatMap { voices($0.element, index: $0.offset) }
        let paths = blocks.filter { $0.kind == .audio || $0.kind == .line }.map(\.url) + narration.map(\.audioUrl)
        let clips = paths.filter { !$0.isEmpty }
        return ZStack {
            CYGameplayLookGround(look: look)
            CYStoryAtmosphereBackground(look: look, scene: .city, reduceMotion: reduceMotion).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: CYSpacing.lg) {
                    NR2ChapterOpener(number: number, total: total, title: chapter.title, opening: nil)
                    ForEach(loose) { voice($0) }
                    ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
                        row(block, index: index)
                    }
                    if finishedAt != nil || blocks.count == chapter.blocks.count && !chapter.blocks.indices.contains(where: {
                        $0 > through && [.node, .branch].contains(chapter.blocks[$0].kind)
                    }) {
                        NR2ChapterFooter(closing: nil, done: blocks.filter { $0.kind == .node }.count, total: chapter.stops.count, nextTitle: nil,
                                         number: number, title: chapter.title, reward: chapter.reward.isEmpty ? nil : chapter.reward,
                                         onContinue: { dismiss() })
                    }
                }
                .padding(CYSpacing.lg)
            }
            .safeAreaInset(edge: .bottom) {
                if !clips.isEmpty {
                    NR2MiniAudioPlayer(title: chapter.title, urls: clips, selected: selected, scope: mediaScope,
                                       makeAudio: makeAudio, select: { selected = $0 }, playRequest: request)
                }
            }
        }
        .cyThemeLook(look)
        .fullScreenCover(item: $game) { current in
            L18StoryGame(title: current.title, template: current.template, load: prompt,
                         approvedHosts: approvedHosts, mediaScope: mediaScope, makeAudio: makeAudio, close: { game = nil }) {
                through = current.id
                game = nil
            }
            .cyThemeLook(look)
        }
    }

    @ViewBuilder private func voice(_ beat: L18StoryBeat) -> some View {
        let speaker = members.first { $0.id == beat.castId }?.name ?? beat.speaker
        NR2VoiceText(speaker: speaker, text: beat.text, color: NR2VoiceText.color(for: speaker))
        if !beat.audioUrl.isEmpty { audio(beat.audioUrl) }
    }

    @ViewBuilder private func row(_ block: L18TopicStoryBlock, index: Int) -> some View {
        switch block.kind {
        case .text:
            NR2NarrationText(text: block.content, storyFont: look?.storyFont)
        case .line:
            let name = members.first { $0.id == block.speaker }?.name
            NR2RoleLineRow(name: name ?? (block.speaker == "player" ? String(localized: "玩家") : nil),
                           text: block.content, member: nil, storyFont: look?.storyFont)
            if !block.url.isEmpty { audio(block.url) }
            ForEach(block.replies.indices, id: \.self) { i in Text(block.replies[i]).cyStoryCard() }
        case .divider:
            CYStoryGlowDivider()
        case .node:
            if let stop = chapter.stops.first(where: { $0.id == block.stopID }) {
                let beats = voices(block, index: index)
                ForEach(beats.filter { $0.phase == "enroute" || $0.phase == "approach" }) { voice($0) }
                if block.locationRequired != false {
                    PlayHUDNextStopCard(stop: PlayHUDNextStop(name: stop.name, distanceText: nil, arrowDegrees: nil,
                                                             elapsedText: nil, clues: nil))
                }
                if !stop.about.isEmpty { NR2NarrationText(text: stop.about, storyFont: look?.storyFont) }
                ForEach(beats.filter { $0.phase != "enroute" && $0.phase != "approach" && $0.phase != "after" }) { voice($0) }
                if index > through {
                    if let template = stop.templateID, template > 0 {
                        Button { game = Game(id: index, template: template, title: stop.name) } label: {
                            Label(stop.name, systemImage: "play.circle")
                        }.frame(minHeight: 44)
                    } else { Button("继续") { through = index }.frame(minHeight: 44) }
                }
                ForEach(beats.filter { $0.phase == "after" }) { voice($0) }
            }
        case .branch:
            NR2NarrationText(text: block.content, storyFont: look?.storyFont)
            ForEach(block.options.indices, id: \.self) { i in
                Button {
                    through = index
                    // Only the current chapter is in this preview. Never reveal its skipped tail.
                    if block.options[i].to != "continue" { finishedAt = index }
                } label: { ChoiceBranchRow(label: block.options[i].text) }
                .disabled(index <= through)
            }
        case .audio:
            audio(block.url)
        case .image:
            photo(block.url)
        case .dream:
            if !block.content.isEmpty { Text(block.content).font(.headline) }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: CYSpacing.md) {
                    ForEach(block.images.indices, id: \.self) { i in
                        VStack(alignment: .leading) {
                            photo(block.images[i].url).frame(width: 200, height: 150)
                            if !block.images[i].line.isEmpty { Text(block.images[i].line).font(.footnote).cyStoryMute() }
                        }.frame(width: 200, alignment: .leading)
                    }
                }
            }
        case .gallery:
            if !block.content.isEmpty { NR2NarrationText(text: block.content, storyFont: look?.storyFont) }
            let columns = block.layout == 4 ? 2 : min(3, max(1, block.layout ?? 1))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: columns)) {
                ForEach(block.images.indices, id: \.self) { i in
                    VStack {
                        photo(block.images[i].url)
                        if !block.images[i].line.isEmpty { Text(block.images[i].line).cyStoryMute() }
                    }
                }
            }
        }
    }

    private func photo(_ path: String) -> some View {
        CYAsyncImage(url: QuestifyCardArtwork.safeURL(path)) { phase in
            if let image = phase.image { image.resizable().scaledToFit() }
            else { Image(systemName: "photo") }
        }
    }

    private func audio(_ url: String) -> some View {
        Button { selected = url; request += 1 } label: {
            Label("chapterStory.playAudio", systemImage: "play.circle")
        }.disabled(url.isEmpty)
    }
}

/// Only the owner's author-myinfo response reaches this value. No run/session, uploads or live writes.
struct L18Rehearsal {
    static let priority = [
        "profile", "photoCheck", "note", "typeIn", "qa", "hangman", "branch", "estimate", "pricePair",
        "sort", "match", "classify", "barter", "mixer", "casebook", "testimony", "streetSeq", "hiddenObject",
        "predict", "reaction", "ballShake", "quietHold", "compass", "shout", "stopwatch", "countdown", "steps",
        "coinFlip", "diceRoll", "random", "bingo", "blindTaste", "dailySign", "check", "scan", "album"
    ]
    let queue: [String]
    private let projected: [String: PlayWireValue]
    private let suspects: [String: TemplateAuthoringJSON]?

    init(_ config: [String: TemplateAuthoringJSON]) {
        suspects = config["accusation"]?.object
        let enabled = Self.priority.filter { key in
            guard let row = config[key]?.object, row["enabled"]?.bool == true else { return false }
            return key != "album" || row["images"]?.array?.isEmpty == false
        }
        let sequence = ["qa", "sort", "match", "classify"]
        let accusation = enabled.first == "qa" && config["accusation"]?.object?["enabled"]?.bool == true
            && config["qa"]?.object?["mode"]?.string == "PICK"
        queue = !accusation && sequence.contains(enabled.first ?? "") ? enabled.filter(sequence.contains) : Array(enabled.prefix(1))
        var rows: [String: PlayWireValue] = [:]
        for key in queue {
            guard let raw = config[key], let bytes = try? JSONEncoder().encode(raw) else { continue }
            rows[key] = try? JSONDecoder().decode(PlayWireValue.self, from: bytes)
        }
        projected = rows
    }

    func fields(_ key: String) -> PlayWireValue { projected[key] ?? .null }

    private static func mixed(_ pool: [String]) -> PlayWireValue {
        func rank(_ i: Int) -> Int { (Int(pool[i].unicodeScalars.first?.value ?? 0) * 31 + i * 17) % 101 }
        return .array(pool.indices.sorted { rank($0) < rank($1) }.map { .string(pool[$0]) })
    }

    var accusation: PlayKitAccusationProjection? {
        let qa = fields("qa")
        guard qa["mode"].text == "PICK", let acc = suspects, acc["enabled"]?.bool == true else { return nil }
        let suspects = (qa["options"].array ?? []).compactMap { option -> PlayWireValue? in
            guard let id = option["id"].text else { return nil }
            let source = acc["suspects"]?.array?.first { $0.object?["id"]?.string == id }?.object
            let testimony = (source?["testimony"]?.array ?? []).compactMap { $0.object?["text"]?.string }
            return .object(["id": .string(id), "name": option["label"], "identity": .string(source?["identity"]?.string ?? ""),
                            "avatar": .string(source?["avatar"]?.string ?? ""),
                            "testimony": .array(testimony.map { .object(["text": .string($0)]) })])
        }
        guard !suspects.isEmpty else { return nil }
        let board = PlayWireValue.string(acc["corkboardImage"]?.string ?? "")
        return PlayKitAccusationProjection(accusation: .object(["suspects": .array(suspects), "corkboardImage": board]),
                                          qa: qa, clues: [])
    }

    static func target(_ tier: String?) -> Int { tier == "easy" ? 10 : tier == "hard" ? 16 : 13 }

    static func typed(_ value: String, in row: PlayWireValue, elapsedMS: Int) -> Bool {
        func normalize(_ s: String) -> String {
            let text = s.trimmingCharacters(in: .whitespacesAndNewlines)
            return row["caseSensitive"].bool == true ? text : text.lowercased()
        }
        let seconds = row["seconds"].double ?? 0
        guard let target = row["target"].text else { return false }
        return elapsedMS >= 0 && Double(elapsedMS) <= seconds * 1000 && normalize(value) == normalize(target)
    }

    /// Project only public controls into player components. Never forward author answers or status.
    func segment(_ key: String) -> PlayWireValue {
        let row = fields(key)
        func pick(_ value: PlayWireValue, _ keys: [String]) -> [String: PlayWireValue] {
            (value.object ?? [:]).filter { keys.contains($0.key) }
        }
        func rows(_ name: String, _ keys: [String], rotate: Bool = false, owned: Bool = false) -> PlayWireValue {
            var list = row[name].array ?? []
            if name == "right" { list += row["extra"].array ?? [] }
            if name == "statements" { list.removeAll { $0["hidden"].bool == true } }
            let prefix = ["items": key == "barter" ? "it" : "i", "left": "l", "right": "r", "bins": "b",
                          "hotspots": "t", "offers": "offer", "goals": "goal", "tracks": "track"][name] ?? name
            var values = list.enumerated().map { index, item -> PlayWireValue in
                var value = pick(item, keys)
                if value["id"]?.text?.isEmpty != false { value["id"] = .string(prefix + String(index)) }
                if owned { value["owned"] = .bool(true) }
                return .object(value)
            }
            if rotate && values.count > 1 { let first = values.removeFirst(); values.append(first) }
            return .array(values)
        }
        var out = pick(row, ["title", "prompt", "kicker", "maxTries"])
        out["attempts"] = .integer(0)
        switch key {
        case "qa":
            let pool = row["letterPool"]
            guard !["SHOT", "PICK"].contains(row["mode"].text ?? ""), pool["enabled"].bool == true else { break }
            let chars = (pool["chars"].array ?? []).compactMap { $0.text?.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            let first = (row["answerText"].text ?? "").components(separatedBy: CharacterSet(charactersIn: "、,，;；"))
                .first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ?? ""
            let count = first.unicodeScalars.filter { CharacterSet.letters.contains($0) || CharacterSet.decimalDigits.contains($0) }.count
            let supplied = pool["answerLength"].integer ?? 0
            let length = supplied > 0 ? supplied : count
            guard length > 0, length <= chars.count, chars.count <= PlayQuestionLetterPool.maximumCharacters else { break }
            out["letterPool"] = .object(["chars": Self.mixed(chars), "answerLength": .integer(Int64(length))])
        case "hiddenObject":
            out["targets"] = rows("hotspots", ["id", "label"])
            out["imageUrl"] = row["imageUrl"]
        case "sort", "match", "classify":
            let names = key == "sort" ? ["items"] : key == "match" ? ["left", "right"] : ["items", "bins"]
            for name in names { out[name] = rows(name, ["id", "label", "img"], rotate: key == "sort" || name == "right") }
            out["maxAttempts"] = row["maxAttempts"]
        case "hangman":
            let answer = Array((row["answer"].text ?? "").unicodeScalars)
            let format = row["format"].array ?? []
            out["title"] = .string(row["prompt"].text ?? row["title"].text ?? row["question"].text ?? "")
            out["slots"] = .array(answer.enumerated().map { i, ch in
                let given = format.count == answer.count ? format[i].text ?? "" : ""
                let letter = CharacterSet.letters.contains(ch) || CharacterSet.decimalDigits.contains(ch)
                let kind = !letter ? "SEPARATOR" : given.isEmpty || given == "_" ? "BLANK" : "PREFILLED"
                return .object(["i": .integer(Int64(i)), "kind": .string(kind), "ch": .string(kind == "BLANK" ? "" : String(ch))])
            })
            if row["inputMode"].text == "pool" {
                let pool = (row["pool"].array ?? []).compactMap { $0.text?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
                if !pool.isEmpty {
                    out["inputMode"] = .string("pool")
                    out["pool"] = Self.mixed(pool)
                }
            }
        case "barter":
            out["items"] = rows("items", ["id", "name", "icon"])
            out["offers"] = rows("offers", ["id", "key", "give", "get"])
            out["goals"] = rows("goals", ["id", "label", "keep", "need"])
            out["start"] = row["start"]
        case "mixer":
            out["tracks"] = rows("tracks", ["id", "label", "muted"])
            for name in ["audioBefore", "audioAfter", "captionBefore", "captionAfter"] { out[name] = row[name] }
        case "casebook":
            out["chips"] = rows("chips", ["id", "label", "kind"], owned: true)
            out["panels"] = rows("panels", ["id", "text", "blanks"])
        case "testimony":
            out["statements"] = rows("statements", ["id", "text"])
            out["evidence"] = rows("evidence", ["id", "label"], owned: true)
            out["speaker"] = row["speaker"]
            out["credibility"] = .int(row["credibility"].integer ?? 3)
            out["credibilityMax"] = out["credibility"]
        case "streetSeq":
            let variant = row["variants"].array?.first ?? .null
            out["length"] = .integer(Int64(variant["answer"].array?.count ?? 0))
            out["pictogram"] = variant["pictogram"]
            out["sensorFallback"] = .string("tap")
            for name in ["mode", "icons", "directions"] { out[name] = row[name] }
        case "reaction":
            out["rounds"] = .int(row["rounds"].integer ?? 3)
            out["goalMs"] = .int(row["goalMs"].integer ?? 320)
        case "countdown":
            out["seconds"] = row["seconds"].double == nil ? .int(90) : row["seconds"]
            out["doneText"] = row["doneText"]
        case "stopwatch":
            out["targetSeconds"] = row["targetSeconds"].double == nil ? .int(10) : row["targetSeconds"]
            out["toleranceMs"] = .int(row["toleranceMs"].integer ?? 300)
            out["tries"] = .int(row["tries"].integer ?? 0)
        case "typeIn":
            out["seconds"] = row["seconds"].double == nil ? .int(0) : row["seconds"]
            for name in ["tries", "caseSensitive", "target", "terminalSkin"] { out[name] = row[name] }
        default: break
        }
        return .object(out)
    }
}

/// Owned template detail, kept only for the lifetime of this rehearsal.
struct L18StoryPrompt {
    let title: String
    let method: TemplateAuthoringMethod
    let question: String
    let image: String
    let audio: String
    let options: [String]
    let typeIn: Bool
    let rehearsal: L18Rehearsal
    let chance: PlayKitScreenKind?
    private let display: [String: PlayWireValue]

    var requiresPlace: Bool { method == .scan || method == .gps }

    init?(id: Int, fields: [String: TemplateAuthoringJSON]) {
        guard id > 0, fields["id"]?.integer == id, let advanced = fields["advancedConfigJson"],
              let code = fields["validationMethod"]?.integer, let method = TemplateAuthoringMethod(rawValue: code) else { return nil }
        let config: [String: TemplateAuthoringJSON]
        if let raw = advanced.string, !raw.isEmpty {
            guard let value = try? JSONDecoder().decode([String: TemplateAuthoringJSON].self, from: Data(raw.utf8)) else { return nil }
            config = value
        } else { config = advanced.object ?? [:] }
        rehearsal = L18Rehearsal(config)
        self.method = method
        title = fields["title"]?.string ?? ""
        let qa = config["qa"]?.object ?? [:]
        if qa["enabled"]?.bool == true {
            question = [qa["title"]?.string, qa["lead"]?.string].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n")
            image = qa["imageUrl"]?.string ?? ""
            audio = qa["audioUrl"]?.string ?? ""
            options = qa["mode"]?.string == "PICK" ? (qa["options"]?.array ?? []).compactMap { $0.object?["label"]?.string } : []
            typeIn = !["PICK", "SHOT"].contains(qa["mode"]?.string ?? "TYPE")
        } else {
            question = fields["questionName"]?.string ?? fields["question"]?.string ?? ""
            image = fields["questionImg"]?.string ?? ""
            audio = fields["questionAudio"]?.string ?? ""
            options = ["A", "B", "C", "D"].compactMap {
                fields["options"]?.object?[$0]?.string ?? fields["question" + $0]?.string
            }.filter { !$0.isEmpty }
            typeIn = method == .text
        }
        if let coin = config["coinFlip"]?.object, coin["enabled"]?.bool == true {
            chance = .coinFlip
            var row: [String: PlayWireValue] = ["kicker": .string(coin["kicker"]?.string ?? "")]
            for face in ["heads", "tails"] {
                row[face] = .object(["label": .string(coin[face]?.object?["label"]?.string ?? ""),
                                     "action": .string(coin[face]?.object?["action"]?.string ?? "")])
            }
            display = row
        } else if let dice = config["diceRoll"]?.object, dice["enabled"]?.bool == true {
            chance = .diceRoll
            display = [
                "kicker": .string(dice["kicker"]?.string ?? ""), "mode": .string(dice["mode"]?.string ?? "d6"),
                "dc": .integer(Int64(dice["dc"]?.integer ?? 10)), "modifier": .integer(Int64(dice["modifier"]?.integer ?? 0)),
                "rollMode": .string(dice["rollMode"]?.string ?? "normal"), "diceCount": .integer(dice["diceCount"]?.integer == 2 ? 2 : 1),
                "faces": .array((dice["faces"]?.array ?? []).prefix(6).map { .string($0.string ?? "") })
            ]
        } else { chance = nil; display = [:] }
    }

    func segment(confirmed: Bool) -> PlayWireValue {
        var row = display
        if confirmed && chance == .coinFlip { row["side"] = .string("HEADS") }
        if confirmed && chance == .diceRoll {
            if row["mode"]?.text == "d20" {
                guard let roll = L18StoryEditing.previewRoll(mode: row["rollMode"]?.text ?? "normal",
                                                            modifier: row["modifier"]?.integer ?? 0, dc: row["dc"]?.integer ?? 10,
                                                            confirmed: confirmed) else { return .object(row) }
                row["pips"] = .array(roll.values.map { .integer(Int64($0)) })
                row["kept"] = .integer(Int64(roll.kept))
                row["total"] = .integer(Int64(roll.total))
                row["success"] = .bool(roll.success)
            } else {
                let two = row["diceCount"]?.integer == 2
                row["pips"] = .array(two ? [.integer(5), .integer(4)] : [.integer(5)])
                row["sum"] = .integer(two ? 9 : 5)
            }
            row["rolled"] = .bool(true)
        }
        return .object(row)
    }
}

@MainActor private struct L18StoryGame: View {
    let title: String
    let template: Int
    let load: @MainActor (Int) async -> L18StoryPrompt?
    let approvedHosts: Set<String>
    let mediaScope: UUID
    let makeAudio: (@MainActor () -> PlatformAudioPlayback)?
    let close: () -> Void
    let advance: () -> Void
    @State private var prompt: L18StoryPrompt?
    @State private var failed = false
    @State private var selected: Int?
    @State private var entry = ""
    @State private var confirmed = false
    @State private var index = 0

    var body: some View {
        ZStack {
            if let prompt, prompt.rehearsal.queue.indices.contains(index),
               !["coinFlip", "diceRoll"].contains(prompt.rehearsal.queue[index]) {
                L18StoryRehearsal(prompt: prompt, key: prompt.rehearsal.queue[index], approvedHosts: approvedHosts, mediaScope: mediaScope,
                                  makeAudio: makeAudio, close: close) {
                    if index + 1 < prompt.rehearsal.queue.count { index += 1 }
                    else { advance() }
                }.id(index)
            } else { ordinary }
        }.task(id: template) { await fetch() }
    }

    private var ordinary: some View {
        NativeGameShell(title: Text(verbatim: prompt?.title ?? title), wrapsInNavigationStack: true, close: close,
                        submit: action, identifier: "story.preview.game", resultPresented: .constant(false)) {
            if let prompt {
                if let kind = prompt.chance {
                    let segment = prompt.segment(confirmed: confirmed)
                    let context = GamesBKitContext(kind: kind, segment: segment, projection: .init(kind: kind, segment: segment),
                                                  enabled: false, busy: false, approvedHosts: approvedHosts, selection: .constant([]),
                                                  text: .constant(""), markDirty: {}, prepare: { _, _, _ in })
                    if kind == .coinFlip { ChanceCoinFlipKit(context: context) }
                    else { ChanceDiceRollKit(context: context) }
                } else {
                    Section {
                        if !prompt.image.isEmpty {
                            CYAsyncImage(url: QuestifyCardArtwork.safeURL(prompt.image)) { phase in
                                if let image = phase.image { image.resizable().scaledToFit() }
                            }
                        }
                        if !prompt.audio.isEmpty { PlatformAudioHost(rawURL: prompt.audio, scope: mediaScope, makeModel: makeAudio) }
                        if !prompt.question.isEmpty { Text(verbatim: prompt.question) }
                        ForEach(prompt.options.indices, id: \.self) { i in
                            CYChoiceRow(label: prompt.options[i], selected: selected == i, enabled: !confirmed) { selected = i }
                        }
                        if prompt.typeIn && prompt.options.isEmpty {
                            TextField("输入答案", text: $entry).disabled(confirmed)
                        }
                    }
                }
            } else if failed {
                Button("重新加载") { Task { await fetch() } }
            } else { ProgressView() }
        } outcome: { EmptyView() }
    }

    private func fetch() async {
        failed = false
        prompt = await load(template)
        failed = prompt == nil
    }

    private var action: NativeGameSubmit? {
        guard let prompt else { return failed ? NativeGameSubmit(title: Text("继续"), enabled: true, identifier: "story.preview.next", action: advance) : nil }
        let ready = prompt.chance != nil || (prompt.options.isEmpty ? !prompt.typeIn || !entry.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty : selected != nil)
        let next = confirmed || (prompt.chance == nil && prompt.options.isEmpty && !prompt.typeIn)
        return NativeGameSubmit(title: next ? Text("继续") : Text("确认"), enabled: ready, identifier: "story.preview.confirm") {
            if next { advance() } else { confirmed = true }
        }
    }
}

@MainActor private struct L18StoryRehearsal: View {
    let prompt: L18StoryPrompt
    let key: String
    let approvedHosts: Set<String>
    let mediaScope: UUID
    let makeAudio: (@MainActor () -> PlatformAudioPlayback)?
    let close: () -> Void
    let advance: () -> Void

    @State private var child: NativeGameSubmit?
    @State private var confirmed = false
    @State private var selected: Set<String> = []
    @State private var input = ""
    @State private var answers: [String: String] = [:]
    @State private var photo: PhotosPickerItem?
    @State private var image: Image?
    @State private var roll: Int?
    @State private var attempts = 0
    @State private var nextStep: String?
    @State private var feedback = ""
    @State private var point: CGPoint?
    @State private var sample = 0.0
    @State private var retry = 0
    @Environment(\.scenePhase) private var scene

    private var row: PlayWireValue { prompt.rehearsal.fields(key) }
    private var segment: PlayWireValue { prompt.rehearsal.segment(key) }
    private var kind: PlayKitScreenKind? { PlayKitScreenKind(rawValue: key) }
    private var step: PlayWireValue {
        let steps = row["steps"].array ?? []
        return steps.first { $0["id"].text == (nextStep ?? row["startStepId"].text) } ?? steps.first ?? .null
    }
    private var timed: Bool { ["typeIn", "reaction", "stopwatch", "countdown"].contains(key) }
    private var letterPool: Bool { key == "qa" && (try? PlayQuestionLetterPool(question: segment)) != nil }
    private var ownAction: Bool {
        letterPool || ["hangman", "sort", "match", "classify", "casebook", "testimony", "streetSeq"].contains(key)
    }
    var body: some View {
        Group {
            if timed, let kind {
                NativeGameTimedKit(kind: kind, segment: segment, enabled: !confirmed, active: scene == .active,
                    onDirty: {}, requestReview: review, publish: { child = $0 },
                    container: { rows in AnyView(shell(rows)) }).id(retry)
            } else { shell(controls) }
        }
        .privacySensitive()
        .task(id: photo) {
            image = nil
            guard let photo, let data = try? await photo.loadTransferable(type: Data.self), !Task.isCancelled,
                  let source = UIImage(data: data), let thumbnail = await source.byPreparingThumbnail(ofSize: CGSize(width: 1280, height: 1280)),
                  !Task.isCancelled else { return }
            image = Image(uiImage: thumbnail)
        }
    }

    private func shell<Content: View>(_ content: Content) -> some View {
        NativeGameShell(title: Text(verbatim: prompt.title), wrapsInNavigationStack: true, close: close,
                        submit: action, identifier: "story.preview." + key, resultPresented: .constant(false)) {
            Section {
                if let title = row["title"].text, !title.isEmpty, title != prompt.title { Text(verbatim: title).font(.headline) }
                if let text = row["prompt"].text ?? row["lead"].text, !text.isEmpty { Text(verbatim: text) }
                content.disabled(confirmed)
                if !feedback.isEmpty { Text(verbatim: feedback).font(.body.weight(.medium)) }
            }
        } outcome: { EmptyView() }
    }

    private func review(_ action: String, _ payload: [String: PlayWireValue], _ completion: @escaping () -> Void) {
        guard !confirmed, scene == .active else { return }
        completion()
        if action == "START_CHALLENGE" { feedback = ""; return }
        if action == "SUBMIT_TYPE_IN" {
            attempts += 1
            let passed = L18Rehearsal.typed(payload["text"]?.text ?? "", in: row, elapsedMS: payload["elapsedMs"]?.integer ?? -1)
            feedback = passed ? "挑战完成" : "未通过"
            let limit = row["tries"].integer ?? 0
            if !passed && (limit <= 0 || attempts < limit) { child = nil; retry += 1; return }
        }
        confirmed = true
    }

    private var action: NativeGameSubmit? {
        if confirmed {
            return NativeGameSubmit(title: Text("继续"), enabled: true, identifier: "story.preview.next", action: advance)
        }
        if ownAction { return nil }
        if timed || key == "barter" || key == "mixer" || (key == "qa" && prompt.rehearsal.accusation != nil) { return child }
        let label = key == "check" && roll == nil ? "掷骰" : key == "random" ? "翻开一张" : "确认"
        return NativeGameSubmit(title: Text(verbatim: label), enabled: ready, identifier: "story.preview.confirm", action: confirm)
    }

    private var ready: Bool {
        switch key {
        case "profile":
            if row["avatar"]["enabled"].bool == true && row["avatar"]["required"].bool == true && image == nil { return false }
            return (row["questions"].array ?? []).allSatisfy { q in
                let value = (answers[q["key"].text ?? ""] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !value.isEmpty else { return false }
                if q["kind"].text == "pick" { return (q["options"].array ?? []).contains { $0["key"].text == value } }
                let limit = q["maxLength"].integer ?? 12
                return value.utf16.count <= (limit == 0 ? 12 : limit)
            }
        case "qa":
            if row["mode"].text == "SHOT" { return image != nil }
            return row["mode"].text == "PICK" ? !selected.isEmpty : !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case "branch": return (step["options"].array ?? []).isEmpty || !selected.isEmpty
        case "estimate":
            guard let number = Double(input), number.isFinite else { return false }
            return number >= (row["min"].double ?? 0) && number <= (row["max"].double ?? 1000)
        case "note": return !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && input.utf16.count <= (row["maxLength"].integer ?? 40)
        case "dailySign": return input.utf16.count <= 40
        case "predict", "blindTaste", "pricePair": return !selected.isEmpty
        case "photoCheck": return image != nil
        case "hiddenObject": return point != nil
        default: return true
        }
    }

    private func confirm() {
        guard ready, !confirmed else { return }
        switch key {
        case "check":
            guard let roll else { self.roll = Int.random(in: 1...20); return }
            feedback = row[roll >= L18Rehearsal.target(row["tier"].text) ? "successText" : "failText"].text ?? ""
        case "branch":
            if let option = step["options"].array?.first(where: { selected.contains($0["id"].text ?? "") }) {
                feedback = option["feedback"].text ?? ""
                if let next = option["nextStepId"].text, row["steps"].array?.contains(where: { $0["id"].text == next }) == true {
                    selected = []; nextStep = next
                    if step["terminal"].bool != true { return }
                }
            }
        case "profile":
            for q in row["questions"].array ?? [] {
                let change = q["override"].object == nil ? q["kaccha"] : q["override"]
                guard q["override"].object != nil || change["enabled"].bool == true,
                      let key = q["key"].text, let value = change["option"].text, answers[key] != value else { continue }
                answers[key] = value
                feedback = change["voice"].text ?? ""
            }
        case "hiddenObject":
            // 试玩只演玩家点选。坐标和命中结果由正式游玩服务端掌握。
            guard point != nil else { return }
        case "random":
            let cards = row["items"].array ?? []
            if cards.indices.contains(attempts) { attempts += 1 }
            if attempts < min(row["drawCount"].integer ?? 1, cards.count) { return }
        default: break
        }
        confirmed = true
    }

    @ViewBuilder private var controls: some View {
        if key == "qa", let accusation = prompt.rehearsal.accusation {
            NativeGameAccusationKit(projection: accusation, approvedHosts: approvedHosts, enabled: !confirmed, busy: false,
                                    accuse: { _, _ in confirmed = true }, close: close, publish: { child = $0 })
        } else if letterPool {
            artwork(row["imageUrl"].text)
            audio(row["audioUrl"].text)
            PlayKitQuestionLetterPoolView(segment: segment, revision: key, enabled: !confirmed,
                                          onDirty: {}, requestReview: review)
        } else if let deduction = DeductionKitKind(rawValue: key) {
            DeductionKitView(kind: deduction, segment: segment, enabled: !confirmed,
                submit: { action, _ in
                    if action == DeductionKitKind.pressAction { return false }
                    confirmed = true
                    return true
                }, close: close)
        } else if let kind, ["sort", "match", "classify"].contains(key) {
            PlayKitReasoningForm(kind: kind, segment: segment, enabled: !confirmed, onDirty: {}, requestReview: review)
        } else {
            switch key {
            case "hangman":
                PlayKitHangmanView(projection: .init(segment: segment), enabled: !confirmed,
                                   submit: { _ in confirmed = true }, close: close, segment: segment, approvedHosts: approvedHosts)
            case "barter":
                NativeGameBarterKit(segment: segment, enabled: !confirmed, busy: false, onDirty: {},
                                    requestReview: review, publish: { child = $0 })
            case "mixer":
                NativeGameMixerKit(segment: segment, enabled: !confirmed, busy: false, mediaScope: mediaScope,
                                   makeAudio: makeAudio, onDirty: {}, requestReview: review, publish: { child = $0 })
            case "profile": profile
            case "branch":
                if let title = step["title"].text { Text(verbatim: title) }
                if let body = step["body"].text { Text(verbatim: body) }
                options(step["options"].array ?? [])
            case "qa":
                artwork(row["imageUrl"].text)
                audio(row["audioUrl"].text)
                if row["mode"].text == "PICK" { options(row["options"].array ?? [], multiple: row["multi"].bool == true) }
                else if row["mode"].text == "SHOT" { choosePhoto }
                else { TextField("输入答案", text: $input) }
            case "pricePair": options(row["items"].array ?? [])
            case "blindTaste", "predict":
                if let text = row["question"].text ?? row["steps"].text { Text(verbatim: text) }
                options(row["options"].array ?? [])
            case "estimate":
                TextField(row["unit"].text ?? "", text: $input).keyboardType(.decimalPad)
            case "check":
                if let skill = row["skill"].text { Text(verbatim: skill) }
                if let roll { Text(verbatim: "\(roll) / \(L18Rehearsal.target(row["tier"].text))").font(.title.monospacedDigit()) }
            default: mediaAndActivities
            }
        }
    }

    @ViewBuilder private var mediaAndActivities: some View {
        switch key {
        case "photoCheck":
            if let text = row["shotNote"].text { Text(verbatim: text) }
            choosePhoto
            if row["allowSkip"].bool == true && image == nil {
                Button("不拍照，继续", action: advance)
            }
        case "scan":
            if let text = row["reply"].text { Text(verbatim: text) }
            artwork(row["imageUrl"].text)
            audio(row["audioUrl"].text)
        case "album":
            let images = row["images"].array ?? []
            TabView {
                ForEach(images.indices, id: \.self) { i in
                    VStack {
                        artwork(images[i]["url"].text)
                        if let caption = images[i]["line"].text { Text(verbatim: caption) }
                    }
                }
            }.tabViewStyle(.page).frame(minHeight: 280)
        case "dailySign":
            if confirmed {
                let poems = (row["poems"].array ?? []).map { p in
                    (p.array ?? [p]).compactMap { $0.text?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
                }
                Text(verbatim: poems.first { !$0.isEmpty }?.joined(separator: "\n") ?? "")
                if let signer = row["signer"].text { Text(verbatim: signer) }
            } else { choosePhoto }
            TextField("留言", text: $input, axis: .vertical)
        case "note":
            TextField("留言", text: $input, axis: .vertical)
            let presets = (row["presets"].array ?? []).compactMap(\.text)
            ForEach(presets.indices, id: \.self) { i in Button(presets[i]) { input = presets[i] } }
        case "random":
            if let name = row["deckName"].text { Text(verbatim: name) }
            let cards = row["items"].array ?? []
            ForEach(0..<min(attempts, cards.count), id: \.self) { i in
                Text(verbatim: cards[i]["label"].text ?? "").font(.headline)
                Text(verbatim: cards[i]["content"].text ?? "")
            }
        case "steps":
            let goal = max(1, row["goal"].double ?? 6000)
            ProgressView(value: (goal * 0.71).rounded(), total: goal) {
                Text(verbatim: "\((goal * 0.71).rounded().formatted()) / \(goal.formatted())")
            }
        case "bingo":
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3)) {
                ForEach(0..<9, id: \.self) { i in
                    let filled = [0, 1, 2, 4].contains(i)
                    Image(systemName: filled ? "checkmark.square.fill" : "square").font(.largeTitle)
                        .accessibilityLabel(Text(verbatim: String(i + 1))).accessibilityValue(filled ? "已完成" : "未完成")
                }
            }
        case "hiddenObject":
            let targets = (segment["targets"].array ?? []).compactMap { $0["label"].text }
            if !targets.isEmpty { Text(verbatim: targets.joined(separator: " · ")) }
            if let url = segment["imageUrl"].text {
                CYAsyncImage(url: QuestifyCardArtwork.safeURL(url)) { phase in
                    if let picture = phase.image {
                        picture.resizable().scaledToFit().overlay {
                            GeometryReader { geo in
                                Color.clear.contentShape(Rectangle()).onTapGesture { p in
                                    guard geo.size.width > 0, geo.size.height > 0 else { return }
                                    point = CGPoint(x: p.x / geo.size.width, y: p.y / geo.size.height)
                                }
                                if let point {
                                    Circle().stroke(.primary, lineWidth: 2).frame(width: 24, height: 24)
                                        .position(x: point.x * geo.size.width, y: point.y * geo.size.height).allowsHitTesting(false)
                                }
                            }
                        }
                        .accessibilityRepresentation {
                            Slider(value: Binding(get: { Double(point?.x ?? 0.5) }, set: {
                                point = CGPoint(x: CGFloat($0), y: point?.y ?? 0.5)
                            }), in: 0...1, step: 0.05) { Text("水平位置") }
                            Slider(value: Binding(get: { Double(point?.y ?? 0.5) }, set: {
                                point = CGPoint(x: point?.x ?? 0.5, y: CGFloat($0))
                            }), in: 0...1, step: 0.05) { Text("垂直位置") }
                        }
                    }
                }
            }
        case "ballShake", "quietHold", "compass", "shout":
            if let text = row["kicker"].text { Text(verbatim: text).font(.headline) }
            let goal = key == "compass" ? 360.0 : key == "ballShake" ? max(1, row["goal"].double ?? 30)
                : max(1, row["seconds"].double ?? (key == "shout" ? 5 : 15))
            if key == "compass" { Text(verbatim: (row["bearing"].double ?? 0).formatted() + "°") }
            Gauge(value: sample, in: 0...goal) {
                Image(systemName: key == "compass" ? "location.north" : key == "ballShake" ? "circle.grid.3x3" : "waveform")
            } currentValueLabel: { Text(verbatim: sample.formatted()) } minimumValueLabel: { Text("0") } maximumValueLabel: { Text(verbatim: goal.formatted()) }
                .gaugeStyle(.accessoryCircularCapacity)
            Slider(value: $sample, in: 0...goal, step: 1)
                .accessibilityLabel(Text("试玩"))
        default: EmptyView()
        }
    }

    @ViewBuilder private var profile: some View {
        if row["avatar"]["enabled"].bool == true { choosePhoto }
        let questions = row["questions"].array ?? []
        ForEach(questions.indices, id: \.self) { i in
            let q = questions[i], name = q["key"].text ?? ""
            Text(verbatim: q["label"].text ?? "").font(.headline)
            if q["kind"].text == "pick" {
                let choices = q["options"].array ?? []
                ForEach(choices.indices, id: \.self) { j in
                    let option = choices[j], value = option["key"].text ?? ""
                    CYChoiceRow(label: option["label"].text ?? "", selected: answers[name] == value, enabled: !confirmed) {
                        answers[name] = value
                    }
                }
            } else {
                TextField(q["placeholder"].text ?? q["hint"].text ?? "", text: Binding(
                    get: { answers[name] ?? "" }, set: { answers[name] = $0 }))
            }
        }
    }

    @ViewBuilder private var choosePhoto: some View {
        if let image { image.resizable().scaledToFit() }
        PhotosPicker(selection: $photo, matching: .images) { Label("选择照片", systemImage: "photo") }
    }
    @ViewBuilder private func artwork(_ raw: String?) -> some View {
        if let raw, !raw.isEmpty {
            CYAsyncImage(url: QuestifyCardArtwork.safeURL(raw)) { phase in
                if let image = phase.image { image.resizable().scaledToFit() }
            }
        }
    }
    @ViewBuilder private func audio(_ raw: String?) -> some View {
        if let raw, !raw.isEmpty { PlatformAudioHost(rawURL: raw, scope: mediaScope, makeModel: makeAudio) }
    }
    @ViewBuilder private func options(_ list: [PlayWireValue], multiple: Bool = false) -> some View {
        ForEach(list.indices, id: \.self) { i in
            let item = list[i], id = item["id"].text ?? item["key"].text ?? String(i)
            artwork(item["imageUrl"].text ?? item["img"].text)
            CYChoiceRow(label: item["label"].text ?? item["name"].text ?? "", selected: selected.contains(id), multi: multiple, enabled: !confirmed) {
                if multiple {
                    if !selected.insert(id).inserted { selected.remove(id) }
                } else { selected = [id] }
            }
        }
    }
}
