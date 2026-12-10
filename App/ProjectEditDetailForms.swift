import SwiftUI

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
    @Environment(\.locale) private var storyImageLocale
    @Environment(\.scenePhase) private var audioPreviewScenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsPlayChoice = false
    @State private var showsGalleryLayouts = false
    @State private var showsSpeakers = false
    @State private var storyGameCreateRequest = false
    @State private var pendingSingleImage = false
    @State private var draggingBlockID: String?
    @State private var draggingNodeID: String?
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
        }
        .cyCreatorAuthoringRoot()
        .modifier(ProjectEditIssueInitialScroll(anchor: initialIssueAnchor)).disabled(exists && !model.fullEdit)
            .appNavigationTitle(key: starterLease == nil && chapterOverride == nil ? "projectEdit.chapterDetails" : "projectEdit.storyFlow").navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
            .scrollDismissesKeyboard(.interactively)
            .cySheet(item: storyImages.binding(imagePresentation)) { original in
                ProjectStoryImageAuthorView(original: original, picker: model.storyImagePicker?(), apply: { storyImages.apply($0) }, close: { storyImages.close(original) })
            }
            .cySheet(item: storyAudios.binding(audioPresentation)) { original in
                Group {
                    ProjectStoryAudioAuthorView(original: original, picker: model.storyAudioPicker?(), apply: { storyAudios.apply($0) }, close: { storyAudios.close(original) })
                }
                .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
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
                pendingNodeRemoval.retire(); audioPreview.retire()
                if let templateOpening { storyTemplates.close(templateOpening) }
                if let imagePresentation { storyImages.close(imagePresentation) }
                if let audioPresentation { storyAudios.close(audioPresentation) }
            }
        }.id(ProjectCityStoryNodeRemovalHostIdentity(owner: ObjectIdentifier(model), chapter: Data(chapterID.utf8)))
    }

    private var chapterCompleteAllBinding: Binding<Bool> {
        Binding(
            get: { chapter.wrappedValue.preserved["completionMode"]?.text != "ANY_N" },
            set: { completeAll in
                var updated = chapter.wrappedValue
                if completeAll {
                    updated.preserved["completionMode"] = .string("ALL")
                    updated.preserved.removeValue(forKey: "minNodes")
                } else {
                    updated.preserved["completionMode"] = .string("ANY_N")
                    let maxNodes = max(1, updated.nodes.count)
                    let current = updated.preserved["minNodes"]?.integer ?? 1
                    updated.preserved["minNodes"] = .number(Decimal(min(max(1, current), maxNodes)))
                }
                chapter.wrappedValue = updated
            }
        )
    }

    private func chapterMinNodesValue(maxNodes: Int) -> Int {
        let raw = chapter.wrappedValue.preserved["minNodes"]?.integer ?? 1
        return min(max(1, raw), maxNodes)
    }

    private func chapterMinNodesBinding(maxNodes: Int) -> Binding<Int> {
        Binding(
            get: { chapterMinNodesValue(maxNodes: maxNodes) },
            set: { value in
                var updated = chapter.wrappedValue
                updated.preserved["minNodes"] = .number(Decimal(min(max(1, value), maxNodes)))
                chapter.wrappedValue = updated
            }
        )
    }

    @ViewBuilder
    private var chapterCompletionRequirementCard: some View {
        // MP fabu/index.wxml:1110-1126: 章节完成要求 (全部完成 Toggle + 至少完成几站 Stepper).
        let isStandaloneStory = chapter.wrappedValue.preserved["opening"] == .bool(true) || chapter.wrappedValue.preserved["ending"]?.object != nil
        if !isStandaloneStory {
            let nodeCount = max(1, chapter.wrappedValue.nodes.count)
            let completeAll = chapter.wrappedValue.preserved["completionMode"]?.text != "ANY_N"
            CYGlassModuleCard(tint: authoringPalette.glassTint) {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        Text(verbatim: isChinese ? "章节完成要求" : "Chapter Completion")
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.text)
                        Text(verbatim: isChinese ? "默认全部完成；关掉后设置至少完成几站" : "All stops required by default; turn off to set minimum stops")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                    Toggle(isOn: chapterCompleteAllBinding) {
                        Text(verbatim: isChinese ? "全部完成" : "Complete All Stops")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                    }
                    .accessibilityIdentifier("projectEdit.chapter.completeAll")
                    if !completeAll {
                        Divider()
                        Stepper(value: chapterMinNodesBinding(maxNodes: nodeCount), in: 1...nodeCount) {
                            HStack {
                                Text(verbatim: isChinese ? "至少完成几站" : "Minimum Stops")
                                    .cyText(.body)
                                    .foregroundStyle(CYDS.Tone.text)
                                Spacer(minLength: CYDS.Space.x2)
                                Text(verbatim: isChinese ? "\(chapterMinNodesValue(maxNodes: nodeCount)) 站" : "\(chapterMinNodesValue(maxNodes: nodeCount))")
                                    .cyText(.bodyMedium)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .monospacedDigit()
                            }
                        }
                        .accessibilityIdentifier("projectEdit.chapter.minNodes")
                    }
                }
            }
            .id("project-issue-anchor-chapterCompletion")
        }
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
        case .dream, .mood, .thought, .voice, .odd, .reveal, .gallery, .branch, .line, .divider:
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

    private func moveBlock(id draggedID: String, to destinationID: String) -> Bool {
        guard model.fullEdit, draggedID != destinationID else { return false }
        var c = chapter.wrappedValue
        guard var blocks = c.blocks,
              let fromIndex = blocks.firstIndex(where: { $0.id == draggedID }),
              let toIndex = blocks.firstIndex(where: { $0.id == destinationID }) else { return false }
        let targetIndex = toIndex > fromIndex ? toIndex + 1 : toIndex
        withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
            blocks.move(fromOffsets: IndexSet(integer: fromIndex), toOffset: targetIndex)
            c.blocks = blocks
            chapter.wrappedValue = c
        }
        CYHaptics.impactLight.play()
        return true
    }

    private func moveBlock(at index: Int, offset: Int) {
        guard model.fullEdit else { return }
        var c = chapter.wrappedValue
        guard var blocks = c.blocks else { return }
        let next = index + offset
        guard blocks.indices.contains(index), blocks.indices.contains(next) else { return }
        withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
            blocks.swapAt(index, next)
            c.blocks = blocks
            chapter.wrappedValue = c
        }
        CYHaptics.impactLight.play()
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
                        VStack(alignment: .trailing, spacing: CYDS.Space.x1) {
                            if allowExtensions && model.draft.owner == .personal {
                                ProjectNodeTemplateSelectionField(model: model, chapterID: chapterID, nodeID: nodeID)
                                    .id([Data(chapterID.utf8), Data(nodeID.utf8)])
                                    .cyText(.caption, weight: .semibold)
                                    .foregroundStyle(authoringPalette.accent)
                                ProjectNodeTemplateCreationField(model: model, chapterID: chapterID, nodeID: nodeID)
                                    .id([Data(chapterID.utf8), Data(nodeID.utf8)])
                                    .cyText(.caption)
                            } else {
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
                                    ProjectEditReferenceField(title: "projectEdit.nodeImages", value: node.imgUrl, identifier: "projectEdit.nodeImages")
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
    /// fabu 找不到时换个方式: a saved topic's saved node only. The MP shows it for personal and merchant topics alike and
    /// reads back with `scope: operationScope` (theme-runtime-structure.js:338).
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
                ProjectEditReferenceField(title: "projectEdit.nodeImages", value: $node.imgUrl, identifier: "projectEdit.nodeImages")
            }
            Section {
                // The template is chosen by the selection field below; its number isn't shown to people.
                if let merchantDraftContext {
                    ProjectMerchantDraftField(context: merchantDraftContext).id(merchantDraftContext.id)
                } else if node.templateID != nil {
                    Label("projectEdit.gameplayLinked", systemImage: "checkmark.circle").foregroundStyle(.secondary)
                }
            } header: {
                if merchantDraftContext != nil || node.templateID != nil { Text("projectEdit.gameplay") }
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
