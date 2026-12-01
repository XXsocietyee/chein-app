import SwiftUI

/// Opening or enabling one game never disables any other configured family.
@MainActor struct TemplateAdvancedGameConfigurationView: View {
    @ObservedObject var model: TemplateAuthoringModel
    let game: TemplateAdvancedGame
#if DEBUG
    @State private var inputProbeSnapshot = ""
#endif
    var body: some View {
        Form {
            Section {
                Toggle("templateAuthor.moduleEnabled", isOn: Binding(get: { model.draft.advanced.enabled(game.section) }, set: { enabled in
                    model.setGameEnabled(game, enabled)
                })).accessibilityIdentifier("creatorComposition.enabled." + game.rawValue)
            }
#if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--ui-template-authoring") &&
                ProcessInfo.processInfo.arguments.contains("--template-author-compound") &&
                ProcessInfo.processInfo.arguments.contains("--template-author-toggle-probe") {
                Section {
                    Button { inputProbeSnapshot = model.gameInputProbe(game) } label: {
                        Text(verbatim: "Inspect synthetic game toggle")
                    }
                    .accessibilityIdentifier("creatorComposition.probe." + game.rawValue)
                    .accessibilityValue(inputProbeSnapshot.isEmpty ? model.gameInputProbe(game) : inputProbeSnapshot)
                }.font(.footnote).dynamicTypeSize(.large)
            }
#endif
            Section(LocalizedStringKey(game.labelKey)) {
                if game.isMiniProgramAddition { TemplateMiniGameConfigurationView(model: model, game: game) }
                else {
                field(game.section, "kicker")
                field(game.section, "xp")
                switch game {
                case .coin:
                    // MP temp/index.wxml:422-430: 正面 / 反面, each with 叫什么 · 那就做什么.
                    sideHeader("templateAuthor.mp.coinFlip.heads"); nested("heads", "label"); nested("heads", "action")
                    sideHeader("templateAuthor.mp.coinFlip.tails"); nested("tails", "label"); nested("tails", "action")
                    NavigationLink { TemplateCoinFlipRehearsalView(model: model, mode: .currentConfiguration) } label: { Label("templateCoin.rehearse", systemImage: "play.circle") }
                        .accessibilityIdentifier("templateCoin.openConfiguration")
                case .dice:
                    Picker("creatorRoot.diceMode", selection: Binding(get: { model.draft.advanced.diceMode }, set: { model.draft.advanced.setDiceMode($0) })) {
                        Text("creatorRoot.d6").tag("d6"); Text("creatorRoot.d20").tag("d20")
                    }
                    if model.draft.advanced.diceMode == "d20" { TemplateD20ConfigurationView(model: model) }
                    else {
                    field(game.section, "diceCount")
                    sideHeader("templateAuthor.mp.diceRoll.faces")
                    ForEach(0..<6, id: \.self) { index in
                        TextField(LocalizedStringKey("templateAuthor.mp.diceRoll.face." + String(index + 1)), text: .init(get: {
                            let faces = model.draft.advanced.value["diceRoll"]?.object?["faces"]?.array ?? []
                            return faces.indices.contains(index) ? faces[index].string ?? "" : ""
                        }, set: { model.draft.advanced.setFace(index, $0) }))
                    }
                    NavigationLink { TemplateD6RehearsalView(model: model) } label: { Label("templateD6.preview", systemImage: "play.circle") }
                        .disabled((try? TemplateD6Rehearsal(draft: model.draft.advanced)) == nil)
                        .accessibilityIdentifier("templateD6.open")
                    }
                case .react: field(game.section, "rounds"); field(game.section, "goalMs")
                    NavigationLink { TemplateReactionRehearsalView(model: model, mode: .currentConfiguration) } label: { Label("templateReaction.rehearse", systemImage: "play.circle") }
                        .accessibilityIdentifier("templateReaction.openConfiguration")
                case .shake:
                    field(game.section, "goal")
                    Toggle(LocalizedStringKey(TemplateAdvancedGameMPCopy.label(section: game.section, key: "timed") ?? "templateAuthor.field.timed"), isOn: .init(get: { model.draft.advanced.value[game.section]?.object?["timed"]?.bool ?? false }, set: { model.draft.advanced.set(game.section, "timed", .bool($0)) }))
                    if model.draft.advanced.value[game.section]?.object?["timed"]?.bool == true { field(game.section, "seconds") }
                case .quiet: field(game.section, "seconds"); field(game.section, "sub")
                case .countdown: field(game.section, "seconds"); field(game.section, "doneText")
                    NavigationLink { TemplateTimerRehearsalView(model: model, kind: .countdown, mode: .currentConfiguration) } label: { Label("templateTimer.kind.countdown", systemImage: "play.circle") }
                        .accessibilityIdentifier("templateTimer.openConfiguration.countdown")
                case .stopwatch: field(game.section, "targetSeconds"); field(game.section, "toleranceMs"); field(game.section, "tries")
                    NavigationLink { TemplateTimerRehearsalView(model: model, kind: .stopwatch, mode: .currentConfiguration) } label: { Label("templateTimer.kind.stopwatch", systemImage: "play.circle") }
                        .accessibilityIdentifier("templateTimer.openConfiguration.stopwatch")
                case .sort, .match, .classify, .compass, .shout: EmptyView()
                }
                }
            }
            if !model.draft.advanced.issues.isEmpty {
                Section("templateAuthor.validationTitle") {
                    ForEach(Array(Set(model.draft.advanced.issues)).sorted(), id: \.self) { Label(LocalizedStringKey($0), systemImage: "exclamationmark.circle").foregroundStyle(CYColor.dangerText) }
                }
            }
        }.formStyle(.grouped).navigationTitle(LocalizedStringKey(game.labelKey)).navigationBarTitleDisplayMode(.inline).disabled(!model.canEdit)
    }
    private func field(_ section: String, _ key: String) -> some View {
        TemplateAuthoringField(key, text: .init(get: { model.draft.advanced.text(section, key) }, set: { model.draft.advanced.set(section, key, .string($0)) }),
                               label: TemplateAdvancedGameMPCopy.label(section: section, key: key),
                               prompt: TemplateAdvancedGameMPCopy.prompt(section: section, key: key, diceMode: model.draft.advanced.diceMode))
    }
    private func nested(_ side: String, _ field: String) -> some View {
        TemplateAuthoringField(side + "." + field, text: .init(get: { model.draft.advanced.value["coinFlip"]?.object?[side]?.object?[field]?.string ?? "" }, set: { model.draft.advanced.setNested("coinFlip", side, field, $0) }),
                               prompt: TemplateAdvancedGameMPCopy.prompt(section: "coinFlip", key: side + "." + field))
    }
    /// MP `cg-cfg-label` above a group of fields: a secondary subheadline row that VoiceOver reads as a header.
    private func sideHeader(_ key: String) -> some View {
        Text(LocalizedStringKey(key)).font(.subheadline).foregroundStyle(.secondary).accessibilityAddTraits(.isHeader)
    }
}
