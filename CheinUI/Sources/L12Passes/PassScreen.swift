import CheinDesign
import CheinRoute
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
    @State private var segPick: Int?
    @State private var retrying = false
    @State private var confirmLeave = false
    /// Live product; nil keeps the sample product (previews, CheinHost, tests).
    @State private var feed: L12LivePassDetail?

    init(state: String, showsBack: Bool, productID: String?) {
        self.state = state
        self.showsBack = showsBack
        self.productID = productID
        // Live: loading until the first read lands, so no sample row renders first.
        _live = State(initialValue: L12Live.data != nil && state == "normal" ? "loading" : state)
        _giftOn = State(initialValue: state == "gift")
    }

    private var product: L12Product {
        if let feed { return L12Live.product(feed.product) }
        return L12Data.product(productID)
    }

    /// Live: why the pay bar cannot buy (purchases are off in this release, or the server's reason).
    private var unavailableLine: CheinCopy {
        guard let feed else { return L12Copy.deviceBlock }
        if case let .unavailable(reason) = feed.buy, let reason, !reason.isEmpty { return L12Live.copy(reason) }
        return L12Copy.deviceBlock
    }

    private func loadLive() async {
        guard let data = L12Live.data else { return }
        guard let id = productID, !id.isEmpty else {
            live = "missing-param"
            return
        }
        live = "loading"
        let result = await data.passDetail(productID: id)
        switch result {
        case .loaded(let value):
            feed = value
            if value.product.giftOnly {
                giftOn = true
                session.forGift = true
            }
            switch value.buy {
            case .signIn: live = "signed-out"
            case .purchasesOff, .unavailable: live = "unavailable"
            }
        case .empty:
            live = "missing-param"
        case .failed:
            // A failed read is not a missing product: show the retryable error (live only).
            live = "error"
        case .loading:
            break
        }
    }

    private func openTopic(_ index: Int) {
        if let feed {
            guard index < feed.product.topicIDs.count else { return }
            session.open(CheinLink.to("topic-detail"), params: ["id": feed.product.topicIDs[index]])
            return
        }
        let topicID = "t\((index % 6) + 1)"
        session.open(CheinLink.to("topic-detail"), params: ["id": topicID])
    }
    private var gift: Bool { live == "gift" || giftOn }

    var body: some View {
        L12Nav(title: "", showsBack: showsBack) {
            ZStack {
                switch live {
                case "loading":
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
                case "missing-param":
                    L12Status(symbol: "exclamationmark.triangle", title: L12Copy.missingItem.text(lang), actionTitle: L12Copy.back.text(lang)) {
                        session.back()
                    }
                case "error":
                    L12Status(
                        symbol: "exclamationmark.triangle",
                        title: L12Copy.loadFailed.text(lang),
                        detail: L12Copy.networkBlip.text(lang),
                        actionTitle: L12Copy.retry.text(lang),
                        busy: retrying
                    ) { retryLoad() }
                case "normal", "gift", "signed-out", "unavailable", "requote", "checkout":
                    ScrollView {
                        VStack(alignment: .leading, spacing: CheinSpace.side) {
                            L12LargeTitle(text: product.name.text(lang), style: .title1)
                                .padding(.horizontal, CheinSpace.side)
                            L12PassCard(
                                eyebrow: product.kind.text(lang),
                                title: product.name.text(lang),
                                detail: product.place.text(lang),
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
                    .safeAreaInset(edge: .bottom, spacing: L12Metric.none) {
                        if live != "unavailable" { payBar }
                    }
                default:
                    EmptyView()
                }
                if unlock != nil {
                    unlockCover
                        .transition(.opacity)
                }
            }
        }
        .cheinHaptic(.success, trigger: successTick)
        .onAppear { session.forGift = giftOn }
        .task { await loadLive() }
        .overlay {
            if sheet == .giftDone {
                L12DragSheet(onDismiss: {
                    shareFromGift = false
                    sheet = nil
                }) { dismiss in
                    giftDone(dismiss: dismiss)
                        .overlay {
                            if shareFromGift {
                                L12DragSheet(onDismiss: { shareFromGift = false }) { dismiss in
                                    L12ShareSheet(dismiss: dismiss)
                                }
                            }
                        }
                }
            }
        }
        .animation(CheinMotion.sheet, value: sheet == .giftDone)
        .animation(CheinMotion.sheet, value: shareFromGift)
        .animation(CheinMotion.glass, value: unlock != nil)
        .overlay {
            if case let .points(need, have) = dialog {
                L12DialogCover(
                    title: L12Copy.notEnough.text(lang),
                    message: (have == 320 ? product.needCopy : nil)?.text(lang) ?? L12Copy.pointsNeed(need, have: have).text(lang),
                    confirm: L12Copy.viewPoints.text(lang),
                    cancel: L12Copy.gotIt.text(lang),
                    onConfirm: {
                        dialog = nil
                        session.open(CheinLink.to("points-history"))
                    },
                    onCancel: { dialog = nil }
                )
            }
            if confirmLeave {
                L12DialogCover(
                    title: L12Copy.giftUnsent.text(lang),
                    message: L12Copy.giftLeaveDetail.text(lang),
                    confirm: L12Copy.leaveAnyway.text(lang),
                    cancel: L12Copy.sendIt.text(lang),
                    onConfirm: {
                        confirmLeave = false
                        leaveGift()
                    },
                    onCancel: { confirmLeave = false }
                )
            }
        }
    }

    private func leaveGift() {
        shareFromGift = false
        sheet = nil
        session.open(CheinLink.to("market"))
    }

    private var giftBinding: Binding<Int> {
        Binding(get: { segPick ?? (gift ? 1 : 0) }, set: { value in
            let next = value == 1
            segPick = value
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 320_000_000)
                guard segPick == value else { return }
                withAnimation(CheinMotion.push) {
                    giftOn = next
                    session.forGift = next
                    // Live: the pay bar keeps the server's state (purchases stay off); only 使用人 changes.
                    if feed == nil {
                        live = next ? "gift" : "normal"
                    }
                }
                segPick = nil
            }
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
        .frame(minHeight: 47)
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
                        openTopic(index)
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
                        .frame(minHeight: 47)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L12PressStyle())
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
                if let pointsCopy = product.pointsCopy {
                    Divider().padding(.leading, CheinSpace.side)
                    fact(L12Copy.redeemPoints, pointsCopy)
                }
            }
        }
    }

    @ViewBuilder
    private var payBar: some View {
        L12PayDock {
            switch live {
            case "signed-out":
                CheinButton(L12Copy.buy.text(lang)) { session.signIn() }
            case "unavailable":
                CheinButton(L12Copy.cantBuy.text(lang), enabled: false) {}
                    .opacity(0.38)
                Text(unavailableLine.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            case "requote":
                Text(L12Copy.quoteDown.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.warning)
                    .frame(maxWidth: .infinity)
                if busy == "retry" {
                    L12BusyButton()
                } else {
                    CheinButton(L12Copy.retry.text(lang)) { retryQuote() }
                }
            case "checkout":
                CheinButton(L12Copy.signUpActivity.text(lang)) {
                    session.open(CheinLink.to("activity-detail"), params: ["id": product.id])
                }
                Text(L12Copy.buyDuringSignup.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            case "normal", "gift":
                if busy == "cash" {
                    L12BusyButton()
                } else {
                    CheinButton(product.payCopy.text(lang)) { buy(points: false) }
                }
                if let points = product.points {
                    if busy == "points" {
                        L12BusyButton()
                    } else {
                        CheinButton((session.points < points ? product.shortPoints : nil)?.text(lang) ?? L12Copy.pointsButton(points, short: false).text(lang), kind: .secondary) {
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
            default:
                EmptyView()
            }
        }
    }

    private var unlockCover: some View {
        L12PassUnlockCover(
            eyebrow: product.kind.text(lang),
            title: product.name.text(lang),
            lines: (unlock ?? []).map { $0.text(lang) }
        )
    }

    private func giftDone(dismiss: @escaping () -> Void) -> some View {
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
            L12PassCard(eyebrow: L12Copy.giftMark.text(lang), title: L12Copy.nightPass.text(lang), detail: L12Copy.awaitingFriend.text(lang), still: true)
            L12SharePrimary(title: L12Copy.sendFriend.text(lang)) {
                shareFromGift = true
            }
            CheinButton(L12Copy.sendLater.text(lang), kind: .secondary) {
                confirmLeave = true
            }
        }
        .padding(CheinSpace.side)
        .l12Sheet(false)
    }

    private func retryLoad() {
        guard !retrying else { return }
        guard L12Live.data != nil else {
            live = "normal"
            return
        }
        retrying = true
        Task { @MainActor in
            await loadLive()
            retrying = false
        }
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
            : [L12Copy.paid, L12Copy.unlocked, product.readyCopy]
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
                giftOn = true
                live = "gift"
                sheet = .giftDone
            } else {
                session.open(CheinLink.to("pass-reveal"), state: "active")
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

/// The unlock overlay (ticketing-a-unlock): black 95 % scrim fades in over .3 s, the pass flips in
/// (scale .4 + rotateY 180° → 1.08 → 1, spring), and each check line rises in at 600 + i × 350 ms.
fileprivate struct L12PassUnlockCover: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let eyebrow: String
    let title: String
    let lines: [String]
    @State private var flipped = false
    @State private var settled = false
    @State private var shown = 0

    var body: some View {
        VStack(spacing: CheinSpace.side - L12Metric.hair / 2) {
            L12PassCard(eyebrow: eyebrow, title: title, still: true)
                .scaleEffect(reduceMotion ? 1 : (flipped ? (settled ? 1 : 1.08) : 0.4))
                .rotation3DEffect(.degrees(reduceMotion || flipped ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                .opacity(reduceMotion || flipped ? 1 : 0)
            VStack(alignment: .leading, spacing: L12Metric.tight - L12Metric.hair / 2) {
                ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                    HStack(spacing: L12Metric.tight) {
                        Image(systemName: "checkmark")
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinColor.success)
                        Text(line)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .opacity(index < shown ? 1 : 0)
                    .offset(y: index < shown ? 0 : CheinSpace.titleToContent - L12Metric.hair / 2)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            Rectangle().fill(CheinColor.ground.opacity(0.95)).ignoresSafeArea()
        }
        .accessibilityElement(children: .combine)
        .task { await play() }
    }

    private func play() async {
        if reduceMotion {
            flipped = true
            settled = true
            shown = lines.count
            return
        }
        withAnimation(CheinMotion.pop) { flipped = true }
        // timeline in ms: card settles at 840 (60 % of 1.4 s), line i lands at 600 + i × 350
        var events: [(at: Int, line: Int?)] = [(840, nil)]
        for index in lines.indices { events.append((600 + index * 350, index)) }
        events.sort { $0.at < $1.at }
        var clock = 0
        for event in events {
            try? await Task.sleep(nanoseconds: UInt64(event.at - clock) * 1_000_000)
            clock = event.at
            guard !Task.isCancelled else { return }
            if let line = event.line {
                withAnimation(CheinMotion.push) { shown = line + 1 }
            } else {
                withAnimation(CheinMotion.push) { settled = true }
            }
        }
    }
}
