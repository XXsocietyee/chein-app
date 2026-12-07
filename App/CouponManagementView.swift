import SwiftUI

@MainActor final class CouponManagementScreenModel: ObservableObject {
    let core: CouponManagementCoordinator
    @Published var revision = 0
    @Published var working = false
    private var operationID: UUID?
    init(_ core: CouponManagementCoordinator) { self.core = core }
    func update(_ value: CouponManagementDraft) { core.change(value); revision += 1 }
    func run(_ work: @escaping () async -> Void) {
        guard !working else { return }
        let id = UUID(); operationID = id; working = true
        Task { await work(); guard operationID == id else { return }; working = false; revision += 1 }
    }
    func cancelReview() { operationID = nil; core.cancelReview(); working = false; revision += 1 }
    func synchronize() { operationID = nil; core.synchronize(); working = false; revision += 1 }
}
/// Add only at the existing merchant published-coupon entry. The host owns feature visibility.
@MainActor struct CouponManagementView: View {
    @Environment(\.locale) private var locale
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.rootSignIn) private var rootSignIn
    @StateObject private var model: CouponManagementScreenModel
    let sessionKey: CouponManagementSession?
    let isSourceVisible: Bool
    /// R7-MEM-10-1: `coupon/coupon?scope=MERCHANT` (merchant marketing) lists the shop's coupons; the bare page is the player's own list.
    let scope: CouponPublishListScope
    /// MKT-10-5 (MP `merchant-no-permission.js`): a merchant member gets 返回 on the refused state; anyone else gets 申请入驻.
    let isMerchantMember: Bool
    /// MKT-10-1: the merchant-scope 累计领取 / 累计核销 read. Nil (fixtures, player scope) shows no tiles.
    let loadSummary: (@MainActor () async -> MerchantCouponSummary?)?
    @State private var creating = false
    @State private var summary: MerchantCouponSummary?
    @State private var openingWallet = false
    @State private var detailItem: CouponManagementDetailItem?
    @Environment(\.dismiss) private var dismiss
    @QuestifyReduceMotion private var reduceMotion
    init(coordinator: CouponManagementCoordinator, sessionKey: CouponManagementSession?, isSourceVisible: Bool = false,
         scope: CouponPublishListScope = .merchant, isMerchantMember: Bool? = nil,
         loadSummary: (@MainActor () async -> MerchantCouponSummary?)? = nil) {
        _model = StateObject(wrappedValue: CouponManagementScreenModel(coordinator)); self.sessionKey = sessionKey; self.isSourceVisible = isSourceVisible
        self.scope = scope
        // MP `coupon.js:117`: the merchant scope counts as a merchant view.
        self.isMerchantMember = scope == .merchant || (isMerchantMember ?? false)
        self.loadSummary = scope == .merchant ? loadSummary : nil
    }
    var body: some View {
        Group {
            if !isSourceVisible { ContentUnavailableView("couponManagement.unavailable", systemImage: "ticket") }
            // mp-states r3: MP coupon.wxml:3 cy-access-gate kind="login" = the global 登录, not a dead end.
            else if sessionKey == nil {
                ContentUnavailableView {
                    Label("couponManagement.signIn", systemImage: "person.crop.circle")
                } actions: { CYStateActions {
                    if let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch) {
                        Button("mp.common.signIn", action: signIn)
                            .buttonStyle(.cy(.primary))
                            .accessibilityIdentifier("couponManagement.signIn")
                    }
                } }
            }
            // MKT-10-5: a refused read is the MP no-permission state with one way out (coupon.wxml:10): 返回 for a
            // merchant member; MP wave2 e0b7900d: 查看我的优惠券 (member coupon wallet) for anyone else.
            else if model.core.issue == .forbidden, model.core.rows.isEmpty, !model.core.loading, !model.working {
                ContentUnavailableView {
                    Label("couponManagement.denied", systemImage: "exclamationmark.triangle")
                } actions: { CYStateActions {
                    Button(denyAction.title, action: denyAction.action)
                        .buttonStyle(.cy(.primary))
                        .accessibilityIdentifier("couponManagement" + (isMerchantMember ? ".denied.back" : ".denied.apply"))
                } }
                .accessibilityIdentifier("couponManagement.denied")
            }
            // coupon.wxml:11 cy-error title 优惠券加载失败, sub errorMsg, retry 重试.
            // coupon.js:188 服务返回异常，请稍后再试; coupon.js:193 网络异常，请重试.
            else if let issue = model.core.issue, model.core.rows.isEmpty, !model.core.loading, !model.working,
                    CouponListFailureCopy.isReadFailure(issue) {
                ContentUnavailableView {
                    Label {
                        Text(verbatim: CouponListFailureCopy.title(locale))
                    } icon: {
                        Image(systemName: "exclamationmark.circle")
                    }
                } description: {
                    Text(verbatim: CouponListFailureCopy.detail(issue, locale: locale))
                } actions: { CYStateActions {
                    Button {
                        Task {
                            model.core.publishListScope = scope
                            await model.core.load()
                            model.revision += 1
                            await refreshSummary()
                        }
                    } label: { Text("wallet.retry") }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("couponManagement.retry")
                } }
                .accessibilityIdentifier("couponManagement.loadFailed")
            }
            else {
                ScrollView {
                    VStack(spacing: CYDS.Space.x4) {
                        CouponManagementNotice(model: model, surface: .list)
                        if model.core.canRecoverCommands {
                            CYGroupedSectionCard {
                                Button("couponManagement.checkPendingResults") { model.run { await model.core.recoverPendingCommands() } }
                                    .buttonStyle(.cy(.secondary))
                                    .disabled(model.working).accessibilityIdentifier("couponManagement.recover")
                            }
                        }
                        Text("couponManagement.chinaTime")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, CYDS.Space.pageX)
                        // MKT-10-1 (BL-77): 累计领取 / 累计核销, merchant scope only; hidden with no coupons or a failed read.
                        if let summary {
                            MerchantCouponSummaryTilesView(summary: summary)
                                .padding(.horizontal, CYDS.Space.pageX)
                                .accessibilityElement(children: .combine)
                                .accessibilityIdentifier("couponManagement.summary")
                        }
                        // k60 #131 (P42): first read is the coupon-card skeleton; a re-read over kept rows stays the inline busy row (P10).
                        if (model.working || model.core.loading) && model.core.rows.isEmpty {
                            CYSkeleton(variant: .card, label: "couponManagement.loading")
                                .padding(.horizontal, CYDS.Space.pageX)
                                .accessibilityIdentifier("couponManagement.loading")
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        } else if model.working || model.core.loading {
                            ProgressView { Text("couponManagement.loading") }
                                .frame(maxWidth: .infinity)
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        }
                        // A failed read is an error notice above, not an empty list.
                        else if model.core.rows.isEmpty, model.core.issue == nil {
                            ContentUnavailableView("couponManagement.empty", systemImage: "tray")
                                .padding(.top, CYDS.Space.x6)
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        }
                        if !model.core.rows.isEmpty {
                            LazyVStack(spacing: CYDS.Space.x3) {
                                ForEach(model.core.rows) { row in
                                    // MKT-10-3: MP coupon/coupon.wxml:46 opens 优惠券详情 in a `cy-sheet`, not a page.
                                    CYGroupedSectionCard {
                                        Button {
                                            detailItem = CouponManagementDetailItem(id: row.id)
                                        } label: {
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(row.name ?? appLocalized("couponManagement.coupon", locale: locale))
                                                    .cyText(.cardTitle)
                                                    .foregroundStyle(CYDS.Tone.text)
                                                Text(LocalizedStringKey(row.typeKey))
                                                    .cyText(.meta)
                                                    .foregroundStyle(CYDS.Tone.text2)
                                                // Mini-program coupon list row: description (fallback copy) and remaining stock.
                                                if let text = row.description, !text.isEmpty {
                                                    Text(verbatim: text).cyText(.meta).foregroundStyle(CYDS.Tone.text)
                                                } else {
                                                    Text("couponManagement.noDescription").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                                                }
                                                // Unknown remaining stock is an em dash; a literal 0 stays 0.
                                                LabeledContent("couponManagement.remaining", value: CouponInfoCount.display(row.remaining))
                                                    .cyText(.meta).monospacedDigit()
                                                if row.state != .active {
                                                    Label {
                                                        Text(LocalizedStringKey(row.state.key))
                                                    } icon: {
                                                        Image(systemName: row.state == .invalidated || row.state == .stopped ? "xmark.circle.fill" : "minus.circle.fill")
                                                            .foregroundStyle(row.state == .invalidated || row.state == .stopped ? Color.red : Color.secondary)
                                                    }
                                                    .cyText(.caption)
                                                    .foregroundStyle(CYDS.Tone.text2)
                                                }
                                                if let start = CouponValidityTime.display(row.startTime), let end = CouponValidityTime.display(row.endTime) {
                                                    Text("\(start) – \(end)")
                                                        .cyText(.caption)
                                                        .monospacedDigit()
                                                        .foregroundStyle(CYDS.Tone.text2)
                                                } else if let start = CouponValidityTime.display(row.startTime) {
                                                    Text("\(start) –")
                                                        .cyText(.caption)
                                                        .monospacedDigit()
                                                        .foregroundStyle(CYDS.Tone.text2)
                                                } else if let end = CouponValidityTime.display(row.endTime) {
                                                    Text("– \(end)")
                                                        .cyText(.caption)
                                                        .monospacedDigit()
                                                        .foregroundStyle(CYDS.Tone.text2)
                                                }
                                            }
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("couponManagement.definition.\(row.id.value)")
                                    }
                                }
                            }
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        }
                    }
                    .padding(.top, CYDS.Space.x3)
                    .padding(.bottom, CYDS.Space.x8)
                }
                .background(CYDS.Tone.bg)
                .cyMotion(.smooth, value: model.core.loading)
                .cyMotion(.smooth, value: model.core.rows.count)
                .refreshable {
                    model.core.publishListScope = scope; await model.core.load(); model.revision += 1
                    await refreshSummary()
                }
                .toolbar {
                    // Hidden, not disabled, when publishing is not available for this account.
                    if model.core.canReviewPublish {
                        ToolbarItem(placement: .primaryAction) {
                            Button { creating = true } label: { Label("couponManagement.create", systemImage: "plus") }
                                .disabled(model.working).accessibilityIdentifier("couponManagement.create")
                        }
                    }
                }
            }
        }
        .merchantM02Page()
        // R8-MEM-10-2: MP coupon.js:115-121, theme-merchant only for a merchant view; the player's own list is dark.
        .themeDomain(isMerchantMember ? .merchant : .player)
        .cyPageTitle("couponManagement.title")
        .task(id: sessionKey) {
            model.synchronize(); creating = false
            model.core.publishListScope = scope
            summary = nil
            if isSourceVisible, sessionKey != nil {
                await model.core.load(); model.revision += 1
                await refreshSummary()
            }
        }
        .navigationDestination(isPresented: $openingWallet) {
            MPReviewedPageScreen(page: "subpackageMember/coupon-wallet/index", query: [:])
        }
        .cySheet(item: $detailItem) { item in
            NavigationStack {
                CouponManagementDetailView(model: model, id: item.id, scope: scope)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            CYTextPill("action.done") { detailItem = nil }
                                .accessibilityIdentifier("couponManagement.detail.done")
                        }
                    }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .cySheet(isPresented: $creating) {
            NavigationStack { CouponManagementEditor(model: model) }
                .themeDomain(.topicEditor)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .onChange(of: sessionKey) { _, _ in creating = false; detailItem = nil; model.synchronize() }
        .onChange(of: isSourceVisible) { _, visible in if !visible { creating = false; detailItem = nil; model.core.leave(); model.revision += 1 } }
        .cyDomainScreen(.merchant)
    }
}
extension CouponManagementView {
    fileprivate var denyAction: (title: LocalizedStringKey, action: () -> Void) {
        // MP wave2 e0b7900d (coupon.wxml:10, coupon.js:202-213): a merchant member gets 返回; anyone else gets
        // 查看我的优惠券, which opens the member coupon wallet (replaces 申请入驻 and the Release 返回 fallback).
        if isMerchantMember { return (title: LocalizedStringKey("couponManagement.back"), action: { dismiss() }) }
        return (title: LocalizedStringKey("couponManagement.forbidden.myCoupons"), action: { openingWallet = true })
    }
    /// MP `loadSummary`: silent, merchant scope only, never blocks the list. A stale reply is dropped.
    fileprivate func refreshSummary() async {
        guard let loadSummary else { summary = nil; return }
        let key = sessionKey
        let value = await loadSummary()
        guard key == sessionKey, !Task.isCancelled else { return }
        summary = value
    }
}
/// Live coupon list failure (`coupon/coupon.wxml:11`, `coupon.js:188` and `:193`).
enum CouponListFailureCopy {
    static func isReadFailure(_ issue: CouponManagementError) -> Bool {
        switch issue {
        case .invalid, .malformed, .unavailable, .storage, .server: return true
        case .signedOut, .changed, .forbidden, .locked: return false
        }
    }
    static func title(_ locale: Locale) -> String {
        ChannelCopy.text("优惠券加载失败", "Couldn't load coupons", locale: locale)
    }
    static func detail(_ issue: CouponManagementError, locale: Locale) -> String {
        switch issue {
        case .malformed, .server:
            return ChannelCopy.text("服务返回异常，请稍后再试", "The service returned something unexpected. Try again later.", locale: locale)
        default:
            return ChannelCopy.text("网络异常，请重试", "Network error. Try again.", locale: locale)
        }
    }
}

private enum CouponManagementNoticeSurface: String { case list, detail, editor }
@MainActor private struct CouponManagementNotice: View {
    @ObservedObject var model: CouponManagementScreenModel
    let surface: CouponManagementNoticeSurface
    private var hasNotice: Bool {
        model.core.canSimulate || model.core.recoveryFinished || model.core.issue != nil ||
        model.core.serverMessage != nil || model.core.simulated || model.core.acknowledged
    }
    var body: some View {
        if hasNotice {
            CYGroupedSectionCard {
                if model.core.canSimulate { Text("couponManagement.synthetic").cyText(.meta).foregroundStyle(CYDS.Tone.text2) }
                if model.core.recoveryFinished { Text("couponManagement.recoveryFinished").cyText(.body) }
                if let issue = model.core.issue { Text(LocalizedStringKey(issue.messageKey)).cyText(.body).accessibilityIdentifier("couponManagement.notice.\(surface.rawValue).issue") }
                if let issue = model.core.issue, case .server(let message) = issue { Text(message).cyText(.meta).foregroundStyle(CYDS.Tone.text2) }
                if let message = model.core.serverMessage { Text(message).cyText(.meta).foregroundStyle(CYDS.Tone.text2).accessibilityIdentifier("couponManagement.notice.\(surface.rawValue).serverMessage") }
                if model.core.simulated { Text("couponManagement.simulated").cyText(.meta).foregroundStyle(CYDS.Tone.text2) }
                if model.core.acknowledged {
                    Text(LocalizedStringKey(model.core.verifiedRecord == nil ? "couponManagement.readbackPending" : "couponManagement.readbackVerified"))
                        .cyText(.meta)
                        .accessibilityIdentifier("couponManagement.notice.\(surface.rawValue).readback")
                }
            }
        }
    }
}
/// MKT-10-3: the coupon the 优惠券详情 sheet shows.
private struct CouponManagementDetailItem: Identifiable {
    let id: CouponDefinitionID
}

@MainActor private struct CouponManagementDetailView: View {
    @Environment(\.locale) private var locale
    @QuestifyReduceMotion private var reduceMotion
    @ObservedObject var model: CouponManagementScreenModel
    let id: CouponDefinitionID
    let scope: CouponPublishListScope
    var body: some View {
        ScrollView {
            VStack(spacing: CYDS.Space.x4) {
                CouponManagementNotice(model: model, surface: .detail)
                if let row = model.core.rows.first(where: { $0.id == id }) {
                    CYGroupedSectionCard {
                        Text(row.name ?? appLocalized("couponManagement.coupon", locale: locale))
                            .cyText(.sectionTitle, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text)
                        Text(row.description.flatMap({ $0.isEmpty ? nil : $0 }) ?? appLocalized("couponManagement.noDescription", locale: locale))
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text2)
                        Divider().overlay(CYDS.Tone.hairline)
                        LabeledContent("couponManagement.status") { Text(LocalizedStringKey(row.state.key)) }
                        LabeledContent("couponManagement.type") { Text(LocalizedStringKey(row.typeKey)) }
                        LabeledContent("couponManagement.start", value: CouponValidityTime.display(row.startTime) ?? "—")
                        LabeledContent("couponManagement.end", value: CouponValidityTime.display(row.endTime) ?? "—")
                        Text("couponManagement.chinaTime").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                    }
                    if let code = row.publishedBatchCode {
                        CYGroupedSectionCard("couponManagement.batchCode.title") {
                            Text(verbatim: code).monospaced().privacySensitive()
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                                .accessibilityIdentifier("couponManagement.batchCode.value")
                        }.accessibilityIdentifier("couponManagement.batchCode.section")
                    }
                    CYGroupedSectionCard("couponManagement.counts") {
                        count("couponManagement.published", row.publishCount)
                        count("couponManagement.received", row.receiveCount)
                        count("couponManagement.used", row.useCount)
                        count("couponManagement.remaining", row.remaining)
                        count("couponManagement.perLimit", row.perLimit)
                        // Owner decision 9: two decimals through `MoneyDisplay`; unknown stays the em dash.
                        LabeledContent("couponManagement.amount", value: CouponInfoAmount.from(row.amount).literal.map { MoneyDisplay.plain($0) } ?? CouponInfoAmount.unknownDisplay)
                        LabeledContent("couponManagement.currency", value: row.currency ?? "—")
                    }
                    CYGroupedSectionCard {
                        Text("couponManagement.stopPolicy").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        if row.state.canStop {
                            Button("couponManagement.reviewStop", role: .destructive) { model.run { await model.core.prepareStop(id) } }
                                .buttonStyle(.cy(.destructive))
                                .disabled(model.working || !model.core.canReviewStop).accessibilityIdentifier("couponManagement.stop.review")
                        }
                    }
                    if let review = model.core.review { CouponManagementReviewSection(model: model, review: review) }
                } else if model.working {
                    CYSkeleton(variant: .detail, label: "couponManagement.loading")
                        .padding(.horizontal, CYDS.Space.pageX)
                        .accessibilityIdentifier("couponManagement.detail.loading")
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else {
                    CYGroupedSectionCard {
                        Text("couponManagement.unavailable").cyText(.body).foregroundStyle(CYDS.Tone.text2)
                    }
                }
            }
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg)
        .cyMotion(.smooth, value: model.working)
        .merchantM02Page()
        .cyPageTitle("couponManagement.detail")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { model.run { model.core.publishListScope = scope; await model.core.load() } } label: { Label("couponManagement.refresh", systemImage: "arrow.clockwise") }
                    .disabled(model.working)
            }
        }
        .task { model.core.publishListScope = scope; await model.core.load(); model.revision += 1 }
        .onDisappear { model.cancelReview() }
        .themeDomain(.merchant)
    }
    private func count(_ key: LocalizedStringKey, _ value: Int?) -> some View { LabeledContent(key, value: CouponInfoCount.display(value)) }
}
@MainActor private struct CouponManagementEditor: View {
    @ObservedObject var model: CouponManagementScreenModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// verify-r2 N-01: this page applies the topicEditor domain to itself, so its own palette is that domain's.
    /// Reading `cyPalette` here gave the pushing NavigationStack's palette (the dark player shell).
    private var palette: CYDomainPalette { CYDomainPalette(.topicEditor) }
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var discard = false
    @State private var rangeEditor: CouponValidityRangeEditorModel?
    @State private var rangeBaseline: [Date?]?
    @State private var rangeCompleted = false
    /// couponInfo page model: create reads the existing publish grant and never saves an edit.
    private var page: CouponInfoSettingsPage {
        var unresolved = false
        if case .locked = model.core.issue { unresolved = true }
        return CouponInfoSettingsPage.project(
            sessionPresent: model.core.session != nil, editingID: nil, rows: nil, failure: nil,
            unresolved: unresolved, draft: model.core.draft,
            capability: CouponInfoSettingsCapability(canRead: model.core.canRead || model.core.canSimulate,
                                                     canSubmitPublish: model.core.canReviewPublish))
    }
    private func binding<T>(_ keyPath: WritableKeyPath<CouponManagementDraft, T>) -> Binding<T> {
        Binding(get: { model.core.draft[keyPath: keyPath] }, set: { value in var draft = model.core.draft; draft[keyPath: keyPath] = value; model.update(draft) })
    }
    private func closeRangeEditor() { rangeEditor?.cancel(); rangeEditor = nil }
    private var rangeDates: [Date?] { [model.core.draft.startTime, model.core.draft.endTime] }
    var body: some View {
        let page = self.page
        ScrollView {
            VStack(spacing: CYDS.Space.x4) {
                CouponManagementNotice(model: model, surface: .editor)
                switch page.phase {
                case .ready:
                    fields(page)
                case .unknown:
                    // Unknown publish outcome: show the dash-filled form read-only and offer recovery, never a resend.
                    CouponInfoSettingsStateSection(page: page)
                    if model.core.canRecoverCommands, let key = page.recoveryKey {
                        CYGroupedSectionCard {
                            Button(LocalizedStringKey(key)) { model.run { await model.core.recoverPendingCommands() } }
                                .buttonStyle(.cy(.secondary))
                                .disabled(model.working).accessibilityIdentifier("couponManagement.editor.recover")
                        }
                    }
                    if let form = page.form { CouponInfoSettingsReadOnlySection(form: form) }
                case .error, .empty, .loading:
                    CouponInfoSettingsStateSection(page: page)
                    if let key = page.retryKey {
                        CYGroupedSectionCard {
                            Button(LocalizedStringKey(key)) { model.run { await model.core.load() } }
                                .buttonStyle(.cy(.secondary))
                                .disabled(model.working).accessibilityIdentifier("couponManagement.editor.retry")
                        }
                    }
                case nil:
                    ContentUnavailableView("couponManagement.unavailable", systemImage: "ticket")
                        .padding(.top, CYDS.Space.x6)
                        .accessibilityIdentifier("couponManagement.editor.hidden")
                }
            }
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg)
        .environment(\.timeZone, CouponValidityTime.timeZone)
        .environment(\.calendar, CouponValidityTime.calendar)
        .themeDomain(.topicEditor)
        .scrollDismissesKeyboard(.interactively)
        .cyPageTitle("couponManagement.create")
        .interactiveDismissDisabled(model.core.draft.dirty || model.working)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("couponManagement.cancel") { if model.core.draft.dirty { discard = true } else { dismiss() } }
                    .disabled(model.working)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if page.phase == .ready, model.core.review == nil {
                // System bottom bar (toolbar material) with the one prominent action.
                VStack(spacing: 0) {
                    let isAX = dynamicTypeSize.isAccessibilitySize
                    let layout = isAX ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
                    layout {
                        Button {
                            if model.core.draft.dirty { discard = true } else { dismiss() }
                        } label: {
                            Text("couponManagement.cancel").frame(maxWidth: isAX ? .infinity : nil)
                        }
                        .buttonStyle(.cy(.secondary))
                        .disabled(model.working)

                        if page.publishGranted, page.editingID == nil {
                            Button { model.run { await model.core.preparePublish() } } label: {
                                Text("couponManagement.reviewPublish").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.cy(.primary))
                            .disabled(model.working || !page.showsPublishAction)
                            .accessibilityIdentifier("couponManagement.publish.review")
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
        }
        .cySheet(isPresented: $discard) {
            MemberCouponDiscardConfirmSheet {
                discard = false
                model.core.discardDraft()
                model.revision += 1
                dismiss()
            }
        }
        .cySheet(item: $rangeEditor, onDismiss: {
            // Mini-program toast 时间设置完成 after a confirmed range, shown inline instead of a toast.
            if let baseline = rangeBaseline, baseline != rangeDates, model.core.draft.startTime != nil, model.core.draft.endTime != nil {
                rangeCompleted = true
            }
            rangeBaseline = nil
        }) { editor in
            NavigationStack { CouponValidityRangeEditor(model: editor) }
                .themeDomain(.topicEditor)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .onChange(of: model.core.session) { _, _ in closeRangeEditor() }
        .onChange(of: model.revision) { _, _ in closeRangeEditor() }
        .onDisappear { closeRangeEditor(); model.cancelReview() }
    }
    @ViewBuilder private func fields(_ page: CouponInfoSettingsPage) -> some View {
        // Mini-program couponInfo order: Name -> Date range -> Quantity + Type -> Description.
        CYGroupedSectionCard("couponManagement.details") {
            TextField("couponManagement.name", text: binding(\.name))
                .submitLabel(.next)
                .accessibilityIdentifier("couponManagement.name")
        }.disabled(model.working)
        CYGroupedSectionCard("couponManagement.dates") {
            Text("couponManagement.chinaTime")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
            if let start = model.core.draft.startTime {
                LabeledContent("couponManagement.start") {
                    Text(verbatim: CouponValidityTime.display(start))
                        .monospacedDigit()
                }
            }
            if let end = model.core.draft.endTime {
                LabeledContent("couponManagement.end") {
                    Text(verbatim: CouponValidityTime.display(end))
                        .monospacedDigit()
                }
            }
            // PORT-5: mini-program shows the validity span next to the picked range, not only inside the sheet.
            if let span = CouponValiditySpan.make(start: model.core.draft.startTime, end: model.core.draft.endTime) {
                CouponValiditySpanBadge(span: span)
            }
            if rangeCompleted {
                Label {
                    Text("couponManagement.range.completed")
                } icon: {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(CYColor.successText)
                }
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("couponManagement.range.completed")
            }
            Button("couponManagement.range.edit") {
                closeRangeEditor(); rangeCompleted = false; rangeBaseline = rangeDates
                rangeEditor = CouponValidityRangeEditorModel.make(screen: model)
            }
            .buttonStyle(.cy(.link))
            .disabled(model.core.session == nil).accessibilityIdentifier("couponManagement.range.open")
        }.disabled(model.working)
        CYGroupedSectionCard {
            TextField("couponManagement.quantity", text: binding(\.quantity))
                .keyboardType(.numberPad)
                .monospacedDigit()
                .accessibilityIdentifier("couponManagement.quantity")
            Divider().overlay(CYDS.Tone.hairline)
            Picker("couponManagement.type", selection: binding(\.couponType)) {
                Text("couponManagement.chooseType").tag(Int?.none)
                ForEach(0..<4) { type in Text(LocalizedStringKey(CouponManagementDraft.typeKey(type))).tag(Optional(type)) }
            }.accessibilityIdentifier("couponManagement.type")
            Divider().overlay(CYDS.Tone.hairline)
            TextField("couponManagement.description", text: binding(\.description), axis: .vertical)
                .lineLimit(2...6)
        }.disabled(model.working)
        if let blocker = model.core.draft.blocker {
            CYGroupedSectionCard {
                Label(LocalizedStringKey(blocker), systemImage: "exclamationmark.circle")
                    .cyText(.caption)
                    .foregroundStyle(CYColor.dangerText)
            }
        }
        if let review = model.core.review { CouponManagementReviewSection(model: model, review: review) }
    }
}
/// Loading / empty / error / unknown copy straight from `CouponInfoSettingsPage.stateKey`.
private struct CouponInfoSettingsStateSection: View {
    let page: CouponInfoSettingsPage
    var body: some View {
        if let key = page.stateKey {
            Group {
                if case .loading = page.phase {
                    CYSkeleton(variant: .formSection, label: LocalizedStringKey(key))
                        .padding(.horizontal, CYDS.Space.pageX)
                } else {
                    CYGroupedSectionCard {
                        Text(LocalizedStringKey(key))
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }.accessibilityIdentifier("couponManagement.editor.state")
        }
    }
}
/// Server values for an unresolved definition. Unknown is an em dash; a literal 0 stays 0.
private struct CouponInfoSettingsReadOnlySection: View {
    let form: CouponInfoSettingsForm
    var body: some View {
        CYGroupedSectionCard("couponManagement.details") {
            LabeledContent("couponManagement.name", value: form.nameText)
            LabeledContent("couponManagement.type") { typeText }
            LabeledContent("couponManagement.quantity", value: form.quantityText)
            LabeledContent("couponManagement.start", value: form.startText)
            LabeledContent("couponManagement.end", value: form.endText)
            LabeledContent("couponManagement.amount", value: form.amountText)
        }.accessibilityIdentifier("couponManagement.editor.readOnly")
    }
    @ViewBuilder private var typeText: some View {
        if form.typeText == CouponInfoAmount.unknownDisplay { Text(verbatim: form.typeText) }
        else { Text(LocalizedStringKey(form.typeText)) }
    }
}
@MainActor private struct CouponManagementReviewSection: View {
    @Environment(\.locale) private var locale
    @Environment(\.analyticsEventClient) private var analytics
    @ObservedObject var model: CouponManagementScreenModel
    let review: CouponManagementReview
    var body: some View {
        CYGroupedSectionCard("couponManagement.review") {
            switch review.intent {
            case .publish(let draft):
                LabeledContent("couponManagement.name", value: draft.name)
                if !draft.description.isEmpty { LabeledContent("couponManagement.description", value: draft.description) }
                LabeledContent("couponManagement.type") { Text(LocalizedStringKey(CouponManagementDraft.typeKey(draft.couponType))) }
                LabeledContent("couponManagement.quantity", value: draft.quantity)
                if let start = draft.startTime { LabeledContent("couponManagement.start") { Text(CouponValidityTime.display(start)) } }
                if let end = draft.endTime { LabeledContent("couponManagement.end") { Text(CouponValidityTime.display(end)) } }
                Button(LocalizedStringKey(model.core.canSimulate ? "couponManagement.simulate" : "couponManagement.publishConfirm")) {
                    let published: CouponManagementDraft?
                    if case .publish(let draft) = review.intent { published = draft } else { published = nil }
                    model.run {
                        await model.core.confirm(review)
                        guard let draft = published, let id = model.core.acknowledgedDefinitionID else { return }
                        var properties: [String: PlayWireValue] = [
                            "action": .string("coupon_publish"),
                            "name": .string(draft.name),
                            "publishCount": .integer(Int64(Int(draft.quantity) ?? 0)),
                        ]
                        if let type = draft.couponType { properties["couponType"] = .integer(Int64(type)) }
                        MiniProgramAnalytics.track(analytics, "coupon_verify", bizType: "coupon",
                            bizID: MiniProgramAnalytics.bizID(id.value), pagePath: "/subpackageMember/couponInfo/couponInfo", properties: properties)
                    }
                }
                .buttonStyle(.cy(.primary))
                .disabled(model.working || !model.core.canConfirm(review)).accessibilityIdentifier("couponManagement.confirm")
            case .stop(let row):
                Text("couponManagement.stopQuestion \(row.name ?? appLocalized("couponManagement.coupon", locale: locale))")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Button(LocalizedStringKey(model.core.canSimulate ? "couponManagement.simulate" : "couponManagement.stopConfirm"), role: .destructive) { model.run { await model.core.confirm(review) } }
                    .buttonStyle(.cy(.destructive))
                    .disabled(model.working || !model.core.canConfirm(review)).accessibilityIdentifier("couponManagement.confirm")
            }
            Button("couponManagement.cancel") { model.cancelReview() }
                .buttonStyle(.cy(.secondary))
                .disabled(model.working)
        }
        .accessibilityIdentifier("couponManagement.review")
    }
}
