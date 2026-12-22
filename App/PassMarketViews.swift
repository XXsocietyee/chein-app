import CoreFoundation
import SwiftUI

// Mini-program `subpackageMember/market/passes` (list: on sale / my orders / gifts), `market/pass` (detail + quote),
// and `market/gift` (claim a gift). Purchase and gift claim stay OFF (`MPCommerceGate`): the offer and the quote are
// drawn read-only with one sentence where the pay buttons would be. Every number is a server fact; unknown is an em dash.

enum PassMarketTab: String, CaseIterable, Identifiable, Hashable {
    case shop, orders, gifts
    var id: String { rawValue }
    var title: LocalizedStringKey {
        switch self {
        // Owner 2026-12-01 (v1 without IAP): with purchases off the first tab is the player's own pass, not a shop.
        case .shop: MPCommerceGate.purchasesEnabled ? "mp.pass.tab.shop" : "mp.pass.tab.mine"
        case .orders: "mp.pass.tab.orders"
        case .gifts: "mp.pass.tab.gifts"
        }
    }
}

/// Server `productKind` 1...8.
enum PassProductKind: Int, Equatable {
    case singleLevel = 1, cityBundle, timedPass, fixedYear, group, schoolGroup, giftPass, extraSeat
    var label: LocalizedStringKey {
        switch self {
        case .singleLevel: "mp.pass.kind.single"
        case .cityBundle: "mp.pass.kind.city"
        case .timedPass: "mp.pass.kind.timed"
        case .fixedYear: "mp.pass.kind.year"
        case .group: "mp.pass.kind.group"
        case .schoolGroup: "mp.pass.kind.school"
        case .giftPass: "mp.pass.kind.gift"
        case .extraSeat: "mp.pass.kind.extraSeat"
        }
    }
}

/// Validity wording: fixed periods are a fixed period (never "subscription"); first-use products count from first play.
enum PassValidity: Equatable {
    case daysAfterPurchase(Int)
    case fixedRange(from: String, to: String)
    case fixedUntil(String)
    case daysFromFirstPlay(Int)

    var text: Text {
        switch self {
        case .daysAfterPurchase(let days): Text("mp.pass.validity.afterPurchase \(days)")
        case .fixedRange(let from, let to): Text(verbatim: "\(from) – \(to)")
        case .fixedUntil(let to): Text("mp.pass.validity.until \(to)")
        case .daysFromFirstPlay(let days): Text("mp.pass.validity.firstPlay \(days)")
        }
    }
}

struct PassProductCard: Identifiable, Equatable {
    let id: String
    let name: String
    let kind: PassProductKind?
    let city: String?
    let validity: PassValidity?
    /// Seats when more than one (one-person products show no seat line).
    let seats: Int?
    /// "¥99.00" (cash) and points; both nil means no price line (never 0).
    let cashPriceText: String?
    let pointsPrice: Int?
    let topics: [String]
    let giftAllowed: Bool
    let giftOnly: Bool
    let isExtraSeat: Bool
    /// Ticket face text for the hero (server city / kind).
    let faceText: String?
    /// r17-L24 c8 P1-4: server 单买 ¥A · 省 ¥B; nil hides the line.
    var savingText: String? = nil

    var coverCount: Int { topics.count }
}

enum PassOrderState: Equatable {
    case paid, paidAwaitingFirstPlay, paidGift
    case pendingCash(blockedReason: String?)
    case cancelled, refunded, unknown

    var text: Text {
        switch self {
        case .paid: Text("mp.pass.order.paid")
        case .paidAwaitingFirstPlay: Text("mp.pass.order.awaitingFirstPlay")
        case .paidGift: Text("mp.pass.order.paidGift")
        case .pendingCash(let reason):
            if let reason { Text("mp.pass.order.pendingReason \(reason)") } else { Text("mp.pass.order.pending") }
        case .cancelled: Text("mp.pass.order.cancelled")
        case .refunded: Text("mp.pass.order.refunded")
        case .unknown: Text("mp.common.statusUnknown")
        }
    }
}

struct PassOrderRow: Identifiable, Equatable {
    let id: String
    /// Product name when the catalog knows it; nil reads "Pass order".
    let name: String?
    let state: PassOrderState
    let amountText: String?
    let timeText: String?
}

enum PassGiftStatus: Equatable { case pending, claimed, expired, revoked, unknown }

struct PassGiftRow: Identifiable, Equatable {
    let id: String
    let status: PassGiftStatus
    let claimDeadlineText: String?
    let timeText: String?
    /// mp-mine r3: MP giftRow `name` (catalog product name). Nil keeps the state as the row title.
    var name: String? = nil

    func stateText(bought: Bool) -> Text {
        switch status {
        case .pending: bought ? Text("mp.pass.gift.pendingBought") : Text("mp.pass.gift.pending")
        case .claimed: Text("mp.pass.gift.claimed")
        case .expired: Text("mp.pass.gift.expired")
        case .revoked: bought ? Text("mp.pass.gift.revokedBought") : Text("mp.pass.gift.revoked")
        case .unknown: Text("mp.common.statusUnknown")
        }
    }
}

/// Platform pass (membership) entry on the shop tab; nil when the server says the pass is not enabled or the account is a merchant.
enum PassMemberEntrySide: Equatable {
    case activeUntil(String)
    case plans(String)
    case themeCount(Int)
    case none
}

struct PassMarketContent: Equatable {
    var products: [PassProductCard]
    var orders: [PassOrderRow]
    var giftsBought: [PassGiftRow]
    var giftsReceived: [PassGiftRow]
    /// City-pass subscription orders (`GET /api/platform-pass/orders`), listed first in 我的订单.
    var passOrders: [PlatformPassSubscriptionOrder] = []
}

struct PassMarketState: Equatable {
    var content: MPLoad<PassMarketContent> = .loading
    /// `/api/user/info.point`; nil hides the balance card (never 0).
    var pointBalance: Int? = nil
    var member: PassMemberEntrySide? = nil
    /// Quiet refresh failed while content stays on screen.
    var refreshFailed = false
    /// False for a guest: the on-sale tab still loads; 我的订单 and 礼品 ask to sign in.
    var signedIn = true
    /// `ChannelRedeemSource.status`. The 兑换码 row is shown only when this is true.
    var platformCodeEnabled = false
}

/// Logic stub for Cursor: `/api/marketing/product/list|orders|gifts/bought|gifts/received`, `/api/platform-pass`, `/api/user/info`.
@MainActor protocol PassMarketBinding: AnyObject, Observable {
    var state: PassMarketState { get }
    func load(quiet: Bool)
}

@MainActor struct PassMarketHost: View {
    let binding: any PassMarketBinding
    var initialTab: PassMarketTab = .shop
    @State private var route: MPParityRoute?
    @State private var loadedOnce = false
    /// MP passes `redeemEnabled`: only a signed-in player whose status read says on sees the 兑换码 row.
    @State private var redeemEnabled = false
    @Environment(\.mpParity) private var bindings
    /// Points history (`POST /api/points/list`). Nil keeps the balance card read-only.
    @Environment(\.passMarketPointsDestination) private var pointsDestination
    /// cloud-1205 page-motion: a pass row zooms into the pass detail it opens (iOS 18+; a plain push on iOS 17 and
    /// under Reduce Motion). The rows mark themselves with `cyHeroSourceInherited(product.id)`.
    @Namespace private var hero

    var body: some View {
        if MPCommerceGate.passesSoldOnIOS {
            market
        } else {
            // QA-218: iOS v1 sells no passes — 通行证暂未开放, no product list, price or buy button, and no read.
            PassesNotOpenView(title: "mp.pass.title")
        }
    }

    private var market: some View {
        PassMarketView(state: binding.state, initialTab: initialTab,
                       onReload: { binding.load(quiet: $0) },
                       onOpenProduct: bindings.passDetail == nil ? nil : { route = .pass(productID: $0) },
                       onOpenMembership: { route = .reveal(paid: nil) },
                       onOpenLibrary: bindings.passLibrary == nil ? nil : { route = .library(kind: .all) },
                       pointsDestination: pointsDestination,
                       onOpenPassOrder: bindings.passOrder == nil ? nil : { route = .passOrder(orderNo: $0) },
                       onSignIn: { PlayerJourneySignInBridge.shared.request() },
                       onOpenPlatformCode: { route = .platformCode },
                       onOpenRedeem: redeemEnabled ? { route = .platformCode } : nil)
            .cyHeroNamespace(hero)
            // Mini-program onShow: the first appearance loads with a skeleton; coming back (from detail, reveal,
            // membership) refreshes quietly so a list already on screen never flashes back to loading.
            .task {
                binding.load(quiet: loadedOnce)
                loadedOnce = true
                // MP loadRedeem(): signed out, closed or unreadable → no row.
                if bindings.isSignedIn?() == true, let read = bindings.passRedeemEnabled { redeemEnabled = await read() }
                else { redeemEnabled = false }
            }
            // Same push as `mpParityRouteDestination($route)`, with the zoom pairing on the pass detail only.
            .navigationDestination(item: $route) { route in
                if case .pass(let productID) = route {
                    MPParityDestination(route: route).cyHeroDestination(productID, in: hero)
                } else {
                    MPParityDestination(route: route)
                }
            }
    }
}

struct PassMarketView: View {
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @QuestifyReduceMotion private var reduceMotion
    let state: PassMarketState
    var initialTab: PassMarketTab = .shop
    let onReload: (_ quiet: Bool) -> Void
    let onOpenProduct: ((String) -> Void)?
    let onOpenMembership: () -> Void
    let onOpenLibrary: (() -> Void)?
    /// Points history destination (mini-program `points-history`); nil keeps the balance card read-only.
    let pointsDestination: (() -> AnyView)?
    /// City-pass order row → `market/pass-order?orderNo=`. Nil keeps the rows read-only.
    var onOpenPassOrder: ((String) -> Void)? = nil
    /// Guest on 我的订单 / 礼品: `ensureLoginFor('登录后查看自己的订单和礼品')`.
    var onSignIn: (() -> Void)? = nil
    /// Opens `market/gift?mode=code` when the server says platform codes are on.
    var onOpenPlatformCode: (() -> Void)? = nil
    /// MP 兑换码 row (`goRedeem` → `gift?mode=code`) from the host's own status read. Nil hides it unless
    /// `state.platformCodeEnabled` already shows the row.
    var onOpenRedeem: (() -> Void)? = nil

    @State private var tab: PassMarketTab = .shop
    @State private var didSetTab = false

    var body: some View {
        ScrollView {
            VStack(spacing: CYDS.Space.x4) {
                CYFullBleedHero(height: state.pointBalance != nil ? 250 : 210, blurStart: 0.34) {
                    marketHeroBackdrop
                } caption: {
                    VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                        HStack(spacing: CYDS.Space.x3) {
                            PassSealMark()
                            Text("mp.pass.title")
                                .cyText(.pageTitle, weight: .bold)
                                .foregroundStyle(CYDS.Tone.text)
                        }
                        if let balance = state.pointBalance {
                            balanceRow(balance)
                        }
                    }
                }
                Picker(selection: $tab) {
                    ForEach(PassMarketTab.allCases) { item in
                        Text(item.title).tag(item).accessibilityIdentifier("passMarket.tab.\(item.rawValue)")
                    }
                } label: { EmptyView() }
                .cyAdaptiveSegmented()
                .sensoryFeedback(.selection, trigger: tab)
                .padding(.horizontal, CYDS.Space.pageX)
                if state.refreshFailed {
                    CYGroupedSectionCard { CYOfflineStrip() }
                }
                marketPhaseContent
            }
            .padding(.bottom, CYDS.Space.x8)
        }
        .ignoresSafeArea(edges: .top)
        .background(CYDS.Tone.bg)
        .cyMotion(.smooth, value: tab)
        .cyMotion(.smooth, value: state.content)
        .refreshable { onReload(true) }
        .cyPushedChrome(domain: .player)
        .cyPlainPlayer()
        .cyPageTitle("mp.pass.title")
        .onAppear { if !didSetTab { tab = initialTab; didSetTab = true } }
    }

    private var marketHeroBackdrop: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: CYDS.Tone.raised, location: 0),
                    .init(color: CYDS.Tone.card, location: 0.55),
                    .init(color: CYDS.Tone.bg, location: 1)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            MPAsset.BannerCover.routeCityCover
                .resizable()
                .scaledToFill()
                .opacity(0.22)
        }
    }

    @ViewBuilder private var marketPhaseContent: some View {
        switch state.content {
        case .loading:
            CYSkeleton(variant: .card, label: "cy.state.loading")
                .padding(.horizontal, CYDS.Space.pageX)
                .accessibilityIdentifier("passMarket.loading")
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        case .failed(let message):
            ContentUnavailableView {
                Label { message.map { Text(verbatim: $0) } ?? Text("mp.common.loadFailed") } icon: { Image(systemName: "exclamationmark.triangle") }
            } actions: { CYStateActions {
                Button { onReload(false) } label: { Text("action.retry") }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("passMarket.retry")
            } }
            .padding(.top, CYDS.Space.x6)
            .accessibilityIdentifier("passMarket.error")
            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        case .ready(let content):
            switch tab {
            case .shop: shop(content).transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .orders where !state.signedIn, .gifts where !state.signedIn: signInPrompt.transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .orders: orders(content).transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .gifts: gifts(content).transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
        }
    }

    private var signInPrompt: some View {
        ContentUnavailableView {
            Label("mp.pass.signIn.orders", systemImage: "person.crop.circle")
        } actions: { CYStateActions {
            if let onSignIn {
                Button(action: onSignIn) { Text("mp.pass.signIn.action") }
                    .buttonStyle(.cy(.primary))
                    .accessibilityIdentifier("passMarket.signIn")
            }
        } }
        .accessibilityIdentifier("passMarket.signInPrompt")
    }

    // r2-store balance row: read-only server balance; points are earned, never sold (no top-up packs here).
    @ViewBuilder private func balanceRow(_ balance: Int) -> some View {
        let label = LabeledContent {
            if pointsDestination != nil { Text("mp.pass.pointsHistory") }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text("mp.pass.points").font(.subheadline).foregroundStyle(.secondary)
                Text(balance, format: .number).cyText(.dataXL)
                    .cyNumericRoll(Double(balance))
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("passMarket.points")
        if let pointsDestination {
            NavigationLink { pointsDestination() } label: { label }
        } else {
            label
        }
    }

    /// A list row that runs an action and reads like a navigation row (title, optional sub line, chevron).
    private func actionRow<Title: View>(_ action: @escaping () -> Void, @ViewBuilder title: () -> Title) -> some View {
        Button(action: action) {
            HStack {
                title()
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text3)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: CYDS.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(CYDS.Tone.text)
    }

    @ViewBuilder private func shop(_ content: PassMarketContent) -> some View {
        if let member = state.member {
            CYGroupedSectionCard {
                actionRow(onOpenMembership) { memberLabel(member) }
                    .accessibilityIdentifier("passMarket.member")
            }
        }
        // Owner 2026-12-01 (v1 without IAP): products on sale are listed only while purchases are on.
        let listsProducts = MPCommerceGate.purchasesEnabled && !content.products.isEmpty
        if !listsProducts && state.member == nil {
            ContentUnavailableView {
                if MPCommerceGate.purchasesEnabled {
                    Label { Text("mp.pass.empty.shop").accessibilityIdentifier("passMarket.shop.empty") } icon: { Image(systemName: "tray") }
                } else {
                    Label { Text("mp.pass.empty.mine").accessibilityIdentifier("passMarket.mine.empty") } icon: { Image(systemName: "key") }
                }
            }
            .padding(.top, CYDS.Space.x6)
        }
        if listsProducts {
            CYGroupedSectionCard {
                ForEach(Array(content.products.enumerated()), id: \.element.id) { index, product in
                    if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
                    Group {
                        if let onOpenProduct {
                            actionRow({ onOpenProduct(product.id) }) { PassProductCardView(product: product) }
                                .cyHeroSourceInherited(product.id, cornerRadius: CYDS.Radius.inner)
                        } else {
                            PassProductCardView(product: product)
                        }
                    }
                    .accessibilityIdentifier("passMarket.product.\(product.id)")
                }
            }
        }
        let openRedeem = (state.platformCodeEnabled ? onOpenPlatformCode : nil) ?? onOpenRedeem
        if (state.member != nil && onOpenLibrary != nil) || openRedeem != nil {
            CYGroupedSectionCard {
                if state.member != nil, let onOpenLibrary {
                    actionRow(onOpenLibrary) { Text("mp.pass.library").cyText(.cardTitle) }
                        .accessibilityIdentifier("passMarket.library")
                }
                if state.member != nil && onOpenLibrary != nil && openRedeem != nil {
                    Divider().overlay(CYDS.Tone.hairline)
                }
                // One 兑换码 row: the session state's flag (tip) or the host's status read (member-a), never both.
                if let openRedeem {
                    actionRow(openRedeem) { Text("mp.pass.redeem").cyText(.cardTitle) }
                        .accessibilityIdentifier("passMarket.redeem")
                }
            }
        }
    }

    private func memberLabel(_ side: PassMemberEntrySide) -> some View {
        // MP `mk-member` is text only (通行证 + side line) with a chevron; no emblem.
        VStack(alignment: .leading, spacing: 2) {
            Text("mp.pass.member").font(.headline)
            Group {
                switch side {
                case .activeUntil(let until): Text("mp.pass.member.until \(until)")
                case .plans(let plans): Text(verbatim: plans)
                case .themeCount(let count): Text("mp.pass.member.count \(count)")
                case .none: EmptyView()
                }
            }
            .font(.subheadline).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func orders(_ content: PassMarketContent) -> some View {
        let rows = content.orders
        if rows.isEmpty && content.passOrders.isEmpty {
            ContentUnavailableView {
                Label { Text("mp.pass.empty.orders").accessibilityIdentifier("passMarket.orders.empty") } icon: { Image(systemName: "tray") }
            }
            .padding(.top, CYDS.Space.x6)
        } else {
            if !content.passOrders.isEmpty { CYGroupedSectionCard { passOrders(content.passOrders) } }
            if !rows.isEmpty { CYGroupedSectionCard { catalogOrders(rows) } }
        }
    }

    /// Order rows: name column beside amount + time; stacked (same order, leading) at accessibility sizes.
    private var orderColumns: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
    }

    /// `market/passes` 通行证订单 group: name + sub, status (and refund progress), amount, then `time` under it. Tap opens the order.
    private func passOrders(_ rows: [PlatformPassSubscriptionOrder]) -> some View {
        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
            if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
            // a11y-dt r3: at accessibility sizes amount + time go under the name (same order) instead of squeezing it;
            // a missing amount is spoken "Unknown" / "未知", not "dash".
            let line = orderColumns {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: row.name).cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                    Text(verbatim: [row.sub, row.refundText.isEmpty ? row.stateText : row.refundText]
                        .filter { !$0.isEmpty }.joined(separator: " · "))
                        .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                }
                if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
                    Text(verbatim: row.amount.isEmpty ? MPText.unknown : LocaleDisplay.yuanAmounts(in: MPParityBindings.moneyText(row.amount), locale: locale))
                        .cyText(.numericBody).foregroundStyle(CYDS.Tone.text)
                        .accessibilityLabel(row.amount.isEmpty ? Text("growth.unknownValue") : Text(verbatim: LocaleDisplay.yuanAmounts(in: MPParityBindings.moneyText(row.amount), locale: locale)))
                    if !row.time.isEmpty {
                        Text(verbatim: LocaleDisplay.civil(row.time, locale: locale)).cyText(.meta).foregroundStyle(CYDS.Tone.text2).monospacedDigit()
                    }
                }
            }
            .accessibilityElement(children: .combine)
            Group {
                if let onOpenPassOrder {
                    actionRow({ onOpenPassOrder(row.orderNo) }) { line }
                } else {
                    line
                }
            }
            .accessibilityIdentifier("passMarket.passOrder.\(row.orderNo)")
        }
    }

    private func catalogOrders(_ rows: [PassOrderRow]) -> some View {
        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
            if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
            orderColumns {
                VStack(alignment: .leading, spacing: 2) {
                    (row.name.map { Text(verbatim: $0) } ?? Text("mp.pass.order.fallbackName"))
                        .cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                    row.state.text.cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                }
                if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
                    if let amount = row.amountText { Text(verbatim: LocaleDisplay.yuanAmounts(in: amount, locale: locale)).cyText(.numericBody).foregroundStyle(CYDS.Tone.text) }
                    if let time = row.timeText { Text(verbatim: time).cyText(.meta).foregroundStyle(CYDS.Tone.text2) }
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("passMarket.order.\(row.id)")
        }
    }

    @ViewBuilder private func gifts(_ content: PassMarketContent) -> some View {
        if content.giftsBought.isEmpty && content.giftsReceived.isEmpty {
            ContentUnavailableView {
                Label { Text("mp.pass.empty.gifts").accessibilityIdentifier("passMarket.gifts.empty") } icon: { Image(systemName: "tray") }
            }
            .padding(.top, CYDS.Space.x6)
        } else {
            if !content.giftsBought.isEmpty {
                CYGroupedSectionCard("mp.pass.gift.sent") {
                    ForEach(Array(content.giftsBought.enumerated()), id: \.element.id) { index, row in
                        if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
                        giftRow(row, bought: true)
                    }
                }
            }
            if !content.giftsReceived.isEmpty {
                CYGroupedSectionCard("mp.pass.gift.received") {
                    ForEach(Array(content.giftsReceived.enumerated()), id: \.element.id) { index, row in
                        if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
                        giftRow(row, bought: false)
                    }
                }
            }
        }
    }

    private func giftRow(_ row: PassGiftRow, bought: Bool) -> some View {
        LabeledContent {
            if let time = row.timeText { Text(verbatim: time).monospacedDigit() }
        } label: {
            // MP gift row: title = name || state; the state moves to the sub line when a name is known.
            VStack(alignment: .leading, spacing: 2) {
                if let name = row.name {
                    Text(verbatim: name)
                    row.stateText(bought: bought).font(.subheadline).foregroundStyle(.secondary)
                } else {
                    row.stateText(bought: bought)
                }
                if let deadline = row.claimDeadlineText {
                    Text("mp.pass.gift.deadline \(deadline)").font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("passMarket.gift.\(row.id)")
    }
}

/// Shop row content: kind + city line, name, validity, "includes N works · seats", price.
struct PassProductCardView: View {
    let product: PassProductCard
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ViewBuilder private var coverText: some View {
        if product.coverCount > 0 {
            if let seats = product.seats {
                Text("mp.pass.coverSeats \(product.coverCount) \(seats)")
            } else {
                Text("mp.pass.cover \(product.coverCount)")
            }
        }
    }

    /// Sweep 8b103a0d8 en-t5-pass-market: the stacked foot put the price on the leading edge while the next card kept it
    /// trailing, so prices in one list did not line up. Outside accessibility sizes the stacked price stays trailing
    /// (MP `mk-card__foot` is `justify-content: space-between`); at accessibility sizes it reads leading.
    private func stackedFoot(priceAlignment: Alignment) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            coverText
            PassPriceText(cash: product.cashPriceText, points: product.pointsPrice).font(.headline)
                .frame(maxWidth: .infinity, alignment: priceAlignment)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                if let kind = product.kind {
                    Text(kind.label).font(.footnote.weight(.semibold)).foregroundStyle(.tint)
                }
                if let city = product.city { Text(verbatim: city).font(.footnote).foregroundStyle(.secondary) }
            }
            Text(verbatim: product.name).font(.headline).foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
            if let validity = product.validity { validity.text.font(.subheadline).foregroundStyle(.secondary) }
            // MP passes/index.wxml:34-36 mk-card__foot: cover line and price share one row when both fit on
            // one line; otherwise (long English, large text) the price stacks under the cover line instead of
            // breaking "Covers 3 plays · 2 people" mid-phrase.
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    stackedFoot(priceAlignment: .leading)
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            coverText
                                .fixedSize(horizontal: true, vertical: false)
                            Spacer(minLength: 8)
                            PassPriceText(cash: product.cashPriceText, points: product.pointsPrice).font(.headline)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        stackedFoot(priceAlignment: .trailing)
                    }
                }
            }
            .font(.subheadline).foregroundStyle(.secondary)
            if let saving = product.savingText {
                Text(verbatim: saving).font(.subheadline.weight(.semibold)).foregroundStyle(.tint)
                    .accessibilityIdentifier("passMarket.product.saving")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Unit price only: "¥99.00 / 300 points"; nothing when both are missing.
struct PassPriceText: View {
    @Environment(\.locale) private var locale
    let cash: String?
    let points: Int?
    var body: some View {
        HStack(spacing: 4) {
            if let cash { Text(verbatim: LocaleDisplay.yuanAmounts(in: cash, locale: locale)) }
            if cash != nil && points != nil { Text(verbatim: "/") }
            if let points { Text("mp.pass.points.amount \(points)") }
        }
        .monospacedDigit()
        .foregroundStyle(.primary)
    }
}

// MARK: - Detail

enum PassBuyState: Equatable {
    case loading
    /// Refused quote or closed channel: the reason sentence only, no buttons.
    case unavailable(reason: String?)
    /// Group / school products: go through the registration checkout (activity signup), not this page.
    case checkout(activityID: String?, ticketID: String?)
    /// Group quote failed: MP `market/pass` buy.state `requote` (报价暂不可用 + 重试, index.js:108, wxml:42).
    case requote
    /// Quote allows these pay modes. Drawn read-only while `MPCommerceGate.purchasesEnabled` is false.
    case buyable(payModes: [PassPayMode], cashReason: String?)
    /// Guest: 购买 asks to sign in first (`market/pass` index.js:80).
    case signIn
}

struct PassPayMode: Identifiable, Equatable {
    enum Mode: Int { case cash = 1, points = 2 }
    let mode: Mode
    /// "Pay ¥99.00" / "Redeem 300 points", formatted from the quote.
    let amountText: String
    var id: Int { mode.rawValue }
}

struct PassCheckoutRow: Identifiable, Equatable {
    enum Kind: String { case price, cash, points }
    let kind: Kind
    let valueText: String
    /// Cash closed: the reason under the label and the row dimmed.
    let note: String?
    let off: Bool
    var id: String { kind.rawValue }
}

struct PassDetailState: Equatable {
    var product: MPLoad<PassProductCard> = .loading
    var forGift = false
    var buy: PassBuyState = .loading
    var checkout: [PassCheckoutRow] = []
    /// r3-pass unlock steps after a self-use PAID order (never set while the purchase gate is OFF).
    var unlockSteps: [PassUnlockStep] = []
    /// Gift bought: the claim link from the order reply (shown once in the 礼品已买好 sheet). Never set while the gate is OFF.
    var giftShare: PassGiftShare? = nil
    /// Group/school quote from `/api/marketing/group-checkout/quote`. Nil for other kinds.
    var groupQuote: MPLoad<GroupCheckoutDisplay>? = nil
    /// First topic on the product, for the activation panel. Nil shows the empty state.
    var activateTopicID: String? = nil
}

/// pass-unlock-view.js `unlockSteps`: one step per server fact (已到账 / 可玩主题 / 有效期 / 同行); no fact, no step.
struct PassUnlockStep: Identifiable, Equatable {
    let id: String
    let eyebrow: String
    let title: String
    let line: String?
    let rows: [String]
    /// Set only for a paid self-use seat order that names a primary registration. The overlay stays behind the purchase gate.
    var inviteRegistrationID: Int? = nil
}

/// `pass-unlock-view.js` steps, shown only while purchases are enabled. v1 keeps the list empty.
enum PassSeatUnlock {
    static func display(enabled: Bool, product: TopicPurchaseUnlockProduct?, order: TopicPurchaseUnlockOrder?) -> [PassUnlockStep] {
        guard enabled else { return [] }
        return TopicPurchaseSeatUnlock.steps(product: product, order: order).map { step in
            PassUnlockStep(id: step.id, eyebrow: step.eyebrow, title: step.title, line: step.line, rows: step.rows, inviteRegistrationID: step.inviteRegistrationID)
        }
    }
}

struct PassGiftShare: Identifiable, Equatable {
    let url: URL
    var id: String { url.absoluteString }
}

/// Logic stub for Cursor: `/api/marketing/product/{id}`, `/quote` (fulfillment SELF / GIFT). Order / pay / unlock stay unbound.
@MainActor protocol PassDetailBinding: AnyObject, Observable {
    var state: PassDetailState { get }
    func load()
    func setForGift(_ forGift: Bool)
    /// Unlock steps finished or gift sheet closed: the mini-program redirects to passes (orders / gifts tab).
    func dismissResult()
}

extension PassDetailBinding {
    func dismissResult() {}
}

@MainActor struct PassDetailHost: View {
    let binding: any PassDetailBinding
    var onOpenCheckout: ((String, String?) -> Void)? = nil
    @State private var route: MPParityRoute?

    var body: some View {
        if MPCommerceGate.passesSoldOnIOS {
            detail
        } else {
            // QA-218: a link to one pass shows 通行证暂未开放 too: no price, no 购买 or sign-in-to-buy, and no read.
            PassesNotOpenView(title: "mp.pass.title")
        }
    }

    private var detail: some View {
        PassDetailView(state: binding.state, onRetry: { binding.load() }, onSetForGift: { binding.setForGift($0) },
                       onOpenCheckout: onOpenCheckout ?? openActivitySignup,
                       onResultDone: { gift in
                           binding.dismissResult()
                           route = .passes(tab: gift ? .gifts : .orders)
                       },
                       onSignIn: { PlayerJourneySignInBridge.shared.request() })
            .task { binding.load() }
            .mpParityRouteDestination($route)
    }

    /// Group / school product 去报名: MP `baoming?activityId&ticketId`. The native baoming route lands on the activity
    /// with the registration sheet open and the pass ticket preselected (MKT-2-1). A malformed ticket id is dropped,
    /// so signup still opens and asks for the ticket.
    private func openActivitySignup(_ activityID: String, _ ticketID: String?) {
        guard let id = Int(activityID), id > 0, String(id) == activityID else { return }
        var query = ["activityId": activityID]
        if let ticketID, let t = Int(ticketID), t > 0, String(t) == ticketID { query["ticketId"] = ticketID }
        route = .screen(page: "pages/activity/baoming/baoming", query: query)
    }
}

struct PassDetailView: View {
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @QuestifyReduceMotion private var reduceMotion
    let state: PassDetailState
    let onRetry: () -> Void
    let onSetForGift: (Bool) -> Void
    /// Activity signup for group products (activityID, ticketID). Nil hides the button and keeps the sentence.
    let onOpenCheckout: ((String, String?) -> Void)?
    /// Unlock steps finished (false) or gift sheet closed (true).
    var onResultDone: (Bool) -> Void = { _ in }
    /// Guest 购买 → sign in.
    var onSignIn: (() -> Void)? = nil

    private enum ForWhom: String, CaseIterable, Identifiable { case me, gift; var id: String { rawValue } }

    var body: some View {
        Group {
            switch state.product {
            case .loading:
                ScrollView {
                    CYSkeleton(variant: .detail, label: "cy.state.loading") // k60 #88, P42
                        .padding(.horizontal)
                }
                .accessibilityIdentifier("passDetail.loading")
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .failed(let reason):
                ContentUnavailableView {
                    Label { reason.map { Text(verbatim: $0) } ?? Text("mp.common.loadFailed") } icon: { Image(systemName: "exclamationmark.triangle") }
                } actions: { CYStateActions {
                    // MP `market/pass` index.js:61: a server reason (off sale, not found …) takes 返回; a read failure takes 重试.
                    if reason != nil {
                        Button { dismiss() } label: { Text("action.back") }
                            .buttonStyle(.cy(.secondary))
                            .accessibilityIdentifier("passDetail.back")
                    } else {
                        Button(action: onRetry) { Text("action.retry") }
                            .buttonStyle(.cy(.secondary))
                            .accessibilityIdentifier("passDetail.retry")
                    }
                } }
                .accessibilityIdentifier("passDetail.error")
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .ready(let product):
                content(product)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
        }
        .cyMotion(.smooth, value: state.product)
        .cyPushedChrome(domain: .player)
        .cyPlainPlayer()
        .navigationTitle(state.product.value.map { Text(verbatim: $0.name) } ?? Text(verbatim: ""))
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if MPCommerceGate.purchasesEnabled, !state.unlockSteps.isEmpty {
                PassUnlockStepsView(steps: state.unlockSteps, face: state.product.value?.faceText ?? state.product.value?.name ?? "") { onResultDone(false) }
                    .transition(.opacity)
            }
        }
        .cySheet(item: Binding(get: { state.giftShare }, set: { if $0 == nil { onResultDone(true) } })) { share in
            PassGiftReadySheet(share: share, productName: state.product.value?.name ?? "")
        }
    }

    private func content(_ product: PassProductCard) -> some View {
        ScrollView {
            VStack(spacing: CYDS.Space.x4) {
                CYFullBleedHero(height: 290, blurStart: 0.34) {
                    passDetailHeroBackdrop
                } caption: {
                    CYFlipBadge(cornerRadius: CYDS.Radius.card) {
                        PassTicketHero(face: product.faceText ?? product.name)
                            .frame(maxWidth: .infinity)
                            .padding(CYDS.Space.x4)
                            .background(CYDS.Tone.card.opacity(0.84), in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                                    .strokeBorder(CYDS.Tone.hairline, lineWidth: 1)
                            }
                    } back: {
                        passTicketBack(product)
                    }
                    .frame(maxWidth: .infinity)
                }
                let rows = facts(product)
                if !rows.isEmpty {
                    CYGroupedSectionCard {
                        ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                            if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
                            LabeledContent {
                                row.1.cyText(.meta).foregroundStyle(CYDS.Tone.text)
                            } label: {
                                row.0.cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                            }
                        }
                    }
                }
                if !product.topics.isEmpty {
                    CYGroupedSectionCard("mp.pass.detail.topics") {
                        ForEach(Array(product.topics.enumerated()), id: \.offset) { index, topic in
                            if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
                            Text(verbatim: topic)
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                        }
                    }
                }
                if product.giftAllowed {
                    Picker(selection: Binding(get: { state.forGift ? ForWhom.gift : ForWhom.me }, set: { onSetForGift($0 == .gift) })) {
                        ForEach(ForWhom.allCases) { whom in
                            (whom == .me ? Text("mp.pass.detail.forMe") : Text("mp.pass.detail.forGift"))
                                .tag(whom)
                                .accessibilityIdentifier("passDetail.for.\(whom.rawValue)")
                        }
                    } label: { EmptyView() }
                    .cyAdaptiveSegmented()
                    .sensoryFeedback(.selection, trigger: state.forGift)
                    .padding(.horizontal, CYDS.Space.pageX)
                }
                // Owner 2026-12-01 (v1 without IAP): no checkout summary, group quote or buy bar while purchases are off.
                if !MPCommerceGate.purchasesEnabled {
                    EmptyView()
                } else if let groupQuote = state.groupQuote {
                    CYGroupedSectionCard {
                        GroupCheckoutPanel(phase: groupQuote, onRetry: onRetry)
                    }
                } else if !state.checkout.isEmpty {
                    CYGroupedSectionCard("mp.pass.detail.checkout") {
                        ForEach(Array(state.checkout.enumerated()), id: \.element.id) { index, row in
                            if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
                            LabeledContent {
                                Text(verbatim: row.valueText).cyText(.numericTitle)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    (row.kind == .price ? Text("mp.pass.detail.price") : row.kind == .cash ? Text("mp.pass.detail.cash") : Text("mp.pass.detail.points"))
                                        .cyText(.meta)
                                    if let note = row.note { Text(verbatim: note).cyText(.caption).foregroundStyle(CYDS.Tone.text2) }
                                }
                            }
                            .foregroundStyle(row.off ? CYDS.Tone.text2 : CYDS.Tone.text)
                        }
                    }
                }
                // mp-mine r3: MP market/pass has no 首次使用时激活 block (wxml:10-48), so none is drawn here.
            }
            .padding(.bottom, CYDS.Space.x8)
        }
        .ignoresSafeArea(edges: .top)
        .background(CYDS.Tone.bg)
        .safeAreaInset(edge: .bottom) {
            if MPCommerceGate.purchasesEnabled { bar }
        }
    }

    private var passDetailHeroBackdrop: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: CYNight.passGold2.opacity(0.5), location: 0),
                    .init(color: CYDS.Tone.card, location: 0.55),
                    .init(color: CYDS.Tone.bg, location: 1)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            MPAsset.BannerCover.routeCityCover
                .resizable()
                .scaledToFill()
                .opacity(0.24)
        }
    }

    private func passTicketBack(_ product: PassProductCard) -> some View {
        VStack(spacing: CYSpacing.xs) {
            if let kind = product.kind {
                Text(kind.label).cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text2)
            }
            Text(verbatim: product.name).cyText(.cardTitle, weight: .bold).foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center).lineLimit(2)
            if let validity = product.validity {
                validity.text.cyText(.meta).foregroundStyle(CYDS.Tone.text2)
            }
        }
        .padding(CYSpacing.md)
        .frame(maxWidth: .infinity)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .strokeBorder(CYDS.Tone.hairline, lineWidth: 1)
        }
    }

    private func facts(_ product: PassProductCard) -> [(Text, Text)] {
        var rows: [(Text, Text)] = []
        if let kind = product.kind { rows.append((Text("mp.pass.detail.kind"), Text(kind.label))) }
        if let city = product.city { rows.append((Text("mp.pass.detail.city"), Text(verbatim: city))) }
        if let validity = product.validity { rows.append((Text("mp.pass.detail.validity"), validity.text)) }
        if let seats = product.seats { rows.append((Text("mp.pass.detail.seats"), Text("mp.pass.seats \(seats)"))) }
        if state.forGift || product.seats == nil {
            rows.append((Text("mp.pass.detail.user"), (state.forGift ? Text("mp.pass.detail.userFriend") : Text("mp.pass.detail.userMe"))))
        }
        return rows
    }

    /// Bottom bar on the system bar material: one prominent action, or the read-only reason / pay facts.
    private var bar: some View {
        VStack(spacing: 8) { barContent }
            .padding()
            .frame(maxWidth: .infinity)
            .background(.bar)
    }

    @ViewBuilder private var barContent: some View {
        switch state.buy {
        case .loading:
            ProgressView { Text("mp.pass.buy.quotePending").cyShimmer(active: true) }
                .frame(minHeight: 44)
                .accessibilityIdentifier("passDetail.quoteLoading")
        case .unavailable(let reason):
            (reason.map { Text(verbatim: $0) } ?? Text("mp.pass.buy.unavailable"))
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityIdentifier("passDetail.unavailable")
        case .requote:
            Text("mp.pass.buy.requote")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            barPrimary("action.retry", identifier: "passDetail.requote") { onRetry() }
        case .signIn:
            barPrimary("mp.pass.buy.signIn", identifier: "passDetail.signIn") { onSignIn?() }
        case .checkout(let activityID, let ticketID):
            if let activityID, let onOpenCheckout {
                barPrimary("mp.pass.buy.checkout", identifier: "passDetail.checkout") { onOpenCheckout(activityID, ticketID) }
            } else {
                Text("mp.pass.buy.useCheckout").font(.subheadline).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        case .buyable(let modes, let cashReason):
            if let cashReason, state.checkout.isEmpty {
                Text(verbatim: cashReason).font(.subheadline).foregroundStyle(.secondary)
            }
            // Gate OFF: the pay modes are shown as facts, not buttons.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    ForEach(modes) { mode in
                        Text(verbatim: LocaleDisplay.yuanAmounts(in: mode.amountText, locale: locale)).font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(modes) { mode in
                        Text(verbatim: LocaleDisplay.yuanAmounts(in: mode.amountText, locale: locale)).font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                    }
                }
            }
            MPGatedNote(text: Text("mp.gate.purchase"), identifier: "passDetail.purchaseOff")
        }
    }

    /// v3 §5: the bar's one white primary — each buy state shows at most one action.
    private func barPrimary(_ title: LocalizedStringKey, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).frame(maxWidth: .infinity) }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier(identifier)
    }
}

/// cy-pass-unlock: one page per server fact, 下一步 advances, 完成 returns to the orders tab.
struct PassUnlockStepsView: View {
    let steps: [PassUnlockStep]
    let face: String
    let onDone: () -> Void
    @State private var index = 0
    @QuestifyReduceMotion private var reduceMotion

    private var isLast: Bool { index >= steps.count - 1 }

    var body: some View {
        let step = steps[min(index, steps.count - 1)]
        ZStack(alignment: .topTrailing) {
            Rectangle().fill(.background).ignoresSafeArea()
            if !isLast {
                // MP pu__skip: 跳过 on every step but the last; it ends the reveal like 完成.
                Button("mp.reveal.skip") { onDone() }
                    .buttonStyle(.cy(.link))
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .accessibilityIdentifier("passDetail.unlock.skip")
            }
            VStack(spacing: 24) {
                PassTicketHero(face: face)
                VStack(spacing: 8) {
                    Text(verbatim: step.eyebrow).font(.footnote.weight(.semibold)).foregroundStyle(.tint)
                    Text(verbatim: step.title).font(.title.weight(.bold)).foregroundStyle(.primary).multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    if let line = step.line { Text(verbatim: line).font(.subheadline).foregroundStyle(.secondary) }
                    ForEach(step.rows, id: \.self) { Text(verbatim: $0).font(.subheadline).foregroundStyle(.secondary) }
                }
                .id(step.id)
                .transition(.cyBlurSwap(reduceMotion: reduceMotion))
                // a11y-dt r3: the step progress is spoken "2 of 4" / "第 2 项，共 4 项" instead of a percentage.
                ProgressView(value: Double(min(index, steps.count - 1) + 1), total: Double(max(steps.count, 1)))
                    .frame(maxWidth: 160)
                    .accessibilityValue(Text("a11y.value.ofTotal \(Int(min(index, steps.count - 1) + 1)) \(Int(max(steps.count, 1)))"))
                Button {
                    if !isLast {
                        CYMotion.animate(.snappy, reduceMotion: reduceMotion) { index += 1 }
                    } else {
                        onDone()
                    }
                } label: {
                    Text(LocalizedStringKey(index < steps.count - 1 ? "mp.pass.unlock.next" : "mp.pass.unlock.done"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary))
                .accessibilityIdentifier("passDetail.unlock.next")
            }
            .padding(32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .cyHaptic(.success, trigger: index)
        .accessibilityIdentifier("passDetail.unlock")
    }
}

/// 礼品已买好: the claim link is shown once; neither side can play until the friend claims it.
struct PassGiftReadySheet: View {
    let share: PassGiftShare
    let productName: String

    var body: some View {
        ContentUnavailableView {
            Label { Text("mp.pass.giftReady.title") } icon: { Image(systemName: "gift.fill").foregroundStyle(.tint) }
        } description: {
            Text("mp.pass.giftReady.note")
        } actions: { CYStateActions {
            ShareLink(item: share.url, message: Text("mp.pass.giftReady.shareTitle \(productName)")) {
                Text("mp.pass.giftReady.send")
            }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier("passDetail.giftReady.send")
        } }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("passDetail.giftReady")
    }
}

/// MP `cy-pass-object` seal (`po__mark`): the brand mark `/images/cy_logo_mark.png` as a template, in the accent.
struct PassSealMark: View {
    var body: some View {
        MPAsset.BrandLogo.cyLogoMark
            .resizable()
            .renderingMode(.template)
            .scaledToFit()
            .foregroundStyle(.tint)
            .frame(width: 44, height: 44)
            .accessibilityHidden(true)
    }
}

/// r3-pass header: the MP seal over the pass face (native r2: no shards, glow or foil).
struct PassTicketHero: View {
    let face: String

    var body: some View {
        VStack(spacing: 8) {
            PassSealMark()
            Text(verbatim: face).font(.headline).lineLimit(2).multilineTextAlignment(.center)
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: face))
    }
}

// MARK: - Gift claim

enum PassGiftClaimPhase: Equatable {
    case ready
    case claimed(registrationID: String?)
    /// Reason sentence from the claim reason code ("gift already claimed", "token expired"...).
    case failed(reason: String)
    /// Network loss: same request id resent on the next tap.
    case unknown
    /// MP `MISSING_LINK_CODES` (`market/gift/index.js:10,119`): cy-empty 链接已失效 · 返回.
    case missing
}

struct PassGiftClaimState: Equatable {
    var phase: PassGiftClaimPhase = .ready
    var claiming = false
}

/// `/api/marketing/product/gifts/claim` with a stable request id (`market/gift/index.js:101-123`). Not money: MP-first.
@MainActor protocol PassGiftClaimBinding: AnyObject, Observable {
    var state: PassGiftClaimState { get }
    func claim()
}

@MainActor struct PassGiftClaimHost: View {
    let binding: any PassGiftClaimBinding
    @State private var route: MPParityRoute?
    @State private var orderID: String?
    @Environment(\.mpParity) private var bindings
    var body: some View {
        if binding.state.phase == .missing {
            MemberMissingLinkState(title: "mp.gift.linkInvalid", identifier: "passGift.missing")
        } else {
            claimView
        }
    }

    private var claimView: some View {
        // Mini-program goOrder: the claimed registration's order detail when the server returned one, else 礼品 tab.
        PassGiftClaimView(state: binding.state, onClaim: { binding.claim() }, onOpenGifts: {
            if case .claimed(let id?) = binding.state.phase, bindings.orderDetail != nil { orderID = id } else { route = .passes(tab: .gifts) }
        })
        .mpParityRouteDestination($route)
        .navigationDestination(item: $orderID) { id in bindings.orderDetail?(id) ?? AnyView(EmptyView()) }
    }
}

struct PassGiftClaimView: View {
    let state: PassGiftClaimState
    let onClaim: () -> Void
    let onOpenGifts: () -> Void
    @Environment(\.dismiss) private var dismiss

    private var failedReason: String? { if case .failed(let reason) = state.phase { return reason } else { return nil } }
    private var claimed: Bool { if case .claimed = state.phase { return true } else { return false } }

    var body: some View {
        ContentUnavailableView {
            Label {
                Group {
                    if claimed { Text("mp.gift.claimed") }
                    else if let failedReason { Text(verbatim: failedReason) }
                    else { Text("mp.gift.title") }
                }
                .accessibilityAddTraits(.updatesFrequently)
                .accessibilityIdentifier("passGift.status")
            } icon: {
                Image(systemName: claimed ? "checkmark.circle.fill" : "gift.fill")
                    .foregroundStyle(failedReason == nil ? (claimed ? Color.green : CYColor.brand) : Color.secondary)
                    .cyIconSwap(value: claimed)
                    .cySuccessBounce(trigger: claimed)
                    .accessibilityHidden(true)
            }
        } description: {
            if failedReason == nil, state.phase == .unknown { Text("mp.gift.unknown") }
        } actions: { CYStateActions {
            if failedReason == nil {
                // MP gf__bar: 领取 / 查看 / 还在确认结果 (`market/gift/index.wxml:21-27`). MKT-3-1: no app-only gate.
                // v3 §5: one white primary — 查看 once claimed, otherwise 领取 (spinner in place while claiming).
                Button {
                    if claimed {
                        onOpenGifts()
                    } else {
                        guard !state.claiming else { return }
                        onClaim()
                    }
                } label: {
                    Text(claimed ? LocalizedStringKey("mp.gift.view") : LocalizedStringKey("mp.gift.claim"))
                }
                .buttonStyle(.cy(.primary, isLoading: !claimed && state.claiming))
                .accessibilityIdentifier(claimed ? "passGift.view" : "passGift.claim")
            } else {
                // MP failed bar: secondary 返回 (`market/gift/index.wxml:18-20`).
                Button { dismiss() } label: { Text("action.back") }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("passGift.back")
            }
        } }
        .cyPushedChrome(domain: .player)
        .cyPlainPlayer()
        .navigationTitle(Text("mp.gift.nav"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Pass order (`subpackageMember/market/pass-order`)

/// City-pass order: status, refund progress, validity, paid day, copy the order number.
/// 继续付款 calls `confirmPassOrder`, 取消订单 calls `cancelPassOrder`, 申请退款 calls `refundApplyPassOrder`.
/// `PlatformPass.moneyEnabled` stays false, so each of those throws `PlatformPassWriteRefusal.unreachable` and sends nothing.
/// Pay is not called. The gate note stays.
@MainActor protocol PassOrderDetailBinding: AnyObject, Observable {
    var phase: MPLoad<PlatformPassSubscriptionOrder> { get }
    func load()
}

@MainActor struct PassOrderDetailHost: View {
    let binding: any PassOrderDetailBinding
    var body: some View {
        PassOrderDetailView(phase: binding.phase, onRetry: { binding.load() })
            .task { binding.load() }
    }
}

struct PassOrderDetailView: View {
    @Environment(\.locale) private var locale
    @QuestifyReduceMotion private var reduceMotion
    let phase: MPLoad<PlatformPassSubscriptionOrder>
    let onRetry: () -> Void
    @State private var copied = false
    @State private var openAssistant = false

    var body: some View {
        ScrollView {
            VStack(spacing: CYDS.Space.x4) {
                switch phase {
                case .loading:
                    CYSkeleton(variant: .detail, label: "cy.state.loading") // k60 #89, P42
                        .padding(.horizontal, CYDS.Space.pageX)
                        .accessibilityIdentifier("passOrder.loading")
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                case .failed(let message):
                    // mp-states r3 (MP market/pass-order wxml:11 cy-error 加载失败 · 重试): the MP title, the server reason under it.
                    ContentUnavailableView {
                        Label { Text("mp.common.loadFailed") } icon: { Image(systemName: "exclamationmark.triangle") }
                    } description: {
                        if let message, !message.isEmpty { Text(verbatim: message) }
                    } actions: { CYStateActions {
                        Button(action: onRetry) { Text("action.retry") }
                            .buttonStyle(.cy(.secondary))
                            .accessibilityIdentifier("passOrder.retry")
                    } }
                    .padding(.top, CYDS.Space.x6)
                    .accessibilityIdentifier("passOrder.error")
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                case .ready(let order):
                    content(order)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
            }
            .padding(.top, CYDS.Space.x4)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg)
        .cyMotion(.smooth, value: phase)
        .refreshable { onRetry() }
        .cyPushedChrome(domain: .player)
        .cyPlainPlayer()
        .cyPageTitle("mp.passOrder.title")
        .navigationDestination(isPresented: $openAssistant) { MPReviewedPageScreen(page: "subpackageB/pages/im/list/index", query: [:]) }
    }

    private func fact(_ title: Text, _ value: Text) -> some View {
        LabeledContent {
            value.cyText(.meta).foregroundStyle(CYDS.Tone.text)
        } label: {
            title.cyText(.meta).foregroundStyle(CYDS.Tone.text2)
        }
    }

    @ViewBuilder private func content(_ order: PlatformPassSubscriptionOrder) -> some View {
        CYGroupedSectionCard {
            LabeledContent {
                Text(verbatim: order.amount.isEmpty ? MPText.unknown : LocaleDisplay.yuanAmounts(in: MPParityBindings.moneyText(order.amount), locale: locale))
                    .cyText(.numericTitle).foregroundStyle(CYDS.Tone.text)
                    .accessibilityLabel(order.amount.isEmpty ? Text("growth.unknownValue") : Text(verbatim: LocaleDisplay.yuanAmounts(in: MPParityBindings.moneyText(order.amount), locale: locale)))
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: order.name).cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                    if !order.sub.isEmpty { Text(verbatim: order.sub).cyText(.meta).foregroundStyle(CYDS.Tone.text2) }
                }
            }
            // The order facts group (was the MP card id); on the head row so row ids below stay their own.
            .accessibilityIdentifier("passOrder.rows")
            Divider().overlay(CYDS.Tone.hairline)
            fact(Text("mp.passOrder.state"), Text(verbatim: order.stateText))
            if !order.refundText.isEmpty {
                Divider().overlay(CYDS.Tone.hairline)
                fact(Text("mp.passOrder.refund"), Text(verbatim: order.refundText))
            }
            switch order.refundDetail {
            case .refunded(let amount, let time):
                Divider().overlay(CYDS.Tone.hairline)
                fact(Text("mp.passOrder.refundAmount"), Text(verbatim: LocaleDisplay.yuanAmounts(in: MPParityBindings.moneyText(amount), locale: locale)))
                if !time.isEmpty {
                    Divider().overlay(CYDS.Tone.hairline)
                    fact(Text("mp.passOrder.refundTime"), Text(verbatim: time))
                }
            case .rejected(let reason, _):
                if !reason.isEmpty {
                    Divider().overlay(CYDS.Tone.hairline)
                    fact(Text("mp.passOrder.rejectReason"), Text(verbatim: reason))
                }
                Divider().overlay(CYDS.Tone.hairline)
                Button { openAssistant = true } label: {
                    HStack {
                        LabeledContent { Text("mp.passOrder.review.assistant").cyText(.meta).foregroundStyle(CYDS.Tone.text2) } label: { Text("mp.passOrder.review").cyText(.meta).foregroundStyle(CYDS.Tone.text) }
                        Image(systemName: "chevron.right").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text3)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: CYDS.Size.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("passOrder.review")
            case nil:
                EmptyView()
            }
            if !order.validTo.isEmpty {
                Divider().overlay(CYDS.Tone.hairline)
                fact(Text("mp.passOrder.validTo"), Text(verbatim: order.validTo))
            }
            if !order.time.isEmpty {
                Divider().overlay(CYDS.Tone.hairline)
                fact(Text("mp.passOrder.paidTime"), Text(verbatim: LocaleDisplay.civil(order.time, locale: locale)))
            }
            Divider().overlay(CYDS.Tone.hairline)
            Button {
                LocalPasteboard.copy(order.orderNo)
                copied = true
            } label: {
                LabeledContent {
                    (copied ? Text("mp.passOrder.copied") : Text("mp.passOrder.copy"))
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.link)
                } label: { Text("mp.passOrder.number").cyText(.meta).foregroundStyle(CYDS.Tone.text2) }
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.success, trigger: copied)
            .accessibilityIdentifier("passOrder.copy")
        }
        // Owner 2026-12-01 (v1 without IAP): a write is drawn only when the app can send it; Release sends none.
        if PassOrderRefusedWrites.offersAny(order) {
            CYGroupedSectionCard {
                PassOrderRefusedWrites(order: order, onWritten: onRetry)
            }
        }
    }
}

/// Resume, cancel, and refund sit on the contracts from `cursor-mp-cov-member`.
/// The three writes throw before any transport send. No pay request is built.
private struct PassOrderRefusedWrites: View {
    let order: PlatformPassSubscriptionOrder
    /// R9-MEM-5-1: MP market/pass-order/index.js:70-127 re-reads the order after a write succeeds.
    var onWritten: () -> Void = {}
    @Environment(\.passOrderWriteSession) private var session
    @State private var confirmCancel = false
    @State private var refunding = false
    @State private var reason = ""
    /// MP pass-order `onRefundSubmit`: an empty reason keeps 提交申请 tappable and answers 请填写退款原因.
    @State private var reasonMissing = false
    /// R8-MEM-5-1: MP `cy-inline-error` notice. A refused write says so instead of doing nothing.
    @State private var refusedNotice = false

    static func offersResume(_ order: PlatformPassSubscriptionOrder) -> Bool {
        order.canResume && PlatformPass.orderWriteEnabled(.confirm)
    }
    static func offersCancel(_ order: PlatformPassSubscriptionOrder) -> Bool {
        order.canCancel && PlatformPass.orderWriteEnabled(.cancel)
    }
    static func offersRefund(_ order: PlatformPassSubscriptionOrder) -> Bool {
        order.canRefund && PlatformPass.orderWriteEnabled(.refundApply)
    }
    static func offersAny(_ order: PlatformPassSubscriptionOrder) -> Bool {
        offersResume(order) || offersCancel(order) || offersRefund(order)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if refusedNotice {
                Label { Text("mp.passOrder.refused") } icon: { Image(systemName: "exclamationmark.triangle").foregroundStyle(CYColor.warningText) }
                    .font(.subheadline)
                    .accessibilityIdentifier("passOrder.refused")
            }
            if Self.offersResume(order) {
                Button { refuse(.resume) } label: { Text("mp.passOrder.resume").frame(maxWidth: .infinity) }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("passOrder.resume")
            }
            if Self.offersCancel(order) {
                Button(role: .destructive) { confirmCancel = true } label: { Text("mp.passOrder.cancel").frame(maxWidth: .infinity) }
                    .buttonStyle(.cy(.destructive))
                    .accessibilityIdentifier("passOrder.cancel")
            }
            if Self.offersRefund(order) {
                Button(role: .destructive) { refunding = true } label: { Text("mp.passOrder.refundApply").frame(maxWidth: .infinity) }
                    .buttonStyle(.cy(.destructive))
                    .accessibilityIdentifier("passOrder.refund")
            }
        }
        .padding(.vertical, 4)
        .cyDialogSheet(Text("mp.passOrder.cancel"), isPresented: $confirmCancel, titleVisibility: .visible) {
            Button(role: .destructive) { refuse(.cancel) } label: { Text("mp.passOrder.cancel") }
            Button(role: .cancel) {} label: { Text("common.cancel") }
        }
        .cySheet(isPresented: $refunding) {
            NavigationStack {
                ScrollView {
                    VStack(spacing: CYDS.Space.x4) {
                        // R8-MEM-5-2: MP OR-024 refund terms above the reason (fixed MP defaults until server terms are wired).
                        CYGroupedSectionCard {
                            LabeledContent { Text("mp.member.fact.renewal.value").cyText(.meta).foregroundStyle(CYDS.Tone.text) } label: { Text("mp.member.fact.renewal").cyText(.meta).foregroundStyle(CYDS.Tone.text2) }
                            Divider().overlay(CYDS.Tone.hairline)
                            LabeledContent { Text("mp.member.fact.refund.value").cyText(.meta).foregroundStyle(CYDS.Tone.text) } label: { Text("mp.member.fact.refund").cyText(.meta).foregroundStyle(CYDS.Tone.text2) }
                        }
                        .accessibilityIdentifier("passOrder.refund.terms")
                        CYGroupedSectionCard("mp.passOrder.refundApply.reason") {
                            TextField(text: $reason, axis: .vertical) { Text("mp.passOrder.refundApply.placeholder") }
                                .lineLimit(3...6)
                                .onChange(of: reason) { _, newValue in
                                    if newValue.count > 200 { reason = String(newValue.prefix(200)) }
                                    if reasonMissing, !newValue.isEmpty { reasonMissing = false }
                                }
                            VStack(alignment: .leading, spacing: 4) {
                                if reasonMissing {
                                    Label { Text("mp.passOrder.refundApply.placeholder") } icon: { Image(systemName: "exclamationmark.circle") }
                                        .cyText(.caption)
                                        .foregroundStyle(CYColor.dangerText)
                                        .accessibilityIdentifier("passOrder.refund.reasonMissing")
                                }
                                Text(verbatim: "\(reason.count)/200")
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .monospacedDigit()
                                    .accessibilityLabel(Text("a11y.value.characters \(Int(reason.count)) \(Int(200))"))
                            }
                        }
                        Button(role: .destructive) {
                            let trimmed = reason.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { reasonMissing = true; return }
                            refunding = false
                            refuse(.refund, reason: trimmed)
                        } label: {
                            Text("mp.passOrder.refundApply.submit").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.cy(.destructive))
                        .padding(.horizontal, CYDS.Space.pageX)
                        .accessibilityIdentifier("passOrder.refund.submit")
                    }
                    .padding(.vertical, CYDS.Space.x4)
                }
                .background(CYDS.Tone.bg)
                .cyPlainPlayer()
                .navigationTitle(Text("mp.passOrder.refundApply"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button { refunding = false } label: { Text("common.cancel") }
                    }
                }
            }
            .cySheet()
        }
    }

    private enum Write { case resume, cancel, refund }

    /// Money stays off. A missing reader does not invent a sender. Every refusal shows the gate notice.
    /// R9-MEM-5-1: only a refusal shows 已拒绝; a TEST write that succeeds re-reads the order like the MP (index.js:70-127).
    private func refuse(_ write: Write, reason: String = "") {
        refusedNotice = false
        // G2-wp-money: this used to also require `PlatformPass.moneyEnabled == false`. Money is on for every installed
        // host (owner 2026-11-25), which made even the TEST order-write derivation unreachable. The send is still held by
        // `PlatformPass.orderWriteEnabled` (always false in Release) and by `isPlatformPassOrderWrite` on the transport.
        guard MPParityBindings.moneyEnabled == false else { refusedNotice = true; return }
        guard let session, let client = session.makePlatformPassReader() else { refusedNotice = true; return }
        let token = session.passReadToken() ?? ""
        let kind: PlatformPass.OrderWriteKind
        switch write {
        case .resume: kind = .confirm
        case .cancel: kind = .cancel
        case .refund: kind = .refundApply
        }
        // MKT-5-3: send only while the TEST derivation for this kind is on. The default throws and sends nothing.
        if PlatformPass.orderWriteEnabled(kind) {
            let orderNo = order.orderNo
            Task {
                do {
                    switch kind {
                    case .confirm: _ = try await client.sendConfirmPassOrder(orderNo: orderNo, token: token)
                    case .cancel: _ = try await client.sendCancelPassOrder(orderNo: orderNo, token: token)
                    case .refundApply: _ = try await client.sendRefundApplyPassOrder(orderNo: orderNo, reason: reason, token: token)
                    }
                    onWritten()
                } catch {
                    refusedNotice = true
                }
            }
            return
        }
        do {
            switch write {
            case .resume:
                _ = PlatformPass.passOrderConfirmPath(orderNo: order.orderNo)
                try client.confirmPassOrder(orderNo: order.orderNo, token: token)
            case .cancel:
                _ = PlatformPass.passOrderCancelPath(orderNo: order.orderNo)
                try client.cancelPassOrder(orderNo: order.orderNo, token: token)
            case .refund:
                _ = PlatformPass.passOrderRefundApplyPath(orderNo: order.orderNo)
                try client.refundApplyPassOrder(orderNo: order.orderNo, reason: reason, token: token)
            }
            onWritten()
        } catch {
            refusedNotice = true
        }
    }
}

private struct PassOrderWriteSessionKey: EnvironmentKey {
    static let defaultValue: AppSession? = nil
}

extension EnvironmentValues {
    var passOrderWriteSession: AppSession? {
        get { self[PassOrderWriteSessionKey.self] }
        set { self[PassOrderWriteSessionKey.self] = newValue }
    }
}

/// `market/gift?mode=code`. Six results: 无效 / 过期 / 你已兑换 / 他人已兑换 / 不属于此账号 / 暂不可用. 去玩 does not claim a gift.
@MainActor struct PlatformCodeRedeemPage: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.mpParity) private var bindings
    @State private var code = ""
    @State private var codeOn = false
    @State private var statusReady = false
    @State private var working = false
    /// MP `codeTitle`: empty until a status or result says something (the nav title already reads 兑换码).
    @State private var titleKey = ""
    @State private var claimed = false
    /// MP `_reqId`: one request id per typed code, reused on retry, cleared when the code changes.
    @State private var requestID: String?
    @State private var lastSubmittedCode = ""
    @State private var topicID: Int?
    @State private var openingLibrary = false
    @State private var openingTopic = false

    var body: some View {
        ScrollView {
            VStack(spacing: CYDS.Space.x4) {
                // MP gf-hero: gift icon (check once claimed), dimmed on an error, with `codeTitle` under it when there is one.
                CYGroupedSectionCard {
                    VStack(spacing: CYSpacing.sm) {
                        Image(systemName: claimed ? "checkmark.circle.fill" : "gift.fill")
                            .font(.largeTitle)
                            .foregroundStyle(codeError ? Color.secondary : (claimed ? Color.green : CYColor.brand))
                            .cyIconSwap(value: claimed)
                            .cySuccessBounce(trigger: claimed)
                            .accessibilityHidden(true)
                        if !titleKey.isEmpty {
                            Text(LocalizedStringKey(titleKey))
                                .cyText(.cardTitle)
                                .foregroundStyle(CYDS.Tone.text)
                                .multilineTextAlignment(.center)
                                .accessibilityAddTraits(.updatesFrequently)
                                .accessibilityIdentifier("platformCode.title")
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, CYSpacing.sm)
                }
                if statusReady, codeOn, !claimed {
                    CYGroupedSectionCard {
                        TextField("platformCode.placeholder", text: $code)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .onChange(of: code) { _, value in
                                if value.count > 64 { code = String(value.prefix(64)) }
                                // MP onCodeInput clears codeTitle / codeErr while typing, and a new code drops `_reqId`.
                                if !working { titleKey = "" }
                                if !working, value.trimmingCharacters(in: .whitespacesAndNewlines) != lastSubmittedCode { requestID = nil }
                            }
                            .accessibilityIdentifier("platformCode.input")
                    }
                    Button {
                        guard !working else { return }
                        Task { await redeem() }
                    } label: {
                        ZStack {
                            Text("platformCode.submit").opacity(working ? 0 : 1)
                            if working { ProgressView() }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    // v3 §5: once claimed, 去玩 below is the one white primary.
                    .buttonStyle(.cy(claimed ? CYButtonVariant.secondary : .primary))
                    .padding(.horizontal, CYDS.Space.pageX)
                    .disabled(working || code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityLabel(Text("platformCode.submit"))
                    .accessibilityIdentifier("platformCode.submit")
                }
                if claimed {
                    Button { play() } label: { Text("platformCode.play").frame(maxWidth: .infinity) }
                        .buttonStyle(.cy(.primary))
                        .padding(.horizontal, CYDS.Space.pageX)
                        .accessibilityIdentifier("platformCode.play")
                }
            }
            .padding(.top, CYDS.Space.x4)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg)
        .cyPushedChrome(domain: .player)
        .cyPlainPlayer()
        .navigationTitle(Text("platformCode.title"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadStatus() }
        .navigationDestination(isPresented: $openingLibrary) {
            if let make = bindings.passLibrary { PassLibraryHost(binding: make(), initialKind: .all) }
        }
        .navigationDestination(isPresented: $openingTopic) {
            if let topicID { SessionTopicDetailView(id: topicID, session: session) }
        }
    }

    private var codeError: Bool {
        !titleKey.isEmpty && titleKey != "platformCode.success" && titleKey != "platformCode.replayed"
    }

    /// MP `loadCodeStatus` runs for guests too: the field shows, and 兑换 asks for sign-in (`ensureLoginFor`).
    private func loadStatus() async {
        guard let base = session.currentRuntimeDependencyContext?.baseURL,
              let configuration = try? APIConfiguration(baseURL: base) else {
            statusReady = true
            codeOn = false
            titleKey = "platformCode.unavailable"
            return
        }
        let token = session.token.flatMap { AuthRequestBuilder.isValidToken($0) ? $0 : nil }
        let source = ChannelRedeemSource(configuration: configuration, transport: session.composition.makeTransport())
        codeOn = (try? await source.status(token: token)) == true
        statusReady = true
        if !codeOn { titleKey = "platformCode.unavailable" }
    }

    private func redeem() async {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard codeOn, !trimmed.isEmpty, trimmed.utf8.count <= 64 else { return }
        guard let token = session.token, AuthRequestBuilder.isValidToken(token) else {
            // MP ensureLoginFor('登录后即可兑换'): say why and open sign-in; the typed code stays.
            titleKey = "platformCode.signIn"
            PlayerJourneySignInBridge.shared.request()
            return
        }
        guard let base = session.currentRuntimeDependencyContext?.baseURL,
              let configuration = try? APIConfiguration(baseURL: base) else { return }
        working = true
        defer { working = false }
        let source = ChannelRedeemSource(configuration: configuration, transport: session.composition.makeTransport())
        if requestID == nil || lastSubmittedCode != trimmed { requestID = source.makePlatformCodeRequestID() }
        lastSubmittedCode = trimmed
        do {
            let envelope = try await source.redeemPlatformCode(code: trimmed, token: token, requestID: requestID)
            apply(envelope)
        } catch {
            titleKey = "platformCode.unknown"
        }
        // a11y-dt r3: the result line sits above the field, away from VoiceOver focus on 兑换; say it.
        if !titleKey.isEmpty {
            AccessibilityNotification.Announcement(String(localized: String.LocalizationValue(titleKey))).post()
        }
    }

    private func apply(_ envelope: ChannelRedeemEnvelope) {
        titleKey = Self.titleKey(for: envelope)
        claimed = envelope.ok
        guard envelope.ok else { return }
        topicID = Self.singleTopic(envelope.dataJSON)
    }

    /// MP `redeemCode`: `fail` (no answer) is state `unknown` → 还在确认结果，再点一次看看, and the same
    /// `requestId` is resent on the next tap. Any answered failure maps `reasonCode` through `CODE_REASON`.
    static func titleKey(for envelope: ChannelRedeemEnvelope) -> String {
        if envelope.netFail { return "platformCode.unknown" }
        if envelope.ok { return replayed(envelope.dataJSON) ? "platformCode.replayed" : "platformCode.success" }
        switch envelope.reasonCode {
        case "CODE_REQUIRED", "INVALID_CODE": return "platformCode.invalid"
        case "CODE_EXPIRED": return "platformCode.expired"
        case "ALREADY_REDEEMED_BY_OTHER": return "platformCode.used"
        case "SUBJECT_MISMATCH": return "platformCode.mismatch"
        default: return "platformCode.unavailable"
        }
    }

    private func play() {
        if topicID != nil { openingTopic = true } else { openingLibrary = true }
    }

    private static func replayed(_ data: Data?) -> Bool {
        guard let data, let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let number = object["replayed"] as? NSNumber else { return false }
        return CFGetTypeID(number as CFTypeRef) == CFBooleanGetTypeID() && number.boolValue
    }

    private static func singleTopic(_ data: Data?) -> Int? {
        guard let data, let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        if let ids = object["topicIds"] as? [Int], ids.count == 1, ids[0] > 0 { return ids[0] }
        if let ids = object["topicIds"] as? [NSNumber], ids.count == 1, ids[0].intValue > 0 { return ids[0].intValue }
        return nil
    }
}
