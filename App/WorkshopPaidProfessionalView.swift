import SwiftUI

typealias WorkshopPaidProfessionalControllerFactory = @MainActor (WorkshopPaidInstalledTextReference) -> WorkshopPaidProfessionalController?

/// The installed receipt owns this entry, independent of whether protected text can still be read.
@MainActor struct WorkshopPaidProfessionalEntry: View {
    let makeReference: @MainActor () -> WorkshopPaidInstalledTextReference?
    let makeController: WorkshopPaidProfessionalControllerFactory
    @State private var presentation: WorkshopPaidProfessionalPresentation
    init(makeReference: @escaping @MainActor () -> WorkshopPaidInstalledTextReference?, makeController: @escaping WorkshopPaidProfessionalControllerFactory,
         presentation: WorkshopPaidProfessionalPresentation? = nil) {
        self.makeReference = makeReference; self.makeController = makeController
        _presentation = State(initialValue: presentation ?? WorkshopPaidProfessionalPresentation())
    }
    private var presented: Binding<WorkshopPaidProfessionalPresentation.Selection?> {
        let expected = presentation.selection?.id
        return Binding(get: { presentation.selection?.id == expected ? presentation.selection : nil }, set: { presentation.replace($0, expected: expected) })
    }
    var body: some View {
        Button { presentation.open(makeReference: makeReference, makeController: makeController) } label: {
            Label { professionalText("entry") } icon: { Image(systemName: "doc.badge.gearshape") }
        }.accessibilityIdentifier("workshopPaidProfessional.entry")
        if presentation.unavailable { professionalText("notConfigured").cyText(.bodyCompact) }
        Color.clear.frame(height: 0).cySheet(item: presented) { captured in
            Group {
                WorkshopPaidProfessionalView(controller: captured.controller, appearance: captured.appearance) { presentation.dismiss(captured) }.id(captured.id)
            }
            .presentationDetents([.large]).presentationDragIndicator(.visible)
        }
    }
}
@MainActor struct WorkshopPaidProfessionalView: View {
    let controller: WorkshopPaidProfessionalController
    let appearance: WorkshopPaidProfessionalAppearance
    let onClose: () -> Void
    @Environment(\.workshopGeneratedTemplateReaderFactory) private var makeGeneratedTemplateReader
    @Environment(\.scenePhase) private var scenePhase
    @State private var ownedTask: Task<Void, Never>?
    @State private var isVisible = false
    @State private var generatedDetail: WorkshopGeneratedDetailSelection?
    @State private var modeConfirmed = false
    @State private var cancelConfirmed = false
    @Environment(\.locale) private var locale
    private var generatedPresentation: Binding<WorkshopGeneratedDetailSelection?> {
        let expected = generatedDetail?.id
        return Binding(get: { generatedDetail?.id == expected ? generatedDetail : nil }, set: { value in
            guard generatedDetail?.id == expected else { return }
            generatedDetail?.retire(); generatedDetail = value
        })
    }
    var body: some View {
        let displayed = appearance
        NavigationStack {
            Form {
                Section { professionalText("scope").fixedSize(horizontal: false, vertical: true) }
                if let issue = controller.issue, controller.phase != .unavailable || scenePhase != .active {
                    Section { professionalText(issueKey(issue)) }
                }
                if scenePhase != .active {
                    CYSkeleton(variant: .row, labelText: professionalText("loading"))
                        .listRowBackground(Color.clear)
                } else {
                    switch controller.phase {
                    case .idle: EmptyView()
                    case .invalidated: professionalText("sessionChanged")
                    case .loading:
                        CYSkeleton(variant: .row, labelText: professionalText("loading"))
                            .listRowBackground(Color.clear)
                            .accessibilityIdentifier("workshopPaidProfessional.loading")
                    case .submitting:
                        ProgressView { professionalText("submitting") }
                        professionalText("unknownNote")
                    case .history: history(displayed)
                    case .targets: targets(displayed)
                    case .review: review(displayed)
                    case .operation: operation(displayed)
                    case .unavailable:
                        Section {
                            CYSectionFailure {
                                professionalText(issueKey(controller.issue ?? .unavailable))
                            } actions: {
                                Button { schedule(controller.offerRecovery(displayed)) } label: { professionalText("retry") }
                                    .accessibilityIdentifier("workshopPaidProfessional.retry")
                            }
                        }
                    }
                }
            }
            .privacySensitive()
            .navigationTitle(String(localized: LocalizedStringResource("workshopPaidProfessional.title", table: "WorkshopPaidProfessional", locale: locale))).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) {
                Button { controller.close(displayed); ownedTask?.cancel(); onClose() } label: { professionalText("close") }
                    .accessibilityIdentifier("workshopPaidProfessional.close")
            } }
        }
        .disabled(scenePhase != .active)
        .cySheet(item: generatedPresentation) { selection in
            Group {
                WorkshopGeneratedDetailSheet(selection: selection, controller: controller, appearance: displayed)
            }
            .presentationDetents([.large]).presentationDragIndicator(.visible)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                generatedDetail?.retire(); generatedDetail = nil
                modeConfirmed = false; cancelConfirmed = false
                controller.suspend(displayed); ownedTask?.cancel(); ownedTask = nil
            } else if isVisible { schedule(controller.resume(displayed)) }
        }
        .onChange(of: controller.generatedDetailRevision) { _, _ in
            generatedDetail?.retire(); generatedDetail = nil
        }
        .onChange(of: controller.operation) { _, value in
            if value != generatedDetail?.operation { generatedDetail?.retire(); generatedDetail = nil }
        }
        .onChange(of: controller.phase) { _, phase in
            if phase != .operation { generatedDetail?.retire(); generatedDetail = nil }
        }
        .onAppear {
            isVisible = true
            let action = controller.appear(displayed)
            if scenePhase == .active { schedule(action) }
            else { controller.suspend(displayed) }
        }
        .onDisappear { isVisible = false; generatedDetail?.retire(); generatedDetail = nil; controller.close(displayed); ownedTask?.cancel() }
        .onChange(of: controller.selectedTarget?.ownerModeFingerprint) { _, _ in modeConfirmed = false }
        .onChange(of: controller.command?.requestId) { _, _ in cancelConfirmed = false }
    }
    @ViewBuilder private func history(_ displayed: WorkshopPaidProfessionalAppearance) -> some View {
        Section {
            professionalText("historyScope")
            if controller.operations.isEmpty { professionalText("emptyHistory") }
            ForEach(controller.operations) { record in
                Button { schedule(controller.offerInspect(record, displayed: displayed)) } label: {
                    VStack(alignment: .leading) {
                        if let name = controller.targets.first(where: { $0.topicId == record.command.targetTopicId })?.name { Text(verbatim: name) }
                        if let created = try? Date(record.createdAt, strategy: .iso8601) {
                            Text(created, format: .dateTime.year().month().day().hour().minute()).font(.subheadline).foregroundStyle(.secondary)
                        }
                        professionalText("mode." + record.command.confirmedMode.rawValue)
                    }
                }.accessibilityIdentifier("workshopPaidProfessional.history." + record.command.requestId)
            }
            if controller.nextOperationCursor != nil {
                Button { schedule(controller.offerMoreOperations(displayed)) } label: { professionalText(controller.issue == nil ? "moreHistory" : "retry") }
            }
        } header: { professionalText("history") }
        Section {
            Button { schedule(controller.offerNewReview(displayed)) } label: { professionalText("startReview") }
                .buttonStyle(.cy(.primary, .l, fullWidth: false))
                .accessibilityIdentifier("workshopPaidProfessional.startReview")
        } footer: { professionalText("reviewRequirements") }
    }
    @ViewBuilder private func targets(_ displayed: WorkshopPaidProfessionalAppearance) -> some View {
        Section {
            if controller.targets.isEmpty { professionalText("noTargets") }
            ForEach(controller.targets) { target in
                Button { schedule(controller.offerSelect(target, displayed: displayed)) } label: {
                    VStack(alignment: .leading) {
                        Text(verbatim: target.name)
                        professionalText("mode." + target.mode.rawValue)
                    }
                }.disabled(target.mode == .unresolved)
                    .accessibilityIdentifier("workshopPaidProfessional.target.\(target.topicId)")
            }
            if controller.nextTargetCursor != nil {
                Button { schedule(controller.offerMoreTargets(displayed)) } label: { professionalText(controller.issue == nil ? "moreTargets" : "retry") }
            }
            Button { schedule(controller.offerRecovery(displayed)) } label: { professionalText("cancelReview") }
                .buttonStyle(.cy(.secondary, .l, fullWidth: false))
        } header: { professionalText("chooseTarget") }
    }
    @ViewBuilder private func review(_ displayed: WorkshopPaidProfessionalAppearance) -> some View {
        if let target = controller.selectedTarget, let body = controller.body, let draft = controller.currentDraft {
            Section {
                fact("targetName", target.name); fact("targetID", String(target.topicId))
                professionalText("mode." + target.mode.rawValue)
                fact("draftRevision", String(draft.targetRevision))
            } header: { professionalText("targetReview") }
            Section {
                fact("version", body.purchasedVersionID)
                fact("termsVersion", body.termsVersion)
                ForEach(WorkshopPaidInstalledTextFields.names, id: \.self) { name in
                    if let value = body.sourceFields[name] {
                        DisclosureGroup {
                            if value.isEmpty {
                                Text("workshopPaid.emptyField")
                                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            } else {
                                Text(verbatim: value).fixedSize(horizontal: false, vertical: true)
                            }
                        } label: {
                            Text(LocalizedStringKey("workshopPaidInstalledText.field." + name), tableName: "WorkshopPaidInstalledText")
                        }
                    }
                }
            } header: { professionalText("original") }
            Section {
                professionalText("creationLimits")
                Toggle(isOn: $modeConfirmed) { professionalText("confirmMode") }.tint(CYDS.Tone.success)
                Button { schedule(controller.offerSubmit(displayed, confirmedMode: target.mode)) } label: { professionalText("confirmCreate") }
                    .buttonStyle(.cy(.primary, .l, fullWidth: false))
                    .disabled(!modeConfirmed)
                    .accessibilityIdentifier("workshopPaidProfessional.confirmCreate")
                Button { schedule(controller.offerRecovery(displayed)) } label: { professionalText("cancelReview") }
                    .buttonStyle(.cy(.secondary, .l, fullWidth: false))
            }
        }
    }
    @ViewBuilder private func operation(_ displayed: WorkshopPaidProfessionalAppearance) -> some View {
        if let command = controller.command {
            Section {
                fact("request", command.requestId); fact("targetID", String(command.targetTopicId))
                professionalText("mode." + command.confirmedMode.rawValue)
                fact("version", command.purchasedVersionId)
                if let result = controller.operation {
                    professionalText("state." + result.state.rawValue)
                    if let reason = result.rejectionCode { fact("rejection", reason) }
                    if let creation = result.creation, let id = creation.templateId {
                        fact("templateID", String(id)); professionalText("historicalCreation")
                        Button {
                            guard let rawID = controller.generatedTemplateID(displayed, expected: result),
                                  let integerID = Int(exactly: rawID),
                                  let id = MemberPlayTemplateID(rawValue: integerID) else { return }
                            generatedDetail?.retire()
                            generatedDetail = WorkshopGeneratedDetailSelection(templateID: id, operation: result, reader: makeGeneratedTemplateReader?(), revision: controller.generatedDetailRevision)
                        } label: { Text("memberTemplate.title") }
                        .accessibilityIdentifier("workshopPaidProfessional.viewGeneratedTemplate")
                    }
                } else { professionalText("unknownNote") }
                Button { schedule(controller.offerRefreshStatus(displayed)) } label: { professionalText("checkStatus") }
                    .buttonStyle(.cy(.secondary, .l, fullWidth: false))
                    .accessibilityIdentifier("workshopPaidProfessional.checkStatus")
                if controller.operation?.state.terminal == true {
                    Button { schedule(controller.offerAcknowledge(displayed)) } label: { professionalText("acknowledge") }
                        .buttonStyle(.cy(.secondary, .l, fullWidth: false))
                } else {
                    professionalText("cancelMeaning")
                    Toggle(isOn: $cancelConfirmed) { professionalText("confirmCancel") }.tint(CYDS.Tone.success)
                    Button(role: .destructive) { schedule(controller.offerCancelPending(displayed)) } label: { professionalText("cancelPending") }
                        .buttonStyle(.cy(.destructive, .l, fullWidth: false))
                        .disabled(!cancelConfirmed)
                        .accessibilityIdentifier("workshopPaidProfessional.cancelPending")
                }
            } header: { professionalText("operation") }
        }
    }
    private func fact(_ key: String, _ value: String) -> some View {
        LabeledContent(professionalLabel(key, locale: locale), value: value)
    }
    private func schedule(_ action: WorkshopPaidProfessionalController.Action?) {
        guard isVisible, scenePhase == .active, let action else { return }; ownedTask?.cancel(); ownedTask = Task { await action() }
    }
}
private func professionalLabel(_ key: String, locale: Locale) -> String {
    String(localized: LocalizedStringResource(String.LocalizationValue(stringLiteral: "workshopPaidProfessional." + key), table: "WorkshopPaidProfessional", locale: locale))
}
/// mp-states r3: one reason line per issue, shared by the issue Section and the unavailable failure row.
private func issueKey(_ issue: WorkshopPaidProfessionalIssue) -> String {
    if issue == .disabled { return "notConfigured" }
    if issue == .storageUnavailable || issue == .pendingConflict { return "storageBlocked" }
    return "unavailable"
}
private func professionalText(_ key: String) -> Text { Text(LocalizedStringKey("workshopPaidProfessional." + key), tableName: "WorkshopPaidProfessional") }


/// A visit owns only a historical identifier; current ownership is always fetched separately.
@MainActor final class WorkshopGeneratedDetailSelection: Identifiable {
    let id = UUID()
    let templateID: MemberPlayTemplateID
    let operation: WorkshopPaidProfessionalOperation
    let reader: OwnedMemberTemplateReader?
    let revision: UUID
    private(set) var live = true
    init(templateID: MemberPlayTemplateID, operation: WorkshopPaidProfessionalOperation, reader: OwnedMemberTemplateReader? = nil, revision: UUID = UUID()) {
        self.templateID = templateID; self.operation = operation; self.reader = reader; self.revision = revision
    }
    func retire() { live = false }
}
@MainActor struct WorkshopGeneratedDetailSheet: View {
    let selection: WorkshopGeneratedDetailSelection
    let controller: WorkshopPaidProfessionalController
    let appearance: WorkshopPaidProfessionalAppearance
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Group {
            if let reader = selection.reader {
            MemberTemplateDetailView(id: selection.templateID,
                reader: WorkshopGeneratedTemplateReader(base: reader) {
                    selection.live && selection.revision == controller.generatedDetailRevision && controller.generatedTemplateID(appearance, expected: selection.operation) == Int64(selection.templateID.rawValue)
                })
                .id(selection.id)
                .toolbar { ToolbarItem(placement: .primaryAction) {
                    NavigationLink {
                        OwnedTemplateConfigurationView(
                            host: reader.configurationHost(id: selection.templateID, acceptsResult: isCurrentReceipt),
                            id: selection.templateID)
                            .id(selection.id)
                    } label: { Text("templateOwnerConfig.open") }
                        .disabled(!isCurrentReceipt() || !reader.isConfigured)
                        .accessibilityIdentifier("workshopPaidProfessional.generatedDetail.configuration")
                } }
            } else { Text("memberTemplate.notConfigured") }
            }
                .toolbar { ToolbarItem(placement: .cancellationAction) {
                    Button("action.close") { selection.retire(); dismiss() }
                        .accessibilityIdentifier("workshopPaidProfessional.generatedDetail.close")
                } }
        }.onDisappear { selection.retire() }
    }
    private func isCurrentReceipt() -> Bool {
        selection.live && selection.revision == controller.generatedDetailRevision
            && controller.generatedTemplateID(appearance, expected: selection.operation) == Int64(selection.templateID.rawValue)
    }
}
/// Read-only adapter: the base owns the independent read approval and verifies both template ID
/// and member ID. The extra fence prevents a stale receipt or dismissed visit from disclosing it.
@MainActor final class WorkshopGeneratedTemplateReader: MemberTemplateReading {
    let base: OwnedMemberTemplateReader
    let current: () -> Bool
    init(base: OwnedMemberTemplateReader, current: @escaping () -> Bool) { self.base = base; self.current = current }
    var scope: UUID { base.scope }
    var isAuthenticated: Bool { base.isAuthenticated }
    var isConfigured: Bool { current() && base.isConfigured }
    func memberTemplate(id: MemberPlayTemplateID) async throws -> MemberTemplateDetail {
        guard current() else { throw APIError.notConfigured }
        let value = try await base.memberTemplate(id: id, acceptsResult: current)
        guard !Task.isCancelled, current(), value.id == id else { throw CancellationError() }
        return value
    }
}

/// Optional injection keeps standalone screens and fixtures safe and unconfigured by default.
/// The normal account entry supplies only the independently authorized owned-template reader.
typealias WorkshopGeneratedTemplateReaderFactory = @MainActor @Sendable () -> OwnedMemberTemplateReader?
private struct WorkshopGeneratedTemplateReaderFactoryKey: EnvironmentKey {
    static let defaultValue: WorkshopGeneratedTemplateReaderFactory? = nil
}
extension EnvironmentValues {
    var workshopGeneratedTemplateReaderFactory: WorkshopGeneratedTemplateReaderFactory? {
        get { self[WorkshopGeneratedTemplateReaderFactoryKey.self] }
        set { self[WorkshopGeneratedTemplateReaderFactoryKey.self] = newValue }
    }
}
