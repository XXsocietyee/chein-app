import SwiftUI

/// Opening or enabling one game never disables any other configured family.
@MainActor struct TemplateAdvancedGameConfigurationView: View {
    @ObservedObject var model: TemplateAuthoringModel
    let game: TemplateAdvancedGame
    var embedded: Bool = false
#if DEBUG
    @State private var inputProbeSnapshot = ""
#endif

    var body: some View {
        if embedded {
            moduleBody
                .disabled(!model.canEdit)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    TemplateGlassModuleCard {
                        Toggle(
                            "templateAuthor.moduleEnabled",
                            isOn: Binding(
                                get: { model.draft.advanced.enabled(game.section) },
                                set: { enabled in model.setGameEnabled(game, enabled) }
                            )
                        )
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityIdentifier("creatorComposition.enabled." + game.rawValue)
                    }
#if DEBUG
                    if ProcessInfo.processInfo.arguments.contains("--ui-template-authoring") &&
                        ProcessInfo.processInfo.arguments.contains("--template-author-compound") &&
                        ProcessInfo.processInfo.arguments.contains("--template-author-toggle-probe") {
                        TemplateGlassModuleCard {
                            Button { inputProbeSnapshot = model.gameInputProbe(game) } label: {
                                Text(verbatim: "Inspect synthetic game toggle")
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.link)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("creatorComposition.probe." + game.rawValue)
                            .accessibilityValue(inputProbeSnapshot.isEmpty ? model.gameInputProbe(game) : inputProbeSnapshot)
                        }
                        .dynamicTypeSize(.large)
                    }
#endif
                    moduleBody
                    if !model.draft.advanced.issues.isEmpty {
                        TemplateGlassModuleCard(titleKey: "templateAuthor.validationTitle") {
                            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                                ForEach(Array(Set(model.draft.advanced.issues)).sorted(), id: \.self) { key in
                                    Label(LocalizedStringKey(key), systemImage: "exclamationmark.circle")
                                        .cyText(.caption)
                                        .foregroundStyle(CYDS.Tone.danger)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x4)
            }
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .cyTransparentEdgeNav()
            .navigationTitle(LocalizedStringKey(game.labelKey))
            .navigationBarTitleDisplayMode(.inline)
            .disabled(!model.canEdit)
        }
    }

    private var moduleBody: some View {
        TemplateGlassModuleCard(titleKey: game.labelKey) {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                if game.isMiniProgramAddition {
                    TemplateMiniGameConfigurationView(model: model, game: game)
                } else {
                    field(game.section, "kicker")
                    field(game.section, "xp")
                    switch game {
                    case .coin:
                        // MP temp/index.wxml:422-430: 正面 / 反面, each with 叫什么 · 那就做什么.
                        Divider()
                        sideHeader("templateAuthor.mp.coinFlip.heads")
                        nested("heads", "label")
                        nested("heads", "action")
                        Divider()
                        sideHeader("templateAuthor.mp.coinFlip.tails")
                        nested("tails", "label")
                        nested("tails", "action")
                        Divider()
                        NavigationLink {
                            TemplateCoinFlipRehearsalView(model: model, mode: .currentConfiguration)
                        } label: {
                            rehearsalRowLabel("templateCoin.rehearse")
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("templateCoin.openConfiguration")

                    case .dice:
                        HStack {
                            Text("creatorRoot.diceMode")
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                            Spacer(minLength: 0)
                            Picker("creatorRoot.diceMode", selection: Binding(
                                get: { model.draft.advanced.diceMode },
                                set: { model.draft.advanced.setDiceMode($0) }
                            )) {
                                Text("creatorRoot.d6").tag("d6")
                                Text("creatorRoot.d20").tag("d20")
                            }
                            .labelsHidden()
                            .tint(CYDS.Tone.link)
                        }
                        Divider()
                        if model.draft.advanced.diceMode == "d20" {
                            TemplateD20ConfigurationView(model: model)
                        } else {
                            field(game.section, "diceCount")
                            sideHeader("templateAuthor.mp.diceRoll.faces")
                            ForEach(0..<6, id: \.self) { index in
                                TextField(
                                    LocalizedStringKey("templateAuthor.mp.diceRoll.face." + String(index + 1)),
                                    text: .init(
                                        get: {
                                            let faces = model.draft.advanced.value["diceRoll"]?.object?["faces"]?.array ?? []
                                            return faces.indices.contains(index) ? faces[index].string ?? "" : ""
                                        },
                                        set: { model.draft.advanced.setFace(index, $0) }
                                    )
                                )
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                                .padding(.horizontal, CYDS.Space.x3)
                                .padding(.vertical, CYDS.Space.x2)
                                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                            }
                            Divider()
                            NavigationLink {
                                TemplateD6RehearsalView(model: model)
                            } label: {
                                rehearsalRowLabel("templateD6.preview")
                            }
                            .buttonStyle(.plain)
                            .disabled((try? TemplateD6Rehearsal(draft: model.draft.advanced)) == nil)
                            .accessibilityIdentifier("templateD6.open")
                        }

                    case .react:
                        field(game.section, "rounds")
                        field(game.section, "goalMs")
                        Divider()
                        NavigationLink {
                            TemplateReactionRehearsalView(model: model, mode: .currentConfiguration)
                        } label: {
                            rehearsalRowLabel("templateReaction.rehearse")
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("templateReaction.openConfiguration")

                    case .shake:
                        field(game.section, "goal")
                        Toggle(
                            LocalizedStringKey(TemplateAdvancedGameMPCopy.label(section: game.section, key: "timed") ?? "templateAuthor.field.timed"),
                            isOn: .init(
                                get: { model.draft.advanced.value[game.section]?.object?["timed"]?.bool ?? false },
                                set: { model.draft.advanced.set(game.section, "timed", .bool($0)) }
                            )
                        )
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text)
                        if model.draft.advanced.value[game.section]?.object?["timed"]?.bool == true {
                            field(game.section, "seconds")
                        }

                    case .quiet:
                        field(game.section, "seconds")
                        field(game.section, "sub")

                    case .countdown:
                        field(game.section, "seconds")
                        field(game.section, "doneText")
                        Divider()
                        NavigationLink {
                            TemplateTimerRehearsalView(model: model, kind: .countdown, mode: .currentConfiguration)
                        } label: {
                            rehearsalRowLabel("templateTimer.kind.countdown")
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("templateTimer.openConfiguration.countdown")

                    case .stopwatch:
                        field(game.section, "targetSeconds")
                        field(game.section, "toleranceMs")
                        field(game.section, "tries")
                        Divider()
                        NavigationLink {
                            TemplateTimerRehearsalView(model: model, kind: .stopwatch, mode: .currentConfiguration)
                        } label: {
                            rehearsalRowLabel("templateTimer.kind.stopwatch")
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("templateTimer.openConfiguration.stopwatch")

                    case .sort, .match, .classify, .compass, .shout:
                        EmptyView()
                    }
                }
            }
        }
    }

    private func rehearsalRowLabel(_ key: LocalizedStringKey) -> some View {
        HStack(spacing: CYDS.Space.x2) {
            Image(systemName: "play.circle.fill")
                .cyText(.bodyMedium)
                .foregroundStyle(CYDS.Tone.link)
            Text(key)
                .cyText(.bodyMedium, weight: .semibold)
                .foregroundStyle(CYDS.Tone.link)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .cyText(.caption, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text3)
        }
        .padding(.vertical, CYDS.Space.x1)
    }

    private func field(_ section: String, _ key: String) -> some View {
        TemplateAuthoringField(
            key,
            text: .init(
                get: { model.draft.advanced.text(section, key) },
                set: { model.draft.advanced.set(section, key, .string($0)) }
            ),
            label: TemplateAdvancedGameMPCopy.label(section: section, key: key),
            prompt: TemplateAdvancedGameMPCopy.prompt(section: section, key: key, diceMode: model.draft.advanced.diceMode)
        )
    }

    private func nested(_ side: String, _ field: String) -> some View {
        TemplateAuthoringField(
            side + "." + field,
            text: .init(
                get: { model.draft.advanced.value["coinFlip"]?.object?[side]?.object?[field]?.string ?? "" },
                set: { model.draft.advanced.setNested("coinFlip", side, field, $0) }
            ),
            prompt: TemplateAdvancedGameMPCopy.prompt(section: "coinFlip", key: side + "." + field)
        )
    }

    /// MP `cg-cfg-label` above a group of fields.
    private func sideHeader(_ key: String) -> some View {
        Text(LocalizedStringKey(key))
            .cyText(.label, weight: .semibold)
            .foregroundStyle(CYDS.Tone.text2)
            .accessibilityAddTraits(.isHeader)
    }
}
