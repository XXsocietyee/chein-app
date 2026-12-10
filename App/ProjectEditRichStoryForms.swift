import SwiftUI
import PhotosUI

/// Edits local drafts only. The parent chapter binding enforces current session, FULL scope,
/// pending/unknown locks and review invalidation. These forms never construct a transport.
@MainActor struct ProjectEditRichBlockEditor: View {
    @ObservedObject var model: ProjectEditModel
    @Binding var block: ProjectEditBlock
    let chapterID: String
    var chapterOverride: Binding<ProjectEditChapter>? = nil
    var allowsStoryConditionSource = false
    var allowsAlbumImageSource = false
    private var nodes: [ProjectEditNode] { (chapterOverride ?? model.chapter(chapterID)).wrappedValue.nodes }
    private var beat: ProjectEditNarrativeBeat? { ProjectEditNarrativeBeat(rawValue: block.fieldText("beat")) }
    private func text(_ key: String, integer: Bool = false) -> Binding<String> {
        Binding(get: { block.fieldText(key) }, set: { if integer { block.setIntegerField(key, $0) } else { block.setField(key, $0.isEmpty ? nil : .string($0)) } })
    }
    private func value(_ key: String) -> Binding<ProjectEditJSON?> { Binding(get: { block.sourceFields?[key] }, set: { block.setField(key, $0) }) }
    var body: some View {
        DiscoverLiquidForm {
            switch block.kind {
            case .text, .voice, .reveal:
                Section("projectEdit.rich.content") {
                    TextField("projectEdit.story", text: $block.content, axis: .vertical).lineLimit(4...12)
                        .accessibilityIdentifier("projectEdit.rich.content")
                    if block.kind == .voice {
                        Picker("projectEdit.rich.speaker", selection: text("who")) {
                            ForEach(Array(ProjectEditRichStoryContract.voices.enumerated()), id: \.offset) { index, voice in
                                Text(LocalizedStringKey("projectEdit.rich.voice." + String(index))).tag(voice)
                            }
                        }
                    } else {
                        TextField("projectEdit.rich.speaker", text: text("who"))
                    }
                    if block.kind == .text {
                        Picker("projectEdit.rich.effect", selection: Binding(get: { block.sourceFields?["level"]?.integer ?? 0 }, set: { block.setField("level", .number(Decimal($0))) })) {
                            ForEach(0...3, id: \.self) { Text(String($0)).tag($0) }
                        }
                    }
                }
                if block.kind == .text { narrativeSection }
                if block.kind == .voice || (block.kind == .text && !block.isNarrative) {
                    Section("projectEdit.rich.condition") {
                        ProjectEditStoryConditionEditor(condition: value("when"), plain: true, ending: false)
                        if block.kind == .voice && allowsStoryConditionSource {
                            ProjectStoryConditionEntry(model: model, chapterID: chapterID, block: $block)
                                .id([Data(chapterID.utf8), Data(block.id.utf8)])
                        }
                    }
                }
            case .node:
                Section("projectEdit.rich.location") {
                    Text(verbatim: nodes.first { $0.id == block.nodeID }?.name ?? "")
                    // MP pro-editor-story.js:335/398: only the insert kind (地点 vs 故事玩法) decides `locationRequired`;
                    // the editor never flips it, so this is a read-only fact.
                    LabeledContent("projectEdit.rich.locationRequired") {
                        Text(LocalizedStringKey(block.sourceFields?["locationRequired"] != .bool(false) ? "creator.yes" : "creator.no"))
                    }
                    .accessibilityIdentifier("projectEdit.rich.locationRequired")
                }
            case .image, .audio:
                // r11 C-F18: images come from the photo library (MP fabu/index.js:1515-1540). Audio stays a reference:
                // the MP picks it with app.chooseDocument (app.js:732-775, multipart fileType/fileName), which the
                // JPEG-only PlayerContentImageUploader does not send.
                Section {
                    if block.kind == .image {
                        ProjectEditStoryImageField(title: "projectEdit.imageReference", value: $block.url, identifier: "projectEdit.rich.media")
                    } else {
                        ProjectEditReferenceField(title: "projectEdit.audioReference", value: $block.url, identifier: "projectEdit.rich.media")
                    }
                }
            case .dream:
                Section("projectEdit.rich.album") {
                    TextField("projectEdit.rich.albumTitle", text: text("title")).accessibilityIdentifier("projectEdit.rich.albumTitle")
                    ForEach(block.dreamImages.indices, id: \.self) { index in
                        VStack(alignment: .leading) {
                            // r11 C-F18: MP fabu/index.js:1733 addStoryDreamImage picks an album photo.
                            ProjectEditStoryImageField(title: "projectEdit.imageReference", value: image(index, "url"),
                                                       identifier: "projectEdit.rich.image.\(index)")
                            TextField("projectEdit.rich.imageCaption", text: image(index, "line"), axis: .vertical)
                            if allowsAlbumImageSource {
                                ProjectAlbumPhotoRemovalButton(model: model, chapterID: chapterID, blockID: block.id, index: index)
                                    .id(ProjectAlbumPhotoRemovalIdentity(owner: ObjectIdentifier(model), chapter: Data(chapterID.utf8), block: Data(block.id.utf8), index: index))
                            } else {
                                Button("projectEdit.rich.removeImage", role: .destructive) { block.removeDreamImage(index: index) }
                            }
                            if allowsAlbumImageSource {
                                ProjectAlbumPhotoOrderButtons(model: model, chapterID: chapterID, blockID: block.id, index: index)
                                    .id([Data(chapterID.utf8), Data(block.id.utf8), Data(String(index).utf8)])
                            }
                        }
                    }
                    if allowsAlbumImageSource {
                        ProjectAlbumImageAuthorField(model: model, chapterID: chapterID, blockID: block.id)
                            .id([Data(chapterID.utf8), Data(block.id.utf8)])
                    }
                    Button("projectEdit.rich.addImage") { block.appendDreamImage() }.disabled(block.dreamImages.count >= 6)
                        .accessibilityIdentifier("projectEdit.rich.addImage")
                }
            case .mood:
                Section {
                    Picker("projectEdit.rich.mood", selection: Binding(get: { (try? ProjectEditRichStoryContract.normalizedMood(block.fieldText("mood"))) ?? block.fieldText("mood") }, set: { block.setField("mood", .string($0)) })) {
                        ForEach(ProjectEditRichStoryContract.moods, id: \.self) { mood in Text(LocalizedStringKey("projectEdit.rich.mood." + mood)).tag(mood) }
                    }
                }
            case .thought:
                Section {
                    ProjectThoughtReferencePicker(model: model, block: $block, chapterID: chapterID)
                    TextField("projectEdit.rich.thoughtKey", text: text("thoughtKey")).textInputAutocapitalization(.never).autocorrectionDisabled()
                }
            case .odd:
                Section {
                    Picker("projectEdit.rich.effect", selection: Binding(get: { block.sourceFields?["level"]?.integer ?? 0 }, set: { block.setField("level", .number(Decimal($0))) })) {
                        ForEach(0...3, id: \.self) { Text(String($0)).tag($0) }
                    }
                }
            case .gallery:
                // r9 C-F1b: MP fabu/index.wxml:574-584, :837-845; pro-editor-story.js:63-81, :375-380 —
                // `layout` 1…4 (单图/双图/三图/四图), `images[{url}]` one per cell, `altText` 图片说明 (≤200).
                Section("fixr9.ap.story.gallery") {
                    Picker("fixr9.ap.story.gallery.layout", selection: galleryLayoutBinding) {
                        ForEach(1...4, id: \.self) { n in
                            Text(LocalizedStringKey("fixr9.ap.story.gallery.layout." + String(n))).tag(n)
                        }
                    }
                    .cyAdaptiveSegmented()
                    .accessibilityIdentifier("projectEdit.rich.gallery.layout")
                    ForEach(0..<galleryLayout, id: \.self) { index in
                        // r11 C-F18: MP fabu/index.js:2104 fillStoryGalleryCell picks one photo per cell.
                        ProjectEditStoryImageField(title: "projectEdit.imageReference", value: galleryCell(index),
                                                   identifier: "projectEdit.rich.gallery.cell." + String(index))
                    }
                    TextField("fixr9.ap.story.gallery.altText", text: galleryAltText, axis: .vertical)
                        .lineLimit(1...4)
                        .accessibilityIdentifier("projectEdit.rich.gallery.altText")
                }
            case .branch:
                // r9 C-F1b: MP fabu/index.wxml:586-597, :847-873; pro-editor-story.js:83-92 —
                // question (`content`, ≤200), 2…3 options `{text ≤40, to: continue | end | chapter:N}`.
                Section("fixr9.ap.story.branch.question") {
                    TextField("fixr9.ap.story.branch.questionPrompt", text: $block.content, axis: .vertical)
                        .lineLimit(2...6)
                        .accessibilityIdentifier("projectEdit.rich.branch.question")
                }
                Section("fixr9.ap.story.branch.options") {
                    ForEach(0..<branchOptions.count, id: \.self) { index in
                        VStack(alignment: .leading, spacing: 4) {
                            TextField("fixr9.ap.story.branch.optionPrompt", text: branchText(index))
                                .accessibilityIdentifier("projectEdit.rich.branch.option." + String(index))
                            if let trust = branchOptions[index]["trust"]?.array, !trust.isEmpty {
                                Text("projectEdit.story.branch.trust \(trust.count)")
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.text2)
                            }
                            Picker("fixr9.ap.story.branch.to", selection: branchTo(index)) {
                                Text("fixr9.ap.story.branch.to.continue").tag("continue")
                                Text("fixr9.ap.story.branch.to.end").tag("end")
                                ForEach(branchChapterTargets, id: \.self) { number in
                                    Text("fixr9.ap.story.branch.to.chapter \(number)").tag("chapter:" + String(number))
                                }
                            }
                        }
                    }
                    .onDelete { offsets in
                        guard branchOptions.count - offsets.count >= 2 else { return }
                        var options = branchOptions
                        options.remove(atOffsets: offsets)
                        setBranchOptions(options)
                    }
                    if branchOptions.count < 3 {
                        Button("fixr9.ap.story.branch.add") {
                            var options = branchOptions
                            options.append(["text": .string(""), "to": .string("continue")])
                            setBranchOptions(options)
                        }
                        .accessibilityIdentifier("projectEdit.rich.branch.add")
                    }
                }
            case .line, .divider:
                Section("projectEdit.rich.content") {
                    if block.kind == .line {
                        TextField("projectEdit.story", text: $block.content, axis: .vertical).lineLimit(3...8)
                    }
                    if block.kind == .line {
                        TextField("projectEdit.rich.speaker", text: text("speaker"))
                    }
                    Text(LocalizedStringKey("projectEdit.rich.kind." + block.kind.rawValue))
                        .accessibilityIdentifier("projectEdit.rich.gap." + block.kind.rawValue)
                }
            }
        }.disabled(!model.fullEdit).navigationTitle(Text(LocalizedStringKey("projectEdit.rich.kind." + block.kind.rawValue)))
            .navigationBarTitleDisplayMode(.inline).scrollDismissesKeyboard(.interactively)
    }
    // MARK: r9 C-F1b gallery / branch fields (MP pro-editor-story.js)
    private var galleryLayout: Int {
        let raw = Int(block.fieldText("layout")) ?? 1
        return (1...4).contains(raw) ? raw : 1
    }
    private var galleryLayoutBinding: Binding<Int> {
        Binding(get: { galleryLayout }, set: { n in
            block.setField("layout", .number(Decimal(n)))
            // normalizeGalleryImages: never keep more images than cells.
            let images = galleryImages
            if images.count > n { block.setField("images", .array(Array(images.prefix(n)).map(ProjectEditJSON.object))) }
        })
    }
    private var galleryImages: [[String: ProjectEditJSON]] { block.sourceFields?["images"]?.array?.compactMap(\.object) ?? [] }
    /// MP `fillGalleryCell`: an empty earlier cell is filled first; a cleared cell drops out of the list.
    private func galleryCell(_ index: Int) -> Binding<String> {
        Binding(get: {
            let images = galleryImages
            return images.indices.contains(index) ? images[index]["url"]?.text ?? "" : ""
        }, set: { value in
            var images = galleryImages
            let url = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if images.indices.contains(index) {
                if url.isEmpty { images.remove(at: index) } else { images[index]["url"] = .string(url) }
            } else if !url.isEmpty, images.count < galleryLayout {
                images.append(["url": .string(url)])
            }
            block.setField("images", images.isEmpty ? nil : .array(images.map(ProjectEditJSON.object)))
        })
    }
    private var galleryAltText: Binding<String> {
        Binding(get: { block.fieldText("altText") }, set: { value in
            let text = String(value.prefix(200))
            block.setField("altText", text.isEmpty ? nil : .string(text))
        })
    }
    private var branchOptions: [[String: ProjectEditJSON]] {
        let raw = block.sourceFields?["options"]?.array?.compactMap(\.object) ?? []
        if raw.count >= 2 { return Array(raw.prefix(3)) }
        return raw + Array(repeating: ["text": .string(""), "to": .string("continue")], count: 2 - raw.count)
    }
    private func setBranchOptions(_ options: [[String: ProjectEditJSON]]) {
        block.setField("options", .array(options.map(ProjectEditJSON.object)))
    }
    private func branchText(_ index: Int) -> Binding<String> {
        Binding(get: {
            let options = branchOptions
            return options.indices.contains(index) ? options[index]["text"]?.text ?? "" : ""
        }, set: { value in
            var options = branchOptions
            guard options.indices.contains(index) else { return }
            options[index]["text"] = .string(String(value.prefix(40)))
            setBranchOptions(options)
        })
    }
    private func branchTo(_ index: Int) -> Binding<String> {
        Binding(get: {
            let options = branchOptions
            return options.indices.contains(index) ? options[index]["to"]?.text ?? "continue" : "continue"
        }, set: { value in
            var options = branchOptions
            guard options.indices.contains(index) else { return }
            options[index]["to"] = .string(value)
            setBranchOptions(options)
        })
    }
    /// MP `_storyBranchTos`: 跳到第 N 章 for every chapter except the one being edited.
    private var branchChapterTargets: [Int] {
        model.draft.chapters.enumerated().compactMap { offset, chapter in chapter.id == chapterID ? nil : offset + 1 }
    }
    private func image(_ index: Int, _ field: String) -> Binding<String> {
        Binding(get: { block.dreamImages.indices.contains(index) ? block.dreamImages[index][field]?.text ?? "" : "" }, set: { block.setDreamImage(index: index, field: field, value: $0) })
    }
    @ViewBuilder private var narrativeSection: some View {
        Section("projectEdit.rich.narrative") {
            Toggle("projectEdit.rich.nodeNarrative", isOn: Binding(get: { block.isNarrative }, set: { enabled in
                block.selectBeat(enabled ? .brief : nil)
                if enabled { block.nodeID = nodes.first?.id ?? "" }
            })).disabled(nodes.isEmpty)
            if let beat {
                Picker("projectEdit.rich.beat", selection: Binding(get: { beat }, set: { block.selectBeat($0) })) {
                    ForEach(ProjectEditNarrativeBeat.allCases) { item in Text(LocalizedStringKey("projectEdit.rich.beat." + item.rawValue)).tag(item) }
                }
                Picker("projectEdit.rich.field", selection: Binding(get: { block.fieldText("field") }, set: { block.selectNarrativeField($0) })) {
                    ForEach(beat.fields, id: \.self) { field in Text(LocalizedStringKey("projectEdit.rich.field." + field)).tag(field) }
                }
                Picker("projectEdit.rich.targetNode", selection: $block.nodeID) {
                    Text("projectEdit.rich.selectNode").tag("")
                    ForEach(nodes) { Text(verbatim: $0.name).tag($0.id) }
                }
                let field = block.fieldText("field")
                if beat == .enter && ["q", "a"].contains(field) { TextField("projectEdit.rich.questionID", text: text("qid")).textInputAutocapitalization(.never).autocorrectionDisabled() }
                if beat.supportsNPC { TextField("projectEdit.rich.npcID", text: text("npcId", integer: true)).keyboardType(.numberPad) }
                if beat == .deliver {
                    Toggle("projectEdit.rich.claimLater", isOn: Binding(get: { block.sourceFields?["claimLater"] == .bool(true) }, set: { block.setField("claimLater", .bool($0)) }))
                }
                if ["brief.carry", "outcome.fact", "revisit.change"].contains(beat.rawValue + "." + field) {
                    ProjectEditStoryConditionEditor(condition: value("when"), plain: false, ending: false)
                }
                Text(LocalizedStringKey(beat.afterNode ? "projectEdit.rich.afterNodeHint" : "projectEdit.rich.beforeNodeHint"))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

@MainActor struct ProjectEditStoryConditionEditor: View {
    @Binding var condition: ProjectEditJSON?
    let plain: Bool
    let ending: Bool
    var endingContext: ProjectEndingConditionContext? = nil
    private var object: [String: ProjectEditJSON] { condition?.object ?? [:] }
    private var op: String { object["op"]?.text ?? "HAS_TAG" }
    private func text(_ key: String, integer: Bool = false) -> Binding<String> {
        Binding(get: {
            if let text = object[key]?.text { return text }
            if case .number(let n)? = object[key] { return NSDecimalNumber(decimal: n).stringValue }
            return ""
        }, set: { text in
            var value = object
            if integer, let n = Int(text), String(n) == text { value[key] = .number(Decimal(n)) }
            else { value[key] = .string(text) }
            condition = .object(value)
        })
    }
    var body: some View {
        Toggle("projectEdit.rich.conditionEnabled", isOn: Binding(get: { condition != nil && condition != .null }, set: { condition = $0 ? .object(["op": .string("HAS_TAG"), "value": .string("")]) : nil }))
        if condition != nil && condition != .null {
            if !plain {
                Picker("projectEdit.rich.operator", selection: Binding(get: { op }, set: { condition = .object(["op": .string($0)]) })) {
                    ForEach(ProjectEditRichStoryContract.conditionOps, id: \.self) { Text(LocalizedStringKey("projectEdit.rich.op." + $0)).tag($0) }
                }
            }
            if let endingContext, ending && ["HAS_TAG", "NODE_COMPLETED"].contains(op) {
                ProjectEndingConditionEntry(context: endingContext).id(endingContext.id)
            }
            if op == "HAS_TAG" {
                TextField("projectEdit.rich.tag", text: text("value")).textInputAutocapitalization(.never).autocorrectionDisabled()
                Text(LocalizedStringKey(plain || ending ? "projectEdit.rich.tagThoughtHint" : "projectEdit.rich.tagHint")).font(.caption).foregroundStyle(.secondary)
            } else if op == "NODE_COMPLETED" {
                TextField("projectEdit.rich.savedNodeID", text: text("nodeId", integer: true)).keyboardType(.numberPad)
            } else {
                TextField("projectEdit.rich.stateVariable", text: text("var")).textInputAutocapitalization(.never).autocorrectionDisabled()
                TextField("projectEdit.rich.stateValue", text: text("value", integer: true)).keyboardType(.numbersAndPunctuation)
            }
        }
    }
}

@MainActor struct ProjectEditChapterStorySettings: View {
    @Binding var chapter: ProjectEditChapter
    let isFirst: Bool
    var model: ProjectEditModel? = nil
    private var ending: [String: ProjectEditJSON]? { chapter.preserved["ending"]?.object }
    private var conditions: [ProjectEditJSON] { ending?["when"]?.array ?? [] }
    var body: some View {
        ProjectEditChapterRulesSection(chapter: $chapter, model: model)
        Section("projectEdit.rich.chapterRole") {
            Toggle("projectEdit.rich.opening", isOn: Binding(get: { chapter.preserved["opening"] == .bool(true) }, set: { value in
                chapter.preserved["opening"] = .bool(value)
                if value { chapter.preserved["ending"] = nil }
            })).disabled(!isFirst || ending != nil)
            Toggle("projectEdit.rich.ending", isOn: Binding(get: { ending != nil }, set: { value in
                chapter.preserved["ending"] = value ? .object(["fallback": .bool(true)]) : nil
                if value { chapter.preserved["opening"] = .bool(false) }
            })).disabled(!chapter.nodes.isEmpty || chapter.preserved["opening"] == .bool(true))
            if ending != nil {
                Toggle("projectEdit.rich.fallback", isOn: Binding(get: { ending?["fallback"] == .bool(true) }, set: { value in
                    var row = ending ?? [:]; row["fallback"] = .bool(value)
                    if !value && row["when"] == nil { row["when"] = .array([]) }
                    chapter.preserved["ending"] = .object(row)
                }))
                if ending?["fallback"] != .bool(true) {
                    ForEach(conditions.indices, id: \.self) { index in
                        ProjectEditStoryConditionEditor(condition: condition(index), plain: false, ending: true,
                            endingContext: model.map { .init(model: $0, chapterID: chapter.id, index: index) })
                        Button("projectEdit.rich.removeCondition", role: .destructive) { var rows = conditions; guard rows.indices.contains(index) else { return }; rows.remove(at: index); setConditions(rows) }
                    }
                    Button("projectEdit.rich.addCondition") { setConditions(conditions + [.object(["op": .string("HAS_TAG"), "value": .string("")])]) }.disabled(conditions.count >= 16)
                }
            }
        }
    }
    private func setConditions(_ values: [ProjectEditJSON]) { var row = ending ?? [:]; row["when"] = .array(values); chapter.preserved["ending"] = .object(row) }
    private func condition(_ index: Int) -> Binding<ProjectEditJSON?> {
        Binding(get: { conditions.indices.contains(index) ? conditions[index] : nil }, set: { value in
            var rows = conditions; guard rows.indices.contains(index) else { return }
            if let value { rows[index] = value } else { rows.remove(at: index) }; setConditions(rows)
        })
    }
}

/// `fabu/index.wxml` story-branch: 分支任务, 编辑, 预览, the question or 写一个问题, and A/B/C with 选项 and a destination.
struct ProjectEditStoryBranchCard<Editor: View>: View {
    let block: ProjectEditBlock
    let chapterCount: Int
    let currentIndex: Int
    @ViewBuilder var editor: () -> Editor
    @Environment(\.locale) private var locale
    @State private var showingPreview = false
    private var isChinese: Bool { locale.language.languageCode?.identifier == "zh" }
    private var rows: [ProjectEditStoryBranchPaint.Row] {
        ProjectEditStoryBranchPaint.rows(options: block.sourceFields?["options"]?.array ?? [], chapterCount: chapterCount, currentIndex: currentIndex)
    }
    var body: some View {
        let questionEmpty = block.content.isEmpty
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack(spacing: CYDS.Space.x2) {
                Image(systemName: "arrow.turn.up.right")
                    .accessibilityHidden(true)
                Text(verbatim: isChinese ? "分支任务" : "Branch task")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                Spacer(minLength: CYDS.Space.x2)
                NavigationLink {
                    editor()
                } label: {
                    Text(verbatim: isChinese ? "编辑" : "Edit")
                        .cyText(.caption, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                }
                .accessibilityIdentifier("projectEdit.branch.edit")
                Button { showingPreview = true } label: {
                    Text(verbatim: isChinese ? "预览" : "Preview")
                        .cyText(.caption, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("projectEdit.branch.preview")
            }
            Text(verbatim: ProjectEditStoryBranchPaint.cardQuestion(block.content))
                .cyText(.body, weight: questionEmpty ? .regular : .semibold)
                .foregroundStyle(questionEmpty ? CYDS.Tone.text3 : CYDS.Tone.text)
                .accessibilityIdentifier("projectEdit.branch.question")
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: CYDS.Space.x2) {
                    Text(verbatim: row.letter)
                        .cyText(.caption, weight: .bold)
                        .foregroundStyle(CYDS.Tone.onAccent)
                        .frame(width: 22, height: 22)
                        .background(CYDS.Tone.text, in: Circle())
                        .accessibilityIdentifier("projectEdit.branch.letter." + row.letter)
                    Text(verbatim: row.text)
                        .cyText(.body)
                        .foregroundStyle(row.isPlaceholder ? CYDS.Tone.text3 : CYDS.Tone.text)
                        .lineLimit(1)
                    Spacer(minLength: CYDS.Space.x2)
                    Text(verbatim: row.destination)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("projectEdit.branch.to." + row.letter)
                }
            }
        }
        .cySheet(isPresented: $showingPreview) {
            NavigationStack {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    Text(verbatim: isChinese ? "分支任务" : "Branch task")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                    Text(verbatim: ProjectEditStoryBranchPaint.previewTitle(block.content))
                        .cyText(.cardTitle, weight: .bold)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityIdentifier("projectEdit.branch.previewTitle")
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        HStack(spacing: CYDS.Space.x2) {
                            Text(verbatim: row.letter).cyText(.caption, weight: .bold)
                            Text(verbatim: row.preview).cyText(.body)
                        }
                        .accessibilityIdentifier("projectEdit.branch.previewOption." + row.letter)
                    }
                    Spacer(minLength: 0)
                }
                .padding(CYDS.Space.pageX)
                .frame(maxWidth: .infinity, alignment: .leading)
                .navigationTitle(Text(verbatim: isChinese ? "分支选择" : "Branch choice"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("action.cancel") { showingPreview = false }
                            .accessibilityIdentifier("projectEdit.branch.previewClose")
                    }
                }
            }
            .cySheet()
        }
    }
}

/// `fabu/index.wxml` story-gallery: layout 1–4, 选图 on an empty cell, 换这一格的图 on a filled cell, 图片说明 under the grid.
struct ProjectEditStoryGalleryCard: View {
    @Binding var block: ProjectEditBlock
    @Environment(\.locale) private var locale
    @Environment(\.playerContentImageUploader) private var uploader
    @Environment(\.isEnabled) private var isEnabled
    @State private var picks: [PhotosPickerItem?] = Array(repeating: nil, count: 4)
    @State private var uploading: Int?
    private var isChinese: Bool { locale.language.languageCode?.identifier == "zh" }
    private var slots: [String] {
        ProjectEditStoryGalleryPaint.cells(images: block.sourceFields?["images"]?.array ?? [], layout: block.sourceFields?["layout"])
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            grid
            captionField
        }
    }
    @ViewBuilder private var grid: some View {
        let gap = CYDS.Space.x1
        switch slots.count {
        case 1:
            face(0).aspectRatio(16.0 / 10.0, contentMode: .fit)
        case 2:
            HStack(spacing: gap) {
                face(0).aspectRatio(1, contentMode: .fit)
                face(1).aspectRatio(1, contentMode: .fit)
            }
        case 3:
            Color.clear.aspectRatio(3.0 / 2.0, contentMode: .fit).overlay {
                GeometryReader { geo in
                    let right = (geo.size.width - gap) / 3
                    let left = geo.size.width - gap - right
                    let stacked = (geo.size.height - gap) / 2
                    HStack(spacing: gap) {
                        face(0).frame(width: left, height: geo.size.height)
                        VStack(spacing: gap) {
                            face(1).frame(width: right, height: stacked)
                            face(2).frame(width: right, height: stacked)
                        }
                    }
                }
            }
        default:
            VStack(spacing: gap) {
                HStack(spacing: gap) {
                    face(0).aspectRatio(1, contentMode: .fit)
                    face(1).aspectRatio(1, contentMode: .fit)
                }
                HStack(spacing: gap) {
                    face(2).aspectRatio(1, contentMode: .fit)
                    face(3).aspectRatio(1, contentMode: .fit)
                }
            }
        }
    }
    private func face(_ index: Int) -> some View {
        let url = slots.indices.contains(index) ? slots[index] : ""
        let empty = url.isEmpty
        let label = empty ? (isChinese ? "选图" : "Choose image") : (isChinese ? "换这一格的图" : "Replace this image")
        return PhotosPicker(selection: pickBinding(index), matching: .images) {
            ZStack {
                if empty {
                    RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                        .fill(CYDS.Tone.raised)
                    VStack(spacing: CYDS.Space.x1) {
                        Image(systemName: "plus")
                            .cyText(.body, weight: .semibold)
                        Text(verbatim: label).cyText(.caption)
                    }
                    .foregroundStyle(CYDS.Tone.text2)
                    .overlay {
                        RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                            .strokeBorder(CYDS.Tone.hairline, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    }
                } else {
                    CYAsyncImage(url: URL(string: url)) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        } else {
                            CYDS.Tone.raised
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                }
                if uploading == index { ProgressView() }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled || uploader == nil || uploading != nil)
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityIdentifier("projectEdit.gallery.cell." + String(index))
    }
    private var captionField: some View {
        let prompt = isChinese ? "图片说明" : "Image caption"
        return ZStack(alignment: .leading) {
            if block.fieldText("altText").isEmpty {
                Text(verbatim: prompt)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .accessibilityHidden(true)
            }
            TextField("", text: caption)
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityLabel(Text(verbatim: prompt))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("projectEdit.gallery.caption")
    }
    private var caption: Binding<String> {
        Binding(get: { block.fieldText("altText") }, set: { value in
            block.setField("altText", ProjectEditStoryGalleryPaint.caption(value).map(ProjectEditJSON.string))
        })
    }
    private func pickBinding(_ index: Int) -> Binding<PhotosPickerItem?> {
        Binding(get: { picks.indices.contains(index) ? picks[index] : nil }, set: { next in
            if picks.count < 4 { picks = Array(repeating: nil, count: 4) }
            guard picks.indices.contains(index) else { return }
            picks[index] = next
            guard let next else { return }
            Task { await upload(next, index: index) }
        })
    }
    private func upload(_ item: PhotosPickerItem, index: Int) async {
        guard let uploader, uploading == nil else { return }
        uploading = index
        let result = await uploader.upload(items: [item], bizType: "image_free")
        if let url = result.urls.first,
           let images = ProjectEditStoryGalleryPaint.filling(images: block.sourceFields?["images"]?.array ?? [], layout: block.sourceFields?["layout"], index: index, url: url) {
            block.setField("layout", .number(Decimal(ProjectEditStoryGalleryPaint.layout(block.sourceFields?["layout"]))))
            block.setField("images", .array(images.map(ProjectEditJSON.object)))
        }
        if picks.indices.contains(index) { picks[index] = nil }
        uploading = nil
    }
}

struct ProjectEditRichBlockSummary: View {
    let block: ProjectEditBlock
    var nodes: [ProjectEditNode] = []
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(LocalizedStringKey(block.isNarrative ? "projectEdit.rich.narrative" : "projectEdit.rich.kind." + block.kind.rawValue)).font(.caption).foregroundStyle(.secondary)
            if !block.content.isEmpty { Text(verbatim: block.content) }
            if !block.url.isEmpty { Text(verbatim: block.url).font(.caption) }
            if block.kind == .dream { Text(verbatim: block.fieldText("title")); ForEach(block.dreamImages.indices, id: \.self) { index in
                Text(verbatim: block.dreamImages[index]["url"]?.text ?? "").font(.caption)
                Text(verbatim: block.dreamImages[index]["line"]?.text ?? "")
            } }
            if block.kind == .branch { ProjectStoryBranchSummary(block: block) } // cloud-1209 publish-pages
            if block.kind == .gallery { ProjectStoryGallerySummary(block: block) } // cloud-1209 publish-pages
            if block.kind == .mood { Text(verbatim: block.fieldText("mood")) }
            if block.kind == .thought { Text(verbatim: block.fieldText("thoughtKey")) }
            if block.kind == .odd { Text(verbatim: block.fieldText("level")) }
            if !block.fieldText("who").isEmpty { LabeledContent("projectEdit.rich.speaker", value: block.fieldText("who")) }
            if block.isNarrative {
                Text(verbatim: [block.fieldText("beat"), block.fieldText("field")].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption)
                LabeledContent("projectEdit.rich.targetNode", value: nodes.first { $0.id == block.nodeID }?.name ?? block.nodeID)
                if !block.fieldText("qid").isEmpty { LabeledContent("projectEdit.rich.questionID", value: block.fieldText("qid")) }
                if !block.fieldText("npcId").isEmpty { LabeledContent("projectEdit.rich.npcID", value: block.fieldText("npcId")) }
                if block.sourceFields?["claimLater"] == .bool(true) { Text("projectEdit.rich.claimLater") }
            }
            if let condition = block.sourceFields?["when"]?.object {
                Text(verbatim: [condition["op"]?.text, condition["var"]?.text, condition["value"]?.text,
                    condition["value"]?.integer.map(String.init), condition["nodeId"]?.integer.map(String.init)].compactMap { $0 }.joined(separator: " ")).font(.caption)
            }
        }
    }
}


/// A rendered album action expires on any draft mutation or presentation retirement.
@MainActor final class ProjectAlbumPhotoOrderPresentation: ObservableObject {
    struct Capture {
        let hostID: UUID
        let lease: ProjectEditStarterController.Lease
        let incarnation: UUID
        let revision: Int
        let snapshot: ProjectAlbumPhotoOrder
    }
    let model: ProjectEditModel
    let chapterID: String, blockID: String
    let index: Int
    @Published private(set) var active = false
    private var hostID = UUID()
    init(model: ProjectEditModel, chapterID: String, blockID: String, index: Int) {
        self.model = model; self.chapterID = chapterID; self.blockID = blockID; self.index = index
    }
    func setActive(_ value: Bool) {
        guard active != value else { return }
        hostID = UUID(); active = value
    }
    func capture() -> Capture? {
        guard active, model.fullEdit, let lease = model.captureStarterLease() else { return nil }
        let snapshot = ProjectAlbumPhotoOrder(draft: model.draft, chapterID: chapterID, blockID: blockID, index: index)
        guard snapshot.available else { return nil }
        return .init(hostID: hostID, lease: lease, incarnation: model.editorIncarnation,
            revision: model.draftMutationRevision, snapshot: snapshot)
    }
    @discardableResult func move(_ direction: ProjectAlbumPhotoOrder.Direction, captured: Capture) -> Bool {
        guard active, captured.hostID == hostID, model.fullEdit,
              model.editorIncarnation == captured.incarnation,
              model.draftMutationRevision == captured.revision,
              model.isCurrentStarterLease(captured.lease),
              let next = try? captured.snapshot.moving(direction, in: model.draft) else { return false }
        model.draft = next // Existing local draft autosave / Save local owns persistence.
        return true
    }
}

@MainActor private struct ProjectAlbumPhotoOrderButtons: View {
    @ObservedObject var model: ProjectEditModel
    @StateObject private var presentation: ProjectAlbumPhotoOrderPresentation
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    init(model: ProjectEditModel, chapterID: String, blockID: String, index: Int) {
        self.model = model
        _presentation = StateObject(wrappedValue: .init(model: model, chapterID: chapterID, blockID: blockID, index: index))
    }
    var body: some View {
        let captured = presentation.capture()
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
            : AnyLayout(HStackLayout())
        layout {
            moveButton(.up, key: "projectAlbumOrder.up", captured: captured)
            moveButton(.down, key: "projectAlbumOrder.down", captured: captured)
        }
        .onAppear { presentation.setActive(scenePhase == .active) }
        .onChange(of: scenePhase) { _, phase in presentation.setActive(phase == .active) }
        .onDisappear { presentation.setActive(false) }
    }
    private func moveButton(_ direction: ProjectAlbumPhotoOrder.Direction, key: String,
                            captured: ProjectAlbumPhotoOrderPresentation.Capture?) -> some View {
        Button {
            guard scenePhase == .active, let captured else { return }
            presentation.move(direction, captured: captured)
        } label: { Text(LocalizedStringKey(key), tableName: "ProjectAlbumPhotoOrder") }
            .buttonStyle(.cy(.text, fullWidth: false))
            .disabled(captured?.snapshot.canMove(direction) != true)
            .accessibilityIdentifier(key + "." + String(presentation.index))
    }
}
