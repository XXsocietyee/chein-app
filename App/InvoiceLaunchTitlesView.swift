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
        // MP invoice-titles (pages/address list): flat rows on the page colour, no card; the footer bar holds 新增发票抬头.
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                InvoiceLaunchStateSection(model: model, sessionTitle: "u9cde.invoice.login.titles", onSignIn: onSignIn, loadFailedKey: "titlesLoadFailed", skeletonCount: 3)
                if facts.readOnly, let key = facts.readOnlyKey {
                    InvoiceVFInlineNotice(title: invoiceText(key))
                        .accessibilityIdentifier(facts.readOnlyIdentifier ?? "invoice.titlesReadOnly")
                        .padding(.bottom, CYDS.Space.x2)
                }
                // K50 (MP invoice-titles wxml:13): the unconfirmed-save warning sits above the loading / error / empty states.
                // R7-MEM-14-1: the shared state section already states an unresolved save with its 查询结果 row.
                if facts.showsPendingSave, !model.unresolved {
                    // Source 上次保存结果未确认 · 确认前请勿修改抬头. Request numbers are never shown or spoken (FIN-14-2).
                    // MP index.wxss:8: the cy-inline-error banner, 16rpx above the list.
                    InvoiceVFInlineNotice(title: invoiceText("titleSave.unknown"), sub: invoiceText("titleSave.unknown.sub"))
                        .accessibilityIdentifier("invoice.titles.unknown")
                        .padding(.bottom, CYDS.Space.x2)
                }
                if facts.phase == .empty, model.overview != nil {
                    CYEmptyState(systemImage: "tray", "noTitles", tableName: "InvoiceLaunchUI")
                        .padding(.top, CYDS.Space.x6)
                }
                // One row per title: name + 单位/个人 · 部分税号 · 默认, tap to edit, delete as a labelled trailing action (FIN-14-3).
                ForEach(facts.rows, id: \.id) { title in
                    titleRow(title)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.bottom, CYDS.Space.x3)
        }
        // MP page: the flat --cy-color-bg-page, no ambient glow.
        .background(CYDS.Tone.bg.ignoresSafeArea())
        // Source cy-footer-bar with one primary 新增发票抬头 (FIN-14-5): solid page-colour bar, 24rpx / page-x padding.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // MP keeps 新增发票抬头 visible once loaded and only disables it while a save is pending or writing.
            if facts.showsAdd {
                Button { adding = true } label: {
                    Text("addTitleLong", tableName: "InvoiceLaunchUI").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary))
                .disabled(!facts.canAdd)
                .accessibilityIdentifier("invoice.title.add")
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x3)
                .background(CYDS.Tone.bg.ignoresSafeArea(edges: .bottom))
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
        // MP index.wxss:10: top-aligned, 16rpx gaps, 24rpx above, 16rpx under, 1rpx --cy-border-line rule below.
        HStack(alignment: .top, spacing: CYDS.Space.x2) {
            titleLabel(title, name: name)
            editControl(title, source: source, name: name)
            if title.canDelete {
                Button { deleteID = title.id } label: {
                    MPAsset.FeatureIcon.subpackageMemberImagesDClose
                        .resizable().scaledToFit()
                        // MP index.wxss:16 48rpx close image in the 88rpx box.
                        .frame(width: MemberVF.rpx(48), height: MemberVF.rpx(48))
                        .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: actionLabel("delete", name: name)))
                .accessibilityIdentifier("invoice.title.delete.\(title.id)")
            }
        }
        .padding(.top, CYDS.Space.x3)
        .padding(.bottom, CYDS.Space.x2)
        .overlay(alignment: .bottom) {
            Rectangle().fill(MemberVF.rgba(255, 255, 255, 0.16)).frame(height: MemberVF.rpx(1))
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
                // MP index.wxss:17 .dz_li_edit: 88rpx box, 24rpx --cy-text-body, underlined.
                invoiceText("edit")
                    .underline()
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: label))
            .accessibilityIdentifier("invoice.title.edit.\(title.id)")
        } else {
            // MP index.wxss:18 .is-disabled opacity .5.
            invoiceText("edit")
                .underline()
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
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
        // MP index.wxss:11-14: 8rpx top padding; name 28rpx 700 --cy-text-body, line 24rpx regular tertiary 8rpx
        // under it, 12rpx under the block.
        return VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Text(verbatim: name)
                .cyText(.bodyCompact, weight: .bold)
                .foregroundStyle(CYDS.Tone.text2)
            if !line.isEmpty {
                Text(verbatim: line)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text3)
            }
        }
        .padding(.top, CYDS.Space.x1)
        .padding(.bottom, MemberVF.rpx(12))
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

/// MP components/cy/inline-error (kind data): info-soft fill, radius 24rpx, 16rpx / 24rpx padding, 88rpx minimum
/// height, 24rpx gaps; a 36rpx info glyph in a 48rpx box, 28rpx 600 primary title, 22rpx secondary sub, then the action.
struct InvoiceVFInlineNotice<Action: View>: View {
    let title: Text
    var sub: Text? = nil
    let action: Action

    init(title: Text, sub: Text? = nil, @ViewBuilder action: () -> Action) {
        self.title = title
        self.sub = sub
        self.action = action()
    }

    var body: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x3) {
            Image(systemName: "info.circle")
                .font(.body.weight(.semibold))
                .foregroundStyle(CYDS.Tone.info)
                .frame(minWidth: MemberVF.rpx(48), minHeight: MemberVF.rpx(48))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                title
                    .cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let sub {
                    sub
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            action
        }
        .padding(.vertical, CYDS.Space.x2)
        .padding(.horizontal, CYDS.Space.x3)
        .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
        .background(CYDS.Tone.info.opacity(0.14), in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .accessibilityElement(children: .contain)
    }
}

extension InvoiceVFInlineNotice where Action == EmptyView {
    init(title: Text, sub: Text? = nil) {
        self.init(title: title, sub: sub) { EmptyView() }
    }
}

/// MP `.inline-error__action`: a borderless 88rpx-tall pill label, 24rpx 600 primary text, at least 144rpx wide.
func invoiceVFNoticeAction(_ label: Text) -> some View {
    label
        .cyText(.label, weight: .semibold)
        .foregroundStyle(CYDS.Tone.text)
        .padding(.horizontal, CYDS.Space.x3)
        .frame(minWidth: MemberVF.rpx(144), minHeight: CYDS.Size.touch)
        .contentShape(Capsule())
}
