import CheinDesign
import SwiftUI

struct MarketPassScreen: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    let productID: String?
    @State private var live: String
    @State private var busy: String?
    @State private var unlock: [CheinCopy]?
    @State private var dialog: PassDialog?
    @State private var sheet: L12Sheet?
    @State private var shareFromGift = false
    @State private var giftOn: Bool
    @State private var successTick = 0
    @State private var sendTaps = 0

    init(state: String, showsBack: Bool, productID: String?) {
        self.state = state
        self.showsBack = showsBack
        self.productID = productID
        _live = State(initialValue: state)
        _giftOn = State(initialValue: state == "gift")
    }

    private var product: L12Product { L12Data.product(productID) }
    private var gift: Bool { giftOn }

    var body: some View {
        L12Nav(title: "", showsBack: showsBack) {
            ZStack {
                if live == "loading" {
                    VStack(spacing: CheinSpace.side) {
                        RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                            .fill(CheinColor.surface)
                            .frame(height: CheinSpace.rowHeight * 2 + CheinSpace.side * 2)
                        RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                            .fill(CheinColor.surface)
                            .frame(height: CheinSpace.rowHeight * 3)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityLabel(L12Copy.processing.text(lang))
                } else if live == "missing-param" {
                    L12Status(symbol: "exclamationmark.triangle", title: L12Copy.missingItem.text(lang), actionTitle: L12Copy.back.text(lang)) {
                        session.back()
                    }
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: CheinSpace.side) {
                            L12LargeTitle(text: product.name.text(lang), style: .title1)
                                .padding(.horizontal, CheinSpace.side)
                            L12PassCard(
                                eyebrow: product.kind.text(lang),
                                title: product.name.text(lang),
                                detail: "\(product.city.text(lang)) · \(product.validity.text(lang))",
                                locked: live == "unavailable"
                            )
                            facts
                            if !product.topics.isEmpty {
                                topics
                            }
                            if product.canGift {
                                L12Segment(titles: [L12Copy.forSelf.text(lang), L12Copy.forFriend.text(lang)], selection: giftBinding)
                            }
                            if live != "signed-out" && live != "unavailable" {
                                checkout
                            }
                        }
                        .padding(.bottom, CheinSpace.sectionTop)
                    }
                    .safeAreaInset(edge: .bottom, spacing: L12Metric.none) { payBar }
                }
                if unlock != nil {
                    unlockCover
                }
            }
        }
        .cheinHaptic(.success, trigger: successTick)
        .onAppear { session.forGift = giftOn }
        .sheet(item: $sheet) { item in
            if item == .giftDone {
                giftDone
                    .sheet(isPresented: $shareFromGift) {
                        L12ShareSheet { shareFromGift = false }
                    }
            } else if item == .share {
                L12ShareSheet { sheet = nil }
            }
        }
        .overlay {
            if case let .points(need, have) = dialog {
                L12DialogCover(
                    title: L12Copy.notEnough.text(lang),
                    message: L12Copy.pointsNeed(need, have: have).text(lang),
                    confirm: L12Copy.viewPoints.text(lang),
                    cancel: L12Copy.gotIt.text(lang),
                    onConfirm: {
                        dialog = nil
                        session.open("points-history")
                    },
                    onCancel: { dialog = nil }
                )
            }
        }
    }

    private var giftBinding: Binding<Int> {
        Binding(get: { gift ? 1 : 0 }, set: {
            giftOn = $0 == 1
            session.forGift = giftOn
        })
    }

    private var facts: some View {
        L12Group(radius: CheinRadius.m) {
            fact(L12Copy.kind, product.kind)
            Divider().padding(.leading, CheinSpace.side)
            fact(L12Copy.city, product.city)
            Divider().padding(.leading, CheinSpace.side)
            fact(L12Copy.validity, product.validity)
            if product.seatsArePeople, let seats = product.seats {
                Divider().padding(.leading, CheinSpace.side)
                fact(L12Copy.headcount, seats)
            }
            Divider().padding(.leading, CheinSpace.side)
            fact(L12Copy.user, gift ? L12Copy.giftFriend : L12Copy.yourself)
        }
    }

    private func fact(_ key: CheinCopy, _ value: CheinCopy) -> some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            Text(key.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinSpace.side)
            Text(value.text(lang))
                .font(.chein(.subhead))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private var topics: some View {
        VStack(alignment: .leading, spacing: L12Metric.tight) {
            Text(L12Copy.works.text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
            L12Group(radius: CheinRadius.m) {
                ForEach(Array(product.topics.enumerated()), id: \.offset) { index, topic in
                    if index > 0 { Divider().padding(.leading, CheinSpace.side) }
                    Button {
                        let topicID = "t\((index % 6) + 1)"
                        session.open("topic-detail", params: ["id": topicID])
                    } label: {
                        HStack(spacing: CheinSpace.side) {
                            Text(topic.text(lang))
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: CheinSpace.side)
                            Image(systemName: "chevron.right")
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var checkout: some View {
        VStack(alignment: .leading, spacing: L12Metric.tight) {
            Text(L12Copy.checkout.text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
            L12Group(radius: CheinRadius.m) {
                fact(L12Copy.price, CheinCopy(zh: product.price, en: product.price))
                Divider().padding(.leading, CheinSpace.side)
                fact(L12Copy.cash, CheinCopy(zh: product.price, en: product.price))
                if let points = product.points {
                    Divider().padding(.leading, CheinSpace.side)
                    fact(L12Copy.redeemPoints, L12Copy.pointsLine(points))
                }
            }
        }
    }

    @ViewBuilder
    private var payBar: some View {
        L12PayDock {
            if live == "signed-out" {
                CheinButton(L12Copy.buy.text(lang)) { session.open("login") }
            } else if live == "unavailable" {
                VStack(spacing: L12Metric.tight) {
                    Text(L12Copy.cantBuy.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .opacity(L12Metric.dimOpacity)
                        .saturation(0.7)
                    Text(L12Copy.deviceBlock.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                }
                .accessibilityElement(children: .combine)
            } else if live == "requote" {
                Text(L12Copy.quoteDown.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.warning)
                    .frame(maxWidth: .infinity)
                if busy == "retry" {
                    L12BusyButton()
                } else {
                    CheinButton(L12Copy.retry.text(lang)) { retryQuote() }
                }
            } else {
                if busy == "cash" {
                    L12BusyButton()
                } else {
                    CheinButton(L12Copy.pay(product.price).text(lang)) { buy(points: false) }
                }
                if let points = product.points {
                    if busy == "points" {
                        L12BusyButton()
                    } else {
                        CheinButton(L12Copy.pointsButton(points, short: session.points < points).text(lang), kind: .secondary) {
                            buy(points: true)
                        }
                    }
                }
                if gift {
                    Text(L12Copy.giftHint.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var unlockCover: some View {
        VStack(spacing: CheinSpace.side) {
            L12PassCard(eyebrow: product.kind.text(lang), title: product.name.text(lang))
            VStack(alignment: .leading, spacing: L12Metric.tight) {
                ForEach(unlock ?? [], id: \.zh) { line in
                    HStack(spacing: L12Metric.tight) {
                        Image(systemName: "checkmark")
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinColor.success)
                        Text(line.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            Rectangle().fill(CheinColor.ground.opacity(0.95)).ignoresSafeArea()
        }
    }

    private var giftDone: some View {
        VStack(spacing: CheinSpace.side) {
            Text(L12Copy.giftBought.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
            Text(L12Copy.neitherPlays.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            L12PassCard(eyebrow: L12Copy.giftMark.text(lang), title: L12Copy.nightPass.text(lang), detail: L12Copy.awaitingFriend.text(lang))
            Button {
                sendTaps += 1
                shareFromGift = true
            } label: {
                HStack(spacing: L12Metric.tight) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.chein(.body, weight: .semibold))
                    Text(L12Copy.sendFriend.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(CheinColor.primaryText)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(.plain)
            .cheinHaptic(.medium, trigger: sendTaps)
            CheinButton(L12Copy.sendLater.text(lang), kind: .secondary) {
                sheet = nil
                session.open("market")
            }
        }
        .padding(CheinSpace.side)
        .l12Sheet(false)
    }

    private func retryQuote() {
        busy = "retry"
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            busy = nil
            live = "normal"
            successTick += 1
        }
    }

    private func buy(points: Bool) {
        guard busy == nil else { return }
        if points, let cost = product.points, session.points < cost {
            dialog = .points(need: cost, have: session.points)
            return
        }
        busy = points ? "points" : "cash"
        let asGift = gift
        let lines = asGift
            ? [L12Copy.paid, L12Copy.giftMade, L12Copy.waitingFriend]
            : [L12Copy.paid, L12Copy.unlocked, L12Copy.readyWorks(product.cover)]
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            unlock = lines
            successTick += 1
            try? await Task.sleep(nanoseconds: 2_300_000_000)
            if points, let cost = product.points {
                session.points = max(0, session.points - cost)
            }
            busy = nil
            unlock = nil
            if asGift {
                session.forGift = true
                sheet = .giftDone
            } else {
                session.open("pass-reveal", state: "active")
            }
        }
    }
}

private enum PassDialog: Identifiable {
    case points(need: Int, have: Int)
    var id: String {
        switch self {
        case let .points(need, have): "points-\(need)-\(have)"
        }
    }
}
