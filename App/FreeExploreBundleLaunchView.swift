import SwiftUI

/// Real-data consumer only. No fixture, transport, factory, or production entry is installed here.
@MainActor struct FreeExploreBundleLaunchView: View {
    @Bindable var model: FreeExploreBundleLaunchModel
    /// MKT-7-3b: the authorized read host. With it the page offers the MP 取消预约 / 使用每月免费取消 / 更换商家 / 商家评价;
    /// without it (fixtures, the participation-detail mount) the page stays read-only.
    var host: FreeExploreBundleReadHost? = nil
    @State private var bundleAction: FreeExploreBundleAction?
    @Environment(\.bundleCommerceBaseURL) private var bundleBaseURL
    /// Same gate as the 套餐 hub (`BundleCommerceCatalog.shows`): the route must be admitted and not forced off.
    private func offers(_ entry: BundleCommerceEntry) -> Bool {
        host?.current == true && BundleCommerceCatalog.shows(entry, baseURL: bundleBaseURL)
    }
    @State private var unitID: FreeExploreLaunchID?
    @State private var offerID: FreeExploreLaunchID?
    @State private var date = Date()
    /// pp9 (12-10): MP 查看可退金额 → quote card. Read-only GET through the host; nothing here sends a refund.
    @State private var refundQuote: FreeExploreLaunchRefundQuote?
    @State private var quoteBusy = false
    @State private var quoteFailed = false
    @Environment(\.locale) private var locale
    @QuestifyReduceMotion private var reduceMotion
    private let table = "FreeExploreBundleLaunch"
    private func text(_ key: String) -> Text { Text(LocalizedStringKey(key), tableName: table) }
    private func localized(_ key: String) -> String {
        String(localized: LocalizedStringResource(String.LocalizationValue(key), table: table, locale: locale))
    }
    private var reviewSubmitPhase: CYSubmitPhase {
        if model.busy { return .working }
        if model.state == .confirmed { return .done }
        if model.failure != nil { return .failed }
        return .idle
    }
    private func chapterName(_ id: FreeExploreLaunchID) -> String? { model.catalog?.items.first(where: { $0.chapterId == id })?.name }
    /// MKT-7-7: the review sheet names the chapter and the store; ids stay off screen and an unknown row is hidden
    /// (no "—" shown as data).
    private func unitName(_ id: FreeExploreLaunchID) -> String? {
        model.order?.bundle?.units.first(where: { $0.id == id }).flatMap { chapterName($0.chapterId) }.flatMap(Self.shown)
    }
    private func storeName(_ id: FreeExploreLaunchID) -> String? {
        model.catalog?.items.lazy.flatMap(\.stores).first(where: { $0.offerId == id })?.merchantName.flatMap(Self.shown)
    }
    static func shown(_ raw: String) -> String? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
    /// MP `featureOff`: the read failed with `businessCode == "BUNDLE_LEDGER_OFF"` (free-explore/index.js:97).
    private var ledgerOff: Bool {
        if case .response(_, _, let businessCode, _)? = model.failure { return businessCode == "BUNDLE_LEDGER_OFF" }
        return false
    }
    /// R8-MEM-7-3: MP free-explore/index.js:97 `res.msg || '权益加载失败，请重试'`: the server message first, then the fixed copy.
    private var errorText: Text {
        if case .response(_, _, _, let message)? = model.failure, let message, !message.isEmpty { return Text(verbatim: message) }
        return text("error")
    }
    /// Page model for `subpackageMember/free-explore/index`. Unknown money is an em dash, never 0.
    private var screen: FreeExploreBundlePageReady.Screen {
        let lane: FreeExploreBundlePageReady.Lane
        switch model.state {
        case .idle: lane = model.busy ? .loading : .idle
        case .loading: lane = .loading
        case .outcomeUnknown: lane = .outcomeUnknown
        case .confirmed: lane = model.busy ? .loading : .confirmed
        case .staleSession: lane = .staleSession
        }
        let kept: FreeExploreBundlePageReady.Snapshot? = (model.catalog == nil && model.order == nil)
            ? nil : .init(catalog: model.catalog, order: model.order)
        // pq-member: MP free-explore/index.wxml:65-68 keeps the whole page while a reservation result is unknown and shows
        // a 预约结果确认中 · 重新确认 card after 预约记录. Only with nothing read yet does the bare unknown state stand alone.
        if lane == .outcomeUnknown, let kept {
            return FreeExploreBundlePageReady.screen(state: .idle, failed: false, linkMissing: false, kept: kept)
        }
        return FreeExploreBundlePageReady.screen(state: lane, failed: model.failure != nil, linkMissing: false, kept: kept)
    }
    /// vf-member (12-11): MP free-explore/index.wxml as one column on the flat page black (.bundle-content padding
    /// 0 var(--cy-page-x) var(--cy-space-7)): `bundle-title` / `bundle-note` text between `cy-card`s, not an inset List.
    var body: some View {
        let screen = self.screen
        return ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            switch screen {
            case .error(.stale):
                CYEmptyState(systemImage: "clock.arrow.circlepath", LocalizedStringKey("stale"), tableName: table)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .loading:
                CYSkeleton(variant: .detail, label: "freeExploreBundle.loading").listRowBackground(Color.clear).accessibilityIdentifier("freeBundle.loading")
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .empty:
                CYEmptyState(systemImage: "tray", LocalizedStringKey("empty"), tableName: table)
                    .accessibilityIdentifier("freeBundle.empty")
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .error(.load):
                Section {
                    // R7-MEM-7-2 (MP R11 F-7): with the bundle ledger switched off a refresh cannot change anything, so 刷新 is hidden.
                    CYSectionFailure {
                        errorText
                    } actions: {
                        if !ledgerOff {
                            Button { Task { await model.load() } } label: { text("retry") }
                                .disabled(model.busy).accessibilityIdentifier("freeBundle.reload")
                        }
                    }
                    .accessibilityIdentifier("freeBundle.error")
                }
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .unknown:
                if model.state == .outcomeUnknown {
                    // MP reservePending card: 预约结果确认中 · 重新确认 (secondary).
                    FreeBundleCard {
                        bundleTitle(text("unknown"))
                        Button { Task { await model.recover() } } label: { text("recover") }
                            .buttonStyle(.cy(.secondary))
                            .disabled(model.busy)
                        Button { Task { await model.retryOriginal() } } label: { text("retry") }
                            .buttonStyle(.cy(.text))
                            .disabled(!model.canRetry)
                    }
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else {
                    // Nothing has arrived yet: not an empty shelf and not a price of 0.
                    CYSkeleton(variant: .detail, label: "freeExploreBundle.loading").listRowBackground(Color.clear).accessibilityIdentifier("freeBundle.loading")
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
            case .ready(let facts):
                readyContent(facts)
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          // MP .bundle-content padding: 0 var(--cy-page-x) var(--cy-space-7) (80rpx).
          .padding(.horizontal, CYDS.Space.pageX)
          .padding(.bottom, MemberVF.rpx(80))
        }
        // MP free-explore/index.wxss `page { background: var(--cy-color-bg-page) }`: flat black, no ambient glow.
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: model.state)
        .cyPushedChrome(domain: .player)
        // MP cy-page-title 自由探索权益: the large left title under the bare cy-nav-bar.
        .cyLargePageTitle("participation.freeExploreBundle") // same 自由探索权益 / Free-explore bundle copy
        .privacySensitive()
        .task { await model.load() }
        .refreshable { await model.load() }
        .onChange(of: unitID) { _, _ in offerID = onlyStore(unitID); model.cancelReview() }
        .onChange(of: model.state) { _, _ in closeFormIfLanded() }
        .onChange(of: offerID) { _, _ in model.cancelReview() }
        .onChange(of: date) { _, _ in model.cancelReview() }
        .cySheet(item: Binding(get: { model.review }, set: { if $0 == nil { model.cancelReview() } })) { review in
            CYSheet(verbatim: localized("review"), detents: [.half, .full]) {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    text("notice")
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                        if let number = model.order?.registrationNo.flatMap(Self.shown) {
                            LabeledContent { Text(verbatim: number).monospacedDigit() } label: { text("order") }
                        }
                        if let unit = unitName(review.command.unitId) {
                            LabeledContent { Text(verbatim: unit) } label: { text("unit") }
                        }
                        if let store = storeName(review.command.offerId) {
                            LabeledContent { Text(verbatim: store) } label: { text("offer") }
                        }
                        LabeledContent {
                            HStack(spacing: CYDS.Space.x1) {
                                Text(Date(timeIntervalSince1970: Double(review.command.startAt) / 1_000), style: .date)
                                Text(Date(timeIntervalSince1970: Double(review.command.startAt) / 1_000), style: .time)
                            }
                        } label: { text("date") }
                    }
                    .padding(CYDS.Space.x3)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                }
            } footer: {
                VStack(spacing: CYDS.Space.x2) {
                    CYSubmitButton(LocalizedStringKey(localized("confirm")),
                                   doneTitle: LocalizedStringKey(localized("confirmed")),
                                   phase: reviewSubmitPhase) {
                        Task { await model.confirm(review) }
                    }
                    .disabled(!model.canReserve)
                    CYButton(variant: .secondary, action: { model.cancelReview() }) {
                        text("cancel")
                    }
                }
            }
        }
        // MKT-7-3b: sheets, not pushes, so the read host is not retired while an action is open.
        .cySheet(item: $bundleAction) { action in
            if let host {
                NavigationStack {
                    FreeExploreBundleActionSheet(action: action, host: host, model: model)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                CYTextPill("action.done") { bundleAction = nil }
                                    .accessibilityIdentifier("freeBundle.action.done")
                            }
                        }
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
        // pp9 (12-10): MP quote card (可退金额 · reason · notice) as a tier-2 layered sheet over the bundle page.
        .cyLayeredSheet(isPresented: Binding(get: { refundQuote != nil }, set: { if !$0 { refundQuote = nil } }),
                        detents: [.medium, .large]) {
            if let refundQuote {
                NavigationStack { BundleRefundQuoteView(quote: refundQuote) }
            }
        }
        .onChange(of: bundleAction) { old, new in
            // The bundle may have changed (cancel, swap or review); read it again once the sheet closes.
            if old != nil, new == nil { Task { await model.load() } }
        }
        // A reopened destination must receive a fresh model from its authorized host.
        .onDisappear { model.cancelReview() }
    }
    /// MP `openReserve`: a chapter with one store starts with that store picked (free-explore/index.js:305).
    private func onlyStore(_ id: FreeExploreLaunchID?) -> FreeExploreLaunchID? {
        guard let id, let stores = reserveStores(id), stores.count == 1 else { return nil }
        return stores[0].offerId
    }
    /// The stores of the unit's chapter (MP `chapter.stores`), nil when the unit or chapter is unknown.
    private func reserveStores(_ id: FreeExploreLaunchID) -> [FreeExploreLaunchCatalog.Item.Store]? {
        guard let unit = model.order?.bundle?.units.first(where: { $0.id == id }),
              let item = model.catalog?.items.first(where: { $0.chapterId == unit.chapterId }) else { return nil }
        return item.stores
    }
    /// MP `canReserve`: AVAILABLE and the chapter has at least one store (free-explore-bundle.js:67).
    private func unitCanReserve(_ unit: FreeExploreLaunchOrder.Bundle.Unit) -> Bool {
        unit.status == "AVAILABLE" && !(reserveStores(unit.id) ?? []).isEmpty
    }
    /// MP `预约 {reserveForm.chapterName}`; the unit fallback 权益 N when the chapter has no name.
    private func reserveTitle(_ unit: FreeExploreLaunchOrder.Bundle.Unit, in bundle: FreeExploreLaunchOrder.Bundle) -> Text {
        let number = (bundle.units.firstIndex(where: { $0.id == unit.id }) ?? 0) + 1
        let name: String = chapterName(unit.chapterId) ?? appLocalized("freeBundle.unit.fallback \(number)", locale: locale)
        return Text("reserve.title \(name)", tableName: table)
    }
    /// MP `confirmReserve` clears the form once the reservation is sent; here once it is confirmed.
    private func closeFormIfLanded() {
        if model.state == .confirmed { unitID = nil }
    }
    /// MP `loadQuote` (free-explore/index.js): GET refund-quote, then the quote card; a failure is one inline line.
    private func loadRefundQuote() async {
        guard let host, !quoteBusy else { return }
        quoteBusy = true
        quoteFailed = false
        defer { quoteBusy = false }
        do {
            refundQuote = try await host.readRefundQuote()
        } catch is CancellationError {
            return
        } catch {
            quoteFailed = true
        }
    }
    @ViewBuilder private func readyContent(_ facts: FreeExploreBundlePageReady.Facts) -> some View {
        // MP order (free-explore/index.wxml:10-12): cy-inline-error · notice · 刷新 (secondary), then the catalog.
        if facts.refreshFailed {
            // A failed refresh keeps the last record on screen instead of zeroing it (MP cy-inline-error kind="error").
            CYInlineError(text: errorText).accessibilityIdentifier("freeBundle.error")
                .padding(.bottom, CYDS.Space.x2)
        }
        if facts.saleEnabled == nil {
            bundleNote(text("saleUnknown"))
                .accessibilityIdentifier("freeBundle.saleUnknown")
        }
        if model.state == .confirmed {
            bundleNote(text("confirmed"))
        }
        // pp9 (12-10): MP `cy-btn secondary 刷新` heads the page (hidden when the bundle ledger is off).
        if !ledgerOff {
            Button { Task { await model.load() } } label: { Text("pp9.freeExplore.refresh") }
                .buttonStyle(.cy(.secondary, busy: facts.refreshing))
                .disabled(model.busy)
                .accessibilityIdentifier("freeBundle.refresh")
        }
        // MP order: the catalog (topic name, 暂未开售, chapter cards with stores) comes before the order.
        if let catalog = model.catalog {
            // MP `.bundle-title {{catalog.topicName}}`.
            bundleTitle(catalog.topicName.map { Text(verbatim: $0) } ?? text("catalog"))
                .accessibilityAddTraits(.isHeader)
            // R7-MEM-7-1: MP `暂未开售` note under the topic when the catalog is not on sale.
            if !catalog.saleEnabled {
                bundleNote(Text("freeBundle.catalog.notOnSale"))
                    .accessibilityIdentifier("freeBundle.catalog.notOnSale")
            }
            if catalog.items.isEmpty { CYEmptyState(systemImage: "tray", LocalizedStringKey("empty"), tableName: table) }
            ForEach(catalog.items, id: \.chapterId) { item in
                FreeBundleCard {
                    // R7-MEM-7-1: MP `{name} · 每人N次`, 次数待确认 when the server count is not positive.
                    bundleTitle(Text(verbatim: item.name.map { "\($0) · " } ?? "")
                        + (item.unitsPerHolder > 0 ? Text("freeBundle.catalog.unitsPerHolder \(item.unitsPerHolder)")
                                                   : Text("freeBundle.catalog.unitsUnknown")))
                        .accessibilityElement(children: .combine)
                    if let terms = item.termsMode { bundleNote(Text(verbatim: terms)) }
                    ForEach(item.stores, id: \.offerId) { store in
                        // mp-journey r3: MP `{merchantName} · 可用 / 暂不可用` (free-explore/index.wxml:22); the valid-until date
                        // stays as a second note (the store's own fact, shown once the server sends it).
                        VStack(alignment: .leading, spacing: 0) {
                            bundleNote(Text(verbatim: "\(store.merchantName ?? store.offerId.text) · ")
                                + Text(store.available ? "freeBundle.catalog.storeAvailable" : "freeBundle.catalog.storeUnavailable"))
                            if let end = store.validEnd {
                                bundleNote(Text(verbatim: LocaleDisplay.civil(end, locale: locale)).monospacedDigit())
                            }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("freeBundle.catalog.store.\(store.offerId.text)")
                    }
                }
            }
        }
        if let order = model.order, let bundle = order.bundle {
            // MP order: 订单号 · 支付 / 报名 line · refund hold. mp-journey r3 (sweep 21:20): drawn only when it has a row.
            if Self.orderSectionHasRows(order, paidAmountKnown: facts.paidAmountText != "—") {
                if let number = order.registrationNo {
                    // MP `.bundle-title 订单号 {registrationNo}`.
                    bundleTitle(Text("mp.passOrder.number") + Text(verbatim: " ") + Text(verbatim: number).monospacedDigit())
                        .textSelection(.enabled)
                        .accessibilityIdentifier("freeBundle.order.number")
                }
                // mp-journey r3 (sweep 19:15): the MP page has no 实付金额 line; show it only once the amount is known.
                if facts.paidAmountText != "—" {
                    bundleNote(text("paidAmount") + Text(verbatim: " ")
                        + Text(verbatim: LocaleDisplay.yuanAmounts(in: facts.paidAmountText, locale: locale)).monospacedDigit())
                        .accessibilityIdentifier("freeBundle.paidAmount")
                }
                // MKT-7-3: MP `支付：{paymentText} · 报名：{registrationText}`; hidden while neither status has arrived.
                if order.paymentStatus != nil || order.registrationStatus != nil {
                    bundleNote(Text("freeBundle.order.statusLine \(Self.paymentText(order.paymentStatus, locale: locale)) \(Self.registrationText(order.registrationStatus, locale: locale))"))
                        .accessibilityIdentifier("freeBundle.order.statusLine")
                }
                // MKT-7-3: MP refund-hold cy-card under the order line. It does not start a refund.
                if let hold = bundle.refundHold, let title = Self.refundHoldTitle(hold.state) {
                    FreeBundleCard { bundleTitle(title) }
                        .accessibilityIdentifier("freeBundle.refundHold")
                }
            }
            // MKT-7-3: one MP cy-card per unit (`{chapter} · {statusText}`), chapter content, 有效期至, 预约 / 更换商家.
            ForEach(Array(bundle.units.enumerated()), id: \.element.id) { index, unit in
                FreeBundleCard {
                    VStack(alignment: .leading, spacing: 0) {
                        bundleTitle(Text(verbatim: "\(chapterName(unit.chapterId) ?? appLocalized("freeBundle.unit.fallback \(index + 1)", locale: locale)) · ")
                            + Self.statusText(unit.status, locale: locale))
                            .accessibilityElement(children: .combine)
                        let content = bundle.chapterContent(chapterID: unit.chapterId).trimmingCharacters(in: .whitespacesAndNewlines)
                        if !content.isEmpty {
                            bundleNote(Text(verbatim: content))
                                .accessibilityIdentifier("freeBundle.unit.content.\(unit.id.text)")
                        }
                        if let validTo = unit.validTo?.trimmingCharacters(in: .whitespacesAndNewlines), !validTo.isEmpty {
                            bundleNote(Text("unit.validTo \(validTo)", tableName: table).monospacedDigit())
                                .accessibilityIdentifier("freeBundle.unit.validTo.\(unit.id.text)")
                        }
                    }
                    .accessibilityIdentifier("freeBundle.unit.\(unit.id.text)")
                    // MP free-explore/index.wxml:43 预约 (secondary) on a reservable unit: opens the 预约 {chapter} form below.
                    if unitCanReserve(unit), model.state != .outcomeUnknown {
                        Button { unitID = unit.id } label: { text("reserve") }
                            .buttonStyle(.cy(.secondary))
                            .disabled(model.busy || unitID == unit.id)
                            .accessibilityIdentifier("freeBundle.unit.reserve.\(unit.id.text)")
                    }
                    // MP free-explore/index.wxml:44 更换商家 (secondary) on RESERVED / AVAILABLE units.
                    if unit.status == "RESERVED" || unit.status == "AVAILABLE", offers(.exitSwap) {
                        Button { bundleAction = .exitSwap } label: { Text("freeBundle.action.exitSwap") }
                            .buttonStyle(.cy(.secondary))
                            .disabled(model.busy)
                            .accessibilityIdentifier("freeBundle.unit.exitSwap.\(unit.id.text)")
                    }
                }
            }
            // pp9 (12-10): MP 已使用的商家 (free-explore/index.wxml:47-50), one 商家评价 per fulfilled merchant, before 预约记录.
            if !bundle.fulfilledMerchants.isEmpty, offers(.review) {
                bundleTitle(Text("pp9.freeExplore.usedMerchants"))
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(bundle.fulfilledMerchants.enumerated()), id: \.offset) { _, merchant in
                    Button { bundleAction = .review } label: { Text("freeBundle.action.review") }
                        .buttonStyle(.cy(.secondary))
                        .disabled(model.busy)
                        .accessibilityIdentifier("freeBundle.fulfilled.review.\(merchant.merchantId.text)")
                }
            }
            // MP 预约记录: `.bundle-title`, cy-empty 暂无预约记录 when empty, one cy-card per reservation.
            bundleTitle(Text("reservations.title", tableName: table))
                .accessibilityAddTraits(.isHeader)
            if bundle.reservations.isEmpty {
                CYEmptyState(systemImage: "tray", LocalizedStringKey("reservationsEmpty"), tableName: table,
                             messageIdentifier: "freeBundle.reservations.empty")
            }
            ForEach(bundle.reservations, id: \.id) { reservation in
                FreeBundleCard {
                    // MP `{shopName || chapterName || 预约} · {statusText}` over the start time.
                    VStack(alignment: .leading, spacing: 0) {
                        bundleTitle(Text(verbatim: "\(reservationHeading(reservation, bundle: bundle)) · \(Self.statusString(reservation.status, locale: locale))"))
                        bundleNote(Text(verbatim: Self.startAtText(reservation.startAt, locale: locale)))
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("freeBundle.reservation.\(reservation.id.text)")
                    // BOOKED only. Each button opens the quote → confirm form (BundleCancelView) with its own
                    // useWaiver; no refund is sent here. MP free-explore/index.wxml (de13d8e3): two secondary
                    // buttons, 取消预约 (data-waiver false) then 使用每月免费取消 (data-waiver true), in a wrapping
                    // `.bundle-actions` row (gap var(--cy-space-2), margin var(--cy-space-3) 0).
                    if reservation.canCancel {
                        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                            Button { bundleAction = .cancel(reservation.id, useWaiver: false) } label: {
                                Text("reservation.cancel", tableName: table)
                            }
                            .buttonStyle(.cy(.secondary))
                            .disabled(!offers(.cancel) || model.busy)
                            .accessibilityIdentifier("freeBundle.reservation.canCancel.\(reservation.id.text)")
                            Button { bundleAction = .cancel(reservation.id, useWaiver: true) } label: {
                                Text("reservation.monthlyWaiver", tableName: table)
                            }
                            .buttonStyle(.cy(.secondary))
                            .disabled(!offers(.cancel) || model.busy)
                            .accessibilityIdentifier("freeBundle.reservation.waiver.\(reservation.id.text)")
                        }
                        .padding(.vertical, CYDS.Space.x3)
                    }
                    // MKT-7-3b: MP free-explore/index.wxml:62 商家评价 (secondary).
                    if offers(.review) {
                        Button { bundleAction = .review } label: { Text("freeBundle.action.review") }
                            .buttonStyle(.cy(.secondary))
                            .accessibilityIdentifier("freeBundle.reservation.review.\(reservation.id.text)")
                    }
                }
            }
            // MP free-explore/index.wxml:65-68 reservePending card: 预约结果确认中 · 重新确认, after 预约记录, before the form.
            if model.state == .outcomeUnknown {
                FreeBundleCard {
                    bundleTitle(text("unknown"))
                    Button { Task { await model.recover() } } label: { text("recover") }
                        .buttonStyle(.cy(.secondary))
                        .disabled(model.busy)
                        .accessibilityIdentifier("freeBundle.reservePending.recover")
                    Button { Task { await model.retryOriginal() } } label: { text("retry") }
                        .buttonStyle(.cy(.text))
                        .disabled(!model.canRetry)
                        .accessibilityIdentifier("freeBundle.reservePending.retry")
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("freeBundle.reservePending")
            }
            // MP reserve form cy-card (after 预约记录), only after 预约 on a unit: 预约 {chapter} · store · 日期 · 时间 · 确认预约.
            // mp-journey r3 (ADA 1128 t5-free-explore): no standing chapter picker or step counter (not on the MP page),
            // and date and time are two compact pickers so neither chip is clipped at 375 pt.
            if model.state != .outcomeUnknown, let unitID, let unit = bundle.units.first(where: { $0.id == unitID }), let stores = reserveStores(unitID) {
                FreeBundleCard {
                    bundleTitle(reserveTitle(unit, in: bundle))
                        .accessibilityAddTraits(.isHeader)
                    Picker(selection: $offerID) {
                        text("choose").tag(FreeExploreLaunchID?.none)
                        ForEach(stores, id: \.offerId) { store in
                            Text(verbatim: store.merchantName ?? store.offerId.text).tag(FreeExploreLaunchID?.some(store.offerId))
                        }
                    } label: { text("offer") }
                    .cyText(.meta)
                    DatePicker(selection: $date, in: Date()..., displayedComponents: .date) { text("reserve.day") }
                        .datePickerStyle(.compact)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                    DatePicker(selection: $date, in: Date()..., displayedComponents: .hourAndMinute) { text("reserve.time") }
                        .datePickerStyle(.compact)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                    // MP `cy-btn variant="primary"` 确认预约: the page's one white primary.
                    Button {
                        guard let offerID else { return }
                        let millis = date.timeIntervalSince1970 * 1_000
                        guard millis.isFinite, millis > 0, millis < Double(Int64.max) else { return }
                        model.prepare(unitID: unitID, offerID: offerID, startAt: Int64(millis))
                    } label: { text("review") }
                    .buttonStyle(.cy(.primary))
                    .disabled(!model.canReserve || offerID == nil)
                    .accessibilityIdentifier("freeBundle.reserve.confirm")
                    if !model.canReserve { bundleNote(text("disabled")) }
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("freeBundle.reserve.form")
            }
            if bundle.exitCases.contains(where: { Self.exitCaseTitle($0.decision) != nil }) {
                // MP `.bundle-title 售后记录`, then one cy-card per case with a `.bundle-note` line.
                bundleTitle(Text("exitCases.title", tableName: table))
                    .accessibilityAddTraits(.isHeader)
                ForEach(bundle.exitCases, id: \.id) { item in
                    if let line = Self.exitCaseTitle(item.decision) {
                        FreeBundleCard { bundleNote(line) }
                            .accessibilityIdentifier("freeBundle.exitCase.\(item.id.text)")
                    }
                }
            }
            // pp9 (12-10): MP 查看可退金额 (secondary) closes the order block (after 售后记录). Same route gate as the 套餐 hub.
            if offers(.refundQuote) {
                Button { Task { await loadRefundQuote() } } label: { Text("pp9.freeExplore.viewRefundQuote") }
                    .buttonStyle(.cy(.secondary, busy: quoteBusy))
                    .disabled(quoteBusy || model.busy)
                    .accessibilityIdentifier("freeBundle.refundQuote")
                if quoteFailed {
                    CYInlineError(text: Text("pp9.freeExplore.quoteFailed"), retryTitle: nil)
                        .accessibilityIdentifier("freeBundle.refundQuote.error")
                        .padding(.top, CYDS.Space.x2)
                }
            }
        } else if model.order != nil {
            // MP free-explore/index.wxml:36 `cy-empty kind="empty" 这笔订单没有套票权益`.
            CYEmptyState(systemImage: "ticket", LocalizedStringKey("legacy"), tableName: table)
                .accessibilityIdentifier("freeBundle.legacy")
        }
    }

    /// MP `.bundle-title`: var(--cy-type-card-title), regular, text-primary, margin var(--cy-space-3) 0.
    private func bundleTitle(_ title: Text) -> some View {
        title
            .cyText(.cardTitle, weight: .regular)
            .foregroundStyle(CYDS.Tone.text)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, CYDS.Space.x3)
    }

    /// MP `.bundle-note`: var(--cy-type-label) (24rpx, regular), text-secondary, line-height 1.6, margin var(--cy-space-2) 0.
    private func bundleNote(_ note: Text) -> some View {
        note
            .cyText(.meta)
            .foregroundStyle(CYDS.Tone.text2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, CYDS.Space.x2)
    }

    /// MP reservation title: shop name, otherwise the chapter, otherwise 预约.
    private func reservationHeading(_ reservation: FreeExploreLaunchReservation, bundle: FreeExploreLaunchOrder.Bundle) -> String {
        let chapter = bundle.chapters.first { $0.chapterId == reservation.chapterId }?.name
        return Self.reservationHeading(shopName: bundle.shopName(offerID: reservation.offerId), chapterName: chapter, locale: locale)
    }

    static func reservationHeading(shopName: String, chapterName: String?, locale: Locale) -> String {
        let shop = shopName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !shop.isEmpty { return shop }
        let chapter = chapterName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !chapter.isEmpty { return chapter }
        return String(localized: LocalizedStringResource("reservation.untitled", table: "FreeExploreBundleLaunch", locale: locale))
    }

    /// MP `refundHold.text`. An unknown state stays off the card. Nothing here sends a refund.
    static func refundHoldTitle(_ state: String) -> Text? {
        switch state {
        case "PREPARED": return Text("refundHold.PREPARED", tableName: "FreeExploreBundleLaunch")
        case "BOUND": return Text("refundHold.BOUND", tableName: "FreeExploreBundleLaunch")
        case "APPROVED": return Text("refundHold.APPROVED", tableName: "FreeExploreBundleLaunch")
        case "SUCCEEDED": return Text("refundHold.SUCCEEDED", tableName: "FreeExploreBundleLaunch")
        case "ZERO_CASH_COMPLETED": return Text("refundHold.ZERO_CASH_COMPLETED", tableName: "FreeExploreBundleLaunch")
        case "REJECTED_HELD": return Text("refundHold.REJECTED_HELD", tableName: "FreeExploreBundleLaunch")
        case "MANUAL_REVIEW_HELD": return Text("refundHold.MANUAL_REVIEW_HELD", tableName: "FreeExploreBundleLaunch")
        case "RECONCILIATION_REQUIRED": return Text("refundHold.RECONCILIATION_REQUIRED", tableName: "FreeExploreBundleLaunch")
        default: return nil
        }
    }

    /// MP exit-case line. Unknown decisions stay off the 售后记录 card. Nothing here sends a refund.
    static func exitCaseTitle(_ decision: String) -> Text? {
        switch decision {
        case "SWAP_CONSENTED": return Text("exitCase.SWAP_CONSENTED", tableName: "FreeExploreBundleLaunch")
        case "REFUND_UNFULFILLED": return Text("exitCase.REFUND_UNFULFILLED", tableName: "FreeExploreBundleLaunch")
        default: return nil
        }
    }

    /// MP `free-explore-bundle.js` STATES (units and reservations share one table). Unknown is an em dash.
    private static let knownStatuses: Set<String> = ["AVAILABLE", "RESERVED", "REDEEMED", "FORFEITED", "HELD", "REFUND_PENDING",
        "REFUNDED", "BOOKED", "CANCELLED", "WAIVED", "LATE_CANCELLED", "NO_SHOW", "FULFILLED", "MERCHANT_EXITED"]
    /// MKT-7-3: MP free-explore-bundle.js:20 shows `String(row.startAt)`. Epoch milliseconds become a China-time
    /// date and time; any other text stays as the server sent it.
    static func startAtText(_ raw: String, locale: Locale) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.allSatisfy(\.isASCII), trimmed.allSatisfy(\.isNumber),
              let millis = Int64(trimmed), millis > 0 else { return trimmed.isEmpty ? "—" : trimmed }
        var style = Date.FormatStyle(date: .abbreviated, time: .shortened).locale(locale)
        if let zone = TimeZone(identifier: "Asia/Shanghai") { style.timeZone = zone }
        return Date(timeIntervalSince1970: Double(millis) / 1_000).formatted(style)
    }
    /// `locale` is the in-app language (Settings › Language), so a status never falls back to the system language.
    static func statusString(_ raw: String, locale: Locale = .current) -> String {
        knownStatuses.contains(raw) ? appLocalized(String.LocalizationValue("freeBundle.status." + raw), locale: locale) : "—"
    }
    static func statusText(_ raw: String, locale: Locale = .current) -> Text { Text(verbatim: statusString(raw, locale: locale)) }
    /// MP `paymentText`: 0 待支付 · 1 支付中 · 2 已支付 · 3 支付失败 · 4 已退款, else 支付状态确认中.
    static func orderSectionHasRows(_ order: FreeExploreLaunchOrder, paidAmountKnown: Bool) -> Bool {
        if order.registrationNo != nil || paidAmountKnown { return true }
        if order.paymentStatus != nil || order.registrationStatus != nil { return true }
        if let hold = order.bundle?.refundHold, refundHoldTitle(hold.state) != nil { return true }
        return false
    }
    static func paymentText(_ status: Int?, locale: Locale = .current) -> String {
        guard let status, (0...4).contains(status) else { return appLocalized("freeBundle.payment.unknown", locale: locale) }
        return appLocalized(String.LocalizationValue("freeBundle.payment." + String(status)), locale: locale)
    }
    /// MP `registrationText`: 1 待支付 · 2 报名成功 · 3 已取消 · 4 已过期, else 报名状态确认中.
    static func registrationText(_ status: Int?, locale: Locale = .current) -> String {
        guard let status, (1...4).contains(status) else { return appLocalized("freeBundle.registration.unknown", locale: locale) }
        return appLocalized(String.LocalizationValue("freeBundle.registration." + String(status)), locale: locale)
    }
}

/// MP `cy-card` (components/cy/card): `--cy-comp-card-bg` (elevated) fill, 32rpx radius, 32rpx padding and a 1rpx
/// top inset highlight `--cy-comp-card-highlight` rgba(255,255,255,.08). The MP stacks these with no gap between them.
private struct FreeBundleCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        VStack(alignment: .leading, spacing: 0) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x4)
            .background(CYDS.Tone.card, in: shape)
            .overlay {
                // MP tokens.wxss:487 --cy-comp-card-highlight rgba(255,255,255,.08), inset 0 1rpx 0.
                shape
                    .strokeBorder(LinearGradient(stops: [.init(color: MemberVF.rgba(255, 255, 255, 0.08), location: 0),
                                                         .init(color: .clear, location: 0.04)],
                                                 startPoint: .top, endPoint: .bottom),
                                  lineWidth: MemberVF.rpx(1))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}
