import SwiftUI

// pq-last 12-10 (MP pages/merchant/customer/index.wxml:39-52 + 132-178): the mini-program keeps the export status strip
// on the customer list (under search / batch bar) and, inside the 筛选客户 sheet, 我的分群 at the top (tap = apply) and
// 存为分群 in the footer. Native had both only on the engagement workspace. These views mirror them on the list page
// with the same engagement reader, coordinator and reviewed commands the workspace uses (the workspace keeps its rows):
// - the strip reads the latest export ticket and polls while it runs; 下载并打开 opens the workspace for the applied
//   filter, where the reviewed download + save flow lives (a device file write is never started from the strip);
// - 我的分群 applies a saved filter to the list draft; 存为分群 opens the reviewed segment composer for the current filter.

/// What the customer list hands the engagement tools, and how results come back.
struct MerchantCustomerListToolsRequest {
    /// The list's current draft filter (存为分群 saves exactly this).
    var filter: MerchantCRMFilter = .init()
    /// MP 存为分群 is enabled only while a condition is set.
    var hasFilter = false
    /// 我的分群 tap: the list applies the saved filter.
    var applySegment: (MerchantCRMFilter) -> Void = { _ in }
    /// 下载并打开 / 重新下载: the engagement workspace for the applied filter; nil hides the button.
    var openWorkspace: (() -> Void)? = nil
}

/// The engagement reader the merchant workbench already hands the customer workspace.
struct MerchantCustomerListEngagementSource {
    let reader: any MerchantEngagementReading
    let exports: any MerchantExportRecoveryStoring
}

private struct MerchantCustomerListEngagementKey: EnvironmentKey {
    static let defaultValue: MerchantCustomerListEngagementSource? = nil
}
extension EnvironmentValues {
    /// Set by the merchant workbench next to `merchantCustomerQueryDestination`; nil without an engagement reader.
    var merchantCustomerListEngagement: MerchantCustomerListEngagementSource? {
        get { self[MerchantCustomerListEngagementKey.self] }
        set { self[MerchantCustomerListEngagementKey.self] = newValue }
    }
}

/// One engagement model per customer list page, shared by the export strip and the filter sheet's 我的分群 / 存为分群
/// (the page owns the load, so a strip that renders nothing still has data).
@MainActor final class MerchantCustomerListToolsHolder: ObservableObject {
    @Published private(set) var model: MerchantEngagementViewModel?
    private var readerID: ObjectIdentifier?

    func configure(_ source: MerchantCustomerListEngagementSource?, journal: any MerchantBusinessIntentStore) {
        guard let source else { model = nil; readerID = nil; return }
        let id = ObjectIdentifier(source.reader)
        guard id != readerID else { return }
        readerID = id
        model = MerchantEngagementViewModel(reader: source.reader, journal: journal, exports: source.exports)
    }
}

@MainActor struct MerchantCustomerListToolsView: View {
    /// exportStrip: under search / batch bar. segments: top of the filter sheet. saveSegment: by its apply button.
    enum Slot { case exportStrip, segments, saveSegment }
    let slot: Slot
    let request: MerchantCustomerListToolsRequest
    @ObservedObject var model: MerchantEngagementViewModel
    @State private var editor: MerchantEngagementEditorContext?
    @State private var pending: MerchantEngagementCommand?
    @Environment(\.locale) private var locale

    private var reader: any MerchantEngagementReading { model.reader }
    private var state: MerchantEngagementCoordinator { model.coordinator }
    private func allowed(_ permission: String) -> Bool { model.access?.identity?.allows(permission) == true }
    private var exportRunning: Bool { state.exportTicket?.task.isRunning == true }

    var body: some View {
        switch slot {
        case .exportStrip: exportStrip
        case .segments: segments
        case .saveSegment: saveSegment
        }
    }

    // MARK: Export strip (MP .cu-export, shown when exportState !== 'idle')

    @ViewBuilder private var exportStrip: some View {
        if allowed("merchant:crm:export"), let ticket = state.exportTicket {
            Section {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    exportLine(ticket.task)
                        .cyText(.body)
                        .fixedSize(horizontal: false, vertical: true)
                    if let message = ticket.task.errorMessage, !message.isEmpty, ticket.task.status == "FAILED" {
                        Text(verbatim: message).cyText(.meta).foregroundStyle(.secondary)
                    }
                    if state.failure != nil, ticket.task.isRunning {
                        // MP cy-inline-error kind=data 导出状态更新中 · reason.
                        Text("pql.customers.export.statusUpdating").cyText(.meta).foregroundStyle(CYColor.dangerText)
                    }
                    if model.exportStillRunning, ticket.task.isRunning {
                        Text("merchant.engagement.exportStillRunning").cyText(.meta).foregroundStyle(.secondary)
                    }
                    HStack(spacing: CYDS.Space.x2) {
                        if ticket.task.isDownloadable, let openWorkspace = request.openWorkspace {
                            Button(action: openWorkspace) { Text("pql.customers.export.download") }
                                .buttonStyle(.cy(.secondary, fullWidth: false))
                                .accessibilityIdentifier("pql.customers.export.download")
                        }
                        if ticket.task.isRunning, state.failure != nil || model.exportStillRunning {
                            Button {
                                Task { await state.refreshExport(); model.restartExportPolling(); model.objectWillChange.send() }
                            } label: { Text("pql.customers.export.requery") }
                                .buttonStyle(.cy(.secondary, fullWidth: false))
                                .accessibilityIdentifier("pql.customers.export.requery")
                        }
                    }
                }
                .padding(.vertical, CYDS.Space.x1)
                .accessibilityIdentifier("pql.customers.exportStrip")
                .task(id: exportRunning ? "\(ticket.task.id)-\(model.exportPollEpoch)" : nil) { await model.pollExportsWhileVisible() }
            }
        }
    }

    /// MP wxml:40-45 status copy.
    private func exportLine(_ task: MerchantExportTask) -> Text {
        switch task.status {
        case "PENDING", "RUNNING": return Text("pql.customers.export.running")
        case "SUCCESS": return Text("pql.customers.export.ready \(task.rowCount ?? 0)")
        case "EXPIRED": return Text("pql.customers.export.expired")
        default: return Text("pql.customers.export.failed")
        }
    }
    // MARK: 我的分群 + 存为分群 (MP filter sheet top + footer)

    @ViewBuilder private var segments: some View {
        if allowed("merchant:crm:read") {
            if model.issue != nil, model.segments.isEmpty {
                // MP cy-inline-error 保存分群暂未更新 · 重试 (loadSavedSegments).
                Section {
                    Text("pql.customers.segments.failed").cyText(.meta).foregroundStyle(CYColor.dangerText)
                    Button("action.retry") { Task { await model.load() } }
                        .accessibilityIdentifier("pql.customers.segments.retry")
                }
            }
            if !model.segments.isEmpty {
                Section("pql.customers.segments.title") {
                    ScrollView(.horizontal) {
                        HStack(spacing: CYDS.Space.x2) {
                            ForEach(model.segments) { segment in
                                CYFilterChip(verbatim: segment.name ?? "#\(segment.id)", systemImage: "person.2", isSelected: false) {
                                    if let filter = segment.filter { request.applySegment(filter) }
                                }
                                .disabled(segment.filter == nil)
                                .accessibilityLabel(Text("pql.customers.segments.apply \(segment.name ?? "#\(segment.id)")"))
                                .accessibilityIdentifier("pql.customers.segment.\(segment.id)")
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
            }
        }
    }

    @ViewBuilder private var saveSegment: some View {
        if allowed("merchant:crm:read"), allowed("merchant:crm:segment") {
            Section {
                Button { editor = .init(kind: .segment) } label: {
                    Label(state.busy ? LocalizedStringKey("pql.customers.segments.saving") : LocalizedStringKey("merchant.engagement.saveSegment"),
                          systemImage: "plus")
                }
                .disabled(!request.hasFilter || state.busy || state.locked)
                .accessibilityIdentifier("pql.customers.saveSegment")
                .cySheet(item: $editor, onDismiss: { if let command = pending { pending = nil; Task { await model.prepare(command) } } }) { context in
                    Group {
                        MerchantEngagementComposer(context: context, filter: request.filter, segments: model.segments, coupons: model.coupons,
                                                   canCoupon: allowed("merchant:coupon:manage")) { command in pending = command; editor = nil }
                    }
                    .presentationDetents([.large]).presentationDragIndicator(.visible)
                }
                .cySheet(item: Binding(get: { state.review }, set: { if $0 == nil && !state.busy { model.cancel() } })) { review in
                    Group {
                        MerchantEngagementReviewView(review: review, enabled: reader.canExecute(review.command, merchantID: review.proof.access.merchantID ?? 0),
                                                     synthetic: reader.isSyntheticEnabled, busy: state.busy, cancel: model.cancel) {
                            Task {
                                await model.confirm(review)
                                // A saved segment joins 我的分群 at once (MP loadSavedSegments after save).
                                if let receipt = state.receipt, case .savedSegment = receipt { await model.load() }
                            }
                        }
                    }
                    .presentationDetents([.large]).presentationDragIndicator(.visible)
                }
                if state.failure != nil, case .saveSegment? = state.lastConfirmedCommand {
                    Text("merchant.engagement.segmentSaveFailed").cyText(.meta).foregroundStyle(CYColor.dangerText)
                }
                if let receipt = state.receipt, state.receiptScope == reader.scope, case .savedSegment = receipt {
                    Text("merchant.engagement.segmentSaved").cyText(.meta).foregroundStyle(.secondary)
                }
            }
        }
    }
}
