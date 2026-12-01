import SwiftUI

@MainActor struct InvoiceLaunchTitlesView: View {
    @ObservedObject var model: InvoiceLaunchPresentation
    var onSignIn: (() -> Void)? = nil
    @State private var deleteID: Int64?
    @State private var adding = false
    @State private var toast: String?
    /// Bumped once per confirmed delete, for the success haptic.
    @State private var deletedCount = 0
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
        List {
            InvoiceLaunchStateSection(model: model, sessionTitle: "u9cde.invoice.login.titles", onSignIn: onSignIn, loadFailedKey: "titlesLoadFailed")
            if facts.readOnly, let key = facts.readOnlyKey {
                Section { invoiceText(key).foregroundStyle(.secondary) }
                    .accessibilityIdentifier(facts.readOnlyIdentifier ?? "invoice.titlesReadOnly")
            }
            // K50 (MP invoice-titles wxml:13): the unconfirmed-save warning sits above the loading / error / empty states.
            // R7-MEM-14-1: the shared state section already states an unresolved save with its 查询结果 row.
            if facts.showsPendingSave, !model.unresolved {
                // Source 上次保存结果未确认 · 确认前请勿修改抬头. Request numbers are never shown or spoken (FIN-14-2).
                Section {
                    VStack(alignment: .leading) {
                        invoiceText("titleSave.unknown").font(.body.weight(.medium))
                        invoiceText("titleSave.unknown.sub").font(.subheadline).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                    .accessibilityIdentifier("invoice.titles.unknown")
            }
            if facts.phase == .empty, model.overview != nil {
                ContentUnavailableView {
                    Label { Text("noTitles", tableName: "InvoiceLaunchUI") } icon: { Image(systemName: "tray") }
                }
                .listRowBackground(Color.clear)
            }
            if !facts.rows.isEmpty {
                // One row per title: name + 单位/个人 · 部分税号 · 默认, tap to edit, delete as a labelled trailing action (FIN-14-3).
                Section {
                    ForEach(facts.rows, id: \.id) { title in
                        titleRow(title)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        // Source footer primary 新增发票抬头 (FIN-14-5).
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // MP keeps 新增发票抬头 visible once loaded and only disables it while a save is pending or writing.
            if facts.showsAdd {
                VStack(spacing: 0) {
                    Divider()
                    Button { adding = true } label: {
                        Text("addTitleLong", tableName: "InvoiceLaunchUI").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(!facts.canAdd)
                    .accessibilityIdentifier("invoice.title.add")
                    .padding()
                }
                .background(.bar)
            }
        }
        .navigationDestination(isPresented: $adding) { InvoiceLaunchTitleEditor(model: model, title: nil) }
        .cyPageTitle(verbatim: invoiceString("titles"))
        .task { await model.refresh() }.refreshable { await model.refresh() }
        .cySheet(isPresented: Binding(
            get: { deleteID != nil }, set: { if !$0 { deleteID = nil } })) {
            MemberInvoiceTitleDeleteConfirmSheet {
                if let id = deleteID { Task { if await model.delete(id) { deletedCount += 1 } } }
                deleteID = nil
            }
        }
        // A refused or unconfirmed delete keeps the list (source toast 删除未完成 / 删除结果未确认，请刷新查看, FIN-14-1).
        .onChange(of: model.writeNotice) { _, notice in
            guard let notice, notice.action == .deleteTitle else { return }
            toast = invoiceString(notice.kind == .unknown ? "toast.deleteUnknown" : "write.delete.failed")
        }
        .cyToast(verbatimMessage: $toast, tone: .warning)
        .cyHaptic(.success, trigger: deletedCount)
        .cyHaptic(.warning, trigger: model.writeNotice, where: CYHapticTransition.isSet)
        .cyPushedChrome(domain: .player)
        .cyDomainScreen(.player)
    }

    @ViewBuilder private func titleRow(_ title: InvoiceLaunchTitlesPage.Row) -> some View {
        let source = model.overview?.titles.first(where: { $0.id == title.id })
        let name = title.titleName.isEmpty ? InvoiceLaunchTitlesPage.unknownDisplay : title.titleName
        HStack {
            if title.canEdit, let source {
                NavigationLink { InvoiceLaunchTitleEditor(model: model, title: source) } label: { titleLabel(title, name: name) }
                    .accessibilityIdentifier("invoice.title.edit.\(title.id)")
            } else {
                titleLabel(title, name: name)
            }
            if title.canDelete {
                Button { deleteID = title.id } label: {
                    Image(systemName: "trash").foregroundStyle(.red)
                        .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                // a11y-dt r3: a space between the verb and the title, so English reads "Delete Acme Ltd", not "DeleteAcme Ltd".
                .accessibilityLabel(Text(verbatim: invoiceString("delete") + " " + name))
                .accessibilityIdentifier("invoice.title.delete.\(title.id)")
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if title.canDelete {
                Button(role: .destructive) { deleteID = title.id } label: { invoiceText("delete") }
            }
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
