import SwiftUI
import Combine

@MainActor struct TemplateCreatorConfigurationView: View {
    @ObservedObject var model: TemplateAuthoringModel
    let family: TemplateCreatorFamily
    var embedded: Bool = false

    private var issues: [TemplateCreatorIssue] { model.draft.advanced.creatorIssues(family) }
    private var usesPredictionPlan: Bool { family == .predict && TemplatePredictionPlan(model.draft.advanced).isSupported }
    /// MP `editor-layout.js` `answerRuleRows`: 奖励分 / 次数上限 / 次数用完后 are edited in the editor's 高级设置 group
    /// (`TemplateAuthoringAnswerRuleFields`), so this page leaves them out.
    private var answerRuleFieldIDs: [String] { TemplateCreatorAnswerRules.fieldIDs(family, advanced: model.draft.advanced) }
    private var configurationFields: [TemplateCreatorField] {
        TemplateCreatorSchema.fields(family).filter { field in
            if family == .hiddenObject && field.id == "hotspots" { return false }
            if family == .random && field.id == "items" { return false }
            if usesPredictionPlan && TemplatePredictionPlan.managedFields.contains(field.id) { return false }
            if answerRuleFieldIDs.contains(field.id) { return false }
            return true
        }
    }

    var body: some View {
        if embedded {
            embeddedContent
                .disabled(!model.canEdit)
                .accessibilityIdentifier("creator.form." + family.rawValue)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    TemplateGlassModuleCard {
                        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                            Toggle(
                                "templateAuthor.moduleEnabled",
                                isOn: Binding(
                                    get: { model.draft.advanced.enabled(family.rawValue) },
                                    set: { model.draft.advanced.setCreatorEnabled(family, $0) }
                                )
                            )
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                            .accessibilityHint(Text(LocalizedStringKey(family.providerKey)))
                            Text(LocalizedStringKey(family.providerKey))
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text2)
                                .accessibilityHidden(true)
                        }
                    }
                    if model.draft.advanced.enabled(family.rawValue) {
                        embeddedContent
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x4)
            }
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .cyTransparentEdgeNav()
            .navigationTitle(LocalizedStringKey(family.labelKey))
            .navigationBarTitleDisplayMode(.inline)
            .disabled(!model.canEdit)
            .accessibilityIdentifier("creator.form." + family.rawValue)
        }
    }

    private var embeddedContent: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            TemplateGlassModuleCard(titleKey: family.labelKey) {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    if family == .check {
                        NavigationLink { TemplateCheckPresetView(model: model) } label: {
                            glassLinkRow(systemImage: "slider.horizontal.3") { TemplateCheckPresetEntryLabel() }
                        }
                        .buttonStyle(.plain)
                        Divider()
                    }
                    if family == .scan && TemplateScanResponseConfiguration(model.draft.advanced).isSupported {
                        NavigationLink { TemplateScanResponseEditor(model: model) } label: {
                            glassLinkRow(systemImage: "viewfinder") { Text("templateScan.title") }
                        }
                        .buttonStyle(.plain)
                        Divider()
                        TemplateCreatorFieldsView(
                            model: model,
                            family: family,
                            fields: configurationFields.filter { !TemplateScanResponseConfiguration.managedFields.contains($0.id) },
                            path: []
                        )
                    } else {
                        TemplateCreatorFieldsView(model: model, family: family, fields: configurationFields, path: [])
                    }
                    if family == .random {
                        TemplateRandomCardList(model: model)
                    }
                    if family == .hiddenObject {
                        Divider()
                        TemplateHiddenObjectScene(model: model)
                    }
                    if usesPredictionPlan {
                        Divider()
                        NavigationLink { TemplatePredictionPlanEditor(model: model) } label: {
                            glassLinkRow(systemImage: "chart.line.uptrend.xyaxis") { Text("templatePrediction.title") }
                        }
                        .buttonStyle(.plain)
                    }
                    Divider()
                    NavigationLink {
                        TemplateCreatorRehearsalView(draft: model.draft.advanced, family: family)
                    } label: {
                        HStack(spacing: CYDS.Space.x2) {
                            Image(systemName: "play.circle.fill")
                                .cyText(.bodyMedium)
                                .foregroundStyle(CYDS.Tone.link)
                            Text("creator.rehearse")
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
                    .disabled(!issues.isEmpty)
                }
            }
            if !issues.isEmpty {
                TemplateGlassModuleCard(titleKey: "templateAuthor.validationTitle") {
                    VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                        ForEach(issues) { issue in
                            Label(LocalizedStringKey(issue.labelKey), systemImage: "exclamationmark.circle")
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.danger)
                        }
                    }
                }
            }
        }
    }

    private func glassLinkRow<LabelContent: View>(systemImage: String, @ViewBuilder label: () -> LabelContent) -> some View {
        HStack(spacing: CYDS.Space.x2) {
            Image(systemName: systemImage)
                .cyText(.bodyMedium)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityHidden(true)
            label()
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .cyText(.caption, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text3)
        }
        .padding(.vertical, CYDS.Space.x1)
    }
}

@MainActor struct TemplateCreatorFieldsView: View {
    @ObservedObject var model: TemplateAuthoringModel
    let family: TemplateCreatorFamily
    let fields: [TemplateCreatorField]
    let path: [TemplateCreatorPath]
    @ViewBuilder var body: some View {
        if TemplateChoiceMemory.isOptionPath(family, path) {
            let memory = TemplateChoiceMemory(model.draft.advanced, family: family, optionPath: path)
            if memory.isSupported {
                TemplateChoiceMemoryFields(model: model, family: family, optionPath: path).id(memory.scopeFingerprint)
            }
        }
        ForEach(fields) { field in
            if family == .multiplayer, path.isEmpty, ["roles", "turnOrder"].contains(field.id), TemplateMultiplayerPlan(model.draft.advanced).isSupported {
                if field.id == "roles" {
                    NavigationLink("templateTeam.title") { TemplateMultiplayerPlanEditor(model: model) }
                }
            } else {
                TemplateCreatorFieldView(model: model, family: family, field: field, path: path + [.field(field.id)])
            }
        }
    }
}

@MainActor private struct TemplateCreatorFieldView: View {
    @ObservedObject var model: TemplateAuthoringModel
    let family: TemplateCreatorFamily
    let field: TemplateCreatorField
    let path: [TemplateCreatorPath]
    static let units: [String: EditorUnit] = ["xp": .points, "seconds": .seconds, "durationSeconds": .seconds, "limitSeconds": .seconds]
    private var current: TemplateAuthoringJSON { model.draft.advanced.creatorValue(family, path: path) ?? field.initial }
    private var object: [String: TemplateAuthoringJSON] { model.draft.advanced.creatorValue(family, path: Array(path.dropLast()))?.object ?? [:] }
    private func write(_ entry: TemplateAuthoringJSON?) { model.draft.advanced.setCreatorValue(family, path: path, entry: entry) }
    private var text: Binding<String> { Binding(get: {
        if let value = current.string { return value }
        if let value = current.number { return value.rounded() == value ? String(format: "%.0f", value) : String(value) }
        return ""
    }, set: { write(.string($0)) }) }
    private var rows: [TemplateAuthoringJSON] { current.array ?? [] }
    private var hidden: Bool {
        if family == .blindTaste && field.id == "options" && path == [.field("options")] && TemplateBlindOptions(model.draft.advanced).isSupported { return true }
        if family == .qa && field.id == "options" && object["mode"]?.string != "PICK" { return true }
        if family == .qa && field.id == "correct" && TemplateQAAnswerSelection(model.draft.advanced).isSupported { return true }
        if family == .qa && field.id == "answerText" && object["mode"]?.string != "TYPE" { return true }
        if family == .profile && path.count > 1 {
            if ["options", "override"].contains(field.id) && object["kind"]?.string == "text" { return true }
            if field.id == "maxLength" && object["kind"]?.string == "pick" { return true }
            if field.id == "required" && object["kind"] != nil { return true }
        }
        if field.id == "var" && ["ADD_TAG", "HAS_TAG", "NODE_COMPLETED"].contains(object["op"]?.string ?? "") { return true }
        if field.id == "nodeId" && object["op"]?.string != "NODE_COMPLETED" { return true }
        if field.id == "value" && object["op"]?.string == "NODE_COMPLETED" { return true }
        if family == .hiddenObject && field.id == "r" { return true }
        if family == .photoCheck && path == [.field("frameOpacity")] && TemplatePhotoFrameConfiguration(model.draft.advanced).isSupported { return true }
        if family == .compare && field.id == "effects" { return true }
        if family == .photoCheck && path.count == 1 && ["cardTitle", "cardStyle"].contains(field.id) && object["mode"]?.string != "CARD" { return true }
        if let step = branchStep {
            if ["outcomeCode", "outcomeLabel"].contains(field.id) && !step.terminal { return true }
            if field.id == "options" && step.terminal { return true }
        }
        return false
    }
    var body: some View {
        if !hidden {
            if family == .blindTaste && field.id == "answerKey" && path == [.field("answerKey")] {
                TemplateBlindOptionFields(model: model)
                if !TemplateBlindOptions(model.draft.advanced).isSupported { control.accessibilityIdentifier("creator.field.blindTaste.answerKey") }
            } else if family == .qa && field.id == "multi" && path == [.field("multi")] {
                if model.draft.advanced.text("qa", "mode") == "PICK" {
                    TemplateQAAnswerFields(model: model)
                    if !TemplateQAAnswerSelection(model.draft.advanced).isSupported { control.accessibilityIdentifier("creator.field.qa.multi") }
                }
            } else if family == .compare && field.id == "maxAttempts" {
                Toggle("creator.compare.limitAttempts", isOn: Binding(get: { current != .null }, set: { write($0 ? .number(3) : nil) }))
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityIdentifier("creator.compare.limitAttempts")
                if current != .null { control.accessibilityIdentifier("creator.field.compare.maxAttempts") }
                else { Text("creator.compare.unlimited").cyText(.caption).foregroundStyle(CYDS.Tone.text2) }
            } else if usesProfileRows {
                profileRows.accessibilityIdentifier("creator.field.profile." + field.id)
            } else if field.id == "kind", let index = profileQuestionIndex, profileComposition.isSupported {
                TemplateProfileKindFields(model: model, questionIndex: index).id(profileComposition.questions[index].key)
                if profileComposition.questions[index].kind == "pick" {
                    NavigationLink("templateProfileOverride.title") { TemplateProfileOverrideEditor(model: model, questionKey: profileComposition.questions[index].key) }
                }
            } else { control.accessibilityIdentifier("creator.field." + family.rawValue + "." + field.id) }
        }
    }
    @ViewBuilder private var control: some View {
        switch field.kind {
        case .text(let max, let required, _):
            if family == .photoCheck, path == [.field("frameUrl")], TemplatePhotoFrameConfiguration(model.draft.advanced).isSupported {
                NavigationLink { TemplatePhotoFrameEditor(model: model) } label: {
                    HStack {
                        Text("templateFrame.title").cyText(.body).foregroundStyle(CYDS.Tone.text)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text3)
                    }
                    .padding(.vertical, CYDS.Space.x1)
                }
                .buttonStyle(.plain)
            } else {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text(LocalizedStringKey(field.labelKey))
                        .cyText(.caption, weight: .medium)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityHidden(true)
                    if let promptKey = TemplateCreatorSchema.prompt(field, family: family, mode: object["mode"]?.string) {
                        TextField(LocalizedStringKey(field.labelKey), text: text, prompt: Text(LocalizedStringKey(promptKey)), axis: .vertical)
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                            .textInputAutocapitalization(.never)
                            .padding(.horizontal, CYDS.Space.x3)
                            .padding(.vertical, CYDS.Space.x2)
                            .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                    } else {
                        TextField(LocalizedStringKey(field.labelKey), text: text, axis: .vertical)
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                            .textInputAutocapitalization(.never)
                            .padding(.horizontal, CYDS.Space.x3)
                            .padding(.vertical, CYDS.Space.x2)
                            .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                    }
                    HStack {
                        if required { Text("creator.required") }
                        Spacer()
                        Text(verbatim: "\(text.wrappedValue.utf16.count)/\(max)")
                            .monospacedDigit()
                            .accessibilityLabel(Text("a11y.value.characters \(Int(text.wrappedValue.utf16.count)) \(Int(max))"))
                    }
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                }
            }
        case .number(let min, let max, let integer):
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                HStack(spacing: CYDS.Space.x2) {
                    Text(LocalizedStringKey(field.labelKey))
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text)
                    Spacer(minLength: CYDS.Space.x2)
                    TextField(LocalizedStringKey(field.labelKey), text: text)
                        .cyText(.numericBody)
                        .foregroundStyle(CYDS.Tone.text)
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.numbersAndPunctuation)
                        .frame(minWidth: 72, maxWidth: 120)
                        .padding(.horizontal, CYDS.Space.x3)
                        .padding(.vertical, CYDS.Space.x2)
                        .background(CYDS.Tone.raised, in: Capsule())
                    // Design hand-off r1 CF-47 / CF-48: unit as a suffix; 积分 is the only currency.
                    if let unit = TemplateCreatorFieldView.units[field.id] {
                        EditorKitText.text(unit.key)
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
                HStack(spacing: CYDS.Space.x2) {
                    if max < 1e15 {
                        Text(verbatim: "\(min.formatted()) … \(max.formatted())")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3)
                    }
                    if integer {
                        Text("creator.integer")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3)
                    }
                }
                if family == .hiddenObject && ["x", "y"].contains(field.id) {
                    Slider(value: Binding(get: { current.number ?? 0.5 }, set: { write(.number($0)) }), in: 0...1)
                        .accessibilityLabel(Text(LocalizedStringKey(field.labelKey)))
                }
                if family == .photoCheck && field.id == "minConfidence" {
                    Slider(value: Binding(get: { current.number ?? 60 }, set: { write(.number($0.rounded())) }), in: 0...100, step: 5)
                        .accessibilityLabel(Text(LocalizedStringKey(field.labelKey)))
                }
            }
        case .choice(let choices):
            HStack {
                Text(LocalizedStringKey(field.labelKey))
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer(minLength: 0)
                Picker(LocalizedStringKey(field.labelKey), selection: text) {
                    ForEach(choices, id: \.self) { value in
                        Text(LocalizedStringKey("creator.choice." + (value.isEmpty ? "empty" : value))).tag(value)
                    }
                }
                .labelsHidden()
                .tint(CYDS.Tone.link)
            }
        case .toggle:
            if field.id == "terminal", let index = branchStepIndex, let step = branchStep {
                TemplateBranchTerminalFields(model: model, stepIndex: index).id(step.id)
            } else {
                Toggle(LocalizedStringKey(field.labelKey), isOn: Binding(get: { current.bool }, set: { write(.bool($0)) }))
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
            }
        case .stateValue:
            TextField(LocalizedStringKey(["ADD_TAG", "HAS_TAG"].contains(object["op"]?.string ?? "") ? "creator.field.tagValue" : field.labelKey), text: text)
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .textInputAutocapitalization(.never)
                .padding(.horizontal, CYDS.Space.x3)
                .padding(.vertical, CYDS.Space.x2)
                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        case .object(let fields):
            if field.id == "override" {
                Toggle(LocalizedStringKey(field.labelKey), isOn: Binding(get: { current.object != nil }, set: { write($0 ? .object(TemplateCreatorSchema.defaults(fields)) : nil) }))
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
            }
            if current.object != nil {
                NavigationLink {
                    ScrollView {
                        TemplateGlassModuleCard {
                            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                                TemplateCreatorFieldsView(model: model, family: family, fields: fields, path: path)
                            }
                        }
                        .padding(CYDS.Space.pageX)
                    }
                    .background(CYDS.Tone.bg.ignoresSafeArea())
                    .cyTransparentEdgeNav()
                    .navigationTitle(LocalizedStringKey(field.labelKey))
                    .navigationBarTitleDisplayMode(.inline)
                } label: {
                    HStack {
                        Text(LocalizedStringKey(field.labelKey)).cyText(.body).foregroundStyle(CYDS.Tone.text)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text3)
                    }
                    .padding(.vertical, CYDS.Space.x1)
                }
                .buttonStyle(.plain)
            }
        case .rows(let fields, let minimum, let maximum, _):
            if family == .hiddenObject, path == [.field("hotspots")] {
                EmptyView()
            } else if TemplateEffectList.isEffectPath(family, path), TemplateEffectList(model.draft.advanced, family: family, path: path).isSupported {
                NavigationLink { TemplateEffectListView(model: model, family: family, path: path, titleKey: field.labelKey) } label: {
                    countRowLabel(field.labelKey, count: rows.count)
                }
                .buttonStyle(.plain)
            } else {
                NavigationLink {
                    if family == .pricePair, path == [.field("items")], TemplatePictureChoices(model.draft.advanced).isSupported {
                        TemplatePictureChoiceEditor(model: model)
                    } else {
                        List {
                            ForEach(rows.indices, id: \.self) { index in
                                NavigationLink {
                                    ScrollView {
                                        TemplateGlassModuleCard {
                                            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                                                TemplateCreatorFieldsView(model: model, family: family, fields: fields, path: path + [.index(index)])
                                            }
                                        }
                                        .padding(CYDS.Space.pageX)
                                    }
                                    .background(CYDS.Tone.bg.ignoresSafeArea())
                                    .cyTransparentEdgeNav()
                                    .navigationTitle(LocalizedStringKey(field.labelKey))
                                    .navigationBarTitleDisplayMode(.inline)
                                } label: {
                                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                        Text(verbatim: rowLabel(index)).cyText(.body).foregroundStyle(CYDS.Tone.text)
                                        Text(verbatim: "\(index + 1)").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                                    }
                                }
                                .listRowBackground(CYDS.Tone.card)
                            }
                            .onDelete { indexes in var copy = rows; for index in indexes.sorted(by: >) { copy.remove(at: index) }; write(.array(copy)) }
                            .onMove { source, destination in var copy = rows; copy.move(fromOffsets: source, toOffset: destination); write(.array(copy)) }
                            Group {
                                if family == .branch, path == [.field("steps")], branchComposition.isSupported {
                                    TemplateBranchAddRowButton(model: model)
                                } else if field.id == "options", let index = branchStepIndex, let step = branchStep {
                                    TemplateBranchAddRowButton(model: model, stepIndex: index).id(step.id)
                                } else {
                                    Button { model.draft.advanced.addCreatorRow(family, path: path, field: field) } label: {
                                        if family == .random && field.id == "items" { Text("creator.random.addCard.title") } else { Text("creator.add") }
                                    }
                                        .accessibilityIdentifier(family == .random && field.id == "items" ? "creator.random.addCard" : "creator.add")
                                        .foregroundStyle(rows.count >= maximum ? CYDS.Tone.text3 : CYDS.Tone.link)
                                        .disabled(rows.count >= maximum)
                                }
                                Text(verbatim: "\(rows.count) / \(minimum)…\(maximum)").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                            }
                            .listRowBackground(CYDS.Tone.card)
                        }
                        .scrollContentBackground(.hidden)
                        .background(CYDS.Tone.bg.ignoresSafeArea())
                        .cyTransparentEdgeNav()
                        .toolbar { EditButton() }
                        .navigationTitle(LocalizedStringKey(field.labelKey))
                        .navigationBarTitleDisplayMode(.inline)
                    }
                } label: {
                    countRowLabel(field.labelKey, count: rows.count)
                }
                .buttonStyle(.plain)
            }
        case .strings(_, let max, let length): stringRows(max: max, length: length)
        case .poems:
            NavigationLink {
                if family == .dailySign, TemplateDailyPoemPool(model.draft.advanced).isSupported {
                    TemplateDailyPoemEditor(model: model)
                } else {
                    List {
                        ForEach(rows.indices, id: \.self) { index in
                            NavigationLink {
                                ScrollView {
                                    TemplateGlassModuleCard {
                                        TemplateCreatorFieldView(model: model, family: family, field: .init("poemLines", .strings(min: 1, max: 4, length: 24), .array([])), path: path + [.index(index)])
                                    }
                                    .padding(CYDS.Space.pageX)
                                }
                                .background(CYDS.Tone.bg.ignoresSafeArea())
                                .cyTransparentEdgeNav()
                                .navigationTitle("creator.field.poemLines")
                                .navigationBarTitleDisplayMode(.inline)
                            } label: {
                                Text(verbatim: (rows[index].array ?? []).compactMap(\.string).joined(separator: " / "))
                                    .cyText(.body)
                                    .foregroundStyle(CYDS.Tone.text)
                            }
                            .listRowBackground(CYDS.Tone.card)
                        }
                        .onDelete { indexes in var copy = rows; for index in indexes.sorted(by: >) { copy.remove(at: index) }; write(.array(copy)) }
                        // Design hand-off r1 CF-60: every list editor reorders by drag.
                        .onMove { source, destination in var copy = rows; copy.move(fromOffsets: source, toOffset: destination); write(.array(copy)) }
                        Button("creator.add") { var copy = rows; copy.append(.array([.string("")])); write(.array(copy)) }
                            .foregroundStyle(rows.count >= 60 ? CYDS.Tone.text3 : CYDS.Tone.link)
                            .disabled(rows.count >= 60)
                            .listRowBackground(CYDS.Tone.card)
                    }
                    .scrollContentBackground(.hidden)
                    .background(CYDS.Tone.bg.ignoresSafeArea())
                    .cyTransparentEdgeNav()
                    .navigationTitle(LocalizedStringKey(field.labelKey))
                    .navigationBarTitleDisplayMode(.inline)
                }
            } label: {
                countRowLabel(field.labelKey, count: rows.count)
            }
            .buttonStyle(.plain)
        }
    }

    private func countRowLabel(_ key: String, count: Int) -> some View {
        HStack(spacing: CYDS.Space.x2) {
            Text(LocalizedStringKey(key))
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
            Spacer(minLength: 0)
            Text(verbatim: "\(count)")
                .cyText(.caption, weight: .semibold)
                .monospacedDigit()
                .foregroundStyle(CYDS.Tone.text2)
                .padding(.horizontal, CYDS.Space.x2)
                .padding(.vertical, CYDS.Space.x1)
                .background(CYDS.Tone.raised, in: Capsule())
            Image(systemName: "chevron.right")
                .cyText(.caption, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text3)
        }
        .padding(.vertical, CYDS.Space.x1)
    }

    private var branchComposition: TemplateBranchComposition { .init(model.draft.advanced) }
    private var branchStepIndex: Int? {
        guard family == .branch, path.count == 3, path[0] == .field("steps"), case .index(let index) = path[1] else { return nil }
        return index
    }
    private var branchStep: TemplateBranchComposition.Step? {
        guard let index = branchStepIndex, branchComposition.isSupported, branchComposition.steps.indices.contains(index) else { return nil }
        return branchComposition.steps[index]
    }
    private func rowLabel(_ index: Int) -> String {
        let row = rows[index].object ?? [:]
        return ["label", "title", "name", "line", "key", "id", "op", "url"].compactMap { row[$0]?.string }.first(where: { !$0.isEmpty }) ?? String(index + 1)
    }
    private var profileComposition: TemplateProfileQuestionComposition { .init(model.draft.advanced) }
    private var profileQuestionIndex: Int? {
        guard family == .profile, path.count == 3, path[0] == .field("questions"), case .index(let index) = path[1],
              profileComposition.questions.indices.contains(index) else { return nil }
        return index
    }
    private var usesProfileRows: Bool {
        family == .profile && profileComposition.isSupported &&
            (path == [.field("questions")] || (field.id == "options" && profileQuestionIndex != nil))
    }
    @ViewBuilder private var profileRows: some View {
        if case .rows(let fields, _, _, _) = field.kind {
            NavigationLink {
                TemplateProfileQuestionRowsEditor(model: model, questionIndex: profileQuestionIndex) { index in
                    ScrollView {
                        TemplateGlassModuleCard {
                            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                                TemplateCreatorFieldsView(model: model, family: family, fields: fields, path: path + [.index(index)])
                            }
                        }
                        .padding(CYDS.Space.pageX)
                    }
                    .background(CYDS.Tone.bg.ignoresSafeArea())
                    .cyTransparentEdgeNav()
                    .navigationTitle(LocalizedStringKey(field.labelKey))
                    .navigationBarTitleDisplayMode(.inline)
                }
            } label: {
                countRowLabel(field.labelKey, count: rows.count)
            }
            .buttonStyle(.plain)
        }
    }
    private func stringRows(max: Int, length: Int) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text(LocalizedStringKey(field.labelKey))
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
            ForEach(rows.indices, id: \.self) { index in
                HStack(spacing: CYDS.Space.x2) {
                    TextField(LocalizedStringKey(field.labelKey), text: Binding(get: { rows.indices.contains(index) ? rows[index].string ?? "" : "" }, set: { value in var copy = rows; guard copy.indices.contains(index) else { return }; copy[index] = .string(value); write(.array(copy)) }))
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text)
                        .padding(.horizontal, CYDS.Space.x3)
                        .padding(.vertical, CYDS.Space.x2)
                        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                    Button { var copy = rows; guard copy.indices.contains(index) else { return }; copy.remove(at: index); write(.array(copy)) } label: {
                        Image(systemName: "minus.circle")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.danger)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("creator.remove")
                }
            }
            Button { var copy = rows; copy.append(.string("")); write(.array(copy)) } label: {
                Label("creator.add", systemImage: "plus.circle")
                    .cyText(.bodyCompact, weight: .medium)
                    .foregroundStyle(rows.count >= max ? CYDS.Tone.text3 : CYDS.Tone.link)
            }
            .buttonStyle(.plain)
            .disabled(rows.count >= max)
            Text(verbatim: "≤ \(max) × \(length)")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text3)
        }
    }
}

// Local editor conveniences; the existing check schema remains authoritative.
enum TemplateCheckLuckChoice: String, CaseIterable, Identifiable, Hashable {
    case off, high, low, both
    var id: String { rawValue }
}

struct TemplateCheckPresetConfiguration {
    enum Step: String, CaseIterable, Hashable {
        case high, low, hurt, severe
        var label: String {
            switch self {
            case .high: return "High luck +1"
            case .low: return "Low luck -1"
            case .hurt: return "Injured -1"
            case .severe: return "Severely injured -1"
            }
        }
        var condition: [String: TemplateAuthoringJSON] {
            let variable = self == .high || self == .low ? "sys.luck" : "sys.hp"
            let threshold = self == .low ? 0 : self == .hurt ? 6 : 3
            return ["var": .string(variable), "op": .string(self == .high ? "GTE" : "LTE"), "value": .number(Double(threshold))]
        }
        var row: TemplateAuthoringJSON {
            .object(["label": .string(label), "value": .number(self == .high ? 1 : -1), "when": .object(condition)])
        }
    }
    let original: TemplateAdvancedDraft
    let rows: [TemplateAuthoringJSON]
    let isSupported: Bool
    let luck: TemplateCheckLuckChoice
    let hpLadder: Bool
    private let managed: [Int: Step]

    init(_ original: TemplateAdvancedDraft) {
        self.original = original
        let fields = original.value["check"]?.object
        rows = fields?["mods"]?.array ?? []
        var supported = fields?["enabled"] == .bool(true)
            && (fields?["mods"] == nil || fields?["mods"]?.array != nil)
            && original.creatorIssues(.check).allSatisfy { !$0.path.hasPrefix("mods") }
        var found: [Int: Step] = [:]
        var seen = Set<Step>()
        for (index, row) in rows.enumerated() {
            if let step = Step.allCases.first(where: { $0.row == row }) {
                if !seen.insert(step).inserted { supported = false }
                found[index] = step
            } else if let object = row.object {
                // A familiar label or condition does not grant ownership of a custom row.
                let condition = object["when"]?.object ?? [:]
                if Step.allCases.contains(where: { step in
                    object["label"]?.string == step.label ||
                    (condition["var"] == step.condition["var"] && condition["op"] == step.condition["op"] &&
                     condition["value"]?.number == step.condition["value"]?.number)
                }) { supported = false }
            }
        }
        let partialLadder = seen.contains(.hurt) != seen.contains(.severe)
        if partialLadder { supported = false }
        managed = found; isSupported = supported
        switch (seen.contains(.high), seen.contains(.low)) {
        case (true, true): luck = .both
        case (true, false): luck = .high
        case (false, true): luck = .low
        case (false, false): luck = .off
        }
        hpLadder = seen.contains(.hurt) && seen.contains(.severe)
    }

    func applying(luck: TemplateCheckLuckChoice, hpLadder: Bool) -> TemplateAdvancedDraft? {
        guard isSupported else { return nil }
        var selected = Set<Step>()
        if luck == .high || luck == .both { selected.insert(.high) }
        if luck == .low || luck == .both { selected.insert(.low) }
        if hpLadder { selected.formUnion([.hurt, .severe]) }
        var result: [TemplateAuthoringJSON] = []
        for (index, row) in rows.enumerated() {
            if let step = managed[index] {
                if selected.remove(step) != nil { result.append(row) }
            } else { result.append(row) }
        }
        for step in Step.allCases where selected.contains(step) { result.append(step.row) }
        guard result.count <= 16 else { return nil }
        var next = original
        if !result.isEmpty || original.value["check"]?.object?["mods"] != nil {
            next.set("check", "mods", .array(result))
        }
        guard next.creatorIssues(.check).allSatisfy({ !$0.path.hasPrefix("mods") }) else { return nil }
        return next
    }

    static func modifier(in draft: TemplateAdvancedDraft, hp: Int, luck: Int) -> Int? {
        guard draft.value["check"]?.object?["enabled"] == .bool(true),
              draft.creatorIssues(.check).allSatisfy({ !$0.path.hasPrefix("mods") }) else { return nil }
        var sample = TemplateRootSampleState(); sample.values["sys.hp"] = hp; sample.values["sys.luck"] = luck
        var total = 0
        for row in draft.rows("check", "mods") {
            guard let object = row.object, let condition = object["when"]?.object,
                  let amount = object["value"]?.integer else { return nil }
            if TemplateAuthorCondition(condition).matches(sample: sample) { total += amount }
        }
        return total
    }
}

@MainActor final class TemplateCheckPresetController: ObservableObject {
    private let model: TemplateAuthoringModel
    private var observation: AnyCancellable?
    private var generation = UUID(), metadata = UUID(), media = UUID()
    private var owner: TemplateAuthoringSession?
    private var identity: TemplateAuthoringIdentity?
    private var source: Data?
    private(set) var isVisible = false
    private var sceneActive = false
    @Published private(set) var configuration: TemplateCheckPresetConfiguration?
    @Published private(set) var luck: TemplateCheckLuckChoice = .off
    @Published private(set) var hpLadder = false
    @Published private(set) var didApply = false

    init(model: TemplateAuthoringModel) {
        self.model = model
        observation = model.objectWillChange.sink { [weak self] _ in self?.retire() }
    }
    private var canLoad: Bool { isVisible && sceneActive && model.canEdit && !model.busy && model.review == nil }
    private var isCurrent: Bool {
        canLoad && owner != nil && owner == model.coordinator.session && identity == model.coordinator.identity &&
        metadata == model.metadataGeneration && media == model.mediaReviewGeneration &&
        source != nil && source == TemplateSamplePreview.snapshot(model.draft)
    }
    var visibleConfiguration: TemplateCheckPresetConfiguration? { isCurrent ? configuration : nil }
    var preview: TemplateAdvancedDraft? { visibleConfiguration?.applying(luck: luck, hpLadder: hpLadder) }
    var canApply: Bool { preview.map { $0 != model.draft.advanced } ?? false }
    func viewAppeared(sceneIsActive: Bool) {
        isVisible = true; sceneActive = sceneIsActive
        guard sceneActive else { retire(); return }
        if configuration == nil { reload() }
    }
    func viewDisappeared() { isVisible = false; retire() }
    func sceneChanged(isActive: Bool) {
        let becameActive = !sceneActive && isActive; sceneActive = isActive
        guard isVisible && sceneActive else { retire(); return }
        if becameActive { reload() }
    }
    func reload() {
        retire()
        guard canLoad, let bytes = TemplateSamplePreview.snapshot(model.draft) else { return }
        owner = model.coordinator.session; identity = model.coordinator.identity
        metadata = model.metadataGeneration; media = model.mediaReviewGeneration; source = bytes
        let config = TemplateCheckPresetConfiguration(model.draft.advanced)
        configuration = config; luck = config.luck; hpLadder = config.hpLadder
    }
    func retire() {
        generation = UUID(); source = nil; owner = nil; identity = nil
        configuration = nil; luck = .off; hpLadder = false; didApply = false
    }
    var luckBinding: Binding<TemplateCheckLuckChoice> {
        let stamp = generation
        return .init(get: { [weak self] in
            guard let self, self.generation == stamp, self.visibleConfiguration?.isSupported == true else { return .off }
            return self.luck
        }, set: { [weak self] value in
            guard let self, self.generation == stamp, self.visibleConfiguration?.isSupported == true else { return }
            self.luck = value; self.didApply = false
        })
    }
    var hpBinding: Binding<Bool> {
        let stamp = generation
        return .init(get: { [weak self] in
            guard let self, self.generation == stamp, self.visibleConfiguration?.isSupported == true else { return false }
            return self.hpLadder
        }, set: { [weak self] value in
            guard let self, self.generation == stamp, self.visibleConfiguration?.isSupported == true else { return }
            self.hpLadder = value; self.didApply = false
        })
    }
    func applyAction() -> () -> Void {
        let stamp = generation
        return { [weak self] in
            guard let self, self.generation == stamp, self.canApply, let next = self.preview else { return }
            let owner = self.owner, identity = self.identity
            var draft = self.model.draft; draft.advanced = next
            self.model.draft = draft; self.model.changed()
            guard self.canLoad, self.model.coordinator.session == owner, self.model.coordinator.identity == identity else { return }
            self.reload(); self.didApply = true
        }
    }
    func cancelAction(_ dismiss: @escaping () -> Void) -> () -> Void {
        let stamp = generation, owner = model.coordinator.session, identity = model.coordinator.identity
        return { [weak self] in
            guard let self, self.isVisible, self.sceneActive, self.generation == stamp,
                  self.model.coordinator.session == owner, self.model.coordinator.identity == identity else { return }
            self.retire(); dismiss()
        }
    }
    func reloadAction() -> () -> Void {
        let stamp = generation, owner = model.coordinator.session, identity = model.coordinator.identity
        return { [weak self] in
            guard let self, self.generation == stamp, self.model.coordinator.session == owner,
                  self.model.coordinator.identity == identity else { return }
            self.reload()
        }
    }
}

enum TemplateCheckPresetText {
    case title, scope, luck, off, high, low, both, ladder, warning, retained, unsupported, preview, apply, applied, cancel, reload
    func value(_ locale: Locale) -> String {
        appLocalized(String.LocalizationValue(stringLiteral: "templateCheckPreset." + String(describing: self)), locale: locale)
    }
}

@MainActor struct TemplateCheckPresetEntryLabel: View {
    @Environment(\.locale) private var locale
    var body: some View { Text(verbatim: TemplateCheckPresetText.title.value(locale)) }
}

@MainActor struct TemplateCheckPresetView: View {
    @ObservedObject var model: TemplateAuthoringModel
    @StateObject private var controller: TemplateCheckPresetController
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss
    init(model: TemplateAuthoringModel) {
        self.model = model; _controller = StateObject(wrappedValue: .init(model: model))
    }
    private func text(_ key: TemplateCheckPresetText) -> String { key.value(locale) }
    private func luckText(_ choice: TemplateCheckLuckChoice) -> String {
        switch choice {
        case .off: return text(.off)
        case .high: return text(.high)
        case .low: return text(.low)
        case .both: return text(.both)
        }
    }
    var body: some View {
        Form {
            Section {
                Text(verbatim: text(.retained)).cyText(.caption).foregroundStyle(CYDS.Tone.text2)
            } header: {
                Text(verbatim: text(.scope)).cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text2)
            }
            .listRowBackground(CYDS.Tone.card)
            if controller.visibleConfiguration?.isSupported == true {
                Section {
                    Picker(text(.luck), selection: controller.luckBinding) {
                        ForEach(TemplateCheckLuckChoice.allCases) { choice in Text(verbatim: luckText(choice)).tag(choice) }
                    }
                    .tint(CYDS.Tone.link)
                    .accessibilityIdentifier("templateCheckPresets.luck")
                    Toggle(text(.ladder), isOn: controller.hpBinding)
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityIdentifier("templateCheckPresets.hp")
                    Label(text(.warning), systemImage: "info.circle")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                .listRowBackground(CYDS.Tone.card)
                if let draft = controller.preview {
                    Section {
                        ForEach([7, 6, 3], id: \.self) { hp in
                            ForEach([0, 3], id: \.self) { luck in
                                if let amount = TemplateCheckPresetConfiguration.modifier(in: draft, hp: hp, luck: luck) {
                                    LabeledContent("HP \(hp), \(text(.luck)) \(luck)", value: String(amount))
                                        .cyText(.body)
                                        .foregroundStyle(CYDS.Tone.text)
                                }
                            }
                        }
                    } header: {
                        Text(verbatim: text(.preview)).cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text2)
                    }
                    .listRowBackground(CYDS.Tone.card)
                    .accessibilityIdentifier("templateCheckPresets.preview")
                } else {
                    Section {
                        Text(verbatim: text(.unsupported))
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                    .listRowBackground(CYDS.Tone.card)
                }
                Section {
                    Button(action: controller.applyAction()) {
                        Text(verbatim: text(.apply))
                            .cyText(.bodyMedium, weight: .semibold)
                            .foregroundStyle(controller.canApply ? CYDS.Tone.link : CYDS.Tone.text3)
                    }
                    .disabled(!controller.canApply)
                    .accessibilityIdentifier("templateCheckPresets.apply")
                } footer: {
                    if controller.didApply {
                        Text(verbatim: text(.applied))
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.success)
                            .accessibilityIdentifier("templateCheckPresets.applied")
                    }
                }
                .listRowBackground(CYDS.Tone.card)
            } else {
                Section {
                    Text(verbatim: text(.unsupported))
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text2)
                    Button(action: controller.reloadAction()) {
                        Text(verbatim: text(.reload))
                            .cyText(.bodyMedium, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.link)
                    }
                    .accessibilityIdentifier("templateCheckPresets.reload")
                }
                .listRowBackground(CYDS.Tone.card)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .cyTransparentEdgeNav()
        .navigationTitle(Text(verbatim: text(.title)))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(action: controller.cancelAction { dismiss() }) { Text(verbatim: text(.cancel)) }.accessibilityIdentifier("templateCheckPresets.cancel")
            }
        }
        .onAppear { controller.viewAppeared(sceneIsActive: scenePhase == .active) }
        .onDisappear { controller.viewDisappeared() }
        .onChange(of: scenePhase) { _, phase in controller.sceneChanged(isActive: phase == .active) }
    }
}

/// `temp/index.wxml` random items: each card, then 添加卡片. `addRandomItem` appends one row.
@MainActor private struct TemplateRandomCardList: View {
    @ObservedObject var model: TemplateAuthoringModel
    private var field: TemplateCreatorField? { TemplateCreatorSchema.fields(.random).first { $0.id == "items" } }
    private var rows: [TemplateAuthoringJSON] { model.draft.advanced.creatorValue(.random, path: [.field("items")])?.array ?? [] }
    private var cardFields: [TemplateCreatorField] {
        guard let field, case .rows(let fields, _, _, _) = field.kind else { return [] }
        return fields.filter { ["id", "label", "weight", "content"].contains($0.id) }
    }
    private var maximum: Int {
        guard let field, case .rows(_, _, let maximum, _) = field.kind else { return 0 }
        return maximum
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            ForEach(rows.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    HStack {
                        Text("creator.random.cardNumber \(index + 1)")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                        Spacer(minLength: 0)
                        Button { remove(index) } label: {
                            Image(systemName: "xmark")
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityLabel(Text("creator.delete"))
                    }
                    ForEach(cardFields) { card in
                        TemplateCreatorFieldView(model: model, family: .random, field: card, path: [.field("items"), .index(index), .field(card.id)])
                    }
                }
            }
            Button(action: add) {
                HStack(spacing: CYDS.Space.x2) {
                    Image(systemName: "plus")
                        .accessibilityHidden(true)
                    Text("creator.random.addCard.title")
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(rows.count >= maximum ? CYDS.Tone.text3 : CYDS.Tone.link)
            .disabled(rows.count >= maximum)
            .accessibilityIdentifier("creator.random.addCard")
        }
    }
    private func add() {
        guard let field, rows.count < maximum else { return }
        model.draft.advanced.addCreatorRow(.random, path: [.field("items")], field: field)
    }
    private func remove(_ index: Int) {
        var copy = rows
        guard copy.indices.contains(index) else { return }
        copy.remove(at: index)
        model.draft.advanced.setCreatorValue(.random, path: [.field("items")], entry: .array(copy))
    }
}

/// `temp/index.wxml` hidden-object scene. Arm a target, then tap the frame. An unarmed tap does nothing.
@MainActor private struct TemplateHiddenObjectScene: View {
    @ObservedObject var model: TemplateAuthoringModel
    @State private var armed = -1
    @State private var toast: String?
    @Environment(\.locale) private var locale
    private var placement: TemplateHotspotPlacement { .init(model.draft.advanced) }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Text("templateHotspots.scene.prompt")
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
            scene
            ForEach(Array(placement.targets.enumerated()), id: \.element.id) { index, target in
                targetRow(index, target)
            }
            Button(action: addTarget) {
                HStack(spacing: CYDS.Space.x2) {
                    Image(systemName: "plus")
                        .accessibilityHidden(true)
                    Text("templateHotspots.add")
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(CYDS.Tone.link)
            .accessibilityIdentifier("creator.hotspots.add")
        }
        .cyToast(verbatimMessage: $toast)
    }

    private var scene: some View {
        GeometryReader { geometry in
            ZStack {
                if let url = placement.sceneURL {
                    CYAsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFit()
                        } else {
                            Color.clear
                        }
                    }
                } else if placement.sceneReference.isEmpty {
                    Text("templateHotspots.scene.needsLink")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .multilineTextAlignment(.center)
                        .padding(CYDS.Space.x3)
                }
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(SpatialTapGesture().onEnded { event in
                        place(event.location, geometry.size)
                    })
                ForEach(Array(placement.targets.enumerated()), id: \.element.id) { index, target in
                    if let point = target.point {
                        Text(verbatim: "\(index + 1)")
                            .cyText(.caption, weight: .bold)
                            .foregroundStyle(CYDS.Tone.onAccent)
                            .padding(CYDS.Space.x2)
                            .background(armed == index ? CYDS.Tone.accent : CYDS.Tone.text, in: Circle())
                            .position(x: geometry.size.width * CGFloat(point.x), y: geometry.size.height * CGFloat(point.y))
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 220)
        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("templateHotspots.scene.a11y"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("creator.hotspots.canvas")
    }

    private func targetRow(_ index: Int, _ target: TemplateHotspotPlacement.Target) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack {
                Text("templateHotspots.targetNumber \(index + 1)")
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer(minLength: 0)
                Button { remove(target.id) } label: { Image(systemName: "xmark") }
                    .buttonStyle(.plain)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityLabel(Text("creator.delete"))
            }
            TextField("", text: labelBinding(target.id), prompt: Text("templateHotspots.label.prompt"))
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityIdentifier("creator.hotspots.label." + target.id)
            HStack {
                Button { armed = armed == index ? -1 : index } label: {
                    Text(LocalizedStringKey(armed == index ? "templateHotspots.armed" : "templateHotspots.mark"))
                }
                .buttonStyle(.plain)
                .foregroundStyle(CYDS.Tone.link)
                .accessibilityLabel(Text("templateHotspots.arm.a11y \(index + 1)"))
                .accessibilityIdentifier("creator.hotspots.arm." + target.id)
                Spacer(minLength: 0)
                Text(LocalizedStringKey(target.point == nil ? "templateHotspots.unplaced" : "templateHotspots.placed"))
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
    }

    private func labelBinding(_ id: String) -> Binding<String> {
        Binding(get: {
            TemplateHotspotPlacement(model.draft.advanced).targets.first { $0.id == id }?.label ?? ""
        }, set: { text in
            let current = TemplateHotspotPlacement(model.draft.advanced)
            guard let next = current.applying(.label(id, text), to: model.draft.advanced) else { return }
            model.draft.advanced = next
        })
    }

    private func place(_ location: CGPoint, _ size: CGSize) {
        guard armed >= 0 else { return }
        guard size.width > 0, size.height > 0 else {
            toast = appLocalized("templateHotspots.notLoaded", locale: locale)
            return
        }
        let targets = placement.targets
        guard targets.indices.contains(armed) else { armed = -1; return }
        let id = targets[armed].id
        guard let next = placement.applying(.place(id, x: Double(location.x), y: Double(location.y), width: Double(size.width), height: Double(size.height)), to: model.draft.advanced) else { return }
        armed = -1
        model.draft.advanced = next
    }

    private func addTarget() {
        let current = placement
        if current.isSupported {
            guard current.canAdd else { return }
            let id = "spot_" + UUID().uuidString.replacingOccurrences(of: "-", with: "")
            guard let next = current.applying(.add(id), to: model.draft.advanced) else { return }
            model.draft.advanced = next
            return
        }
        guard let field = TemplateCreatorSchema.fields(.hiddenObject).first(where: { $0.id == "hotspots" }) else { return }
        model.draft.advanced.addCreatorRow(.hiddenObject, path: [.field("hotspots")], field: field)
    }

    private func remove(_ id: String) {
        let current = placement
        guard let index = current.targets.firstIndex(where: { $0.id == id }) else { return }
        guard let next = current.applying(.remove(id), to: model.draft.advanced) else { return }
        if armed == index { armed = -1 }
        model.draft.advanced = next
    }
}
