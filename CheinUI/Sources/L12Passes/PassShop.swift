import CheinDesign
import Observation
import SwiftUI

// The pass sold through Apple (US App Store only): the model the app fills, and the pieces of the membership page.
// Prices are Apple's own text. The app registers the model through `L12PassesData.passShop`; CheinHost and previews
// use `L12PassShop.sample`.

public struct L12PassPlan: Equatable, Sendable {
    /// "MONTH" / "YEAR".
    public let code: String
    /// Exactly as Apple returns it.
    public let price: String
    public let validDays: Int?

    public init(code: String, price: String, validDays: Int?) {
        self.code = code
        self.price = price
        self.validDays = validDays
    }
}

@MainActor @Observable public final class L12PassShop {
    public enum Failure: Equatable, Sendable {
        case purchase, undelivered, support, otherAccount, nothingToRestore, restore
    }

    public enum Phase: Equatable, Sendable {
        /// Not for sale to this person: no price and no buy button.
        case closed
        case ready
        case buying
        case waitingForApproval
        case delivering
        case owned
        case failed(Failure)
    }

    public var phase: Phase = .closed
    public var plans: [L12PassPlan] = []
    public var restoring = false
    /// Apple's refund sheet can open for the pass this member holds.
    public var refundable = false

    @ObservationIgnored public var onBuy: (@MainActor (_ planCode: String) async -> Void)?
    @ObservationIgnored public var onRestore: (@MainActor () async -> Void)?
    @ObservationIgnored public var onRetry: (@MainActor () async -> Void)?
    /// False when the refund sheet could not open.
    @ObservationIgnored public var onRefund: (@MainActor () async -> Bool)?

    public init() {}

    /// Plans and prices are drawn only while a purchase is possible or running.
    var showsPlans: Bool { !plans.isEmpty && (phase == .ready || phase == .buying) }

    // MARK: Samples (CheinHost, previews, tests)

    /// Page states of `market-membership` that show the Apple part, in `L12Passes.pages` order.
    nonisolated static let sampleStates = [
        "apple", "apple-buying", "apple-approval", "apple-delivering", "apple-owned", "apple-failed",
        "apple-undelivered", "apple-support", "apple-other-account", "apple-nothing-to-restore", "apple-restore-failed",
        "apple-signed-out"
    ]

    /// Made-up prices. Nil for every other state.
    static func sample(_ state: String) -> L12PassShop? {
        let phase: Phase
        switch state {
        case "apple": phase = .ready
        case "apple-buying": phase = .buying
        case "apple-approval": phase = .waitingForApproval
        case "apple-delivering": phase = .delivering
        case "apple-owned": phase = .owned
        case "apple-failed": phase = .failed(.purchase)
        case "apple-undelivered": phase = .failed(.undelivered)
        case "apple-support": phase = .failed(.support)
        case "apple-other-account": phase = .failed(.otherAccount)
        case "apple-nothing-to-restore": phase = .failed(.nothingToRestore)
        case "apple-restore-failed": phase = .failed(.restore)
        case "apple-signed-out": phase = .closed
        default: return nil
        }
        let shop = L12PassShop()
        shop.phase = phase
        shop.refundable = phase == .owned
        if phase != .closed {
            shop.plans = [L12PassPlan(code: "MONTH", price: "$4.99", validDays: 30),
                          L12PassPlan(code: "YEAR", price: "$39.99", validDays: 365)]
        }
        return shop
    }
}

enum L12PassShopCopy {
    static let pass = CheinCopy(zh: "城瘾通行证", en: "Chein Pass")
    static let month = CheinCopy(zh: "月度通行证", en: "Monthly pass")
    static let year = CheinCopy(zh: "年度通行证", en: "Annual pass")
    static let plans = CheinCopy(zh: "选择方案", en: "Choose a plan")
    static let period = CheinCopy(zh: "有效期", en: "Duration")
    static let renewal = CheinCopy(zh: "续费", en: "Renewal")
    static let none = CheinCopy(zh: "无", en: "None")
    static let refunds = CheinCopy(zh: "退款", en: "Refunds")
    static let throughApple = CheinCopy(zh: "由 Apple 处理", en: "Through Apple")
    static let refundFailed = CheinCopy(zh: "无法申请退款", en: "Refund request unavailable")
    static let buy = CheinCopy(zh: "购买", en: "Buy")
    static let buying = CheinCopy(zh: "正在购买", en: "Purchasing")
    static let restore = CheinCopy(zh: "恢复购买", en: "Restore Purchases")
    static let restoring = CheinCopy(zh: "正在恢复购买", en: "Restoring purchases")
    static let terms = CheinCopy(zh: "用户服务协议", en: "Terms")
    static let privacy = CheinCopy(zh: "隐私政策", en: "Privacy Policy")
    static let retry = CheinCopy(zh: "重试", en: "Try again")
    static let done = CheinCopy(zh: "完成", en: "Done")
    static let support = CheinCopy(zh: "联系客服", en: "Contact support")
    static let paid = CheinCopy(zh: "付款已完成", en: "Payment received")

    static let waiting = CheinCopy(zh: "等待批准", en: "Waiting for Approval")
    static let delivering = CheinCopy(zh: "正在开通", en: "Activating Pass")
    static let purchaseFailed = CheinCopy(zh: "购买未完成", en: "Purchase Not Completed")
    static let undelivered = CheinCopy(zh: "通行证尚未开通", en: "Pass Not Activated")
    static let otherAccount = CheinCopy(zh: "通行证属于另一个城瘾账号", en: "Pass Belongs to Another Chein Account")
    static let nothingToRestore = CheinCopy(zh: "没有可恢复的购买", en: "No Purchases to Restore")
    static let restoreFailed = CheinCopy(zh: "恢复未完成", en: "Restore Not Completed")

    static func planName(_ code: String) -> CheinCopy {
        switch code {
        case "MONTH": return month
        case "YEAR": return year
        default: return pass
        }
    }

    static func days(_ days: Int?) -> CheinCopy {
        guard let days else { return CheinCopy(zh: "", en: "") }
        return CheinCopy(zh: "\(days) 天", en: "\(days) days")
    }
}

/// What the bottom of the page says when it is not the buy button: one title, at most one line, one action.
struct L12PassShopNotice: Equatable {
    enum Action: Equatable { case retry, support, done }

    let title: CheinCopy
    var detail: CheinCopy?
    var working = false
    var action: Action?

    static func of(_ phase: L12PassShop.Phase) -> L12PassShopNotice? {
        switch phase {
        case .closed, .ready, .buying, .owned: return nil
        case .waitingForApproval: return L12PassShopNotice(title: L12PassShopCopy.waiting)
        case .delivering: return L12PassShopNotice(title: L12PassShopCopy.delivering, detail: L12PassShopCopy.paid, working: true)
        case .failed(let failure):
            switch failure {
            case .purchase: return L12PassShopNotice(title: L12PassShopCopy.purchaseFailed, action: .retry)
            case .undelivered: return L12PassShopNotice(title: L12PassShopCopy.undelivered, detail: L12PassShopCopy.paid, action: .retry)
            case .support: return L12PassShopNotice(title: L12PassShopCopy.undelivered, detail: L12PassShopCopy.paid, action: .support)
            case .otherAccount: return L12PassShopNotice(title: L12PassShopCopy.otherAccount, action: .done)
            case .nothingToRestore: return L12PassShopNotice(title: L12PassShopCopy.nothingToRestore, action: .done)
            case .restore: return L12PassShopNotice(title: L12PassShopCopy.restoreFailed, action: .done)
            }
        }
    }
}

/// `pickRow` list (HTML proto/pages/ticketing-a/zzz-r2-1219f.js :61, :644): one row per plan, the radio first, the
/// name and its duration, Apple's price on the right. Rows grow with the text size.
struct L12PassPlanPicker: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    let plans: [L12PassPlan]
    @Binding var selection: String
    let locked: Bool

    var body: some View {
        L12PaperList {
            ForEach(Array(plans.enumerated()), id: \.element.code) { index, plan in
                row(plan, divider: index > 0)
            }
        }
        .disabled(locked)
        .cheinHaptic(.selection, trigger: selection)
    }

    private func price(_ plan: L12PassPlan) -> some View {
        Text(verbatim: plan.price)
            .font(.chein(.body, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(CheinPaper.ink)
    }

    private func row(_ plan: L12PassPlan, divider: Bool) -> some View {
        let on = selection == plan.code
        let days = L12PassShopCopy.days(plan.validDays).text(lang)
        return Button { selection = plan.code } label: {
            HStack(spacing: 14) {
                CheinPaperRadio(isOn: on)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L12PassShopCopy.planName(plan.code).text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                    if !days.isEmpty {
                        Text(days)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinPaper.ink2)
                    }
                    // Beside the name there is no room for the price at accessibility sizes (as `CheinPaperA1Row`).
                    if typeSize.isAccessibilitySize { price(plan) }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                if !typeSize.isAccessibilitySize {
                    Spacer(minLength: 8)
                    price(plan)
                }
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinPaperRowPress())
        .overlay(alignment: .top) {
            if divider { CheinPaperHairline(inset: 54) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("market.membership.plan.\(plan.code)")
    }
}

/// The bottom of the page: the buy button or the notice, Restore Purchases, and the two links.
struct L12PassShopDock: View {
    @Environment(\.cheinLang) private var lang
    let shop: L12PassShop
    let planCode: String
    let openTerms: () -> Void
    let openPrivacy: () -> Void
    let openSupport: () -> Void
    @State private var retrying = false

    var body: some View {
        L12PaperDock {
            if let notice = L12PassShopNotice.of(shop.phase) {
                noticeView(notice)
            } else if shop.showsPlans {
                buyButton
            }
            Button {
                Task { await shop.onRestore?() }
            } label: {
                ZStack {
                    Text(L12PassShopCopy.restore.text(lang)).opacity(shop.restoring ? 0 : 1)
                    if shop.restoring { ProgressView().tint(CheinPaper.ink) }
                }
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L12TabDimStyle())
            .disabled(shop.restoring || shop.phase == .buying || shop.phase == .delivering)
            .accessibilityLabel((shop.restoring ? L12PassShopCopy.restoring : L12PassShopCopy.restore).text(lang))
            .accessibilityIdentifier("market.membership.restore")
            links
        }
        .onChange(of: shop.phase) { _, next in
            guard let notice = L12PassShopNotice.of(next) else { return }
            AccessibilityNotification.Announcement(notice.title.text(lang)).post()
        }
    }

    private var buyButton: some View {
        let buying = shop.phase == .buying
        return Button {
            Task { await shop.onBuy?(planCode) }
        } label: {
            if buying { ProgressView().tint(CheinPaper.onPrimary) } else { Text(L12PassShopCopy.buy.text(lang)) }
        }
        .buttonStyle(CheinDockButtonStyle(.primary))
        .disabled(buying || shop.restoring)
        .accessibilityLabel((buying ? L12PassShopCopy.buying : L12PassShopCopy.buy).text(lang))
        .accessibilityIdentifier("market.membership.buy")
    }

    @ViewBuilder private func noticeView(_ notice: L12PassShopNotice) -> some View {
        VStack(spacing: 4) {
            if notice.working { ProgressView().tint(CheinPaper.ink).padding(.bottom, 4).accessibilityHidden(true) }
            Text(notice.title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
            if let detail = notice.detail {
                Text(detail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        .accessibilityElement(children: .combine)
        if let action = notice.action {
            Button {
                switch action {
                case .support: openSupport()
                case .retry, .done: again()
                }
            } label: {
                if retrying { ProgressView().tint(CheinPaper.onPrimary) } else { Text(title(action).text(lang)) }
            }
            .buttonStyle(CheinDockButtonStyle(.primary))
            .disabled(retrying)
            .accessibilityLabel(title(action).text(lang))
            .accessibilityIdentifier("market.membership.notice")
        }
    }

    private func title(_ action: L12PassShopNotice.Action) -> CheinCopy {
        switch action {
        case .retry: return L12PassShopCopy.retry
        case .support: return L12PassShopCopy.support
        case .done: return L12PassShopCopy.done
        }
    }

    private func again() {
        guard !retrying else { return }
        retrying = true
        Task {
            await shop.onRetry?()
            retrying = false
        }
    }

    private var links: some View {
        HStack(spacing: 20) {
            link(L12PassShopCopy.terms, action: openTerms)
            link(L12PassShopCopy.privacy, action: openPrivacy)
        }
        .frame(maxWidth: .infinity)
    }

    private func link(_ copy: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(copy.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L12TabDimStyle())
    }
}
