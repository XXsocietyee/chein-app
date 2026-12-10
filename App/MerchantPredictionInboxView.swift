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
    @State private var sheetToast: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    init(reader: any MerchantPredictionReading, settlement: MerchantMarketingService? = nil) {
        self.reader = reader; self.settlement = settlement
        _model = StateObject(wrappedValue: .init(reader: reader))
    }
    private var zh: Bool { locale.language.languageCode?.identifier == "zh" }
    var body: some View {
        List {
            if !reader.isConfigured {
                CYEmptyState(systemImage: "questionmark.bubble", "merchant.predict.unavailable")
                    .listRowBackground(Color.clear)
            }
            else if model.phase == .loading || model.phase == .idle {
                CYSkeleton(variant: .card).listRowBackground(Color.clear)
            }
            else if model.phase == .signIn {
                MerchantSignInState(title: "merchant.predict.signIn", identifier: "merchantOps.predict.signIn")
                    .listRowBackground(Color.clear)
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
                .listRowBackground(Color.clear)
                .accessibilityElement(children: .combine).accessibilityIdentifier("merchantOps.predict.denied")
            }
            else if model.phase == .failed {
                VStack(spacing: CYSpacing.md) {
                    Image(systemName: "exclamationmark.triangle")
                        .accessibilityHidden(true)
                        .cyText(.display)
                        .foregroundStyle(CYColor.textSecondary)
                        .accessibilityHidden(true)
                    Text(verbatim: MerchantOpsCopy.text("merchantOps.predict.error"))
                        .cyText(.body)
                        .foregroundStyle(CYColor.textSecondary)
                        .multilineTextAlignment(.center)
                    CYPillButton(verbatim: MerchantOpsCopy.text("merchantOps.predict.retry"), style: .primary) {
                        Task { await model.load() }
                    }
                }
                .padding(CYSpacing.lg)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("merchantOps.predict.error")
            } else if model.phase == .ready {
                if model.rows.isEmpty {
                    // Source empty state has a title only.
                    CYEmptyState(
                        systemImage: "tray",
                        verbatimTitle: MerchantOpsCopy.text("merchantOps.predict.empty.title")
                    )
                    .listRowBackground(Color.clear)
                    .accessibilityElement(children: .combine).accessibilityIdentifier("merchantOps.predict.empty")
                } else {
                    Section {
                        ForEach(model.rows) { round in
                            Button {
                                // pp5 (index.js onOpenRound / onRecheckSettle): an unconfirmed round only rechecks.
                                if unconfirmedRoundID == round.id {
                                    toast = appLocalized("merchant.predict.unconfirmed.toast", locale: locale)
                                    Task { await model.load() }
                                } else {
                                    model.open(round)
                                }
                            } label: {
                                PP5PredictRoundCard(round: round, unconfirmed: unconfirmedRoundID == round.id)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityIdentifier("merchant.prediction.round.\(round.id)")
                        }
                    } header: {
                        Text(verbatim: MerchantOpsCopy.text("merchantOps.predict.summary %lld", model.rows.count)).accessibilityIdentifier("merchantOps.predict.summary")
                    }
                }
            }
        }
        .appNavigationTitle("merchant.predict.title").navigationBarTitleDisplayMode(.inline)
        .cyDomainScreen(.merchant)
        .task { await model.load() }
        .refreshable { await model.load() }
        .onDisappear { if !model.hasPresentation { model.retire() } }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.retire() } else { Task { await model.load() } }
        }
        .onChange(of: model.phase) { _, _ in reconcileUnconfirmed() }
        .onChange(of: model.rows) { _, _ in reconcileUnconfirmed() }
        .cyToast(verbatimMessage: $toast, tone: .info)
        .cySheet(item: model.selectionBinding()) { selected in
            NavigationStack {
                if model.isCurrent(selected) {
                    List {
                        Section {
                            Text(verbatim: selected.round.question.isEmpty ? "—" : selected.round.question)
                                .cyText(.cardTitle)
                                .foregroundStyle(CYColor.textPrimary)
                            Text(verbatim: MerchantOpsCopy.text("merchantOps.predict.round %@", selected.round.playDay))
                                .cyText(.meta)
                                .foregroundStyle(CYColor.textSecondary)
                        }
                        Section {
                            if let settlement, settlement.permitsSettlement {
                                if settlementUnconfirmed || unconfirmedRoundID == selected.round.id {
                                    // pp5 (index.wxml:37-44): no options and no 公布 once the result is unknown.
                                    Text("merchant.predict.unconfirmed.hint")
                                        .cyText(.body, weight: .semibold)
                                        .foregroundStyle(CYColor.dangerText)
                                    Button {
                                        settlementUnconfirmed = false
                                        Task { await model.load() }
                                    } label: {
                                        HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
                                            Text("merchant.predict.unconfirmed.foot")
                                                .cyText(.meta)
                                                .foregroundStyle(CYColor.textSecondary)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                            Text("merchant.predict.recheck")
                                                .cyText(.meta, weight: .semibold)
                                                .foregroundStyle(CYColor.brand)
                                        }
                                        .frame(minHeight: CYSpacing.minTouchTarget)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(settlementPublishing)
                                    .accessibilityIdentifier("merchant.prediction.recheck")
                                } else {
                                    Text("merchant.predict.pickHint")
                                        .cyText(.meta, weight: .semibold)
                                        .foregroundStyle(CYColor.textSecondary)
                                    ForEach(selected.round.options) { option in
                                        Button {
                                            guard !settlementPublishing, settlementWinners == nil else { return }
                                            settlementChoice = option.key
                                            settlementFailure = nil
                                        } label: {
                                            HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
                                                Text(verbatim: option.label.isEmpty ? option.key : option.label)
                                                    .cyText(.body)
                                                    .foregroundStyle(CYColor.textPrimary)
                                                    .frame(maxWidth: .infinity, alignment: .leading)
                                                if settlementChoice == option.key {
                                                    Image(systemName: "checkmark")
                                                        .cyText(.body, weight: .semibold)
                                                        .foregroundStyle(CYColor.brand)
                                                        .accessibilityHidden(true)
                                                }
                                            }
                                            .frame(minHeight: CYSpacing.minTouchTarget)
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        .disabled(settlementPublishing || settlementWinners != nil)
                                        .accessibilityIdentifier("merchant.prediction.review.option.\(option.key)")
                                        .accessibilityAddTraits(settlementChoice == option.key ? AccessibilityTraits.isSelected : [])
                                    }
                                    if settlementWinners == nil {
                                        // G2 pages-ops (predict/index.wxml:54-74, index.js:185-205): 先不给 / 就是这个; 就是这个 opens
                                        // the confirm 公布答案「X」？ that spells out the one-time, coupon-issuing consequence.
                                        PP5PredictPickActions(hasChoice: settlementChoice != nil, isBusy: settlementPublishing,
                                            onNotNow: { model.close(id: selected.id) },
                                            onPick: {
                                                if settlementChoice == nil {
                                                    sheetToast = appLocalized("merchant.predict.pickRequired", locale: locale)
                                                } else {
                                                    showsSettlementConfirm = true
                                                }
                                            })
                                    }
                                    if settlementPublishing { ProgressView() }
                                    if let settlementFailure {
                                        Text(LocalizedStringKey(settlementFailure.key))
                                            .cyText(.body)
                                            .foregroundStyle(CYColor.dangerText)
                                            .accessibilityIdentifier("merchant.prediction.settlementFailure")
                                    }
                                    if let settlementWinners {
                                        LabeledContent("merchantMarketing.winners", value: String(settlementWinners))
                                            .accessibilityIdentifier("merchantMarketing.winners")
                                    }
                                }
                            } else {
                                ForEach(selected.round.options) { option in
                                    LabeledContent { Text(verbatim: option.label) } label: { Text(verbatim: option.key) }
                                        .accessibilityIdentifier("merchant.prediction.review.option.\(option.key)")
                                }
                            }
                        }
                        Section {
                            MerchantPredictionRoundFacts(round: selected.round)
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .cyDomainScreen(.merchant)
                    // pp5 / std-common §7: the 公布并结算 confirm is the tier-1 floating dialog (MP cy-modal, buttons side
                    // by side); after an unknown dispatch it turns into 结算结果未确认 · 核对结果 / 关闭 (index.wxml:78-84).
                    .cyFloatingDialog(isPresented: $showsSettlementConfirm, dismissible: !settlementPublishing) {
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
                        } else {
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
                        }
                    }
                    .navigationTitle(Text(verbatim: selected.round.nodeName.isEmpty ? appLocalized("merchant.predict.unnamedNode", locale: locale) : selected.round.nodeName))
                    .navigationBarTitleDisplayMode(.inline)
                } else {
                    CYEmptyState(systemImage: "arrow.clockwise", "merchant.predict.stale")
                }
            }
            .cyToast(verbatimMessage: $sheetToast, tone: .info)
            .cyDomainSheet(detents: [.half, .full])
            .themeDomain(.merchant)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("action.done") { model.close(id: selected.id) } } }
            .onAppear {
                resetSettlementChoice()
                model.didPresent(id: selected.id)
            }
            .onDisappear { model.close(id: selected.id); model.didDismiss(id: selected.id) }
            .onChange(of: selected.id) { _, _ in resetSettlementChoice() }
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
        sheetToast = appLocalized("merchant.predict.unconfirmed.toast", locale: locale)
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
