import SwiftUI

/// The owned-draft reader provides candidates; only this explicit local apply button adopts
/// the immutable reviewed value. No remote authoring, upload, or publication controls exist.
@MainActor struct ProjectStoryTemplateView: View {
    @ObservedObject var controller: ProjectStoryTemplatePresentation
    let original: ProjectStoryTemplatePresentation.Opening
    var nodeSelection = false
    @Environment(\.locale) private var locale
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
                    Section {
                        Button { _ = controller.apply(review, original: original) } label: {
                            Text(LocalizedStringKey(nodeSelection ? "projectNodeTemplate.apply" : "projectStoryTemplate.apply"), tableName: nodeSelection ? "ProjectNodeTemplateSelection" : nil)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.cy(.primary))
                        .controlSize(.large)
                        .disabled(controller.busy || !controller.isCurrent(original))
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
        }.onDisappear { controller.close(original) }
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
