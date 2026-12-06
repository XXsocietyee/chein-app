import SwiftUI

@MainActor final class ActivityEditingController: ObservableObject {
    let activityID: Int
    let session: PublishingSession
    private let service: ActivityEditingService
    @Published private(set) var draft: ActivityEditingDraft?
    @Published private(set) var review: ActivityEditingReview?
    @Published private(set) var readback: ActivityEditingSnapshot?
    @Published private(set) var pending: OperationPendingRecord?
    @Published private(set) var busy = false
    @Published private(set) var status = "ready"
    @Published private(set) var rejection = ""
    @Published private(set) var visible = false
    @Published private var active = false
    private var lockUnverified = true
    private var visit = UUID()
    init(activityID: Int, session: PublishingSession, service: ActivityEditingService) {
        self.activityID = activityID; self.session = session; self.service = service
    }
    var current: Bool { visible && active && service.currentSession == session }
    var readable: Bool { current && service.canRead && !busy && review == nil }
    var editable: Bool { current && !busy && review == nil && pending == nil && !lockUnverified && status != "acknowledged" && status != "unknown" }
    var reviewable: Bool { editable && draft?.changed == true && service.canUpdate }
    var ownerID: UUID { visit }
    func appear(active: Bool) {
        let resumes = !self.active && active
        visible = true; setActive(active)
        if current && !resumes { restorePending() }
    }
    private func restorePending() {
        guard current else { return }
        lockUnverified = true
        do {
            pending = try service.pending(id: activityID, session: session)
            if let pending {
                let saved = try service.drafts.load(id: activityID, session: session)
                draft = saved?.requestID == pending.operationID ? saved?.draft : nil
                status = "unknown"
            } else {
                if draft == nil { draft = try service.drafts.load(id: activityID, session: session)?.draft }
                // The previous visit was retired before dispatch; no receipt is inferred.
                if status == "sending" { status = "notSent" }
            }
            lockUnverified = false
        } catch { status = "unavailable" }
    }
    func setActive(_ value: Bool) {
        let resuming = !active && value
        active = value
        if !value { retireReview(); visit = UUID(); busy = false }
        else if resuming && visible {
            // A suspended submit may already have persisted its original request.
            // Refresh that local lock before exposing editing in the new visit.
            restorePending()
        }
    }
    func disappear() { visible = false; visit = UUID(); busy = false; retireReview() }
    private func valid(_ captured: UUID) -> Bool { current && visit == captured }
    private func retireReview() { if let review { service.cancel(review) }; review = nil }
    func binding(_ field: ActivityEditingField) -> Binding<String> {
        let captured = visit, draftID = draft?.id
        return Binding(get: { [weak self] in
            guard let self, self.valid(captured), self.draft?.id == draftID else { return "" }
            return self.draft?.text(field) ?? ""
        }, set: { [weak self] value in
            guard let self, self.valid(captured), self.editable, self.draft?.id == draftID,
                  !(self.draft?.source.timeLocationLocked == true && field.timeOrPlace) else { return }
            self.draft?.set(field, value); self.status = "editing"
        })
    }
    func load() async {
        guard readable else { return }
        let captured = visit; busy = true; status = "loading"; rejection = ""
        defer { if valid(captured) { busy = false } }
        do {
            let latest = try await service.load(id: activityID, session: session, current: { [weak self] in self?.valid(captured) == true })
            guard valid(captured) else { return }
            readback = latest
            lockUnverified = true
            pending = try service.pending(id: activityID, session: session); lockUnverified = false
            let saved = try service.drafts.load(id: activityID, session: session)
            if let pending {
                // Keep the original sent draft; an independent info reply never consumes its replay lock.
                if let saved, saved.requestID == pending.operationID { draft = saved.draft }
                else { draft = nil }
                status = "unknown"
            } else if draft == nil {
                draft = saved?.draft ?? ActivityEditingDraft(source: latest)
                status = draft?.source.revision == latest.revision ? "editing" : "conflict"
            } else { status = "readback" }
        } catch {
            guard valid(captured) else { return }; report(error)
        }
    }
    func useReadback(owner: UUID) {
        guard valid(owner), !busy, pending == nil, !lockUnverified, status != "unknown", let readback else { return }
        retireReview(); draft = ActivityEditingDraft(source: readback); status = "editing"
    }
    @discardableResult func applyCover(_ reference: String, expected: ActivityEditingDraft) -> Bool {
        guard editable, draft == expected else { return false }
        var value = expected; value.set(.imgUrl, reference); value.set(.imgArr, reference)
        draft = value; status = "editing"; return true
    }
    func saveLocal() {
        guard editable, let draft else { return }
        lockUnverified = true
        do {
            pending = try service.pending(id: activityID, session: session); lockUnverified = false
            guard pending == nil else { status = "unknown"; return }
            try service.drafts.save(.init(session: session, draft: draft), session: session); status = "localSaved"
        } catch { report(error) }
    }
    func prepare() async {
        guard reviewable, let original = draft else { return }
        let captured = visit; busy = true; rejection = ""
        defer { if valid(captured) { busy = false } }
        do {
            let value = try await service.prepare(original, session: session, current: { [weak self] in self?.valid(captured) == true })
            guard valid(captured), draft == original else { service.cancel(value); return }
            review = value; status = "review"
        } catch { guard valid(captured) else { return }; report(error) }
    }
    func cancel(_ original: ActivityEditingReview) {
        guard current, !busy, review?.id == original.id else { return }
        service.cancel(original); review = nil; status = "editing"
    }
    func confirm(_ original: ActivityEditingReview) async {
        guard current, !busy, review == original, draft == original.draft else { return }
        let captured = visit; busy = true; status = "sending"
        let outcome = await service.submit(original, current: { [weak self] in self?.valid(captured) == true })
        guard valid(captured) else { return }
        busy = false; review = nil; readback = nil
        lockUnverified = true
        do { pending = try service.pending(id: activityID, session: session); lockUnverified = false }
        catch { status = "unknown"; return }
        switch outcome {
        case .acknowledged: status = "acknowledged"
        case .rejected(let message): status = "rejected"; rejection = message
        case .notSent: status = pending == nil ? "notSent" : "unknown"
        case .unknown: status = "unknown"
        }
    }
    private func report(_ error: Error) {
        if error as? PublishModesError == .conflict { status = "conflict" }
        else if error as? PublishModesError == .uncertain { status = "unknown" }
        else if let failure = error as? PublishModesError, case .rejected(let message) = failure { status = "rejected"; rejection = message }
        else { status = "unavailable" }
    }
}

/// One whole-page owner. Review stays on this page; hiding it always invalidates old callbacks.
@MainActor struct ActivityEditingView: View {
    @StateObject private var owner: ActivityEditingController
    @StateObject private var cover = ActivityCoverAuthoringOwner()
    var makeActivityCover: (() -> ActivityCoverService?)?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    init(owner: ActivityEditingController, makeActivityCover: (() -> ActivityCoverService?)? = nil) { _owner = StateObject(wrappedValue: owner); self.makeActivityCover = makeActivityCover }
    var body: some View {
        let _ = cover.bind(read: {
            guard owner.current, let draft = owner.draft else { return nil }
            return .init(session: owner.session, target: .existing(owner.activityID), draft: ProjectEditPendingMaterials.exactData(draft), reference: draft.text(.imgUrl), editable: owner.editable)
        }, apply: { reference in
            guard let draft = owner.draft else { return false }; return owner.applyCover(reference, expected: draft)
        }, service: { makeActivityCover?() })
        Form {
            Section {
                Label { Text(verbatim: editingStatusLabel) } icon: { Image(systemName: editingStatusSymbol).foregroundStyle(editingStatusColor) }
                    .accessibilityIdentifier("activityEdit.status")
                if !owner.rejection.isEmpty {
                    Text(verbatim: owner.rejection)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if owner.draft == nil && owner.review == nil {
                    Button { Task { await owner.load() } } label: { label("load") }
                        .buttonStyle(.borderedProminent)
                        .disabled(!owner.readable || cover.isOpen)
                        .accessibilityIdentifier("activityEdit.load")
                } else {
                    Button { Task { await owner.load() } } label: { label("load") }
                        .disabled(!owner.readable || cover.isOpen)
                        .accessibilityIdentifier("activityEdit.load")
                }
                if let request = owner.pending {
                    Text(verbatim: request.operationID.uuidString).textSelection(.enabled)
                        .font(.body.monospacedDigit())
                        .accessibilityIdentifier("activityEdit.requestID")
                    label("unknownBoundary")
                }
            }
            if let draft = owner.draft {
                Section {
                    if draft.source.timeLocationLocked { label("timeLocked") }
                    ForEach(ActivityEditingField.allCases, id: \.rawValue) { field in
                        TextField(text: owner.binding(field), axis: field == .description ? .vertical : .horizontal) {
                            label(field.rawValue)
                        }
                        .disabled(cover.isOpen || !owner.editable || (draft.source.timeLocationLocked && field.timeOrPlace))
                        .accessibilityIdentifier("activityEdit." + field.rawValue)
                    }
                    label("ticketBoundary")
                }
                Section { ActivityCoverAuthoringSection(owner: cover) }
                Section {
                    Button { owner.saveLocal() } label: { label("saveLocal") }.disabled(!owner.editable || cover.isOpen)
                        .accessibilityIdentifier("activityEdit.saveLocal")
                    if owner.review == nil {
                        Button { Task { await owner.prepare() } } label: { label("reviewAction") }
                            .buttonStyle(.borderedProminent)
                            .disabled(!owner.reviewable || cover.isOpen)
                            .accessibilityIdentifier("activityEdit.review")
                    } else {
                        Button { Task { await owner.prepare() } } label: { label("reviewAction") }
                            .disabled(!owner.reviewable || cover.isOpen)
                            .accessibilityIdentifier("activityEdit.review")
                    }
                }
            }
            if let current = owner.review {
                Section {
                    label("reviewBoundary")
                    ForEach(ActivityEditingField.allCases, id: \.rawValue) { field in
                        LabeledContent { Text(verbatim: current.draft.text(field)).fixedSize(horizontal: false, vertical: true) } label: { label(field.rawValue) }
                    }
                    Text(verbatim: current.id.uuidString)
                        .font(.body.monospacedDigit())
                        .accessibilityIdentifier("activityEdit.reviewID")
                    Button { owner.cancel(current) } label: { label("cancel") }.disabled(owner.busy)
                    Button { Task { await owner.confirm(current) } } label: { label("confirm") }
                        .buttonStyle(.borderedProminent)
                        .disabled(owner.busy || !owner.current)
                        .accessibilityIdentifier("activityEdit.confirm")
                }
            }
            if owner.readback != nil && !owner.busy {
                let originalOwner = owner.ownerID
                Section {
                    label("latest")
                    if let latest = owner.readback {
                        ForEach(ActivityEditingField.allCases, id: \.rawValue) { field in
                            LabeledContent { Text(verbatim: latest.text(field)).fixedSize(horizontal: false, vertical: true) } label: { label(field.rawValue) }
                        }
                    }
                    if owner.pending == nil {
                        Button { owner.useReadback(owner: originalOwner) } label: { label("useReadback") }
                            .disabled(!owner.current || cover.isOpen).accessibilityIdentifier("activityEdit.useReadback")
                    }
                }
            }
        }
        .navigationTitle(Text("title", tableName: "ActivityEditing"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { owner.appear(active: scenePhase == .active); cover.appear(active: scenePhase == .active) }
        .onDisappear { if !cover.hasNativeSelection { owner.disappear() } }
        .onChange(of: scenePhase) { _, phase in cover.setActive(phase == .active); owner.setActive(phase == .active) }
        .background { ActivityCoverLifetime(owner: cover, departure: { owner.disappear() }).frame(width: 0, height: 0) }
        .background { RetainedImagePresenterHost(host: cover.pickerHost).frame(width: 0, height: 0) }
        .cyDomainScreen(.player)
    }
    private func label(_ key: String) -> Text { Text(LocalizedStringKey(key), tableName: "ActivityEditing") }

    private var editingStatusLabel: String {
        // MP activity/index.wxml: a failed save of an existing activity titles the inline error 修改没有保存.
        // The server reason stays in `owner.rejection` under this label. The catalog key `rejected` is left unchanged.
        if owner.status == "rejected" || owner.status == "notSent" {
            return locale.pick("修改没有保存", "Changes weren't saved")
        }
        let key = owner.status.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return "—" }
        let resolved = String(localized: LocalizedStringResource(String.LocalizationValue(stringLiteral: key), table: "ActivityEditing", locale: locale))
        let trimmed = resolved.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || (trimmed == key && key.contains(".")) { return "—" }
        return trimmed
    }

    private var editingStatusColor: Color {
        switch owner.status {
        case "acknowledged", "localSaved": return .green
        case "rejected", "unavailable": return .red
        case "unknown", "conflict", "notSent": return .orange
        default: return .secondary
        }
    }

    private var editingStatusSymbol: String {
        switch owner.status {
        case "acknowledged", "localSaved": return "checkmark.circle"
        case "rejected", "unavailable": return "exclamationmark.triangle"
        case "unknown", "conflict", "notSent": return "questionmark.circle"
        default: return "circle"
        }
    }
}
