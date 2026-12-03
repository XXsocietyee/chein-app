import SwiftUI

@MainActor extension TemplateAuthoringModel {
    func selectSensorKind(_ kind: TemplateSensorDraft.Kind) {
        guard canEdit, draft.id == nil, draft.validationMethod.rawValue == 7 else { return }
        var value = draft.sensorDraft ?? .init()
        guard value.canEdit else { return }
        value.select(kind); draft.sensorDraft = value; changed()
    }
    func setSensorInput(_ parameter: TemplateSensorDraft.Parameter, _ text: String) {
        guard canEdit, draft.id == nil, draft.validationMethod.rawValue == 7 else { return }
        var value = draft.sensorDraft ?? .init()
        guard value.canEdit else { return }
        value.set(parameter, text: text); draft.sensorDraft = value; changed()
    }
}

@MainActor struct TemplateSensorDraftConfigurationFields: View {
    @ObservedObject var model: TemplateAuthoringModel
    @FocusState private var focusedParameter: String?
    private var value: TemplateSensorDraft { model.draft.sensorDraft ?? .init() }
    var body: some View {
        if model.canEdit, model.draft.id == nil, model.draft.validationMethod.rawValue == 7 {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                if value.canEdit {
                    HStack {
                        Text("sensorDraft.type")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                        Spacer(minLength: 0)
                        Picker("sensorDraft.type", selection: Binding<String>(get: { value.selectedType ?? "" }, set: {
                            guard let kind = TemplateSensorDraft.Kind(rawValue: $0) else { return }
                            model.selectSensorKind(kind)
                        })) {
                            Text("sensorDraft.choose").tag("")
                            ForEach(TemplateSensorDraft.Kind.allCases) { kind in Text(LocalizedStringKey(kind.labelKey)).tag(kind.rawValue) }
                        }
                        .labelsHidden()
                        .tint(CYDS.Tone.link)
                        .accessibilityIdentifier("sensorDraft.type")
                    }
                    ForEach(value.kind?.parameters ?? [], id: \.rawValue) { parameter in
                        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                            HStack(spacing: CYDS.Space.x2) {
                                Text(LocalizedStringKey(parameter.labelKey))
                                    .cyText(.bodyCompact)
                                    .foregroundStyle(CYDS.Tone.text)
                                Spacer(minLength: CYDS.Space.x2)
                                TextField(LocalizedStringKey(parameter.labelKey), text: Binding(get: { value.input(parameter) }, set: { model.setSensorInput(parameter, $0) }))
                                    .cyText(.numericBody)
                                    .foregroundStyle(CYDS.Tone.text)
                                    .multilineTextAlignment(.trailing)
                                    .focused($focusedParameter, equals: parameter.rawValue)
                                    .keyboardType(.numberPad)
                                    .frame(minWidth: 72, maxWidth: 120)
                                    .padding(.horizontal, CYDS.Space.x3)
                                    .padding(.vertical, CYDS.Space.x2)
                                    .background(CYDS.Tone.raised, in: Capsule())
                                    .accessibilityIdentifier("sensorDraft.input." + parameter.rawValue)
                                    .toolbar {
                                        ToolbarItemGroup(placement: .keyboard) {
                                            if focusedParameter == parameter.rawValue {
                                                Spacer()
                                                Button("action.done") { focusedParameter = nil }
                                                    .accessibilityIdentifier("sensorDraft.keyboardDone")
                                            }
                                        }
                                    }
                            }
                            Text(verbatim: "1…\(parameter.maximum)")
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text3)
                            if value.integer(parameter) == nil {
                                Text("sensorDraft.invalidField")
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.danger)
                            }
                        }
                    }
                } else {
                    Text("sensorDraft.preserved")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("sensorDraft.preserved")
                }
                NavigationLink {
                    TemplateSensorDraftPreviewView(model: model)
                } label: {
                    HStack(spacing: CYDS.Space.x2) {
                        Image(systemName: "play.circle.fill")
                            .cyText(.bodyMedium)
                            .foregroundStyle(CYDS.Tone.link)
                        Text("sensorDraft.preview")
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
                .accessibilityIdentifier("sensorDraft.preview")
            }
        }
    }
}

@MainActor struct TemplateSensorDraftPreviewView: View {
    @ObservedObject var model: TemplateAuthoringModel
    var body: some View {
        List {
            if model.canEdit, model.draft.id == nil, model.draft.validationMethod.rawValue == 7 {
                Section {
                    TemplateSensorDraftPreviewContent(draft: model.draft.sensorDraft ?? .init())
                }
                .listRowBackground(CYDS.Tone.card)
            } else {
                RouteUnavailableState(identifier: "sensorDraft.unavailable", title: Text("sensorDraft.unavailable"))
                    .listRowBackground(Color.clear)
            }
        }
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .cyTransparentEdgeNav()
        .navigationTitle(Text("sensorDraft.preview"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct TemplateSensorDraftPreviewContent: View {
    let draft: TemplateSensorDraft
    var body: some View {
        if !draft.canEdit {
            Text("sensorDraft.preserved")
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityIdentifier("sensorDraft.preview.preserved")
        } else if let kind = draft.kind {
            Text(LocalizedStringKey(kind.labelKey))
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
            ForEach(kind.parameters, id: \.rawValue) { parameter in
                LabeledContent {
                    if draft.input(parameter).isEmpty {
                        Text("sensorDraft.missing")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text3)
                    } else {
                        Text(verbatim: draft.input(parameter))
                            .cyText(.numericBody)
                            .foregroundStyle(CYDS.Tone.text)
                    }
                } label: {
                    Text(LocalizedStringKey(parameter.labelKey))
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("sensorDraft.preview.value." + parameter.rawValue)
                .accessibilityValue(draft.input(parameter).isEmpty ? Text("sensorDraft.missing") : Text(verbatim: draft.input(parameter)))
                if draft.integer(parameter) == nil {
                    Text("sensorDraft.invalidField")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.danger)
                }
            }
            Text(LocalizedStringKey(draft.isValid ? "sensorDraft.valid" : "sensorDraft.invalid"))
                .cyText(.caption, weight: .semibold)
                .foregroundStyle(draft.isValid ? CYDS.Tone.success : CYDS.Tone.danger)
                .accessibilityIdentifier("sensorDraft.preview.status")
        } else {
            Text("sensorDraft.choose")
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text2)
        }
    }
}
