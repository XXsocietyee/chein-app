import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// cloud-1209 content-gaps: copies a node's gameplay template for that node only
/// (MP `pages/publish/fabu/index.js` `onCopyBoundTemplate`). Nil hides 仅为本站另存副本.
private struct ProjectEditTemplateCopyKey: EnvironmentKey {
    static let defaultValue: (@MainActor (_ sourceID: Int, _ scope: String) async throws -> Int)? = nil
}
extension EnvironmentValues {
    var projectEditTemplateCopy: (@MainActor (_ sourceID: Int, _ scope: String) async throws -> Int)? {
        get { self[ProjectEditTemplateCopyKey.self] }
        set { self[ProjectEditTemplateCopyKey.self] = newValue }
    }
}

/// A node's template used by other nodes too (MP `index.wxml:976-987`): 此玩法用于 N 个节点, the sites, and the two
/// actions. 修改原模板 asks first while another node would change: 仅为本站另存副本 / 修改原模板 / 取消.
@MainActor struct ProjectEditSharedTemplateCard: View {
    @ObservedObject var model: ProjectEditModel
    let chapterID: String
    let nodeID: String
    @Environment(\.projectEditTemplateCopy) private var copyTemplate
    @Environment(\.locale) private var locale
    @State private var asking = false
    @State private var editingTemplateID: Int?
    @State private var busy = false
    /// After an unconfirmed save the copy may exist; the MP hides the copy row so it is not created twice.
    @State private var uncertain = false
    @State private var errorKey: String?
    @State private var errorMessage: String?

    private var templateID: Int? {
        guard let index = ProjectNodeGameplayRemoval.index(chapterID: chapterID, nodeID: nodeID, in: model.draft) else { return nil }
        return model.draft.chapters[index.chapter].nodes[index.node].templateID
    }

    var body: some View {
        if let templateID, templateID > 0 {
            let sites = ProjectEditSharedTemplate.sites(templateID: templateID, in: model.draft)
            CYGroupedSectionCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    if sites.count > 1 {
                        Text("contentGaps.sharedTemplate.usedBy \(sites.count)")
                            .cyText(.bodyMedium)
                            .foregroundStyle(CYDS.Tone.text)
                        ForEach(sites) { site in
                            Text(siteLabel(site))
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                        if copyTemplate != nil && !uncertain {
                            Divider()
                            Button { Task { await copy(templateID) } } label: {
                                actionRow(Text(LocalizedStringKey(busy ? "contentGaps.sharedTemplate.copying" : "contentGaps.sharedTemplate.copy")), detail: nil, link: false)
                            }
                            .buttonStyle(.plain)
                            .disabled(busy || !model.fullEdit)
                            .accessibilityIdentifier("projectEdit.node.sharedTemplate.copy")
                        }
                        Divider()
                    }
                    Button {
                        if sites.count > 1 { asking = true } else { editingTemplateID = templateID }
                    } label: {
                        actionRow(Text("contentGaps.sharedTemplate.edit"),
                                  detail: Text("contentGaps.sharedTemplate.affects \(max(1, sites.count))"), link: true)
                    }
                    .buttonStyle(.plain)
                    .disabled(busy)
                    .accessibilityIdentifier("projectEdit.node.sharedTemplate.edit")
                    if let errorMessage {
                        Label { Text(verbatim: errorMessage) } icon: { Image(systemName: "exclamationmark.circle") }
                            .cyText(.meta)
                            .foregroundStyle(CYColor.dangerText)
                    } else if let errorKey {
                        Label(LocalizedStringKey(errorKey), systemImage: "exclamationmark.circle")
                            .cyText(.meta)
                            .foregroundStyle(CYColor.dangerText)
                    }
                }
            }
            .cyOptionDialog(appLocalized("contentGaps.sharedTemplate.askTitle \(sites.count - 1)", locale: locale),
                            isPresented: $asking, items: choices) { choice in
                switch choice {
                case .copy: Task { await copy(templateID) }
                case .edit: editingTemplateID = templateID
                }
            }
            .navigationDestination(item: $editingTemplateID) { id in
                // Same page the 发布 tab opens for one of my templates (`pages/publish/temp/index?id=`).
                MPReviewedPageScreen(page: "pages/publish/temp/index", query: ["id": String(id)])
            }
        }
    }

    private enum Choice: Hashable { case copy, edit }

    private var choices: [CYOptionSheetItem<Choice>] {
        var out: [CYOptionSheetItem<Choice>] = []
        if copyTemplate != nil && !uncertain {
            out.append(CYOptionSheetItem(id: .copy, title: appLocalized("contentGaps.sharedTemplate.copy", locale: locale)))
        }
        out.append(CYOptionSheetItem(id: .edit, title: appLocalized("contentGaps.sharedTemplate.editAll", locale: locale)))
        return out
    }

    private func siteLabel(_ site: ProjectEditSharedTemplate.Site) -> LocalizedStringKey {
        site.nodeName.isEmpty ? "contentGaps.sharedTemplate.siteUnnamed \(site.chapterIndex + 1)"
                              : "contentGaps.sharedTemplate.site \(site.chapterIndex + 1) \(site.nodeName)"
    }

    private func actionRow(_ title: Text, detail: Text?, link: Bool) -> some View {
        HStack(spacing: CYDS.Space.x2) {
            title
                .cyText(.bodyCompact, weight: .semibold)
                .foregroundStyle(link ? CYDS.Tone.link : CYDS.Tone.text)
            Spacer(minLength: CYDS.Space.x2)
            if let detail {
                detail.cyText(.meta).foregroundStyle(CYDS.Tone.text2)
            }
            Image(systemName: "chevron.right")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text3)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private func copy(_ sourceID: Int) async {
        guard let copyTemplate, !busy, !uncertain else { return }
        busy = true; errorKey = nil; errorMessage = nil
        defer { busy = false }
        do {
            let newID = try await copyTemplate(sourceID, model.draft.owner.rawValue)
            guard let next = ProjectEditSharedTemplate.rebinding(chapterID: chapterID, nodeID: nodeID, from: sourceID, to: newID, in: model.draft) else {
                uncertain = true; errorKey = "contentGaps.sharedTemplate.error.rebind"; return
            }
            model.draft = next
        } catch ProjectEditSharedTemplate.CopyFailure.unconfirmed {
            uncertain = true; errorKey = "contentGaps.sharedTemplate.error.unconfirmed"
        } catch ProjectEditSharedTemplate.CopyFailure.rejected(let message) {
            if let message, !message.isEmpty { errorMessage = message } else { errorKey = "contentGaps.sharedTemplate.error.failed" }
        } catch {
            errorKey = "contentGaps.sharedTemplate.error.source"
        }
    }
}
