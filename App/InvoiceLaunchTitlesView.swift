import SwiftUI

@MainActor struct InvoiceLaunchTitlesView: View {
    @ObservedObject var model: InvoiceLaunchPresentation
    var onSignIn: (() -> Void)? = nil
    @Environment(\.locale) private var locale
    @State private var deleteID: Int64?
    @State private var adding = false
    @State private var toast: String?
    private var titleFacts: InvoiceLaunchTitlesPage.Facts {
        InvoiceLaunchTitlesPage.facts(.init(
            signedIn: model.issue != "session",
            unavailable: model.issue == "unavailable",
            loading: model.busy && model.overview == nil,
            failed: model.issue != nil && model.overview == nil,
            pendingSave: model.unresolved,
            pendingRequestKnown: model.overview?.pending?.titleRequestID != nil,
            writing: model.busy,
            allowsSave: model.allows(.saveTitle),
            allowsDelete: model.allows(.deleteTitle),
            titles: model.overview?.titles))
    }
    var body: some View {
        let facts = titleFacts
        // Liquid Dark: one canvas, the state cards and one grouped card of titles; no inset-grouped list chrome.
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x6) {
                InvoiceLaunchStateSection(model: model, sessionTitle: "u9cde.invoice.login.titles", onSignIn: onSignIn, loadFailedKey: "titlesLoadFailed", skeletonCount: 3)
                if facts.readOnly, let key = facts.readOnlyKey {
                    CYGroupedCard { invoiceText(key).foregroundStyle(.secondary) }
                        .accessibilityIdentifier(facts.readOnlyIdentifier ?? "invoice.titlesReadOnly")
                }
                // K50 (MP invoice-titles wxml:13): the unconfirmed-save warning sits above the loading / error / empty states.
                // R7-MEM-14-1: the shared state section already states an unresolved save with its 查询结果 row.
                if facts.showsPendingSave, !model.unresolved {
                    // Source 上次保存结果未确认 · 确认前请勿修改抬头. Request numbers are never shown or spoken (FIN-14-2).
                    CYGroupedCard {
                        VStack(alignment: .leading) {
                            invoiceText("titleSave.unknown").font(.body.weight(.medium))
                            invoiceText("titleSave.unknown.sub").font(.subheadline).foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                        .accessibilityIdentifier("invoice.titles.unknown")
                }
                if facts.phase == .empty, model.overview != nil {
                    CYEmptyState(systemImage: "tray", "noTitles", tableName: "InvoiceLaunchUI")
                }
                if !facts.rows.isEmpty {
                    // One row per title: name + 单位/个人 · 部分税号 · 默认, tap to edit, delete as a labelled trailing action (FIN-14-3).
                    CYGroupedCard {
                        ForEach(facts.rows, id: \.id) { title in
                            titleRow(title)
                        }
                    }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x3)
        }
        .cyLiquidCanvas()
        // Source footer primary 新增发票抬头 (FIN-14-5).
        .cyBottomCTA {
            // MP keeps 新增发票抬头 visible once loaded and only disables it while a save is pending or writing.
            if facts.showsAdd {
                Button { adding = true } label: {
                    Text("addTitleLong", tableName: "InvoiceLaunchUI").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary))
                .disabled(!facts.canAdd)
                .accessibilityIdentifier("invoice.title.add")
            }
        }
        .navigationDestination(isPresented: $adding) { InvoiceLaunchTitleEditor(model: model, title: nil, onSignIn: onSignIn) }
        .cyPageTitle(verbatim: invoiceString("titles"))
        .task { await model.refresh() }.refreshable { await model.refresh() }
        .cySheet(isPresented: Binding(
            get: { deleteID != nil }, set: { if !$0 { deleteID = nil } })) {
            MemberInvoiceTitleDeleteConfirmSheet {
                if let id = deleteID { Task { _ = await model.delete(id) } }
                deleteID = nil
            }
        }
        // A refused or unconfirmed delete keeps the list (source toast 删除未完成 / 删除结果未确认，请刷新查看, FIN-14-1).
        .onChange(of: model.writeNotice) { _, notice in
            guard let notice, notice.action == .deleteTitle else { return }
            toast = invoiceString(notice.kind == .unknown ? "toast.deleteUnknown" : "write.delete.failed")
        }
        .cyToast(verbatimMessage: $toast, tone: .warning)
        .cyPushedChrome(domain: .player)
        .cyDomainScreen(.player)
    }

    @ViewBuilder private func titleRow(_ title: InvoiceLaunchTitlesPage.Row) -> some View {
        let source = model.overview?.titles.first(where: { $0.id == title.id })
        let name = title.titleName.isEmpty ? InvoiceLaunchTitlesPage.unknownDisplay : title.titleName
        // Source dz_li: name + line, then underlined 编辑 and the d_close image.
        HStack(alignment: .center, spacing: CYDS.Space.x2) {
            titleLabel(title, name: name)
            editControl(title, source: source, name: name)
            if title.canDelete {
                Button { deleteID = title.id } label: {
                    MPAsset.FeatureIcon.subpackageMemberImagesDClose
                        .resizable().scaledToFit()
                        .frame(width: 24, height: 24)
                        .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: actionLabel("delete", name: name)))
                .accessibilityIdentifier("invoice.title.delete.\(title.id)")
            }
        }
    }

    /// Source `编辑{{titleName}}` with no space in Chinese; English keeps a space so it reads "Edit Acme Ltd".
    private func actionLabel(_ key: String, name: String) -> String {
        let verb = invoiceString(key)
        return locale.pick(verb + name, verb + " " + name)
    }

    @ViewBuilder private func editControl(_ title: InvoiceLaunchTitlesPage.Row, source: InvoiceLaunchTitle?, name: String) -> some View {
        let label = actionLabel("edit", name: name)
        if title.canEdit, let source {
            NavigationLink { InvoiceLaunchTitleEditor(model: model, title: source, onSignIn: onSignIn) } label: {
                invoiceText("edit")
                    .underline()
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: label))
            .accessibilityIdentifier("invoice.title.edit.\(title.id)")
        } else {
            invoiceText("edit")
                .underline()
                .foregroundStyle(.secondary)
                .opacity(0.5)
                .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                .accessibilityLabel(Text(verbatim: label))
                .accessibilityIdentifier("invoice.title.edit.\(title.id)")
        }
    }

    private func titleLabel(_ title: InvoiceLaunchTitlesPage.Row, name: String) -> some View {
        let type = title.typeKey == InvoiceLaunchTitlesPage.unknownDisplay ? "" : invoiceString(title.typeKey)
        let line = [type, title.taxText ?? "", title.showsDefault ? invoiceString("defaultShort") : ""]
            .filter { !$0.isEmpty }.joined(separator: " · ")
        return VStack(alignment: .leading) {
            Text(verbatim: name).foregroundStyle(.primary)
            if !line.isEmpty {
                Text(verbatim: line).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// `invoice-title-edit/index?id=` (MP index.js:45-51): reads the saved titles, then edits the matching one.
/// Until the titles arrive, or when the id is not one of them, the title list stays on screen so a save
/// never creates a duplicate title.
@MainActor struct InvoiceLaunchTitleEditLink: View {
    @ObservedObject var model: InvoiceLaunchPresentation
    let titleID: Int64
    var onSignIn: (() -> Void)? = nil
    var body: some View {
        if let title = model.overview?.titles.first(where: { $0.id == titleID }) {
            InvoiceLaunchTitleEditor(model: model, title: title, onSignIn: onSignIn).id(title.id)
        } else {
            InvoiceLaunchTitlesView(model: model, onSignIn: onSignIn)
        }
    }
}
