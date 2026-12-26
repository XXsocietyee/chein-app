import Foundation
import CoreLocation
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
                var saved = L18TopicSavedDraft(page: nil, draft: Self.l18Draft(from: baseline.draft), place: .cloud, topicID: topicID,
                                               stored: Self.l18StoredTheme(baseline.draft))
                var when = Date.distantPast
                if case .ready(let envelope) = target.restore {
                    l18RecallRows(envelope.draft, topicID: topicID, session: session)
                    saved.page = Self.l18Page(envelope.draft)
                    when = envelope.savedAt
                }
                found.append((when, saved))
            } else if editor.pending == nil, case .ready(let envelope) = editor.restore, !Self.l18IsBlank(envelope.draft) {
                // Only a draft nothing was sent for: an acknowledged create's envelope belongs to that topic.
                found.append((envelope.savedAt, L18TopicSavedDraft(page: Self.l18Page(envelope.draft), draft: Self.l18Draft(from: envelope.draft),
                                                                  place: .device, topicID: nil, stored: Self.l18StoredTheme(envelope.draft))))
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
            Self.l18ApplyTheme(&wire, page: page, chapterIDs: draft.chapters.map(\.id))
            Self.l18Dates(&wire, keepRecruitDeadline: baseline.isServerDraft != true)
            wire.preserved[Self.l18PageKey] = .string(page.base64EncodedString())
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
        Self.l18ApplyTheme(&wire, page: page, chapterIDs: draft.chapters.map(\.id))
        Self.l18UseV2(&wire)
        Self.l18Dates(&wire)
        wire.preserved[Self.l18PageKey] = .string(page.base64EncodedString())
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
            Self.l18ApplyTheme(&wire, page: page, chapterIDs: draft.chapters.map(\.id))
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
            Self.l18ApplyTheme(&wire, page: page, chapterIDs: draft.chapters.map(\.id))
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
                                    limited: baseline.scope == .whitelist, stored: Self.l18StoredTheme(baseline.draft))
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
        Self.l18ApplyTheme(&wire, page: page, chapterIDs: draft.chapters.map(\.id))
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
            if was == nil || row.blocks != was?.blocks, let flow = made?.blocks {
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
    /// - a story block kind the page has no block for (dream, mood, thought, voice, odd, reveal, gallery), a narrative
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
            return L18TopicStoryBlock(kind: .line, content: block.content, url: block.sourceFields?["audioUrl"]?.text ?? "",
                                      speaker: block.sourceFields?["speaker"]?.text ?? "")
        case .divider:
            return L18TopicStoryBlock(kind: .divider)
        case .dream, .mood, .thought, .voice, .odd, .reveal, .gallery:
            return nil
        }
    }

    // MARK: 主题设置

    /// The theme values the page can show of a stored route (a value it can't show is nil: the page hides its control).
    static func l18StoredTheme(_ wire: ProjectEditDraft) -> L18TopicStoredTheme {
        L18TopicStoredTheme(clearRule: l18ClearRule(wire), look: l18Look(wire.preserved), team: l18Team(wire),
                            merchantPool: l18MerchantPool(wire), clubLead: l18ClubLead(wire))
    }

    /// 开放给商家承接 as the editor read it (`merchantStatus`); never on a merchant's own route, nor for a stored status
    /// that is neither 0 nor 1 (it goes back as stored).
    static func l18MerchantPool(_ wire: ProjectEditDraft) -> Bool? {
        guard wire.owner != .merchant, wire.storedMerchantStatus == nil else { return nil }
        return wire.openMerchantPool
    }

    /// 邀请俱乐部带队 as stored: only on a city route without an owning club, with a stored value of 0, 1 or none.
    static func l18ClubLead(_ wire: ProjectEditDraft) -> Bool? {
        guard ProjectClubLead.isEligible(wire), ProjectClubLead.supportsEditing(wire) else { return nil }
        return ProjectClubLead.isSelected(wire)
    }

    /// 玩家组队 as stored: nil on a free-explore route or when a stored value is outside what the server keeps.
    static func l18Team(_ wire: ProjectEditDraft) -> L18TopicTeam? {
        guard wire.product == .city else { return nil }
        var team: L18TopicTeam = .newRoute
        if let raw = wire.preserved["teamMode"], raw != .null {
            guard let mode = raw.integer, L18TopicTeam.modes.contains(mode) else { return nil }
            team.mode = mode
        }
        if let raw = wire.preserved["teamMaxMembers"], raw != .null {
            guard let maximum = raw.integer, L18TopicTeam.sizes.contains(maximum) else { return nil }
            team.maximum = maximum
        }
        return team
    }

    /// 画面风格 as stored (`look`, a JSON string or object). Nil when it is not one the page can show: not an object, or a
    /// style or palette the page has no choice for. A 末世 weather or a time list the page can't show is nil on its own.
    static func l18Look(_ preserved: [String: ProjectEditJSON]) -> L18TopicLook? {
        var object: [String: ProjectEditJSON] = [:]
        switch preserved[ProjectEditLook.key] {
        case .none, .some(.null):
            break
        case .some(.object(let stored)):
            object = stored
        case .some(.string(let raw)):
            if !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                guard let decoded = try? JSONDecoder().decode(ProjectEditJSON.self, from: Data(raw.utf8)), let stored = decoded.object else { return nil }
                object = stored
            }
        default:
            return nil
        }
        var style = "STARDUST"
        if let raw = object["style"] {
            guard let text = raw.text?.uppercased(), L18TopicLook.styles.contains(text) else { return nil }
            style = text
        }
        var palette = ""
        if let raw = object["palette"] {
            guard let text = raw.text?.uppercased(), text.isEmpty || L18TopicLook.palettes.contains(text) else { return nil }
            palette = text
        }
        var look = L18TopicLook(style: style, palette: palette, weather: nil, times: nil)
        guard style == L18TopicLook.survival else { return look }
        if let raw = object["params"]?.object?["climate"] {
            if let text = raw.text?.uppercased(), L18TopicLook.weathers.contains(text) { look.weather = text }
        } else if object["params"] == nil || object["params"]?.object != nil {
            look.weather = L18TopicLook.firstWeather
        }
        if let raw = object["times"] {
            let texts: [String] = (raw.array ?? []).compactMap { $0.text?.uppercased() }
            if raw.array?.count == texts.count, texts.allSatisfy({ $0.isEmpty || L18TopicLook.times.contains($0) }) { look.times = texts }
        } else {
            look.times = []
        }
        return look
    }

    /// 通关条件 as stored: nil when the stored rule is one the editor keeps unread (`readOnly`) or a free-explore route.
    static func l18ClearRule(_ wire: ProjectEditDraft) -> L18TopicClearRule? {
        guard wire.product == .city else { return nil }
        let rules: ProjectEditCompletionRules = wire.completionRules ?? ProjectEditCompletionRules(raw: wire.preserved["completeRuleJson"])
        guard !rules.readOnly else { return nil }
        if rules.mode == "ALL" { return .everyStop }
        guard rules.mode == "AT_LEAST", let count = Int(rules.requiredCount), count > 0 else { return nil }
        return L18TopicClearRule(all: false, count: count)
    }

    /// The theme values the author set on the page, onto `wire` (built on the stored route). A value the page did not
    /// set, one equal to the stored value, or a stored value the page can't show is left exactly as stored; everything
    /// else in the stored rule (its 宾果 grid, unknown keys) goes out unchanged.
    static func l18ApplyTheme(_ wire: inout ProjectEditDraft, page: Data, chapterIDs: [String]) {
        let edits: L18TopicThemeEdits = L18TopicPage.themeEdits(page)
        if let look = edits.look, l18Look(wire.preserved) != nil {
            var preserved: [String: ProjectEditJSON] = wire.preserved
            l18ApplyLook(look, to: &preserved, chapterIDs: chapterIDs)
            wire.preserved[ProjectEditLook.key] = preserved[ProjectEditLook.key]
        }
        if let open = edits.merchantPool, let was = l18MerchantPool(wire), open != was { wire.openMerchantPool = open }
        // A route given an owning club on the page is no longer offered to club leads (`openClubPool` goes out as 0).
        if let lead = edits.clubLead, let was = l18ClubLead(wire), lead != was,
           let changed = try? ProjectClubLead.applying(lead, to: wire) { wire = changed }
        if let team = edits.team, let was = l18Team(wire) {
            // Each key only when it differs; the size only while teams are on.
            if team.mode != was.mode, L18TopicTeam.modes.contains(team.mode) { wire.preserved["teamMode"] = .number(Decimal(team.mode)) }
            if team.mode != 0, team.maximum != was.maximum, L18TopicTeam.sizes.contains(team.maximum) {
                wire.preserved["teamMaxMembers"] = .number(Decimal(team.maximum))
            }
        }
        if let rule = edits.clearRule, let was = l18ClearRule(wire), rule != was {
            var rules: ProjectEditCompletionRules = wire.completionRules ?? ProjectEditCompletionRules(raw: wire.preserved["completeRuleJson"])
            rules.mode = rule.all ? "ALL" : "AT_LEAST"
            if !rule.all { rules.requiredCount = String(rule.count) }
            wire.completionRules = rules
        }
    }

    /// 画面风格 through the mini-program's own look writer (`ProjectEditLook`): a new style starts from its own params, as
    /// on the MP. Each value is written only when it differs from the stored one; keys the page has no control for
    /// (font, text effect, transition, map) stay as stored.
    static func l18ApplyLook(_ look: L18TopicLookEdits, to preserved: inout [String: ProjectEditJSON], chapterIDs: [String]) {
        guard let was = l18Look(preserved) else { return }
        if let style = look.style, L18TopicLook.styles.contains(style), style != was.style {
            ProjectEditLook.update(&preserved, style: style)
        }
        if let palette = look.palette, L18TopicLook.palettes.contains(palette), palette != was.palette {
            ProjectEditLook.update(&preserved, palette: palette)
        }
        guard let now = l18Look(preserved), now.style == L18TopicLook.survival else { return }
        let survival: ProjectEditLook.Style? = ProjectEditLook.styles.first { $0.value == L18TopicLook.survival }
        if let weather = look.weather, L18TopicLook.weathers.contains(weather), let had = now.weather, weather != had,
           let param = survival?.params.first(where: { $0.key == "climate" }) {
            ProjectEditLook.update(&preserved, param: param, value: weather)
        }
        if let times = look.times, let had = now.times {
            for (index, id) in chapterIDs.enumerated() where index < ProjectEditLook.maxTimes {
                guard let time = times[id], time.isEmpty || L18TopicLook.times.contains(time) else { continue }
                if time != (index < had.count ? had[index] : "") { ProjectEditLook.update(&preserved, chapter: index, time: time) }
            }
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

// MARK: - 到访方式 (free-explore stops: `FreeExplorationVisitConfigModel`, one request per tap)

/// The visit-config model each opened route last read, per account and topic (its rows are what a save is checked
/// against). For this app run only.
@MainActor enum L18TopicVisitModels {
    static var byKey: [String: FreeExplorationVisitConfigModel] = [:]
}

extension L18PublishLive: L18TopicVisitData {
    func l18StopVisits(topicID: Int) async -> [L18StopVisit]? {
        guard let session = l18Session, session.isSignedIn, session.projectEditorIsConfigured, topicID > 0,
              let target = await l18Target(session, topicID: topicID), target.snapshot?.draft.product == .freeExplore,
              let model = target.visitConfigModel(topicID: topicID) else { return nil }
        await model.load()
        guard model.phase == .ready else { return nil }
        L18TopicVisitModels.byKey[l18MemoryKey(topicID, session)] = model
        return Self.l18Visits(model)
    }

    func l18SaveStopVisit(topicID: Int, stopID: Int, method: L18StopVisit.Method, radius: Int?) async -> L18StopVisitSave {
        guard let session = l18Session, session.isSignedIn,
              let model = L18TopicVisitModels.byKey[l18MemoryKey(topicID, session)], model.topicID == topicID,
              model.canWrite, model.rows.contains(where: { $0.id == stopID }) else { return .failed }
        let check: PlayVisitCheck
        switch method {
        case .gps: check = .gps
        case .scan: check = .scan
        case .online: check = .online
        }
        await model.save(nodeID: stopID, visitCheck: check, visitRadius: method == .gps ? radius : nil)
        return Self.l18VisitResult(model.saves[stopID], rows: model.phase == .ready ? Self.l18Visits(model) : nil)
    }

    static func l18Visits(_ model: FreeExplorationVisitConfigModel) -> [L18StopVisit] {
        model.rows.map { row in
            let method: L18StopVisit.Method
            switch row.visitCheck {
            case .gps: method = .gps
            case .scan: method = .scan
            case .online: method = .online
            }
            return L18StopVisit(stopID: row.id, method: method, radius: row.effectiveRadius, hasPlace: row.hasCoordinates)
        }
    }

    /// Success only once the server answered the write. A refusal carries the server's sentence only.
    static func l18VisitResult(_ state: FreeExplorationVisitConfigModel.SaveState?, rows: [L18StopVisit]?) -> L18StopVisitSave {
        switch state {
        case .saved?:
            // The server took it; an empty list when the read after it failed (the page then shows its own choice).
            return .saved(rows ?? [])
        case .unknown?:
            return .unconfirmed(rows)
        case .failed(let failure)?:
            switch failure {
            case .gpsCoordinatesRequired: return .needsPlace
            case .rejected(let message): return .refused(message: message)
            case .radiusInvalid, .checkInvalid, .forbidden: return .refused(message: nil)
            case .unknownResult: return .unconfirmed(rows)
            case .disabled, .unauthorized, .malformed: return .failed
            }
        case .saving?, .none:
            return .failed
        }
    }
}
