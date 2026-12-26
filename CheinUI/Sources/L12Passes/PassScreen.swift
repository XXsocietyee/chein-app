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
        if case let .unavailable(reason) = feed.buy, let reason, !reason.isEmpty {
            return L12Live.reason(reason, fallback: L12Copy.deviceBlock)
        }
        return L12Copy.deviceBlock
    }

    private func loadLive() async {
        guard let data = L12Live.data else { return }
        // QA-218: never a price or a buy button on iOS.
        guard L12Live.passesSoldOnIOS else {
            live = "not-open"
            return
        }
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
        L12Nav(title: "", showsBack: showsBack, clear: true) {
            ZStack {
                switch live {
                case "loading":
                    ScrollView { L12PaperSkeleton(kind: .detail) }
                        .scrollDisabled(true)
                case "missing-param":
                    L12Unavailable(
                        symbol: "bag",
                        title: L12Copy.missingItem.text(lang),
                        actionTitle: L12Copy.otherPasses.text(lang)
                    ) { session.open(CheinLink.to("market")) }
                    .frame(maxHeight: .infinity, alignment: .top)
                case "error":
                    L12Unavailable(
                        symbol: "wifi.slash",
                        title: L12Copy.r2PassFailed.text(lang),
                        detail: L12Copy.r2CheckNetwork.text(lang),
                        actionTitle: L12Copy.r2TryAgain.text(lang),
                        busy: retrying
                    ) { retryLoad() }
                    .frame(maxHeight: .infinity, alignment: .top)
                case "normal", "gift", "signed-out", "unavailable", "requote", "checkout":
                    ScrollView {
                        VStack(alignment: .leading, spacing: L12Metric.none) {
                            L12PaperHero(title: product.name.text(lang), sub: product.validity.text(lang), seal: "通") {
                                L12Cover(path: L12Data.cover(product.id))
                            } kicker: {
                                L12Kicker(parts: [product.kind.text(lang), product.city.text(lang)])
                            }
                            if let notice = notice {
                                L12PaperList {
                                    CheinPaperA1Row(lead: .icon(notice.symbol, tint: notice.tint), title: notice.text.text(lang), chevron: false)
                                }
                                .padding(.top, 24)
                            }
                            facts
                            if product.canGift {
                                L12PaperSection(title: L12Copy.whoFor.text(lang))
                                L12Segment(titles: [L12Copy.forSelf.text(lang), L12Copy.forFriend.text(lang)], selection: giftBinding)
                                if gift {
                                    Text(L12Copy.friendPlaysAfterClaim.text(lang))
                                        .font(.chein(.footnote))
                                        .foregroundStyle(CheinPaper.ink2)
                                        .padding(.horizontal, L12Paper.side + 4)
                                        .padding(.top, 10)
                                }
                            }
                            if !product.topics.isEmpty {
                                topics
                            }
                            if live != "signed-out" && live != "unavailable" {
                                checkout
                            }
                        }
                        .padding(.bottom, CheinSpace.sectionTop)
                    }
                    .safeAreaInset(edge: .bottom, spacing: L12Metric.none) { payBar }
                case "not-open":
                    L12Unavailable(seal: "证", title: L12Copy.notOpen.text(lang))
                        .frame(maxHeight: .infinity, alignment: .top)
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

    /// `inl`: the one-line state notice under the hero (unavailable / requote / checkout).
    private var notice: L12Notice? {
        if live == "unavailable" { return L12Notice(symbol: "lock", tint: CheinPaper.leadWell, text: unavailableLine) }
        if live == "requote" { return L12Notice(symbol: "exclamationmark.triangle", tint: CheinPaper.leadWell, text: L12Copy.quoteDown) }
        if live == "checkout" { return L12Notice(symbol: "ticket", tint: CheinPaper.leadWell, text: L12Copy.buyDuringSignup) }
        return nil
    }

    private var facts: some View {
        VStack(alignment: .leading, spacing: L12Metric.none) {
            L12PaperSection(title: L12Copy.ticketPass.text(lang))
            L12PaperList {
                L12KVRow(label: L12Copy.kind.text(lang), value: product.kind.text(lang))
                L12KVRow(label: L12Copy.city.text(lang), value: product.city.text(lang), divider: true)
                // No period from the server: no 有效期 row.
                if !product.validity.text(lang).isEmpty {
                    L12KVRow(label: L12Copy.validity.text(lang), value: product.validity.text(lang), divider: true)
                }
                if product.seatsArePeople, let seats = product.seats {
                    L12KVRow(label: L12Copy.headcount.text(lang), value: seats.text(lang), divider: true)
                }
                L12KVRow(label: L12Copy.user.text(lang), value: (gift ? L12Copy.giftFriend : L12Copy.yourself).text(lang), divider: true)
            }
        }
    }

    private var topics: some View {
        VStack(alignment: .leading, spacing: L12Metric.none) {
            L12PaperSection(title: L12Copy.works.text(lang), trailing: "\(product.topics.count)")
            L12PaperList {
                ForEach(Array(product.topics.enumerated()), id: \.offset) { index, topic in
                    CheinPaperA1Row(lead: .well("flag"), title: topic.text(lang), divider: index > 0, action: { openTopic(index) })
                }
            }
        }
    }

    private var checkout: some View {
        VStack(alignment: .leading, spacing: L12Metric.none) {
            L12PaperSection(title: L12Copy.price.text(lang))
            L12PaperList {
                L12KVRow(label: L12Copy.cash.text(lang), value: product.price)
                if let pointsCopy = product.pointsCopy {
                    L12KVRow(label: L12Copy.redeemPoints.text(lang), value: pointsCopy.text(lang), divider: true)
                }
            }
        }
    }

    /// `.r2-cta`: 积分 glass capsule + the white 支付 capsule; other states one capsule, grey line under it.
    @ViewBuilder
    private var payBar: some View {
        L12PaperDock {
            switch live {
            case "signed-out":
                Button(L12Copy.signInToBuy.text(lang)) { session.signIn() }
                    .buttonStyle(CheinDockButtonStyle(.primary))
            case "unavailable":
                Button(L12Copy.cantBuy.text(lang)) {}
                    .buttonStyle(CheinDockButtonStyle(.primary))
                    .disabled(true)
            case "requote":
                Button {
                    retryQuote()
                } label: {
                    if busy == "retry" { ProgressView().tint(CheinPaper.onPrimary) } else { Text(L12Copy.retry.text(lang)) }
                }
                .buttonStyle(CheinDockButtonStyle(.primary))
                .disabled(busy != nil)
            case "checkout":
                Button(L12Copy.signUpActivity.text(lang)) {
                    session.open(CheinLink.to("checkout"), params: ["id": product.id])
                }
                .buttonStyle(CheinDockButtonStyle(.primary))
            case "normal", "gift":
                HStack(spacing: 10) {
                    if let points = product.points {
                        Button {
                            buy(points: true)
                        } label: {
                            if busy == "points" {
                                ProgressView().tint(CheinPaper.ink)
                            } else {
                                Text(L12Copy.pointsShort(points).text(lang))
                            }
                        }
                        .buttonStyle(L12DockSecondaryStyle())
                        .fixedSize(horizontal: true, vertical: false)
                        .accessibilityLabel(L12Copy.pointsButton(points, short: session.points < points).text(lang))
                    }
                    Button {
                        buy(points: false)
                    } label: {
                        if busy == "cash" { ProgressView().tint(CheinPaper.onPrimary) } else { Text(product.payCopy.text(lang)) }
                    }
                    .buttonStyle(CheinDockButtonStyle(.primary))
                }
                .disabled(busy != nil)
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
        VStack(spacing: 14) {
            Text(L12Copy.giftBought.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .frame(maxWidth: .infinity)
            CheinPaperStamp(border: 7, hole: 3.2, pitch: 9) {
                Color.clear
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .overlay { L12Cover(path: L12Data.cover("m2")) }
                    .clipped()
            }
            .frame(width: 190)
            .overlay(alignment: .bottomTrailing) {
                CheinPaperSeal("礼", size: 56, angle: -8).offset(x: 14, y: 12)
            }
            .padding(.vertical, 8)
            Text(L12Copy.nightPass.text(lang))
                .font(.cheinSerif(22, relativeTo: .title2))
                .foregroundStyle(CheinPaper.ink)
            Text(L12Copy.neitherPlays.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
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
        // Sample flow: it shows success without asking a server, so it is built in Debug only.
        #if DEBUG
        busy = "retry"
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            busy = nil
            live = "normal"
            successTick += 1
        }
        #endif
    }

    private func buy(points: Bool) {
        // Sample flow: it shows success without asking a server, so it is built in Debug only.
        #if DEBUG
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
        #endif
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

/// `.r2-btn.glass` in the dock: the muted capsule beside the primary (积分 兑换).
private struct L12Notice {
    let symbol: String
    let tint: Color
    let text: CheinCopy
}

private struct L12DockSecondaryStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.chein(.body, weight: .semibold))
            .lineLimit(1)
            .foregroundStyle(CheinPaper.ink)
            .padding(.horizontal, 18)
            .frame(minWidth: 52, minHeight: 52)
            .background(CheinPaper.fill, in: Capsule())
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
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
