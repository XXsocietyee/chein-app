import SwiftUI
#if os(iOS)
import UIKit.UIGestureRecognizerSubclass
#endif
import CheinDesign
import CheinAssets

/// Sizes taken from the ticket and coupon present screens. CheinDesign has no token for them.
enum L13PresentMetrics {
    static let deckWidth: CGFloat = 309
    static let deckHeight: CGFloat = 464
    static let neighborGap: CGFloat = 13
    static let walletCode: CGFloat = 214
    static let cardWidth: CGFloat = 310
    static let ticketLoadHeight: CGFloat = 430
    static let couponLoadHeight: CGFloat = 400
    static let codeBox: CGFloat = 230
    static let code: CGFloat = 210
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
        Canvas { context, size in
            var path = Path()
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: size.width, y: 0))
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
        }
        .frame(height: 1)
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

/// Status block whose action waits out the prototype `busy` spinner, then runs.
struct L13BusyStatus: View {
    let title: CheinCopy
    var detail: CheinCopy?
    var symbol: String = "exclamationmark.triangle"
    var actionTitle: CheinCopy
    var waits = true
    var kind: CheinButton.Kind = .primary
    var then: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var busy = false

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
            L13Text(copy: title, style: .title3, weight: .bold, alignment: .center)
            if let detail {
                L13Text(copy: detail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            }
            CheinButton(actionTitle.text(lang), kind: kind, enabled: !busy, haptic: .light) {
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
            if busy {
                ProgressView()
                    .controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(CheinSpace.sectionTop)
        .padding(.horizontal, CheinSpace.side)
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

struct L13TicketWalletView: View {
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
    @State private var launching = false
    @State private var lit = false
    @State private var launchHaptic = 0
    @State private var covers: [L13Cover] = []
    /// Live: the server-issued entry code for the flipped ticket (memory only) and its lifetime.
    @State private var liveCode: String?
    @State private var liveCodeSeconds = 0

    init(state: String) {
        self.state = state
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
    // A live wallet can be empty; the deck is hidden then, so the placeholder is never drawn.
    private var current: L13Ticket { tickets.isEmpty ? L13Fixtures.tickets[0] : tickets[min(max(index, 0), tickets.count - 1)] }

    private var showsDeck: Bool {
        switch live {
        case "normal", "flipped", "qr-error", "locked": true
        case "loading", "empty", "error", "signed-out", "focus-missing": false
        default: false
        }
    }

    private var showStart: Bool { showsDeck && !current.locked && !current.noGame }

    var body: some View {
        // `.ticketing-b-wl` is an absolutely laid-out full screen: title top 92, team pill 146,
        // deck 200 (309 × 464), count 676, start pill 52 high at bottom 60 — measured from the screen top.
        GeometryReader { geo in
            let screenH = geo.size.height
            // The native back row ends lower than the web nav: at least one title gap under it, more under a tall bar.
            let drop = max(CheinSpace.titleToContent, geo.safeAreaInsets.top + CheinRadius.s - 92)
            let deckTop: CGFloat = 200 + drop
            let startBottom: CGFloat = 60
            // On short phones only, reserve space for the counter and the start button.
            let available = screenH - deckTop - startBottom - CheinSpace.cta - 40
            let deckH = min(L13PresentMetrics.deckHeight, max(CheinSpace.rowHeight * 4, available))
            let wallet = ZStack(alignment: .topLeading) {
                if showsDeck {
                    atmosphere
                }
                L13Text(copy: L13Copy.tickets, style: .largeTitle, weight: .bold)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 92 + drop)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .zIndex(3)
                if showsDeck {
                    teamSlot
                        .padding(.top, 146 + drop)
                        .zIndex(4)
                    deck(height: deckH)
                        .padding(.top, deckTop)
                        .zIndex(2)
                    startButton
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, startBottom)
                        .zIndex(6)
                } else {
                    status
                        .padding(.top, 180 + drop)
                        .zIndex(3)
                }
                burst
                    .zIndex(7)
            }
            .frame(width: geo.size.width, height: screenH, alignment: .topLeading)
            if typeSize.isAccessibilitySize {
                accessibleWallet(width: geo.size.width)
            } else if live == "normal" {
                ScrollView {
                    VStack(spacing: CheinRadius.s) {
                        wallet
                        pills
                            .padding(.bottom, CheinHit.minimum)
                    }
                }
                .background(CheinColor.ground)
            } else {
                wallet
            }
        }
        .ignoresSafeArea(.container, edges: typeSize.isAccessibilitySize ? [] : [.top, .bottom])
        .modifier(L13Chrome(title: L13Copy.tickets, showsHeading: false, clear: true, trailing: nil))
        .modifier(L13EdgeBack(blocked: !covers.isEmpty))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { covers.append(L13Cover(body: .walletMenu)) } label: {
                    Image(systemName: "ellipsis")
                        .font(.chein(.body, weight: .semibold))
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L13PressStyle())
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityLabel(Text(L13Copy.more.text(lang)))
            }
        }
        .overlay { L13CoverHost(stack: $covers) }
        .onChange(of: current.locked, initial: true) { _, locked in
            if locked { flipped = false; qr = "idle" }
        }
        .task(id: qr) { await resolveCode() }
        .task(id: launching) { await finishLaunch() }
        .task { await reloadLive() }
    }

    /// Live: read the wallet (`/api/registration/my`, MP 票夹 rule F13) and show its state.
    private func reloadLive() async {
        guard state == "normal", let data = session.data else { return }
        live = "loading"
        live = await session.l13LoadTickets(data)
        index = min(index, max(tickets.count - 1, 0))
    }

    private func retryLive() {
        if session.data != nil {
            Task { await reloadLive() }
        } else {
            live = "normal"
            session.pulse(.success)
        }
    }

    // At accessibility sizes the title, team, ticket and controls own their height.
    private func accessibleWallet(width: CGFloat) -> some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
                L13Text(copy: L13Copy.tickets, style: .largeTitle, weight: .bold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityAddTraits(.isHeader)
                if showsDeck {
                    if current.team != nil && !flipped { teamSlot }
                    deck(height: L13PresentMetrics.deckHeight, maxWidth: width - 2 * CheinSpace.side)
                    if showStart {
                        startButton.padding(.horizontal, CheinSpace.side)
                    }
                    if live == "normal" { pills }
                } else {
                    status
                }
            }
            .padding(.vertical, CheinSpace.side)
        }
        .background { if showsDeck { atmosphere } }
        .overlay { burst }
    }

    private var pillShape: AnyShape {
        typeSize.isAccessibilitySize ? AnyShape(CheinRadius.continuous(CheinRadius.card)) : AnyShape(Capsule())
    }

    private var atmosphere: some View {
        ZStack {
            // `.ticketing-b-wbg`: the current ticket's own picture (or home-bg), blurred 22,
            // saturate 1.15, scale 1.1, cross-fading with the deck; then `.ticketing-b-wmask`.
            CheinColor.ground
            ForEach(tickets) { item in
                CheinPicture(L13Pictures.walletBackdrop(item.id))
                    .scaleEffect(1.1)
                    .blur(radius: 22)
                    .saturation(1.15)
                    .padding(-40)
                    .opacity(item.id == current.id ? 1 : 0)
            }
            LinearGradient(
                stops: [
                    Gradient.Stop(color: CheinColor.ground.opacity(0.55), location: 0),
                    Gradient.Stop(color: CheinColor.ground.opacity(0.72), location: 0.6),
                    Gradient.Stop(color: CheinColor.ground.opacity(0.9), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
        .animation(CheinMotion.push, value: current.id)
        .allowsHitTesting(false)
    }

    private var burst: some View {
        Circle()
            .fill(CheinColor.ground)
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
            VStack(spacing: CheinSpace.side) {
                RoundedRectangle(cornerRadius: CheinRadius.l, style: .continuous)
                    .fill(CheinColor.surface)
                    .aspectRatio(L13PresentMetrics.deckWidth / L13PresentMetrics.deckHeight, contentMode: .fit)
                    .l13Shimmer(radius: CheinRadius.l)
                    .frame(maxWidth: L13PresentMetrics.deckWidth)
                    .frame(maxWidth: .infinity)
                L13Text(copy: L13Copy.loadingTickets, style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
            }
            .padding(.top, CheinSpace.sectionTop)
            .padding(.horizontal, CheinSpace.side)
        case "error":
            L13BusyStatus(title: L13Copy.walletError, detail: L13Copy.walletErrorDetail, actionTitle: L13Copy.retry) {
                retryLive()
            }
        case "focus-missing":
            L13BusyStatus(title: L13Copy.focusMissing, detail: L13Copy.focusMissingDetail, actionTitle: L13Copy.retry) {
                retryLive()
            }
        case "signed-out":
            L13BusyStatus(title: L13Copy.walletLogin, detail: L13Copy.walletLoginDetail, symbol: "person", actionTitle: L13Copy.logIn, waits: false) {
                session.go(CheinLink.to("login"))
            }
        case "empty":
            L13BusyStatus(title: L13Copy.noTickets, detail: L13Copy.noTicketsDetail, symbol: "ticket", actionTitle: L13Copy.explore, waits: false) {
                session.go(CheinLink.to("activity-list"))
            }
        default:
            EmptyView()
        }
    }

    private var teamSlot: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(spacing: CheinRadius.xs))
        return ZStack {
            if let team = current.team, !flipped {
                Button {
                    session.go(CheinLink.to("team-detail"), params: ["title": team.title.zh])
                } label: {
                    layout {
                        Text(L13Copy.myTeam.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(team.title.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: CheinRadius.xs) {
                            Text(team.count)
                                .font(.chein(.footnote))
                                .monospacedDigit()
                            Image(systemName: "chevron.right")
                                .font(.chein(.caption, weight: .semibold))
                        }
                        .foregroundStyle(CheinColor.textSecondary)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinRadius.xs)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.surface.opacity(0.72), in: pillShape)
                    .animation(CheinMotion.glass, value: current.id)
                    .overlay {
                        pillShape.stroke(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
                    }
                }
                .buttonStyle(L13PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "打开我的队伍", en: "Open my team").text(lang)))
            }
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        .padding(.horizontal, CheinSpace.side)
    }

    private func deck(height cardH: CGFloat, maxWidth: CGFloat = L13PresentMetrics.deckWidth) -> some View {
        let cardW = min(max(CheinHit.minimum, maxWidth), L13PresentMetrics.deckWidth, cardH * L13PresentMetrics.deckWidth / L13PresentMetrics.deckHeight)
        return Group {
            VStack(spacing: CheinRadius.s) {
                ZStack {
                    ForEach(Array(tickets.enumerated()), id: \.element.id) { item in
                        let offset = item.offset - index
                        if !typeSize.isAccessibilitySize || (abs(offset) <= 1 && (!flipped || offset == 0)) {
                            deckCard(item.element, offset: offset, size: CGSize(width: cardW, height: cardH))
                        }
                    }
                    strips(height: cardH * 400 / L13PresentMetrics.deckHeight)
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
                    Text(L13Copy.count(index + 1, tickets.count).text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .monospacedDigit()
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func strips(height: CGFloat) -> some View {
        HStack {
            strip(height: height)
            Spacer()
            strip(height: height)
                .scaleEffect(x: -1)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func strip(height: CGFloat) -> some View {
        Rectangle()
            .fill(.ultraThinMaterial)
            .frame(width: 15, height: height)
            .overlay(alignment: .trailing) {
                Rectangle()
                    .fill(CheinColor.textPrimary.opacity(0.2))
                    .frame(width: 0.5)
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
            flipped: isCurrent && flipped && !ticket.locked,
            qr: qr,
            seed: seed,
            liveCode: isCurrent ? liveCode : nil,
            dragging: !reduceMotion && drag != 0 && isCurrent,
            drag: displayDrag,
            onFlip: flip,
            onRetry: regenerate,
            onFull: { openCode(ticket) }
        )
        .frame(width: size.width, height: typeSize.isAccessibilitySize ? nil : size.height)
        let face = interactiveCard(card, activate: activate)
        .rotation3DEffect(
            .degrees(offset == 0 ? 0 : (offset < 0 ? -18 : 18)),
            axis: (x: 0, y: 1, z: 0),
            anchor: offset < 0 ? .trailing : .leading,
            perspective: 0.5
        )
        .scaleEffect(offset == 0 ? 1 : (abs(offset) == 1 ? 0.86 : 0.8))
        .offset(x: CGFloat(offset) * (size.width + L13PresentMetrics.neighborGap) + (abs(offset) <= 1 ? displayDrag : 0))
        .brightness(offset == 0 ? 0 : -0.45)
        .opacity(hidden ? 0 : 1)
        .zIndex(isCurrent ? 2 : 1)
        .allowsHitTesting(!hidden && !launching)
        .accessibilityElement(children: isCurrent && flipped ? .contain : .ignore)
        .accessibilityLabel(Text(cardAccess(ticket, offset: offset)))
        .accessibilityValue(Text(isCurrent && !flipped ? ticket.subtitle.text(lang) : ""))
        .accessibilityAction { activate() }
        .accessibilityAddTraits(.isButton)
        .accessibilityHidden(hidden)
        .animation(CheinMotion.push, value: index)
        .animation(CheinMotion.pop, value: flipped)
        return Group {
            if isCurrent && !flipped && !typeSize.isAccessibilitySize {
                face.background(alignment: .bottom) {
                    face
                        .scaleEffect(x: 1, y: -1, anchor: .bottom)
                        .offset(y: L13PresentMetrics.reflectGap)
                        .mask(
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: 0.7),
                                    .init(color: CheinColor.textPrimary.opacity(0.14), location: 1)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            } else {
                face
            }
        }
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
                        .foregroundStyle(CheinColor.primaryFill)
                        .frame(minWidth: 20, minHeight: 20)
                        .background(CheinColor.sealInk, in: RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous))
                }
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.caption, weight: .semibold))
                }
            }
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.secondaryFill, in: pillShape)
            .overlay {
                pillShape.stroke(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
            }
        }
        .buttonStyle(L13PressStyle())
        .accessibilityLabel(Text((access ?? title).text(lang)))
    }

    private var startButton: some View {
        let title = current.completed ? L13Copy.viewRecord : L13Copy.startGame
        return Button(action: start) {
            ZStack {
                Capsule()
                    .fill(L13TicketPaint.launchFill)
                    .scaleEffect(x: launching ? 1 : 0.001, y: 1, anchor: .leading)
                    .accessibilityHidden(true)
                if !typeSize.isAccessibilitySize && !reduceMotion {
                    Capsule()
                        .fill(CheinColor.textPrimary.opacity(0.9))
                        .frame(width: 64)
                        .rotationEffect(.degrees(-18))
                        .offset(x: lit ? 300 : -90)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                HStack(spacing: CheinRadius.xs) {
                    Image(systemName: "play.fill")
                        .font(.chein(.footnote, weight: .bold))
                    Text(title.text(lang))
                        .font(.chein(.body, weight: .bold))
                        .tracking(2)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(CheinColor.primaryText)
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.vertical, typeSize.isAccessibilitySize ? CheinRadius.s : 0)
            .frame(width: typeSize.isAccessibilitySize ? nil : L13PresentMetrics.startWidth,
                   height: typeSize.isAccessibilitySize ? nil : CheinSpace.cta)
            .background(CheinColor.primaryFill, in: pillShape)
            .clipShape(pillShape)
        }
        .buttonStyle(L13PressStyle())
        .opacity(showStart ? 1 : 0)
        .offset(y: showStart ? 0 : 20)
        .allowsHitTesting(showStart && !launching)
        .accessibilityHidden(!showStart)
        .accessibilityLabel(Text(CheinCopy(
            zh: "\(title.zh)：\(current.title.zh)",
            en: "\(title.en): \(current.title.en)"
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
        if ticket.locked {
            return CheinCopy(
                zh: "\(ticket.tag?.zh ?? "")，\(ticket.title.zh)",
                en: "\(ticket.tag?.en ?? ""), \(ticket.title.en)"
            ).text(lang)
        }
        if flipped {
            return CheinCopy(zh: "翻回正面，\(ticket.title.zh)", en: "Flip back to the front, \(ticket.title.en)").text(lang)
        }
        return CheinCopy(zh: "出示入场码，\(ticket.title.zh)", en: "Show the entry code, \(ticket.title.en)").text(lang)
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
        guard !launching else { return }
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

    private func openCode(_ ticket: L13Ticket) {
        session.ticketID = ticket.id
        session.go(CheinLink.to("ticket-detail"), params: ["id": ticket.id])
    }

    private func start() {
        launchHaptic += 1
        if current.completed {
            session.orderID = current.orderID
            session.go(CheinLink.to("order-detail"), state: "done")
            return
        }
        guard !launching else { return }
        launching = true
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
        session.ticketID = current.id
        session.go(CheinLink.to("play-session"), params: current.play.merging(["id": current.id, "title": current.title.zh]) { kept, _ in kept })
        launching = false
    }
}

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
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ZStack {
            if !typeSize.isAccessibilitySize || !flipped {
                front
                    .opacity(flipped ? 0 : 1)
                    .allowsHitTesting(!flipped)
                    .accessibilityHidden(flipped)
            }
            if !ticket.locked && (!typeSize.isAccessibilitySize || flipped) {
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

    private func heading(top: CGFloat) -> some View {
        VStack(spacing: 0) {
            Text(ticket.title.text(lang))
                .font(.chein(.title2, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, top)
            Text(ticket.subtitle.text(lang))
                .font(.chein(.caption))
                .tracking(1)
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, CheinRadius.xs)
            if let tag = ticket.tag {
                Text(tag.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .tracking(1)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 2)
                    .background(CheinColor.textPrimary.opacity(0.16), in: Capsule())
                    .padding(.top, 7)
            }
        }
    }

    private var arrow: some View {
        Image(systemName: "arrow.up.right")
            .font(.chein(.footnote, weight: .bold))
            .foregroundStyle(CheinColor.primaryText)
            .frame(width: 33, height: 33)
            .background(L13TicketPaint.badge(ticket.id), in: Circle())
            .accessibilityHidden(true)
    }

    private var front: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: CheinSpace.side) {
                    heading(top: 0)
                    cover
                        .aspectRatio(1, contentMode: .fit)
                        .overlay(alignment: .topTrailing) { arrow.padding(CheinRadius.s) }
                }
                .padding(CheinSpace.side)
                .background(LinearGradient(colors: [CheinColor.surface, CheinColor.ground], startPoint: .top, endPoint: .bottom))
                .overlay { holes }
                .overlay { specular }
            } else {
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    ZStack(alignment: .top) {
                        LinearGradient(colors: [CheinColor.surface, CheinColor.ground], startPoint: .top, endPoint: .bottom)
                        cover
                            .padding(.horizontal, w * 14.5 / L13PresentMetrics.deckWidth)
                            .padding(.top, h * 154 / L13PresentMetrics.deckHeight)
                            .padding(.bottom, h * 14.5 / L13PresentMetrics.deckHeight)
                        heading(top: h * 54 / L13PresentMetrics.deckHeight)
                            .padding(.horizontal, w * 25 / L13PresentMetrics.deckWidth)
                        arrow
                            .padding(.top, h * 14.5 / L13PresentMetrics.deckHeight)
                            .padding(.trailing, w * 17 / L13PresentMetrics.deckWidth)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        holes
                        specular
                    }
                }
            }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.l))
        .grayscale(ticket.locked ? 1 : 0)
        .opacity(ticket.locked ? 0.55 : 1)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var cover: some View {
        if let path = L13Pictures.ticket(ticket.id) {
            // `.ticketing-b-wim` (cover) + `::after` bottom scrim (clear 65% → .6).
            ZStack {
                CheinPicture(path)
                LinearGradient(
                    stops: [
                        Gradient.Stop(color: CheinColor.ground.opacity(0), location: 0.65),
                        Gradient.Stop(color: CheinColor.ground.opacity(0.6), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .background(CheinColor.surface)
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .accessibilityHidden(true)
        } else {
            // `.ticketing-b-wim.illus`: route illustration, no scrim.
            RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                .fill(CheinColor.ground)
                .overlay {
                    Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                        .font(.chein(.largeTitle, weight: .ultraLight))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.28))
                }
                .clipShape(CheinRadius.continuous(CheinRadius.card))
                .accessibilityHidden(true)
        }
    }

    private var holes: some View {
        GeometryReader { geo in
            HStack {
                Circle().fill(CheinColor.ground).frame(width: 15, height: 15).offset(x: -7)
                Spacer()
                Circle().fill(CheinColor.ground).frame(width: 15, height: 15).offset(x: 7)
            }
            .position(x: geo.size.width / 2, y: geo.size.height * 0.29)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var specular: some View {
        if dragging {
            LinearGradient(
                colors: [.clear, CheinColor.textPrimary.opacity(0.26), .clear],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: L13PresentMetrics.deckWidth * 0.46)
            .offset(x: drag * 0.35)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private var back: some View {
        VStack(spacing: 0) {
            Text(ticket.title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .contentShape(Rectangle())
                .onTapGesture(perform: onFlip)
            codeBox
                .padding(.top, CheinSpace.titleToContent)
            if let expiry = ticket.expiry {
                Text(expiry.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.primaryText.opacity(0.5))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, CheinSpace.side)
                    .onTapGesture(perform: onFlip)
            }
            if !ticket.completed {
                Button(action: onFull) {
                    Label(L13Copy.showFull.text(lang), systemImage: "qrcode")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryFill)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 14)
                        .frame(minHeight: typeSize.isAccessibilitySize ? CheinHit.minimum : 32)
                        .background(CheinColor.primaryText, in: typeSize.isAccessibilitySize ? AnyShape(CheinRadius.continuous(CheinRadius.card)) : AnyShape(Capsule()))
                        .contentShape(Rectangle().inset(by: -6))
                }
                .buttonStyle(L13PressStyle())
                .padding(.top, CheinRadius.s)
            }
        }
        .padding(CheinSpace.titleToContent)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            CheinColor.primaryFill
                .clipShape(CheinRadius.continuous(CheinRadius.l))
                .onTapGesture(perform: onFlip)
        }
    }

    private var codeContent: some View {
        ZStack {
            if ticket.completed {
                VStack(spacing: CheinRadius.xs) {
                    Text(L13Copy.cleared.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.success)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L13Copy.clearedNoCode.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.primaryText.opacity(0.55))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(CheinColor.success.opacity(0.15))
                .contentShape(Rectangle())
                .onTapGesture(perform: onFlip)
            } else if qr == "loading" {
                Text(L13Copy.generating.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.primaryText.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onFlip)
            } else if qr == "error" {
                Button(action: onRetry) {
                    Text(L13Copy.regenerate.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: CheinHit.minimum)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .buttonStyle(L13PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "重新生成入场码", en: "Regenerate the entry code").text(lang)))
            } else if qr == "ready" {
                Group {
                    if let liveCode {
                        L13LiveQR(text: liveCode)
                    } else {
                        L13QRCode(seed: ticket.id + "\(seed)")
                    }
                }
                    .padding(CheinRadius.xs)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onFlip)
            } else {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onFlip)
            }
        }
    }

    private var codeBox: some View {
        Group {
            if typeSize.isAccessibilitySize && (ticket.completed || qr != "ready") {
                codeContent.fixedSize(horizontal: false, vertical: true)
            } else {
                codeContent
                    .frame(maxWidth: L13PresentMetrics.walletCode, maxHeight: L13PresentMetrics.walletCode)
                    .aspectRatio(1, contentMode: .fit)
            }
        }
        .frame(maxWidth: .infinity)
        .background(ticket.completed ? Color.clear : CheinColor.primaryFill)
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .overlay {
            if !ticket.completed {
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .stroke(CheinColor.primaryText.opacity(0.08), lineWidth: 0.5)
            }
        }
    }
}

struct L13TicketDetailView: View {
    let state: String
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var live: String
    @State private var bright = true
    @State private var land: Bool
    @State private var seed = 0
    @State private var left = 30
    @State private var retrying = false
    @State private var brightTold: Date?
    @State private var brightnessHint: CheinCopy?
    @State private var covers: [L13Cover] = []
    /// Live: the server-issued entry code (memory only); nil while issuing.
    @State private var liveCode: String?
    @State private var issuing = false

    let ticket: L13Ticket

    init(state: String, ticket: L13Ticket) {
        self.state = state
        self.ticket = ticket
        _live = State(initialValue: state)
        _land = State(initialValue: state == "landscape")
    }

    private var order: L13Order { session.order(id: ticket.orderID) }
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
        .background { CheinAmbientGround() }
        .modifier(L13Chrome(title: L13Copy.entryCode, trailing: nil))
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
            }
        }
        .overlay { L13CoverHost(stack: $covers) }
        .onAppear(perform: announceBright)
        .onChange(of: live) { _, _ in announceBright() }
        .task(id: live) { await tick() }
        .task { await issueLive() }
    }

    private var loading: some View {
        RoundedRectangle(cornerRadius: CheinRadius.l, style: .continuous)
            .fill(CheinColor.surface)
            .frame(width: L13PresentMetrics.cardWidth, height: L13PresentMetrics.ticketLoadHeight)
            .l13Shimmer(radius: CheinRadius.l)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .accessibilityLabel(Text(L13Copy.entryCode.text(lang)))
    }

    private var present: some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
                if live == "offline" {
                    L13ErrBanner(copy: L13Copy.offlineBanner)
                        .padding(.bottom, CheinRadius.s - CheinSpace.side)
                }
                // Rotated accessibility text would extend beyond both sides of the display.
                let rotateCard = land && typeSize <= .large
                card
                    .rotationEffect(.degrees(rotateCard ? 90 : 0))
                    .scaleEffect(rotateCard ? 0.8 : 1)
                    .padding(.vertical, rotateCard ? L13PresentMetrics.landMargin : 0)
                    .animation(CheinMotion.push, value: land)
                L13PresentTools(bright: bright, land: land, onBright: toggleBright, onLand: toggleLand, onWallet: openWallet, intrinsicTools: !typeSize.isAccessibilitySize, showsWallet: session.data == nil)
                    .frame(maxWidth: .infinity)
                    .overlay {
                        if let brightnessHint {
                            Text(brightnessHint.text(lang))
                                .font(.chein(.footnote, weight: .medium))
                                .foregroundStyle(CheinColor.textPrimary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, CheinSpace.side)
                                .padding(.vertical, CheinRadius.s)
                                .background(CheinColor.ground, in: Capsule())
                                .padding(.top, CheinSpace.side)
                                .allowsHitTesting(false)
                        }
                    }
                    .task(id: brightnessHint) {
                        guard brightnessHint != nil else { return }
                        try? await Task.sleep(for: .seconds(1.6))
                        if !Task.isCancelled { brightnessHint = nil }
                    }
                    .padding(.top, 4)
                // `.ticketing-b-note`: margin-top 14, max-width 30ch.
                L13Text(copy: L13Copy.dynamicNote, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : L13PresentMetrics.code)
                    .padding(.top, -2)
                if session.data == nil {
                Button {
                    live = "used"
                    session.pulse(.light)
                } label: {
                    Text(CheinCopy(zh: "模拟：工作人员扫码核销", en: "Simulate: staff scans and redeems").text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .fontDesign(.monospaced)
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.vertical, CheinRadius.s / 2)
                        .overlay {
                            CheinRadius.continuous(CheinRadius.xs)
                                .stroke(CheinColor.textPrimary.opacity(0.25), style: StrokeStyle(lineWidth: 0.5, dash: [2, 2]))
                        }
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L13PressStyle())
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, L13PresentMetrics.landMargin)
        }
        .background { glow }
    }

    private var glow: some View {
        RadialGradient(
            colors: [CheinColor.textPrimary.opacity(bright ? 0.22 : 0), .clear],
            center: UnitPoint(x: 0.5, y: 0.38),
            startRadius: 0,
            endRadius: 280
        )
        .ignoresSafeArea()
        .animation(CheinMotion.push, value: bright)
        .allowsHitTesting(false)
    }

    /// The v36 card stays 310 pt wide. Allow for the shorter native title and caption line boxes.
    private var card: some View {
        VStack(spacing: 0) {
            Text(ticket.title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(ticket.subtitle.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.primaryText.opacity(0.55))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
            qrBlock
                .padding(.top, CheinSpace.side + CheinRadius.xs / 2)
            countdown
                .padding(.top, CheinSpace.side)
            meta
                .padding(.top, CheinSpace.side)
        }
        .padding(.horizontal, 20)
        .padding(.top, CheinSpace.titleToContent)
        .padding(.bottom, CheinSpace.side + CheinRadius.xs / 2)
        .frame(maxWidth: L13PresentMetrics.cardWidth)
        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.l))
        .overlay { holes }
        .compositingGroup()
        .shadow(color: CheinColor.primaryText.opacity(0.55), radius: 26, y: 25)
        .brightness(bright ? 0.08 : 0)
        .shadow(color: CheinColor.textPrimary.opacity(bright ? 0.25 : 0), radius: bright ? 30 : 0)
        .animation(CheinMotion.push, value: bright)
        .frame(maxWidth: .infinity)
    }

    private var holes: some View {
        VStack {
            Spacer()
            HStack {
                Circle().fill(CheinColor.ground).frame(width: L13PresentMetrics.hole, height: L13PresentMetrics.hole).offset(x: -9)
                Spacer()
                Circle().fill(CheinColor.ground).frame(width: L13PresentMetrics.hole, height: L13PresentMetrics.hole).offset(x: 9)
            }
            .padding(.bottom, 92)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var qrBlock: some View {
        if live == "error" && typeSize.isAccessibilitySize {
            retryPrompt
        } else {
            squareCode
        }
    }

    private var squareCode: some View {
        ZStack {
            if live == "error" {
                L13QRCode(seed: "error", dimmed: true)
                    .padding((L13PresentMetrics.codeBox - L13PresentMetrics.code) / 2)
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
                        .padding((L13PresentMetrics.codeBox - L13PresentMetrics.code) / 2)
                        .rotationEffect(.degrees(land && typeSize > .large ? 90 : 0))
                        .overlay { if live != "offline" { L13ScanBand() } }
                }
                .buttonStyle(L13PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "点击刷新二维码", en: "Tap to refresh the QR code").text(lang)))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: L13PresentMetrics.codeBox)
        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.m))
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .overlay {
            RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                .stroke(CheinColor.primaryText.opacity(0.08), lineWidth: 0.5)
        }
    }

    private var retryPrompt: some View {
        VStack(spacing: CheinRadius.xs) {
            Text(L13Copy.codeFailed.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: retry) {
                Text((retrying ? L13Copy.generating : L13Copy.tapRetry).text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryFill)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryText, in: Capsule())
            }
            .buttonStyle(L13PressStyle())
        }
        .padding(CheinSpace.side)
    }

    private var countdown: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CheinSpace.side))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 10))
        return layout {
            Group {
                if live == "offline" {
                    Text(L13Copy.offlineCode.text(lang))
                } else if live == "error" {
                    Text(L13Copy.codeMissing.text(lang))
                } else {
                    Text(L13Copy.qrSeconds(left).text(lang))
                        .monospacedDigit()
                }
            }
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.primaryText.opacity(0.55))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            if live != "error" {
                Button(action: refresh) {
                    Label(L13Copy.refresh.text(lang), systemImage: "arrow.clockwise")
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(L13TicketPaint.refreshLink)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 14)
                        .contentShape(Rectangle())
                        .padding(.vertical, -14)
                }
                .buttonStyle(L13PressStyle())
            }
        }
    }

    private var meta: some View {
        // `.meta`: dashed top rule, padding-top 10, rows 13 px with 6 px gaps, values regular weight.
        VStack(alignment: .leading, spacing: 6) {
            L13Dash(color: CheinColor.primaryText.opacity(0.15))
                .padding(.bottom, 4)
            metaRow(L13Copy.ticketType, L13Copy.times(order.qty, order.ticket.text(lang)).text(lang))
            metaRow(L13Copy.validUntil, (ticket.expiry ?? L13Copy.dash).text(lang))
            Button {
                session.copyOutcome(order.number, CheinCopy(zh: "已复制", en: "Copied"))
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                    Text(L13Copy.orderNumber.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.primaryText.opacity(0.5))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CheinSpace.side)
                    HStack(spacing: 4) {
                        Text(shortNumber)
                            .font(.chein(.footnote))
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                        Image(systemName: "doc.on.doc")
                            .font(.chein(.caption))
                    }
                    .foregroundStyle(CheinColor.primaryText)
                }
                .padding(.vertical, 14)
                .contentShape(Rectangle())
                .padding(.vertical, -14)
            }
            .buttonStyle(L13PressStyle())
            .accessibilityLabel(Text(L13Copy.copyOrder.text(lang)))
        }
    }

    private func metaRow(_ label: CheinCopy, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
            Text(label.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.primaryText.opacity(0.5))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinSpace.side)
            Text(value)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.primaryText)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var shortNumber: String {
        let number = order.number
        guard number.count > 10 else { return number }
        return "\(number.prefix(6))…\(number.suffix(4))"
    }

    private var used: some View {
        ScrollView {
            VStack(spacing: CheinRadius.xs) {
                L13ResultRing(symbol: "checkmark", tint: CheinColor.success, fill: CheinColor.success.opacity(0.18))
                L13Text(copy: L13Copy.redeemed, style: .title2, weight: .bold, alignment: .center)
                L13Text(
                    // Live: the ticket read has no entry time or gate.
                    copy: session.data != nil
                        ? CheinCopy(zh: "\(ticket.title.zh) · \(order.ticket.zh) × \(order.qty)", en: "\(ticket.title.en) · \(order.ticket.en) × \(order.qty)")
                        : CheinCopy(
                            zh: "\(L13Copy.redeemedEntry.zh)\n\(ticket.title.zh) · \(order.ticket.zh) × \(order.qty)",
                            en: "\(L13Copy.redeemedEntry.en)\n\(ticket.title.en) · \(order.ticket.en) × \(order.qty)"
                        ),
                    style: .subhead,
                    color: CheinColor.textSecondary,
                    alignment: .center
                )
                .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : L13PresentMetrics.resultLineWidth)
                .padding(.bottom, CheinSpace.sectionTop - CheinRadius.xs)
                CheinButton(L13Copy.startGame.text(lang), haptic: .medium) {
                    session.ticketID = ticket.id
                    session.go(CheinLink.to("play-session"), params: ticket.play.merging(["id": ticket.id, "title": ticket.title.zh]) { kept, _ in kept })
                }
                .padding(.bottom, CheinRadius.s - CheinRadius.xs)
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
        guard let data = session.data, !issuing else { return }
        issuing = true
        defer { issuing = false }
        liveCode = nil
        let result = await data.entryCode(ticketID: ticket.id)
        switch result {
        case .code(let value, let seconds):
            liveCode = value
            left = max(seconds, 1)
            if live == "error" { live = "normal" }
            if announce { session.toast(L13Copy.codeRefreshed, haptic: .light) }
        case .chooseSeat:
            live = "error"
            session.toast(L13LiveCopy.chooseSeat, haptic: .warning)
        case .needsSignIn:
            // The prototype's signed-out block (入场码暂不可出示 · 登录购票的账号后出示入场码).
            live = "signed-out"
            session.pulse(.warning)
        case .failed(let message):
            live = "error"
            session.toast(CheinCopy(zh: message, en: message), haptic: .error)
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

    private func announceBright() {
        guard live == "normal", bright else { return }
        if let brightTold, Date().timeIntervalSince(brightTold) < 8 { return }
        brightTold = Date()
        brightnessHint = L13Copy.maxBright
        session.pulse(.light)
    }

    private func tick() async {
        guard live == "normal" || live == "landscape" || live == "offline" else { return }
        let spoken = live != "offline"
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
        case call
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
        case .call, .refund: true
        default: false
        }
    }
}

private struct L13PanelKey: PreferenceKey {
    static var defaultValue: CGFloat = 1
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct L13EdgeBack: ViewModifier {
    var blocked: Bool
    @EnvironmentObject private var session: L13Session
    @State private var drag: CGFloat = 0
    @State private var armed = false
    @State private var width: CGFloat = 1
    @State private var edgeZone = false
    @State private var edgeFelt = false

    func body(content: Content) -> some View {
        content
            .offset(x: drag)
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(key: L13PanelKey.self, value: proxy.size.width)
                }
            }
            .onPreferenceChange(L13PanelKey.self) { width = max($0, 1) }
            .simultaneousGesture(gesture)
            .preference(key: CheinInnerNavigation.self, value: !blocked)
    }

    private var gesture: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .local)
            .onChanged { value in
                guard !blocked else { return }
                if !armed {
                    let fromEdge = value.startLocation.x < 24
                    let sideways = abs(value.translation.width) > abs(value.translation.height)
                    armed = fromEdge && sideways && value.translation.width > 0
                }
                guard armed else { return }
                let raw = value.translation.width
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    drag = raw < 0 ? raw / 3 : raw
                }
                let inside = raw > width * 0.5
                if inside {
                    if edgeZone == false {
                        edgeZone = true
                        edgeFelt = true
                        session.pulse(.light)
                    }
                } else {
                    edgeZone = false
                }
            }
            .onEnded { value in
                let wasArmed = armed
                armed = false
                let velocity = value.velocity.width
                guard !blocked, wasArmed else {
                    if drag != 0 {
                        let motion = velocity == 0 ? CheinMotion.swipeBackCancel : L13Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity)
                        withAnimation(motion) { drag = 0 }
                    }
                    edgeZone = false
                    edgeFelt = false
                    return
                }
                if value.predictedEndTranslation.width > width * 0.5 {
                    if edgeFelt == false { session.pulse(.light) }
                    let motion = velocity == 0 ? CheinMotion.swipeBackFinish : L13Feel.spring(response: 0.32, dampingFraction: 1, velocity: velocity)
                    withAnimation(motion) { drag = width }
                    session.back()
                } else {
                    if edgeFelt == false { session.pulse(.selection) }
                    let motion = velocity == 0 ? CheinMotion.swipeBackCancel : L13Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity)
                    withAnimation(motion) { drag = 0 }
                }
                edgeZone = false
                edgeFelt = false
            }
    }
}

struct L13CoverHost: View {
    @Binding var stack: [L13Cover]
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    @State private var drag: CGFloat = 0
    @State private var panel: CGFloat = 1
    @State private var pulling = false
    @State private var dragOrigin: CGFloat = 0
    @State private var coverZone = false
    @State private var coverFelt = false
    @State private var settle: Task<Void, Never>?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if !stack.isEmpty {
                    CheinColor.ground
                        .opacity(0.55 * max(0, 1 - max(0, drag) / max(panel, 1)))
                        .ignoresSafeArea()
                        .onTapGesture { closeTop(geo.size.height) }
                    ForEach(Array(stack.enumerated()), id: \.element.id) { index, cover in
                        let top = index == stack.count - 1
                        let covered = index < stack.count - 1
                        surface(cover, top: top)
                            .scaleEffect(covered ? 0.92 : 1)
                            .offset(y: covered ? 8 : (top && !cover.dialog ? drag : 0))
                            .animation(CheinMotion.sheet, value: covered)
                            .zIndex(Double(index))
                    }
                }
            }
            .animation(stack.last?.menu == true || stack.last?.dialog == true ? CheinMotion.pop : CheinMotion.sheet, value: stack.map(\.id))
        }
        .onChange(of: stack.count) { _, _ in drag = 0 }
    }

    @ViewBuilder
    private func surface(_ cover: L13Cover, top: Bool) -> some View {
        if cover.dialog {
            dialog(cover)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .transition(.scale(scale: 0.92).combined(with: .opacity))
        } else {
            VStack(spacing: 0) {
                header(cover, top: top)
                ScrollView { body(cover).padding(CheinSpace.side) }
            }
            .background(CheinColor.surface, in: UnevenRoundedRectangle(topLeadingRadius: CheinRadius.sheet, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: CheinRadius.sheet))
            .frame(maxWidth: .infinity, maxHeight: cover.menu ? nil : .infinity, alignment: .bottom)
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(key: L13PanelKey.self, value: proxy.size.height)
                }
            }
            .onPreferenceChange(L13PanelKey.self) { value in
                if top { panel = max(value, 1) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .allowsHitTesting(top)
            .transition(cover.menu ? .scale(scale: 0.92).combined(with: .opacity) : .move(edge: .bottom))
        }
    }

    private func header(_ cover: L13Cover, top: Bool) -> some View {
        VStack(spacing: CheinRadius.xs) {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: 36, height: 5)
                .padding(.top, CheinRadius.s)
            HStack {
                Text(title(cover).text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                CheinGlassClose { closeTop(panel) }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.s)
        }
        .contentShape(Rectangle())
        .gesture(dragGesture)
    }

    @ViewBuilder
    private func body(_ cover: L13Cover) -> some View {
        switch cover.body {
        case .walletMenu:
            rows([
                item(L13Copy.orders) { session.go(CheinLink.to("order-list")) },
                item(L13Copy.coupons) { session.go(CheinLink.to("coupon-wallet")) },
                item(L13Copy.invoices) { session.go(CheinLink.to("invoice-list")) },
                item(L13Copy.refreshWallet) { session.toast(L13Copy.walletFresh, haptic: .success) }
            ])
        case .ticketMenu(let refundOrderID):
            rows([
                item(L13Copy.viewOrder) {
                    let ticket = session.currentTicket
                    session.orderID = ticket.orderID
                    session.go(CheinLink.to("order-detail"))
                },
                item(L13Copy.requestTicketRefund, closes: refundOrderID != nil) {
                    if let refundOrderID {
                        session.go(CheinLink.to("refund"), params: ["id": refundOrderID])
                    } else {
                        stack.append(L13Cover(body: .refund))
                    }
                },
                item(L13Copy.contact, closes: false) { stack.append(L13Cover(body: .service)) }
            ])
        case .couponMenu:
            rows([
                item(L13Copy.couponPrefs) { session.go(CheinLink.to("settings")) },
                item(L13Copy.couponHelp, closes: false) { stack.append(L13Cover(body: .couponRules)) }
            ])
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
        case .map(let address):
            rows([
                item(L13Copy.appleMaps) { session.toast(L13Copy.openingApple, haptic: .light) },
                item(L13Copy.amap) { session.toast(L13Copy.openingAmap, haptic: .light) },
                item(L13Copy.copyAddress) { session.copyOutcome(address.text(lang), L13Copy.addressCopied) }
            ])
        case .call, .refund:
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
            CheinButton(L13Copy.copyInvite.text(lang), haptic: .light) {
                session.copyOutcome(CheinLink.to("ticket-wallet"), L13Copy.inviteCopied)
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
            serviceRow(L13Copy.liveSupport, L13Copy.liveSupportHours, "bubble.left") {
                closeTop(panel)
                session.go(CheinLink.to("channel-chat"), params: ["name": L13Copy.cheinSupport.zh])
            }
            serviceRow(L13Copy.phoneSupport, L13Copy.phoneNumber, "phone") {
                stack.append(L13Cover(body: .call))
            }
            serviceRow(L13Copy.complaint, L13Copy.complaintDetail, "square.and.pencil") {
                closeTop(panel)
                session.go(CheinLink.to("complaint"))
            }
        }
    }

    private var rules: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L13Text(copy: L13Copy.helpShow, style: .subhead, color: CheinColor.textSecondary)
            L13Text(copy: L13Copy.helpRefresh, style: .subhead, color: CheinColor.textSecondary)
            L13Text(copy: L13Copy.helpKeep, style: .subhead, color: CheinColor.textSecondary)
            CheinButton(L13Copy.gotIt.text(lang), haptic: .light) { closeTop(panel) }
        }
    }

    private var info: some View {
        let coupon = session.currentCoupon
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L13KVRow(label: L13Copy.stores.text(lang), value: coupon.merchant.text(lang))
            L13KVRow(label: L13Copy.terms.text(lang), value: coupon.detail.text(lang))
            L13KVRow(label: L13Copy.validUntil.text(lang), value: coupon.date.text(lang))
            CheinButton(L13Copy.navigateStore.text(lang), kind: .secondary, haptic: .light) {
                stack.append(L13Cover(body: .map(coupon.shop ?? coupon.merchant)))
            }
            CheinButton(L13Copy.gotIt.text(lang), haptic: .light) { closeTop(panel) }
        }
    }

    private func dialog(_ cover: L13Cover) -> some View {
        let refunding = cover.body.isRefund
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L13Text(copy: refunding ? L13Copy.refundAsk : L13Copy.callTitle, style: .title3, weight: .bold)
            L13Text(copy: refunding ? L13Copy.refundAskDetail : L13Copy.callDetail, style: .subhead, color: CheinColor.textSecondary)
            CheinButton(refunding ? L13Copy.requestTicketRefund.text(lang) : L13Copy.call.text(lang), haptic: .light) {
                drag = 0
                stack.removeAll()
                if refunding {
                    let ticket = session.currentTicket
                    session.orderID = ticket.orderID
                    session.go(CheinLink.to("refund"))
                } else {
                    CheinSupportLine.call { session.toast(L13Copy.calling, haptic: .light) }
                }
            }
            CheinButton(refunding ? L13Copy.notNow.text(lang) : L13Copy.cancel.text(lang), kind: .secondary, haptic: .selection) {
                closeTop(panel)
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
        .padding(CheinSpace.side)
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
        case .couponInfo: session.currentCoupon.name
        case .map(let address): address
        case .call: L13Copy.callTitle
        case .refund: L13Copy.refundAsk
        }
    }

    private func rows(_ items: [L13CoverItem]) -> some View {
        VStack(spacing: CheinSpace.side) {
            ForEach(items) { row in
                CheinButton(row.title.text(lang), kind: .secondary, haptic: .light) {
                    if row.closes, !stack.isEmpty { stack.removeLast() }
                    row.run()
                }
            }
        }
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

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                if pulling == false {
                    pulling = true
                    settle?.cancel()
                    settle = nil
                    dragOrigin = drag
                }
                let raw = dragOrigin + value.translation.height
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    drag = raw < 0 ? -pow(-raw, 0.7) : raw
                }
                let inside = raw > max(panel, 1) * 0.5
                if inside {
                    if coverZone == false {
                        coverZone = true
                        coverFelt = true
                        session.pulse(.light)
                    }
                } else {
                    coverZone = false
                }
            }
            .onEnded { value in
                pulling = false
                let height = max(panel, 1)
                let projected = dragOrigin + value.predictedEndTranslation.height
                let velocity = value.velocity.height
                let motion = velocity == 0 ? CheinMotion.sheet : L13Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity)
                if projected > height * 0.5 {
                    if coverFelt == false { session.pulse(.light) }
                    withAnimation(motion) { drag = height + CheinSpace.side }
                    settle = Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 340_000_000)
                        guard !Task.isCancelled else { return }
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) {
                            drag = 0
                            if !stack.isEmpty { stack.removeLast() }
                        }
                    }
                } else {
                    if coverFelt == false { session.pulse(.selection) }
                    withAnimation(motion) { drag = 0 }
                }
                coverZone = false
                coverFelt = false
            }
    }

    private func closeTop(_ height: CGFloat) {
        session.pulse(.light)
        withAnimation(stack.last?.menu == true || stack.last?.dialog == true ? CheinMotion.pop : CheinMotion.sheet) {
            if stack.last?.dialog != true { drag = height }
            if !stack.isEmpty { stack.removeLast() }
        }
    }
}

private extension L13Cover.Body {
    var isRefund: Bool {
        if case .refund = self { return true }
        return false
    }
}

struct L13CoverItem: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let closes: Bool
    let run: () -> Void
}
