import SwiftUI

@MainActor struct ProjectNodeTemplateSelectionField: View {
    @ObservedObject private var model: ProjectEditModel
    let chapterID: String, nodeID: String
    @StateObject private var controller: ProjectStoryTemplatePresentation

    init(model: ProjectEditModel, chapterID: String, nodeID: String) {
        self.model = model
        self.chapterID = chapterID
        self.nodeID = nodeID
        _controller = StateObject(wrappedValue: .init(editor: model))
    }

    private var currentTemplateID: Int? {
        model.draft.chapters
            .first(where: { $0.id == chapterID })?
            .nodes
            .first(where: { $0.id == nodeID })?
            .templateID
    }

    var body: some View {
        let capture = controller.captureNode(chapterID: chapterID, nodeID: nodeID)
        let original = controller.opening
        Section {
            Button(
                action: { if let capture { _ = controller.open(capture) } },
                label: { Text("projectNodeTemplate.choose", tableName: "ProjectNodeTemplateSelection") }
            )
            .disabled(capture == nil)
            .accessibilityIdentifier("projectNodeTemplate.choose")
            if capture == nil && original == nil {
                Text("projectNodeTemplate.unavailable", tableName: "ProjectNodeTemplateSelection")
                    .font(.caption)
            }
        }
        .cySheet(item: controller.binding(original)) { original in
            ProjectNodeTemplateSelectionSheet(
                controller: controller,
                original: original,
                currentTemplateID: currentTemplateID
            )
            .cyCreatorAuthoringRoot()
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .onChange(of: model.editorIncarnation) { _, _ in if let original { controller.close(original) } }
        .onDisappear { if let original { controller.close(original) } }
    }
}

@MainActor private struct ProjectNodeTemplateSelectionSheet: View {
    @ObservedObject var controller: ProjectStoryTemplatePresentation
    let original: ProjectStoryTemplatePresentation.Opening
    let currentTemplateID: Int?

    @Environment(\.locale) private var locale
    @State private var searchText = ""

    private var isChinese: Bool { locale.language.languageCode?.identifier == "zh" }

    private var filteredRows: [ProjectStoryTemplateRow] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return controller.rows }
        return controller.rows.filter { row in
            row.title.localizedCaseInsensitiveContains(query) || String(row.id.rawValue).contains(query)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x5) {
                    if let review = controller.review {
                        reviewSection(review)
                    } else {
                        searchBar
                        myTemplatesSection
                    }

                    if controller.state == .unsupported {
                        noticeCard(
                            text: Text("projectNodeTemplate.unsupported", tableName: "ProjectNodeTemplateSelection"),
                            tone: CYDS.Tone.warning
                        )
                    }

                    if controller.busy && !(controller.rows.isEmpty && controller.review == nil) {
                        HStack {
                            Spacer()
                            ProgressView()
                            Spacer()
                        }
                        .padding(.vertical, CYDS.Space.x2)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("cy.state.loading"))
                        .accessibilityIdentifier("projectStoryTemplate.busy")
                    }

                    if [.failed, .changed, .saveFailed].contains(controller.state)
                        && !(controller.state == .failed && controller.rows.isEmpty && controller.review == nil) {
                        noticeCard(
                            text: Text(LocalizedStringKey("projectStoryTemplate." + controller.state.rawValue)),
                            tone: CYDS.Tone.danger
                        )
                        .accessibilityIdentifier("projectStoryTemplate.status")
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x4)
            }
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .navigationTitle(Text("projectNodeTemplate.title", tableName: "ProjectNodeTemplateSelection"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        controller.close(original)
                    } label: {
                        Text(verbatim: isChinese ? "关闭" : "Close")
                            .cyText(.bodyMedium)
                            .foregroundStyle(CYDS.Tone.text)
                    }
                    .accessibilityIdentifier("projectStoryTemplate.close")
                }
            }
        }
        .onDisappear { controller.close(original) }
    }

    private var searchBar: some View {
        HStack(spacing: CYDS.Space.x2) {
            Image(systemName: "line.3.horizontal.decrease.circle")
                .foregroundStyle(CYDS.Tone.text3)
                .accessibilityHidden(true)
            TextField(
                isChinese ? "搜索我的玩法名称或编号" : "Search templates by name or ID",
                text: $searchText
            )
            .cyText(.bodyCompact)
            .foregroundStyle(CYDS.Tone.text)
            .textInputAutocapitalization(.never)
            .disableAutocorrection(true)
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Text(verbatim: isChinese ? "清空" : "Clear")
                        .cyText(.caption, weight: .medium)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, CYDS.Space.x3)
        .padding(.vertical, CYDS.Space.x3)
        .background(
            RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                .fill(CYDS.Tone.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                .stroke(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
    }

    private var myTemplatesSection: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                Text(verbatim: isChinese ? "我的玩法" : "My Templates")
                    .cyText(.sectionTitle, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                if !controller.rows.isEmpty {
                    Text(verbatim: "\(filteredRows.count)")
                        .cyText(.caption, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.text2)
                        .padding(.horizontal, CYDS.Space.x2)
                        .padding(.vertical, CYDS.Space.x1)
                        .background(Capsule().fill(CYDS.Tone.raised))
                }
                Spacer(minLength: CYDS.Space.x2)
                Button {
                    _ = controller.refresh(original)
                } label: {
                    Label("projectStoryTemplate.refresh", systemImage: "arrow.clockwise")
                        .cyText(.caption, weight: .medium)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                .buttonStyle(.plain)
                .disabled(controller.busy)
                .accessibilityIdentifier("projectStoryTemplate.refresh")
            }

            if controller.rows.isEmpty && controller.busy {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CYDS.Space.x3) {
                        ForEach(0..<3, id: \.self) { _ in
                            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                                RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                                    .fill(CYDS.Tone.raised)
                                    .frame(height: 88)
                                CYSkeleton(variant: .row, label: "cy.state.loading")
                            }
                            .padding(CYDS.Space.x3)
                            .frame(width: 160, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                                    .fill(CYDS.Tone.card)
                            )
                        }
                    }
                    .padding(.vertical, CYDS.Space.x1)
                }
                .accessibilityIdentifier("projectStoryTemplate.loading")
            } else if controller.rows.isEmpty && !controller.busy && controller.state == .failed {
                CYSectionFailure {
                    Text(LocalizedStringKey("projectStoryTemplate.failed"))
                } actions: {
                    CYButton("action.retry", variant: .secondary, isFullWidth: false) {
                        _ = controller.refresh(original)
                    }
                    .accessibilityIdentifier("projectStoryTemplate.retry")
                }
                .padding(CYDS.Space.x4)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                        .fill(CYDS.Tone.card)
                )
            } else if controller.state == .ready && controller.rows.isEmpty {
                ContentUnavailableView("projectStoryTemplate.empty", systemImage: "gamecontroller")
                    .padding(CYDS.Space.x4)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                            .fill(CYDS.Tone.card)
                    )
            } else if filteredRows.isEmpty {
                Text(verbatim: isChinese ? "没有匹配的玩法模板" : "No matching templates")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(CYDS.Space.x5)
                    .background(
                        RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                            .fill(CYDS.Tone.card)
                    )
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: CYDS.Space.x3) {
                        ForEach(filteredRows) { row in
                            templateRailCard(row)
                        }
                    }
                    .padding(.vertical, CYDS.Space.x1)
                }
            }

            if controller.nextPage != nil {
                CYLoadMoreRow("projectStoryTemplate.more", isLoading: controller.busy) {
                    _ = controller.loadMore(original)
                }
                .padding(.horizontal, CYDS.Space.x3)
                .background(
                    RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                        .fill(CYDS.Tone.card)
                )
                .accessibilityIdentifier("projectStoryTemplate.more")
            }

            Text("projectNodeTemplate.scope", tableName: "ProjectNodeTemplateSelection")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .padding(.top, CYDS.Space.x1)
        }
    }

    private func templateRailCard(_ row: ProjectStoryTemplateRow) -> some View {
        let isSelected = currentTemplateID == row.id.rawValue
        return Button {
            _ = controller.select(row, original: original)
        } label: {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                ZStack(alignment: .topTrailing) {
                    RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                        .fill(CYDS.Tone.raised)
                        .frame(height: 88)
                        .overlay {
                            Image(systemName: "gamecontroller.fill")
                                .font(.title2)
                                .foregroundStyle(isSelected ? CYDS.Tone.accent : CYDS.Tone.text2)
                                .accessibilityHidden(true)
                        }

                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(CYDS.Tone.accent)
                            .background(Circle().fill(CYDS.Tone.card))
                            .padding(CYDS.Space.x2)
                    }
                }

                Text(verbatim: row.title)
                    .cyText(.cardTitle, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 38, alignment: .topLeading)

                HStack(spacing: CYDS.Space.x2) {
                    Text(verbatim: isSelected ? (isChinese ? "当前已选" : "Selected") : (isChinese ? "我的玩法" : "Draft"))
                        .cyText(.micro, weight: .medium)
                        .foregroundStyle(isSelected ? CYDS.Tone.onAccent : CYDS.Tone.text2)
                        .padding(.horizontal, CYDS.Space.x2)
                        .padding(.vertical, CYDS.Space.x1)
                        .background(
                            Capsule().fill(isSelected ? CYDS.Tone.accent : CYDS.Tone.raised)
                        )
                    Spacer(minLength: 0)
                    Text(verbatim: "#\(row.id.rawValue)")
                        .cyText(.caption, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.text3)
                        .lineLimit(1)
                }
            }
            .padding(CYDS.Space.x3)
            .frame(width: 160, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                    .fill(CYDS.Tone.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                    .stroke(isSelected ? CYDS.Tone.accent : CYDS.Tone.hairline, lineWidth: isSelected ? 2 : CYDS.Size.hairline)
            )
        }
        .buttonStyle(.plain)
        .disabled(controller.busy)
        .accessibilityIdentifier("projectStoryTemplate.row.\(row.id.rawValue)")
    }

    private func reviewSection(_ review: ProjectStoryTemplatePresentation.Review) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                HStack(spacing: CYDS.Space.x2) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(CYDS.Tone.accent)
                        .accessibilityHidden(true)
                    Text("projectStoryTemplate.previewTitle")
                        .cyText(.caption, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text2)
                }

                Text(verbatim: review.source.row.title)
                    .cyText(.sectionTitle, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("projectStoryTemplate.preview.title")

                ProjectNodeTemplatePreview(source: review.source)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("projectStoryTemplate.preview")
            }
            .padding(CYDS.Space.x4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                    .fill(CYDS.Tone.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                    .stroke(CYDS.Tone.accent, lineWidth: 2)
            )

            VStack(spacing: CYDS.Space.x3) {
                CYButton(variant: .primary, isLoading: controller.state == .applying) {
                    _ = controller.apply(review, original: original)
                } label: {
                    Text("projectNodeTemplate.apply", tableName: "ProjectNodeTemplateSelection")
                }
                .disabled(controller.busy || !controller.isCurrent(original))
                .accessibilityIdentifier("projectStoryTemplate.apply")

                CYButton("projectStoryTemplate.back", variant: .secondary) {
                    controller.back(original)
                }
                .disabled(controller.busy)
                .accessibilityIdentifier("projectStoryTemplate.back")
            }
        }
    }

    private func noticeCard(text: Text, tone: Color) -> some View {
        text
            .cyText(.bodyCompact)
            .foregroundStyle(tone)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x3)
            .background(
                RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                    .fill(CYDS.Tone.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                    .stroke(tone.opacity(0.35), lineWidth: 1)
            )
    }
}

private struct ProjectNodeTemplatePreview: View {
    let source: ProjectStoryTemplateDraft

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            switch source.content {
            case .gameplay:
                Text("projectNodeTemplate.gameplay", tableName: "ProjectNodeTemplateSelection")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                LabeledContent("projectEdit.templateID", value: String(source.row.id.rawValue))
                    .cyText(.bodyCompact, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityIdentifier("projectStoryTemplate.preview.templateID")
            case .album(let images):
                Text("projectStoryTemplate.album")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                ForEach(Array(images.enumerated()), id: \.offset) { index, raw in
                    if let image = raw.object {
                        Text(verbatim: image["url"]?.text ?? "")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .textSelection(.enabled)
                            .accessibilityIdentifier("projectStoryTemplate.preview.image.\(index)")
                        if let line = image["line"]?.text {
                            Text(verbatim: line)
                                .cyText(.bodyCompact)
                                .foregroundStyle(CYDS.Tone.text)
                                .accessibilityIdentifier("projectStoryTemplate.preview.caption.\(index)")
                        }
                    }
                }
            }
        }
    }
}
