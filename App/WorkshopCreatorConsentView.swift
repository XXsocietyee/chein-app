import SwiftUI

/// Issued by the live owned-CMS row. A later navigation appearance cannot revive an old action.
@MainActor struct WorkshopCreatorConsentSelection: Identifiable, Hashable {
    nonisolated let id = UUID()
    let source: MemberPlayTemplateID
    let appearance = WorkshopCreatorConsentAppearance()
    let pendingAppearance = WorkshopCreatorPendingAppearance()
    nonisolated static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    nonisolated func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
@MainActor struct SessionWorkshopCreatorConsentView: View {
    let selection: WorkshopCreatorConsentSelection
    @EnvironmentObject private var session: AppSession
    @Environment(\.locale) private var locale
    private func creatorString(_ key: String) -> String { workshopCreatorLocalized(key, locale: locale) }
    var body: some View {
        Group {
            if let controller = session.makeWorkshopCreatorPendingController(sourceTemplateId: Int64(selection.source.rawValue)) {
                WorkshopCreatorPendingView(controller: controller, appearance: selection.pendingAppearance)
                    .id(controller.identity)
            } else {
                List {
                    Text(creatorString("workshopCreator.unavailable"))
                    Text(creatorString("workshopCreator.boundary")).foregroundStyle(.secondary)
                }.navigationTitle(creatorString("workshopCreator.title")).navigationBarTitleDisplayMode(.inline).accessibilityIdentifier("workshopCreator.unavailable")
            }
        }.privacySensitive()
    }
}
@MainActor struct WorkshopCreatorConsentView: View {
    let controller: WorkshopCreatorConsentController
    let appearance: WorkshopCreatorConsentAppearance
    var pendingDetail: WorkshopCreatorPendingDetail? = nil
    @State private var task: Task<Void, Never>?
    @State private var isVisible = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    private func creatorString(_ key: String) -> String { workshopCreatorLocalized(key, locale: locale) }
    var body: some View {
        List {
            Section {
                Text(creatorString("workshopCreator.boundary")).foregroundStyle(.secondary)
            }
            if controller.phase == .loading {
                // k60-states #616: the first read is a form-shaped skeleton; the spinner stays for 提交中 only.
                CYSkeleton(variant: .formSection, labelText: Text(verbatim: creatorString("workshopCreator.loading")))
                    .listRowBackground(Color.clear)
            }
            if controller.phase == .submitting { ProgressView { Text(verbatim: creatorString("workshopCreator.loading")) }.frame(maxWidth: .infinity).listRowBackground(Color.clear) }
            if controller.issue == .unauthorized {
                // k60-states #616/#635 (F21): signed out gets a working 登录, not only 请返回后重新进入.
                CYSignInRequiredState(identifier: "workshopCreator.signIn")
                    .listRowBackground(Color.clear)
            } else if let issue = controller.issue {
                Text(creatorString(issueKey(issue))).foregroundStyle(CYColor.dangerText).accessibilityIdentifier("workshopCreator.issue")
            }
            if let pending = controller.pending {
                Section(creatorString("workshopCreator.request")) { Text(verbatim: pending.requestId).font(.footnote).textSelection(.enabled) }
            }
            if let preview = controller.preview {
                Section(creatorString("workshopCreator.exactSource")) {
                    Text(creatorString("workshopCreator.textOnly")).font(.subheadline)
                    ForEach(WorkshopCreatorPreview.fieldOrder, id: \.self) { field in
                        if let value = preview.textFields[field] {
                            LabeledContent {
                                EmptyView()
                            } label: {
                                Text(creatorString("workshopCreator.field." + field))
                                Text(verbatim: value).textSelection(.enabled)
                            }
                        }
                    }
                }
                if !preview.omittedPlanningMetadata.isEmpty {
                    Section(creatorString("workshopCreator.omitted")) {
                        ForEach(preview.omittedPlanningMetadata, id: \.self) { field in Text(creatorString("workshopCreator.omitted." + field)) }
                    }
                }
                Section(creatorString("workshopCreator.selectVersion")) {
                    if controller.targets.isEmpty { Text(creatorString("workshopCreator.noTarget")) }
                    ForEach(controller.targets) { target in
                        Button {
                            controller.select(target, appearance: appearance)
                        } label: {
                            HStack {
                                VStack(alignment: .leading) { Text(verbatim: target.moduleId).foregroundStyle(.primary); Text(verbatim: target.versionId).font(.footnote).foregroundStyle(.secondary) }
                                Spacer()
                                if controller.selected?.id == target.id { Image(systemName: "checkmark").foregroundStyle(.tint).accessibilityHidden(true) }
                            }
                        }.accessibilityAddTraits(controller.selected?.id == target.id ? .isSelected : [])
                        .disabled(controller.phase != .reviewing).accessibilityIdentifier("workshopCreator.target.\(target.id.uuidString)")
                    }
                }
                if let target = controller.selected {
                    Section(creatorString("workshopCreator.fullTerms")) {
                        LabeledContent(creatorString("workshopCreator.offerVersion"), value: target.offerVersion)
                        LabeledContent(creatorString("workshopCreator.termsVersion"), value: target.termsVersion)
                        Text(verbatim: target.termsDocument).textSelection(.enabled)
                    }
                    if let detail = pendingDetail {
                        Section(creatorString("workshopPending.choices")) {
                            LabeledContent(creatorString("workshopPending.priceMinor"), value: String(detail.proposedOffer.priceMinor))
                            LabeledContent(creatorString("workshopPending.currency"), value: detail.proposedOffer.currency)
                            LabeledContent(creatorString("workshopPending.buyerKinds"), value: detail.proposedOffer.buyerKinds.joined(separator: ","))
                            LabeledContent(creatorString("workshopPending.allowedRegions"), value: detail.proposedOffer.terms.allowedRegions.joined(separator: ","))
                            LabeledContent(creatorString("workshopPending.commercialUse"), value: detail.proposedOffer.terms.commercialUse)
                            LabeledContent(creatorString("workshopPending.adaptation"), value: detail.proposedOffer.terms.adaptation)
                            LabeledContent(creatorString("workshopPending.translation"), value: detail.proposedOffer.terms.translation)
                            LabeledContent(creatorString("workshopPending.themeLimit"), value: limit(detail.proposedOffer.terms.themeLimit))
                            LabeledContent(creatorString("workshopPending.merchantLimit"), value: limit(detail.proposedOffer.terms.merchantLimit))
                            LabeledContent(creatorString("workshopPending.runLimit"), value: limit(detail.proposedOffer.terms.runLimit))
                            LabeledContent(creatorString("workshopPending.expiresAt"), value: detail.metadata.expiresAt)
                            Text(creatorString("workshopPending.fixedRestrictions"))
                            Text(creatorString("workshopPending.reviewRequired"))
                        }
                    }
                    Section(creatorString("workshopCreator.scope")) {
                        Text(verbatim: preview.disclosureText).textSelection(.enabled)
                        ForEach(0..<3) { index in
                            Toggle(creatorString("workshopCreator.confirm." + String(index)), isOn: Binding(
                                get: { controller.acknowledgments.contains(index) },
                                set: { controller.acknowledge(index, value: $0, appearance: appearance) }))
                                .disabled(controller.phase != .reviewing).accessibilityIdentifier("workshopCreator.confirm.\(index)")
                        }
                        Button { run(controller.offerConfirm(appearance)) } label: {
                            Text(creatorString("workshopCreator.declare")).frame(maxWidth: .infinity)
                        }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.large)
                            .disabled(!controller.canConfirm).accessibilityIdentifier("workshopCreator.declare")
                    }
                }
            }
            if let receipt = controller.receipt {
                Section(creatorString("workshopCreator.recorded")) {
                    Text(creatorString("workshopCreator.pendingReview"))
                    LabeledContent(creatorString("workshopCreator.package"), value: receipt.consentReference.moduleId)
                    LabeledContent(creatorString("workshopCreator.version"), value: receipt.consentReference.versionId)
                    LabeledContent(creatorString("workshopCreator.record"), value: receipt.consentReference.consentId)
                    Text(verbatim: receipt.declaredAt).font(.footnote)
                    Button(creatorString("workshopCreator.another")) { run(controller.offerAnotherReview(appearance)) }
                        .accessibilityIdentifier("workshopCreator.another")
                }
            }
            if controller.phase != .submitting && controller.phase != .loading && controller.phase != .recorded {
                Button(creatorString(controller.pending == nil ? "workshopCreator.refresh" : "workshopCreator.checkStatus")) { run(controller.offerLoad(appearance)) }
                    .accessibilityIdentifier("workshopCreator.refresh")
            }
        }.navigationTitle(creatorString("workshopCreator.title")).navigationBarTitleDisplayMode(.inline)
            .privacySensitive().accessibilityIdentifier("workshopCreator.review")
            .disabled(scenePhase != .active)
            .onAppear {
                isVisible = true
                let action = controller.appear(appearance)
                if scenePhase == .active { run(action) }
                else { controller.suspend(appearance) }
            }
            .onChange(of: scenePhase) { _, phase in
                guard isVisible else { return }
                if phase == .active { run(controller.resume(appearance)) }
                else { controller.suspend(appearance); task?.cancel(); task = nil }
            }
            .onDisappear { isVisible = false; controller.close(appearance); task?.cancel(); task = nil }
    }
    private func limit(_ value: WorkshopCreatorPendingOffer.Limit) -> String { value.unlimited ? "-1" : String(value.maximum) }
    private func run(_ action: WorkshopCreatorConsentController.Action?) {
        guard isVisible, scenePhase == .active, let action else { return }; task?.cancel(); task = Task { await action() }
    }
    private func issueKey(_ issue: WorkshopCreatorConsentIssue) -> String {
        switch issue {
        case .disabled: return "workshopCreator.unavailable"
        case .unknown, .pending: return "workshopCreator.unknown"
        case .storage: return "workshopCreator.storage"
        case .unauthorized, .stale: return "workshopCreator.changed"
        default: return "workshopCreator.failed"
        }
    }
}
