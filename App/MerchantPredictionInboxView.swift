import SwiftUI

@MainActor protocol MerchantPredictionReading: AnyObject {
    var id: UUID { get }
    var isConfigured: Bool { get }
    var supportsReview: Bool { get }
    func makeReviewService(isCurrent: @escaping () -> Bool) -> MerchantMarketingService?
    func access() async throws -> MerchantAccess
    func inbox(access: MerchantAccess) async throws -> [MerchantPredictionInboxRound]
}
extension MerchantPredictionReading {
    var supportsReview: Bool { false }
    func makeReviewService(isCurrent: @escaping () -> Bool) -> MerchantMarketingService? { nil }
}

@MainActor final class MerchantPredictionReader: MerchantPredictionReading {
    let id = UUID()
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport
    private let merchant: MerchantService
    private let predictions: MerchantPredictionReadService
    private let token: String
    private let reviewScope: MerchantMarketingScope?
    private let current: () -> Bool
    private let unauthorized: () -> Void
    private var accepted: MerchantAccess?
    private var generation: UInt64 = 0
    var isConfigured: Bool { current() }
    var supportsReview: Bool { current() && reviewScope != nil }
    init(configuration: APIConfiguration, transport: any HTTPTransport, token: String,
         current: @escaping () -> Bool, unauthorized: @escaping () -> Void, reviewScope: MerchantMarketingScope? = nil) {
        self.configuration = configuration; self.transport = transport
        let cookieFree = CookieFreeTransport(underlying: transport)
        merchant = MerchantService(configuration: configuration, transport: cookieFree)
        predictions = MerchantPredictionReadService(configuration: configuration, transport: cookieFree)
        self.token = token; self.current = current; self.unauthorized = unauthorized; self.reviewScope = reviewScope
    }
    /// Admission and the pushed inbox own separate access generations.
    func isolatedReader() -> MerchantPredictionReader {
        .init(configuration: configuration, transport: transport, token: token, current: current, unauthorized: unauthorized, reviewScope: reviewScope)
    }
    /// Review preparation reuses only the existing read scope. There is no writer,
    /// settlement approval, or replay-store construction on this normal path.
    func makeReviewService(isCurrent: @escaping () -> Bool) -> MerchantMarketingService? {
        guard let reviewScope, current(), isCurrent() else { return nil }
        let valid = { [weak self] in self?.current() == true && isCurrent() }
        return MerchantMarketingService(configuration: configuration,
            transport: CookieFreeTransport(underlying: transport),
            gates: .init(reads: true, insight: false, settlement: false), locks: nil,
            currentSession: { valid() ? reviewScope : nil },
            onUnauthorized: { [weak self] _ in guard valid() else { return }; self?.unauthorized() })
    }
    private struct CookieFreeTransport: HTTPTransport {
        let underlying: any HTTPTransport
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            var exact = request; exact.httpShouldHandleCookies = false
            return try await underlying.send(exact)
        }
    }
    private func read<T>(accepts: () -> Bool, _ action: () async throws -> T) async throws -> T {
        try Task.checkCancellation(); guard current(), accepts() else { throw APIError.notConfigured }
        do {
            let value = try await action()
            try Task.checkCancellation(); guard current(), accepts() else { throw CancellationError() }
            return value
        } catch {
            guard !Task.isCancelled, current(), accepts() else { throw CancellationError() }
            if error as? APIError == .unauthorized { accepted = nil; unauthorized() }
            if error as? MerchantReadError == .accessDenied { accepted = nil }
            throw error
        }
    }
    func access() async throws -> MerchantAccess {
        generation &+= 1; let request = generation; accepted = nil
        let value = try await read(accepts: { request == generation }) { try await merchant.access(token: token) }
        accepted = value; return value
    }
    func inbox(access: MerchantAccess) async throws -> [MerchantPredictionInboxRound] {
        guard accepted == access, access.allows(.projects) else { throw MerchantReadError.accessDenied }
        let request = generation
        return try await read(accepts: { request == generation && accepted == access }) {
            try await predictions.inbox(access: access, token: token)
        }
    }
}

@MainActor final class MerchantPredictionInboxModel: ObservableObject {
    enum Phase: Equatable { case idle, loading, admitted, ready, denied, failed, signIn }
    struct Selection: Identifiable {
        let id = UUID()
        let snapshotID: UUID
        let round: MerchantPredictionInboxRound
    }
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var rows: [MerchantPredictionInboxRound] = []
    @Published private(set) var selection: Selection?
    private let reader: any MerchantPredictionReading
    private var requestID = UUID()
    private var snapshotID = UUID()
    private var active = true
    private var closingID: UUID?
    private var presentedID: UUID?
    init(reader: any MerchantPredictionReading) { self.reader = reader }
    var canEnter: Bool { active && reader.isConfigured && (phase == .admitted || phase == .ready) }
    var hasPresentation: Bool { selection != nil || closingID != nil }
    func load(inbox: Bool = true) async {
        active = true; invalidate(); let request = requestID
        guard reader.isConfigured else { phase = .failed; return }
        phase = .loading
        do {
            let access = try await reader.access()
            guard current(request) else { return }
            guard access.allows(.projects), (access.merchantID ?? 0) > 0 else { phase = .denied; return }
            guard inbox else { phase = .admitted; return }
            let values = try await reader.inbox(access: access)
            guard current(request) else { return }
            guard Set(values.map(\.id)).count == values.count else { throw APIError.malformedResponse }
            rows = values; snapshotID = UUID(); phase = .ready
        } catch {
            guard current(request) else { return }
            // MC7-18-2: an expired or missing session is 登录后查看预测, not the generic failure.
            if error as? APIError == .unauthorized { phase = .signIn; return }
            phase = error as? MerchantReadError == .accessDenied ? .denied : .failed
        }
    }
    private func current(_ request: UUID) -> Bool { !Task.isCancelled && active && requestID == request && reader.isConfigured }
    private func invalidate() {
        requestID = UUID(); snapshotID = UUID(); rows = []
        if let selection, presentedID == selection.id { closingID = selection.id }
        selection = nil
    }
    func retire() { active = false; invalidate(); phase = .idle }
    func open(_ round: MerchantPredictionInboxRound) {
        guard canEnter, phase == .ready, selection == nil, closingID == nil,
              rows.filter({ $0.id == round.id }).count == 1, rows.contains(round) else { return }
        selection = .init(snapshotID: snapshotID, round: round)
    }
    func isCurrent(_ item: Selection) -> Bool {
        canEnter && phase == .ready && selection?.id == item.id && snapshotID == item.snapshotID && rows.contains(item.round)
    }
    func close(id: UUID) {
        guard selection?.id == id else { return }
        if presentedID == id { closingID = id }
        selection = nil
    }
    func didPresent(id: UUID) { if let selection, selection.id == id, isCurrent(selection) { presentedID = id } }
    func didDismiss(id: UUID) {
        if closingID == id { closingID = nil }
        if presentedID == id { presentedID = nil }
    }
    private final class BindingOwner { var id: UUID? }
    func selectionBinding() -> Binding<Selection?> {
        let owner = BindingOwner()
        return Binding(get: { [weak self] in
            guard let self else { return nil }
            if owner.id == nil { owner.id = self.selection?.id }
            guard owner.id == self.selection?.id else { return nil }
            return self.selection
        }, set: { [weak self] value in
            guard value == nil, let id = owner.id else { return }
            self?.close(id: id)
        })
    }
}

/// Entry admission reads only access/me. Opening the inbox rechecks the server permission.
@MainActor struct SessionMerchantPredictionEntry: View {
    @ObservedObject var session: AppSession
    var body: some View {
        if let reader = session.merchantPredictionReader {
            MerchantPredictionEntry(reader: reader, settlement: session.merchantMarketingCoordinator.service).id(reader.id)
        }
    }
}
@MainActor private struct MerchantPredictionEntry: View {
    let reader: MerchantPredictionReader
    let settlement: MerchantMarketingService?
    @State private var inboxReader: MerchantPredictionReader
    @StateObject private var model: MerchantPredictionInboxModel
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    init(reader: MerchantPredictionReader, settlement: MerchantMarketingService? = nil) {
        self.reader = reader; self.settlement = settlement
        _model = StateObject(wrappedValue: .init(reader: reader))
        _inboxReader = State(initialValue: reader.isolatedReader())
    }
    private var zh: Bool { locale.language.languageCode?.identifier == "zh" }
    var body: some View {
        VStack(spacing: 8) {
            // Keep the link owner mounted while its pushed inbox is visible, even
            // when foreground access revalidation temporarily hides the entry label.
            NavigationLink { MerchantPredictionInboxView(reader: inboxReader, settlement: settlement) } label: {
                Label("merchant.predict.title", systemImage: "questionmark.bubble")
            }
            .disabled(!model.canEnter).opacity(model.canEnter ? 1 : 0)
            .frame(height: model.canEnter ? nil : 0).accessibilityHidden(!model.canEnter)
            .accessibilityIdentifier("merchant.prediction.entry")
            if model.phase == .failed {
                Button("action.retry") { Task { await model.load(inbox: false) } }
            } else if model.phase == .loading { ProgressView() }
        }
        .task { await model.load(inbox: false) }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.retire() } else { Task { await model.load(inbox: false) } }
        }
    }
}

@MainActor struct MerchantPredictionInboxView: View {
    let reader: any MerchantPredictionReading
    /// Session marketing service. Options become a single choice when it permits settlement.
    var settlement: MerchantMarketingService?
    @StateObject private var model: MerchantPredictionInboxModel
    @State private var settlementChoice: String?
    @State private var settlementAcknowledged = false
    @State private var showsSettlementConfirm = false
    @State private var settlementPublishing = false
    @State private var settlementFailure: MerchantMarketingFailure?
    @State private var settlementWinners: Int?
    /// pp5 (predict/index.js `_settleUnconfirmedRid`): the round whose settle dispatch has no known outcome.
    @State private var unconfirmedRoundID: String?
    @State private var settlementUnconfirmed = false
    @State private var toast: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    init(reader: any MerchantPredictionReading, settlement: MerchantMarketingService? = nil) {
        self.reader = reader; self.settlement = settlement
        _model = StateObject(wrappedValue: .init(reader: reader))
    }
    private var zh: Bool { locale.language.languageCode?.identifier == "zh" }
    var body: some View {
        // vf 12-11 (predict/index.wxss): the flat merchant page — 32 rpx side padding, a 22 rpx summary line, then one
        // white pdm-card per round (32 rpx radius / padding, 24 rpx apart). Not a grouped List.
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                content
            }
            .padding(.horizontal, MerchantMP.Metric.pageX)
            .padding(.bottom, MerchantMP.rpx(96))
        }
        .merchantMPPage()
        .appNavigationTitle("merchant.predict.title").navigationBarTitleDisplayMode(.inline)
        .cyDomainScreen(.merchant)
        .task { await model.load() }
        .refreshable { await model.load() }
        .onDisappear { model.retire() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.retire() } else { Task { await model.load() } }
        }
        .onChange(of: model.phase) { _, _ in reconcileUnconfirmed() }
        .onChange(of: model.rows) { _, _ in reconcileUnconfirmed() }
        .cyToast(verbatimMessage: $toast, tone: .info)
        // pp5 / std-common §7: the 公布并结算 confirm is the tier-1 floating dialog (MP cy-modal, buttons side by side);
        // after an unknown dispatch it turns into 结算结果未确认 · 核对结果 / 关闭 (index.wxml:78-84).
        .cyFloatingDialog(isPresented: $showsSettlementConfirm, dismissible: !settlementPublishing) {
            settlementDialog
        }
    }

    @ViewBuilder private var content: some View {
            if !reader.isConfigured {
                CYEmptyState(systemImage: "questionmark.bubble", "merchant.predict.unavailable")
                    .frame(maxWidth: .infinity).containerRelativeFrame(.vertical, alignment: .center)
            }
            else if model.phase == .loading || model.phase == .idle {
                CYSkeleton(variant: .card).padding(.top, MerchantMP.rpx(16))
            }
            else if model.phase == .signIn {
                MerchantSignInState(title: "merchant.predict.signIn", identifier: "merchantOps.predict.signIn")
                    .frame(maxWidth: .infinity).containerRelativeFrame(.vertical, alignment: .center)
            }
            else if model.phase == .denied {
                // Source predict/index.wxml no-permission state.
                // MP predict/index.wxml:15-18: cta 返回工作台 (navigateBack).
                CYEmptyState(
                    systemImage: "lock",
                    LocalizedStringKey(MerchantOpsCopy.text("merchantOps.predict.denied.title")),
                    detailVerbatim: MerchantOpsCopy.text("merchantOps.predict.denied.body"),
                    actionTitle: "merchant.predict.backToWorkbench",
                    actionIdentifier: "merchantOps.predict.denied.back",
                    action: { dismiss() }
                )
                .frame(maxWidth: .infinity).containerRelativeFrame(.vertical, alignment: .center)
                .accessibilityElement(children: .combine).accessibilityIdentifier("merchantOps.predict.denied")
            }
            else if model.phase == .failed {
                // MP predict/index.wxml:11-13: cy-error 待答列表加载失败 + 重新加载.
                CYEmptyState(
                    systemImage: "exclamationmark.triangle",
                    LocalizedStringKey(MerchantOpsCopy.text("merchantOps.predict.error")),
                    actionTitle: LocalizedStringKey(MerchantOpsCopy.text("merchantOps.predict.retry")),
                    actionIdentifier: "merchantOps.predict.retry",
                    actionStyle: .primary,
                    kind: .failure,
                    action: { Task { await model.load() } }
                )
                .frame(maxWidth: .infinity).containerRelativeFrame(.vertical, alignment: .center)
                .accessibilityIdentifier("merchantOps.predict.error")
            } else if model.phase == .ready {
                if model.rows.isEmpty {
                    // Source empty state has a title only.
                    CYEmptyState(
                        systemImage: "tray",
                        verbatimTitle: MerchantOpsCopy.text("merchantOps.predict.empty.title")
                    )
                    .frame(maxWidth: .infinity).containerRelativeFrame(.vertical, alignment: .center)
                    .accessibilityElement(children: .combine).accessibilityIdentifier("merchantOps.predict.empty")
                } else {
                    // MP .pdm-summary: 22 rpx text-secondary, 8 rpx in, 16 rpx above the first card.
                    Text(verbatim: MerchantOpsCopy.text("merchantOps.predict.summary %lld", model.rows.count))
                        .cyText(.caption, weight: .regular)
                        .foregroundStyle(MerchantMP.Palette.text3)
                        .padding(.horizontal, MerchantMP.rpx(8))
                        .padding(.top, MerchantMP.rpx(16))
                        .padding(.bottom, MerchantMP.rpx(16))
                        .accessibilityIdentifier("merchantOps.predict.summary")
                    ForEach(model.rows) { round in
                        roundRow(round)
                            .padding(.bottom, MerchantMP.Metric.cardGap)
                    }
                }
            }
    }

    /// pq-merchant 12-10 (predict/index.wxml:21-76): rounds are answered in place. The foot 给答案 opens the card
    /// (`openId`) and shows 选出正确答案, the options and 先不给 / 就是这个 inside it — no half-sheet. Only one card is
    /// open at a time; an unconfirmed round only rechecks (index.js onOpenRound / onRecheckSettle).
    @ViewBuilder private func roundRow(_ round: MerchantPredictionInboxRound) -> some View {
        if let selected = openSelection(for: round) {
            VStack(alignment: .leading, spacing: 0) {
                PP5PredictRoundCard(round: round, unconfirmed: false, showsFoot: false)
                pickBlock(selected)
            }
            .merchantMPCard()
            .accessibilityIdentifier("merchant.prediction.round.\(round.id)")
        } else {
            Button {
                if unconfirmedRoundID == round.id {
                    toast = appLocalized("merchant.predict.unconfirmed.toast", locale: locale)
                    Task { await model.load() }
                } else {
                    openRound(round)
                }
            } label: {
                PP5PredictRoundCard(round: round, unconfirmed: unconfirmedRoundID == round.id)
                    .merchantMPCard()
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("merchant.prediction.round.\(round.id)")
        }
    }

    private func openSelection(for round: MerchantPredictionInboxRound) -> MerchantPredictionInboxModel.Selection? {
        guard let selected = model.selection, selected.round.id == round.id, model.isCurrent(selected) else { return nil }
        return selected
    }

    /// MP onOpenRound: opening another round closes the open one and clears the pick.
    private func openRound(_ round: MerchantPredictionInboxRound) {
        guard !settlementPublishing else { return }
        if let open = model.selection { model.close(id: open.id) }
        resetSettlementChoice()
        model.open(round)
    }

    /// MP onCancelPick (先不给): fold the card back and clear the pick.
    private func collapse(_ selected: MerchantPredictionInboxModel.Selection) {
        guard !settlementPublishing else { return }
        model.close(id: selected.id)
        resetSettlementChoice()
    }

    @ViewBuilder private func pickBlock(_ selected: MerchantPredictionInboxModel.Selection) -> some View {
        if let settlement, settlement.permitsSettlement, settlementUnconfirmed || unconfirmedRoundID == selected.round.id {
            // pp5 (index.wxml:37-44): no options and no 公布 once the result is unknown — only 核对结果.
            // vf 12-11: .pdm-pick-hint (22 rpx text-secondary over a 1 rpx border-subtle rule) + the .pdm-foot link.
            VStack(alignment: .leading, spacing: MerchantMP.rpx(24)) {
                pickHint(Text("merchant.predict.unconfirmed.hint"))
                Button {
                    settlementUnconfirmed = false
                    Task { await model.load() }
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
                        Text("merchant.predict.unconfirmed.foot")
                            .frame(maxWidth: .infinity, alignment: .leading)
                        HStack(spacing: MerchantMP.rpx(8)) {
                            Text("merchant.predict.recheck")
                            Image(systemName: "chevron.right").accessibilityHidden(true)
                        }
                    }
                    .cyText(.caption, weight: .regular)
                    .foregroundStyle(MerchantMP.Palette.text3)
                    .frame(minHeight: CYSpacing.minTouchTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(settlementPublishing)
                .accessibilityIdentifier("merchant.prediction.recheck")
            }
        } else if let settlement, settlement.permitsSettlement {
            // vf 12-11: 选出正确答案 hint, bordered .pdm-opt rows 16 rpx apart, then 先不给 / 就是这个 32 rpx below.
            VStack(alignment: .leading, spacing: MerchantMP.rpx(16)) {
                pickHint(Text("merchant.predict.pickHint"))
                ForEach(selected.round.options) { option in
                    optionButton(option)
                }
                if settlementWinners == nil {
                    // G2 pages-ops (predict/index.wxml:54-74, index.js:185-205): 先不给 / 就是这个; 就是这个 opens
                    // the confirm 公布答案「X」？ that spells out the one-time, coupon-issuing consequence.
                    PP5PredictPickActions(hasChoice: settlementChoice != nil, isBusy: settlementPublishing,
                        onNotNow: { collapse(selected) },
                        onPick: {
                            if settlementChoice == nil {
                                toast = appLocalized("merchant.predict.pickRequired", locale: locale)
                            } else {
                                showsSettlementConfirm = true
                            }
                        })
                    .padding(.top, MerchantMP.rpx(16))
                }
                if settlementPublishing { ProgressView() }
                if let settlementFailure {
                    Text(LocalizedStringKey(settlementFailure.key))
                        .cyText(.meta)
                        .foregroundStyle(MerchantMP.Palette.danger)
                        .accessibilityIdentifier("merchant.prediction.settlementFailure")
                }
                if let settlementWinners {
                    LabeledContent("merchantMarketing.winners", value: String(settlementWinners))
                        .accessibilityIdentifier("merchantMarketing.winners")
                }
            }
        } else {
            // Settlement write stays gated (no permitted MerchantMarketingService): the options are read-only and
            // 先不给 folds the card again.
            VStack(alignment: .leading, spacing: MerchantMP.rpx(16)) {
                pickHint(Text("merchant.predict.pickHint"))
                ForEach(selected.round.options) { option in
                    LabeledContent { Text(verbatim: option.label) } label: { Text(verbatim: option.key) }
                        .cyText(.bodyCompact)
                        .foregroundStyle(MerchantMP.Palette.text2)
                        .padding(MerchantMP.rpx(24))
                        .overlay {
                            RoundedRectangle(cornerRadius: MerchantMP.Metric.innerRadius, style: .continuous)
                                .strokeBorder(MerchantMP.Palette.border, lineWidth: MerchantMP.rpx(2))
                        }
                        .accessibilityIdentifier("merchant.prediction.review.option.\(option.key)")
                }
                Button { collapse(selected) } label: {
                    Text("merchant.predict.notNow").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.secondary, .l))
                .accessibilityIdentifier("merchant.prediction.notNow")
            }
        }
    }

    /// MP `.pdm-pick-hint`: 24 rpx below the card body, a 1 rpx border-subtle rule, 24 rpx, then 22 rpx text-secondary.
    private func pickHint(_ text: Text) -> some View {
        VStack(alignment: .leading, spacing: MerchantMP.rpx(24)) {
            MerchantMPDivider()
            text
                .cyText(.caption, weight: .regular)
                .foregroundStyle(MerchantMP.Palette.text3)
        }
        .padding(.top, MerchantMP.rpx(24))
    }

    private func optionButton(_ option: MerchantPredictionInboxRound.Option) -> some View {
        let isOn = settlementChoice == option.key
        return Button {
            guard !settlementPublishing, settlementWinners == nil else { return }
            settlementChoice = option.key
            settlementFailure = nil
        } label: {
            // vf 12-11 (.pdm-opt / .is-on): 24 rpx padding, 2 rpx border-subtle ring and 24 rpx radius; picked =
            // the ring turns text-title, the label goes 600 and a check sits on the right (the fill never changes).
            HStack(alignment: .center, spacing: MerchantMP.rpx(16)) {
                Text(verbatim: option.label.isEmpty ? option.key : option.label)
                    .cyText(.bodyCompact, weight: isOn ? .semibold : .regular)
                    .foregroundStyle(isOn ? MerchantMP.Palette.text : MerchantMP.Palette.text2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isOn {
                    Image(systemName: "checkmark")
                        .cyText(.bodyCompact, weight: .semibold)
                        .foregroundStyle(MerchantMP.Palette.text)
                        .accessibilityHidden(true)
                }
            }
            .padding(MerchantMP.rpx(24))
            .frame(minHeight: CYSpacing.minTouchTarget)
            .overlay {
                RoundedRectangle(cornerRadius: MerchantMP.Metric.innerRadius, style: .continuous)
                    .strokeBorder(isOn ? MerchantMP.Palette.text : MerchantMP.Palette.border, lineWidth: MerchantMP.rpx(2))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(settlementPublishing || settlementWinners != nil)
        .accessibilityIdentifier("merchant.prediction.review.option.\(option.key)")
        .accessibilityAddTraits(settlementChoice == option.key ? AccessibilityTraits.isSelected : [])
    }

    @ViewBuilder private var settlementDialog: some View {
        if settlementUnconfirmed {
            CYFloatingDialog(
                systemImage: "exclamationmark.triangle",
                title: "merchant.predict.unconfirmed.title",
                message: "merchant.predict.unconfirmed.message",
                primaryTitle: "merchant.predict.recheck",
                secondaryTitle: "action.close",
                onPrimary: {
                    showsSettlementConfirm = false
                    settlementUnconfirmed = false
                    Task { await model.load() }
                },
                onSecondary: { showsSettlementConfirm = false }
            )
        } else if let selected = model.selection, model.isCurrent(selected) {
            let chosen = selected.round.options.first { $0.key == settlementChoice }
            let chosenLabel = chosen.map { $0.label.isEmpty ? $0.key : $0.label } ?? ""
            CYFloatingDialog(
                title: "merchantPredict.confirm.title \(chosenLabel)",
                message: "merchantPredict.confirm.message",
                primaryTitle: "merchantPredict.confirm.publish",
                secondaryTitle: "merchantPredict.confirm.cancel",
                isBusy: settlementPublishing,
                onPrimary: {
                    guard let service = settlement, !settlementPublishing else { return }
                    settlementAcknowledged = true
                    Task {
                        await publishSettlement(selected.round, service: service)
                        if !settlementUnconfirmed { showsSettlementConfirm = false }
                    }
                },
                onSecondary: { if !settlementPublishing { showsSettlementConfirm = false } }
            )
        } else {
            CYFloatingDialog(
                systemImage: "arrow.clockwise",
                title: "merchant.predict.stale",
                primaryTitle: "action.close",
                onPrimary: { showsSettlementConfirm = false }
            )
        }
    }

    /// pp5 (index.js loadInbox): once the reread no longer lists the unconfirmed round, it is not resubmittable.
    private func reconcileUnconfirmed() {
        guard let id = unconfirmedRoundID, model.phase == .ready, !model.rows.contains(where: { $0.id == id }) else { return }
        unconfirmedRoundID = nil
    }

    private func resetSettlementChoice() {
        settlementUnconfirmed = false
        settlementChoice = nil
        settlementAcknowledged = false
        settlementPublishing = false
        settlementFailure = nil
        settlementWinners = nil
    }

    private func publishSettlement(_ round: MerchantPredictionInboxRound, service: MerchantMarketingService) async {
        guard let settlementChoice, settlementAcknowledged, !settlementPublishing, settlementWinners == nil,
              service.permitsSettlement else { return }
        settlementPublishing = true
        defer { settlementPublishing = false }
        do {
            let rounds = try await service.inbox()
            guard let match = rounds.first(where: {
                $0.nodeID == String(round.nodeID) && $0.playDay == round.playDay
                    && $0.options.contains { $0.key == settlementChoice }
            }) else {
                settlementFailure = .stale
                return
            }
            let review = try await service.prepare(round: match, optionKey: settlementChoice)
            let receipt = try await service.settle(review, acknowledgedCouponEffects: true)
            settlementWinners = receipt.winners
            // The confirm closes before the reread folds the card (MP onConfirmSettle success).
            showsSettlementConfirm = false
            // pp5 (index.js onConfirmSettle): 已公布 · N 人猜中 / 已公布 · 无人猜中.
            toast = receipt.winners > 0
                ? appLocalized("merchant.predict.published \(receipt.winners)", locale: locale)
                : appLocalized("merchant.predict.publishedNone", locale: locale)
            await model.load()
        } catch let error as MerchantMarketingFailure {
            settlementFailure = error
            markUnconfirmedIfNeeded(error, round: round)
        } catch {
            settlementFailure = .unknown
            markUnconfirmedIfNeeded(.unknown, round: round)
        }
    }

    /// pp5 (index.js onConfirmSettle fail): a possibly dispatched settle (`unknown`) or its replay lock (`locked`)
    /// has no known outcome — mark the round, keep the dialog up as 结算结果未确认 and say so.
    private func markUnconfirmedIfNeeded(_ failure: MerchantMarketingFailure, round: MerchantPredictionInboxRound) {
        guard failure == .unknown || failure == .locked else { return }
        unconfirmedRoundID = round.id
        settlementUnconfirmed = true
        settlementChoice = nil
        // MP onConfirmSettle fail: the card folds (openId '') and shows the unconfirmed hint + 核对结果 foot.
        if let open = model.selection { model.close(id: open.id) }
        toast = appLocalized("merchant.predict.unconfirmed.toast", locale: locale)
    }
}

@MainActor final class MerchantPredictionReviewPreparationModel: ObservableObject {
    enum Phase: Equatable { case idle, loading, ready, failed, retired }
    @Published private(set) var phase = Phase.idle
    @Published private(set) var review: MerchantPredictionReview?
    @Published private(set) var failure: MerchantMarketingFailure?
    private var generation = UUID()
    private var service: MerchantMarketingService?
    func retire() {
        generation = UUID(); service?.discardReview(); service = nil
        review = nil; failure = nil; phase = .retired
    }
    func prepare(round: MerchantPredictionInboxRound, optionKey: String,
                 reader: any MerchantPredictionReading, isCurrent: @escaping () -> Bool) async {
        retire(); let ticket = generation
        let valid = { [weak self] in self?.generation == ticket && reader.isConfigured && isCurrent() }
        guard !Task.isCancelled, valid(), reader.supportsReview else { return }
        guard let service = reader.makeReviewService(isCurrent: valid), !service.permitsSettlement else {
            phase = .failed; failure = .unavailable; return
        }
        self.service = service; phase = .loading
        do {
            let value = try await service.prepare(round: MerchantPredictionRound(inbox: round), optionKey: optionKey)
            guard !Task.isCancelled, valid() else { if generation == ticket { retire() }; return }
            review = value; phase = .ready
        } catch {
            guard !Task.isCancelled, valid() else { if generation == ticket { retire() }; return }
            failure = (error as? MerchantMarketingFailure) ?? .malformed; phase = .failed
        }
    }
}

/// Source predict/index.wxml card: "{playDay} 那一轮", the deadline badge (red on the last day) and the bet line.
@MainActor struct MerchantPredictionRoundFacts: View {
    let round: MerchantPredictionInboxRound
    var body: some View {
        let facts = MerchantPredictionInboxPresentation(daysLeft: round.daysLeft, betCount: round.betCount, optionCount: round.options.count)
        Text(verbatim: MerchantOpsCopy.text("merchantOps.predict.round %@", round.playDay))
            .cyText(.meta)
            .foregroundStyle(CYColor.textSecondary)
        Group {
            switch facts.deadline {
            case .daysLeft(let days):
                CYStatusChip(verbatim: MerchantOpsCopy.text("merchantOps.predict.daysLeft %lld", days), tone: .warning)
            case .lastDay:
                CYStatusChip(verbatim: MerchantOpsCopy.text("merchantOps.predict.lastDay"), tone: .danger)
            }
        }.accessibilityIdentifier("merchantOps.predict.deadline.\(round.id)")
        switch facts.bets {
        case .count(let count):
            Text(verbatim: MerchantOpsCopy.text("merchantOps.predict.bets %lld", count))
                .cyText(.meta)
                .monospacedDigit()
                .foregroundStyle(CYColor.textSecondary)
        case .none:
            Text(verbatim: MerchantOpsCopy.text("merchantOps.predict.noBets"))
                .cyText(.meta)
                .foregroundStyle(CYColor.textSecondary)
        }
        Text(verbatim: MerchantOpsCopy.text("merchantOps.predict.options %lld", facts.optionCount))
            .cyText(.meta)
            .monospacedDigit()
            .foregroundStyle(CYColor.textSecondary)
    }
}
