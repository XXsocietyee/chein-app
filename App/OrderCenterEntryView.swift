import CheinRoute
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// G2 order center (`subpackageMember/orderinfo` → `order-center-entry`). An order number is looked
/// up with `api/order-center/detail`. A registration order opens the existing order detail; any other
/// kind shows the server's summary. Status is the server's text as sent: nothing here marks an order paid.
@MainActor final class OrderCenterEntryModel: ObservableObject {
    enum Phase: Equatable { case idle, loading, ready(OrderCenterSummary), failed(String) }
    let service: OrderCenterDetailService
    @Published private(set) var phase = Phase.idle
    private var generation = 0
    init(service: OrderCenterDetailService) { self.service = service }

    func load(_ outTradeNo: String) async {
        let trimmed = outTradeNo.trimmingCharacters(in: .whitespacesAndNewlines)
        generation += 1
        let mine = generation
        phase = .loading
        do {
            let summary = try await service.detail(outTradeNo: trimmed)
            guard mine == generation else { return }
            phase = .ready(summary)
        } catch {
            guard mine == generation else { return }
            phase = .failed(Self.messageKey(error as? OrderCenterIssue))
        }
    }

    /// The same states `reloadEntry` / `failed` show.
    static func messageKey(_ issue: OrderCenterIssue?) -> String {
        switch issue {
        case .invalidLink: return "orderCenter.issue.link"
        case .signInRequired: return "orderCenter.issue.signIn"
        case .forbidden: return "orderCenter.issue.forbidden"
        case .notFound: return "orderCenter.issue.notFound"
        case .malformed: return "orderCenter.issue.data"
        default: return "orderCenter.issue.network"
        }
    }
}

@MainActor struct OrderCenterEntryView: View {
    @StateObject var model: OrderCenterEntryModel
    /// A deep link fills this and loads at once, as the mini-program page does.
    var initialOutTradeNo: String = ""
    @Environment(\.mpParity) private var parity
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.rootSignIn) private var rootSignIn
    @State private var number = ""

    /// MP `order-center-entry` is a deep-link page: it has no number field. The field only shows
    /// when the page is opened from 设置 without a number (native lookup entry).
    private var isDeepLink: Bool { !initialOutTradeNo.isEmpty }

    var body: some View {
        Group {
            // MP wxml:2 `cy-scene-member-order-detail wx:if="{{id}}"`: a registration order shows its detail in place.
            if isDeepLink, case .ready(let summary) = model.phase, summary.kind == .registration, let detail = parity.orderDetail {
                detail(summary.id)
            } else {
                form
            }
        }
        .cyDomainScreen(.player)
        .task {
            guard !initialOutTradeNo.isEmpty, number.isEmpty else { return }
            number = initialOutTradeNo
            await model.load(initialOutTradeNo)
        }
    }

    /// mp-states r3: MP order-center-entry `onEntryAction` — 登录后查看订单 offers 登录, 链接已失效 / 当前身份不能查看此订单
    /// offer 返回, every other failure offers 重试.
    @ViewBuilder private func failureAction(_ key: String) -> some View {
        if key == "orderCenter.issue.signIn" {
            if let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch) {
                Button("mp.common.signIn", action: signIn)
                    .buttonStyle(.cy(.primary, fullWidth: false))
                    .accessibilityIdentifier("orderCenter.signIn")
            }
        } else if key == "orderCenter.issue.forbidden" || key == "orderCenter.issue.link" {
            Button("common.back") { dismiss() }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .accessibilityIdentifier("orderCenter.back")
        } else {
            Button { Task { await model.load(number) } } label: { Text("orderCenter.retry", tableName: "CreatorEditorUI") }
                .buttonStyle(.cy(.secondary, fullWidth: false))
        }
    }

    private var form: some View {
        ScrollView {
            VStack(spacing: 24) {
                if !isDeepLink {
                    CYField(label: String(localized: LocalizedStringResource("orderCenter.number", table: "CreatorEditorUI", locale: locale)), text: $number)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .submitLabel(.search)
                        .onSubmit { lookUp() }
                        .accessibilityIdentifier("orderCenter.number")
                }
                switch model.phase {
                case .idle: EmptyView()
                case .loading:
                    // MP `cy-empty kind="loading"` 加载中.
                    CYSkeleton(variant: .row, label: "cy.state.loading")
                case .failed(let key):
                    // MP `cy-empty` title + one action (重试).
                    ContentUnavailableView {
                        Label { Text(LocalizedStringKey(key), tableName: "CreatorEditorUI") } icon: {
                            Image(systemName: "doc.text.magnifyingglass").accessibilityHidden(true)
                        }
                    } actions: { CYStateActions { failureAction(key) } }
                    .accessibilityIdentifier("orderCenter.issue")
                case .ready(let summary):
                    if summary.kind == .registration, let detail = parity.orderDetail {
                        CYGroupedCard {
                            NavigationLink { detail(summary.id) } label: {
                                HStack {
                                    Text("orderCenter.openRegistration", tableName: "CreatorEditorUI").foregroundStyle(CYDS.Tone.text)
                                    Spacer(minLength: 8)
                                    Image(systemName: "chevron.right").foregroundStyle(CYDS.Tone.text3).accessibilityHidden(true)
                                }
                                .frame(minHeight: CYDS.Size.touch)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    } else {
                        // MP order-center-entry card order: title → status → 金额 → 订单号 → 创建时间.
                        CYGroupedCard {
                            VStack(spacing: CYDS.Space.x3) {
                                LabeledContent { Text(verbatim: summary.title) } label: { Text("orderCenter.title", tableName: "CreatorEditorUI") }
                                LabeledContent { Text(verbatim: summary.statusText) } label: { Text("orderCenter.status", tableName: "CreatorEditorUI") }
                                // de13d8e3 order-center-entry wxml:9 `money.amount(summary.amountText)`.
                                // Whole yuan has no fraction; a missing amount is ¥0. Not the two-decimal balance tile.
                                LabeledContent { Text(verbatim: OrderCenterAmountText.amount(summary.amountText, locale: locale)).monospacedDigit() } label: { Text("orderCenter.amount", tableName: "CreatorEditorUI") }
                                // MP wxml:10 `user-select`: the order number can be copied.
                                LabeledContent { Text(verbatim: summary.orderNo).textSelection(.enabled) } label: { Text("orderCenter.orderNo", tableName: "CreatorEditorUI") }
                                if let created = summary.createdAtText {
                                    LabeledContent { Text(verbatim: LocaleDisplay.civil(created, locale: locale)) } label: { Text("orderCenter.created", tableName: "CreatorEditorUI") }
                                }
                            }
                        }.accessibilityIdentifier("orderCenter.summary")
                        // MP `entry-button open-type="contact"` 联系客服 under the summary card.
                        CYGroupedCard {
                            NavigationLink { ParticipationSupportView() } label: {
                                CYCardRow(systemImage: "message", title: "participationSupport.title") {
                                    Image(systemName: "chevron.right").foregroundStyle(CYDS.Tone.text3).accessibilityHidden(true)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("orderCenter.support")
                        }
                    }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x4)
        }
        .cyLiquidCanvas()
        .cyBottomCTA {
            if !isDeepLink {
                Button { lookUp() } label: { Text("orderCenter.lookup", tableName: "CreatorEditorUI").frame(maxWidth: .infinity) }
                    .buttonStyle(.cy(.primary, busy: model.phase == .loading))
                    .disabled(!canLookUp)
                    .accessibilityIdentifier("orderCenter.lookup")
            }
        }
        .cyPushedChrome(domain: .player)
        .navigationTitle(Text("orderCenter.navigation", tableName: "CreatorEditorUI")).navigationBarTitleDisplayMode(.inline)
    }

    private var canLookUp: Bool {
        OrderCenterDetailService.validOutTradeNo(number.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private func lookUp() {
        guard canLookUp else { return }
        Task { await model.load(number) }
    }
}

/// links-1226: an order link by trade number (`subpackageMember/orderinfo/orderinfo?outTradeNo=`, a payment receipt)
/// opens the native pages. The number is looked up with the same granted read as the screen above: a registration order
/// hands its id to order-detail. Any other kind, a refusal, no grant or no answer in time opens 我的订单.
@MainActor enum OrderTradeNumberLink {
    /// How long the link waits for the answer before 我的订单 opens.
    static let limit: UInt64 = 4_000_000_000

    /// The trade number of a link that names no order id, in the form the server takes.
    static func number(_ intent: NativeEntryIntent) -> String? {
        guard case .miniProgramPage(let link) = intent, link.page == "subpackageMember/orderinfo/orderinfo",
              (link.query["id"] ?? "").isEmpty, let number = link.query["outTradeNo"],
              OrderCenterDetailService.validOutTradeNo(number) else { return nil }
        return number
    }

    static func request(kind: OrderCenterSummary.Kind?, id: String) -> CheinOpenRequest {
        guard kind == .registration, let id = NotificationTapPage.digits(id) else { return CheinOpenRequest(page: "order-list") }
        return CheinOpenRequest(page: "order-detail", params: ["id": id])
    }

    static func resolve(_ number: String, session: AppSession) async -> CheinOpenRequest {
        guard let service = CreatorEditorProduction.orderCenter(session: session) else { return request(kind: nil, id: "") }
        let read = Task { @MainActor () -> CheinOpenRequest in
            let summary = try? await service.detail(outTradeNo: number)
            return request(kind: summary?.kind, id: summary?.id ?? "")
        }
        let clock = Task { @MainActor in
            try? await Task.sleep(nanoseconds: limit)
            read.cancel()
        }
        let found = await read.value
        clock.cancel()
        return found
    }
}

/// `chengyinhub-xcx/utils/wxs/money.wxs` `amount` at de13d8e3.
/// Empty, null, and a real zero paint ¥0. Whole yuan has no fraction, one decimal otherwise,
/// and two decimals only when the hundredths digit is non-zero. A negative is ¥ plus a leading minus (`¥-12`).
/// A value that is not a number is ¥ plus the raw text. Chinese paints that string; other languages keep
/// `LocaleDisplay.money` (two decimals) for a number, as the balance tile did.
enum OrderCenterAmountText {
    static func amount(_ raw: String, locale: Locale = Locale(identifier: "zh-Hans")) -> String {
        let yuan = LocaleDisplay.currencySymbol(locale: locale)
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return yuan + "0" }
        guard let value = Decimal(string: trimmed, locale: Locale(identifier: "en_US_POSIX")), !value.isNaN else {
            return yuan + trimmed
        }
        if !LocaleDisplay.isChinese(locale) { return LocaleDisplay.money(value, locale: locale) }
        let negative = value < 0
        var magnitude = negative ? -value : value
        var rounded = Decimal()
        NSDecimalRound(&rounded, &magnitude, 2, .plain)
        var scaled = rounded * 100
        var cents = Decimal()
        NSDecimalRound(&cents, &scaled, 0, .plain)
        let centsInt = NSDecimalNumber(decimal: cents).int64Value
        if centsInt <= 0 { return yuan + "0" }
        let whole = centsInt / 100
        let frac = centsInt % 100
        let digits: String
        if frac == 0 { digits = String(whole) }
        else if frac % 10 == 0 { digits = "\(whole).\(frac / 10)" }
        else { digits = String(format: "%d.%02d", whole, frac) }
        return yuan + (negative ? "-" : "") + digits
    }
}
