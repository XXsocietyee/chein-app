import SwiftUI
import CoreLocation

@MainActor
private final class TemplateCompassHeadingSampler: NSObject, ObservableObject, @preconcurrency CLLocationManagerDelegate {
    @Published var liveDegrees: Int?
    @Published var isCapturing = false
    @Published var statusText: LocalizedStringKey?

    private var manager: CLLocationManager?
    private var pendingCapture: ((Int) -> Void)?

    private func activeManager() -> CLLocationManager {
        if let manager { return manager }
        let created = CLLocationManager()
        created.delegate = self
        created.headingFilter = 1
        manager = created
        return created
    }

    func captureCurrentHeading(onCapture: @escaping (Int) -> Void) {
        guard CLLocationManager.headingAvailable() else {
            statusText = "templateCompass.status.unsupported"
            return
        }
        statusText = nil
        pendingCapture = onCapture
        let locationManager = activeManager()
        if let heading = locationManager.heading, heading.headingAccuracy >= 0 {
            let degrees = normalizedDegrees(heading.trueHeading >= 0 ? heading.trueHeading : heading.magneticHeading)
            liveDegrees = degrees
            onCapture(degrees)
            pendingCapture = nil
            statusText = "templateCompass.status.captured \(degrees)"
            return
        }
        isCapturing = true
        locationManager.startUpdatingHeading()
    }

    func stop() {
        isCapturing = false
        pendingCapture = nil
        manager?.stopUpdatingHeading()
        manager?.delegate = nil
        manager = nil
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let raw = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        let accurate = newHeading.headingAccuracy >= 0
        Task { @MainActor [weak self] in
            guard let self else { return }
            let degrees = self.normalizedDegrees(raw)
            self.liveDegrees = degrees
            if accurate, let pending = self.pendingCapture {
                pending(degrees)
                self.pendingCapture = nil
                self.isCapturing = false
                self.statusText = "templateCompass.status.captured \(degrees)"
                self.manager?.stopUpdatingHeading()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.isCapturing = false
            self.pendingCapture = nil
            self.statusText = "templateCompass.status.failed"
            self.manager?.stopUpdatingHeading()
        }
    }

    private func normalizedDegrees(_ value: CLLocationDirection) -> Int {
        guard value.isFinite else { return 0 }
        let rounded = Int(value.rounded()) % 360
        return rounded < 0 ? rounded + 360 : rounded
    }
}

@MainActor struct TemplateMiniGameConfigurationView: View {
    @ObservedObject var model: TemplateAuthoringModel
    let game: TemplateAdvancedGame
    @StateObject private var headingSampler = TemplateCompassHeadingSampler()
    @State private var presetTick = 0

    private var section: String { game.section }

    private static let compassPresets: [(label: String, degrees: Int)] = [
        ("templateCompass.preset.north", 0),
        ("templateCompass.preset.east", 90),
        ("templateCompass.preset.south", 180),
        ("templateCompass.preset.west", 270)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            if game.isReasoning {
                mpField("prompt", "prompt", multiline: true)
                Text(LocalizedStringKey("playkitAuthor.instructions." + game.rawValue))
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                if game == .sort {
                    TemplateAuthoringField("maxAttempts", text: binding("maxAttempts"))
                    sortEditor
                } else if game == .match {
                    matchEditor
                } else {
                    classifyEditor
                }
            } else {
                mpField("kicker", "kicker")
                if game == .compass {
                    compassControls
                } else {
                    mpField("seconds", "seconds")
                }
                TemplateAuthoringField("xp", text: binding("xp"))
            }

            Divider()

            NavigationLink {
                TemplateMiniGamePreviewView(draft: model.draft.advanced, game: game)
            } label: {
                HStack(spacing: CYDS.Space.x2) {
                    Image(systemName: "play.circle.fill")
                        .cyText(.bodyMedium)
                        .foregroundStyle(CYDS.Tone.link)
                    Text("playkitAuthor.preview")
                        .cyText(.bodyMedium, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.link)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .cyText(.caption, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text3)
                }
                .padding(.vertical, CYDS.Space.x1)
            }
            .buttonStyle(.plain)
            .disabled(!model.draft.advanced.miniGameIssues(game).isEmpty)
        }
        .onDisappear { headingSampler.stop() }
        .sensoryFeedback(.selection, trigger: presetTick)
    }

    @ViewBuilder
    private var compassControls: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            mpField("bearing", "bearing")

            Button {
                presetTick += 1
                headingSampler.captureCurrentHeading { degrees in
                    model.draft.advanced.set(section, "bearing", .string(String(degrees)))
                }
            } label: {
                HStack(spacing: CYDS.Space.x2) {
                    Image(systemName: "safari.fill")
                        .cyText(.bodyMedium)
                        .foregroundStyle(CYDS.Tone.text)
                    Text(LocalizedStringKey(headingSampler.isCapturing ? "templateCompass.capturing" : "templateCompass.capture"))
                        .cyText(.bodyMedium, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                    Spacer(minLength: 0)
                    if let live = headingSampler.liveDegrees {
                        Text(verbatim: "\(live)°")
                            .cyText(.numericBody)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
                .padding(.horizontal, CYDS.Space.x4)
                .frame(minHeight: CYDS.Size.touch)
                .cyGlass(in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("templateCompass.captureHeading")

            HStack(spacing: CYDS.Space.x2) {
                ForEach(Self.compassPresets, id: \.degrees) { preset in
                    let isSelected = model.draft.advanced.text(section, "bearing") == String(preset.degrees)
                    Button {
                        presetTick += 1
                        model.draft.advanced.set(section, "bearing", .string(String(preset.degrees)))
                    } label: {
                        Text(LocalizedStringKey(preset.label))
                            .cyText(.caption, weight: isSelected ? .semibold : .medium)
                            .foregroundStyle(isSelected ? CYDS.Tone.onAccent : CYDS.Tone.text)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 36)
                            .background(isSelected ? CYDS.Tone.accent : CYDS.Tone.raised, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            if let statusText = headingSampler.statusText {
                Text(statusText)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
            }

            TemplateAuthoringField("tolerance", text: binding("tolerance"))
            mpField("holdSeconds", "holdSeconds")
            mpField("compassHint", "hint", multiline: true)
        }
    }

    /// MP card copy per game (`TemplateAdvancedGameMPCopy`, mp-publish-b); `key` is the field's copy key, `storage` the wire key.
    private func mpField(_ key: String, _ storage: String, multiline: Bool = false) -> some View {
        TemplateAuthoringField(
            key,
            text: binding(storage),
            multiline: multiline,
            label: TemplateAdvancedGameMPCopy.label(section: section, key: key),
            prompt: TemplateAdvancedGameMPCopy.prompt(section: section, key: key)
        )
    }

    private func binding(_ key: String) -> Binding<String> {
        .init(
            get: { model.draft.advanced.text(section, key) },
            set: { model.draft.advanced.set(section, key, .string($0)) }
        )
    }

    private func rows(_ field: String) -> [TemplateAuthoringJSON] {
        model.draft.advanced.rows(section, field)
    }

    private func rowField(_ field: String, index: Int) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            let values = rows(field)
            if values.indices.contains(index) {
                Text(verbatim: values[index].object?["id"]?.string ?? "")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                TextField(
                    text: .init(
                        get: {
                            let current = rows(field)
                            return current.indices.contains(index) ? current[index].object?["label"]?.string ?? "" : ""
                        },
                        set: { model.draft.advanced.setRow(section, field, index: index, key: "label", text: $0) }
                    ),
                    prompt: TemplateAdvancedGameMPCopy.prompt(section: section, key: field).map { Text(LocalizedStringKey($0)) },
                    axis: .vertical
                ) {
                    Text("playkitAuthor.rowLabel")
                }
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .padding(.horizontal, CYDS.Space.x3)
                .padding(.vertical, CYDS.Space.x2)
                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            }
        }
    }

    @ViewBuilder private var sortEditor: some View {
        let items = rows("items")
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, _ in
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    rowField("items", index: index)
                    HStack(spacing: CYDS.Space.x3) {
                        Button {
                            model.draft.advanced.moveRow(section, "items", from: index, to: index - 1)
                        } label: {
                            Label("playkit.sort.up", systemImage: "arrow.up")
                                .cyText(.caption, weight: .medium)
                                .foregroundStyle(index == 0 ? CYDS.Tone.text3 : CYDS.Tone.text2)
                        }
                        .buttonStyle(.plain)
                        .disabled(index == 0)

                        Button {
                            model.draft.advanced.moveRow(section, "items", from: index, to: index + 1)
                        } label: {
                            Label("playkit.sort.down", systemImage: "arrow.down")
                                .cyText(.caption, weight: .medium)
                                .foregroundStyle(index == items.count - 1 ? CYDS.Tone.text3 : CYDS.Tone.text2)
                        }
                        .buttonStyle(.plain)
                        .disabled(index == items.count - 1)

                        Spacer(minLength: 0)

                        Button(role: .destructive) {
                            model.draft.advanced.removeRow(section, "items", index: index)
                        } label: {
                            Text("playkitAuthor.remove")
                                .cyText(.caption, weight: .medium)
                                .foregroundStyle(items.count <= 2 ? CYDS.Tone.text3 : CYDS.Tone.danger)
                        }
                        .buttonStyle(.plain)
                        .disabled(items.count <= 2)
                    }
                }
                .padding(CYDS.Space.x3)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            }

            Button {
                model.draft.advanced.appendRow(section, "items", prefix: "item", maximum: 8)
            } label: {
                Label(
                    LocalizedStringKey(TemplateAdvancedGameMPCopy.label(section: section, key: "add") ?? "playkitAuthor.addItem"),
                    systemImage: "plus.circle"
                )
                .cyText(.bodyCompact, weight: .medium)
                .foregroundStyle(items.count >= 8 ? CYDS.Tone.text3 : CYDS.Tone.link)
            }
            .buttonStyle(.plain)
            .disabled(items.count >= 8)
        }
    }

    @ViewBuilder private var matchEditor: some View {
        let left = rows("left")
        let right = rows("right")
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            ForEach(0..<max(left.count, right.count), id: \.self) { index in
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    HStack {
                        Text(verbatim: "#\(index + 1)")
                            .cyText(.caption, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text3)
                        Spacer(minLength: 0)
                        Button(role: .destructive) {
                            model.draft.advanced.removeRow(section, "left", index: index)
                            model.draft.advanced.removeRow(section, "right", index: index)
                        } label: {
                            Text("playkitAuthor.removePair")
                                .cyText(.caption, weight: .medium)
                                .foregroundStyle(min(left.count, right.count) <= 2 ? CYDS.Tone.text3 : CYDS.Tone.danger)
                        }
                        .buttonStyle(.plain)
                        .disabled(min(left.count, right.count) <= 2)
                    }
                    HStack(alignment: .top, spacing: CYDS.Space.x2) {
                        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                            Text("playkitAuthor.left").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                            rowField("left", index: index)
                        }
                        Image(systemName: "link")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3)
                            .padding(.top, CYDS.Space.x6)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                            Text("playkitAuthor.right").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                            rowField("right", index: index)
                        }
                    }
                }
                .padding(CYDS.Space.x3)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            }

            if left.count != right.count {
                Button {
                    let target = min(6, max(left.count, right.count))
                    while rows("left").count < target { model.draft.advanced.appendRow(section, "left", prefix: "left", maximum: 6) }
                    while rows("right").count < target { model.draft.advanced.appendRow(section, "right", prefix: "right", maximum: 6) }
                } label: {
                    Text("playkitAuthor.balancePairs")
                        .cyText(.bodyCompact, weight: .medium)
                        .foregroundStyle(CYDS.Tone.link)
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    model.draft.advanced.appendRow(section, "left", prefix: "left", maximum: 6)
                    model.draft.advanced.appendRow(section, "right", prefix: "right", maximum: 6)
                } label: {
                    Label("playkitAuthor.addPair", systemImage: "plus.circle")
                        .cyText(.bodyCompact, weight: .medium)
                        .foregroundStyle(left.count >= 6 ? CYDS.Tone.text3 : CYDS.Tone.link)
                }
                .buttonStyle(.plain)
                .disabled(left.count >= 6)
            }
        }
    }

    @ViewBuilder private var classifyEditor: some View {
        let bins = rows("bins")
        let items = rows("items")
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Text(LocalizedStringKey(TemplateAdvancedGameMPCopy.label(section: section, key: "bins") ?? "playkitAuthor.categories"))
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)

            ForEach(Array(bins.enumerated()), id: \.offset) { index, _ in
                HStack(alignment: .center, spacing: CYDS.Space.x2) {
                    rowField("bins", index: index)
                    Button(role: .destructive) {
                        model.draft.advanced.removeRow(section, "bins", index: index)
                    } label: {
                        Text("playkitAuthor.remove")
                            .cyText(.caption, weight: .medium)
                            .foregroundStyle(bins.count <= 2 ? CYDS.Tone.text3 : CYDS.Tone.danger)
                    }
                    .buttonStyle(.plain)
                    .disabled(bins.count <= 2)
                }
                .padding(CYDS.Space.x3)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            }

            Button {
                model.draft.advanced.appendRow(section, "bins", prefix: "bin", maximum: 4)
            } label: {
                Label("playkitAuthor.addCategory", systemImage: "plus.circle")
                    .cyText(.bodyCompact, weight: .medium)
                    .foregroundStyle(bins.count >= 4 ? CYDS.Tone.text3 : CYDS.Tone.link)
            }
            .buttonStyle(.plain)
            .disabled(bins.count >= 4)

            Divider()

            Text(LocalizedStringKey(TemplateAdvancedGameMPCopy.label(section: section, key: "items") ?? "playkitAuthor.items"))
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)

            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    rowField("items", index: index)
                    if let id = item.object?["id"]?.string {
                        HStack {
                            Text("playkitAuthor.correctCategory")
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text2)
                            Spacer(minLength: 0)
                            Picker("playkitAuthor.correctCategory", selection: Binding(
                                get: { model.draft.advanced.value[section]?.object?["answer"]?.object?[id]?.string ?? "" },
                                set: { model.draft.advanced.setClassification(itemID: id, binID: $0) }
                            )) {
                                Text("playkit.choose").tag("")
                                ForEach(Array(bins.enumerated()), id: \.offset) { _, bin in
                                    if let key = bin.object?["id"]?.string {
                                        Text(verbatim: bin.object?["label"]?.string ?? key).tag(key)
                                    }
                                }
                            }
                            .labelsHidden()
                            .tint(CYDS.Tone.link)
                        }
                    }
                    Button(role: .destructive) {
                        model.draft.advanced.removeRow(section, "items", index: index)
                    } label: {
                        Text("playkitAuthor.remove")
                            .cyText(.caption, weight: .medium)
                            .foregroundStyle(items.count <= 2 ? CYDS.Tone.text3 : CYDS.Tone.danger)
                    }
                    .buttonStyle(.plain)
                    .disabled(items.count <= 2)
                }
                .padding(CYDS.Space.x3)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            }

            Button {
                model.draft.advanced.appendRow(section, "items", prefix: "item", maximum: 10)
            } label: {
                Label("playkitAuthor.addItem", systemImage: "plus.circle")
                    .cyText(.bodyCompact, weight: .medium)
                    .foregroundStyle(items.count >= 10 ? CYDS.Tone.text3 : CYDS.Tone.link)
            }
            .buttonStyle(.plain)
            .disabled(items.count >= 10)
        }
    }
}

@MainActor struct TemplateMiniGamePreviewView: View {
    let draft: TemplateAdvancedDraft
    let game: TemplateAdvancedGame
    @State private var previewPayload: [String: PlayWireValue]?
    private var segment: PlayWireValue? { try? draft.miniPreviewSegment(game) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x5) {
                if let segment, let kind = PlayKitScreenKind(rawValue: game.section) {
                    if game.isReasoning {
                        if let prompt = segment["prompt"].text {
                            Text(verbatim: prompt)
                                .cyText(.sectionTitle)
                                .foregroundStyle(CYDS.Tone.text)
                        }
                        PlayKitReasoningForm(kind: kind, segment: segment, enabled: true, onDirty: {}, requestReview: { _, payload, _ in previewPayload = payload })
                        if let previewPayload {
                            Text("playkitAuthor.previewPayload")
                                .cyText(.cardTitle)
                                .foregroundStyle(CYDS.Tone.text)
                            PlayKitPayloadReadback(payload: previewPayload)
                        }
                    } else {
                        PlayKitSensorChallengeView(kind: kind, segment: segment, enabled: false, active: false, onDirty: {}, requestReview: { _, _, _ in })
                    }
                } else {
                    Text("playkit.configurationInvalid")
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }
            .padding(CYDS.Space.pageX)
        }
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .cyTransparentEdgeNav()
        .navigationTitle(Text("playkitAuthor.preview"))
        .navigationBarTitleDisplayMode(.inline)
        .privacySensitive()
    }
}
