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
            if !isSourceVisible { CYEmptyState(systemImage: "ticket", "couponManagement.unavailable") }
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
                CYEmptyState(systemImage: "exclamationmark.circle", "pp9.coupon.loadFailed",
                             detailVerbatim: CouponListFailureCopy.detail(issue, locale: locale),
                             messageIdentifier: "couponManagement.loadFailed",
                             actionTitle: "wallet.retry", actionIdentifier: "couponManagement.retry", kind: .failure,
                             action: retryLoad)
            }
            else {
                ScrollView {
                    // vf 12-11: MP coupon.wxss `.david` column: 32rpx gutter, 20rpx between the stat card and each coupon card.
                    VStack(spacing: vfCouponMgmtRpx(20)) {
                        CouponManagementNotice(model: model, surface: .list)
                        if model.core.canRecoverCommands {
                            CYGroupedSectionCard {
                                Button("couponManagement.checkPendingResults") { model.run { await model.core.recoverPendingCommands() } }
                                    .buttonStyle(.cy(.secondary))
                                    .disabled(model.working).accessibilityIdentifier("couponManagement.recover")
                            }
                        }
                        // coupon.wxml order: 累计领取 / 累计核销 stat card first, then the coupon rows, then the empty state.
                        // MKT-10-1 (BL-77): merchant scope only; hidden with no coupons or a failed read.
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
                        // A failed read is an error notice above, not an empty list. coupon.wxml: cy-empty 还没有优惠券.
                        else if model.core.rows.isEmpty, model.core.issue == nil {
                            CYEmptyState(systemImage: "ticket", "couponManagement.empty")
                                .padding(.top, CYDS.Space.x6)
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        }
                        if !model.core.rows.isEmpty {
                            // vf 12-11: MP coupon.wxml draws the cards straight after the stat card (no caption row);
                            // the sheet's 有效期（北京时间） label carries the China-time note.
                            LazyVStack(spacing: vfCouponMgmtRpx(20)) {
                                ForEach(model.core.rows) { row in
                                    // MKT-10-3: MP coupon/coupon.wxml:46 opens 优惠券详情 in a `cy-sheet`, not a page.
                                    Button {
                                        detailItem = CouponManagementDetailItem(id: row.id)
                                    } label: {
                                        CouponManagementListRow(row: row)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("couponManagement.definition.\(row.id.value)")
                                }
                            }
                            .padding(.horizontal, CYDS.Space.pageX)
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        }
                    }
                    // MP `.coupon-page` padding-top 8rpx under the page title.
                    .padding(.top, vfCouponMgmtRpx(8))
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
        // vf 12-11: MP cy-page-title 优惠券 (coupon.wxml:7).
        .cyPageTitle("merchantMarketing.coupons")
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
    /// MP `retryLoad`: reload the list and the summary together.
    fileprivate func retryLoad() {
        Task {
            model.core.publishListScope = scope
            await model.core.load()
            model.revision += 1
            await refreshSummary()
        }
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
        appLocalized("pp9.coupon.loadFailed", locale: locale)
    }
    static func detail(_ issue: CouponManagementError, locale: Locale) -> String {
        switch issue {
        case .malformed, .server:
            return appLocalized("pp9.coupon.serviceError", locale: locale)
        default:
            return appLocalized("couponManagement.network", locale: locale)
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
/// coupon.js: 已失效 / 已停发 are the danger tone; every other status word stays neutral.
private extension CouponDefinitionStatus {
    var chipTone: CYStatusTone { self == .invalidated || self == .stopped ? .danger : .neutral }
    var chipSymbol: String { self == .invalidated || self == .stopped ? "xmark.circle.fill" : "minus.circle.fill" }
}
/// coupon.wxml row: top = name, validity (start – end), status word (hidden while 进行中);
/// bottom = description (fallback 未填写说明) on the left, coupon type and remaining stock on the right.
/// vf 12-11: MP `.david_tkb_li` card: `--cy-bg-card`, `--cy-radius-lg`, 204rpx min height, 0 24rpx 24rpx padding.
@MainActor private struct CouponManagementListRow: View {
    @Environment(\.locale) private var locale
    let row: CouponDefinition
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // `.david_tkb_li_con_top`: title (36rpx bold, two lines) over the validity pill and status pill, 8rpx apart.
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(row.name ?? appLocalized("couponManagement.coupon", locale: locale))
                    .cyText(.sectionTitle, weight: .bold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: (CouponValidityTime.display(row.startTime) ?? CouponInfoAmount.unknownDisplay) + " – "
                     + (CouponValidityTime.display(row.endTime) ?? CouponInfoAmount.unknownDisplay))
                    .cyText(.caption)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text)
                    .padding(.horizontal, vfCouponMgmtRpx(10))
                    .frame(minHeight: vfCouponMgmtRpx(40))
                    .background(CYDS.Tone.raised, in: Capsule())
                if row.state != .active {
                    CYStatusChip(LocalizedStringKey(row.state.key), tone: row.state.chipTone)
                }
            }
            .padding(.top, vfCouponMgmtRpx(24))
            // `.david_tkb_li_con_ly`: 20rpx padding, 16rpx gap; description (24rpx bold) left, type + stock right.
            HStack(alignment: .center, spacing: vfCouponMgmtRpx(16)) {
                Group {
                    if let text = row.description, !text.isEmpty {
                        Text(verbatim: text)
                    } else {
                        Text("couponManagement.noDescription")
                    }
                }
                .cyText(.label, weight: .bold)
                .foregroundStyle(CYDS.Tone.text2)
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: vfCouponMgmtRpx(10)) {
                    Text(LocalizedStringKey(row.typeKey))
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text)
                        .frame(maxWidth: .infinity)
                    // `.david_tkb_li_con_ly_right_kcs`: the count, 10rpx, then 库存数, body 700, right aligned.
                    // Unknown remaining stock is an em dash; a literal 0 stays 0.
                    HStack(spacing: vfCouponMgmtRpx(10)) {
                        Text(verbatim: CouponInfoCount.display(row.remaining)).monospacedDigit()
                        Text("couponManagement.remaining")
                    }
                    .cyText(.body, weight: .bold)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityElement(children: .combine)
                }
                .frame(minWidth: vfCouponMgmtRpx(160))
                .fixedSize(horizontal: true, vertical: false)
            }
            .padding(vfCouponMgmtRpx(20))
        }
        .padding(.horizontal, vfCouponMgmtRpx(24))
        .padding(.bottom, vfCouponMgmtRpx(24))
        .frame(maxWidth: .infinity, minHeight: vfCouponMgmtRpx(204), alignment: .topLeading)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .contentShape(Rectangle())
    }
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
                if let row {
                    // coupon.wxml cy-sheet 优惠券详情: heading (coupon icon + name), 类型 · 状态, description,
                    // 有效期（北京时间）, 已领取 x / y + 剩余, then the 发布批次券码 block.
                    // vf 12-11: MP `.coupon-detail` is one flat column on the sheet surface, 24rpx apart (coupon.wxss).
                    VStack(alignment: .leading, spacing: vfCouponMgmtRpx(24)) {
                        HStack(spacing: vfCouponMgmtRpx(16)) {
                            // MP `cy-icon name="coupon" size="56"`.
                            Image(systemName: "ticket")
                                .font(.title3.weight(.medium))
                                .foregroundStyle(CYDS.Tone.text)
                                .frame(width: vfCouponMgmtRpx(56), height: vfCouponMgmtRpx(56))
                                .accessibilityHidden(true)
                            Text(row.name ?? appLocalized("couponManagement.coupon", locale: locale))
                                .cyText(.sectionTitle, weight: .bold)
                                .foregroundStyle(CYDS.Tone.text)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        // MP `.coupon-detail-type`: 「类型 · 状态」 caption, secondary text.
                        (Text(LocalizedStringKey(row.typeKey)) + Text(verbatim: " · ") + Text(LocalizedStringKey(row.state.key)))
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                        Text(row.description.flatMap({ $0.isEmpty ? nil : $0 }) ?? appLocalized("couponManagement.noDescription", locale: locale))
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        // MP `.coupon-detail-validity`: label (caption text2), start, 至 end; 8rpx apart.
                        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                            Text("pp9.coupon.validityChina")
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text2)
                            Text(verbatim: CouponValidityTime.display(row.startTime) ?? "—")
                            Text("mpd.postGov.until \(CouponValidityTime.display(row.endTime) ?? "—")")
                        }
                        .cyText(.body)
                        .monospacedDigit()
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityElement(children: .combine)
                        // MP `.coupon-batch-stats`: 24rpx padding on `--cy-bg-card-2`, radius md, label size, body colour.
                        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                            HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                                Text("couponManagement.received") + Text(verbatim: " " + CouponInfoCount.display(row.receiveCount) + " / " + CouponInfoCount.display(row.publishCount))
                                Spacer(minLength: CYDS.Space.x2)
                                Text("pp9.coupon.remain") + Text(verbatim: " " + CouponInfoCount.display(row.remaining))
                            }
                            // Native extras the MP sheet does not draw: shown only when the server sent them.
                            if row.useCount != nil { count("couponManagement.used", row.useCount) }
                            if row.perLimit != nil { count("couponManagement.perLimit", row.perLimit) }
                            // Owner decision 9: two decimals through `MoneyDisplay`; unknown stays the em dash.
                            if let amount = CouponInfoAmount.from(row.amount).literal {
                                LabeledContent("couponManagement.amount", value: MoneyDisplay.plain(amount))
                            }
                            if let currency = row.currency { LabeledContent("couponManagement.currency", value: currency) }
                        }
                        .cyText(.meta)
                        .monospacedDigit()
                        .foregroundStyle(CYDS.Tone.text2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(vfCouponMgmtRpx(24))
                        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                        if let code = row.publishedBatchCode {
                            // MP `.coupon-batch-label` (caption text2) over `.coupon-batch-code` (subtitle 32rpx).
                            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                Text("couponManagement.batchCode.title")
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.text2)
                                Text(verbatim: code).monospaced().privacySensitive()
                                    .cyText(.cardTitle, weight: .regular)
                                    .foregroundStyle(CYDS.Tone.text)
                                    .accessibilityIdentifier("couponManagement.batchCode.value")
                            }.accessibilityIdentifier("couponManagement.batchCode.section")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CYDS.Space.pageX)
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
            .padding(.top, vfCouponMgmtRpx(8))
            .padding(.bottom, CYDS.Space.x8)
        }
        // vf 12-11: MP cy-sheet panel is `--cy-comp-sheet-bg` (the surface colour), not the page colour.
        .background(CYDS.Tone.card)
        // coupon.wxml sheet footer (only when the coupon can still be stopped): 停发该券 + 停发后不可领取，已领券仍可用.
        // The stop still goes through the reviewed confirm below, so the footer steps aside while a review is open.
        .cyBottomCTA {
            if let row, row.state.canStop, model.core.review == nil {
                Button(role: .destructive) { model.run { await model.core.prepareStop(id) } } label: {
                    Text("couponManagement.reviewStop").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.destructive))
                .disabled(model.working || !model.core.canReviewStop).accessibilityIdentifier("couponManagement.stop.review")
                Text("couponManagement.stopPolicy")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
        }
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
    private var row: CouponDefinition? { model.core.rows.first(where: { $0.id == id }) }
    private func count(_ key: LocalizedStringKey, _ value: Int?) -> some View {
        LabeledContent(key, value: CouponInfoCount.display(value)).monospacedDigit()
    }
}
@MainActor private struct CouponManagementEditor: View {
    @ObservedObject var model: CouponManagementScreenModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// verify-r2 N-01: this page applies the topicEditor domain to itself, so its own palette is that domain's.
    /// Reading `cyPalette` here gave the pushing NavigationStack's palette (the dark player shell).
    private var palette: CYDomainPalette { CYDomainPalette(.topicEditor) }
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
    /// One end of the MP `create-date` field: the picked China time, or the 开始日期 / 结束日期 placeholder.
    @ViewBuilder private func rangeEnd(_ value: String?, placeholder: LocalizedStringKey) -> some View {
        if let value { Text(verbatim: value).foregroundStyle(CYDS.Tone.text) }
        else { Text(placeholder).foregroundStyle(CYDS.Tone.text3) }
    }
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
            .padding(.top, vfCouponMgmtRpx(8))
            .padding(.bottom, CYDS.Space.x8)
        }
        // vf 12-11: MP create cy-sheet panel is `--cy-comp-sheet-bg` (the surface colour).
        .background(CYDS.Tone.card)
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
        // MP create sheet footer: one primary 发布优惠券 (here the reviewed step before publishing). Closing stays in
        // the toolbar (取消), guarded by the dirty-draft confirm, like the MP ✕ with `dirty`.
        .cyBottomCTA {
            if page.phase == .ready, model.core.review == nil, page.publishGranted, page.editingID == nil {
                Button { model.run { await model.core.preparePublish() } } label: {
                    Text("couponManagement.reviewPublish").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary))
                .disabled(model.working || !page.showsPublishAction)
                .accessibilityIdentifier("couponManagement.publish.review")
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
        // MP create form (pages/publishkit/shared/utils/coupon-form.js + reward-selector create sheet; the old
        // couponInfo page): 优惠券名称* → 有效期* + 投放数* → 类型* → 说明.
        // vf 12-11: reward-selector `.create-form` is one flat column on the sheet (no cards): each `.create-field` has
        // 20rpx vertical padding, a body-600 label 16rpx above an 88rpx field (2rpx hairline, radius md, `--cy-bg-card-2`).
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: vfCouponMgmtRpx(16)) {
                CouponFormLabel(key: "couponManagement.name", required: true)
                TextField("couponManagement.name", text: binding(\.name), prompt: Text("couponManagement.nameRequired"))
                    .submitLabel(.next)
                    .modifier(CouponCreateFieldBox())
                    .accessibilityIdentifier("couponManagement.name")
            }
            .padding(.vertical, vfCouponMgmtRpx(20))
            VStack(alignment: .leading, spacing: vfCouponMgmtRpx(16)) {
                CouponFormLabel(key: "couponManagement.dates", required: true)
                // MP `create-date`: one tappable field showing 开始日期 - 结束日期 with a calendar icon; it opens the range sheet.
                Button {
                    closeRangeEditor(); rangeCompleted = false; rangeBaseline = rangeDates
                    rangeEditor = CouponValidityRangeEditorModel.make(screen: model)
                } label: {
                    HStack(spacing: vfCouponMgmtRpx(12)) {
                        rangeEnd(model.core.draft.startTime.map { CouponValidityTime.display($0) }, placeholder: "pp9.couponInfo.startPlaceholder")
                        Text(verbatim: "-").foregroundStyle(CYDS.Tone.text2).accessibilityHidden(true)
                        rangeEnd(model.core.draft.endTime.map { CouponValidityTime.display($0) }, placeholder: "pp9.couponInfo.endPlaceholder")
                        Spacer(minLength: CYDS.Space.x2)
                        Image(systemName: "calendar")
                            .font(.body.weight(.medium))
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityHidden(true)
                    }
                    .cyText(.body)
                    .monospacedDigit()
                    .modifier(CouponCreateFieldBox())
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text("couponManagement.range.edit"))
                .disabled(model.core.session == nil).accessibilityIdentifier("couponManagement.range.open")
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
                Text("couponManagement.chinaTime")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            .padding(.vertical, vfCouponMgmtRpx(20))
            VStack(alignment: .leading, spacing: vfCouponMgmtRpx(16)) {
                CouponFormLabel(key: "pp9.couponInfo.quantity", required: true)
                // MP `.create-field__number`: the input with the coupon icon at its trailing edge.
                HStack(spacing: CYDS.Space.x2) {
                    TextField("couponManagement.quantity", text: binding(\.quantity), prompt: Text("pp9.couponInfo.quantityPlaceholder"))
                        .keyboardType(.numberPad)
                        .monospacedDigit()
                        .accessibilityIdentifier("couponManagement.quantity")
                    Image(systemName: "ticket")
                        .font(.body.weight(.medium))
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityHidden(true)
                }
                .modifier(CouponCreateFieldBox())
            }
            .padding(.vertical, vfCouponMgmtRpx(20))
            VStack(alignment: .leading, spacing: vfCouponMgmtRpx(16)) {
                // MP `create-field__label` 类型*.
                CouponFormLabel(key: "mp.pass.detail.kind", required: true)
                // MP `.create-picker`: the chosen type (or 请选择) in an 88rpx field; the menu lists the types.
                Picker("couponManagement.type", selection: binding(\.couponType)) {
                    Text("couponManagement.chooseType").tag(Int?.none)
                    ForEach(0..<4) { type in Text(LocalizedStringKey(CouponManagementDraft.typeKey(type))).tag(Optional(type)) }
                }
                .labelsHidden()
                .tint(CYDS.Tone.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(CouponCreateFieldBox())
                .accessibilityIdentifier("couponManagement.type")
            }
            .padding(.vertical, vfCouponMgmtRpx(20))
            VStack(alignment: .leading, spacing: vfCouponMgmtRpx(16)) {
                CouponFormLabel(key: "couponManagement.description")
                // MP `.create-field__textarea`: 128rpx tall, 20rpx × 28rpx padding.
                TextField("couponManagement.description", text: binding(\.description),
                          prompt: Text("pp9.couponInfo.descriptionPlaceholder"), axis: .vertical)
                    .lineLimit(3...6)
                    .modifier(CouponCreateFieldBox(minHeight: vfCouponMgmtRpx(128), verticalPadding: vfCouponMgmtRpx(20)))
            }
            .padding(.vertical, vfCouponMgmtRpx(20))
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .disabled(model.working)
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
/// MP `create-field__label`: body 600 in the primary text colour with the red required star 4rpx after it (`create-field__req`).
private struct CouponFormLabel: View {
    let key: LocalizedStringKey
    var required = false
    var body: some View {
        HStack(spacing: vfCouponMgmtRpx(4)) {
            Text(key).foregroundStyle(CYDS.Tone.text)
            if required { Text(verbatim: "*").foregroundStyle(CYColor.dangerText).accessibilityHidden(true) }
        }
        .cyText(.body, weight: .semibold)
    }
}
/// vf 12-11: MP `.create-field__input` / `.create-date` / `.create-picker`: 88rpx tall, 0 28rpx padding, 2rpx
/// `--cy-color-border-subtle` border, `--cy-radius-md`, `--cy-bg-card-2` fill.
private struct CouponCreateFieldBox: ViewModifier {
    var minHeight: CGFloat = vfCouponMgmtRpx(88)
    var verticalPadding: CGFloat = 0
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, vfCouponMgmtRpx(28))
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
            .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                    .strokeBorder(CYDS.Tone.hairline, lineWidth: vfCouponMgmtRpx(2))
            }
    }
}
/// vf 12-11: MP rpx → pt (rpx × 375 / 750 on the reference width; the MP token lane scales it per screen).
fileprivate func vfCouponMgmtRpx(_ value: CGFloat) -> CGFloat { value * 0.5 }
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
