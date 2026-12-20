import CheinDesign
import SwiftUI

@MainActor struct TemplateAuthoringCompletionFields: View {
    @ObservedObject var model: TemplateAuthoringModel
    var body: some View {
        Group {
            if model.draft.validationMethod == .preference {
                // MP publish/temp/index.wxml:1044-1055 (owner decision F): authors see the result branches read-only.
                Text("templateAuthor.preference.title")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                TemplatePreferencePreviewView(raw: model.draft.preferenceJson ?? "")
            }
            if model.draft.validationMethod.rawValue == 7 {
                TemplateSensorDraftConfigurationFields(model: model)
            }
            TemplateAuthoringQAFields(method: model.draft.validationMethod, field: { model.optional($0.draftPath) },
                includesMedia: false, includesHints: false, includesChoiceOptions: false)
            if [.text, .choice].contains(model.draft.validationMethod) {
                // Screens r4 · verify-r1 2.10: 题目图片 / 题目音频 are picked, not typed; 清空 is in each tile's "⋯".
                TemplateQuestionMediaFields(model: model)
            }
            if TemplateLegacyQuestionRehearsal(model.draft).isAvailable {
                NavigationLink("templateLegacyQuiz.title") { TemplateLegacyQuestionRehearsalView(model: model) }
                    .accessibilityIdentifier("templateLegacyQuiz.open")
            }
            if model.draft.validationMethod == .choice {
                TemplateChoiceOptionRowsFields(model: model)
            }
            if model.draft.validationMethod == .photo {
                TemplateAuthoringField("photoRequireDesc", text: model.optional(\.photoRequireDesc), multiline: true)
                Toggle("templateAuthor.photoReview", isOn: .init(get: { model.draft.photoReview == 1 }, set: { model.draft.photoReview = $0 ? 1 : 0 })).toggleStyle(.chein)
            }
        }
    }
}
/// MP publish/temp/index.wxml:1336-1385 (owner 2026-11-19): 提示 (the legacy 一级 / 二级 / 备用答案 switch and the
/// UG-11 hint ladder) lives in the folded 高级设置 group, after 作答规则 and before 完成奖励, not in 玩法设置.
@MainActor struct TemplateAuthoringAdvancedHintFields: View {
    @ObservedObject var model: TemplateAuthoringModel
    static let anchor = "editor-advanced-hints"
    var body: some View {
        if model.draft.finishEnabled {
            let cardShape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                Text("templateAuthor.hintsGroup")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityAddTraits(.isHeader)
                TemplateLegacyHintFields(model: model)
                TemplateHintLadderFields(model: model)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x4)
            .background(CYDS.Tone.card, in: cardShape)
            .overlay(cardShape.strokeBorder(CYDS.Tone.hairline.opacity(0.35), lineWidth: CYDS.Size.hairline))
            .id(Self.anchor)
        }
    }
}
/// MP publish/temp/index.wxml:1322-1331 + `editor-layout.js` `answerRuleRows` (owner 2026-11-19): 作答规则 (奖励分 ·
/// 次数上限 · 次数用完后) is the first block of the folded 高级设置 group; the gameplay's own page no longer shows them.
@MainActor struct TemplateAuthoringAnswerRuleFields: View {
    @ObservedObject var model: TemplateAuthoringModel
    var body: some View {
        if model.draft.finishEnabled {
            let families = TemplateCreatorAnswerRules.families(model.draft.advanced)
            let cardShape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
            ForEach(families) { family in
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    Group {
                        if families.count > 1 {
                            Text("templateAuthor.answerRules") + Text(verbatim: " · ") + Text(LocalizedStringKey(family.labelKey))
                        } else {
                            Text("templateAuthor.answerRules")
                        }
                    }
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityAddTraits(.isHeader)
                    TemplateCreatorFieldsView(model: model, family: family, fields: TemplateCreatorAnswerRules.fields(family, advanced: model.draft.advanced), path: [])
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CYDS.Space.x4)
                .background(CYDS.Tone.card, in: cardShape)
                .overlay(cardShape.strokeBorder(CYDS.Tone.hairline.opacity(0.35), lineWidth: CYDS.Size.hairline))
                .disabled(!model.canEdit)
            }
        }
    }
}
/// Shared choice attachment fields for local editing and owner-scoped inspection.
/// References stay as text: rendering, playback and uploading require separate capabilities.
@MainActor struct TemplateChoiceOptionMediaFields: View {
    let configuration: TemplateChoiceOptionMedia
    let field: (TemplateChoiceOptionMedia.Letter, TemplateChoiceOptionMedia.Kind) -> Binding<String>
    var readOnly = false
    var issueKey: String?
    var body: some View {
        Group {
            Text("templateAuthor.optionMedia.title")
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
            if !configuration.isSupported {
                Text("templateAuthor.optionMedia.unsupported").accessibilityIdentifier("templateAuthor.optionMedia.unsupported")
            }
            if let issueKey {
                Text(LocalizedStringKey(issueKey))
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.danger)
                    .accessibilityIdentifier("templateAuthor.optionMedia.limit")
            }
            ForEach(TemplateChoiceOptionMedia.Letter.allCases) { letter in
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text(LocalizedStringKey(letter.labelKey))
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text)
                    ForEach(TemplateChoiceOptionMedia.Kind.allCases) { kind in
                        TextField(LocalizedStringKey(kind.labelKey), text: field(letter, kind))
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .accessibilityIdentifier("templateAuthor.optionMedia." + letter.rawValue + "." + kind.rawValue)
                        if readOnly && configuration.isSupported && configuration.text(letter, kind) == nil {
                            Text("templateOwnerConfig.missing")
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                }
            }
        }.disabled(readOnly || !configuration.isSupported)
    }
}
/// Same professional QA fields for local authors and scoped read-only owner inspection.
@MainActor struct TemplateAuthoringQAFields: View {
    let method: TemplateAuthoringMethod
    let field: (TemplateQAField) -> Binding<String>
    var readOnly = false
    var annotation: (TemplateQAField) -> String? = { _ in nil }
    /// Raw reference rows for 题目图片 / 题目音频. Owner inspection keeps them read-only; the editor uses picker tiles.
    var includesMedia = true
    var includesHints = true
    var includesChoiceOptions = true
    var body: some View {
        Group {
            if [.text, .choice].contains(method) {
                entry(.questionName, multiline: true)
                if includesMedia { entry(.questionImg); entry(.questionAudio) }
            }
            if method == .text { entry(.questionAnswer) }
            if method == .choice && includesChoiceOptions {
                entry(.questionA); entry(.questionB); entry(.questionC); entry(.questionD)
                if readOnly { entry(.correctAnswer) }
                else {
                    Picker("templateAuthor.field.correctAnswer", selection: field(.correctAnswer)) {
                        Text("templateAuthor.choose").tag("")
                        ForEach(["A", "B", "C", "D"], id: \.self) { Text(verbatim: $0).tag($0) }
                    }
                }
            }
            if includesHints && [.text, .choice, .gps].contains(method) { entry(.hint1); entry(.hint2); entry(.answerReveal) }
        }.disabled(readOnly)
    }
    /// MP temp/index.wxml:993-1007 (legacy 文字问答 / 选项问答 cards): the question placeholder follows the method,
    /// and the text answer reads 可填多个，用、分隔.
    private func prompt(_ key: TemplateQAField) -> String? {
        if key == .questionName && method == .text { return "templateAuthor.prompt.questionName.text" }
        if key == .questionName && method == .choice { return "templateAuthor.prompt.questionName.choice" }
        if key == .questionAnswer { return "creator.mp.qa.answerText.prompt" }
        return nil
    }
    private func entry(_ key: TemplateQAField, multiline: Bool = false) -> some View {
        VStack(alignment: .leading) {
            TemplateAuthoringField(key.rawValue, text: field(key), multiline: multiline, prompt: prompt(key))
            if let label = annotation(key) {
                Text(LocalizedStringKey(label))
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
    }
}
@MainActor struct TemplateStoryBeatFields: View {
    @Binding var tag: String
    @Binding var text: String
    @Binding var images: String
    var accessibilityPrefix: String? = nil
    var body: some View {
        // MP temp/index.wxml:1172-1177: the passage textarea comes first, the 时刻标签 input under it.
        TemplateAuthoringField("beatText", text: $text, multiline: true, accessibilityID: accessibilityPrefix.map { $0 + ".text" })
        TemplateAuthoringField("beatTag", text: $tag, accessibilityID: accessibilityPrefix.map { $0 + ".tag" })
        TemplateAuthoringField("beatImages", text: $images, multiline: true, accessibilityID: accessibilityPrefix.map { $0 + ".images" })
    }
}
@MainActor struct TemplateAuthoringRewardStoryFields: View {
    @ObservedObject var model: TemplateAuthoringModel
    var body: some View {
        TemplateAuthoringRewardCardView(model: model)
        TemplateAuthoringStoryCardView(model: model)
        TemplateAuthoringVoiceCardView(model: model)
    }
}

@MainActor struct TemplateAuthoringRewardCardView: View {
    @ObservedObject var model: TemplateAuthoringModel
    @StateObject private var rewards: TemplateRewardKindEditor
    @Environment(\.rewardCouponSource) private var couponSource
    @State private var couponName = ""
    init(model: TemplateAuthoringModel) {
        self.model = model; _rewards = StateObject(wrappedValue: .init(model: model))
    }
    /// MP `cy-reward-selector` (节点完成奖励 · 完成节点后发放 · 选择优惠券) when the session can list the author's
    /// coupons; fixtures without a session keep the plain ID field.
    @ViewBuilder private var couponField: some View {
        if let couponSource {
            RewardCouponSelectorRow(source: couponSource, couponID: rewards.coupon(), couponName: $couponName)
        } else {
            TemplateAuthoringField("couponId", text: rewards.coupon())
        }
    }
    var body: some View {
        let cardShape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Text("templateAuthor.reward")
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityAddTraits(.isHeader)
            Toggle("templateAuthor.moduleEnabled", isOn: rewards.moduleEnabled()).toggleStyle(.chein)
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
            if model.draft.rewardEnabled {
                Toggle("templateRewardKinds.coupon", isOn: rewards.toggle(.coupon)).toggleStyle(.chein)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityIdentifier("templateRewardKinds.coupon")
                if rewards.isEnabled(.coupon) {
                    couponField
                }
                if rewards.isEnabled(.feedback) {
                    Toggle("templateRewardKinds.feedback", isOn: rewards.toggle(.feedback)).toggleStyle(.chein)
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityIdentifier("templateRewardKinds.feedback")
                    TemplateAuthoringField("feedbackText", text: rewards.text(.feedback), multiline: true)
                }
                Toggle("templateRewardKinds.medal", isOn: rewards.toggle(.medal)).toggleStyle(.chein)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityIdentifier("templateRewardKinds.medal")
                if rewards.isEnabled(.medal) {
                    TemplateAuthoringField("medalName", text: rewards.text(.medalName))
                    TemplateAuthoringField("medalImg", text: rewards.text(.medalImage))
                    Picker("templateAuthor.field.medalStyle", selection: rewards.medalStyle()) {
                        Text("templateOwnerConfig.missing").tag(Optional<String>.none)
                        Text("templateAuthor.medalStyle.glow").tag(Optional("glow"))
                        Text("templateAuthor.medalStyle.enamel").tag(Optional("enamel"))
                        if let raw = model.draft.medalStyle, !["glow", "enamel"].contains(raw) {
                            Text(verbatim: raw).tag(Optional(raw))
                        }
                    }
                    Button("templateReward.clearMedal", role: .destructive, action: model.clearRewardMedalAction())
                        .disabled(!model.canClearRewardMedal)
                        .accessibilityIdentifier("templateReward.clearMedal")
                }
                if !rewards.hasSelection {
                    Text("templateRewardKinds.empty")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("templateRewardKinds.empty")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: cardShape)
        .overlay(cardShape.strokeBorder(CYDS.Tone.hairline.opacity(0.35), lineWidth: CYDS.Size.hairline))
        .disabled(!model.canEdit)
        .onAppear { rewards.resume() }
        .onDisappear { rewards.retire() }
        .onChange(of: model.mediaReviewGeneration) { _, _ in rewards.reload() }
        .onChange(of: model.draft.rewardEnabled) { _, _ in rewards.reload() }
        .id(EditorOutlineSection.reward.anchor)
    }
}

@MainActor struct TemplateAuthoringStoryCardView: View {
    @ObservedObject var model: TemplateAuthoringModel
    var body: some View {
        let cardShape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Text("templateAuthor.story")
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityAddTraits(.isHeader)
            Toggle("templateAuthor.moduleEnabled", isOn: $model.draft.storyEnabled).toggleStyle(.chein)
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
            if model.draft.storyEnabled {
                if model.draft.storyTimelineEdited == true {
                    if let summary = try? model.draft.preparedStoryText() {
                        Text(verbatim: summary)
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("templateStory.summary")
                    }
                    if let issue = model.draft.storyProjectionIssue {
                        Text(LocalizedStringKey(issue))
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.danger)
                    }
                } else {
                    TemplateAuthoringField("storyText", text: model.optional(\.storyText), multiline: true)
                }
                TemplateAuthoringField("storyImg", text: model.optional(\.storyImg))
                NavigationLink {
                    TemplateAuthoringStoryView(model: model)
                } label: {
                    HStack {
                        Text("templateAuthor.storyTimeline")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .cyText(.caption, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text3)
                            .accessibilityHidden(true)
                    }
                    .padding(.vertical, CYDS.Space.x1)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("templateStory.open")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: cardShape)
        .overlay(cardShape.strokeBorder(CYDS.Tone.hairline.opacity(0.35), lineWidth: CYDS.Size.hairline))
        .disabled(!model.canEdit)
        .id(EditorOutlineSection.feedback.anchor)
    }
}

@MainActor struct TemplateAuthoringVoiceCardView: View {
    @ObservedObject var model: TemplateAuthoringModel
    var body: some View {
        let cardShape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Text("templateAuthor.voice")
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityAddTraits(.isHeader)
            Toggle("templateAuthor.moduleEnabled", isOn: $model.draft.voiceEnabled).toggleStyle(.chein)
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
            if model.draft.voiceEnabled {
                TemplateAuthoringField("audioUrl", text: model.optional(\.audioUrl))
                TemplateAuthoringField("audioDuration", text: model.number(\.audioDuration))
                Button("templateNarration.clear", role: .destructive,
                       action: model.clearNarrationAudioAction())
                    .disabled(!model.canClearNarrationAudio)
                    .accessibilityIdentifier("templateNarration.clear")
                TemplateNarrationAudioPreviewEntry(model: model)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: cardShape)
        .overlay(cardShape.strokeBorder(CYDS.Tone.hairline.opacity(0.35), lineWidth: CYDS.Size.hairline))
        .disabled(!model.canEdit)
    }
}
@MainActor struct TemplateAuthoringStoryView: View {
    @ObservedObject var model: TemplateAuthoringModel
    @StateObject private var editor: TemplateStoryEditor
    @StateObject private var media: TemplateMediaReviewController
    init(model: TemplateAuthoringModel) {
        self.model = model
        let value = TemplateStoryEditor(model: model)
        _editor = StateObject(wrappedValue: value)
        _media = StateObject(wrappedValue: .init(model: model, story: value,
            imageSelectionApproved: model.mediaImageSelectionApproved, fixtureMode: model.mediaFixtureMode))
    }
    var body: some View {
        Form {
            Section {
                if let issue = editor.visibleIssueKey {
                    Text(LocalizedStringKey(issue))
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.danger)
                        .accessibilityIdentifier("templateStory.issue")
                }
            }
            .listRowBackground(CYDS.Tone.card)
            ForEach(Array(editor.visibleBeats.enumerated()), id: \.element.id) { index, beat in
                Section(header: Text("templateStory.beatNumber \(index + 1)")) {
                    TemplateStoryBeatFields(tag: editor.text(beat.id, \.tag), text: editor.text(beat.id, \.text), images: editor.images(beat.id), accessibilityPrefix: "templateStory.beat.\(index)")
                    LabeledContent("templateStory.imageCount", value: "\(beat.imgs.count) / \(TemplateAuthoringStory.maximumImagesPerBeat)")
                        .accessibilityIdentifier("templateStory.beat.\(index).imageCount")
                    if beat.imgs.count > TemplateAuthoringStory.maximumImagesPerBeat {
                        Text("templateStory.historicalImages")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                    if !beat.imgs.isEmpty {
                        // MP temp/index.wxml:1185-1192 pgrid: three square thumbnails per row, each with its own delete.
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CYDS.Space.x2), count: 3), spacing: CYDS.Space.x2) {
                            ForEach(Array(beat.imgs.enumerated()), id: \.offset) { imageIndex, reference in
                                DiscoveryArtwork(source: reference, height: 96)
                                    .clipShape(.rect(cornerRadius: CYDS.Radius.inner, style: .continuous))
                                    .overlay(alignment: .topTrailing) {
                                        Button(role: .destructive, action: editor.removeImageAction(beat.id, at: imageIndex)) {
                                            Image(systemName: "xmark.circle.fill")
                                                .symbolRenderingMode(.palette)
                                                .foregroundStyle(.white, .black.opacity(0.6))
                                                .cyText(.cardTitle)
                                                .frame(minWidth: 44, minHeight: 44, alignment: .topTrailing)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("templateStory.beat.\(index).removeImage.\(imageIndex)")
                                        .accessibilityLabel(Text("templateStory.removeImageNumber \(imageIndex + 1)"))
                                    }
                            }
                        }
                        .padding(.vertical, CYDS.Space.x1)
                    }
                    #if DEBUG
                    TemplateMediaReviewFields(controller: media, beatID: beat.id, accessibilityPrefix: "templateMedia.open.beat.\(index)")
                    #endif
                }
                .listRowBackground(CYDS.Tone.card)
            }.onDelete { editor.remove($0) }.onMove { editor.move($0, to: $1) }
                .deleteDisabled(editor.beats.count <= 1)
            Section { Button("templateAuthor.addBeat", systemImage: "plus") { editor.add() }.accessibilityIdentifier("templateAuthor.addBeat") }
                .listRowBackground(CYDS.Tone.card)
        }
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg)
        .cyTransparentEdgeNav()
        .disabled(!editor.canEdit)
        .navigationTitle("templateAuthor.storyTimeline").navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton().disabled(!editor.canEdit) }
        .onAppear { editor.load(); media.reload() }
        .onDisappear { editor.retire() }
        .onDisappear { media.retire() }
        .modifier(TemplateMediaReviewPresentation(controller: media))
        .cyCreatorAuthoringRoot()
    }
}

@MainActor struct TemplateAuthoringAdvancedView: View {
    @ObservedObject var model: TemplateAuthoringModel
    var body: some View {
        Form {
            Section {
                NavigationLink("templateSamples.open") { TemplateSampleBrowserView(model: model) }
                    .accessibilityIdentifier("templateSamples.open")
            }
            .listRowBackground(CYDS.Tone.card)
            Section("templateAuthor.advanced") {
                ForEach(TemplateAdvancedGame.allCases) { game in
                    NavigationLink {
                        TemplateAdvancedGameConfigurationView(model: model, game: game)
                    } label: {
                        HStack {
                            Text(LocalizedStringKey(game.labelKey)); Spacer()
                            if model.draft.advanced.enabled(game.section) { TemplateToolAddedMark() }
                        }
                    }.accessibilityIdentifier("templateAuthor.game." + game.rawValue)
                }
            }
            .listRowBackground(CYDS.Tone.card)
            Section("playkitAuthor.presentation") {
                Picker("playkitAuthor.presentation", selection: Binding(get: { model.draft.advanced.explicitPresentation }, set: { model.draft.advanced.setPresentation($0) })) {
                    Text("playkitAuthor.presentation.default").tag("")
                    Text("playkitAuthor.presentation.inline").tag("inline")
                    Text("playkitAuthor.presentation.focused").tag("fullscreen")
                }.accessibilityIdentifier("creatorComposition.presentation")
                if model.draft.advanced.presentationRequiresFullscreen {
                    Text("playkitAuthor.presentation.focusedRequired")
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.danger)
                }
            }
            .listRowBackground(CYDS.Tone.card)
            Section("creatorRoot.rules") {
                NavigationLink("creatorRoot.rules") { TemplateRootAuthoringView(model: model) }
            }
            .listRowBackground(CYDS.Tone.card)
            Section("creator.modules") {
                ForEach(TemplateCreatorFamily.allCases) { family in
                    NavigationLink { TemplateCreatorConfigurationView(model: model, family: family) } label: {
                        HStack { Text(LocalizedStringKey(family.labelKey)); Spacer(); if model.draft.advanced.enabled(family.rawValue) { TemplateToolAddedMark() } }
                    }
                }
            }
            .listRowBackground(CYDS.Tone.card)
            Section("templateAuthor.timer") {
                Toggle("templateAuthor.moduleEnabled", isOn: .init(get: { model.draft.advanced.enabled("timer") }, set: { model.draft.advanced.set("timer", "enabled", .bool($0)) })).toggleStyle(.chein)
                    .accessibilityIdentifier("creatorComposition.timerEnabled")
                if model.draft.advanced.enabled("timer") { field("timer", "durationSeconds") }
                NavigationLink { TemplateTimerOutcomeEditorView(model: model) } label: {
                    TemplateTimerOutcomeEntryLabel()
                }.accessibilityIdentifier("templateTimerOutcome.open")
            }
            .listRowBackground(CYDS.Tone.card)
            if !model.draft.advanced.issues.isEmpty {
                Section("templateAuthor.validationTitle") {
                    ForEach(Array(Set(model.draft.advanced.issues)).sorted(), id: \.self) {
                        Text(LocalizedStringKey($0))
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.danger)
                    }
                }
                .listRowBackground(CYDS.Tone.card)
            }
        }
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg)
        .cyTransparentEdgeNav()
        .disabled(!model.canEdit)
        .navigationTitle("templateAuthor.advanced")
        .navigationBarTitleDisplayMode(.inline)
        .cyCreatorAuthoringRoot()
    }
    private func field(_ section: String, _ key: String) -> some View {
        TemplateAuthoringField(key, text: .init(get: { model.draft.advanced.text(section, key) }, set: { model.draft.advanced.set(section, key, .string($0)) }))
    }

}

/// MP publish/temp tool picker (wxml:1699): an added tool carries `icon_tag_check`.
struct TemplateToolAddedMark: View {
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 18
    var body: some View {
        MPAsset.FeatureIcon.iconTagCheck.resizable().scaledToFit().frame(width: size, height: size)
            .accessibilityLabel(Text("publishModes.selected"))
    }
}
