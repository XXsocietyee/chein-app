import SwiftUI

typealias WorkshopPaidInstalledTextControllerFactory = @MainActor (WorkshopPaidInstalledTextReference) -> WorkshopPaidInstalledTextController?

/// Visible on an actual installed receipt. The reference is minted synchronously by the live
/// install/history controller; a delayed callback cannot borrow a later presentation.
@MainActor struct WorkshopPaidInstalledTextEntry: View {
    let makeReference: @MainActor () -> WorkshopPaidInstalledTextReference?
    let makeController: WorkshopPaidInstalledTextControllerFactory
    @State private var presentation: WorkshopPaidInstalledTextPresentation
    init(makeReference: @escaping @MainActor () -> WorkshopPaidInstalledTextReference?, makeController: @escaping WorkshopPaidInstalledTextControllerFactory,
         presentation: WorkshopPaidInstalledTextPresentation? = nil) {
        self.makeReference = makeReference; self.makeController = makeController
        _presentation = State(initialValue: presentation ?? WorkshopPaidInstalledTextPresentation())
    }
    private var presented: Binding<WorkshopPaidInstalledTextPresentation.Selection?> {
        let expected = presentation.selection?.id
        return Binding(get: { presentation.selection?.id == expected ? presentation.selection : nil },
                       set: { presentation.replace($0, expected: expected) })
    }
    var body: some View {
        Button {
            presentation.open(makeReference: makeReference, makeController: makeController)
        } label: { Label { paidText("entry") } icon: { Image(systemName: "doc.text.magnifyingglass") } }
        .accessibilityIdentifier("workshopPaidInstalledText.entry")
        if presentation.unavailable { paidText("notConfigured").font(.footnote).fixedSize(horizontal: false, vertical: true) }
        // v3 §10.1: the 原文 / 已安装 comparison switches inside this pop-up, so it is a floating card
        // (drag down, tap outside, or the bar's Close); drag up grows it into a full page.
        Color.clear.frame(height: 0)
            .cyCardSheet(isPresented: presentedFlag, expandable: true) {
                if let captured = presented.wrappedValue {
                    CYFloatingCard {
                        WorkshopPaidInstalledTextView(controller: captured.controller, appearance: captured.appearance) {
                            presentation.dismiss(captured)
                        }.id(captured.id)
                        .frame(minHeight: 480)
                    } footer: {
                        EmptyView()
                    }
                }
            }
    }
    private var presentedFlag: Binding<Bool> {
        let item = presented
        return Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })
    }
}
@MainActor struct WorkshopPaidInstalledTextView: View {
    let controller: WorkshopPaidInstalledTextController
    let appearance: WorkshopPaidInstalledTextAppearance
    let onClose: () -> Void
    @State private var ownedTask: Task<Void, Never>?
    @State private var showsInstalled = false
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        let displayed = appearance
        NavigationStack {
            Form {
                Section { paidText("scope").fixedSize(horizontal: false, vertical: true) }
                if scenePhase != .active {
                    // Hide before any asynchronous cancellation or permission observer runs.
                    paidText("loading")
                } else if controller.phase == .invalidated {
                    paidText(controller.issue == .disabled ? "notConfigured" : "sessionChanged")
                } else if controller.phase == .loading {
                    CYSkeleton(variant: .formSection, labelText: paidText("loading")).listRowBackground(Color.clear)
                } else if let content = controller.content {
                    Section {
                        paidFact("version", content.version)
                        paidFact("purchasedVersion", content.purchasedVersionID)
                        paidFact("installedCopy", String(content.ownedDraftID))
                        paidText("unchangedCopy").fixedSize(horizontal: false, vertical: true)
                        paidText("modeUnresolved").fixedSize(horizontal: false, vertical: true)
                    } header: { paidText("provenance") }
                    Section {
                        Picker(selection: $showsInstalled) {
                            paidText("original").tag(false)
                            paidText("installed").tag(true)
                        } label: { paidText("comparison") }
                            .cyAdaptiveSegmented()
                        let fields = showsInstalled ? content.installedFields : content.sourceFields
                        ForEach(WorkshopPaidInstalledTextFields.names, id: \.self) { name in
                            if let value = fields[name] {
                                DisclosureGroup {
                                    if value.isEmpty {
                                        Text("workshopPaid.emptyField")
                                            .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                                    } else {
                                        Text(verbatim: value).fixedSize(horizontal: false, vertical: true)
                                    }
                                } label: { paidText("field." + name) }
                            }
                        }
                    } header: { paidText("protectedFields") }
                    Section {
                        paidFact("termsVersion", content.termsVersion)
                        paidText("opaqueTerms").fixedSize(horizontal: false, vertical: true)
                        paidText("perpetualVersion").fixedSize(horizontal: false, vertical: true)
                        paidText("noRedistribution").fixedSize(horizontal: false, vertical: true)
                        paidText(content.rights.adaptation == .localAdaptation ? "adaptationAllowed" : "adaptationNotGranted")
                            .fixedSize(horizontal: false, vertical: true)
                    } header: { paidText("frozenTerms") }
                    Section { paidText("materializationRequired").fixedSize(horizontal: false, vertical: true) }
                } else if controller.phase == .unavailable {
                    Section {
                        paidText(controller.issue == .disabled ? "notConfigured" : "unavailable").fixedSize(horizontal: false, vertical: true)
                        Button { schedule(controller.offerReload(displayed)) } label: { Text("workshopPaidInstalledText.retry", tableName: "WorkshopPaidInstalledText") }
                            .accessibilityIdentifier("workshopPaidInstalledText.retry")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .cyLiquidCanvas()
            .privacySensitive()
            .navigationTitle(String(localized: LocalizedStringResource("workshopPaidInstalledText.title", table: "WorkshopPaidInstalledText", locale: locale))).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) {
                Button { controller.close(displayed); ownedTask?.cancel(); onClose() } label: { paidText("close") }
                    .accessibilityIdentifier("workshopPaidInstalledText.close")
            } }
        }
        .onAppear {
            let action = controller.appear(displayed)
            if scenePhase == .active { schedule(action) }
            else { controller.suspend(displayed); ownedTask?.cancel() }
        }
        .onDisappear { controller.close(displayed); ownedTask?.cancel() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { schedule(controller.resume(displayed)) }
            else { controller.suspend(displayed); ownedTask?.cancel() }
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            // Only inspect the captured read grant locally. Never poll an installation/license,
            // replay a writer, or clear an UNKNOWN original request to keep the text visible.
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                guard !Task.isCancelled, controller.refreshVisiblePermission(displayed) else { return }
            }
        }
    }
    private func schedule(_ action: WorkshopPaidInstalledTextController.Action?) {
        guard let action else { return }; ownedTask?.cancel(); ownedTask = Task { await action() }
    }
    private func paidFact(_ key: String, _ value: String) -> some View {
        LabeledContent(paidLabel(key, locale: locale)) {
            Text(verbatim: value).fixedSize(horizontal: false, vertical: true)
        }
    }
}
private func paidLabel(_ key: String, locale: Locale) -> String {
    String(localized: LocalizedStringResource(String.LocalizationValue(stringLiteral: "workshopPaidInstalledText." + key), table: "WorkshopPaidInstalledText", locale: locale))
}
private func paidText(_ key: String) -> Text { Text(LocalizedStringKey("workshopPaidInstalledText." + key), tableName: "WorkshopPaidInstalledText") }
