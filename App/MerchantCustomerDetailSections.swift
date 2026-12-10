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
                                LabeledContent("merchant.customerDetail.recordTime") { timestamp(latest.occurredAt) }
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
                    ForEach(detail.systemTags) { tag in
                        // Source cd-chip: system tags read as chips in the 标签与备注 card.
                        CYStatusChip(verbatim: tag.label, tone: .neutral).accessibilityIdentifier("merchant.customerDetail.systemTag." + tag.id)
                    }
                    ForEach(detail.merchantTags) { tag in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(verbatim: tag.title)
                            actions(tag)
                        }.accessibilityIdentifier("merchant.business.row.tag." + tag.id)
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
                Section("merchant.customerDetail.history") {
                    if detail.history.isEmpty {
                        Text("merchant.customerDetail.historyEmpty").foregroundStyle(CYColor.textTertiary)
                    }
                    ForEach(detail.history) { event in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(verbatim: event.record.title).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                            eventFacts(event)
                            actions(event.record)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("merchant.business.row.timeline." + event.record.id)
                    }
                }
            } else { Text("merchant.business.denied") }
        }
        .onAppear { phoneTimeZone = .current }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in phoneTimeZone = .current }
    }
    @ViewBuilder private func timestamp(_ date: Date?) -> some View {
        if let date {
            Text(verbatim: MerchantCustomerDetailTime.display(date, phoneTimeZone: phoneTimeZone))
                .cyText(.meta).monospacedDigit().foregroundStyle(CYColor.textSecondary)
        } else { Text("merchant.customerDetail.timeUnknown").cyText(.meta).foregroundStyle(CYColor.textSecondary) }
    }
    private func eventFacts(_ event: MerchantCustomerDetailPresentation.Event) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.s1_5) {
            Text(LocalizedStringKey(event.kind.titleKey)).cyText(.body)
            if let description = event.description { Text(verbatim: description).cyText(.body) }
            LabeledContent("merchant.customerDetail.recordTime") { timestamp(event.occurredAt) }
            if event.kind == .refunded {
                Text("merchant.customerDetail.refundTimeBoundary").cyText(.meta).foregroundStyle(CYColor.textSecondary)
            }
            if let corrects = event.record.fields["correctsNoteId"]?.integer, corrects > 0 {
                LabeledContent("merchant.business.field.correctsNoteId", value: "#\(corrects)")
            }
        }.accessibilityElement(children: .combine)
    }
}

extension MerchantCustomerDetailSections where EditActions == EmptyView {
    init(detail: MerchantCustomerDetailPresentation, access: MerchantBusinessAccess,
         @ViewBuilder actions: @escaping (MerchantBusinessRecord) -> Actions) {
        self.init(detail: detail, access: access, actions: actions) { EmptyView() }
    }
}
