import SwiftUI

/// The owned-draft reader provides candidates; only this explicit local apply button adopts
/// the immutable reviewed value. No remote authoring, upload, or publication controls exist.
@MainActor struct ProjectStoryTemplateView: View {
    @ObservedObject var controller: ProjectStoryTemplatePresentation
    let original: ProjectStoryTemplatePresentation.Opening
    var nodeSelection = false
    @Environment(\.locale) private var locale
    @State private var introduction = ""
    @State private var followUp = ""
    private var title: Text { nodeSelection ? Text("projectNodeTemplate.title", tableName: "ProjectNodeTemplateSelection") : Text("projectStoryTemplate.title") }
    var body: some View {
        NavigationStack {
            DiscoverLiquidForm {
                Section {
                    if nodeSelection { Text("projectNodeTemplate.scope", tableName: "ProjectNodeTemplateSelection").font(.footnote).foregroundStyle(.secondary) }
                    else { Text("projectStoryTemplate.scope").font(.footnote).foregroundStyle(.secondary) }
                }
                if let review = controller.review {
                    Section("projectStoryTemplate.previewTitle") {
                        Text(verbatim: review.source.row.title).font(.headline).accessibilityAddTraits(.isHeader).accessibilityIdentifier("projectStoryTemplate.preview.title")
                        Group {
                            if nodeSelection { ProjectStoryTemplatePreview(source: review.source, nodeSelection: true) }
                            else { ProjectStoryTemplatePreview(source: review.source) }
                        }.accessibilityElement(children: .contain).accessibilityIdentifier("projectStoryTemplate.preview")
                    }
                    if !nodeSelection, case .storyGap(let target) = original.target {
                        Section {
                            TextField(text: $introduction, axis: .vertical) {
                                Text(verbatim: locale.pick("游戏前的剧情", "Before the game"))
                            }.accessibilityIdentifier("projectStoryTemplate.before")
                            ThemeGameRehearsalLinks(review: review, controller: controller, original: original)
                            TextField(text: $followUp, axis: .vertical) {
                                Text(verbatim: locale.pick("游戏后的剧情", "After the game"))
                            }.accessibilityIdentifier("projectStoryTemplate.after")
                        } footer: {
                            if !fits(target) {
                                Text(verbatim: locale.pick("每段最多 5000 字，每章最多 200 个内容块。", "Limit each paragraph to 5,000 characters and each chapter to 200 blocks."))
                            }
                        }
                        .disabled(controller.busy || !controller.isCurrent(original))
                    }
                    Section {
                        Button { _ = controller.apply(review, original: original, before: introduction, after: followUp) } label: {
                            Text(LocalizedStringKey(nodeSelection ? "projectNodeTemplate.apply" : "projectStoryTemplate.apply"), tableName: nodeSelection ? "ProjectNodeTemplateSelection" : nil)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.cy(.primary))
                        .controlSize(.large)
                        .disabled(controller.busy || !controller.isCurrent(original) || !canInsert)
                        .accessibilityIdentifier("projectStoryTemplate.apply")
                        Button("projectStoryTemplate.back") { controller.back(original) }
                            .disabled(controller.busy).accessibilityIdentifier("projectStoryTemplate.back")
                    }
                } else {
                    Section {
                        Button { _ = controller.refresh(original) } label: {
                            Label("projectStoryTemplate.refresh", systemImage: "arrow.clockwise")
                        }
                        .disabled(controller.busy).accessibilityIdentifier("projectStoryTemplate.refresh")
                        ForEach(controller.rows) { row in
                            Button { _ = controller.select(row, original: original) } label: {
                                Label {
                                    Text(verbatim: row.title)
                                } icon: {
                                    Image(systemName: "text.book.closed")
                                }
                            }.disabled(controller.busy).accessibilityIdentifier("projectStoryTemplate.row.\(row.id.rawValue)")
                        }
                        if controller.rows.isEmpty && controller.busy {
                            CYSkeleton(variant: .row, label: "cy.state.loading")
                                .listRowBackground(Color.clear)
                                .accessibilityIdentifier("projectStoryTemplate.loading")
                        }
                        if controller.rows.isEmpty && !controller.busy && controller.state == .failed {
                            CYSectionFailure {
                                Text(LocalizedStringKey("projectStoryTemplate.failed"))
                            } actions: {
                                Button { _ = controller.refresh(original) } label: { Text("action.retry") }
                                    .accessibilityIdentifier("projectStoryTemplate.retry")
                            }
                            .listRowBackground(Color.clear)
                        }
                        if controller.state == .ready && controller.rows.isEmpty { ContentUnavailableView("projectStoryTemplate.empty", systemImage: "text.book.closed") }
                        if controller.nextPage != nil {
                            CYLoadMoreRow("projectStoryTemplate.more", isLoading: controller.busy) { _ = controller.loadMore(original) }
                                .accessibilityIdentifier("projectStoryTemplate.more")
                        }
                    }
                }
                if nodeSelection && controller.state == .unsupported { Text("projectNodeTemplate.unsupported", tableName: "ProjectNodeTemplateSelection") }
                if controller.busy && !(controller.rows.isEmpty && controller.review == nil) {
                    HStack { Spacer(); ProgressView(); Spacer() }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("cy.state.loading")).accessibilityIdentifier("projectStoryTemplate.busy")
                }
                if [.failed, .changed, .saveFailed].contains(controller.state) && !(controller.state == .failed && controller.rows.isEmpty && controller.review == nil) {
                    Text(LocalizedStringKey("projectStoryTemplate." + controller.state.rawValue))
                        .accessibilityIdentifier("projectStoryTemplate.status")
                }
            }
            .formStyle(.grouped)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) {
                    Button("projectStoryTemplate.close") { controller.close(original) }
                        .accessibilityIdentifier("projectStoryTemplate.close")
                } }
        }.onChange(of: controller.review?.id) { _, _ in introduction = ""; followUp = "" }
        .onDisappear { controller.close(original) }
    }

    private var canInsert: Bool {
        if case .storyGap(let target) = original.target { return fits(target) }
        return true
    }

    private func fits(_ target: ProjectStoryTemplateTarget) -> Bool {
        target.allowsNarration(before: introduction, after: followUp)
    }
}

/// Rehearse only the authenticated draft, without creating a live run or writing a score.
@MainActor private struct ThemeGameRehearsalLinks: View {
    let review: ProjectStoryTemplatePresentation.Review
    @ObservedObject var controller: ProjectStoryTemplatePresentation
    let original: ProjectStoryTemplatePresentation.Opening
    private var current: Bool { controller.review?.id == review.id && controller.isCurrent(original) }
    private var look: CYThemeLook? {
        let fields = review.draft.preserved
        let neon = ProjectEditLook.styleDefinition(fields).params.first { $0.key == "neon" }
        return CYThemeLook(style: ProjectEditLook.style(fields), palette: ProjectEditLook.palette(fields),
                           neon: neon.map { ProjectEditLook.param(fields, $0) })
    }
    var body: some View {
        if current, case .gameplay = review.source.content, let draft = review.source.rehearsal {
            ForEach(draft.enabledGames) { game in
                if game.isMiniProgramAddition || game == .coin || game == .dice {
                    NavigationLink {
                        if current {
                            Group {
                                if let sensor = TemplateSensorRehearsal(draft, game: game) {
                                    StorySensorRehearsal(state: sensor)
                                } else if game.isMiniProgramAddition {
                                    TemplateMiniGamePreviewView(draft: draft, game: game)
                                } else if game == .dice && draft.diceMode == "d20" {
                                    TemplateD20RehearsalView(draft: draft)
                                } else {
                                    StoryChanceRehearsal(draft: draft, game: game)
                                }
                            }.cyThemePlay(look)
                        }
                    } label: { Label(LocalizedStringKey(game.labelKey), systemImage: "play.circle") }
                    .accessibilityIdentifier("projectStoryTemplate.try." + game.section)
                }
            }
            ForEach(draft.enabledCreatorFamilies) { family in
                NavigationLink {
                    if current {
                        TemplateCreatorRehearsalView(draft: draft, family: family,
                            branchAdmission: { current }, showsReview: false).cyThemePlay(look)
                    }
                } label: { Label(LocalizedStringKey(family.labelKey), systemImage: "play.circle") }
                .accessibilityIdentifier("projectStoryTemplate.try." + family.rawValue)
            }
        }
    }
}

private struct ProjectStoryTemplatePreview: View {
    let source: ProjectStoryTemplateDraft
    var nodeSelection = false
    var body: some View {
        switch source.content {
        case .gameplay:
            if nodeSelection { Text("projectNodeTemplate.gameplay", tableName: "ProjectNodeTemplateSelection") }
            else { Text("projectStoryTemplate.gameplay") }
            LabeledContent("projectEdit.templateID", value: String(source.row.id.rawValue))
                .accessibilityIdentifier("projectStoryTemplate.preview.templateID")
        case .album(let images):
            Text("projectStoryTemplate.album")
            ForEach(Array(images.enumerated()), id: \.offset) { index, raw in
                if let image = raw.object {
                    Text(verbatim: image["url"]?.text ?? "").textSelection(.enabled)
                        .accessibilityIdentifier("projectStoryTemplate.preview.image.\(index)")
                    if let line = image["line"]?.text { Text(verbatim: line).accessibilityIdentifier("projectStoryTemplate.preview.caption.\(index)") }
                }
            }
        }
    }
}

@MainActor private struct StoryChanceRehearsal: View {
    let draft: TemplateAdvancedDraft
    let game: TemplateAdvancedGame
    @State private var sample: TemplateD6Rehearsal.Sample?
    @State private var side: TemplateCoinFlipRehearsal.Side?

    var body: some View {
        DiscoverLiquidForm {
            Section { Text("creator.localOnly") }
            if game == .dice, let dice = try? TemplateD6Rehearsal(draft: draft) {
                Section {
                    Text(verbatim: dice.kicker)
                    Button("templateD6.showSample") {
                        sample = try? dice.sample(pips: (0..<dice.diceCount).map { _ in Int.random(in: 1...6) })
                    }
                    if let sample {
                        LabeledContent("playkit.dice.total", value: String(sample.total))
                        if let action = sample.action { Text(verbatim: action) }
                    }
                }
            } else if game == .coin, let coin = TemplateCoinFlipRehearsal(draft, mode: .currentConfiguration) {
                Section {
                    Text(verbatim: coin.kicker)
                    ForEach(TemplateCoinFlipRehearsal.Face.allCases) { face in
                        Button { side = coin.side(face) } label: { Text(verbatim: coin.side(face).label) }
                    }
                    if let side { Text(verbatim: side.action) }
                }
            } else {
                Text("playkit.configurationInvalid")
            }
        }.privacySensitive().navigationTitle(LocalizedStringKey(game.labelKey))
    }
}
