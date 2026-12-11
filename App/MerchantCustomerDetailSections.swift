import SwiftUI

/// No fetches or caches: this view exists only inside the current CRM snapshot.
/// Existing guarded tag/note actions are supplied by the owning page.
@MainActor struct MerchantCustomerDetailSections<Actions: View, EditActions: View>: View {
    let detail: MerchantCustomerDetailPresentation
    let access: MerchantBusinessAccess
    let actions: (MerchantBusinessRecord) -> Actions
    /// pp4 12-10 (customer/detail/index.wxml:79-95): the tag / note entry points sit in the 标签与备注 card footer.
    let editActions: EditActions
    @State private var phoneTimeZone = TimeZone.current
    @Environment(\.locale) private var locale

    init(detail: MerchantCustomerDetailPresentation, access: MerchantBusinessAccess,
         @ViewBuilder actions: @escaping (MerchantBusinessRecord) -> Actions,
         @ViewBuilder editActions: () -> EditActions) {
        self.detail = detail; self.access = access; self.actions = actions; self.editActions = editActions()
    }
    var canRead: Bool { access.allows("merchant:crm:read") }
    var paidAmount: String? {
        guard canRead, access.allows("merchant:crm:sensitive:read"),
              let amount = try? MerchantBusinessMoney(detail.customer.fields["paidAmount"]), amount.raw != nil else { return nil }
        return amount.yuanDisplay
    }
    /// Cumulative-paid card state. Missing/null is `.unknown` (never 0); refunds never feed this value.
    enum PaidCardState: Equatable {
        case permissionHidden, unknown, amount(String)
        var isUnrecorded: Bool { self == .unknown }
    }
    var paidCardState: PaidCardState {
        guard canRead, access.allows("merchant:crm:sensitive:read") else { return .permissionHidden }
        if let paidAmount { return .amount(paidAmount) }
        return .unknown
    }

    var body: some View {
        Group {
            if canRead {
                // Source customer/detail order: name and 累计实付 first, then 客户概览, 参与记录, 标签与备注, 跟进与触达.
                // vf 12-11 (detail wxss): identity and 累计实付 sit on the page ground, every other block is a white
                // 32 rpx-radius card; section titles card-title 600; 24 rpx under a title, 40 rpx between groups.
                Section {
                    // MC7-15-4 (customer/detail/index.wxml:23-29): name over the identity line, the avatar (MP d_profile
                    // fallback) trailing. vf 12-11 (wxss `.cd-identity`): 152 rpx tall, 24 rpx gap, name display 56 rpx
                    // 700, identity line 10 rpx under it, avatar 120 rpx.
                    HStack(alignment: .center, spacing: VFM2CD.rpx(24)) {
                        VStack(alignment: .leading, spacing: VFM2CD.rpx(10)) {
                            Text(verbatim: detail.customer.title).cyText(.pageTitle).foregroundStyle(CYColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                            MerchantCustomerIdentityLine(lastInteraction: detail.lastInteractionAt)
                        }
                        Spacer(minLength: VFM2CD.rpx(24))
                        MerchantMPAvatar(url: detail.customer.fields.mbText("avatar").flatMap(URL.init(string:)), size: VFM2CD.rpx(120))
                    }
                    .frame(minHeight: VFM2CD.rpx(152))
                    .listRowBackground(Color.clear)
                    .listRowInsets(VFM2CD.flush)
                    .listRowSeparator(.hidden)
                    // vf 12-11 (wxss `.cd-paid`): caption 600 label over the 48 rpx 700 amount; 无查看权限 drops to 34 rpx
                    // regular in the secondary text colour.
                    VStack(alignment: .leading, spacing: VFM2CD.rpx(12)) {
                        LabeledContent("merchant.business.field.paidAmount") {
                            switch paidCardState {
                            case .amount(let text):
                                Text(verbatim: text).cyText(.pageTitle).foregroundStyle(CYColor.textPrimary)
                                    .monospacedDigit()
                            case .unknown:
                                Text("merchant.customerDetail.paidAmountUnrecorded", tableName: "MerchantReviewAndCustomerDetail")
                                    .cyText(.cardTitle, weight: .regular)
                                    .foregroundStyle(CYColor.textTertiary)
                            case .permissionHidden:
                                Text("merchant.business.sensitiveUnavailable").foregroundStyle(CYColor.textTertiary)
                                    .cyText(.cardTitle, weight: .regular)
                            }
                        }
                        .labeledContentStyle(VFM2CDStackedLabel())
                        .accessibilityIdentifier("merchant.customerDetail.paidAmount")
                        Text("merchant.customerDetail.paidAmountExcludesRefunds", tableName: "MerchantReviewAndCustomerDetail")
                            .cyText(.caption).foregroundStyle(CYColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .listRowBackground(Color.clear)
                    .listRowInsets(VFM2CD.flush)
                    .listRowSeparator(.hidden)
                }.accessibilityIdentifier("merchant.customerDetail.paidCard")
                Section("merchant.customerDetail.identity") {
                    // Source 客户概览 (customer/detail/index.wxml:39-55): three metric tiles 到店次数 · 待核销 · 已退款.
                    // vf 12-11 (wxss `.cd-metrics`): three equal white cards, 16 rpx apart, 24 rpx padding, 156 rpx tall,
                    // number 44 rpx 700 over a caption label, both leading.
                    HStack(alignment: .top, spacing: VFM2CD.rpx(16)) {
                        ForEach(["arrivedCount", "pendingCount", "refundedCount"], id: \.self) { key in
                            VStack(alignment: .leading, spacing: VFM2CD.rpx(8)) {
                                Text(verbatim: detail.customer.fields[key]?.numberText ?? "—")
                                    .cyText(.sheetTitle).monospacedDigit().foregroundStyle(CYColor.textPrimary)
                                Text(LocalizedStringKey("merchant.business.field." + key))
                                    .cyText(.caption).foregroundStyle(CYColor.textTertiary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(VFM2CD.rpx(24))
                            .frame(maxWidth: .infinity, minHeight: VFM2CD.rpx(156), alignment: .topLeading)
                            .background(CYColor.bgSurface, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("merchant.business.field." + key)
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(VFM2CD.flush)
                }
                Section("merchant.customerDetail.participation") {
                    // vf 12-11 (wxss `.cd-record`): one white card per registration, 16 rpx apart — a 76 rpx date block
                    // (day section-title 600 over the month), then the title (body 600) and its status line (caption).
                    VStack(spacing: VFM2CD.rpx(16)) {
                        if detail.participation.isEmpty {
                            // MP cy-empty kind="empty" title="暂无参与记录" (customer/detail/index.wxml:73): art + title, in a
                            // white card (wxss `.cd-records-empty`).
                            VStack(spacing: CYSpacing.xs) {
                                CYEmptyIllustration(kind: .generic, size: 72)
                                Text("merchant.customerDetail.participationEmpty").cyText(.bodyCompact).foregroundStyle(CYColor.textTertiary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, VFM2CD.rpx(24))
                            .background(CYColor.bgSurface, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("merchant.customerDetail.participationEmpty")
                        }
                        ForEach(detail.participation) { group in participationCard(group) }
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(VFM2CD.flush)
                }
                Section("merchant.customerDetail.tagsAndNotes") {
                    // Source 标签与备注 card (customer/detail/index.wxml:77-95): system + shop tag chips, 备注：latest,
                    // 暂无标签与备注 when both are empty, and the 编辑 footer. Tag removal, the note composer and the
                    // 跟进与触达 history live in the 编辑标签与备注 sheet (MerchantCustomerEditorSheet below).
                    // vf 12-11 (wxss `.cd-notecard`): white card, 24/28 rpx padding; chips wrap 12 rpx apart; the note
                    // and the footer each 24 rpx below; 编辑 trails the footer.
                    let hasTags = !detail.systemTags.isEmpty || !detail.merchantTags.isEmpty
                    VStack(alignment: .leading, spacing: 0) {
                        if hasTags {
                            TemplateChipFlow(spacing: VFM2CD.rpx(12)) {
                                ForEach(detail.systemTags) { tag in
                                    VFM2CDTagChip(title: tag.label).accessibilityIdentifier("merchant.customerDetail.systemTag." + tag.id)
                                }
                                ForEach(detail.merchantTags) { tag in
                                    VFM2CDTagChip(title: tag.title).accessibilityIdentifier("pqm.customerDetail.merchantTag." + tag.id)
                                }
                            }
                        }
                        if let note = detail.latestNote {
                            Text("vfm2.customerDetail.note \(note.description ?? "")")
                                .cyText(.caption).foregroundStyle(CYColor.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, hasTags ? VFM2CD.rpx(24) : 0)
                                .accessibilityIdentifier("merchant.customerDetail.latestNote")
                        } else if detail.hasNotes {
                            // MC7-15-6: no developer-voiced 无法确定最新备注… line; the notes themselves are in the history.
                            EmptyView()
                        } else if !hasTags {
                            Text("merchant.customerDetail.tagsAndNotesEmpty").cyText(.caption).foregroundStyle(CYColor.textTertiary)
                        }
                        HStack(spacing: 0) {
                            Spacer(minLength: 0)
                            VStack(alignment: .trailing, spacing: CYSpacing.xs) { editActions }
                        }
                        .padding(.top, VFM2CD.rpx(24))
                    }
                    .padding(.vertical, VFM2CD.rpx(24))
                    .padding(.horizontal, VFM2CD.rpx(28))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CYColor.bgSurface, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                    .listRowBackground(Color.clear)
                    .listRowInsets(VFM2CD.flush)
                }
            } else { Text("merchant.business.denied") }
        }
        .onAppear { phoneTimeZone = .current }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in phoneTimeZone = .current }
    }
    /// vf 12-11 (customer/detail/index.wxml:61-71): one registration as an MP record card.
    private func participationCard(_ group: MerchantCustomerDetailPresentation.Participation) -> some View {
        HStack(alignment: .center, spacing: VFM2CD.rpx(24)) {
            VStack(spacing: VFM2CD.rpx(2)) {
                Text(verbatim: recordDay(group.latest?.occurredAt))
                    .cyText(.sectionTitle).monospacedDigit().foregroundStyle(CYColor.textPrimary)
                Text(verbatim: recordMonth(group.latest?.occurredAt))
                    .cyText(.caption).foregroundStyle(CYColor.textTertiary)
            }
            .frame(width: VFM2CD.rpx(76))
            VStack(alignment: .leading, spacing: VFM2CD.rpx(10)) {
                if let title = group.title { Text(verbatim: title).cyText(.bodyCompact, weight: .semibold).foregroundStyle(CYColor.textPrimary) }
                else { Text("merchant.customerDetail.untitledActivity").cyText(.bodyCompact, weight: .semibold).foregroundStyle(CYColor.textPrimary) }
                if let latest = group.latest {
                    Text(LocalizedStringKey(latest.kind.titleKey)).cyText(.caption).foregroundStyle(CYColor.textTertiary)
                    if latest.kind == .refunded {
                        Text("merchant.customerDetail.refundTimeBoundary").cyText(.caption).foregroundStyle(CYColor.textTertiary)
                    }
                } else {
                    Text("merchant.customerDetail.orderUncertain").cyText(.caption).foregroundStyle(CYColor.textTertiary)
                }
                if group.events.count > 1 || group.latest == nil {
                    DisclosureGroup("merchant.customerDetail.sourceEvents") {
                        ForEach(group.events) { event in eventFacts(event) }
                    }.frame(minHeight: 44)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, VFM2CD.rpx(24))
        .padding(.horizontal, VFM2CD.rpx(28))
        .frame(maxWidth: .infinity, minHeight: VFM2CD.rpx(156), alignment: .leading)
        .background(CYColor.bgSurface, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("merchant.customerDetail.participation." + group.id)
    }
    /// MP `String(day).padStart(2, '0')` or `--`, in the device time zone like the rest of this page.
    private func recordDay(_ date: Date?) -> String {
        guard let date else { return "--" }
        return LocaleDisplay.date(date, zhPattern: "dd", template: "dd", locale: locale, timeZone: phoneTimeZone)
    }
    /// MP `${month}月` (zh `12月`, en `Dec`), empty without a time.
    private func recordMonth(_ date: Date?) -> String {
        guard let date else { return "" }
        return LocaleDisplay.date(date, zhPattern: "MMM", template: "MMM", locale: locale, timeZone: phoneTimeZone)
    }
    private func eventFacts(_ event: MerchantCustomerDetailPresentation.Event) -> some View {
        MerchantCustomerEventFacts(event: event, phoneTimeZone: phoneTimeZone)
    }
}

/// One history / participation fact block: kind, description, time, refund boundary and the corrected note.
@MainActor struct MerchantCustomerEventFacts: View {
    let event: MerchantCustomerDetailPresentation.Event
    let phoneTimeZone: TimeZone
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.s1_5) {
            Text(LocalizedStringKey(event.kind.titleKey)).cyText(.body)
            if let description = event.description { Text(verbatim: description).cyText(.body) }
            LabeledContent("merchant.customerDetail.recordTime") { MerchantCustomerEventTime(date: event.occurredAt, phoneTimeZone: phoneTimeZone) }
            if event.kind == .refunded {
                Text("merchant.customerDetail.refundTimeBoundary").cyText(.meta).foregroundStyle(CYColor.textSecondary)
            }
            if let corrects = event.record.fields["correctsNoteId"]?.integer, corrects > 0 {
                LabeledContent("merchant.business.field.correctsNoteId", value: "#\(corrects)")
            }
        }.accessibilityElement(children: .combine)
    }
}

@MainActor struct MerchantCustomerEventTime: View {
    let date: Date?
    let phoneTimeZone: TimeZone
    var body: some View {
        if let date {
            Text(verbatim: MerchantCustomerDetailTime.display(date, phoneTimeZone: phoneTimeZone))
                .cyText(.meta).monospacedDigit().foregroundStyle(CYColor.textSecondary)
        } else { Text("merchant.customerDetail.timeUnknown").cyText(.meta).foregroundStyle(CYColor.textSecondary) }
    }
}

/// pq-merchant 12-10 (customer/detail/index.wxml:100-152): the MP 编辑标签与备注 half sheet, top to bottom —
/// 客户标签 (shop tags, each with its remove action, then 添加标签), 客户备注 (the note composer entry and saved
/// drafts), and 跟进与触达 (notes and outreach records with 更正 / 隐藏), shown only when there is history.
/// Detented half sheet with the grabber (MP cy-sheet handle), no close button. Every write still goes through the page's reviewed editor / confirmation flow; the page closes this sheet first.
@MainActor struct MerchantCustomerEditorSheet<Actions: View, TagActions: View, NoteActions: View>: View {
    let detail: MerchantCustomerDetailPresentation
    let actions: (MerchantBusinessRecord) -> Actions
    let tagActions: TagActions
    let noteActions: NoteActions
    @State private var phoneTimeZone = TimeZone.current

    init(detail: MerchantCustomerDetailPresentation,
         @ViewBuilder actions: @escaping (MerchantBusinessRecord) -> Actions,
         @ViewBuilder tagActions: () -> TagActions,
         @ViewBuilder noteActions: () -> NoteActions) {
        self.detail = detail; self.actions = actions
        self.tagActions = tagActions(); self.noteActions = noteActions()
    }

    var body: some View {
        NavigationStack {
            List {
                tagsSection
                notesSection
                if !detail.history.isEmpty { historySection }
            }
            .navigationTitle(Text("pqm.customerDetail.editorTitle"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .accessibilityIdentifier("pqm.customerDetail.editor")
        .onAppear { phoneTimeZone = .current }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in phoneTimeZone = .current }
    }

    private var tagsSection: some View {
        Section("pqm.customerDetail.tagsLabel") {
            if detail.merchantTags.isEmpty {
                Text("pqm.customerDetail.noShopTags").foregroundStyle(CYColor.textTertiary)
            }
            ForEach(detail.merchantTags) { tag in
                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: tag.title)
                    actions(tag)
                }.accessibilityIdentifier("merchant.business.row.tag." + tag.id)
            }
            tagActions
        }
    }

    private var notesSection: some View {
        Section("pqm.customerDetail.notesLabel") {
            noteActions
        }
    }

    private var historySection: some View {
        Section("merchant.customerDetail.history") {
            ForEach(detail.history) { event in
                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: event.record.title).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                    MerchantCustomerEventFacts(event: event, phoneTimeZone: phoneTimeZone)
                    actions(event.record)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("merchant.business.row.timeline." + event.record.id)
            }
        }
    }
}

extension MerchantCustomerDetailSections where EditActions == EmptyView {
    init(detail: MerchantCustomerDetailPresentation, access: MerchantBusinessAccess,
         @ViewBuilder actions: @escaping (MerchantBusinessRecord) -> Actions) {
        self.init(detail: detail, access: access, actions: actions) { EmptyView() }
    }
}

/// vf 12-11: mini-program literals for this page (pages/merchant/customer/detail/index.wxss), rpx at a 390 pt width.
private enum VFM2CD {
    static func rpx(_ value: CGFloat) -> CGFloat { value * 390 / 750 }
    /// Rows that draw their own MP card (or sit on the page ground) run edge to edge of the list column.
    static let flush = EdgeInsets()
}

/// vf 12-11 (wxss `.cd-paid`): the label stacked over its value, as the MP 累计实付 block.
private struct VFM2CDStackedLabel: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: VFM2CD.rpx(12)) {
            configuration.label
                .cyText(.caption, weight: .semibold)
                .foregroundStyle(CYColor.textTertiary)
            configuration.content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// vf 12-11 (wxss `.cd-chip`): 10/18 rpx padding, radius-sm, `--cy-bg-card-2` fill, caption in the secondary text colour.
private struct VFM2CDTagChip: View {
    let title: String
    var body: some View {
        Text(verbatim: title)
            .cyText(.caption)
            .foregroundStyle(CYColor.textTertiary)
            .padding(.vertical, VFM2CD.rpx(10))
            .padding(.horizontal, VFM2CD.rpx(18))
            .background(CYColor.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
    }
}
