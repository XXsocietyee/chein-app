import Foundation
import L18Publish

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

    /// The service's line for `SOURCE_VERSION_CONFLICT`: the source is gone or changed. Every other refusal is no right.
    static let changedSourceLine = "采用未通过：来源已更改或下架，请重新选择"

    static func refusal(_ line: String) -> L18TemplateAdoptResult {
        line == changedSourceLine ? .invalid : .refused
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
