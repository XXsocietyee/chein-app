import SwiftUI
import Combine

@MainActor final class TemplateAdditionalSampleBrowserController: ObservableObject {
    struct Presentation: Identifiable {
        let id = UUID()
        let sample: TemplateAdditionalSamplePreview
        let source: Data
        let metadata: UUID
        let media: UUID
    }
    private let model: TemplateAuthoringModel
    private var owner: TemplateAuthoringSession?
    private var identity: TemplateAuthoringIdentity?
    private var generation = UUID(), active = false
    private(set) var isVisible = false
    private var sceneActive = false
    private var observations: [AnyCancellable] = []
    @Published private(set) var presentation: Presentation?
    @Published private(set) var unavailable = false
    init(model: TemplateAuthoringModel) {
        self.model = model
        observations.append(model.objectWillChange.sink { [weak self] _ in
            // Retire before the new model value arrives; the sheet observes this controller.
            self?.close()
        })
        observations.append(model.$draft.dropFirst().sink { [weak self] draft in
            guard let self, let current = self.presentation else { return }
            if current.source != TemplateSamplePreview.snapshot(draft) { self.close() }
        })
        observations.append(Publishers.CombineLatest(model.$busy, model.$review).dropFirst().sink { [weak self] value in
            if value.0 || value.1 != nil { self?.close() }
        })
    }
    var canBrowse: Bool {
        isVisible && sceneActive && active && model.canEdit && !model.busy && model.review == nil && owner != nil &&
        owner == model.coordinator.session && identity == model.coordinator.identity
    }
    var visiblePresentation: Presentation? {
        guard canBrowse, let current = presentation,
              current.source == TemplateSamplePreview.snapshot(model.draft),
              current.metadata == model.metadataGeneration, current.media == model.mediaReviewGeneration else { return nil }
        return current
    }
    // A retained NavigationStack parent may receive scene/media events while hidden.
    // Visibility belongs to this whole destination, never to its lazy rows or owned sheet.
    func viewAppeared(sceneIsActive: Bool) {
        isVisible = true; sceneActive = sceneIsActive
        guard sceneActive else { retire(); return }
        // A repeated visible appearance must not close an already presented sample sheet.
        if !active { reload() }
    }
    func viewDisappeared() { isVisible = false; retire() }
    func sceneChanged(isActive: Bool) {
        let becameActive = !sceneActive && isActive
        sceneActive = isActive
        guard isVisible && sceneActive else { retire(); return }
        if becameActive || !active { reload() }
    }
    func mediaChanged(sceneIsActive: Bool) {
        sceneActive = sceneIsActive
        reload() // The reload guard keeps a hidden or inactive destination retired.
    }
    func reload() {
        guard isVisible && sceneActive else { retire(); return }
        close(); owner = model.coordinator.session; identity = model.coordinator.identity
        active = model.canReadStoryDraft; unavailable = false
    }
    func retire() { close(); active = false }
    func openAction(_ choice: TemplateAdditionalSamplePreview.Choice) -> () -> Void {
        let token = generation, source = TemplateSamplePreview.snapshot(model.draft)
        let metadata = model.metadataGeneration, media = model.mediaReviewGeneration
        return { [weak self] in
            guard let self, self.canBrowse, self.presentation == nil, self.generation == token,
                  metadata == self.model.metadataGeneration, media == self.model.mediaReviewGeneration,
                  let source, source == TemplateSamplePreview.snapshot(self.model.draft) else { return }
            self.generation = UUID()
            guard let sample = TemplateAdditionalSamplePreview(self.model.draft.advanced, choice: choice) else { self.unavailable = true; return }
            self.unavailable = false; self.presentation = .init(sample: sample, source: source, metadata: metadata, media: media)
        }
    }
    func close(expected: UUID? = nil) {
        if let expected, presentation?.id != expected { return }
        generation = UUID(); presentation = nil
    }
    func closeAction(_ id: UUID) -> () -> Void { { [weak self] in self?.close(expected: id) } }
    var presentationBinding: Binding<Presentation?> {
        let expected = presentation?.id
        return .init(get: { [weak self] in
            guard let self, let expected, let current = self.visiblePresentation,
                  current.id == expected else { return nil }
            return current
        }, set: { [weak self] value in
            if value == nil, let expected { self?.close(expected: expected) }
        })
    }
}

@MainActor struct TemplateAdditionalSampleBrowserView: View {
    @ObservedObject var model: TemplateAuthoringModel
    @StateObject private var controller: TemplateAdditionalSampleBrowserController
    @Environment(\.scenePhase) private var scenePhase
    init(model: TemplateAuthoringModel) {
        self.model = model; _controller = StateObject(wrappedValue: .init(model: model))
    }
    var body: some View {
        DiscoverLiquidForm {
            Section {
                NavigationLink { TemplateReactionRehearsalView(model: model, mode: .sourceExample) } label: { Label("templateReaction.sample", systemImage: "bolt.fill") }
                    .disabled(!controller.canBrowse).accessibilityIdentifier("templateReaction.openSample")
            }
            Section {
                NavigationLink { TemplateTimerRehearsalView(model: model, kind: .countdown, mode: .sourceExample) } label: { Label("templateTimer.sample.countdown", systemImage: "timer") }
                    .disabled(!controller.canBrowse).accessibilityIdentifier("templateTimer.openSample.countdown")
                NavigationLink { TemplateTimerRehearsalView(model: model, kind: .stopwatch, mode: .sourceExample) } label: { Label("templateTimer.sample.stopwatch", systemImage: "stopwatch") }
                    .disabled(!controller.canBrowse).accessibilityIdentifier("templateTimer.openSample.stopwatch")
            }
            Section {
                NavigationLink { TemplateCoinFlipRehearsalView(model: model, mode: .sourceExample) } label: { Label("templateCoin.sample", systemImage: "circle.lefthalf.filled") }
                    .disabled(!controller.canBrowse).accessibilityIdentifier("templateCoin.openSample")
            }
            Section { Text("templateSampleCoverage.scope").font(.footnote).foregroundStyle(.secondary) }
            if controller.unavailable { Section { Label("templateSampleCoverage.unavailable", systemImage: "exclamationmark.triangle").foregroundStyle(CYColor.warningText) } }
            ForEach(TemplateAdditionalSamplePreview.Choice.allCases) { choice in
                Section(LocalizedStringKey(choice.labelKey)) {
                    if choice == .pricePair { Text("templateSampleCoverage.nameOnly").font(.footnote).foregroundStyle(.secondary) }
                    Button(action: controller.openAction(choice)) { Label("templateSamples.preview", systemImage: "play.circle") }
                        .disabled(!controller.canBrowse || controller.presentation != nil)
                        .accessibilityIdentifier("templateSampleCoverage.preview." + choice.rawValue)
                    NavigationLink {
                        if let family = choice.family { TemplateCreatorConfigurationView(model: model, family: family) }
                        else { TemplateAdvancedGameConfigurationView(model: model, game: .dice) }
                    } label: { Label("templateSamples.configure", systemImage: "slider.horizontal.3") }
                        .disabled(!controller.canBrowse)
                        .accessibilityIdentifier("templateSampleCoverage.configure." + choice.rawValue)
                }
            }
        }.formStyle(.grouped).navigationTitle(Text("templateSampleCoverage.open")).navigationBarTitleDisplayMode(.inline)
            .cySheet(item: controller.presentationBinding) { item in
                Group {
                    NavigationStack { TemplateAdditionalSamplePresentationView(controller: controller, presentationID: item.id) }
                }
                .presentationDetents([.large]).presentationDragIndicator(.visible)
            }
            .onAppear { controller.viewAppeared(sceneIsActive: scenePhase == .active) }
            .onDisappear { controller.viewDisappeared() }
            .onChange(of: model.mediaReviewGeneration) { _, _ in
                controller.mediaChanged(sceneIsActive: scenePhase == .active)
            }
            .onChange(of: scenePhase) { _, phase in controller.sceneChanged(isActive: phase == .active) }
    }
}

@MainActor private struct TemplateAdditionalSamplePresentationView: View {
    @ObservedObject var controller: TemplateAdditionalSampleBrowserController
    let presentationID: UUID
    var body: some View {
        Group {
            if let item = controller.visiblePresentation, item.id == presentationID {
                VStack(spacing: CYSpacing.sm) {
                    Text("templateSamples.previewScope").font(.footnote).foregroundStyle(.secondary).padding(.horizontal)
                    Text("templateSamples.filled \(item.sample.filledFields.count)").font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                    if let family = item.sample.choice.family {
                        if family == .pricePair { Text("templateSampleCoverage.nameOnly").font(.footnote).foregroundStyle(.secondary) }
                        TemplateCreatorRehearsalView(draft: item.sample.draft, family: family).id(item.id)
                    } else if item.sample.choice == .d20 {
                        TemplateD20RehearsalView(draft: item.sample.draft).id(item.id)
                    } else { TemplateD6SourceSampleView(draft: item.sample.draft).id(item.id) }
                }
            }
        }.toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("templateAuthor.close", action: controller.closeAction(presentationID))
                    .accessibilityIdentifier("templateSampleCoverage.close")
            }
        }.onDisappear { controller.close(expected: presentationID) }.privacySensitive()
    }
}

/// Immutable adapter for the existing D6 core; the original model-bound D6 page is untouched.
@MainActor private struct TemplateD6SourceSampleView: View {
    let draft: TemplateAdvancedDraft
    @State private var sample: TemplateD6Rehearsal.Sample?
    private var configuration: TemplateD6Rehearsal? { try? TemplateD6Rehearsal(draft: draft) }
    var body: some View {
        DiscoverLiquidForm {
            if let configuration {
                Section {
                    Text(verbatim: configuration.kicker)
                    Button {
                        sample = try? configuration.sample(pips: configuration.diceCount == 2 ? [5, 4] : [5])
                    } label: { Label("templateD6.showSample", systemImage: "dice") }
                    .accessibilityIdentifier("templateSampleCoverage.dice.show")
                } header: { Text("templateSampleCoverage.fixedDice") }
                if let sample {
                    Section("templateD6.sampleResult") {
                        Text(verbatim: sample.pips.map(String.init).joined(separator: " + ")).cyText(.dataXL)
                        LabeledContent("playkit.dice.total", value: String(sample.total)).monospacedDigit()
                        if let action = sample.action { Text(verbatim: action) }
                        else { Text("templateD6.sumOnly").font(.footnote).foregroundStyle(.secondary) }
                    }
                }
                Section {
                    Button("creator.reset") { sample = nil }.accessibilityIdentifier("templateSampleCoverage.dice.reset")
                }
            } else { Text("templateSampleCoverage.unavailable") }
        }.formStyle(.grouped).navigationTitle(Text("templateSampleCoverage.choice.dice")).navigationBarTitleDisplayMode(.inline)
    }
}
