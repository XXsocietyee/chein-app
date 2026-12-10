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
                Section {
                    // MC7-15-4 (customer/detail/index.wxml:23-29): name over the identity line, the avatar (MP d_profile
                    // fallback) trailing.
                    HStack(alignment: .center, spacing: CYSpacing.sm) {
                        VStack(alignment: .leading, spacing: CYSpacing.xs) {
                            Text(verbatim: detail.customer.title).cyText(.sheetTitle).foregroundStyle(CYColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                            MerchantCustomerIdentityLine(lastInteraction: detail.lastInteractionAt)
                        }
                        Spacer(minLength: CYSpacing.sm)
                        MerchantMPAvatar(url: detail.customer.fields.mbText("avatar").flatMap(URL.init(string:)), size: 60)
                    }
                    LabeledContent("merchant.business.field.paidAmount") {
                        switch paidCardState {
                        case .amount(let text):
                            Text(verbatim: text).cyText(.dataXL).foregroundStyle(CYColor.textPrimary)
                                .monospacedDigit()
                        case .unknown:
                            Text("merchant.customerDetail.paidAmountUnrecorded", tableName: "MerchantReviewAndCustomerDetail")
                                .cyText(.meta)
                                .foregroundStyle(CYColor.textSecondary)
                        case .permissionHidden:
                            Text("merchant.business.sensitiveUnavailable").foregroundStyle(CYColor.textTertiary)
                                .cyText(.meta)
                        }
                    }.accessibilityIdentifier("merchant.customerDetail.paidAmount")
                    Text("merchant.customerDetail.paidAmountExcludesRefunds", tableName: "MerchantReviewAndCustomerDetail")
                        .cyText(.meta).foregroundStyle(CYColor.textSecondary)
                }.accessibilityIdentifier("merchant.customerDetail.paidCard")
                Section("merchant.customerDetail.identity") {
                    // Source 客户概览 (customer/detail/index.wxml:39-55): three metric tiles 到店次数 · 待核销 · 已退款.
                    HStack(alignment: .top, spacing: CYSpacing.sm) {
                        ForEach(["arrivedCount", "pendingCount", "refundedCount"], id: \.self) { key in
                            VStack(spacing: CYSpacing.xs) {
                                Text(verbatim: detail.customer.fields[key]?.numberText ?? "—")
                                    .cyText(.dataXL).monospacedDigit().foregroundStyle(CYColor.textPrimary)
                                Text(LocalizedStringKey("merchant.business.field." + key))
                                    .cyText(.meta).foregroundStyle(CYColor.textSecondary)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity)
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("merchant.business.field." + key)
                        }
                    }
                    .padding(.vertical, CYSpacing.xs)
                }
                Section("merchant.customerDetail.participation") {
                    if detail.participation.isEmpty {
                        // MP cy-empty kind="empty" title="暂无参与记录" (customer/detail/index.wxml:73): art + title.
                        VStack(spacing: CYSpacing.xs) {
                            CYEmptyIllustration(kind: .generic, size: 72)
                            Text("merchant.customerDetail.participationEmpty").foregroundStyle(CYColor.textTertiary)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("merchant.customerDetail.participationEmpty")
                    }
                    ForEach(detail.participation) { group in
                        VStack(alignment: .leading, spacing: 8) {
                            if let title = group.title { Text(verbatim: title).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary) }
                            else { Text("merchant.customerDetail.untitledActivity").cyText(.cardTitle).foregroundStyle(CYColor.textPrimary) }
                            if let latest = group.latest {
                                Text(LocalizedStringKey(latest.kind.titleKey))
                                LabeledContent("merchant.customerDetail.recordTime") { MerchantCustomerEventTime(date: latest.occurredAt, phoneTimeZone: phoneTimeZone) }
                                if latest.kind == .refunded {
                                    Text("merchant.customerDetail.refundTimeBoundary").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                                }
                            } else {
                                Text("merchant.customerDetail.orderUncertain").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                            }
                            if group.events.count > 1 || group.latest == nil {
                                DisclosureGroup("merchant.customerDetail.sourceEvents") {
                                    ForEach(group.events) { event in eventFacts(event) }
                                }.frame(minHeight: 44)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("merchant.customerDetail.participation." + group.id)
                    }
                }
                Section("merchant.customerDetail.tagsAndNotes") {
                    // Source 标签与备注 card (customer/detail/index.wxml:77-95): system + shop tag chips, 备注：latest,
                    // 暂无标签与备注 when both are empty, and the 编辑 footer. Tag removal, the note composer and the
                    // 跟进与触达 history live in the 编辑标签与备注 sheet (MerchantCustomerEditorSheet below).
                    if !detail.systemTags.isEmpty || !detail.merchantTags.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: CYSpacing.xs) {
                                ForEach(detail.systemTags) { tag in
                                    CYStatusChip(verbatim: tag.label, tone: .neutral).accessibilityIdentifier("merchant.customerDetail.systemTag." + tag.id)
                                }
                                ForEach(detail.merchantTags) { tag in
                                    CYStatusChip(verbatim: tag.title, tone: .neutral).accessibilityIdentifier("pqm.customerDetail.merchantTag." + tag.id)
                                }
                            }
                            .padding(.vertical, CYSpacing.xs)
                        }
                    }
                    if let note = detail.latestNote {
                        LabeledContent("merchant.customerDetail.latestNote") {
                            Text(verbatim: note.description ?? "").fixedSize(horizontal: false, vertical: true)
                        }.accessibilityIdentifier("merchant.customerDetail.latestNote")
                    } else if detail.hasNotes {
                        // MC7-15-6: no developer-voiced 无法确定最新备注… line; the notes themselves are in the history.
                        EmptyView()
                    } else if detail.systemTags.isEmpty && detail.merchantTags.isEmpty {
                        Text("merchant.customerDetail.tagsAndNotesEmpty").foregroundStyle(CYColor.textTertiary)
                    }
                    editActions
                }
            } else { Text("merchant.business.denied") }
        }
        .onAppear { phoneTimeZone = .current }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in phoneTimeZone = .current }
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
