import L06Messages
import CheinRoute
import SwiftUI
import UIKit
import PhotosUI
import AVFoundation
import CoreFoundation
import CoreTransferable
import UniformTypeIdentifiers

@MainActor struct ProjectEditChapterView: View {
    @ObservedObject var model: ProjectEditModel
    let chapterID: String
    var starterLease: ProjectEditStarterController.Destination? = nil
    var chapterOverride: Binding<ProjectEditChapter>? = nil
    var chapterIsCurrent: (() -> Bool)? = nil
    let mediaScope: ProjectStoryMediaChapterScope?
    private let mediaHost: ProjectStoryMediaChapterHost
    var pendingGap: ((String?) -> AnyView)? = nil
    var pendingMaterialName: String? = nil
    let initialIssueAnchor: String?
    @StateObject private var storyImages: ProjectStoryImagePresentation
    @StateObject private var storyAudios: ProjectStoryAudioPresentation
    @StateObject private var storyTemplates: ProjectStoryTemplatePresentation
    @StateObject private var pendingNodeRemoval: ProjectPendingNodeRemovalController
    @StateObject private var audioPreview: ProjectEditorAudioPreviewController
    @StateObject private var storyUndo: ProjectEditStoryMoveUndo
    @Environment(\.locale) private var storyImageLocale
    @Environment(\.scenePhase) private var audioPreviewScenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.playerContentImageUploader) private var chapterVideoUploader
    /// `chapterVideoError`. Cleared when a pick starts. After both uploads succeed it is the review sentence, or empty when `APPROVED`.
    @State private var chapterVideoError = ""
    @State private var chapterVideoSources = false
    @State private var chapterVideoSource: ChapterVideoSource?
    @State private var chapterVideoPicking = false
    @State private var chapterVideoCamera = false
    @State private var chapterVideoItem: PhotosPickerItem?
    @State private var chapterVideoToken = 0
    @State private var chapterVideoTask: Task<Void, Never>?
    @State private var showsPlayChoice = false
    @State private var showsGalleryLayouts = false
    @State private var showsSpeakers = false
    @State private var storyGameCreateRequest = false
    @State private var pendingSingleImage = false
    @State private var draggingBlockID: String?
    @State private var draggingNodeID: String?
    /// `storyEditor.selectedBlockKey`. A long press selects the image group so 删除图片组 can appear.
    @State private var selectedStoryBlockID: String?
    init(model: ProjectEditModel, chapterID: String, starterLease: ProjectEditStarterController.Destination? = nil,
         chapterOverride: Binding<ProjectEditChapter>? = nil, chapterIsCurrent: (() -> Bool)? = nil,
         mediaScope: ProjectStoryMediaChapterScope? = nil,
         pendingGap: ((String?) -> AnyView)? = nil, pendingMaterialName: String? = nil, initialIssueAnchor: String? = nil) {
        self.initialIssueAnchor = initialIssueAnchor
        self.model = model; self.chapterID = chapterID; self.starterLease = starterLease; self.chapterOverride = chapterOverride
        self.chapterIsCurrent = chapterIsCurrent; self.mediaScope = mediaScope; self.pendingGap = pendingGap; self.pendingMaterialName = pendingMaterialName
        let host: ProjectStoryMediaChapterHost = mediaScope.map(ProjectStoryMediaChapterHost.pending) ?? (chapterOverride == nil ? .ordinary : .unavailable)
        mediaHost = host
        _storyImages = StateObject(wrappedValue: .init(editor: model, host: host))
        _storyAudios = StateObject(wrappedValue: .init(editor: model, host: host))
        _storyTemplates = StateObject(wrappedValue: .init(editor: model, host: host))
        _pendingNodeRemoval = StateObject(wrappedValue: .init(model: model, chapterID: chapterID))
        _audioPreview = StateObject(wrappedValue: .init(editor: model, chapterID: chapterID))
        _storyUndo = StateObject(wrappedValue: .init())
    }
    private func imageText(_ key: StaticString, _ fallback: String.LocalizationValue) -> String {
        String(localized: LocalizedStringResource(key, defaultValue: fallback, locale: storyImageLocale))
    }
    private var chapter: Binding<ProjectEditChapter> {
        if let actual = mediaScope?.chapter(editor: model, chapterID: chapterID) { return actual }
        if let chapterOverride { return chapterOverride }
        if let starterLease { return model.starterChapter(starterLease) }
        return model.chapter(chapterID)
    }
    private var usesRealMediaChapter: Bool {
        mediaHost.allows(editor: model, chapterID: chapterID)
    }
    private var exists: Bool {
        if let chapterIsCurrent { return chapterIsCurrent() }
        if let starterLease { return model.isCurrentStarterChapter(starterLease) }
        return model.draft.chapters.contains { $0.id == chapterID }
    }
    private var activeThemeLook: CYThemeLook {
        let neon = ProjectEditLook.styleDefinition(model.draft.preserved).params.first { $0.key == "neon" }
        return CYThemeLook(
            style: ProjectEditLook.style(model.draft.preserved),
            palette: ProjectEditLook.palette(model.draft.preserved),
            neon: neon.map { ProjectEditLook.param(model.draft.preserved, $0) }
        ) ?? CYThemeLook(style: .stardust)
    }
    private var authoringPalette: CYGlassAuthoringPalette {
        CYGlassAuthoringPalette(
            base: CYDS.Tone.bg,
            topGlow: CYDS.Tone.bg,
            bottomGlow: CYDS.Tone.bg,
            glassTint: CYDS.Tone.card,
            accent: CYDS.Tone.info,
            onAccent: CYDS.Tone.onAccent
        )
    }
    private var isChinese: Bool { storyImageLocale.language.languageCode?.identifier == "zh" }
    private var usesPendingNodeRemoval: Bool {
        model.draft.product == .freeExplore && chapterOverride == nil && mediaScope == nil &&
        starterLease == nil && chapter.wrappedValue.blocks == nil
    }
    var body: some View {
        let handlesPendingRemoval = usesPendingNodeRemoval
        let removalCapture = handlesPendingRemoval ? pendingNodeRemoval.capture() : nil
        let imagePresentation = storyImages.presentation
        let audioPresentation = storyAudios.presentation
        let templateOpening = storyTemplates.opening
        let templateInsertion = usesRealMediaChapter ? storyTemplates.capture(chapterID: chapterID, before: nil) : nil
        let audioInsertion = usesRealMediaChapter ? storyAudios.captureInsertion(chapterID: chapterID, before: nil) : nil
        let imageOpening = usesRealMediaChapter ? storyImages.capture(chapterID: chapterID) : nil
        let handlesCityNodeRemoval = model.draft.product == .city && chapterOverride == nil && mediaScope == nil && starterLease == nil
        ProjectCityStoryNodeRemovalHost(model: model, chapterID: chapterID) { cityRemoval in
        let cityRemovalCapture = handlesCityNodeRemoval ? cityRemoval.capture() : nil
        ZStack {
            CYDS.Tone.bg.ignoresSafeArea()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    if exists {
                        if let pendingMaterialName {
                            CYGlassModuleCard(tint: authoringPalette.glassTint) {
                                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                    Text("projectPending.storyPlacementScope").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                                    Text(verbatim: pendingMaterialName).cyText(.bodyMedium).foregroundStyle(CYDS.Tone.text)
                                }
                            }
                        }

                        // Centered Trip Way glass sheet title header
                        VStack(spacing: CYDS.Space.x1) {
                            Text(verbatim: isChinese ? "章节名称" : "Chapter Title")
                                .cyText(.caption, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text2)
                            TextField("projectEdit.chapterName", text: chapter.name, axis: .vertical)
                                .cyText(.pageTitle, weight: .bold)
                                .foregroundStyle(CYDS.Tone.text)
                                .multilineTextAlignment(.center)
                                .accessibilityIdentifier("projectEdit.chapterName")
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, CYDS.Space.x2)

                        if chapter.wrappedValue.blocks == nil {
                            CYGlassModuleCard(tint: authoringPalette.glassTint) {
                                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                                    Text("projectEdit.chapterDetails")
                                        .cyText(.cardTitle)
                                        .foregroundStyle(CYDS.Tone.text)
                                    TextField("projectEdit.story", text: chapter.description, axis: .vertical)
                                        .lineLimit(4...12)
                                        .cyText(.body)
                                        .foregroundStyle(CYDS.Tone.text)
                                        .accessibilityIdentifier("projectEdit.story")
                                        .id("project-issue-anchor-story")
                                    if ProjectEditStarterPolicy.usesStoryEditor(product: model.draft.product, chapter: chapter.wrappedValue) || ProjectEditStoryContract.usesV2(model.draft) {
                                        Button {
                                            var c = chapter.wrappedValue
                                            let textBlock = ProjectEditBlock(kind: .text, content: c.description)
                                            let nodeBlocks = c.nodes.map { ProjectEditBlock(kind: .node, nodeID: $0.id) }
                                            c.blocks = [textBlock] + nodeBlocks
                                            chapter.wrappedValue = c
                                        } label: {
                                            CYGlassActionPill("projectEdit.enableStoryFlow", systemImage: "sparkles", tint: authoringPalette.glassTint)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("projectEdit.enableStoryFlow")
                                    }
                                }
                            }
                        }

                        chapterCompletionRequirementCard

                        chapterSettingsCard

                        if let blocks = chapter.wrappedValue.blocks {
                            chapterStoryBlocksCard(
                                blocks: blocks,
                                imagePresentation: imagePresentation,
                                audioPresentation: audioPresentation,
                                templateOpening: templateOpening,
                                templateInsertion: templateInsertion,
                                audioInsertion: audioInsertion,
                                imageOpening: imageOpening,
                                handlesCityNodeRemoval: handlesCityNodeRemoval,
                                cityRemoval: cityRemoval,
                                cityRemovalCapture: cityRemovalCapture
                            )
                        }

                        if handlesPendingRemoval {
                            CYGlassModuleCard(tint: authoringPalette.glassTint) {
                                ProjectPendingNodeRemovalStatus(controller: pendingNodeRemoval)
                            }
                        }
                        if handlesCityNodeRemoval {
                            CYGlassModuleCard(tint: authoringPalette.glassTint) {
                                ProjectCityStoryNodeRemovalStatus(controller: cityRemoval)
                            }
                        }

                        chapterNodesTimelineCard(
                            handlesPendingRemoval: handlesPendingRemoval,
                            removalCapture: removalCapture,
                            handlesCityNodeRemoval: handlesCityNodeRemoval,
                            cityRemoval: cityRemoval,
                            cityRemovalCapture: cityRemovalCapture
                        )

                        if let key = model.coordinator.messageKey {
                            CYGlassModuleCard(tint: authoringPalette.glassTint) {
                                Text(LocalizedStringKey(key))
                                    .cyText(.meta)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .accessibilityIdentifier("projectStoryAudio.localStatus")
                            }
                        }
                    } else if model.coordinator.session == nil {
                        CYSignInRequiredState(identifier: "projectEditChapter.signIn", title: Text("projectEdit.signIn"))
                    } else {
                        CYGlassModuleCard(tint: authoringPalette.glassTint) {
                            ContentUnavailableView {
                                Label { Text("projectEdit.chapterGone") } icon: { Image(systemName: "doc.questionmark") }
                            } description: {
                                Text("projectEdit.chapterGoneDetail")
                            }
                            .accessibilityIdentifier("projectEditChapter.gone")
                        }
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x4)
            }
            .overlay(alignment: .bottom) { storyUndoBar }
        }
        .cyCreatorAuthoringRoot()
        .modifier(ProjectEditIssueInitialScroll(anchor: initialIssueAnchor)).disabled(exists && !model.fullEdit)
            .appNavigationTitle(key: starterLease == nil && chapterOverride == nil ? "projectEdit.chapterDetails" : "projectEdit.storyFlow").navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
            .scrollDismissesKeyboard(.interactively)
            .cySheet(item: storyImages.binding(imagePresentation)) { original in
                ProjectStoryImageAuthorView(original: original, picker: model.storyImagePicker?(), apply: { storyImages.apply($0) }, close: { storyImages.close(original) })
                    .presentationDetents([.large]).presentationDragIndicator(.visible)
            }
            .cySheet(item: storyAudios.binding(audioPresentation)) { original in
                Group {
                    ProjectStoryAudioAuthorView(original: original, picker: model.storyAudioPicker?(), apply: { storyAudios.apply($0) }, close: { storyAudios.close(original) })
                }
                .presentationDetents([.large]).presentationDragIndicator(.visible)
            }
            .cySheet(item: storyTemplates.binding(templateOpening)) { original in
                Group {
                    ProjectStoryTemplateView(controller: storyTemplates, original: original)
                }
                .presentationDetents([.large]).presentationDragIndicator(.visible)
            }
            .modifier(ProjectPendingNodeRemovalPresentation(controller: pendingNodeRemoval))
            .modifier(ProjectCityStoryNodeRemovalPresentation(controller: cityRemoval))
            .onChange(of: model.draftMutationRevision) { _, _ in pendingNodeRemoval.synchronize(); audioPreview.synchronize() }
            .onChange(of: model.editorIncarnation) { _, _ in pendingNodeRemoval.retire(); audioPreview.retire() }
            .onChange(of: model.coordinator.session) { _, _ in audioPreview.retire() }
            .onChange(of: model.canEdit) { _, allowed in if !allowed { audioPreview.retire() } }
            .onChange(of: audioPreviewScenePhase) { _, next in if next != .active { audioPreview.retire() } }
            .onDisappear {
                chapterVideoToken += 1
                chapterVideoTask?.cancel()
                pendingNodeRemoval.retire(); audioPreview.retire()
                if let templateOpening { storyTemplates.close(templateOpening) }
                if let imagePresentation { storyImages.close(imagePresentation) }
                if let audioPresentation { storyAudios.close(audioPresentation) }
            }
        }.id(ProjectCityStoryNodeRemovalHostIdentity(owner: ObjectIdentifier(model), chapter: Data(chapterID.utf8)))
    }

    private var authoringChapterIndex: Int? { model.draft.chapters.firstIndex { $0.id == chapterID } }

    private var savedNodeIDs: [Int] { chapter.wrappedValue.nodes.compactMap { $0.localMetadata["id"]?.integer } }

    private func commitChapterRules(all: Bool, quantity: Int, overflow: String, groups: [[Int]]) {
        guard let index = authoringChapterIndex else { return }
        var draft = model.draft
        var slot = overflow
        if slot == ProjectEditChapterAuthoring.ownSlot {
            let existing = ProjectEditChapterAuthoring.completion(in: draft, chapterIndex: index).overflowSlot
            slot = existing.isEmpty ? ProjectEditChapterAuthoring.uniqueOverflowSlot(chapterIndex: index, existing: []) : existing
        }
        let issue = ProjectEditChapterAuthoring.saveRules(.init(all: all, quantity: quantity, overflowSlot: slot), groups: groups, chapterIndex: index, nodeIDs: savedNodeIDs, in: &draft)
        chapterAuthoringIssue = issue
        if issue == nil { model.draft = draft }
    }

    @State private var chapterAuthoringIssue: String?

    @ViewBuilder
    private var storyUndoBar: some View {
        if let text = storyUndo.text {
            HStack {
                Text(verbatim: text).cyText(.body).foregroundStyle(CYDS.Tone.text)
                Spacer(minLength: CYDS.Space.x3)
                if storyUndo.canUndo {
                    Button { undoStoryMove() } label: { Text("projectStory.undo.action") }
                        .buttonStyle(.cy(.text, fullWidth: false))
                        .accessibilityIdentifier("projectEdit.storyUndo")
                }
            }
            .padding(CYDS.Space.x4)
            .cyGlass(in: Capsule())
            .padding(CYDS.Space.pageX)
            .accessibilityIdentifier("projectEdit.storyUndoBar")
        }
    }

    private func undoStoryMove() {
        guard let blocks = storyUndo.undo() else { return }
        var updated = chapter.wrappedValue
        updated.blocks = blocks
        chapter.wrappedValue = updated
    }

    @ViewBuilder
    private var chapterCompletionRequirementCard: some View {
        // fabu/index.wxml chapter sheet: 章节奖励, 完成要求, 超出后补做一站, 章末配给, 章末消耗, 互斥选项, 背包, 途中彩蛋, 开场/结尾视频.
        let bookend = ProjectEditChapterAuthoring.isBookend(chapter.wrappedValue)
        if let index = authoringChapterIndex {
            let rules = ProjectEditChapterAuthoring.completion(in: model.draft, chapterIndex: index)
            let nodeCount = max(1, savedNodeIDs.count)
            CYGlassModuleCard(tint: authoringPalette.glassTint) {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    if !bookend {
                        Text(verbatim: isChinese ? "章节奖励" : "Chapter reward").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                        TextField(isChinese ? "选填" : "Optional", text: Binding(
                            get: { ProjectEditChapterAuthoring.rewardText(in: chapter.wrappedValue) },
                            set: { text in var updated = chapter.wrappedValue; ProjectEditChapterAuthoring.setReward(text, on: &updated); chapter.wrappedValue = updated }
                        ))
                        .accessibilityIdentifier("projectEdit.chapter.reward")
                        Divider()
                    }
                    Text(verbatim: isChinese ? "完成要求" : "Completion").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                    Toggle(isOn: Binding(get: { rules.all }, set: { commitChapterRules(all: $0, quantity: rules.quantity, overflow: $0 ? "" : rules.overflowSlot, groups: ProjectEditChapterAuthoring.exclusiveGroups(in: model.draft, chapterIndex: index)) })) {
                        Text(verbatim: isChinese ? "全部完成" : "Complete all stops")
                    }
                    .accessibilityIdentifier("projectEdit.chapter.completeAll")
                    if !rules.all {
                        Stepper(value: Binding(get: { min(max(1, rules.quantity), nodeCount) }, set: { commitChapterRules(all: false, quantity: $0, overflow: rules.overflowSlot, groups: ProjectEditChapterAuthoring.exclusiveGroups(in: model.draft, chapterIndex: index)) }), in: 1...nodeCount) {
                            Text(verbatim: isChinese ? "至少完成 \(min(max(1, rules.quantity), nodeCount)) 站" : "At least \(min(max(1, rules.quantity), nodeCount))")
                        }
                        .accessibilityIdentifier("projectEdit.chapter.minNodes")
                        Picker(isChinese ? "超出后补做一站" : "One more stop after the quota", selection: Binding(get: { rules.overflowSlot.isEmpty ? "" : ProjectEditChapterAuthoring.ownSlot }, set: { commitChapterRules(all: false, quantity: rules.quantity, overflow: $0, groups: ProjectEditChapterAuthoring.exclusiveGroups(in: model.draft, chapterIndex: index)) })) {
                            Text(verbatim: isChinese ? "不允许" : "Not allowed").tag("")
                            Text(verbatim: isChinese ? "单独额度" : "Its own slot").tag(ProjectEditChapterAuthoring.ownSlot)
                        }
                        .accessibilityIdentifier("projectEdit.chapter.overflow")
                    }
                    chapterRuntimeExtras(index: index)
                    if let chapterAuthoringIssue {
                        Text(verbatim: chapterAuthoringIssue).cyText(.meta).foregroundStyle(CYDS.Tone.danger)
                    }
                }
            }
            .id("project-issue-anchor-chapterCompletion")
        }
    }

    @ViewBuilder
    private func chapterRuntimeExtras(index: Int) -> some View {
        let bookend = ProjectEditChapterAuthoring.isBookend(chapter.wrappedValue)
        if bookend {
            Divider()
            chapterVideoControl
        }
        Divider()
        let cost = ProjectEditChapterAuthoring.costs(in: model.draft, chapterIndex: index)
        Stepper(value: Binding(get: { cost.hp }, set: { value in
            var draft = model.draft
            chapterAuthoringIssue = ProjectEditChapterAuthoring.saveCosts(.init(hp: value, luck: cost.luck, stats: cost.stats), chapterIndex: index, in: &draft)
            if chapterAuthoringIssue == nil { model.draft = draft }
        }), in: 0...999) { Text(verbatim: isChinese ? "章末消耗 · 生命 \(cost.hp)" : "End cost · HP \(cost.hp)") }
        .accessibilityIdentifier("projectEdit.chapter.hpCost")
        Stepper(value: Binding(get: { cost.luck }, set: { value in
            var draft = model.draft
            chapterAuthoringIssue = ProjectEditChapterAuthoring.saveCosts(.init(hp: cost.hp, luck: value, stats: cost.stats), chapterIndex: index, in: &draft)
            if chapterAuthoringIssue == nil { model.draft = draft }
        }), in: 0...999) { Text(verbatim: isChinese ? "章末消耗 · 幸运 \(cost.luck)" : "End cost · luck \(cost.luck)") }
        let ration = ProjectEditChapterAuthoring.ration(in: model.draft, chapterIndex: index)
        Toggle(isOn: Binding(get: { ration.enabled }, set: { on in
            var draft = model.draft
            var next = ration
            next.enabled = on
            if next.itemID.isEmpty { next.itemID = ProjectEditChapterAuthoring.items(in: draft).first?.id ?? "" }
            chapterAuthoringIssue = ProjectEditChapterAuthoring.saveRation(next, chapterIndex: index, in: &draft)
            if chapterAuthoringIssue == nil { model.draft = draft }
        })) { Text(verbatim: ration.enabled ? (isChinese ? "章末配给 · 已开启" : "End ration · on") : (isChinese ? "章末配给 · 不消耗物品" : "End ration · off")) }
        .accessibilityIdentifier("projectEdit.chapter.ration")
        if ration.enabled {
            TextField(isChinese ? "物品" : "Item", text: Binding(get: { ration.itemID }, set: { value in
                var draft = model.draft
                var next = ration
                next.itemID = value
                chapterAuthoringIssue = ProjectEditChapterAuthoring.saveRation(next, chapterIndex: index, in: &draft)
                if chapterAuthoringIssue == nil { model.draft = draft }
            }))
            .accessibilityIdentifier("projectEdit.chapter.rationItem")
        }
        let groups = ProjectEditChapterAuthoring.exclusiveGroups(in: model.draft, chapterIndex: index)
        if savedNodeIDs.count >= 2 {
            Button {
                let pair = Array(savedNodeIDs.prefix(2))
                commitChapterRules(all: false, quantity: max(1, savedNodeIDs.count - 1), overflow: "", groups: groups + [pair])
            } label: { Text(verbatim: isChinese ? "添加互斥选项" : "Add exclusive group") }
            .accessibilityIdentifier("projectEdit.chapter.exclusive")
        }
        ForEach(groups.indices, id: \.self) { groupIndex in
            Text(verbatim: (isChinese ? "互斥 " : "Exclusive ") + LocaleDisplay.list(groups[groupIndex].map(String.init), locale: storyImageLocale))
                .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
        }
        let bagOn = ProjectEditChapterAuthoring.allowDiscard(in: model.draft)
        Toggle(isOn: Binding(get: { bagOn }, set: { on in
            var draft = model.draft
            chapterAuthoringIssue = ProjectEditChapterAuthoring.saveBackpack(capacity: ProjectEditChapterAuthoring.capacity(in: draft), allowDiscard: on, grants: ProjectEditChapterAuthoring.grants(in: draft, chapterIndex: index), chapterIndex: index, in: &draft)
            if chapterAuthoringIssue == nil { model.draft = draft }
        })) { Text(verbatim: isChinese ? "背包 · 允许丢弃" : "Bag · allow discard") }
        .accessibilityIdentifier("projectEdit.chapter.bag")
        Button {
            var draft = model.draft
            var eggs = ProjectEditChapterAuthoring.eggs(in: draft, chapterIndex: index)
            eggs.append(.init(id: "e\(eggs.count + 1)", name: isChinese ? "彩蛋" : "Egg", content: isChinese ? "内容" : "Content"))
            chapterAuthoringIssue = ProjectEditChapterAuthoring.saveEggs(eggs, chapterIndex: index, in: &draft)
            if chapterAuthoringIssue == nil { model.draft = draft }
        } label: { Text(verbatim: isChinese ? "添加途中彩蛋" : "Add an egg") }
        .accessibilityIdentifier("projectEdit.chapter.egg")
        ForEach(ProjectEditChapterAuthoring.eggs(in: model.draft, chapterIndex: index)) { egg in
            Text(verbatim: egg.name).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
        }
    }

    /// `fabu/index.wxml` chapter video: heading, 添加视频 / 更换视频, 移除, and `chapterVideoError`.
    /// The live page does not paint a percent. The status line is that error, including 视频已提交审核，通过后可发布.
    /// `uploadChapterVideo` is one button. `wx.chooseMedia` `sourceType` is album and camera, so this button asks which source, then records or opens the library.
    @ViewBuilder
    private var chapterVideoControl: some View {
        let opening = chapter.wrappedValue.preserved["opening"] == .bool(true)
        let clip = ProjectEditChapterAuthoring.video(in: chapter.wrappedValue)
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text(verbatim: opening ? (isChinese ? "开场视频" : "Opening video") : (isChinese ? "结尾视频" : "Ending video"))
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
            Button {
                chapterVideoToken += 1
                chapterVideoTask?.cancel()
                chapterVideoError = ""
                chapterVideoSources = true
            } label: {
                HStack(spacing: CYDS.Space.x2) {
                    Image(systemName: "plus")
                        .accessibilityHidden(true)
                    Text(verbatim: clip.url.isEmpty ? (isChinese ? "添加视频" : "Add video") : (isChinese ? "更换视频" : "Replace video"))
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(CYDS.Tone.link)
            .accessibilityLabel(isChinese ? "上传章节视频" : "Upload chapter video")
            .accessibilityIdentifier("projectEdit.chapter.uploadVideo")
            .confirmationDialog(
                Text(verbatim: isChinese ? "上传章节视频" : "Upload chapter video"),
                isPresented: $chapterVideoSources,
                titleVisibility: .hidden
            ) {
                Button(isChinese ? "拍摄" : "Camera") { chapterVideoSource = .camera }
                Button(isChinese ? "从相册选择" : "Photo Library") { chapterVideoSource = .album }
                Button(isChinese ? "取消" : "Cancel", role: .cancel) {}
            }
            .onChange(of: chapterVideoSources) { _, showing in
                guard !showing, let source = chapterVideoSource else { return }
                chapterVideoSource = nil
                Task { @MainActor in
                    switch source {
                    case .album: chapterVideoPicking = true
                    case .camera: openChapterVideoCamera()
                    }
                }
            }
            .photosPicker(isPresented: $chapterVideoPicking, selection: $chapterVideoItem, matching: .videos)
            .cyFullScreenGlassCover(isPresented: $chapterVideoCamera) {
                ChapterVideoCameraCapture(
                    onVideo: { url in
                        chapterVideoCamera = false
                        beginChapterVideoUpload(cameraFile: url)
                    },
                    onCancel: { chapterVideoCamera = false },
                    onFail: {
                        chapterVideoCamera = false
                        chapterVideoError = appLocalized("projectEdit.chapterVideo.pickFailed", locale: storyImageLocale)
                    }
                )
                .ignoresSafeArea()
            }
            .onChange(of: chapterVideoItem) { _, item in
                guard let item else { return }
                chapterVideoItem = nil
                beginChapterVideoUpload(item)
            }
            if !clip.url.isEmpty {
                Button(action: clearChapterVideo) { Text(verbatim: isChinese ? "移除" : "Remove") }
                    .buttonStyle(.plain)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityLabel(isChinese ? "移除章节视频" : "Remove chapter video")
                    .accessibilityIdentifier("projectEdit.chapter.clearVideo")
            }
            if !chapterVideoError.isEmpty {
                Text(verbatim: chapterVideoError)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.danger)
                    .accessibilityIdentifier("projectEdit.chapter.videoError")
            }
        }
    }

    private func clearChapterVideo() {
        chapterVideoToken += 1
        chapterVideoTask?.cancel()
        chapterVideoError = ""
        var updated = chapter.wrappedValue
        ProjectEditChapterAuthoring.setVideo(url: "", poster: "", on: &updated)
        chapter.wrappedValue = updated
    }

    /// `sourceType` includes `camera`. Recording is the system camera of this same button, not a second control.
    private func openChapterVideoCamera() {
        let movie = UTType.movie.identifier
        guard UIImagePickerController.isSourceTypeAvailable(.camera),
              UIImagePickerController.availableMediaTypes(for: .camera)?.contains(movie) == true else {
            chapterVideoError = appLocalized("projectEdit.chapterVideo.pickFailed", locale: storyImageLocale)
            return
        }
        chapterVideoCamera = true
    }

    /// Poster then video. A later pick or 移除 bumps the token so a late response cannot replace the clip.
    private func beginChapterVideoUpload(_ item: PhotosPickerItem) {
        guard ProjectEditChapterAuthoring.isBookend(chapter.wrappedValue) else { return }
        chapterVideoTask?.cancel()
        chapterVideoToken += 1
        let token = chapterVideoToken
        let chapterID = chapter.wrappedValue.id
        chapterVideoError = ""
        let uploader = chapterVideoUploader
        chapterVideoTask = Task { @MainActor in
            let picked: ChapterVideoPick
            do {
                guard let file = try await item.loadTransferable(type: ChapterVideoPick.self) else {
                    if token == chapterVideoToken { chapterVideoError = appLocalized("projectEdit.chapterVideo.pickFailed", locale: storyImageLocale) }
                    return
                }
                picked = file
            } catch {
                if token == chapterVideoToken, !Task.isCancelled { chapterVideoError = appLocalized("projectEdit.chapterVideo.pickFailed", locale: storyImageLocale) }
                return
            }
            await uploadChapterVideo(file: picked.url, token: token, chapterID: chapterID, uploader: uploader)
        }
    }

    /// The camera records a movie. WeChat's chooser hands the same button an mp4, so this exports one before `videoError`.
    private func beginChapterVideoUpload(cameraFile url: URL) {
        guard ProjectEditChapterAuthoring.isBookend(chapter.wrappedValue) else {
            try? FileManager.default.removeItem(at: url)
            return
        }
        chapterVideoTask?.cancel()
        chapterVideoToken += 1
        let token = chapterVideoToken
        let chapterID = chapter.wrappedValue.id
        chapterVideoError = ""
        let uploader = chapterVideoUploader
        chapterVideoTask = Task { @MainActor in
            guard let mp4 = await ChapterVideoCameraFile.mp4(from: url) else {
                try? FileManager.default.removeItem(at: url)
                if token == chapterVideoToken, !Task.isCancelled { chapterVideoError = appLocalized("projectEdit.chapterVideo.pickFailed", locale: storyImageLocale) }
                return
            }
            await uploadChapterVideo(file: mp4, token: token, chapterID: chapterID, uploader: uploader)
        }
    }

    private func uploadChapterVideo(file url: URL, token: Int, chapterID: String, uploader: PlayerContentImageUploader?) async {
        defer { try? FileManager.default.removeItem(at: url) }
        guard token == chapterVideoToken, !Task.isCancelled else { return }
        let inspection = await ChapterVideoInspection.load(url)
            guard token == chapterVideoToken, !Task.isCancelled else { return }
            if let rejection = ProjectEditChapterVideoUpload.rejection(
                filename: inspection.filename, duration: inspection.duration, bytes: inspection.bytes, hasPoster: inspection.poster != nil
            ) {
                chapterVideoError = rejection
                return
            }
            guard let poster = inspection.poster else {
                chapterVideoError = appLocalized("projectEdit.chapterVideo.posterUnreadable", locale: storyImageLocale)
                return
            }
            // QA-589: the video leaves the phone without place, time and device.
            let copy: URL? = await L06VideoFile.withoutMetadata(url)
            defer { if let copy { L06VideoFile.remove(copy) } }
            guard token == chapterVideoToken, !Task.isCancelled else { return }
            guard let copy, let video = try? Data(contentsOf: copy) else {
                chapterVideoError = appLocalized("projectEdit.chapterVideo.uploadFailed", locale: storyImageLocale)
                return
            }
            guard let uploader else {
                chapterVideoError = appLocalized("projectEdit.chapterVideo.posterUploadFailed", locale: storyImageLocale)
                return
            }
            let posterResult = await ChapterVideoTransfer.post(
                uploader: uploader, bytes: poster, fileName: ProjectEditChapterVideoUpload.posterName, fileType: "jpg", mime: "image/jpeg"
            )
            guard token == chapterVideoToken, !Task.isCancelled else { return }
            guard posterResult.ok, let posterID = posterResult.assetID, ProjectEditChapterVideoUpload.reference(assetID: posterID) != nil else {
                chapterVideoError = ChapterVideoTransfer.sentence(posterResult.message, fallback: appLocalized("projectEdit.chapterVideo.posterUploadFailed", locale: storyImageLocale))
                return
            }
            let videoResult = await ChapterVideoTransfer.post(
                uploader: uploader, bytes: video, fileName: ProjectEditChapterVideoUpload.videoName, fileType: "mp4", mime: "video/mp4"
            )
            guard token == chapterVideoToken, !Task.isCancelled else { return }
            guard videoResult.ok, let stored = ProjectEditChapterVideoUpload.stored(assetID: videoResult.assetID, reviewState: videoResult.reviewState),
                  let posterRef = ProjectEditChapterVideoUpload.reference(assetID: posterID) else {
                chapterVideoError = ChapterVideoTransfer.sentence(videoResult.message, fallback: appLocalized("projectEdit.chapterVideo.uploadFailed", locale: storyImageLocale))
                return
            }
            guard chapter.wrappedValue.id == chapterID, ProjectEditChapterAuthoring.isBookend(chapter.wrappedValue) else { return }
            var updated = chapter.wrappedValue
            ProjectEditChapterAuthoring.setVideo(url: stored.reference, poster: posterRef, on: &updated)
            chapter.wrappedValue = updated
            chapterVideoError = stored.notice
    }

    @ViewBuilder
    private var chapterSettingsCard: some View {
        let isStandalone = chapterOverride == nil && mediaScope == nil && starterLease == nil
        let isFirstChapter = model.draft.chapters.first?.id == chapterID
        CYGlassModuleCard(tint: authoringPalette.glassTint) {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                ProjectEditChapterStorySettings(chapter: chapter, isFirst: isFirstChapter, model: isStandalone ? model : nil)
                    .id("project-issue-anchor-chapterSettings")
                if model.draft.product == .city && isStandalone && isFirstChapter {
                    ProjectInitialStateEntry(model: model, chapterID: chapterID).id(Data(chapterID.utf8))
                }
                if isStandalone && chapter.wrappedValue.preserved["opening"] != .bool(true) {
                    ProjectEditChapterHostUnlockSection(model: model, chapterID: chapterID)
                }
                if isStandalone {
                    ProjectChapterAudioField(model: model, chapterID: chapterID, preview: audioPreview).id(Data(chapterID.utf8))
                }
                if model.draft.product == .city && chapterOverride == nil {
                    ProjectChapterAtmosphereFields(model: model, chapterID: chapterID)
                } else if chapterOverride == nil && !ProjectChapterAtmosphere.canSubmit(chapter.wrappedValue) {
                    ProjectChapterAtmosphereUnsupportedNotice(chapter: chapter.wrappedValue, supportsSelection: false)
                }
            }
        }
    }

    @ViewBuilder
    private func chapterStoryBlocksCard(
        blocks: [ProjectEditBlock],
        imagePresentation: ProjectStoryImagePresentation.Presentation?,
        audioPresentation: ProjectStoryAudioPresentation.Presentation?,
        templateOpening: ProjectStoryTemplatePresentation.Opening?,
        templateInsertion: ProjectStoryTemplatePresentation.Opening?,
        audioInsertion: ProjectStoryAudioPresentation.Insertion?,
        imageOpening: ProjectStoryImagePresentation.Opening?,
        handlesCityNodeRemoval: Bool,
        cityRemoval: ProjectCityStoryNodeRemovalController,
        cityRemovalCapture: ProjectCityStoryNodeRemovalController.Capture?
    ) -> some View {
        let isOpening = chapter.wrappedValue.preserved["opening"] == .bool(true)
        let full = blocks.count >= 200
        CYGlassModuleCard(tint: authoringPalette.glassTint) {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                Text("projectEdit.storyFlow")
                    .cyText(.sectionTitle)
                    .foregroundStyle(CYDS.Tone.text)

                ForEach(Array(blocks.enumerated()), id: \.element.id) { index, block in
                    VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                        if let pendingGap { pendingGap(block.id) }
                        if usesRealMediaChapter { mediaGap(before: block.id) }
                        if model.fullEdit && blocks.count > 1 {
                            reorderControls(
                                index: index,
                                total: blocks.count,
                                moveUp: { moveBlock(at: index, offset: -1) },
                                moveDown: { moveBlock(at: index, offset: 1) }
                            )
                        }
                        if model.fullEdit && Self.removableKinds.contains(block.kind) {
                            Button(role: .destructive) { removeBlock(block.id) } label: {
                                Image(systemName: "trash")
                                    .cyText(.caption, weight: .semibold)
                                    .foregroundStyle(CYDS.Tone.danger)
                                    .frame(minWidth: 44, minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(verbatim: isChinese ? "删除" : "Delete"))
                            .accessibilityIdentifier("projectEdit.block.delete." + block.id)
                        }
                        chapterBlockRow(
                            block: block,
                            index: index,
                            total: blocks.count,
                            audioPresentation: audioPresentation,
                            handlesCityNodeRemoval: handlesCityNodeRemoval,
                            cityRemoval: cityRemoval,
                            cityRemovalCapture: cityRemovalCapture
                        )
                    }
                    .padding(draggingBlockID == block.id ? CYDS.Space.x2 : 0)
                    .overlay(
                        RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                            .strokeBorder(draggingBlockID == block.id ? CYDS.Tone.link : Color.clear, lineWidth: 1.5)
                    )
                    .draggable(block.id)
                    .dropDestination(for: String.self) { items, _ in
                        guard let sourceID = items.first else { return false }
                        draggingBlockID = nil
                        return moveBlock(id: sourceID, to: block.id)
                    } isTargeted: { targeted in
                        draggingBlockID = targeted ? block.id : (draggingBlockID == block.id ? nil : draggingBlockID)
                    }
                    if index < blocks.count - 1 {
                        Divider()
                    }
                }

                if let pendingGap { pendingGap(nil) }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CYDS.Space.x2) {
                        ForEach(ProjectEditStoryAddBar.items(castOn: ProjectEditStoryAddBar.castOn(model.draft)), id: \.self) { item in
                            Button {
                                addFromBar(item, isOpening: isOpening, imageOpening: imageOpening, audioInsertion: audioInsertion)
                            } label: {
                                CYGlassActionPill(LocalizedStringKey(item.labelKey), systemImage: "plus", tint: authoringPalette.glassTint)
                            }
                            .buttonStyle(.plain)
                            .disabled(full || (item == .play && !isOpening && (pendingGap != nil || chapter.wrappedValue.preserved["ending"]?.object != nil)))
                            .accessibilityLabel(Text("projectEdit.add.a11y \(appLocalized(String.LocalizationValue(item.labelKey), locale: storyImageLocale))"))
                            .accessibilityIdentifier(Self.barIdentifier(item))
                        }
                    }
                }
                .confirmationDialog(Text("projectEdit.add.playChoice"), isPresented: $showsPlayChoice, titleVisibility: .visible) {
                    Button("projectEdit.add.playPick") {
                        guard let templateInsertion, exists, storyImages.presentation == nil, storyAudios.presentation == nil else { return }
                        _ = storyTemplates.open(templateInsertion)
                    }
                    .disabled(templateInsertion == nil)
                    .accessibilityIdentifier("projectStoryTemplate.add")
                    Button("projectEdit.add.playCreate") { storyGameCreateRequest = true }
                        .accessibilityIdentifier("projectEdit.add.playCreate")
                }
                .cySheet(isPresented: $showsGalleryLayouts, onDismiss: {
                    guard pendingSingleImage else { return }
                    pendingSingleImage = false
                    if let imageOpening { openImage(imageOpening) }
                }) {
                    NavigationStack {
                        List(ProjectEditStoryAddBar.galleryLayouts, id: \.cells) { option in
                            Button {
                                showsGalleryLayouts = false
                                if option.cells == 1, imageOpening != nil {
                                    pendingSingleImage = true
                                } else {
                                    appendRawBlock(ProjectEditStoryAddBar.galleryBlock(layout: option.cells))
                                }
                            } label: {
                                Label { Text(verbatim: storyImageLocale.pick(option.zh, option.en)).foregroundStyle(CYDS.Tone.text) } icon: {
                                    Image(systemName: option.cells == 1 ? "photo" : "rectangle.grid.2x2")
                                        .foregroundStyle(CYDS.Tone.link)
                                }
                            }
                            .listRowBackground(CYDS.Tone.card)
                            .accessibilityIdentifier("projectEdit.add.galleryLayout.\(option.cells)")
                        }
                        .scrollContentBackground(.hidden)
                        .background(CYDS.Tone.bg)
                        .cyCreatorAuthoringRoot()
                        .navigationTitle(Text("projectEdit.add.gallery")).navigationBarTitleDisplayMode(.inline)
                        .cyTransparentEdgeNav()
                        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("action.close") { showsGalleryLayouts = false } } }
                    }
                    .presentationDetents([.medium])
                    .presentationDragIndicator(.visible)
                }
                .cySheet(isPresented: $showsSpeakers) {
                    NavigationStack {
                        List(ProjectEditStoryAddBar.speakers(model.draft)) { speaker in
                            Button {
                                showsSpeakers = false
                                if speaker.isNarrator { appendBlock(.text) }
                                else { appendRawBlock(ProjectEditStoryAddBar.lineBlock(speaker: speaker.value)) }
                            } label: {
                                Text(verbatim: storyImageLocale.pick(speaker.zh, speaker.en))
                                    .foregroundStyle(CYDS.Tone.text)
                            }
                            .listRowBackground(CYDS.Tone.card)
                            .accessibilityIdentifier("projectEdit.add.speaker.\(speaker.value)")
                        }
                        .scrollContentBackground(.hidden)
                        .background(CYDS.Tone.bg)
                        .cyCreatorAuthoringRoot()
                        .navigationTitle(Text("projectEdit.add.speakerTitle")).navigationBarTitleDisplayMode(.inline)
                        .cyTransparentEdgeNav()
                        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("action.close") { showsSpeakers = false } } }
                    }
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
                }

                if isOpening {
                    ProjectStoryGameCreationHost(model: model, chapterID: chapterID, request: $storyGameCreateRequest)
                }
                if imageOpening == nil && imagePresentation == nil {
                    Text(imageText("projectStoryImage.unavailable", "Image upload is not configured for this account or this chapter has not yet been saved in the editor. Existing references are preserved."))
                        .cyText(.meta).foregroundStyle(CYDS.Tone.text2).accessibilityIdentifier("projectStoryImage.unavailable")
                }
                if storyTemplates.state == .saveRequired {
                    Text("projectStoryTemplate.saveRequired").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("projectStoryTemplate.saveRequired")
                }
                if templateInsertion == nil && templateOpening == nil {
                    Text("projectStoryTemplate.unavailable").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("projectStoryTemplate.unavailable")
                }
                Menu("projectEdit.rich.addBlock") {
                    ForEach(ProjectEditRichStoryContract.richKinds.filter { ![.gallery, .branch, .line, .divider].contains($0) }, id: \.self) { kind in
                        Button(LocalizedStringKey("projectEdit.rich.kind." + kind.rawValue)) { appendBlock(kind) }
                    }
                    if !isOpening {
                        Button("projectStoryTemplate.add") {
                            guard let templateInsertion, exists, storyImages.presentation == nil, storyAudios.presentation == nil else { return }
                            _ = storyTemplates.open(templateInsertion)
                        }
                        .disabled(templateInsertion == nil).accessibilityIdentifier("projectStoryTemplate.add")
                    }
                    Button("projectEdit.rich.addNarrative") {
                        guard let node = chapter.wrappedValue.nodes.last else { return }
                        var block = ProjectEditBlock(kind: .text); block.selectBeat(.outcome); block.setField("field", .string("line")); block.nodeID = node.id
                        var c = chapter.wrappedValue; c.blocks?.append(block); chapter.wrappedValue = c
                    }.disabled(chapter.wrappedValue.nodes.isEmpty)
                }.disabled(full).accessibilityIdentifier("projectEdit.rich.addBlock")
            }
        }
        .id("project-issue-anchor-storyFlow")
    }

    @ViewBuilder
    private func chapterBlockRow(
        block: ProjectEditBlock,
        index: Int,
        total: Int,
        audioPresentation: ProjectStoryAudioPresentation.Presentation?,
        handlesCityNodeRemoval: Bool,
        cityRemoval: ProjectCityStoryNodeRemovalController,
        cityRemovalCapture: ProjectCityStoryNodeRemovalController.Capture?
    ) -> some View {
        switch block.kind {
        case .text:
            if chapterOverride == nil && mediaScope == nil && starterLease == nil && ProjectEmptyStoryTextRemoval.supports(block) {
                ProjectStoryTextField(model: model, chapterID: chapterID, blockID: block.id)
                    .id(ProjectStoryTextHostIdentity(owner: ObjectIdentifier(model), chapter: Data(chapterID.utf8), block: Data(block.id.utf8)))
            } else {
                TextField("projectEdit.story", text: blockBinding(block.id).content, axis: .vertical).lineLimit(3...12)
                    .accessibilityIdentifier("projectEdit.block." + block.id)
            }
            if chapterOverride == nil && mediaScope == nil && starterLease == nil && !block.isNarrative {
                ProjectStoryVariablePicker(model: model, chapterID: chapterID, blockID: block.id)
                    .id(ProjectStoryVariableHostIdentity(owner: ObjectIdentifier(model), chapter: Data(chapterID.utf8), block: Data(block.id.utf8)))
            }
            NavigationLink("projectEdit.rich.editDetails") { ProjectEditRichBlockEditor(model: model, block: blockBinding(block.id), chapterID: chapterID, chapterOverride: chapter) }
        case .node:
            NavigationLink { ProjectEditRichBlockEditor(model: model, block: blockBinding(block.id), chapterID: chapterID, chapterOverride: chapter) } label: {
                Label { Text(verbatim: chapter.wrappedValue.nodes.first { $0.id == block.nodeID }?.name ?? "") } icon: { Image(systemName: "mappin.circle") }
            }
        case .image, .audio:
            ProjectEditReferenceField(title: LocalizedStringKey(block.kind == .image ? "projectEdit.imageReference" : "projectEdit.audioReference"), value: blockBinding(block.id).url, identifier: "projectEdit.block." + block.id, showsDeferredHint: false)
            if block.kind == .image {
                let replacement = usesRealMediaChapter ? storyImages.capture(chapterID: chapterID, replacing: block.id) : nil
                Button(imageText("projectStoryImage.replace", "Choose a replacement image")) {
                    guard let replacement, exists else { return }; openImage(replacement)
                }.buttonStyle(.cy(.text, fullWidth: false)).disabled(replacement == nil).accessibilityIdentifier("projectStoryImage.replace." + block.id)
            }
            if block.kind == .audio {
                if chapterOverride == nil && mediaScope == nil && starterLease == nil && !block.url.isEmpty {
                    ProjectEditorAudioPreviewEntry(controller: audioPreview, destination: .storyBlock(Data(block.id.utf8)))
                }
                let opening = usesRealMediaChapter ? storyAudios.capture(chapterID: chapterID, blockID: block.id) : nil
                let local = usesRealMediaChapter ? storyAudios.captureBlock(chapterID: chapterID, blockID: block.id) : nil
                if let name = block.localAudio, name.reference.utf8.elementsEqual(block.url.utf8) {
                    Text(verbatim: name.filename).accessibilityIdentifier("projectStoryAudio.blockName." + block.id)
                }
                if block.url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(imageText("projectStoryAudio.emptyBlock", "This empty audio block stays in the local draft. It is omitted from the submitted story until an audio reference is applied."))
                        .cyText(.meta).accessibilityIdentifier("projectStoryAudio.empty." + block.id)
                }
                Button(imageText("projectStoryAudio.open", "Choose or replace an audio file")) {
                    guard let opening, exists, storyImages.presentation == nil, storyAudios.presentation == nil, storyTemplates.opening == nil else { return }
                    audioPreview.retire(); storyAudios.open(opening)
                }.buttonStyle(.cy(.text, fullWidth: false)).disabled(opening == nil).accessibilityIdentifier("projectStoryAudio.open." + block.id)
                Button(imageText("projectStoryAudio.remove", "Remove this audio block"), role: .destructive) {
                    guard let local, exists, storyImages.presentation == nil, storyAudios.presentation == nil, storyTemplates.opening == nil else { return }
                    audioPreview.retire(); storyAudios.remove(local)
                }.buttonStyle(.plain).foregroundStyle(CYDS.Tone.danger).disabled(local == nil).accessibilityIdentifier("projectStoryAudio.remove." + block.id)
                if opening == nil && audioPresentation == nil {
                    Text(imageText("projectStoryAudio.unavailable", "Audio upload is not configured for this account or this chapter has not yet been saved in the editor. The existing block and reference remain editable locally."))
                        .cyText(.meta).accessibilityIdentifier("projectStoryAudio.unavailable." + block.id)
                }
            }
        case .branch:
            ProjectEditStoryBranchCard(block: block, chapterCount: model.draft.chapters.count,
                currentIndex: model.draft.chapters.firstIndex { $0.id == chapterID } ?? 0) {
                ProjectEditRichBlockEditor(model: model, block: blockBinding(block.id), chapterID: chapterID, chapterOverride: chapter,
                    allowsStoryConditionSource: chapterOverride == nil && mediaScope == nil && starterLease == nil,
                    allowsAlbumImageSource: chapterOverride == nil && mediaScope == nil && starterLease == nil)
            }
            .accessibilityIdentifier("projectEdit.rich.block." + block.id)
        case .gallery:
            ProjectEditStoryGalleryCard(block: blockBinding(block.id))
                .accessibilityIdentifier("projectEdit.rich.block." + block.id)
                .overlay(alignment: .topTrailing) {
                    // fabu/index.wxml gallery block: the close control is only on the selected group, labeled 删除图片组.
                    if selectedStoryBlockID == block.id {
                        Button { removeGalleryBlock(block.id) } label: {
                            Image(systemName: "xmark")
                                .cyText(.micro, weight: .bold)
                                .foregroundStyle(.white)
                                .frame(width: 22, height: 22)
                                .background(CYDS.Tone.danger, in: Circle())
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(CYDS.Space.x1)
                        .accessibilityLabel(Text(verbatim: isChinese ? "删除图片组" : "Delete image group"))
                        .accessibilityIdentifier("projectEdit.gallery.delete." + block.id)
                    }
                }
                .simultaneousGesture(LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                    guard model.fullEdit else { return }
                    selectedStoryBlockID = block.id
                })
        case .dream, .mood, .thought, .voice, .odd, .reveal, .line, .divider:
            NavigationLink { ProjectEditRichBlockEditor(model: model, block: blockBinding(block.id), chapterID: chapterID, chapterOverride: chapter,
                allowsStoryConditionSource: chapterOverride == nil && mediaScope == nil && starterLease == nil,
                allowsAlbumImageSource: chapterOverride == nil && mediaScope == nil && starterLease == nil) } label: { ProjectEditRichBlockSummary(block: block, nodes: chapter.wrappedValue.nodes) }
                .accessibilityIdentifier("projectEdit.rich.block." + block.id)
        }
    }

    private func chapterNodesTimelineCard(
        handlesPendingRemoval: Bool,
        removalCapture: ProjectPendingNodeRemovalController.Capture?,
        handlesCityNodeRemoval: Bool,
        cityRemoval: ProjectCityStoryNodeRemovalController,
        cityRemovalCapture: ProjectCityStoryNodeRemovalController.Capture?
    ) -> some View {
        let nodes = chapter.wrappedValue.nodes
        return CYGlassModuleCard(tint: authoringPalette.glassTint) {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                HStack {
                    Text("projectEdit.nodes")
                        .cyText(.sectionTitle)
                        .foregroundStyle(CYDS.Tone.text)
                    Spacer()
                    Button(action: addNode) {
                        CYGlassActionPill("projectEdit.addNode", systemImage: "plus", tint: authoringPalette.glassTint)
                    }
                    .buttonStyle(.plain)
                    .disabled(pendingGap != nil || chapter.wrappedValue.preserved["opening"] == .bool(true) || chapter.wrappedValue.preserved["ending"]?.object != nil || (model.draft.product == .city && !chapter.wrappedValue.hasRealStory) || (chapter.wrappedValue.blocks?.count ?? 0) >= 200)
                    .accessibilityIdentifier("projectEdit.addNode")
                }

                if nodes.isEmpty {
                    Label("projectEdit.nodes.empty", systemImage: "mappin.slash")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("projectEdit.nodes.empty")
                }

                ForEach(Array(nodes.enumerated()), id: \.element.id) { index, node in
                    let isLast = index == nodes.count - 1
                    let title = node.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? appLocalized("projectEdit.untitledNode", locale: storyImageLocale)
                        : node.name
                    CYGlassTimelineNode(
                        ordinal: index + 1,
                        title: title,
                        subtitle: node.address.isEmpty ? nil : node.address,
                        isLast: isLast,
                        tint: authoringPalette.glassTint
                    ) {
                        HStack(spacing: CYDS.Space.x2) {
                            NavigationLink {
                                ProjectEditNodeView(
                                    model: model,
                                    chapterID: chapterID,
                                    nodeID: node.id,
                                    starterLease: starterLease,
                                    chapterOverride: chapter,
                                    allowsGameplayRemoval: chapterOverride == nil && mediaScope == nil && starterLease == nil,
                                    allowsRouteMapping: chapterOverride == nil && mediaScope == nil && starterLease == nil
                                )
                            } label: {
                                CYGlassActionPill(verbatim: isChinese ? "编辑站点" : "Edit Stop", systemImage: "pencil", tint: authoringPalette.glassTint)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("projectEdit.node." + node.id)

                            Spacer(minLength: 0)

                            if model.fullEdit && nodes.count > 1 {
                                reorderControls(
                                    index: index,
                                    total: nodes.count,
                                    moveUp: { moveNode(at: index, offset: -1) },
                                    moveDown: { moveNode(at: index, offset: 1) }
                                )
                            }

                            if model.fullEdit {
                                let canDelete = !((handlesPendingRemoval && removalCapture == nil) || (handlesCityNodeRemoval && !cityRemoval.canRemove(node.id, captured: cityRemovalCapture)))
                                if canDelete {
                                    Button(role: .destructive) {
                                        let offsets = IndexSet(integer: index)
                                        if handlesCityNodeRemoval {
                                            cityRemoval.openNodes(offsets: offsets, captured: cityRemovalCapture)
                                        } else if handlesPendingRemoval {
                                            pendingNodeRemoval.open(offsets: offsets, captured: removalCapture)
                                        } else {
                                            var c = chapter.wrappedValue
                                            c.removeNode(id: node.id)
                                            chapter.wrappedValue = c
                                        }
                                    } label: {
                                        Image(systemName: "trash")
                                            .cyText(.caption)
                                            .foregroundStyle(CYDS.Tone.danger)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(draggingNodeID == node.id ? CYDS.Space.x1 : 0)
                    .overlay(
                        RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                            .strokeBorder(draggingNodeID == node.id ? CYDS.Tone.link : Color.clear, lineWidth: 1.5)
                    )
                    .draggable(node.id)
                    .dropDestination(for: String.self) { items, _ in
                        guard let sourceID = items.first else { return false }
                        draggingNodeID = nil
                        return moveNode(id: sourceID, to: node.id)
                    } isTargeted: { targeted in
                        draggingNodeID = targeted ? node.id : (draggingNodeID == node.id ? nil : draggingNodeID)
                    }
                }

                if model.draft.product == .city && !chapter.wrappedValue.hasRealStory {
                    Text("projectEdit.validation.story")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.danger)
                }
            }
        }
        .id("project-issue-anchor-nodes")
    }
    @ViewBuilder private func mediaGap(before blockID: String) -> some View {
        let image = storyImages.capture(chapterID: chapterID, insertingBefore: blockID)
        let audio = storyAudios.captureInsertion(chapterID: chapterID, before: blockID)
        let template = storyTemplates.capture(chapterID: chapterID, before: blockID)
        let ordinary = chapterOverride == nil && mediaScope == nil && starterLease == nil
        let text = ordinary ? ProjectStoryTextInsertionAction(model: model, chapterID: chapterID, beforeBlockID: blockID) : nil
        let rich = ordinary ? ProjectRichStoryInsertionAction(model: model, chapterID: chapterID, beforeBlockID: blockID) : nil
        Menu(imageText("projectStoryMedia.insertBefore", "Insert before this block")) {
            if ordinary { ProjectStoryTextInsertionButton(action: text, beforeBlockID: blockID) }
            if ordinary { ProjectRichStoryInsertionButton(action: rich, beforeBlockID: blockID) }
            Button("projectEdit.addImage") {
                guard let image, exists else { return }; openImage(image)
            }.disabled(image == nil).accessibilityIdentifier("projectStoryImage.insertBefore." + blockID)
            Button("projectEdit.addAudio") {
                guard let audio, exists, storyImages.presentation == nil, storyAudios.presentation == nil, storyTemplates.opening == nil else { return }
                _ = storyAudios.insertEmpty(chapterID: chapterID, captured: audio)
            }.disabled(audio == nil).accessibilityIdentifier("projectStoryAudio.insertBefore." + blockID)
            Button("projectStoryTemplate.add") {
                guard let template, exists, storyImages.presentation == nil, storyAudios.presentation == nil else { return }
                _ = storyTemplates.open(template)
            }.disabled(template == nil).accessibilityIdentifier("projectStoryTemplate.insertBefore." + blockID)
        }.disabled(!model.fullEdit || (text == nil && rich == nil && image == nil && audio == nil && template == nil))
            .accessibilityIdentifier("projectStoryMedia.gap." + blockID)
    }
    private func openImage(_ opening: ProjectStoryImagePresentation.Opening) {
        guard exists, storyImages.presentation == nil, storyAudios.presentation == nil, storyTemplates.opening == nil else { return }
        storyImages.open(opening)
    }
    /// The actual button action rechecks current chapter state; disabled rendering is not a write guard.
    func addNode() {
        guard exists, model.fullEdit, pendingGap == nil else { return }
        var current = chapter.wrappedValue
        do { try current.addNode(product: model.draft.product); chapter.wrappedValue = current }
        catch { /* Existing inline story/role state explains why the action cannot proceed. */ }
    }
    private func blockBinding(_ id: String) -> Binding<ProjectEditBlock> {
        Binding(get: { chapter.wrappedValue.blocks?.first { $0.id == id } ?? .init(kind: .text) }, set: { value in
            var c = chapter.wrappedValue
            guard let index = c.blocks?.firstIndex(where: { $0.id == id }) else { return }
            c.blocks?[index] = value; chapter.wrappedValue = c
        })
    }
    /// One MP 「添加」 bar tap. 玩法 is a located node, except in an opening chapter where it is a story game picked or
    /// created from play templates (MP fabu index.js:2096-2097).
    private func addFromBar(_ item: ProjectEditStoryAddBar.Item, isOpening: Bool,
                            imageOpening: ProjectStoryImagePresentation.Opening?,
                            audioInsertion: ProjectStoryAudioPresentation.Insertion?) {
        guard exists else { return }
        switch item {
        case .text: appendBlock(.text)
        case .line: showsSpeakers = true
        case .gallery: showsGalleryLayouts = true
        case .audio:
            guard storyImages.presentation == nil, storyAudios.presentation == nil, storyTemplates.opening == nil else { return }
            if !usesRealMediaChapter { appendBlock(.audio) }
            else if let audioInsertion { _ = storyAudios.insertEmpty(chapterID: chapterID, captured: audioInsertion) }
        case .play:
            if isOpening { showsPlayChoice = true } else { addNode() }
        case .branch: appendBlock(.branch)
        case .divider: appendBlock(.divider)
        }
    }
    /// Bar items keep the identifiers the existing flows use (text / image / audio / story template).
    private static func barIdentifier(_ item: ProjectEditStoryAddBar.Item) -> String {
        switch item {
        case .text: return "projectStarter.addText"
        case .gallery: return "projectStoryImage.add"
        case .audio: return "projectStoryAudio.add"
        default: return "projectEdit.add." + item.rawValue
        }
    }
    private func appendRawBlock(_ block: ProjectEditBlock) {
        var c = chapter.wrappedValue; guard let count = c.blocks?.count, count < 200 else { return }
        c.blocks?.append(block); chapter.wrappedValue = c
    }
    private func appendBlock(_ kind: ProjectEditBlock.Kind) {
        var c = chapter.wrappedValue; guard let count = c.blocks?.count, count < 200 else { return }
        c.blocks?.append(ProjectEditRichStoryContract.defaultBlock(kind)); chapter.wrappedValue = c
    }

    @ViewBuilder
    private func reorderControls(index: Int, total: Int, moveUp: @escaping () -> Void, moveDown: @escaping () -> Void) -> some View {
        HStack(spacing: CYDS.Space.x2) {
            Image(systemName: "line.3.horizontal")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text3)
                .accessibilityHidden(true)
            Button(action: moveUp) {
                Image(systemName: "chevron.up")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(index > 0 ? CYDS.Tone.text2 : CYDS.Tone.text3.opacity(0.4))
            }
            .buttonStyle(.plain)
            .disabled(index <= 0)
            .accessibilityLabel(Text(verbatim: isChinese ? "上移" : "Move Up"))
            Button(action: moveDown) {
                Image(systemName: "chevron.down")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(index < total - 1 ? CYDS.Tone.text2 : CYDS.Tone.text3.opacity(0.4))
            }
            .buttonStyle(.plain)
            .disabled(index >= total - 1)
            .accessibilityLabel(Text(verbatim: isChinese ? "下移" : "Move Down"))
        }
    }

    /// `removeStoryMedia` for a gallery block: drop the group and offer 撤销 for five seconds.
    private func removeGalleryBlock(_ id: String) {
        guard model.fullEdit else { return }
        var current = chapter.wrappedValue
        guard var blocks = current.blocks, let index = blocks.firstIndex(where: { $0.id == id && $0.kind == .gallery }) else { return }
        storyUndo.record(blocks, message: String(localized: LocalizedStringResource("projectStory.undo.deleted", locale: storyImageLocale)))
        blocks.remove(at: index)
        current.blocks = blocks
        chapter.wrappedValue = current
        if selectedStoryBlockID == id { selectedStoryBlockID = nil }
    }

    /// Node, gallery and audio blocks keep their own removal; the rest are removed here with 撤销 for five seconds.
    private static let removableKinds: Set<ProjectEditBlock.Kind> = [.text, .image, .branch, .dream, .mood, .thought, .voice, .odd, .reveal, .line, .divider]

    private func removeBlock(_ id: String) {
        guard model.fullEdit else { return }
        var current: ProjectEditChapter = chapter.wrappedValue
        guard var blocks: [ProjectEditBlock] = current.blocks,
              let index: Int = blocks.firstIndex(where: { $0.id == id && Self.removableKinds.contains($0.kind) }) else { return }
        storyUndo.record(blocks, message: String(localized: LocalizedStringResource("projectStory.undo.deleted", locale: storyImageLocale)))
        blocks.remove(at: index)
        current.blocks = blocks
        chapter.wrappedValue = current
        if selectedStoryBlockID == id { selectedStoryBlockID = nil }
    }

    private func moveBlock(id draggedID: String, to destinationID: String) -> Bool {
        guard model.fullEdit, draggedID != destinationID else { return false }
        var c = chapter.wrappedValue
        guard var blocks = c.blocks,
              let fromIndex = blocks.firstIndex(where: { $0.id == draggedID }),
              let toIndex = blocks.firstIndex(where: { $0.id == destinationID }) else { return false }
        let targetIndex = toIndex > fromIndex ? toIndex + 1 : toIndex
        let previousBlocks = blocks
        withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
            blocks.move(fromOffsets: IndexSet(integer: fromIndex), toOffset: targetIndex)
            c.blocks = blocks
            chapter.wrappedValue = c
        }
        CYHaptics.impactLight.play()
        storyUndo.record(previousBlocks, message: storyMovedMessage((blocks.firstIndex { $0.id == draggedID } ?? 0) + 1))
        return true
    }

    private func moveBlock(at index: Int, offset: Int) {
        guard model.fullEdit else { return }
        var c = chapter.wrappedValue
        guard var blocks = c.blocks else { return }
        let next = index + offset
        guard blocks.indices.contains(index), blocks.indices.contains(next) else { return }
        let previousBlocks = blocks
        withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
            blocks.swapAt(index, next)
            c.blocks = blocks
            chapter.wrappedValue = c
        }
        CYHaptics.impactLight.play()
        storyUndo.record(previousBlocks, message: storyMovedMessage(next + 1))
    }

    /// MP `_storyUndoBar('已移到第 ' + (to + 1) + ' 位')` (cloud-1209 publish-pages).
    private func storyMovedMessage(_ position: Int) -> String {
        String(localized: LocalizedStringResource("projectStory.undo.moved \(position)", locale: storyImageLocale))
    }

    private func moveNode(id draggedID: String, to destinationID: String) -> Bool {
        guard model.fullEdit, draggedID != destinationID else { return false }
        var c = chapter.wrappedValue
        guard let fromIndex = c.nodes.firstIndex(where: { $0.id == draggedID }),
              let toIndex = c.nodes.firstIndex(where: { $0.id == destinationID }) else { return false }
        let targetIndex = toIndex > fromIndex ? toIndex + 1 : toIndex
        withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
            c.nodes.move(fromOffsets: IndexSet(integer: fromIndex), toOffset: targetIndex)
            chapter.wrappedValue = c
        }
        CYHaptics.impactLight.play()
        return true
    }

    private func moveNode(at index: Int, offset: Int) {
        guard model.fullEdit else { return }
        var c = chapter.wrappedValue
        let next = index + offset
        guard c.nodes.indices.contains(index), c.nodes.indices.contains(next) else { return }
        withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
            c.nodes.swapAt(index, next)
            chapter.wrappedValue = c
        }
        CYHaptics.impactLight.play()
    }
}

@MainActor struct ProjectEditNodeView: View {
    @ObservedObject var model: ProjectEditModel
    let chapterID: String
    let nodeID: String
    var starterLease: ProjectEditStarterController.Destination? = nil
    var chapterOverride: Binding<ProjectEditChapter>? = nil
    var initialIssueAnchor: String? = nil
    var allowsGameplayRemoval: Bool? = nil
    var allowsRouteMapping: Bool? = nil
    @Environment(\.locale) private var locale
    @Environment(\.projectBoundTemplateCopy) private var boundTemplateCopy
    @State private var copySession = ProjectEditBoundTemplate.CopySession()
    @State private var copyToken = 0
    @State private var originalTemplateEditor: BoundTemplateEditorToken?
    private var isChinese: Bool { locale.language.languageCode?.identifier == "zh" }
    private var activeThemeLook: CYThemeLook {
        let neon = ProjectEditLook.styleDefinition(model.draft.preserved).params.first { $0.key == "neon" }
        return CYThemeLook(
            style: ProjectEditLook.style(model.draft.preserved),
            palette: ProjectEditLook.palette(model.draft.preserved),
            neon: neon.map { ProjectEditLook.param(model.draft.preserved, $0) }
        ) ?? CYThemeLook(style: .stardust)
    }
    private var authoringPalette: CYGlassAuthoringPalette {
        CYGlassAuthoringPalette(
            base: CYDS.Tone.bg,
            topGlow: CYDS.Tone.bg,
            bottomGlow: CYDS.Tone.bg,
            glassTint: CYDS.Tone.card,
            accent: CYDS.Tone.info,
            onAccent: CYDS.Tone.onAccent
        )
    }
    private var targetChapter: Binding<ProjectEditChapter> { chapterOverride ?? starterLease.map { model.starterChapter($0) } ?? model.chapter(chapterID) }
    private var node: Binding<ProjectEditNode> {
        Binding(get: { targetChapter.wrappedValue.nodes.first { $0.id == nodeID } ?? .init() }, set: { value in
            var c = targetChapter.wrappedValue
            guard let i = c.nodes.firstIndex(where: { $0.id == nodeID }) else { return }
            c.nodes[i] = value; targetChapter.wrappedValue = c
        })
    }
    var body: some View {
        let lease = model.currentReviewLease()
        let exists = targetChapter.wrappedValue.nodes.contains { $0.id == nodeID }
        let allowExtensions = allowsGameplayRemoval ?? (chapterOverride == nil && starterLease == nil)
        let allowRouting = allowsRouteMapping ?? (chapterOverride == nil && starterLease == nil)
        let currentNode = node.wrappedValue
        let hasCoordinates = !currentNode.longitude.isEmpty && !currentNode.latitude.isEmpty
        ZStack {
            CYDS.Tone.bg.ignoresSafeArea()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    // Centered Trip Way Create Activity header
                    VStack(spacing: CYDS.Space.x1) {
                        Text(verbatim: isChinese ? "站点名称" : "Stop Title")
                            .cyText(.caption, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text2)
                        TextField("projectEdit.nodeName", text: node.name, axis: .vertical)
                            .cyText(.pageTitle, weight: .bold)
                            .foregroundStyle(CYDS.Tone.text)
                            .multilineTextAlignment(.center)
                            .accessibilityIdentifier("projectEdit.nodeName")
                            .id("project-issue-anchor-nodeName")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, CYDS.Space.x2)

                    // Stacked CYGlassConfigRow capsule rows
                    CYGlassConfigRow(
                        systemImage: "mappin.and.ellipse",
                        verbatimTitle: isChinese ? "地点位置" : "Location",
                        subtitle: currentNode.address.isEmpty
                            ? (hasCoordinates ? appLocalized("projectEdit.nodePlace.set", locale: locale) : appLocalized("projectEdit.nodePlace.unset", locale: locale))
                            : currentNode.address,
                        tint: authoringPalette.glassTint
                    ) {
                        if allowExtensions {
                            ProjectNodePlacePickerEntry(model: model, chapterID: chapterID, nodeID: nodeID)
                                .cyText(.caption, weight: .semibold)
                                .foregroundStyle(authoringPalette.accent)
                                .padding(.horizontal, CYDS.Space.x3)
                                .padding(.vertical, CYDS.Space.x2)
                                .background(authoringPalette.glassTint, in: Capsule())
                                .cyGlass(in: Capsule())
                        } else {
                            Text(LocalizedStringKey(hasCoordinates ? "projectEdit.nodePlace.set" : "projectEdit.nodePlace.unset"))
                                .cyText(.caption, weight: .semibold)
                                .foregroundStyle(hasCoordinates ? CYDS.Tone.text2 : CYDS.Tone.danger)
                        }
                    }
                    .accessibilityIdentifier("projectEdit.nodePlace")
                    .id("project-issue-anchor-coordinates")

                    if allowExtensions {
                        CYGlassModuleCard(tint: authoringPalette.glassTint) {
                            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                                HStack(spacing: CYDS.Space.x2) {
                                    Image(systemName: "photo.on.rectangle")
                                        .foregroundStyle(CYDS.Tone.text2)
                                        .accessibilityHidden(true)
                                    Text(verbatim: isChinese ? "站点封面" : "Stop Cover")
                                        .cyText(.bodyMedium)
                                        .foregroundStyle(CYDS.Tone.text)
                                    Spacer(minLength: 0)
                                    if !currentNode.imgUrl.isEmpty {
                                        Text(verbatim: isChinese ? "已设置封面" : "Cover set")
                                            .cyText(.caption)
                                            .foregroundStyle(CYDS.Tone.text2)
                                    }
                                }
                                if chapterOverride == nil && starterLease == nil {
                                    ProjectNodeImageAuthorField(model: model, chapterID: chapterID, nodeID: nodeID)
                                        .id(ProjectNodeImageHostIdentity(owner: ObjectIdentifier(model), chapter: Data(chapterID.utf8), node: Data(nodeID.utf8)))
                                        .cyText(.meta)
                                }
                                ProjectNodePhotoRemovalField(model: model, chapterID: chapterID, nodeID: nodeID)
                                    .id([Data(chapterID.utf8), Data(nodeID.utf8)])
                                    .cyText(.meta)
                            }
                        }
                    }

                    CYGlassConfigRow(
                        systemImage: "gamecontroller",
                        verbatimTitle: isChinese ? "玩法模板" : "Gameplay",
                        subtitle: (currentNode.templateID ?? 0) > 0 ? appLocalized("projectEdit.gameplayLinked", locale: locale) : nil,
                        tint: authoringPalette.glassTint
                    ) {
                        let sharedSites = ProjectEditBoundTemplate.sites(model.draft, templateID: currentNode.templateID ?? 0, node: currentNode)
                        let sharedTemplate = allowExtensions && model.draft.owner == .personal && sharedSites.count > 1
                        VStack(alignment: .trailing, spacing: CYDS.Space.x1) {
                            if sharedTemplate {
                                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                    Text(verbatim: isChinese ? "此玩法用于 \(sharedSites.count) 个节点" : "This gameplay is on \(sharedSites.count) stops")
                                        .cyText(.meta)
                                        .foregroundStyle(CYDS.Tone.text)
                                        .accessibilityIdentifier("projectEdit.template.sharedCount")
                                    ForEach(sharedSites) { site in
                                        Text(verbatim: site.label)
                                            .cyText(.meta)
                                            .foregroundStyle(CYDS.Tone.text2)
                                    }
                                    if !copySession.uncertain {
                                        Button { copyBoundTemplate(sites: sharedSites.count) } label: {
                                            Text(verbatim: copySession.busy
                                                 ? (isChinese ? "正在另存…" : "Saving a copy…")
                                                 : (isChinese ? "仅为本站另存副本" : "Save a copy for this stop"))
                                        }
                                        .disabled(copySession.busy)
                                        .accessibilityIdentifier("projectEdit.template.copy")
                                    }
                                    Button {
                                        if let id = currentNode.templateID, id > 0 { originalTemplateEditor = BoundTemplateEditorToken(id: id) }
                                    } label: {
                                        Text(verbatim: isChinese ? "修改原模板  影响 \(sharedSites.count) 个节点" : "Edit the original · affects \(sharedSites.count) stops")
                                    }
                                    .foregroundStyle(CYDS.Tone.link)
                                    .accessibilityIdentifier("projectEdit.template.editOriginal")
                                    if let error = copySession.error {
                                        Text(verbatim: error)
                                            .cyText(.meta)
                                            .foregroundStyle(CYDS.Tone.danger)
                                            .accessibilityIdentifier("projectEdit.template.copyFailure")
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            if allowExtensions && model.draft.owner == .personal && !sharedTemplate {
                                ProjectNodeTemplateSelectionField(model: model, chapterID: chapterID, nodeID: nodeID)
                                    .id([Data(chapterID.utf8), Data(nodeID.utf8)])
                                    .cyText(.caption, weight: .semibold)
                                    .foregroundStyle(authoringPalette.accent)
                                ProjectNodeTemplateCreationField(model: model, chapterID: chapterID, nodeID: nodeID)
                                    .id([Data(chapterID.utf8), Data(nodeID.utf8)])
                                    .cyText(.caption)
                            } else if !(allowExtensions && model.draft.owner == .personal),
                                      CheinUnservedFeature.merchantAuthoring.isShown { // 1.0: merchant drafts are not served
                                ProjectMerchantDraftField(context: .init(
                                    model: model,
                                    node: node,
                                    sourceID: "saved:\(chapterID):\(nodeID)",
                                    nodeRevision: { model.draftMutationRevision },
                                    isCurrent: { model.fullEdit && targetChapter.wrappedValue.nodes.contains { $0.id == nodeID } }
                                ))
                                .cyText(.caption, weight: .semibold)
                            }
                            if allowExtensions && (currentNode.templateID ?? 0) > 0 {
                                ProjectNodeGameplayRemovalField(model: model, chapterID: chapterID, nodeID: nodeID)
                                    .id([Data(chapterID.utf8), Data(nodeID.utf8)])
                                    .cyText(.caption)
                            }
                        }
                    }
                    .id("project-issue-anchor-gameplay")
                    if allowExtensions && model.draft.owner == .personal && (currentNode.templateID ?? 0) > 0 {
                        ProjectEditSharedTemplateCard(model: model, chapterID: chapterID, nodeID: nodeID)
                    }

                    nodeResourceAndEndingCard

                    if allowExtensions {
                        CYGlassModuleCard(tint: authoringPalette.glassTint) {
                            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                                HStack(spacing: CYDS.Space.x2) {
                                    Image(systemName: "clock")
                                        .foregroundStyle(CYDS.Tone.text2)
                                        .accessibilityHidden(true)
                                    Text(verbatim: isChinese ? "营业时间" : "Open Hours")
                                        .cyText(.bodyMedium)
                                        .foregroundStyle(CYDS.Tone.text)
                                }
                                ProjectNodeBusinessHoursField(model: model, chapterID: chapterID, nodeID: nodeID)
                                    .id(ProjectNodeBusinessHoursHostIdentity(owner: ObjectIdentifier(model), chapter: Data(chapterID.utf8), node: Data(nodeID.utf8)))
                                    .cyText(.meta)
                            }
                        }

                        CYGlassConfigRow(
                            systemImage: "timer",
                            verbatimTitle: isChinese ? "参考停留" : "Duration",
                            subtitle: isChinese ? "\(currentNode.nodeTime) 分钟" : "\(currentNode.nodeTime) min",
                            tint: authoringPalette.glassTint
                        ) {
                            ProjectNodeDurationField(model: model, chapterID: chapterID, nodeID: nodeID)
                                .id([Data(chapterID.utf8), Data(nodeID.utf8)])
                                .cyText(.caption, weight: .semibold)
                                .foregroundStyle(authoringPalette.accent)
                        }
                        .id("project-issue-anchor-nodeTime")
                    }

                    // Rounded CYGlassModuleCard for description, fallback address & raw image reference
                    let showsDescription = model.draft.product != .city
                    let showsAddress = !allowExtensions
                    let showsRawNodeImages = !(allowExtensions && chapterOverride == nil && starterLease == nil)
                    if showsDescription || showsAddress || showsRawNodeImages {
                        CYGlassModuleCard(tint: authoringPalette.glassTint) {
                            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                                Text("projectEdit.nodeDetails")
                                    .cyText(.cardTitle)
                                    .foregroundStyle(CYDS.Tone.text)

                                if showsDescription {
                                    let descriptionSource = ProjectEditNodeDescriptionSource(
                                        node: node,
                                        context: .init(
                                            model: model,
                                            sourceID: "saved:\(chapterID):\(nodeID)",
                                            isCurrent: { model.fullEdit && targetChapter.wrappedValue.nodes.contains { $0.id == nodeID } }
                                        )
                                    )
                                    ProjectEditNodeDescriptionField(source: descriptionSource)
                                        .id(descriptionSource.target)
                                }

                                if showsAddress {
                                    if showsDescription { Divider() }
                                    TextField("projectEdit.address", text: node.address)
                                        .cyText(.body)
                                        .foregroundStyle(CYDS.Tone.text)
                                        .accessibilityIdentifier("projectEdit.address")
                                }

                                if showsRawNodeImages {
                                    if showsDescription || showsAddress { Divider() }
                                    ProjectEditNodePhotoList(imgUrl: node.imgUrl)
                                }
                            }
                        }
                    }

                    CYGlassModuleCard(tint: authoringPalette.glassTint) {
                        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                            ProjectNodeNarrativeEntry(model: model, chapterID: chapterID, nodeID: nodeID)
                            if allowRouting && model.draft.product == .city {
                                Divider()
                                ProjectNodeRouteMappingEntry(model: model, chapterID: chapterID, nodeID: nodeID)
                                    .id([Data(chapterID.utf8), Data(nodeID.utf8)])
                            }
                            if chapterOverride == nil && starterLease == nil && exists {
                                Divider()
                                ProjectNodeArrivalEntry(
                                    model: model,
                                    nodeID: currentNode.localMetadata["id"]?.integer ?? 0,
                                    alternative: arrivalAlternative(currentNode)
                                )
                                Divider()
                                ProjectNodeNPCEntry(chapterID: chapterID, nodeID: nodeID, nodeName: currentNode.name, editable: model.fullEdit)
                            }
                        }
                    }

                    if let key = model.coordinator.messageKey {
                        CYGlassModuleCard(tint: authoringPalette.glassTint) {
                            Text(LocalizedStringKey(key))
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                                .accessibilityIdentifier("projectPrepared.nodeSaveStatus")
                        }
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x4)
            }
        }
        .cyCreatorAuthoringRoot()
        .onDisappear {
            copyToken += 1
            copySession.leave()
        }
        .cySheet(item: $originalTemplateEditor) { token in
            NavigationStack {
                Group {
                    if let id = MemberPlayTemplateID(rawValue: token.id) {
                        SessionOwnedTemplateConfigurationView(id: id)
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("action.cancel") { originalTemplateEditor = nil }
                    }
                }
            }
            .cySheet()
        }
        .modifier(ProjectEditIssueInitialScroll(anchor: initialIssueAnchor)).disabled(!model.fullEdit).appNavigationTitle("projectEdit.nodeDetails")
            .navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
            .scrollDismissesKeyboard(.interactively)
            .toolbar { ToolbarItem(placement: .confirmationAction) {
                Button("projectEdit.saveLocal") {
                    guard let lease, model.currentReviewLease() == lease, model.fullEdit,
                          targetChapter.wrappedValue.nodes.contains(where: { $0.id == nodeID }) else { return }
                    model.saveLocal()
                }.disabled(!model.fullEdit || !exists).accessibilityIdentifier("projectPrepared.saveNodeDraft")
            } }
    }
    /// `fabu/index.js` `onCopyBoundTemplate`. The copy is posted and this node is rebound. It does not open an editor.
    private func copyBoundTemplate(sites: Int) {
        let sourceID = node.wrappedValue.templateID ?? 0
        guard copySession.claim(templateID: sourceID, siteCount: sites) else { return }
        guard let boundTemplateCopy else {
            copySession.noteDetailMissing()
            return
        }
        let scope = model.draft.owner == .merchant ? "MERCHANT" : ""
        let nodeKey = ProjectEditTemplateBinding.nodeKey(node.wrappedValue)
        let token = copyToken
        Task {
            let detail: [String: ProjectEditJSON]
            do { detail = try await boundTemplateCopy.authorDetail(sourceID, scope) }
            catch {
                guard token == copyToken else { return }
                copySession.noteDetailMissing()
                return
            }
            guard token == copyToken else { return }
            guard ProjectEditBoundTemplate.acceptedAuthorDetail(detail, sourceID: sourceID) else {
                copySession.noteDetailMissing()
                return
            }
            guard nodeStill(sourceID, key: nodeKey) else {
                copySession.noteSheetChanged()
                return
            }
            let payload = ProjectEditBoundTemplate.copyPayload(detail, scope: scope)
            copySession.markDraftPosted()
            let reply: ProjectEditBoundTemplate.DraftReply
            do {
                let data = try await boundTemplateCopy.postDraft(payload)
                reply = ProjectEditBoundTemplate.interpretDraft(httpFailed: false, code: 200, data: data, message: nil)
            } catch let error as PlayerCapabilityFailure {
                switch error {
                case .outcomeUnknown:
                    reply = .uncertain(ProjectEditBoundTemplate.uncertainTransport)
                case .rejected(_, let message):
                    reply = ProjectEditBoundTemplate.interpretDraft(httpFailed: false, code: nil, data: nil, message: message)
                default:
                    reply = .refused(ProjectEditBoundTemplate.draftFailed)
                }
            } catch {
                reply = .uncertain(ProjectEditBoundTemplate.uncertainTransport)
            }
            guard token == copyToken else {
                if case .created(let id) = reply, nodeStill(sourceID, key: nodeKey) {
                    var draft = model.draft
                    if ProjectEditBoundTemplate.rebind(&draft, nodeID: nodeID, sourceID: sourceID, source: detail, newID: id, nodeKeyAtStart: nodeKey) {
                        model.draft = draft
                    }
                }
                return
            }
            switch reply {
            case .created(let id):
                guard nodeStill(sourceID, key: nodeKey) else {
                    copySession.noteNodeMoved()
                    return
                }
                var draft = model.draft
                if ProjectEditBoundTemplate.rebind(&draft, nodeID: nodeID, sourceID: sourceID, source: detail, newID: id, nodeKeyAtStart: nodeKey) {
                    model.draft = draft
                    copySession.finish(.created(id))
                } else {
                    copySession.noteNodeMoved()
                }
            case .refused, .uncertain:
                copySession.finish(reply)
            }
        }
    }
    private func nodeStill(_ sourceID: Int, key: String) -> Bool {
        let current = node.wrappedValue
        return current.templateID == sourceID && ProjectEditTemplateBinding.nodeKey(current) == key
            && targetChapter.wrappedValue.nodes.contains { $0.id == nodeID }
    }
    @ViewBuilder private var nodeResourceAndEndingCard: some View {
        let template = node.wrappedValue.localMetadata["templateInfo"]?.object ?? [:]
        let slots = ProjectEditTemplateBinding.slots(in: template)
        let plans = ProjectEditTemplateBinding.plans(in: template)
        let stored = ProjectEditTemplateBinding.binding(in: model.draft, node: node.wrappedValue)
        if !slots.isEmpty || !plans.isEmpty {
            CYGlassModuleCard(tint: authoringPalette.glassTint) {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    if !slots.isEmpty {
                        Text(verbatim: isChinese ? "对应主题资源" : "Theme resources").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                        ForEach(slots) { slot in
                            TextField(slot.label, text: Binding(get: { ProjectEditTemplateBinding.target(in: stored, slot: slot) }, set: { value in
                                var draft = model.draft
                                _ = ProjectEditTemplateBinding.bind(slot, target: value, node: node.wrappedValue, slots: slots, in: &draft)
                                model.draft = draft
                            }))
                            .accessibilityIdentifier("projectEdit.resource." + slot.key)
                        }
                    }
                    if !plans.isEmpty {
                        Text(verbatim: isChinese ? "方案对应的结局" : "Ending for each plan").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                        let endings = ProjectEditTemplateBinding.endingChapters(model.draft)
                        ForEach(plans) { plan in
                            Picker(plan.title.isEmpty ? plan.planKey : plan.title, selection: Binding(get: {
                                ProjectEditTemplateBinding.planEnding(in: stored, planKey: plan.planKey)
                            }, set: { value in
                                var draft = model.draft
                                _ = ProjectEditTemplateBinding.setPlanEnding(value, plan: plan, plans: plans, node: node.wrappedValue, in: &draft)
                                model.draft = draft
                            })) {
                                Text(verbatim: isChinese ? "请选择" : "Choose").tag("")
                                ForEach(endings, id: \.id) { ending in Text(verbatim: ending.title).tag(ending.id) }
                            }
                        }
                        if let issue = ProjectEditTemplateBinding.planIssue(binding: stored, plans: plans, chapterIndex: nil, finalChapterIndex: ProjectEditTemplateBinding.finalChapterIndex(model.draft)) {
                            Text(verbatim: issue).cyText(.meta).foregroundStyle(CYDS.Tone.danger)
                        }
                    }
                }
            }
        }
    }
    private func arrivalAlternative(_ value: ProjectEditNode) -> ProjectNodeArrivalAlternative? {
        guard let topicID = model.coordinator.snapshot?.topicID, topicID > 0,
              let taskID = value.localMetadata["id"]?.integer, taskID > 0 else { return nil }
        return ProjectNodeArrivalAlternative(topicID: topicID, taskID: taskID, merchantScope: model.draft.owner == .merchant)
    }
}

/// The existing node fields are shared by saved nodes and a temporary starter candidate.
@MainActor struct ProjectEditNodeFields: View {
    @Binding var node: ProjectEditNode
    var merchantDraftContext: ProjectMerchantDraftContext? = nil
    /// 1.0: merchant draft selection is not served (`api/merchant/authoring/draft-selection/*`,
    /// CheinUnservedFeature.merchantAuthoring); without it the field and its 玩法 header are not drawn.
    private var shownMerchantDraftContext: ProjectMerchantDraftContext? {
        UnservedFeatureEntries.gated(merchantDraftContext, shown: CheinUnservedFeature.merchantAuthoring.isShown)
    }
    var descriptionContext: ProjectEditNodeDescriptionContext? = nil
    /// C-F2: only the new-node sheets without a place picker still take typed coordinates (follow-up: picker there too).
    var typesCoordinates = false
    @Environment(\.locale) private var merchantDraftLocale
    func typedCoordinates() -> Self {
        var result = self; result.typesCoordinates = true; return result
    }
    func descriptionEditing(_ context: ProjectEditNodeDescriptionContext) -> Self {
        var result = self; result.descriptionContext = context; return result
    }
    func merchantDraftSelection(_ context: ProjectMerchantDraftContext) -> Self {
        var result = self; result.merchantDraftContext = context; return result
    }
    var body: some View {
        Group {
            Section("projectEdit.nodeDetails") {
                TextField("projectEdit.nodeName", text: $node.name).accessibilityIdentifier("projectEdit.nodeName").id("project-issue-anchor-nodeName")
                if let descriptionContext {
                    let descriptionSource = ProjectEditNodeDescriptionSource(node: $node, context: descriptionContext)
                    ProjectEditNodeDescriptionField(source: descriptionSource).id(descriptionSource.target)
                } else {
                    // Unscoped standalone forms keep their original Binding lifetime/semantics.
                    TextField("projectEdit.description", text: $node.description, axis: .vertical).lineLimit(3...8)
                        .accessibilityIdentifier("projectEdit.nodeDescription")
                }
                TextField("projectEdit.address", text: $node.address).accessibilityIdentifier("projectEdit.address")
                if typesCoordinates {
                    TextField("projectEdit.longitude", text: $node.longitude).keyboardType(.numbersAndPunctuation).accessibilityIdentifier("projectEdit.longitude").id("project-issue-anchor-coordinates")
                    TextField("projectEdit.latitude", text: $node.latitude).keyboardType(.numbersAndPunctuation).accessibilityIdentifier("projectEdit.latitude")
                } else {
                // C-F2 (MP ruling 2026-08-11): the place comes from the place picker only; coordinates are never typed.
                LabeledContent("projectEdit.nodePlace") {
                    if node.longitude.isEmpty || node.latitude.isEmpty {
                        Text("projectEdit.nodePlace.unset").foregroundStyle(CYColor.dangerText)
                    } else {
                        Text("projectEdit.nodePlace.set").foregroundStyle(.secondary)
                    }
                }
                .accessibilityIdentifier("projectEdit.nodePlace").id("project-issue-anchor-coordinates")
                }
                Stepper {
                    LabeledContent("projectEdit.nodeMinutes", value: String(node.nodeTime))
                } onIncrement: {
                    if let next = ProjectNodeDuration.adjusted(node.nodeTime, by: 1) { node.nodeTime = next }
                } onDecrement: {
                    if let next = ProjectNodeDuration.adjusted(node.nodeTime, by: -1) { node.nodeTime = next }
                }
                .disabled(!(0...ProjectNodeDuration.maximumMinutes).contains(node.nodeTime))
                .id("project-issue-anchor-nodeTime")
                ProjectEditNodePhotoList(imgUrl: $node.imgUrl)
            }
            Section {
                // The template is chosen by the selection field below; its number isn't shown to people.
                if let merchantDraftContext = shownMerchantDraftContext {
                    ProjectMerchantDraftField(context: merchantDraftContext).id(merchantDraftContext.id)
                } else if node.templateID != nil {
                    Label("projectEdit.gameplayLinked", systemImage: "checkmark.circle").foregroundStyle(.secondary)
                }
            } header: {
                if shownMerchantDraftContext != nil || node.templateID != nil { Text("projectEdit.gameplay") }
            }.id("project-issue-anchor-gameplay")
        }
    }
}

@MainActor struct ProjectEditTicketView: View {
    @ObservedObject var model: ProjectEditModel
    let ticketID: String
    var initialIssueAnchor: String? = nil
    @Environment(\.locale) private var locale
    private var isChinese: Bool { locale.language.languageCode?.identifier == "zh" }
    private var ticket: Binding<ProjectEditTicket> { model.ticket(ticketID) }
    private var refundPolicyText: String {
        if model.draft.product == .freeExplore {
            return isChinese ? "有效期开始前可全额退款；开始后或已核销不退" : "Full refund before validity starts; non-refundable after start or redemption"
        }
        return isChinese ? "集合时间前可全额退款；错过集合或已核销不退" : "Full refund before meetup time; non-refundable after meetup or redemption"
    }
    var body: some View {
        Form {
            Section("projectEdit.ticketDetails") {
                TextField("projectEdit.ticketName", text: ticket.name).accessibilityIdentifier("projectEdit.ticketName").id("project-issue-anchor-ticketName")
                TextField("projectEdit.ticketPrice", text: Binding(get: { ticket.wrappedValue.price }, set: { ticket.wrappedValue.price = ProjectEditValidation.typingPrice($0) })).keyboardType(.decimalPad).accessibilityIdentifier("projectEdit.ticketPrice").id("project-issue-anchor-price")
                TextField("projectEdit.totalStock", text: ticket.totalStock).keyboardType(.numberPad).accessibilityIdentifier("projectEdit.totalStock").id("project-issue-anchor-stock")
                if model.draft.product == .city {
                    TextField("projectEdit.teamSize", text: ticket.teamSize).keyboardType(.numberPad).id("project-issue-anchor-team")
                }
                TextField("projectEdit.description", text: ticket.description, axis: .vertical).lineLimit(3...8)
            }
            .listRowBackground(CYDS.Tone.card)
            // MP step3.wxml F12: only a 亲子票 asks for the child age band (no child name).
            if ticket.wrappedValue.isFamily {
                Section {
                    LabeledContent("mpPublish.ticket.childAgeMin") {
                        TextField("mpPublish.ticket.childAgeMin", text: ticket.childAgeMin, prompt: Text(verbatim: "3"))
                            .keyboardType(.numberPad).multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("projectEdit.childAgeMin")
                    }
                    LabeledContent("mpPublish.ticket.childAgeMax") {
                        TextField("mpPublish.ticket.childAgeMax", text: ticket.childAgeMax, prompt: Text(verbatim: "12"))
                            .keyboardType(.numberPad).multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("projectEdit.childAgeMax")
                    }
                } header: {
                    Text("mpPublish.ticket.familyComposition")
                } footer: {
                    Text("mpPublish.ticket.childAgeFooter")
                }
                .listRowBackground(CYDS.Tone.card)
                .id("project-issue-anchor-ticketChildAge")
            }
            Section("projectEdit.saleSchedule") {
                ProjectEditDateField(title: "projectEdit.saleStart", value: ticket.saleStartTime, identifier: "projectEdit.saleStart").dateEditing(.init(model: model, field: .saleStart(ticketID)))
                    .disabled(!ticket.wrappedValue.canEditSaleTime(end: false))
                ProjectEditDateField(title: "projectEdit.saleEnd", value: ticket.saleEndTime, identifier: "projectEdit.saleEnd").dateEditing(.init(model: model, field: .saleEnd(ticketID)))
                    .disabled(!ticket.wrappedValue.canEditSaleTime(end: true))
                if !ticket.wrappedValue.canEditSaleTime(end: false) || !ticket.wrappedValue.canEditSaleTime(end: true) {
                    Text("projectEdit.saleLegacy").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                }
            }
            .listRowBackground(CYDS.Tone.card)
            .id("project-issue-anchor-ticketSale")
            Section("projectEdit.ticketSchedule") {
                if model.draft.product == .freeExplore {
                    Toggle("projectEdit.syncThemeDates", isOn: model.ticketDateSync(ticketID))
                        .disabled(!ticket.wrappedValue.canEditThemeDateSync)
                        .accessibilityIdentifier("projectEdit.syncThemeDates")
                    if !ticket.wrappedValue.canEditThemeDateSync { Text("projectEdit.syncThemeDatesLegacy").cyText(.caption).foregroundStyle(CYDS.Tone.text2) }
                }
                if model.draft.product == .freeExplore && ticket.wrappedValue.syncsWithThemeDates {
                    let schedule = ticket.wrappedValue.schedule(in: model.draft)
                    LabeledContent("projectEdit.ticketStart", value: schedule.start).accessibilityIdentifier("projectEdit.ticketStart")
                    LabeledContent("projectEdit.ticketEnd", value: schedule.end).accessibilityIdentifier("projectEdit.ticketEnd")
                } else {
                    ProjectEditDateField(title: "projectEdit.ticketStart", value: ticket.startTime, identifier: "projectEdit.ticketStart").dateEditing(.init(model: model, field: .ticketStart(ticketID)))
                    ProjectEditDateField(title: "projectEdit.ticketEnd", value: ticket.endTime, identifier: "projectEdit.ticketEnd").dateEditing(.init(model: model, field: .ticketEnd(ticketID)))
                }
                if model.draft.product == .city {
                    ProjectTicketMeetingPointFields(model: model, ticketID: ticketID)
                }
            }
            .listRowBackground(CYDS.Tone.card)
            .id("project-issue-anchor-ticketSchedule")
            // MP step3.wxml:295-301: read-only refund policy aligned with platform RefundPolicy.
            Section {
                HStack(alignment: .top, spacing: CYDS.Space.x3) {
                    Image(systemName: "lock.shield")
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        Text(verbatim: isChinese ? "退款规则" : "Refund Policy")
                            .cyText(.bodyMedium)
                            .foregroundStyle(CYDS.Tone.text)
                        Text(verbatim: refundPolicyText)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("projectEdit.ticket.refundPolicy")
            }
            .listRowBackground(CYDS.Tone.card)
        }
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg)
        .cyCreatorAuthoringRoot()
        .modifier(ProjectEditIssueInitialScroll(anchor: initialIssueAnchor)).disabled(!model.fullEdit).appNavigationTitle("projectEdit.ticketDetails")
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .scrollDismissesKeyboard(.interactively)
    }
}

struct ProjectEditReviewView: View {
    let confirmation: ProjectEditConfirmation
    let canSimulate: Bool
    let canSubmit: Bool
    let busy: Bool
    let localSaveConfirmed: Bool
    let cancel: () -> Void
    let confirm: () -> Void
    /// verify-r1 3.4 / Figma 249:16472, 249:18596: the publish preview is one sheet with one confirmation. It leads
    /// with what will be published (cover, name, counts) and the checks collapsed to one row; every prepared field
    /// stays one tap away under 查看将提交的全部内容.
    @State private var showsAll = false
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        NavigationStack {
            Form {
                ProjectPublishPreviewSummary(draft: confirmation.draft)
                    .listRowBackground(CYDS.Tone.card)
                Section {
                    if confirmation.intent != .ordinary { ProjectCloudDraftIntentSummary(intent: confirmation.intent) }
                    Text(LocalizedStringKey(canSimulate ? "projectEdit.fixtureNotice" : (canSubmit ? "projectEdit.confirmLiveHint" : "projectEdit.unconfigured")))
                        .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                }
                .listRowBackground(CYDS.Tone.card)
                if !localSaveConfirmed {
                    Section { Text("projectPrepared.localSaveUnconfirmed").accessibilityIdentifier("projectPrepared.localSaveUnconfirmed") }
                        .listRowBackground(CYDS.Tone.card)
                }
                Section {
                    Button {
                        withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) { showsAll.toggle() }
                    } label: {
                        HStack {
                            OpsR3Text.text(showsAll ? "publish.preview.hideAll" : "publish.preview.showAll")
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.down")
                                .cyText(.caption, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text2)
                                .rotationEffect(.degrees(showsAll ? 180 : 0))
                                .accessibilityHidden(true)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityValue(OpsR3Text.text(showsAll ? "publish.preview.expanded" : "publish.preview.collapsed"))
                    .accessibilityIdentifier("projectEdit.review.showAll")
                }
                .listRowBackground(CYDS.Tone.card)
                if showsAll {
                ProjectEditPreparedNodesView(value: .init(payload: confirmation.payload))
                    .listRowBackground(CYDS.Tone.card)
                ProjectStoryImagePreparedReferences(payload: confirmation.payload)
                    .listRowBackground(CYDS.Tone.card)
                ProjectStoryAudioPreparedReferences(payload: confirmation.payload)
                    .listRowBackground(CYDS.Tone.card)
                ProjectEditPreparedPayloadView(payload: confirmation.payload)
                    .listRowBackground(CYDS.Tone.card)
                Section { Text("projectPrepared.draftContext").cyText(.meta).foregroundStyle(CYDS.Tone.text2) }
                    .listRowBackground(CYDS.Tone.card)
                Section("projectEdit.basics") {
                    row("projectEdit.name", confirmation.draft.name)
                    row("projectEdit.subtitle", confirmation.draft.subtitle)
                    row("projectEdit.description", confirmation.draft.description)
                    row("projectEdit.cover", confirmation.draft.imgUrl)
                    row("projectEdit.gallery", confirmation.draft.imgArr)
                    row("projectEdit.categoriesTitle", confirmation.draft.categoryIDs.isEmpty ? "—" : String(confirmation.draft.categoryIDs.count))
                    row("projectEdit.startDate", confirmation.draft.startDate)
                    row("projectEdit.endDate", confirmation.draft.endDate)
                    if confirmation.draft.product == .freeExplore { row("projectEdit.deadline", confirmation.draft.recruitDeadline) }
                }
                .listRowBackground(CYDS.Tone.card)
                if !(confirmation.draft.pendingMaterials ?? []).isEmpty {
                    Section { Text("projectPending.reviewOmission") }
                        .listRowBackground(CYDS.Tone.card)
                }
                ProjectEditCompletionRulesSummary(draft: confirmation.draft)
                    .listRowBackground(CYDS.Tone.card)
                if confirmation.payload["openClubPool"] != nil {
                    Section("projectClubLead.title") { ProjectClubLeadSummary(draft: confirmation.draft) }
                        .listRowBackground(CYDS.Tone.card)
                }
                ForEach(confirmation.draft.chapters) { chapter in
                    Section {
                        row("projectEdit.chapterName", chapter.name); row("projectEdit.story", chapter.story)
                        if chapter.preserved["opening"] == .bool(true) { Text("projectEdit.rich.opening") }
                        if let ending = chapter.preserved["ending"]?.object {
                            Text("projectEdit.rich.ending")
                            if ending["fallback"] == .bool(true) { Text("projectEdit.rich.fallback") }
                            ForEach(Array((ending["when"]?.array ?? []).enumerated()), id: \.offset) { _, raw in
                                if let condition = raw.object {
                                    Text(verbatim: [condition["op"]?.text, condition["var"]?.text, condition["value"]?.text,
                                        condition["value"]?.integer.map(String.init), condition["nodeId"]?.integer.map(String.init)].compactMap { $0 }.joined(separator: " ")).cyText(.caption)
                                }
                            }
                        }
                        ForEach(chapter.blocks ?? []) { ProjectEditRichBlockSummary(block: $0, nodes: chapter.nodes) }

                    } header: { Text("projectEdit.chapterDetails") }
                    .listRowBackground(CYDS.Tone.card)
                }
                ForEach(confirmation.draft.tickets) { ticket in
                    Section("projectEdit.ticketDetails") {
                        row("projectEdit.ticketName", ticket.name); row("projectEdit.ticketPrice", ticket.price)
                        row("projectEdit.totalStock", ticket.totalStock); row("projectEdit.teamSize", ticket.teamSize)
                        let schedule = ticket.schedule(in: confirmation.draft)
                        row("projectEdit.ticketStart", schedule.start); row("projectEdit.ticketEnd", schedule.end)
                        if confirmation.draft.product == .freeExplore {
                            LabeledContent { Text(LocalizedStringKey(ticket.syncsWithThemeDates ? "projectEdit.yes" : "projectEdit.no")) } label: { Text("projectEdit.syncThemeDates") }
                            if !ticket.canEditThemeDateSync { Text("projectEdit.syncThemeDatesLegacy") }
                        }
                        ProjectTicketMeetingPointSummary(ticket: ticket)
                        let sale = (try? ticket.saleTimePayloads()) ?? [:]
                        row("projectEdit.saleStart", sale["saleStartTime"]?.text ?? ticket.saleStartTime)
                        row("projectEdit.saleEnd", sale["saleEndTime"]?.text ?? ticket.saleEndTime)
                        if !ticket.canEditSaleTime(end: false) || !ticket.canEditSaleTime(end: true) { Text("projectEdit.saleLegacy") }

                    }
                    .listRowBackground(CYDS.Tone.card)
                }
                Section("projectEdit.visibility") {
                    if confirmation.intent == .ordinary {
                    LabeledContent { Text(LocalizedStringKey(confirmation.draft.publishToCreative ? "projectEdit.yes" : "projectEdit.no")) } label: { Text("projectEdit.publishToCreative") }
                    } else {
                        LabeledContent { Text(LocalizedStringKey(confirmation.payload["publishToCreative"] == .number(1) ? "projectEdit.yes" : "projectEdit.no")) } label: { Text("projectEdit.publishToCreative") }
                    }
                }
                .listRowBackground(CYDS.Tone.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(CYDS.Tone.bg)
            .cyCreatorAuthoringRoot()
            .appNavigationTitle("projectEdit.reviewTitle").navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("action.cancel", role: .cancel, action: cancel).accessibilityIdentifier("projectEdit.cancelReview")
                    }
                }
                .questifyBottomAction {
                    if canSubmit {
                        if confirmation.intent == .ordinary || canSimulate {
                            // In place (xrefs-1 B.0): the button shows a system spinner + 正在提交 while the request runs;
                            // the result sheet that follows is the done state.
                            Button(action: confirm) {
                                if busy {
                                    Label { Text(verbatim: OpsR3Text.string("publish.preview.sending", locale: locale)) } icon: { ProgressView() }
                                        .frame(maxWidth: .infinity)
                                } else {
                                    Text(verbatim: appLocalized(canSimulate ? "projectEdit.confirmSimulation" : "projectEdit.confirmLive", locale: locale))
                                        .frame(maxWidth: .infinity)
                                }
                            }
                            .buttonStyle(.cy(.primary, .l))
                            .disabled(busy)
                            .accessibilityIdentifier("projectEdit.confirmSimulation")
                        } else {
                            Button(action: confirm) {
                                Text(LocalizedStringKey(ProjectCloudDraftReceiptPresentation.intentKey(confirmation.intent)), tableName: "ProjectCloudDraftReceipt")
                                    .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)
                            }.disabled(busy).accessibilityIdentifier("projectEdit.confirmIntent")
                        }
                    }
                }
                .interactiveDismissDisabled(busy)
        }
    }
    private func row(_ title: LocalizedStringKey, _ value: String) -> some View {
        LabeledContent { Text(verbatim: value).multilineTextAlignment(.trailing).textSelection(.enabled) } label: { Text(title) }
    }
}

/// Publish preview header (Figma 249:16472): cover, name, and what goes out — chapters, stops, ticket types.
struct ProjectPublishPreviewSummary: View {
    let draft: ProjectEditDraft
    @ScaledMetric(relativeTo: .body) private var cover: CGFloat = 64

    var body: some View {
        Section {
            HStack(spacing: 12) {
                CYCachedAsyncImage(draft.imgUrl.isEmpty ? nil : draft.imgUrl, role: .cover)
                    .frame(width: cover, height: cover)
                    .clipShape(.rect(cornerRadius: CYRadius.inner, style: .continuous)) // image crop only
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Group {
                        if draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { OpsR3Text.text("editor.topic.untitled") }
                        else { Text(verbatim: draft.name) }
                    }
                    .font(.headline).foregroundStyle(.primary).lineLimit(2)
                    Text("publish.preview.counts \(draft.chapters.count) \(draft.chapters.reduce(0) { $0 + $1.nodes.count }) \(draft.tickets.count)", tableName: OpsR3Text.table)
                        .font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                    Text(LocalizedStringKey(draft.product == .city ? "projectEdit.city" : "projectEdit.freeExplore"))
                        .font(.subheadline).foregroundStyle(.tertiary)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            Label {
                OpsR3Text.text("publish.preview.checksPassed")
            } icon: {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(CYColor.successText)
            }
            .accessibilityIdentifier("projectEdit.review.checks")
        }
    }
}

/// `fabu/index.wxml` story undo bar: move, insert, delete, or split leaves 已移到 / 撤销 for 5 seconds.
@MainActor final class ProjectEditStoryMoveUndo: ObservableObject {
    @Published private(set) var text: String?
    private var blocks: [ProjectEditBlock]?
    private var token = UUID()
    var canUndo: Bool { blocks != nil }
    func record(_ blocks: [ProjectEditBlock]?, message: String) {
        self.blocks = blocks
        text = message
        let token = UUID()
        self.token = token
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard self.token == token else { return }
            self.text = nil
            self.blocks = nil
        }
    }
    func undo() -> [ProjectEditBlock]? {
        let saved = blocks
        text = nil
        blocks = nil
        token = UUID()
        return saved
    }
}

/// Comma-separated node photos, at most 9 (`fabu/index.wxml`).
@MainActor struct ProjectEditNodePhotoList: View {
    @Binding var imgUrl: String
    @Environment(\.locale) private var locale
    @State private var adding = ""
    private var photos: [String] { ProjectEditNodePhotos.list(imgUrl) }
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text(verbatim: (locale.language.languageCode?.identifier == "zh" ? "照片 " : "Photos ") + "\(photos.count)/\(ProjectEditNodePhotos.maximum)")
                .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
            ForEach(photos.indices, id: \.self) { index in
                TextField(locale.language.languageCode?.identifier == "zh" ? "图片地址" : "Image", text: Binding(get: { photos.indices.contains(index) ? photos[index] : "" }, set: { value in
                    var next = photos
                    guard next.indices.contains(index) else { return }
                    next[index] = value
                    imgUrl = ProjectEditNodePhotos.joined(next)
                }))
                .accessibilityIdentifier("projectEdit.nodeImages." + String(index))
            }
            if photos.count < ProjectEditNodePhotos.maximum {
                TextField(locale.language.languageCode?.identifier == "zh" ? "再加一张" : "Add a photo", text: $adding)
                    .onSubmit(commitAdded)
                    .accessibilityIdentifier("projectEdit.nodeImages.add")
            }
        }
    }
    private func commitAdded() {
        let value = adding.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        imgUrl = ProjectEditNodePhotos.joined(photos + [value])
        adding = ""
    }
}

/// `author-myinfo` then `POST /api/template/draft` for one bound-template copy. The copy does not open an editor.
struct ProjectBoundTemplateCopyClient {
    var authorDetail: (Int, String) async throws -> [String: ProjectEditJSON]
    var postDraft: ([String: ProjectEditJSON]) async throws -> ProjectEditJSON
    init(authorDetail: @escaping (Int, String) async throws -> [String: ProjectEditJSON],
         postDraft: @escaping ([String: ProjectEditJSON]) async throws -> ProjectEditJSON) {
        self.authorDetail = authorDetail
        self.postDraft = postDraft
    }
}

/// The original template id `修改原模板` opens. `pages/publish/temp/index?id=` is this configuration screen.
struct BoundTemplateEditorToken: Identifiable {
    let id: Int
}

private struct ProjectBoundTemplateCopyKey: EnvironmentKey {
    static let defaultValue: ProjectBoundTemplateCopyClient? = nil
}

extension EnvironmentValues {
    var projectBoundTemplateCopy: ProjectBoundTemplateCopyClient? {
        get { self[ProjectBoundTemplateCopyKey.self] }
        set { self[ProjectBoundTemplateCopyKey.self] = newValue }
    }
}

private enum ChapterVideoSource { case album, camera }

/// System camera for the same 添加视频 / 更换视频 button. `maxDuration` is 30, and cancel does not set an error.
private struct ChapterVideoCameraCapture: UIViewControllerRepresentable {
    let onVideo: (URL) -> Void
    let onCancel: () -> Void
    let onFail: () -> Void

    func makeUIViewController(context: Context) -> Host { Host(coordinator: context.coordinator) }
    func updateUIViewController(_ uiViewController: Host, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onVideo: onVideo, onCancel: onCancel, onFail: onFail) }

    final class Host: UIViewController {
        let coordinator: Coordinator
        private var presentedCamera = false
        init(coordinator: Coordinator) {
            self.coordinator = coordinator
            super.init(nibName: nil, bundle: nil)
        }
        required init?(coder: NSCoder) { return nil }
        override func viewDidLoad() {
            super.viewDidLoad()
            view.backgroundColor = .clear
        }
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard !presentedCamera, presentedViewController == nil else { return }
            presentedCamera = true
            let picker = UIImagePickerController()
            picker.sourceType = .camera
            picker.mediaTypes = [UTType.movie.identifier]
            picker.cameraCaptureMode = .video
            picker.videoMaximumDuration = 30
            if UIImagePickerController.isCameraDeviceAvailable(.rear) { picker.cameraDevice = .rear }
            picker.delegate = coordinator
            present(picker, animated: true)
        }
    }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onVideo: (URL) -> Void
        let onCancel: () -> Void
        let onFail: () -> Void
        init(onVideo: @escaping (URL) -> Void, onCancel: @escaping () -> Void, onFail: @escaping () -> Void) {
            self.onVideo = onVideo
            self.onCancel = onCancel
            self.onFail = onFail
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { onCancel() }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            guard let url = info[.mediaURL] as? URL else { onFail(); return }
            let ext = url.pathExtension.isEmpty ? "mov" : url.pathExtension
            let dest = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "." + ext)
            do {
                if FileManager.default.fileExists(atPath: dest.path) { try FileManager.default.removeItem(at: dest) }
                try FileManager.default.copyItem(at: url, to: dest)
                onVideo(dest)
            } catch { onFail() }
        }
    }
}

/// Camera output is a movie. WeChat's chooser stores an mp4, so a recording is exported before the mp4 check.
private enum ChapterVideoCameraFile {
    static func mp4(from source: URL) async -> URL? {
        if source.pathExtension.lowercased() == "mp4" { return source }
        let asset = AVURLAsset(url: source)
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetMediumQuality) else { return nil }
        let dest = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp4")
        session.outputURL = dest
        session.outputFileType = .mp4
        let status: AVAssetExportSession.Status = await withCheckedContinuation { continuation in
            session.exportAsynchronously { continuation.resume(returning: session.status) }
        }
        guard status == .completed else {
            try? FileManager.default.removeItem(at: dest)
            return nil
        }
        try? FileManager.default.removeItem(at: source)
        return dest
    }
}

/// Album or camera file from the chapter-video button. The extension is kept so a non-mp4 still fails `videoError`.
private struct ChapterVideoPick: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { SentTransferredFile($0.url) } importing: { received in
            let ext = received.file.pathExtension
            let name = UUID().uuidString + (ext.isEmpty ? "" : ".\(ext)")
            let dest = FileManager.default.temporaryDirectory.appendingPathComponent(name)
            if FileManager.default.fileExists(atPath: dest.path) { try FileManager.default.removeItem(at: dest) }
            try FileManager.default.copyItem(at: received.file, to: dest)
            return Self(url: dest)
        }
    }
}

private struct ChapterVideoInspection {
    var filename: String
    var duration: Double
    var bytes: Int
    var poster: Data?
    @MainActor static func load(_ url: URL) async -> ChapterVideoInspection {
        let filename = url.lastPathComponent
        let bytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        let asset = AVURLAsset(url: url)
        let seconds: Double
        if let time = try? await asset.load(.duration) {
            let value = CMTimeGetSeconds(time)
            seconds = value.isFinite ? value : 0
        } else { seconds = 0 }
        let poster = Self.posterJPEG(asset, at: seconds)
        return .init(filename: filename, duration: seconds, bytes: bytes, poster: poster)
    }
    private static func posterJPEG(_ asset: AVURLAsset, at seconds: Double) -> Data? {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        let time = CMTime(seconds: min(max(seconds, 0), 0.1), preferredTimescale: 600)
        guard let image = try? generator.copyCGImage(at: time, actualTime: nil) else { return nil }
        return UIImage(cgImage: image).jpegData(compressionQuality: 0.85)
    }
}

/// `uploadOne` to `api/common/uploadOSS`. The page reads top-level `assetId` and `reviewState`. No percent is returned.
private enum ChapterVideoTransfer {
    struct Result { var ok = false; var assetID: String?; var reviewState: String?; var message: String? }
    static func sentence(_ message: String?, fallback: String) -> String {
        let trimmed: String = message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let low: String = trimmed.lowercased()
        // A refusal is shown when it is a short sentence (at most 80 characters); anything else gets the page's own line.
        guard !trimmed.isEmpty, trimmed.count <= 80, !low.contains("exception"), !low.contains("error") else { return fallback }
        return trimmed
    }
    static func post(uploader: PlayerContentImageUploader, bytes: Data, fileName: String, fileType: String, mime: String) async -> Result {
        guard let auth = uploader.token(), AuthRequestBuilder.isValidToken(auth) else { return Result() }
        let boundary = "chapter-video-" + UUID().uuidString
        var request = URLRequest(url: uploader.configuration.baseURL.appendingPathComponent(ProjectEditChapterVideoUpload.path))
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.httpShouldHandleCookies = false
        request.setValue(auth, forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        var body = Data()
        for (key, value) in ProjectEditChapterVideoUpload.formFields(fileName: fileName, fileType: fileType).sorted(by: { $0.key < $1.key }) {
            body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(key)\"\r\n\r\n\(value)\r\n".utf8))
        }
        body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"\(fileName)\"\r\nContent-Type: \(mime)\r\n\r\n".utf8))
        body.append(bytes)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        request.httpBody = body
        do {
            let (payload, _) = try await uploader.transport.send(request)
            if Task.isCancelled { return Result() }
            return parse(payload)
        } catch { return Result() }
    }
    private static func parse(_ payload: Data) -> Result {
        guard payload.count <= 1024 * 1024, let object = try? JSONSerialization.jsonObject(with: payload) as? [String: Any] else { return Result() }
        let code = object["code"] as? Int
        let message = object["msg"] as? String
        guard code == 200 else { return Result(ok: false, message: message) }
        return Result(ok: true, assetID: assetID(object["assetId"]), reviewState: object["reviewState"] as? String, message: message)
    }
    private static func assetID(_ value: Any?) -> String? {
        if let text = value as? String { return text }
        guard let number = value as? NSNumber else { return nil }
        if CFGetTypeID(number) == CFBooleanGetTypeID() { return nil }
        return number.stringValue
    }
}
