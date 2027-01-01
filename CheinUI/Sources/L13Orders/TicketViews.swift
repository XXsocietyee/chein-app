import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if os(iOS)
import UIKit.UIGestureRecognizerSubclass
#endif
import CheinDesign
import CheinAssets
import CheinRoute

/// Sizes taken from the ticket and coupon present screens. CheinDesign has no token for them.
enum L13PresentMetrics {
    /// `.tb2-wc`: 300 × 432 cards, 14 pt apart (zzz-r2-1219f.js).
    static let deckWidth: CGFloat = 300
    static let deckHeight: CGFloat = 432
    static let neighborGap: CGFloat = 14
    static let walletCode: CGFloat = 214
    static let cardWidth: CGFloat = 310
    static let ticketLoadHeight: CGFloat = 430
    static let couponLoadHeight: CGFloat = 400
    static let codeBox: CGFloat = 230
    static let code: CGFloat = 210
    /// `.tb2-qrph.lg`: the coupon code well while the code loads or failed.
    static let codeWell: CGFloat = 236
    static let resultLineWidth: CGFloat = 264  // ticketing-b-result p: 30ch at 15 pt.
    static let ring: CGFloat = 84
    static let hole: CGFloat = 18
    static let swipe: CGFloat = 60
    static let landMargin: CGFloat = 40
    static let startWidth: CGFloat = 247
    static let reflectGap: CGFloat = 6
    static let goBadge: CGFloat = 33
    static let toolHeight: CGFloat = 60
}

/// Ticket art tints from CheinDesign: the prototype's per-ticket colours (`t.color`) map to the nearest token.
enum L13TicketPaint {
    static func badge(_ id: String) -> Color {
        switch id {
        case "w2": CheinColor.success
        case "w5": CheinColor.accent
        default: CheinColor.warning
        }
    }

    static let refreshLink = CheinColor.accent
    static let launchFill = CheinColor.primaryFill
}

struct L13Flow: Layout {
    var spacing: CGFloat = CheinSpace.side

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        var x: CGFloat = 0
        var y: CGFloat = 0
        var row: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += row + spacing
                row = 0
            }
            row = max(row, size.height)
            x += size.width + spacing
        }
        return CGSize(width: width, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var row: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += row + spacing
                row = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            row = max(row, size.height)
            x += size.width + spacing
        }
    }
}

struct L13Dash: View {
    var color: Color

    var body: some View {
        // Stroked through the middle of its own height: a line on y = 0 lost half its width to the clip.
        Canvas { context, size in
            var path = Path()
            path.move(to: CGPoint(x: 0, y: size.height / 2))
            path.addLine(to: CGPoint(x: size.width, y: size.height / 2))
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
        }
        .frame(height: 1.5)
        .accessibilityHidden(true)
    }
}

struct L13ResultRing: View {
    let symbol: String
    var tint: Color
    var fill: Color
    @State private var popped = false

    var body: some View {
        Image(systemName: symbol)
            .font(.chein(.title1, weight: .bold))
            .foregroundStyle(tint)
            .frame(width: L13PresentMetrics.ring, height: L13PresentMetrics.ring)
            .background(fill, in: Circle())
            .scaleEffect(popped ? 1 : 0.4)
            .opacity(popped ? 1 : 0)
            .onAppear {
                withAnimation(CheinMotion.pop) { popped = true }
            }
            .accessibilityHidden(true)
    }
}

struct L13ScanBand: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var down = false

    var body: some View {
        GeometryReader { geo in
            LinearGradient(
                colors: [.clear, CheinColor.success, .clear],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 2)
            .offset(y: reduceMotion ? 0 : (down ? max(0, geo.size.height - 2) : 0))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(CheinMotion.push.repeatForever(autoreverses: true)) {
                    down = true
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct L13ErrBanner: View {
    let copy: CheinCopy
    var actionTitle: CheinCopy?
    var action: (() -> Void)?
    @Environment(\.cheinLang) private var lang
    @State private var busy = false
    @State private var taps = 0

    var body: some View {
        let passive = action == nil
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            Image(systemName: "wifi.slash")
                .font(.chein(passive ? .footnote : .body, weight: .semibold))
                .accessibilityHidden(true)
            Text(copy.text(lang))
                .font(.chein(.footnote))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, passive ? 0 : CheinRadius.s)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                Button {
                    guard !busy else { return }
                    taps += 1
                    busy = true
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 900_000_000)
                        busy = false
                        action()
                    }
                } label: {
                    HStack(spacing: CheinRadius.xs) {
                        Text(actionTitle.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                        if busy {
                            ProgressView()
                                .controlSize(.small)
                        }
                    }
                    .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L13PressStyle())
                .foregroundStyle(CheinColor.accent)
                .disabled(busy)
                .cheinHaptic(.light, trigger: taps)
            }
        }
        .foregroundStyle(CheinColor.destructive)
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, passive ? CheinRadius.xs : 0)
        .frame(minHeight: CheinHit.minimum)
        .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
    }
}

/// `L13Unavailable` whose action can wait a beat (the prototype's `data-busy` retry) before it runs.
struct L13BusyStatus: View {
    let title: CheinCopy
    var detail: CheinCopy?
    var symbol: String = "wifi.slash"
    var seal: String?
    var actionTitle: CheinCopy?
    var waits = true
    /// Kept for call sites; the R2 kit draws every state action as the one tinted capsule.
    var kind: CheinButton.Kind = .primary
    var then: () -> Void = {}
    @State private var busy = false

    var body: some View {
        L13Unavailable(title: title, detail: detail, symbol: symbol, seal: seal, actionTitle: actionTitle, busy: busy) {
            guard !busy else { return }
            if waits {
                busy = true
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    busy = false
                    then()
                }
            } else {
                then()
            }
        }
    }
}

struct L13PresentTools: View {
    let bright: Bool
    let land: Bool
    let onBright: () -> Void
    let onLand: () -> Void
    let onWallet: () -> Void
    var intrinsicTools = false
    /// The wallet pass is a sample face with a pretend add; live hides it.
    var showsWallet = true
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CheinRadius.s - 2))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CheinRadius.s - 2))
        layout {
            tool(L13Copy.brighten, "sun.max", bright, onBright)
            tool(L13Copy.landscape, "rotate.right", land, onLand)
            if showsWallet {
                tool(
                    L13Copy.wallet,
                    "wallet.pass",
                    false,
                    onWallet,
                    hint: CheinCopy(
                        zh: "翻看入场后的票面。外滩夜行入场票，12月12日 19:30，老码头，标准票，座位 A2。已入场，19:31，入口 A",
                        en: "Flip to the ticket after entry. Bund Night Walk ticket, Dec 12, 19:30, Old Dock, standard ticket, seat A2. Checked in, 19:31, entrance A"
                    )
                )
            }
        }
    }

    private func tool(_ title: CheinCopy, _ symbol: String, _ on: Bool, _ run: @escaping () -> Void, hint: CheinCopy? = nil) -> some View {
        let button = Button(action: run) {
            VStack(spacing: CheinRadius.xs) {
                Image(systemName: symbol)
                    .font(.chein(.body))
                Text(title.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.vertical, CheinRadius.xs)
            .padding(.horizontal, CheinRadius.s / 2)
            .frame(minWidth: intrinsicTools ? CheinHit.minimum : nil, maxWidth: intrinsicTools ? nil : .infinity, minHeight: L13PresentMetrics.toolHeight)
            .background(on ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L13PressStyle())
        .animation(CheinMotion.glass, value: on)
        .accessibilityAddTraits(on ? .isSelected : AccessibilityTraits())
        return Group {
            if let hint {
                button.accessibilityHint(Text(hint.text(lang)))
            } else {
                button
            }
        }
    }
}

#if os(iOS)
// Reject vertical movement before claiming the pan, so a tall ticket scrolls with its parent.
@available(iOS 18.0, *)
private struct L13TicketGesture: UIGestureRecognizerRepresentable {
    var activate: () -> Void
    var move: (CGFloat) -> Void
    var finish: (CGSize) -> Void

    final class Recognizer: UIGestureRecognizer {
        private var start = CGPoint.zero
        private(set) var delta = CGSize.zero
        private(set) var isTap = false

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            guard numberOfTouches == 1, let touch = touches.first else {
                state = state == .possible ? .failed : .cancelled
                return
            }
            start = touch.location(in: nil)
            delta = .zero
            isTap = false
        }

        private var moved: Bool { max(abs(delta.width), abs(delta.height)) > 6 }

        private func updateDelta(_ touches: Set<UITouch>) {
            guard let point = touches.first?.location(in: nil) else { return }
            delta = CGSize(width: point.x - start.x, height: point.y - start.y)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
            updateDelta(touches)
            if state == .possible {
                guard moved else { return }
                guard abs(delta.width) > abs(delta.height) else {
                    state = .failed
                    return
                }
                state = .began
            } else {
                state = .changed
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
            updateDelta(touches)
            if state == .possible && moved && abs(delta.width) <= abs(delta.height) {
                state = .failed
                return
            }
            isTap = state == .possible && !moved
            state = .ended
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
            state = state == .possible ? .failed : .cancelled
        }
    }

    func makeUIGestureRecognizer(context: Context) -> Recognizer {
        Recognizer(target: nil, action: nil)
    }

    func handleUIGestureRecognizerAction(_ recognizer: Recognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed: move(recognizer.delta.width)
        case .ended:
            if recognizer.isTap { activate() } else { finish(recognizer.delta) }
        case .cancelled: finish(.zero)
        default: break
        }
    }
}
#endif

public typealias L13PrepareStory = @MainActor ([String: String]) async throws
    -> (ground: AnyView, page: AnyView, valid: @MainActor () -> Bool)?

private struct L13PrepareStoryKey: EnvironmentKey {
    static let defaultValue: L13PrepareStory? = nil
}

private extension EnvironmentValues {
    var l13PrepareStory: L13PrepareStory? {
        get { self[L13PrepareStoryKey.self] }
        set { self[L13PrepareStoryKey.self] = newValue }
    }
}

public extension View {
    func l13TicketStory(_ prepare: @escaping L13PrepareStory) -> some View {
        environment(\.l13PrepareStory, prepare)
    }
}

private struct L13PreparedStory: Identifiable {
    let id = UUID()
    let page: AnyView
}

struct L13TicketWalletView: View {
    /// Set while the app's own offline bar is up (QA-598).
    @Environment(\.cheinTopBanner) private var appOfflineBar
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let state: String
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var live: String
    @State private var index = 0
    @State private var flipped = false
    @State private var qr = "idle"
    @State private var seed = 1
    @State private var bumpSeed = false
    @State private var drag: CGFloat = 0
    @State private var deckZone = false
    @State private var deckFelt = false
    @State private var accessibleDrag: CGFloat = 0
    @Environment(\.l13PrepareStory) private var prepareStory
    @State private var preparing: String?
    @State private var ground: AnyView?
    @State private var prepared: L13PreparedStory?
    @State private var launching = false
    @State private var lit = false
    @State private var launchHaptic = 0
    @State private var covers: [L13Cover] = []
    /// Live: the server-issued entry code for the flipped ticket (memory only) and its lifetime.
    @State private var liveCode: String?
    @State private var liveCodeSeconds = 0
    /// The deck has turned to `focus` once; a later re-read (coming back) leaves the card the player is on.
    @State private var focusSettled = false
    /// The ticket to open on (`params.focusId`, MP `registrationId` from 参与记录 · 报名凭证); nil opens the deck.
    let focus: String?

    init(state: String, focus: String? = nil) {
        self.state = state
        let focus = focus?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.focus = (focus?.isEmpty ?? true) ? nil : focus
        _live = State(initialValue: state)
        let tickets = L13Fixtures.tickets
        var startIndex = 0
        var startFlipped = false
        var startQR = "idle"
        if state == "locked" {
            startIndex = tickets.firstIndex(where: \.locked) ?? 0
        } else if state == "flipped" {
            startFlipped = true
            startQR = "ready"
        } else if state == "qr-error" {
            startFlipped = true
            startQR = "error"
        }
        _index = State(initialValue: startIndex)
        _flipped = State(initialValue: startFlipped)
        _qr = State(initialValue: startQR)
    }

    private var tickets: [L13Ticket] { session.tickets }
    /// The ticket the deck shows; nil while the wallet holds none (QA-384: never a sample in its place).
    private var current: L13Ticket? { tickets.isEmpty ? nil : tickets[min(max(index, 0), tickets.count - 1)] }

    private var showsDeck: Bool {
        guard current != nil else { return false }
        switch live {
        // `offline` (QA-573): the last list the server gave this account, read only, under the offline line.
        case "normal", "flipped", "qr-error", "locked", "offline": return true
        case "loading", "focus-loading", "empty", "error", "signed-out", "focus-missing": return false
        default: return false
        }
    }

    private var showStart: Bool {
        guard showsDeck, let current, !current.locked, !current.noGame else { return false }
        // QA-384: 开始游戏 and a finished ticket's 查看记录 open its play (`TicketWalletPlayEntry.entry`), so live
        // without a play entry there is no button.
        return session.opensRecord(current)
    }

    var body: some View {
        // `.tb2-wl` (zzz-r2-1219f.js): the system large title 票夹, the stamp-card deck, `1 / n`, the team row,
        // then the one cream 开始游戏 / 查看记录 capsule; the 订单 list sits in the toolbar.
        Group {
            if typeSize.isAccessibilitySize {
                accessibleWallet
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        if showsDeck {
                            offlineLine
                            deck(height: L13PresentMetrics.deckHeight)
                                .padding(.top, 12)
                            // ui-3 (pictures of 25): the HTML leaves about 37 pt between `1 / n` and the team row;
                            // 10 pt left it about 18 pt under the counter.
                            teamSlot
                                .padding(.top, 29)
                            if showStart {
                                startButton
                                    .padding(.horizontal, CheinSpace.side)
                                    .padding(.top, 14)
                            }
                        } else {
                            status
                        }
                    }
                    .padding(.bottom, CheinHit.minimum)
                }
                .refreshable { await pullRefresh() }
                .scrollDisabled(flipped)
            }
        }
        .background(CheinPaper.ground.ignoresSafeArea())
        .overlay { burst }
        #if os(iOS)
        .overlay { ground?.transition(.opacity).accessibilityHidden(true) }
        .fullScreenCover(item: $prepared) { story in
            story.page.cheinOwnsNavigation()
                .onAppear { ground = nil }
        }
        #endif
        .modifier(L13Chrome(title: L13Copy.tickets, clear: true, trailing: nil))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    session.go(CheinLink.to("order-list"))
                } label: {
                    Image(systemName: "list.bullet")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                }
                .accessibilityLabel(Text(CheinCopy(zh: "订单", en: "Orders").text(lang)))
            }
        }
        .modifier(L13EdgeBack(blocked: !covers.isEmpty))
        .overlay { L13CoverHost(stack: $covers) }
        .onChange(of: current?.locked == true, initial: true) { _, locked in
            if locked { flipped = false; qr = "idle" }
        }
        .task(id: qr) { await resolveCode() }
        .task(id: preparing) { if let preparing { await prepare(preparing) } }
        .onChange(of: current?.id) { _, _ in preparing = nil }
        .task(id: launching) { await finishLaunch() }
        .task { await reloadLive() }
        // Seats join after the own tickets are shown, here only (`joinSeats`).
        .task(id: session.seatJoinCount) { await joinSeats() }
    }

    /// Live: read the wallet (`/api/registration/my`, MP 票夹 rule F13) and show its state. Live data reads it in
    /// every state (the picture states seed samples only).
    private func reloadLive() async {
        guard let data = session.data else {
            // Samples: a focused open still lands on its ticket (or the focus-missing block).
            if state == "normal", focus != nil { settleFocus() }
            return
        }
        // Coming back to a wallet that is already shown keeps the deck, its card and side while the read runs
        // (no skeleton); a failed read over it keeps the deck.
        // QA-573: the kept list on screen (`offline`) stays too while the read runs.
        let keptShown: Bool = live == "offline" && session.liveTickets != nil
        let shown: Bool = live == "normal" && session.liveTickets != nil || keptShown
        // The card on screen, kept by id (a re-read can put another ticket at the same position).
        let keep: String? = shown ? current?.id : nil
        if !shown {
            if state != "normal" {
                index = 0
                flipped = false
                qr = "idle"
            }
            // `focus-loading`: opened for one ticket, the skeleton says it is being found.
            live = focus == nil ? "loading" : "focus-loading"
        }
        let next: String = await session.l13LoadTickets(data)
        // Leaving the page during the read says nothing and changes nothing.
        guard !Task.isCancelled else { return }
        guard next != "cancelled" else { return }
        if shown && next == "error" {
            session.toast(L13Copy.refreshFailedRetry, haptic: .error)
            return
        }
        live = next
        if live == "normal", focus != nil, !focusSettled {
            await seatsForFocus()
            guard !Task.isCancelled else { return }
            settleFocus()
        } else if live == "offline", keep == nil, let focus, let found = Self.focusIndex(focus, in: tickets) {
            // The kept list opens on the focused ticket too; the focus settles once the server answers.
            index = found
        } else {
            keepTicket(keep)
        }
    }

    /// After a re-read the deck stays on the ticket it showed, found by id. When that ticket is gone nothing stays
    /// chosen: the first card, front side, no code.
    /// Tickets and companion seats alike: a seat's prefixed id never matches a ticket's.
    private func keepTicket(_ id: String?) {
        let found: Int? = id.flatMap { id in tickets.firstIndex(where: { $0.id == id }) }
        if let at = Self.keptIndex(id: id, found: found, count: tickets.count, index: index) {
            index = at
        } else {
            index = 0
            flipped = false
            qr = "idle"
        }
    }

    /// The rule of `keepTicket`: without a shown id the same place inside the deck; with one, where that card now is
    /// (`found`); nil when it is gone.
    static func keptIndex(id: String?, found: Int?, count: Int, index: Int) -> Int? {
        guard id != nil else { return min(max(index, 0), max(count - 1, 0)) }
        return found
    }

    /// Live pull-to-refresh: the same read as coming back, without the skeleton; a failed pull keeps the deck and
    /// says 刷新失败 once.
    private func pullRefresh() async {
        guard let data = session.data else { return }
        let keep: String? = (live == "normal" || live == "offline") ? current?.id : nil
        let next: String = await session.l13LoadTickets(data)
        // Leaving the page during the read says nothing and changes nothing.
        guard !Task.isCancelled else { return }
        guard next != "cancelled" else { return }
        guard next != "error" else {
            session.toast(L13Copy.refreshFailedRetry, haptic: .error)
            return
        }
        live = next
        if live == "normal", focus != nil, !focusSettled {
            await seatsForFocus()
            guard !Task.isCancelled else { return }
            settleFocus()
        } else {
            keepTicket(keep)
        }
    }

    /// 全屏 on the card's back: only while its code is on screen.
    static func offersFullScreen(completed: Bool, qr: String) -> Bool {
        !completed && qr == "ready"
    }

    /// A focus that is not among the tickets shown yet may be a companion seat still joining (`seatJoin`): let the
    /// seats join first, then settle. A ticket's focus never waits.
    private func seatsForFocus() async {
        guard let focus, Self.focusIndex(focus, in: tickets) == nil, session.seatJoin != nil else { return }
        await joinSeats()
    }

    /// The one place seats join the deck: once they have come, in one step on the main actor, the shown card's id,
    /// the new list, then `keepTicket` (by id; a shown card that is gone leaves the first card, front side, no code).
    private func joinSeats() async {
        guard let rows = await session.l13JoinedSeats() else { return }
        guard !Task.isCancelled else { return }
        let shown: String? = showsDeck ? current?.id : nil
        session.liveTickets = rows
        keepTicket(shown)
    }

    /// `activity-<id>`: the ticket of an event (查看报名 on the event page), anything else a ticket or order id.
    static let eventFocus = "activity-"
    /// `topic-<id>`: a ticket of a route (去票夹 on the route page, QA-470), one still to play before a finished one.
    static let topicFocus = "topic-"
    static func focusIndex(_ focus: String, in tickets: [L13Ticket]) -> Int? {
        if focus.hasPrefix(eventFocus) {
            let event = String(focus.dropFirst(eventFocus.count))
            return tickets.firstIndex(where: { $0.eventID == event })
        }
        if focus.hasPrefix(topicFocus) {
            let topic = String(focus.dropFirst(topicFocus.count))
            return tickets.firstIndex(where: { $0.topicID == topic && !$0.completed }) ?? tickets.firstIndex(where: { $0.topicID == topic })
        }
        return tickets.firstIndex(where: { $0.id == focus || $0.orderID == focus })
    }

    /// Turns the deck to the focused ticket (by ticket, order, event or route id); `focus-missing` when the wallet has none.
    private func settleFocus() {
        guard let focus else { return }
        if let found = Self.focusIndex(focus, in: tickets) {
            index = found
            focusSettled = true
            live = "normal"
        } else if focus.hasPrefix(Self.eventFocus) || focus.hasPrefix(Self.topicFocus) {
            // Opened from an event or route page: without a ticket of it the deck itself is the answer.
            focusSettled = true
            live = "normal"
        } else {
            live = "focus-missing"
        }
    }

    private func retryLive() {
        if session.data != nil {
            Task { await reloadLive() }
        } else {
            live = "normal"
            session.pulse(.success)
        }
    }

    // At accessibility sizes the team, ticket and controls own their height.
    private var accessibleWallet: some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
                if showsDeck {
                    offlineLine
                    if current?.team != nil && !flipped { teamSlot }
                    deck(height: L13PresentMetrics.deckHeight)
                    if showStart {
                        startButton.padding(.horizontal, CheinSpace.side)
                    }
                } else {
                    status
                }
            }
            .padding(.vertical, CheinSpace.side)
        }
        .refreshable { await pullRefresh() }
    }

    /// QA-573: over the kept list, one short line with 重试 (the page's existing offline banner); nothing else changes.
    /// QA-598: not under the app's own 当前离线 bar, which says the same.
    @ViewBuilder
    private var offlineLine: some View {
        if live == "offline", appOfflineBar == nil {
            L13ErrBanner(copy: L13Copy.offlineShort, actionTitle: L13StateCopy.tryAgain) { retryLive() }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)
        }
    }

    private var pillShape: AnyShape {
        typeSize.isAccessibilitySize ? AnyShape(CheinRadius.continuous(CheinRadius.card)) : AnyShape(Capsule())
    }

    private var burst: some View {
        Circle()
            .fill(CheinPaper.ground)
            .frame(width: 32, height: 32)
            .scaleEffect(launching ? 60 : 0.01)
            .opacity(launching ? 1 : 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, CheinSpace.rowHeight)
            .allowsHitTesting(false)
            // `.ticketing-b-burst`: grows only after the white fill has swept the button (.45 s delay).
            .animation(launching ? CheinMotion.push.speed(0.65).delay(0.45) : CheinMotion.push, value: launching)
    }

    @ViewBuilder
    private var status: some View {
        switch live {
        case "loading":
            // `.tb2-wsk`: one 300 × 432 `.r2-sk` card, 16 pt below the title (no caption outside focus-loading).
            L13Bone(radius: 24)
                .aspectRatio(L13PresentMetrics.deckWidth / L13PresentMetrics.deckHeight, contentMode: .fit)
                .frame(maxWidth: L13PresentMetrics.deckWidth)
                .frame(maxWidth: .infinity)
                .padding(.top, CheinSpace.side)
                .padding(.horizontal, CheinSpace.side)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(L13Copy.loadingTickets.text(lang)))
        case "focus-loading":
            // `.tb2-wsk` with its caption: the same skeleton card, 正在找到这张票 12 pt under it.
            VStack(spacing: 12) {
                L13Bone(radius: 24)
                    .aspectRatio(L13PresentMetrics.deckWidth / L13PresentMetrics.deckHeight, contentMode: .fit)
                    .frame(maxWidth: L13PresentMetrics.deckWidth)
                Text(L13StateCopy.findingTicket.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, CheinSpace.side)
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(L13StateCopy.findingTicket.text(lang)))
        case "error":
            L13BusyStatus(title: L13StateCopy.walletError, detail: L13StateCopy.errorDetail, symbol: "wifi.slash", actionTitle: L13StateCopy.tryAgain) {
                retryLive()
            }
        case "focus-missing":
            // zzz-r2-1219f.js:355: 没找到这张票 · 回到参与记录再试一次 · 重试.
            L13BusyStatus(title: L13Copy.walletTicketNotFound, detail: L13Copy.walletTicketNotFoundDetail, symbol: "ticket", actionTitle: L13StateCopy.tryAgain) {
                retryLive()
            }
        case "signed-out":
            L13BusyStatus(title: L13StateCopy.signedOutTitle, symbol: "person.fill", actionTitle: L13StateCopy.signIn, waits: false) {
                session.go(CheinLink.to("login"))
            }
        case "empty":
            L13BusyStatus(title: L13StateCopy.ticketsEmpty, detail: L13StateCopy.ticketsEmptyDetail, seal: "票", actionTitle: L13StateCopy.explore, waits: false) {
                session.go(CheinLink.to("home"))
            }
        default:
            EmptyView()
        }
    }

    /// `R.list([{ icon: 'people', title, sub: 我的队伍, value: n }])` under the count while the front shows.
    @ViewBuilder
    private var teamSlot: some View {
        if let team = current?.team, !flipped {
            CheinPlayGroup {
                Button {
                    session.go(CheinLink.to("team-detail"), params: ["title": team.title.zh])
                } label: {
                    CheinPaperRowLabel(lead: .icon("person.2"), title: team.title.text(lang), subtitle: L13Copy.myTeam.text(lang), value: team.count)
                }
                .buttonStyle(CheinPaperRowStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "打开我的队伍，\(team.title.zh)，\(team.count)", en: "Open my team, \(team.title.en), \(team.count)").text(lang)))
            }
            .padding(.horizontal, CheinSpace.side)
            .transition(.opacity)
            .animation(CheinMotion.glass, value: current?.id)
        }
    }

    private func deck(height cardH: CGFloat, maxWidth: CGFloat = L13PresentMetrics.deckWidth) -> some View {
        let cardW = min(max(CheinHit.minimum, maxWidth), L13PresentMetrics.deckWidth, cardH * L13PresentMetrics.deckWidth / L13PresentMetrics.deckHeight)
        return Group {
            VStack(spacing: 12) {
                ZStack {
                    ForEach(Array(tickets.enumerated()), id: \.element.id) { item in
                        let offset = item.offset - index
                        if !typeSize.isAccessibilitySize || (abs(offset) <= 1 && (!flipped || offset == 0)) {
                            deckCard(item.element, offset: offset, size: CGSize(width: cardW, height: cardH))
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: typeSize.isAccessibilitySize ? nil : cardH)
                .scaleEffect(launching ? 1.18 : 1)
                .offset(y: launching ? -20 : 0)
                .opacity(launching ? 0 : 1)
                // `.ticketing-b-wl.go .ticketing-b-deck`: lifts away .3 s into the launch.
                .animation(launching ? CheinMotion.push.delay(0.3) : CheinMotion.push, value: launching)
                .focusable()
                .onKeyPress(.rightArrow) {
                    go(to: index + 1)
                    return .handled
                }
                .onKeyPress(.leftArrow) {
                    go(to: index - 1)
                    return .handled
                }
                .onKeyPress(.space) {
                    flip()
                    return .handled
                }
                .onKeyPress(.return) {
                    flip()
                    return .handled
                }
                if tickets.count > 1 {
                    // `.tb2-wcount`: 13/500 ink3, 6 pt above.
                    Text(L13Copy.count(index + 1, tickets.count).text(lang))
                        .font(.chein(.footnote, weight: .medium))
                        .foregroundStyle(CheinPaper.ink3)
                        .monospacedDigit()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 6)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func deckCard(_ ticket: L13Ticket, offset: Int, size: CGSize) -> some View {
        let hidden = abs(offset) > 1 || (flipped && offset != 0)
        let isCurrent = offset == 0
        // Keep direct feedback up to the switch threshold. The gesture still reads the full translation.
        let drag = self.drag + accessibleDrag
        let displayDrag = reduceMotion ? min(max(drag, -L13PresentMetrics.swipe), L13PresentMetrics.swipe) : drag
        let activate = {
            if isCurrent { flip() } else { go(to: index + offset) }
        }
        let card = L13TicketFace(
            ticket: ticket,
            flipped: isCurrent && flipped && !ticket.locked && !ticket.seat,
            qr: qr,
            seed: seed,
            liveCode: isCurrent ? liveCode : nil,
            dragging: !reduceMotion && drag != 0 && isCurrent,
            drag: displayDrag,
            onFlip: flip,
            onRetry: regenerate,
            onFull: { openCode(ticket) },
            onOrder: { openOrder(ticket) },
            // A seat has its own cover and no order to read one from.
            coverURL: ticket.seat ? ticket.coverURL : (session.data == nil ? nil : session.order(id: ticket.orderID)?.coverURL)
        )
        .frame(width: size.width, height: typeSize.isAccessibilitySize ? nil : size.height)
        let face = interactiveCard(card, activate: activate)
        .scaleEffect(offset == 0 ? 1 : 0.92)
        .offset(x: CGFloat(offset) * (size.width + L13PresentMetrics.neighborGap) + (abs(offset) <= 1 ? displayDrag : 0))
        .opacity(hidden ? 0 : (offset == 0 ? 1 : 0.5))
        .zIndex(isCurrent ? 2 : 1)
        .allowsHitTesting(!hidden && !launching)
        .accessibilityElement(children: isCurrent && flipped ? .contain : .ignore)
        .accessibilityLabel(Text(cardAccess(ticket, offset: offset)))
        .accessibilityValue(Text(isCurrent && !flipped ? cardValue(ticket) : ""))
        .accessibilityHint(Text(isCurrent && !flipped ? cardHint(ticket) : ""))
        .accessibilityAction { activate() }
        // A seat on top has no back to turn to: the card is not a button there.
        .accessibilityAddTraits(isCurrent && ticket.seat ? [] : .isButton)
        .accessibilityHidden(hidden)
        .animation(CheinMotion.push, value: index)
        .animation(CheinMotion.pop, value: flipped)
        return face
        .transaction { transaction in
            // The account sheet can present this wallet outside the frame's motion policy.
            if reduceMotion && !transaction.disablesAnimations {
                transaction.animation = nil
                transaction.disablesAnimations = true
            }
        }
    }

    @ViewBuilder
    private func interactiveCard<Content: View>(_ card: Content, activate: @escaping () -> Void) -> some View {
        // A short drag cancels the tap, even when the moving ticket stays under the finger.
        let standard = card.simultaneousGesture(
            swipe.exclusively(before: TapGesture().onEnded { activate() }),
            including: flipped ? .subviews : .all
        )
        #if os(iOS)
        if #available(iOS 18.0, *), typeSize.isAccessibilitySize {
            if flipped {
                card
            } else {
                card.gesture(L13TicketGesture(activate: activate, move: { accessibleDrag = $0 }) { delta in
                    withAnimation(reduceMotion ? nil : CheinMotion.swipeBackCancel) { accessibleDrag = 0 }
                    switchTicket(delta)
                })
            }
        } else {
            standard
        }
        #else
        standard
        #endif
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: typeSize.isAccessibilitySize ? 20 : 6, coordinateSpace: .global)
            .onChanged { value in
                guard !flipped, !launching else { return }
                let dx = value.translation.width
                let dy = value.translation.height
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    drag = abs(dx) > abs(dy) ? deckDrag(dx) : 0
                }
                let inside = abs(dx) > abs(dy) && abs(dx) > L13PresentMetrics.swipe && canAdvance(dx)
                if inside {
                    if deckZone == false {
                        deckZone = true
                        deckFelt = true
                        session.pulse(.selection)
                    }
                } else {
                    deckZone = false
                }
            }
            .onEnded { value in
                let projected = value.predictedEndTranslation
                let commit = !flipped && !launching && abs(projected.width) > abs(projected.height) && abs(projected.width) > L13PresentMetrics.swipe && canAdvance(projected.width)
                if commit && deckFelt == false { session.pulse(.selection) }
                if commit { go(to: index + (projected.width < 0 ? 1 : -1), haptic: false) }
                releaseDeck(velocity: value.velocity.width)
                deckZone = false
                deckFelt = false
            }
    }

    private func deckDrag(_ dx: CGFloat) -> CGFloat {
        if reduceMotion {
            return min(max(dx, -L13PresentMetrics.swipe), L13PresentMetrics.swipe)
        }
        if index <= 0 && dx > 0 {
            return L13Feel.resist(dx, range: -CGFloat.greatestFiniteMagnitude...0)
        }
        if index >= tickets.count - 1 && dx < 0 {
            return L13Feel.resist(dx, range: 0...CGFloat.greatestFiniteMagnitude)
        }
        return dx
    }

    private func canAdvance(_ dx: CGFloat) -> Bool {
        let next = index + (dx < 0 ? 1 : -1)
        return next >= 0 && next < tickets.count
    }

    private func releaseDeck(velocity: CGFloat) {
        let motion: Animation? = reduceMotion ? nil : (velocity == 0 ? CheinMotion.swipeBackCancel : L13Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity))
        withAnimation(motion) { drag = 0 }
    }

    private func switchTicket(_ translation: CGSize, velocity: CGFloat = 0) {
        let dx = translation.width
        let commit = !flipped && abs(dx) > abs(translation.height) && abs(dx) > L13PresentMetrics.swipe && canAdvance(dx)
        if commit && deckFelt == false { session.pulse(.selection) }
        if commit { go(to: index + (dx < 0 ? 1 : -1), haptic: false) }
        releaseDeck(velocity: velocity)
        deckZone = false
        deckFelt = false
    }

    private var pills: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CheinRadius.s))
            : AnyLayout(L13Flow(spacing: CheinRadius.xs))
        return layout {
            // Companion seats and invites are sample covers (named friends, a pending claim); no live read.
            if session.data == nil {
                deckPill(
                    L13Copy.companionSeats,
                    symbol: "person.2",
                    badge: "1",
                    chevron: false,
                    access: CheinCopy(zh: "同行座位，1 个待领取", en: "Companion seats, 1 to claim")
                ) {
                    covers.append(L13Cover(body: .seats))
                    session.pulse(.selection)
                }
                deckPill(L13Copy.inviteCompanion, symbol: "person.2", badge: nil, chevron: false, access: nil) {
                    covers.append(L13Cover(body: .invite))
                    session.pulse(.selection)
                }
            }
            deckPill(
                CheinCopy(zh: "按主题查看 ›", en: "Browse by theme ›"),
                symbol: nil,
                badge: nil,
                chevron: false,
                access: nil
            ) {
                session.go(CheinLink.to("topic-tickets"))
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func deckPill(
        _ title: CheinCopy,
        symbol: String?,
        badge: String?,
        chevron: Bool,
        access: CheinCopy?,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.xs) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.chein(.footnote, weight: .semibold))
                }
                Text(title.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let badge {
                    Text(badge)
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(minWidth: 20, minHeight: 20)
                        .background(CheinColor.primaryFill, in: RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous))
                }
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.caption, weight: .semibold))
                }
            }
            .foregroundStyle(CheinPaper.ink)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinPaper.fill, in: pillShape)
        }
        .buttonStyle(L13PressStyle())
        .accessibilityLabel(Text((access ?? title).text(lang)))
    }

    private var startButton: some View {
        let title = current?.completed == true ? L13Copy.viewRecord : L13Copy.startGame
        let name = current?.title ?? CheinCopy(zh: "", en: "")
        return Button(action: start) {
            ZStack {
                Capsule()
                    .fill(L13TicketPaint.launchFill)
                    .scaleEffect(x: launching ? 1 : 0.001, y: 1, anchor: .leading)
                    .accessibilityHidden(true)
                if !typeSize.isAccessibilitySize && !reduceMotion {
                    Capsule()
                        .fill(CheinPaper.stampPaper.opacity(0.9))
                        .frame(width: 64)
                        .rotationEffect(.degrees(-18))
                        .offset(x: lit ? 420 : -90)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                HStack(spacing: 8) {
                    if preparing != nil {
                        ProgressView().tint(CheinPaper.ground)
                    } else {
                        Image(systemName: "play.fill").font(.chein(.footnote, weight: .bold))
                    }
                    Text(title.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(CheinPaper.ground)
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.vertical, typeSize.isAccessibilitySize ? CheinRadius.s : 0)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(CheinPaper.cream, in: pillShape)
            .clipShape(pillShape)
        }
        .buttonStyle(L13PressStyle())
        .opacity(showStart ? 1 : 0)
        .offset(y: showStart ? 0 : 20)
        .disabled(preparing != nil || launching)
        .allowsHitTesting(showStart && !launching)
        .accessibilityHidden(!showStart)
        .accessibilityLabel(Text(CheinCopy(
            zh: "\(title.zh)：\(name.zh)",
            en: "\(title.en): \(name.en)"
        ).text(lang)))
        .frame(maxWidth: .infinity)
        .onAppear {
            // `.ticketing-b-start.lit .shine`: one slow 1.1 s sweep, 120 ms after the page lands.
            guard !typeSize.isAccessibilitySize, !reduceMotion else { return }
            withAnimation(CheinMotion.push.speed(0.33).delay(0.12)) { lit = true }
        }
        .animation(CheinMotion.push, value: launching)
        .cheinHaptic(.medium, trigger: launchHaptic)
    }

    private func cardAccess(_ ticket: L13Ticket, offset: Int) -> String {
        if offset != 0 {
            return L13Copy.adjacentTicket(next: offset > 0, name: ticket.title.text(lang)).text(lang)
        }
        // A companion seat has no entry code: its name, as the approved card's label.
        if ticket.seat { return ticket.title.text(lang) }
        if ticket.locked {
            return CheinCopy(
                zh: "\(ticket.tag?.zh ?? "")，\(ticket.title.zh)",
                en: "\(ticket.tag?.en ?? ""), \(ticket.title.en)"
            ).text(lang)
        }
        if flipped {
            return CheinCopy(zh: "翻回正面，\(ticket.title.zh)", en: "Flip back to the front, \(ticket.title.en)").text(lang)
        }
        // QA-574 (a): the front is named by its ticket; what a tap does is the hint (`cardHint`).
        return ticket.title.text(lang)
    }

    /// The front's facts for VoiceOver: kind · place, then the validity line the card shows.
    private func cardValue(_ ticket: L13Ticket) -> String {
        let place: String = ticket.subtitle.text(lang)
        guard !ticket.locked, !ticket.seat else { return place }
        let line: String = ticket.completed ? L13Copy.cleared.text(lang) : (ticket.expiry?.text(lang) ?? "")
        if line.isEmpty { return place }
        return lang == .zh ? "\(place)，\(line)" : "\(place), \(line)"
    }

    /// What a tap on the front does: shows the entry code (a cleared ticket turns to its 通 stub).
    private func cardHint(_ ticket: L13Ticket) -> String {
        if ticket.locked || ticket.seat { return "" }
        if ticket.completed { return CheinCopy(zh: "翻到背面", en: "Turns the ticket over").text(lang) }
        return CheinCopy(zh: "显示入场码", en: "Shows the entry code").text(lang)
    }

    private func go(to next: Int, haptic: Bool = true) {
        guard next >= 0, next < tickets.count, next != index, !launching else { return }
        withAnimation(CheinMotion.push) {
            index = next
            flipped = false
            qr = "idle"
            bumpSeed = false
        }
        if haptic { session.pulse(.selection) }
    }

    private func flip() {
        guard !launching, let current else { return }
        // 同伴席位: the code belongs to the buyer's order; the seat's card does not turn.
        if current.seat { return }
        if current.locked {
            if current.tag?.zh == L13Copy.refunding.zh {
                session.toast(L13Copy.refundLocked, haptic: .warning)
            } else if let tag = current.tag, [L13Copy.refunded, L13Copy.focusMissing, L13Copy.cancelled, L13Copy.awaitingPayment].contains(tag) {
                session.toast(tag, haptic: .warning)
            } else {
                session.toast(L13Copy.lockedLater(current.tag?.text(lang) ?? ""), haptic: .warning)
            }
            return
        }
        withAnimation(CheinMotion.pop) { flipped.toggle() }
        if flipped, !current.completed {
            bumpSeed = false
            qr = "loading"
        } else if !flipped {
            qr = "idle"
        }
        session.pulse(.light)
    }

    private func regenerate() {
        bumpSeed = true
        qr = "loading"
        session.pulse(.light)
    }

    private func openOrder(_ ticket: L13Ticket) {
        guard !ticket.seat, !ticket.orderID.isEmpty else { return }
        session.orderID = ticket.orderID
        session.go(CheinLink.to("order-detail"))
    }

    private func openCode(_ ticket: L13Ticket) {
        guard !ticket.seat else { return }
        session.ticketID = ticket.id
        session.go(CheinLink.to("ticket-detail"), params: ["id": ticket.id])
    }

    private func start() {
        guard let current else { return }
        launchHaptic += 1
        if current.completed {
            // QA-384: 查看记录 opens the play of this registration, as 开始游戏 does, without the start animation.
            session.openPlay(current)
            return
        }
        guard !launching, preparing == nil else { return }
        #if os(iOS)
        if session.data != nil, prepareStory != nil {
            preparing = current.id
            return
        }
        #endif
        launching = true
    }

    @MainActor private func prepare(_ id: String) async {
        defer {
            if preparing == id { preparing = nil }
            if prepared == nil { ground = nil }
        }
        guard let ticket = current, ticket.id == id, let prepareStory else { return }
        let params = L13Session.playParams(ticket), side = flipped
        func stillHere() -> Bool {
            guard !Task.isCancelled, preparing == id, let current, current.id == id,
                  flipped == side, covers.isEmpty, !current.completed, showStart else { return false }
            return L13Session.playParams(current) == params
        }
        do {
            guard let story = try await prepareStory(params) else {
                if stillHere() { launching = true }
                return
            }
            guard stillHere(), story.valid() else { return }
            // 只在取数完成后淡出票。系统展示不再叠加推入或上滑动画。
            let fade = reduceMotion ? 0.0 : 0.18
            withAnimation(.easeOut(duration: fade)) { ground = story.ground }
            try await Task.sleep(for: .seconds(fade))
            guard stillHere(), story.valid() else { return }
            session.ticketID = id
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { prepared = L13PreparedStory(page: story.page) }
        } catch {
            if stillHere() { session.toast(L13Copy.refreshFailedRetry, haptic: .warning) }
        }
    }

    private func resolveCode() async {
        if let data = session.data {
            await resolveLiveCode(data)
            return
        }
        guard qr == "loading" else { return }
        let bump = bumpSeed
        try? await Task.sleep(nanoseconds: bump ? 700_000_000 : 650_000_000)
        guard !Task.isCancelled, qr == "loading" else { return }
        if bump { seed += 1 }
        qr = "ready"
    }

    /// Live: issue the entry code (`api/verify/dyncode/issue`); when it lapses the card asks to regenerate.
    private func resolveLiveCode(_ data: L13OrdersData) async {
        if qr == "ready", liveCode != nil {
            let seconds = max(liveCodeSeconds, 1)
            try? await Task.sleep(nanoseconds: UInt64(seconds) * 1_000_000_000)
            guard !Task.isCancelled, qr == "ready" else { return }
            liveCode = nil
            qr = "error"
            return
        }
        guard qr == "loading" else {
            if qr == "idle" { liveCode = nil }
            return
        }
        // A seat never asks for a code with its id.
        guard let current, !current.seat else {
            qr = "idle"
            return
        }
        let result = await data.entryCode(ticketID: current.id)
        guard !Task.isCancelled, qr == "loading" else { return }
        switch result {
        case .code(let value, let seconds):
            liveCode = value
            liveCodeSeconds = seconds
            qr = "ready"
        case .chooseSeat:
            liveCode = nil
            qr = "error"
            session.toast(L13LiveCopy.chooseSeat, haptic: .warning)
        case .needsSignIn:
            // Signed out under the wallet: the page's own signed-out block (登录后查看票夹).
            liveCode = nil
            qr = "idle"
            flipped = false
            live = "signed-out"
            session.pulse(.warning)
        case .alreadyUsed:
            liveCode = nil
            qr = "idle"
            flipped = false
            session.toast(L13ReadOnlyRules.alreadyCheckedIn, haptic: .warning)
        case .unreachable:
            // No connection: the server issues each code for 60 s, so no code is shown, not an old one either;
            // the card says 入场码需要联网 with 重试 in the place of the code.
            liveCode = nil
            qr = "offline"
            session.pulse(.error)
        case .failed(let message):
            liveCode = nil
            qr = "error"
            session.toast(CheinCopy(zh: message, en: message), haptic: .error)
        }
    }

    private func finishLaunch() async {
        guard launching else { return }
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        guard !Task.isCancelled, launching else { return }
        if let current { session.openPlay(current) }
        launching = false
    }
}

/// One 票夹 card (proto/integrated-1218 `ticketing-b/zzz-r2-1219f.js` `wCard`): the front is a 300 × 432 card with a
/// square perforated stamp, the notches at 287 pt, a dashed rule, kicker / 22 pt title / status dot, and a tilted 通 seal
/// once cleared; the back is the `c7.ticket` stub — kicker, title, expiry, dashed perforation, the entry code, and the
/// 订单 · 全屏 bar.
private struct L13TicketFace: View {
    let ticket: L13Ticket
    let flipped: Bool
    let qr: String
    let seed: Int
    /// Live: the server code to draw as a real QR; nil keeps the prototype art (samples).
    var liveCode: String? = nil
    let dragging: Bool
    let drag: CGFloat
    let onFlip: () -> Void
    let onRetry: () -> Void
    let onFull: () -> Void
    var onOrder: () -> Void = {}
    /// Live: the order's https cover (nil keeps the bundled picture).
    var coverURL: String? = nil
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 24, style: .continuous) }

    var body: some View {
        ZStack {
            if !typeSize.isAccessibilitySize || !flipped {
                front
                    .opacity(flipped ? 0 : 1)
                    .allowsHitTesting(!flipped)
                    .accessibilityHidden(flipped)
            }
            // A seat has no back (no code, no 订单 · 全屏): only its front is drawn.
            if !ticket.locked && !ticket.seat && (!typeSize.isAccessibilitySize || flipped) {
                back
                    .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
                    .opacity(flipped ? 1 : 0)
                    .allowsHitTesting(flipped)
                    .accessibilityHidden(!flipped)
            }
        }
        .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
        .animation(CheinMotion.pop, value: flipped)
    }

    /// `t.type`: the first part of the ticket line (城市定向 · 剩 30 天 → 城市定向).
    private var kicker: String {
        let line = ticket.subtitle.text(lang)
        return line.components(separatedBy: " · ").first ?? line
    }

    // MARK: front (.tb2-front)

    private var front: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperStamp(border: 7, hole: 3.2, pitch: 9) {
                cover
                    .aspectRatio(1, contentMode: .fit)
            }
            .grayscale(ticket.locked ? 1 : 0)
            .brightness(ticket.locked ? -0.3 : 0)
            VStack(alignment: .leading, spacing: 6) {
                Text(kicker)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: typeSize.isAccessibilitySize)
                Text(ticket.title.text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .fixedSize(horizontal: false, vertical: typeSize.isAccessibilitySize)
                statusDot
            }
            .padding(.top, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) {
                L13RuleLine()
                    .stroke(CheinPaper.line, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    .frame(height: 1.5)
            }
            .padding(.top, 16)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
        }
        .padding(.top, 18)
        .padding(.horizontal, 18)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinPaper.card, in: shape)
        .overlay(alignment: .topTrailing) {
            if ticket.completed {
                CheinPaperSeal("通", size: 52, angle: -9)
                    .shadow(color: .black.opacity(0.35), radius: 7, y: 6)
                    .padding(.top, typeSize.isAccessibilitySize ? 18 : 236)
                    .padding(.trailing, 24)
            }
        }
        .overlay { if !typeSize.isAccessibilitySize { notches } }
        .overlay { specular }
        .clipShape(shape)
        .shadow(color: .black.opacity(0.35), radius: 20, y: 18)
        .contentShape(shape)
    }

    /// `tkSub(t)`: locked → gold / orange word, cleared → jade 已通关, otherwise the live dot with the expiry.
    private var statusDot: some View {
        let (tint, word): (Color, String) = {
            if ticket.locked {
                let refunding = ticket.tag?.zh == L13Copy.refunding.zh
                return (refunding ? CheinColor.warning : CheinPaper.gold, ticket.tag?.text(lang) ?? "")
            }
            if ticket.completed { return (CheinPaper.jade, L13Copy.cleared.text(lang)) }
            return (CheinColor.success, ticket.expiry?.text(lang) ?? CheinCopy(zh: "可使用", en: "Ready").text(lang))
        }()
        // QA-574 (b): at the largest text the line wraps (it was cut to `03.26 10:4…`); the dot sits on its first line.
        return HStack(alignment: typeSize.isAccessibilitySize ? .top : .center, spacing: 6) {
            Circle().fill(tint).frame(width: 7, height: 7).accessibilityHidden(true)
                .padding(.top, typeSize.isAccessibilitySize ? 8 : 0)
            Text(word)
                .font(.chein(.footnote, weight: .medium))
                .foregroundStyle(CheinPaper.ink2)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// `.tb2-front::before / ::after`: 22 pt paper notches centred on 287 pt.
    private var notches: some View {
        HStack {
            Circle().fill(CheinPaper.ground).frame(width: 22, height: 22).offset(x: -11)
            Spacer()
            Circle().fill(CheinPaper.ground).frame(width: 22, height: 22).offset(x: 11)
        }
        .padding(.top, 287 - 11)
        .frame(maxHeight: .infinity, alignment: .top)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var cover: some View {
        if let path = L13Pictures.ticket(ticket.id) ?? (coverURL == nil ? nil : "home-bg.jpg") {
            Color.clear
                .overlay { L13CoverPicture(path: path, url: coverURL) }
                .background(CheinPaper.card)
                .clipped()
                .accessibilityHidden(true)
        } else {
            CheinPaper.card
                .overlay {
                    Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                        .font(.chein(.largeTitle, weight: .regular))
                        .foregroundStyle(CheinPaper.ink2)
                }
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var specular: some View {
        if dragging {
            LinearGradient(
                colors: [.clear, CheinPaper.ink.opacity(0.18), .clear],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: L13PresentMetrics.deckWidth * 0.46)
            .offset(x: drag * 0.35)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    // MARK: back (.tb2-back · c7.ticket)

    private var back: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onFlip) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(kicker.uppercased())
                        .font(.chein(.caption, weight: .semibold))
                        .tracking(0.4)
                        .foregroundStyle(CheinPaper.ink3)
                    Text(ticket.title.text(lang))
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinPaper.ink)
                        .multilineTextAlignment(.leading)
                    if let sub = ticket.completed ? L13Copy.cleared : ticket.expiry {
                        Text(sub.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinPaper.ink2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 22)
                .padding(.horizontal, 22)
                .padding(.bottom, 18)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(CheinCopy(zh: "翻回正面，\(ticket.title.zh)", en: "Flip back, \(ticket.title.en)").text(lang)))
            L13RuleLine()
                .stroke(CheinPaper.ink.opacity(0.14), style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                .frame(height: 2)
                .padding(.horizontal, 18)
                .accessibilityHidden(true)
            codeStub
                .frame(maxWidth: .infinity)
                .padding(.top, 18)
                .padding(.horizontal, 22)
                .padding(.bottom, 14)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            HStack {
                Button(CheinCopy(zh: "订单", en: "Order").text(lang), action: onOrder)
                    .buttonStyle(L13PaperLinkStyle())
                Spacer(minLength: 8)
                // 全屏 only with a code on the card (not while it loads or failed, ticket-wallet@qr-error).
                if L13TicketWalletView.offersFullScreen(completed: ticket.completed, qr: qr) {
                    Button(action: onFull) {
                        Label(CheinCopy(zh: "全屏", en: "Full screen").text(lang), systemImage: "qrcode")
                    }
                    .buttonStyle(L13PaperLinkStyle())
                    .accessibilityLabel(Text(L13Copy.showFull.text(lang)))
                }
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinPaper.card, in: shape)
        .clipShape(shape)
        .shadow(color: .black.opacity(0.35), radius: 20, y: 18)
    }

    /// `.tb2-stub` / `.tb2-sealstub`: the code (160 pt) with its caption, or the 通 seal once cleared.
    @ViewBuilder
    private var codeStub: some View {
        if ticket.completed {
            VStack(spacing: 10) {
                CheinPaperSeal("通", size: 84, angle: -8)
                Text(L13Copy.cleared.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .padding(.top, 6)
                Text(L13Copy.clearedNoCode.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
                    .multilineTextAlignment(.center)
            }
            .frame(minHeight: 206)
        } else {
            VStack(spacing: 10) {
                codeBox
                    .background(qr == "ready" ? CheinPaper.stampPaper : CheinPaper.raised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                if qr == "ready" {
                    Text(CheinCopy(zh: "出示给工作人员扫码", en: "Show this at the entrance").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                } else if qr == "loading" {
                    Text(L13Copy.generating.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                }
            }
            .frame(minHeight: 206)
        }
    }

    /// The code square. At AX sizes a failed code grows with its text, so 重新生成 is never cut by the clip.
    @ViewBuilder
    private var codeBox: some View {
        if typeSize.isAccessibilitySize && qr == "error" {
            codeContent
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: 176, maxWidth: .infinity, minHeight: 176)
        } else if typeSize.isAccessibilitySize && qr == "offline" {
            // 入场码需要联网 · 重试 grows with its text in the same way.
            codeContent
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: 176, maxWidth: .infinity, minHeight: 176)
        } else {
            codeContent
                .frame(width: 176, height: 176)
        }
    }

    private var codeContent: some View {
        ZStack {
            if qr == "loading" {
                ProgressView()
                    .tint(CheinPaper.ink2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if qr == "error" {
                Button(action: onRetry) {
                    VStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.chein(.title3))
                            .foregroundStyle(CheinColor.warning)
                        Text(CheinCopy(zh: "入场码没生成", en: "Code didn’t load").text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                        Text(L13Copy.regenerate.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 32)
                            .background(CheinPaper.fill, in: Capsule())
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L13PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "重新生成入场码", en: "Regenerate the entry code").text(lang)))
            } else if qr == "offline" {
                // Live without a connection (`L13EntryCode.unreachable`): no code, 重试 in its place.
                Button(action: onRetry) {
                    VStack(spacing: 8) {
                        Image(systemName: "wifi.slash")
                            .font(.chein(.title3))
                            .foregroundStyle(CheinPaper.ink2)
                            .accessibilityHidden(true)
                        Text(L13Copy.codeNeedsNetwork.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(L13StateCopy.tryAgain.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 32)
                            .background(CheinPaper.fill, in: Capsule())
                    }
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L13PressStyle())
                .accessibilityLabel(Text(L13Copy.codeNeedsNetwork.text(lang)))
                .accessibilityHint(Text(L13StateCopy.tryAgain.text(lang)))
            } else if qr == "ready" {
                Button(action: onFlip) {
                    Group {
                        if let liveCode {
                            L13LiveQR(text: liveCode)
                        } else {
                            L13QRCode(seed: ticket.id + "\(seed)")
                        }
                    }
                    .padding(8)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(L13Copy.entryCode.text(lang)))
                .accessibilityHint(Text(CheinCopy(zh: "翻回正面", en: "Flips back").text(lang)))
            } else {
                Button(action: onFlip) { Color.clear.contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// `.tb2-link`: accent 15/500 text link with an optional leading symbol.
private struct L13PaperLinkStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.chein(.subhead, weight: .medium))
            .foregroundStyle(CheinPaper.accent)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// A horizontal hairline path, stroked dashed for the ticket rules.
private struct L13RuleLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

struct L13TicketDetailView: View {
    let state: String
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase
    @State private var live: String
    @State private var bright = true
    @State private var land: Bool
    @State private var seed = 0
    @State private var left = 30
    /// The code's lifetime, for the `.tb2-cdbar` progress (30 s samples, the server's seconds live).
    @State private var total = 30
    @State private var retrying = false
    @State private var brightTold: Date?
    @State private var brightnessHint: CheinCopy?
    /// The screen brightness before 提亮 raised it; restored when the code goes or the page leaves.
    @State private var savedBrightness: CGFloat?
    @State private var covers: [L13Cover] = []
    /// Live: the server-issued entry code (memory only); nil while issuing.
    @State private var liveCode: String?
    @State private var issuing = false
    /// Live: the last issue found no connection; the error block says 入场码需要联网 with 重试 (no old code).
    @State private var noNetwork = false

    let ticket: L13Ticket

    init(state: String, ticket: L13Ticket) {
        self.state = state
        self.ticket = ticket
        _live = State(initialValue: state)
        _land = State(initialValue: state == "landscape")
    }

    /// The sample `offline` picture (cached content, 离线码). Live has no offline code: codes are issued by the server
    /// and kept in memory, so without a network the page shows its error block with 重试 (ui-3, 12-24).
    private var offline: Bool { Self.showsOffline(live, hasData: session.data != nil) }

    static func showsOffline(_ live: String, hasData: Bool) -> Bool {
        !hasData && live == "offline"
    }

    /// This ticket's order. QA-384: live, nil until it is read (`readOrder`), never a sample or another order; its
    /// facts are left out until then.
    private var order: L13Order? { session.order(id: ticket.orderID) }
    var body: some View {
        Group {
            switch live {
            case "loading":
                loading
            case "used":
                used
            case "expired":
                expired
            case "void":
                voided
            case "signed-out":
                L13StatusBlock(title: L13Copy.ticketSignedOutTitle, detail: L13Copy.ticketSignedOutDetail, symbol: "person", actionTitle: L13Copy.logIn) {
                    session.go(CheinLink.to("login"))
                }
            case "normal", "error", "offline", "landscape":
                present
            default:
                present
            }
        }
        .background(CheinPaper.ground.ignoresSafeArea())
        .modifier(L13Chrome(title: L13Copy.entryCode, trailing: nil, inline: true))
        .modifier(L13EdgeBack(blocked: !covers.isEmpty))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    let refundOrderID = live == "normal" ? ticket.orderID : nil
                    covers.append(L13Cover(body: .ticketMenu(refundOrderID: refundOrderID)))
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.chein(.body, weight: .semibold))
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L13PressStyle())
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityLabel(Text(L13Copy.more.text(lang)))
                .cheinMenuSource()
            }
        }
        .overlay { L13CoverHost(stack: $covers) }
        .onAppear {
            syncBrightness()
            announceBright()
        }
        .onChange(of: live) { _, _ in
            syncBrightness()
            announceBright()
        }
        .onChange(of: bright) { _, _ in syncBrightness() }
        // An app's brightness stays until the phone locks: give it back when the scene leaves `.active` (Home Screen,
        // app switcher), raise it again on return while the code still shows.
        .onChange(of: scenePhase) { _, _ in syncBrightness() }
        .onDisappear(perform: restoreBrightness)
        .task(id: live) { await tick() }
        .task { await issueLive() }
        .task { await readOrder() }
    }

    /// Live pull-to-refresh: a new code (no success toast on a pull), then this ticket's order
    /// facts read again. The shown code stays until the new one arrives (`pullCode`); a failed facts read keeps
    /// the facts shown and says 刷新失败 once.
    private func pullRefresh() async {
        guard let data = session.data else { return }
        let told: Bool = await pullCode(data)
        guard !Task.isCancelled else { return }
        guard !ticket.orderID.isEmpty else { return }
        let facts: String = await session.l13LoadOrder(data, id: ticket.orderID)
        guard !Task.isCancelled else { return }
        if facts == "error", !told {
            session.toast(L13Copy.refreshFailedRetry, haptic: .error)
        }
    }

    /// Live: the wallet read has no order facts (number, time, 票种); read this ticket's own order once.
    private func readOrder() async {
        guard let data = session.data, order == nil, !ticket.orderID.isEmpty else { return }
        _ = await session.l13LoadOrder(data, id: ticket.orderID)
    }

    private var loading: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(CheinPaper.card)
            .frame(width: L13PresentMetrics.cardWidth, height: L13PresentMetrics.ticketLoadHeight)
            .l13Shimmer(radius: CheinRadius.l)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .accessibilityLabel(Text(L13Copy.entryCode.text(lang)))
    }

    /// `.tb2-td` (zzz-r2-1219f.js ticket-detail): the tilted 60 % stamp overlapping the ticket by 38 pt, the
    /// `c7.ticket` (kicker · 主办, title, when, 票种 / 有效期, dashed perforation, 208 pt code), the 60 s countdown
    /// with its bar, then the 订单 row. Brightness / landscape tools stay under it.
    private var present: some View {
        ScrollView {
            VStack(spacing: 0) {
                if offline {
                    L13ErrBanner(copy: L13Copy.offlineBanner)
                        .padding(.bottom, CheinRadius.s)
                }
                // Rotated accessibility text would extend beyond both sides of the display.
                let rotateCard = land && typeSize <= .large
                card
                    .rotationEffect(.degrees(rotateCard ? 90 : 0))
                    .scaleEffect(rotateCard ? 0.8 : 1)
                    .padding(.vertical, rotateCard ? L13PresentMetrics.landMargin : 0)
                    .animation(CheinMotion.push, value: land)
                    .padding(.top, 4)
                countdown
                    .padding(.top, 14)
                orderRow
                    .padding(.top, 16)
                if session.data == nil {
                    Button {
                        live = "used"
                        session.pulse(.light)
                    } label: {
                        Text(CheinCopy(zh: "模拟：工作人员扫码核销", en: "Simulate: staff scans and redeems").text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinPaper.ink3)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .fontDesign(.monospaced)
                            .padding(.horizontal, CheinRadius.s)
                            .padding(.vertical, CheinRadius.s / 2)
                            .overlay {
                                CheinRadius.continuous(CheinRadius.xs)
                                    .stroke(CheinPaper.ink.opacity(0.25), style: StrokeStyle(lineWidth: 0.5, dash: [2, 2]))
                            }
                            .frame(minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L13PressStyle())
                    .padding(.top, 8)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, L13PresentMetrics.landMargin)
        }
        .refreshable { await pullRefresh() }
    }

    /// `kicker: type · org`.
    private var kicker: String {
        let type = ticket.subtitle.text(lang).components(separatedBy: " · ").first ?? ""
        let shownMode = order?.mode.text(lang) ?? ""
        let mode = shownMode.isEmpty ? type : shownMode
        let org = order?.org.text(lang) ?? ""
        return org.isEmpty ? mode : "\(mode) · \(org)"
    }

    private var card: some View {
        VStack(spacing: 0) {
            CheinPaperStamp(border: 9, hole: 3.6, pitch: 10) {
                L13CoverPicture(path: L13Pictures.walletBackdrop(ticket.id), url: order?.coverURL)
                    .aspectRatio(16 / 10, contentMode: .fit)
            }
            .containerRelativeFrame(.horizontal) { width, _ in width * 0.6 * 0.9 }
            .rotationEffect(.degrees(-2))
            .zIndex(1)
            .padding(.bottom, -38)
            ticketCard
        }
        .frame(maxWidth: .infinity)
    }

    /// `.c7-tk`: card ground, 22 pt corners, 12 pt notches on the perforation.
    private var ticketCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text(kicker.uppercased())
                    .font(.chein(.caption, weight: .semibold))
                    .tracking(0.4)
                    .foregroundStyle(CheinPaper.ink3)
                Text(ticket.title.text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                    .accessibilityAddTraits(.isHeader)
                if let order, !order.timeLine.zh.isEmpty {
                    // English in the L13 form (`Mar 26, 10:48 – 12:00`, as order-detail); Chinese as approved.
                    Text(lang == .en ? L13PageDate.text(order.timeLine.en, lang: .en) : order.timeLine.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if typeSize.isAccessibilitySize {
                    // At the largest text the two facts stack instead of squeezing side by side.
                    VStack(alignment: .leading, spacing: 14) {
                        if let ticketLine = order?.ticketTypeLine(lang) {
                            ticketFact(L13Copy.ticketType, ticketLine)
                        }
                        ticketFact(L13Copy.validUntil, (ticket.expiry ?? L13Copy.dash).text(lang))
                    }
                    .padding(.top, 12)
                } else {
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 14) {
                        GridRow {
                            if let ticketLine = order?.ticketTypeLine(lang) {
                                ticketFact(L13Copy.ticketType, ticketLine)
                            }
                            ticketFact(L13Copy.validUntil, (ticket.expiry ?? L13Copy.dash).text(lang))
                        }
                    }
                    .padding(.top, 12)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 30 + 24)
            .padding(.horizontal, 22)
            .padding(.bottom, 18)
            L13Dash(color: CheinPaper.ink.opacity(0.14))
                .padding(.horizontal, 18)
                .overlay {
                    HStack {
                        Circle().fill(CheinPaper.ground).frame(width: 24, height: 24).offset(x: -12)
                        Spacer()
                        Circle().fill(CheinPaper.ground).frame(width: 24, height: 24).offset(x: 12)
                    }
                    .accessibilityHidden(true)
                }
            VStack(spacing: 10) {
                qrBlock
                if live != "error" {
                    Text(CheinCopy(zh: "出示给工作人员扫码", en: "Show this at the entrance").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 250)
            .padding(.top, 18)
            .padding(.horizontal, 22)
            .padding(.bottom, 22)
        }
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .brightness(bright ? 0.04 : 0)
        .animation(CheinMotion.push, value: bright)
    }

    private func ticketFact(_ label: CheinCopy, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinPaper.ink3)
            Text(value)
                .font(.callout.weight(.semibold))
                .foregroundStyle(CheinPaper.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var qrBlock: some View {
        if live == "error" && typeSize.isAccessibilitySize {
            retryPrompt
        } else {
            squareCode
        }
    }

    /// `c7.qr(…, { size: 208 })` on the white code plate.
    private var squareCode: some View {
        ZStack {
            if live == "error" {
                L13QRCode(seed: "error", dimmed: true)
                    .padding(12)
                    .blur(radius: CheinRadius.s / 2)
                    .accessibilityHidden(true)
                retryPrompt
            } else {
                Button(action: refresh) {
                    Group {
                        if let liveCode {
                            L13LiveQR(text: liveCode)
                        } else if session.data != nil {
                            L13QRCode(seed: "error", dimmed: true)
                                .blur(radius: CheinRadius.s / 2)
                        } else {
                            L13QRCode(seed: ticket.id + "\(seed)")
                        }
                    }
                    .padding(12)
                    .rotationEffect(.degrees(land && typeSize > .large ? 90 : 0))
                    .overlay { if !offline { L13ScanBand() } }
                }
                .buttonStyle(L13PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "入场码，轻点刷新", en: "Entry code, tap to refresh").text(lang)))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 236)
        .background(CheinPaper.stampPaper, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var retryPrompt: some View {
        VStack(spacing: CheinRadius.xs) {
            Text((noNetwork ? L13Copy.codeNeedsNetwork : L13Copy.codeFailed).text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.onPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: retry) {
                Text((retrying ? L13Copy.generating : (noNetwork ? L13StateCopy.tryAgain : L13Copy.tapRetry)).text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinPaper.ground, in: Capsule())
            }
            .buttonStyle(L13PressStyle())
        }
        .padding(CheinSpace.side)
    }

    /// `.tb2-cd`: `N 秒后自动刷新` (13 pt ink2) over the 120 × 4 accent bar.
    private var countdown: some View {
        VStack(spacing: 8) {
            Group {
                if offline {
                    Text(L13Copy.offlineCode.text(lang))
                } else if live == "error" {
                    // Without a connection the code plate already says 入场码需要联网; no second line.
                    if !noNetwork { Text(L13Copy.codeMissing.text(lang)) }
                } else {
                    let seconds = Self.paddedSeconds(left, total: total)
                    Text(CheinCopy(zh: "\(seconds) 秒后自动刷新", en: "Refreshes in \(seconds) s").text(lang))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                }
            }
            .font(.chein(.footnote))
            .foregroundStyle(CheinPaper.ink2)
            .multilineTextAlignment(.center)
            if live != "error" && !offline {
                Capsule()
                    .fill(CheinPaper.fill)
                    .frame(width: 120, height: 4)
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(CheinPaper.accent)
                            .frame(width: 120 * CGFloat(max(0, min(left, total))) / CGFloat(max(total, 1)), height: 4)
                            .animation(.linear(duration: 1), value: left)
                    }
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// The countdown's seconds padded with figure spaces to the width of `total`, so 10 → 9 does not move the line
    /// (with monospaced digits a figure space is one digit wide).
    static func paddedSeconds(_ left: Int, total: Int) -> String {
        let value = String(max(0, left))
        let width = String(max(total, left, 0)).count
        return String(repeating: "\u{2007}", count: max(0, width - value.count)) + value
    }

    /// `R.list([{ icon: 'doc', title: 订单, sub: order no }])` — long-press copies the number.
    private var orderRow: some View {
        CheinPlayGroup {
            Button {
                session.orderID = ticket.orderID
                session.go(CheinLink.to("order-detail"))
            } label: {
                CheinPaperRowLabel(lead: .icon("doc.text"), title: CheinCopy(zh: "订单", en: "Order").text(lang), subtitle: order?.number)
            }
            .buttonStyle(CheinPaperRowStyle())
            .contextMenu {
                if let number = order?.number {
                    Button {
                        session.copyOutcome(number, CheinCopy(zh: "已复制", en: "Copied"))
                    } label: {
                        Label(L13Copy.copyOrder.text(lang), systemImage: "doc.on.doc")
                    }
                }
            }
        }
    }

    private var shortNumber: String {
        let number = order?.number ?? ""
        guard number.count > 10 else { return number }
        return "\(number.prefix(6))…\(number.suffix(4))"
    }

    /// The used ticket's line: title · 票种 × n (samples also the entry); live without its order only the title.
    private var usedLine: CheinCopy {
        guard let order else { return ticket.title }
        if session.data != nil {
            return CheinCopy(zh: "\(ticket.title.zh) · \(order.ticket.zh) × \(order.qty)", en: "\(ticket.title.en) · \(order.ticket.en) × \(order.qty)")
        }
        return CheinCopy(
            zh: "\(L13Copy.redeemedEntry.zh)\n\(ticket.title.zh) · \(order.ticket.zh) × \(order.qty)",
            en: "\(L13Copy.redeemedEntry.en)\n\(ticket.title.en) · \(order.ticket.en) × \(order.qty)"
        )
    }

    private var used: some View {
        ScrollView {
            VStack(spacing: CheinRadius.xs) {
                L13ResultRing(symbol: "checkmark", tint: CheinColor.success, fill: CheinColor.success.opacity(0.18))
                L13Text(copy: L13Copy.redeemed, style: .title2, weight: .bold, alignment: .center)
                L13Text(
                    // Live: the ticket read has no entry time or gate.
                    copy: usedLine,
                    style: .subhead,
                    color: CheinColor.textSecondary,
                    alignment: .center
                )
                .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : L13PresentMetrics.resultLineWidth)
                .padding(.bottom, CheinSpace.sectionTop - CheinRadius.xs)
                // Live only with a play entry; without one the page keeps 返回票夹 alone.
                if session.opensRecord(ticket) {
                    CheinButton(L13Copy.startGame.text(lang), haptic: .medium) {
                        session.openPlay(ticket)
                    }
                    .padding(.bottom, CheinRadius.s - CheinRadius.xs)
                }
                CheinButton(L13Copy.backTickets.text(lang), kind: .secondary, haptic: .selection) {
                    session.back()
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
            .padding(.bottom, CheinSpace.side)
        }
    }

    private var expired: some View {
        ScrollView {
            VStack(spacing: CheinRadius.xs) {
                L13ResultRing(symbol: "clock", tint: CheinColor.textSecondary, fill: CheinColor.surface)
                L13Text(copy: L13Copy.expiredTicket, style: .title2, weight: .bold, alignment: .center)
                L13Text(copy: L13Copy.expiredTicketDetail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : L13PresentMetrics.resultLineWidth)
                    .padding(.bottom, CheinSpace.sectionTop - CheinRadius.xs)
                CheinButton(L13Copy.otherSessions.text(lang), haptic: .light) {
                    session.go(CheinLink.to("activity-list"))
                }
                .padding(.bottom, CheinRadius.s - CheinRadius.xs)
                CheinButton(L13Copy.viewOrder.text(lang), kind: .secondary, haptic: .light) {
                    session.orderID = ticket.orderID
                    session.go(CheinLink.to("order-detail"))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
            .padding(.bottom, CheinSpace.side)
        }
    }

    /// The order was refunded or cancelled after the ticket was saved; one forward action to the order.
    private var voided: some View {
        ScrollView {
            VStack(spacing: CheinRadius.xs) {
                L13ResultRing(symbol: "xmark", tint: CheinColor.textSecondary, fill: CheinColor.surface)
                L13Text(copy: L13Copy.voidTicket, style: .title2, weight: .bold, alignment: .center)
                L13Text(copy: L13Copy.voidTicketDetail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : L13PresentMetrics.resultLineWidth)
                    .padding(.bottom, CheinSpace.sectionTop - CheinRadius.xs)
                CheinButton(L13Copy.viewOrder.text(lang), haptic: .light) {
                    session.orderID = ticket.orderID
                    session.go(CheinLink.to("order-detail"))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
            .padding(.bottom, CheinSpace.side)
        }
    }

    private func toggleBright() {
        bright.toggle()
        brightnessHint = bright ? L13Copy.maxBright : L13Copy.brightRestored
        session.pulse(.light)
    }

    private func toggleLand() {
        land.toggle()
        session.pulse(.selection)
    }

    private func openWallet() {
        covers.append(L13Cover(body: .wallet))
        session.pulse(.light)
    }

    private func refresh() {
        if session.data != nil {
            Task { await issueLive(announce: true) }
            return
        }
        seed += 1
        left = 30
        session.toast(L13Copy.codeRefreshed, haptic: .light)
    }

    /// Live: issue this ticket's entry code (`api/verify/dyncode/issue`); the countdown is the server's lifetime.
    private func issueLive(announce: Bool = false) async {
        // A companion seat never asks for a code with its id.
        guard let data = session.data, !issuing, !ticket.seat else { return }
        issuing = true
        defer { issuing = false }
        liveCode = nil
        let result = await data.entryCode(ticketID: ticket.id)
        // LATE L13-1: leaving the page during the read says nothing and changes nothing (no toast on the wallet).
        guard !Task.isCancelled else { return }
        switch result {
        case .code(let value, let seconds):
            liveCode = value
            noNetwork = false
            left = max(seconds, 1)
            total = left
            if live == "error" { live = "normal" }
            if announce { session.toast(L13Copy.codeRefreshed, haptic: .light) }
        case .chooseSeat:
            live = "error"
            session.toast(L13LiveCopy.chooseSeat, haptic: .warning)
        case .needsSignIn:
            // The prototype's signed-out block (入场码暂不可出示 · 登录购票的账号后出示入场码).
            live = "signed-out"
            session.pulse(.warning)
        case .alreadyUsed:
            live = "used"
            session.pulse(.warning)
        case .unreachable:
            // The server issues each code for 60 s: without a connection no code shows, not an old one either.
            noNetwork = true
            live = "error"
            session.pulse(.error)
        case .failed(let message):
            noNetwork = false
            live = "error"
            session.toast(CheinCopy(zh: message, en: message), haptic: .error)
        }
    }

    /// Pull to refresh: asks for a new code while the shown one stays, with its countdown, until the new one has
    /// arrived. Without an answer (connection) the shown code stays while time is left on it, and the page says
    /// 刷新失败，请重试. The code goes only when its time has run out or the server refuses the ticket (used,
    /// signed out, or a reason it states, which is shown as it is). Returns whether the player was told something.
    private func pullCode(_ data: L13OrdersData) async -> Bool {
        // A companion seat never asks for a code with its id.
        guard !issuing, !ticket.seat else { return false }
        issuing = true
        defer { issuing = false }
        // When the shown code runs out (the countdown can be reset while this read waits).
        let validUntil = Date().addingTimeInterval(TimeInterval(max(left, 0)))
        let result = await data.entryCode(ticketID: ticket.id)
        // Leaving the page during the read says nothing and changes nothing.
        guard !Task.isCancelled else { return true }
        switch result {
        case .code(let value, let seconds):
            liveCode = value
            noNetwork = false
            left = max(seconds, 1)
            total = left
            if live == "error" { live = "normal" }
            return false
        case .unreachable:
            if liveCode == nil || Date() >= validUntil {
                liveCode = nil
                noNetwork = true
                live = "error"
            }
            session.toast(L13Copy.refreshFailedRetry, haptic: .error)
            return true
        case .chooseSeat:
            liveCode = nil
            live = "error"
            session.toast(L13LiveCopy.chooseSeat, haptic: .warning)
            return true
        case .needsSignIn:
            liveCode = nil
            live = "signed-out"
            session.pulse(.warning)
            return true
        case .alreadyUsed:
            liveCode = nil
            live = "used"
            session.pulse(.warning)
            return true
        case .failed(let message):
            liveCode = nil
            live = "error"
            session.toast(CheinCopy(zh: message, en: message), haptic: .error)
            return true
        }
    }

    private func retry() {
        guard !retrying else { return }
        retrying = true
        session.pulse(.light)
        if session.data != nil {
            Task {
                await issueLive()
                retrying = false
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            retrying = false
            seed += 1
            left = 30
            live = "normal"
        }
    }

    /// 已调至最高亮度，离开后恢复 is true: while 提亮 is on and a code is shown, the screen runs at full brightness;
    /// otherwise, and when the page leaves, the player's own brightness comes back.
    static func raisesBrightness(bright: Bool, live: String, active: Bool = true) -> Bool {
        active && bright && ["normal", "landscape", "offline"].contains(live)
    }

    private func syncBrightness() {
        if Self.raisesBrightness(bright: bright, live: live, active: scenePhase == .active) {
            brighten()
        } else {
            restoreBrightness()
        }
    }

    #if canImport(UIKit)
    /// The screen of the active window scene (as `official-detail` brightens its check-in code).
    private var screen: UIScreen? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return (scenes.first { $0.activationState == .foregroundActive } ?? scenes.first)?.screen
    }
    #endif

    /// Saves the player's own brightness once, before raising it; never the raised value (a second call while
    /// raised keeps the first saved value).
    private func brighten() {
        #if canImport(UIKit)
        guard savedBrightness == nil, let screen else { return }
        savedBrightness = screen.brightness
        screen.brightness = 1
        #endif
    }

    private func restoreBrightness() {
        #if canImport(UIKit)
        if let savedBrightness, let screen { screen.brightness = savedBrightness }
        savedBrightness = nil
        #endif
    }

    private func announceBright() {
        guard live == "normal", bright else { return }
        if let brightTold, Date().timeIntervalSince(brightTold) < 8 { return }
        brightTold = Date()
        brightnessHint = L13Copy.maxBright
        session.pulse(.light)
    }

    private func tick() async {
        guard live == "normal" || live == "landscape" || live == "offline" else { return }
        let spoken = !offline
        var silent = 0
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled else { return }
            if spoken {
                left -= 1
                if left <= 0 {
                    if session.data != nil {
                        // Live: the code lapsed; issue a fresh one (the old one is dead server-side).
                        left = 30
                        await issueLive()
                        continue
                    }
                    left = 30
                    seed += 1
                }
            } else {
                silent += 1
                if silent >= 30 {
                    silent = 0
                    seed += 1
                }
            }
        }
    }
}

struct L13PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L13Cover: Identifiable {
    let id = UUID()
    var body: Body

    enum Body {
        case walletMenu
        case ticketMenu(refundOrderID: String?)
        case couponMenu
        case seats
        case invite
        case claim
        case wallet
        case service
        case couponRules
        case couponInfo
        case map(CheinCopy)
        case refund
    }

    var menu: Bool {
        switch body {
        case .walletMenu, .ticketMenu, .couponMenu, .map: true
        default: false
        }
    }

    var dialog: Bool {
        switch body {
        case .refund: true
        default: false
        }
    }
}

private struct L13PanelKey: PreferenceKey {
    static var defaultValue: CGFloat = 1
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// The system swipe pops a pushed page; while one of its covers is up the swipe is off, so it cannot pop the page under it.
struct L13EdgeBack: ViewModifier {
    var blocked: Bool

    func body(content: Content) -> some View {
        content.cheinSystemSwipeBack(blocked ? false : nil)
    }
}

struct L13CoverHost: View {
    @Binding var stack: [L13Cover]
    var depth = 0
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if depth < stack.count {
            let cover = stack[depth]
            Group {
                if cover.dialog {
                    dialog(cover)
                    next
                } else if cover.menu {
                    CheinActionsHost(
                        cover.body.isMap ? title(cover).text(lang) : nil,
                        actions: menuItems(cover).map { row in
                            CheinPopupAction(row.title.text(lang)) {
                                close(from: cover.id)
                                // QA-575: a sheet the row opens (联系客服, 使用说明) waits until this menu has closed.
                                Task { @MainActor in
                                    await CheinSystemPopupGate.closed()
                                    row.run()
                                }
                            }
                        },
                        cancel: L13Copy.cancel.text(lang),
                        onClose: { close(from: cover.id) }
                    )
                    next
                } else {
                    CheinSheetHost(kind: .medium, onClose: { close(from: cover.id) }) {
                        // UI-STANDARD §4.2: system bar, Close in `.cancellationAction` (leading), title inline.
                        CheinNavigationRoot {
                            ScrollView { body(cover).padding(CheinSpace.side) }
                                .navigationTitle(title(cover).text(lang))
                                .navigationBarTitleDisplayMode(.inline)
                                .toolbar {
                                    ToolbarItem(placement: .cancellationAction) {
                                        Button(L13Copy.close.text(lang)) { closeTop() }
                                            .foregroundStyle(CheinColor.textPrimary)
                                    }
                                }
                                .background(CheinColor.sheet)
                        }
                        // A system sheet is a new presentation: it owns its bar (CheinLaneStack rule QA-015).
                        .cheinOwnsNavigation()
                        .overlay { next }
                        .environmentObject(session)
                    }
                }
            }
            .id(cover.id)
        }
    }

    private var next: some View {
        L13CoverHost(stack: $stack, depth: depth + 1)
    }

    private func close(from id: UUID) {
        guard let index = stack.firstIndex(where: { $0.id == id }) else { return }
        stack.removeSubrange(index...)
    }

    private func menuItems(_ cover: L13Cover) -> [L13CoverItem] {
        switch cover.body {
        case .walletMenu:
            [
                item(L13Copy.orders) { session.go(CheinLink.to("order-list")) },
                item(L13Copy.coupons) { session.go(CheinLink.to("coupon-wallet")) }
            ] + (session.invoicesOpen ? [item(L13Copy.invoices) { session.go(CheinLink.to("invoice-list")) }] : []) + [
                item(L13Copy.refreshWallet) { session.refreshWalletFromMenu() }
            ]
        case .ticketMenu:
            // O8: the ticket wallet only reads; a refund is asked for from the order (申请退款), not here.
            L13ReadOnlyRules.ticketMenu.map { (kind) -> L13CoverItem in
                switch kind {
                case .viewOrder:
                    item(L13Copy.viewOrder) {
                        guard let ticket = session.currentTicket, !ticket.seat else { return }
                        session.orderID = ticket.orderID
                        session.go(CheinLink.to("order-detail"))
                    }
                case .contactSupport:
                    item(L13Copy.contact, closes: false) { stack.append(L13Cover(body: .service)) }
                }
            }
        case .couponMenu:
            [
                item(L13Copy.couponPrefs) { session.go(CheinLink.to("settings")) },
                item(L13Copy.couponHelp, closes: false) { stack.append(L13Cover(body: .couponRules)) }
            ]
        case .map(let address):
            [
                item(L13Copy.appleMaps) { session.openInMaps(address.text(lang), amap: false) },
                item(L13Copy.amap) { session.openInMaps(address.text(lang), amap: true) }
            ] + copyAddressItems(address.text(lang))
        default:
            []
        }
    }

    @ViewBuilder
    private func body(_ cover: L13Cover) -> some View {
        switch cover.body {
        case .seats:
            seats
        case .invite:
            invite
        case .claim:
            claim
        case .wallet:
            L13WalletPass()
        case .service:
            service
        case .couponRules:
            rules
        case .couponInfo:
            info
        case .walletMenu, .ticketMenu, .couponMenu, .map, .refund:
            EmptyView()
        }
    }

    private var seats: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            seatLine(L13Pictures.linAvatar, L13Copy.linGift, L13Copy.linEvent, action: L13Copy.claim) {
                stack.append(L13Cover(body: .claim))
            }
            HStack(spacing: CheinSpace.side) {
                L13Avatar(path: L13Pictures.ayouAvatar)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L13Text(copy: L13Copy.ayouGift, style: .body, weight: .semibold)
                    L13Text(copy: L13Copy.ayouEvent, style: .footnote, color: CheinColor.textSecondary)
                }
                Spacer(minLength: CheinSpace.side)
                L13Text(copy: L13Copy.claimed, style: .footnote, color: CheinColor.success)
            }
            CheinButton(L13Copy.inviteFriends.text(lang), kind: .secondary, haptic: .light) {
                stack.append(L13Cover(body: .invite))
            }
        }
    }

    private var invite: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L13Text(copy: L13Copy.inviteBlurb, style: .subhead, color: CheinColor.textSecondary)
            // The sample friends receive nothing, so the list (and its 已发送给) stays in previews only.
            if CheinData.samplesAllowed {
                ForEach([
                    (L13Copy.ayou, L13Copy.walksOften),
                    (L13Copy.laoZhou, L13Copy.clubMember),
                    (L13Copy.kiki, L13Copy.mutuals)
                ], id: \.0.zh) { person in
                    Button {
                        session.toast(L13Copy.sentTo(person.0.text(lang)), haptic: .success)
                    } label: {
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L13Text(copy: person.0, style: .body, weight: .semibold)
                            L13Text(copy: person.1, style: .footnote, color: CheinColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    }
                    .buttonStyle(L13PressStyle())
                }
            }
            // The copied value is a page id, not an invite link, so the button stays in previews only.
            if CheinData.samplesAllowed {
                CheinButton(L13Copy.copyInvite.text(lang), haptic: .light) {
                    session.copyOutcome(CheinLink.to("ticket-wallet"), L13Copy.inviteCopied)
                }
            }
        }
    }

    private var claim: some View {
        VStack(spacing: CheinSpace.side) {
            L13Avatar(path: L13Pictures.linAvatar, size: 64)
            L13Text(copy: L13Copy.linGift, style: .title3, weight: .bold, alignment: .center)
            L13Text(copy: L13Copy.linEvent, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            CheinButton(L13Copy.claimSeatButton.text(lang), haptic: .light) {
                session.toast(L13Copy.claimedTicket, haptic: .success)
            }
            CheinButton(L13Copy.decline.text(lang), kind: .secondary, haptic: .selection) {
                session.toast(L13Copy.declined, haptic: .selection)
            }
        }
    }

    private var service: some View {
        VStack(spacing: 0) {
            ForEach(L13Support.rows) { item in
                switch item {
                case .chat:
                    serviceRow(L13Copy.liveSupport, L13Copy.liveSupportHours, "bubble.left") {
                        closeTop()
                        session.go(CheinLink.to("channel-chat"), params: ["name": L13Copy.cheinSupport.zh])
                    }
                case .phone:
                    serviceRow(L13Copy.phoneSupport, L13Copy.phoneNumber, "phone") {
                        closeTop()
                        CheinSupportLine.call { session.copyOutcome(CheinSupportLine.digits, L13Copy.callUnavailable) }
                    }
                case .email(let address):
                    serviceRow(L13Copy.emailSupport, CheinCopy(zh: address, en: address), "envelope") {
                        closeTop()
                        CheinSupportMail.open(address)
                    }
                case .complaint:
                    serviceRow(L13Copy.complaint, L13Copy.complaintDetail, "square.and.pencil") {
                        closeTop()
                        session.go(CheinLink.to("complaint"))
                    }
                }
            }
        }
    }

    private var rules: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L13Text(copy: L13Copy.helpShow, style: .subhead, color: CheinColor.textSecondary)
            L13Text(copy: L13Copy.helpRefresh, style: .subhead, color: CheinColor.textSecondary)
            L13Text(copy: L13Copy.helpKeep, style: .subhead, color: CheinColor.textSecondary)
            CheinButton(L13Copy.gotIt.text(lang), haptic: .light) { closeTop() }
        }
    }

    private var info: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            // QA-384: only the coupon the page shows; live without it the facts are left out.
            if let coupon = session.currentCoupon {
                L13KVRow(label: L13Copy.stores.text(lang), value: coupon.merchant.text(lang))
                L13KVRow(label: L13Copy.terms.text(lang), value: coupon.detail.text(lang))
                L13KVRow(label: L13Copy.validUntil.text(lang), value: L13ReadOnlyRules.validityValue(coupon.date).text(lang))
                CheinButton(L13Copy.navigateStore.text(lang), kind: .secondary, haptic: .light) {
                    stack.append(L13Cover(body: .map(coupon.shop ?? coupon.merchant)))
                }
                .cheinMenuSource()
            }
            CheinButton(L13Copy.gotIt.text(lang), haptic: .light) { closeTop() }
        }
    }

    private func dialog(_ cover: L13Cover) -> some View {
        CheinAlertHost(
            L13Copy.refundAsk.text(lang),
            message: L13Copy.refundAskDetail.text(lang),
            actions: [
                CheinPopupAction(L13Copy.requestTicketRefund.text(lang)) {
                    stack.removeAll()
                    guard let ticket = session.currentTicket, !ticket.seat else { return }
                    session.orderID = ticket.orderID
                    session.go(CheinLink.to("refund"))
                }
            ],
            cancel: L13Copy.notNow.text(lang),
            onClose: { close(from: cover.id) }
        )
    }

    private func title(_ cover: L13Cover) -> CheinCopy {
        switch cover.body {
        case .walletMenu, .ticketMenu, .couponMenu: L13Copy.more
        case .seats: L13Copy.companionSeats
        case .invite: L13Copy.inviteFriends
        case .claim: L13Copy.claimSeat
        case .wallet: L13Copy.addWalletTitle
        case .service: L13Copy.contact
        case .couponRules: L13Copy.couponHelp
        case .couponInfo: session.currentCoupon?.name ?? L13Copy.coupons
        case .map(let address): address
        case .refund: L13Copy.refundAsk
        }
    }

    /// 复制地址 only with a real address (none for "—"), copied before 地址已复制 says so.
    private func copyAddressItems(_ address: String) -> [L13CoverItem] {
        guard let address = CheinMapApp.usable(address) else { return [] }
        return [item(L13Copy.copyAddress) {
            CheinShareTargets.copy(address)
            session.toast(L13Copy.addressCopied, haptic: .light)
        }]
    }

    private func item(_ title: CheinCopy, closes: Bool = true, run: @escaping () -> Void) -> L13CoverItem {
        L13CoverItem(title: title, closes: closes, run: run)
    }

    private func seatLine(_ avatar: String, _ title: CheinCopy, _ detail: CheinCopy, action: CheinCopy, run: @escaping () -> Void) -> some View {
        HStack(spacing: CheinSpace.side) {
            L13Avatar(path: avatar)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L13Text(copy: title, style: .body, weight: .semibold)
                L13Text(copy: detail, style: .footnote, color: CheinColor.textSecondary)
            }
            Spacer(minLength: CheinSpace.side)
            Button(action: run) {
                Text(action.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(L13PressStyle())
        }
    }

    private func serviceRow(_ title: CheinCopy, _ detail: CheinCopy, _ symbol: String, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            HStack(spacing: CheinSpace.side) {
                Image(systemName: symbol)
                    .font(.chein(.body))
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L13Text(copy: title, style: .body, weight: .semibold)
                    L13Text(copy: detail, style: .footnote, color: CheinColor.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(L13PressStyle())
    }

    private func closeTop() {
        session.pulse(.light)
        if !stack.isEmpty { stack.removeLast() }
    }
}

private extension L13Cover.Body {
    var isMap: Bool {
        if case .map = self { return true }
        return false
    }
}

struct L13CoverItem: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let closes: Bool
    let run: () -> Void
}

#Preview("票夹") {
    L13OrdersRoot(pageID: "ticket-wallet", state: "normal")
}

#Preview("票夹 · 翻面") {
    L13OrdersRoot(pageID: "ticket-wallet", state: "flipped")
}

#Preview("入场码") {
    L13OrdersRoot(pageID: "ticket-detail", state: "normal")
}

#Preview("ticket-wallet · focus-loading") {
    L13OrdersRoot(pageID: "ticket-wallet", state: "focus-loading")
}
