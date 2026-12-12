import SwiftUI
import CheinDesign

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
    static let ring: CGFloat = 84
    static let hole: CGFloat = 18
    static let swipe: CGFloat = 60
    static let landMargin: CGFloat = 40
    static let startWidth: CGFloat = 247
    static let reflectGap: CGFloat = 6
    static let goBadge: CGFloat = 33
    static let toolHeight: CGFloat = 60
}

enum L13TicketPaint {
    static func badge(_ id: String) -> Color {
        switch id {
        case "w2":
            Color(red: 124 / 255, green: 240 / 255, blue: 160 / 255)
        case "w5":
            Color(red: 90 / 255, green: 169 / 255, blue: 255 / 255)
        case "w1", "w7":
            Color(red: 232 / 255, green: 184 / 255, blue: 107 / 255)
        default:
            Color(red: 232 / 255, green: 198 / 255, blue: 106 / 255)
        }
    }

    /// Prototype refresh link `#0a64d6`. CheinDesign accent is `#0A84FF`.
    static let refreshLink = Color(red: 10 / 255, green: 100 / 255, blue: 214 / 255)
    static let launchFill = Color(red: 232 / 255, green: 232 / 255, blue: 232 / 255)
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
                withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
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
        HStack(alignment: .center, spacing: CheinSpace.side) {
            Image(systemName: "wifi.slash")
                .font(.chein(.body, weight: .semibold))
            Text(copy.text(lang))
                .font(.chein(.subhead))
                .fixedSize(horizontal: false, vertical: true)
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
                            .font(.chein(.subhead, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                        if busy {
                            ProgressView()
                                .controlSize(.small)
                        }
                    }
                    .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
                .disabled(busy)
                .cheinHaptic(.light, trigger: taps)
            }
        }
        .foregroundStyle(CheinColor.destructive)
        .padding(CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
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
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            tool(L13Copy.brighten, "sun.max", bright, onBright)
            tool(L13Copy.landscape, "rotate.right", land, onLand)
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
            .frame(maxWidth: .infinity, minHeight: L13PresentMetrics.toolHeight)
            .padding(.vertical, CheinRadius.xs)
            .padding(.horizontal, CheinRadius.s)
            .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(.plain)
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

struct L13TicketWalletView: View {
    let state: String
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    @State private var live: String
    @State private var index = 0
    @State private var flipped = false
    @State private var qr = "idle"
    @State private var seed = 1
    @State private var bumpSeed = false
    @State private var drag: CGFloat = 0
    @State private var swiping = false
    @State private var launching = false
    @State private var lit = false
    @State private var launchHaptic = 0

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

    private var tickets: [L13Ticket] { L13Fixtures.tickets }
    private var current: L13Ticket { tickets[min(max(index, 0), tickets.count - 1)] }

    private var showsDeck: Bool {
        switch live {
        case "normal", "flipped", "qr-error", "locked": true
        case "loading", "empty", "error", "signed-out", "focus-missing": false
        default: false
        }
    }

    private var showStart: Bool { showsDeck && !current.locked && !current.noGame }

    var body: some View {
        ZStack {
            if showsDeck {
                atmosphere
            }
            VStack(alignment: .leading, spacing: 0) {
                L13LargeTitle(copy: L13Copy.tickets)
                if showsDeck {
                    teamSlot
                    deck
                    if live == "normal" {
                        pills
                            .padding(.top, CheinSpace.side)
                            .padding(.bottom, CheinRadius.xs)
                    }
                } else {
                    status
                }
                Spacer(minLength: 0)
            }
            burst
        }
        .modifier(L13Chrome(title: L13Copy.tickets, showsHeading: false, clear: true, trailing: .ticketWalletMenu))
        .safeAreaInset(edge: .bottom) {
            if showsDeck {
                startButton
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.xs)
            }
        }
        .task(id: qr) { await resolveCode() }
        .task(id: launching) { await finishLaunch() }
    }

    private var atmosphere: some View {
        ZStack {
            L13TicketPaint.badge(current.id)
                .opacity(0.55)
                .blur(radius: 70)
                .scaleEffect(1.4)
            LinearGradient(
                colors: [
                    CheinColor.ground.opacity(0.55),
                    CheinColor.ground.opacity(0.72),
                    CheinColor.ground.opacity(0.92)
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
            .animation(.timingCurve(0.6, 0, 0.4, 1, duration: 0.55).delay(0.45), value: launching)
    }

    @ViewBuilder
    private var status: some View {
        switch live {
        case "loading":
            VStack(spacing: CheinSpace.side) {
                RoundedRectangle(cornerRadius: CheinRadius.l, style: .continuous)
                    .fill(CheinColor.surface)
                    .aspectRatio(L13PresentMetrics.deckWidth / L13PresentMetrics.deckHeight, contentMode: .fit)
                    .frame(maxWidth: L13PresentMetrics.deckWidth)
                    .frame(maxWidth: .infinity)
                L13Text(copy: L13Copy.loadingTickets, style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
            }
            .padding(.top, CheinSpace.sectionTop)
            .padding(.horizontal, CheinSpace.side)
        case "error":
            L13BusyStatus(title: L13Copy.walletError, detail: L13Copy.walletErrorDetail, actionTitle: L13Copy.retry) {
                live = "normal"
                session.pulse(.success)
            }
        case "focus-missing":
            L13BusyStatus(title: L13Copy.focusMissing, detail: L13Copy.focusMissingDetail, actionTitle: L13Copy.retry) {
                live = "normal"
                session.pulse(.success)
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
        ZStack {
            if let team = current.team, !flipped {
                Button {
                    session.go(CheinLink.to("team-detail"))
                } label: {
                    HStack(spacing: CheinRadius.xs) {
                        Text(L13Copy.myTeam.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(team.title.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(team.count)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .monospacedDigit()
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinRadius.xs)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.surface.opacity(0.72), in: Capsule())
                    .overlay {
                        Capsule().stroke(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CheinCopy(zh: "打开我的队伍", en: "Open my team").text(lang)))
            }
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        .padding(.horizontal, CheinSpace.side)
    }

    private var deck: some View {
        GeometryReader { geo in
            let reserved = CheinSpace.side + CheinRadius.xs
            let cardH = min(L13PresentMetrics.deckHeight, max(CheinSpace.rowHeight * 4, geo.size.height - reserved))
            let cardW = min(
                L13PresentMetrics.deckWidth,
                cardH * L13PresentMetrics.deckWidth / L13PresentMetrics.deckHeight,
                max(CheinSpace.rowHeight * 3, geo.size.width - CheinSpace.rowHeight)
            )
            VStack(spacing: CheinRadius.xs) {
                ZStack {
                    ForEach(Array(tickets.enumerated()), id: \.element.id) { item in
                        let offset = item.offset - index
                        deckCard(item.element, offset: offset, size: CGSize(width: cardW, height: cardH))
                    }
                    strips(height: cardH * 0.86)
                }
                .frame(height: cardH)
                .scaleEffect(launching ? 1.18 : 1)
                .offset(y: launching ? -20 : 0)
                .opacity(launching ? 0 : 1)
                .animation(.timingCurve(0.5, 0, 0.2, 1, duration: 0.5).delay(0.3), value: launching)
                .simultaneousGesture(swipe)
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
                        .foregroundStyle(CheinColor.textTertiary)
                        .monospacedDigit()
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.top, CheinRadius.xs)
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
        let face = L13TicketFace(
            ticket: ticket,
            flipped: isCurrent && flipped,
            qr: qr,
            seed: seed,
            dragging: swiping && isCurrent,
            drag: drag,
            onFlip: flip,
            onRetry: regenerate,
            onFull: { openCode(ticket) }
        )
        .frame(width: size.width, height: size.height)
        .rotation3DEffect(
            .degrees(offset == 0 ? 0 : (offset < 0 ? -18 : 18)),
            axis: (x: 0, y: 1, z: 0),
            anchor: offset < 0 ? .trailing : .leading,
            perspective: 0.5
        )
        .scaleEffect(offset == 0 ? 1 : (abs(offset) == 1 ? 0.86 : 0.8))
        .offset(x: CGFloat(offset) * (size.width + L13PresentMetrics.neighborGap) + (abs(offset) <= 1 ? drag : 0))
        .brightness(offset == 0 ? 0 : -0.45)
        .opacity(hidden ? 0 : 1)
        .zIndex(isCurrent ? 2 : 1)
        .allowsHitTesting(!hidden && !launching)
        .accessibilityElement(children: isCurrent && flipped ? .contain : .ignore)
        .accessibilityLabel(Text(cardAccess(ticket, offset: offset)))
        .accessibilityAddTraits(.isButton)
        .accessibilityHidden(hidden)
        .animation(CheinMotion.push, value: index)
        .animation(CheinMotion.pop, value: flipped)
        return Group {
            if isCurrent && !flipped {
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
            } else if isCurrent {
                face
            } else {
                face
                    .contentShape(Rectangle())
                    .onTapGesture {
                        guard !swiping, !launching else { return }
                        go(to: index + offset)
                    }
            }
        }
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: CheinSpace.side)
            .onChanged { value in
                guard !flipped, !launching else { return }
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                swiping = true
                drag = value.translation.width
            }
            .onEnded { value in
                let dx = value.translation.width
                let horizontal = abs(dx) > abs(value.translation.height)
                let next = index + (dx < 0 ? 1 : -1)
                let commit = swiping && !flipped && horizontal && abs(dx) > L13PresentMetrics.swipe && next >= 0 && next < tickets.count
                if commit {
                    withAnimation(CheinMotion.push) {
                        drag = 0
                        index = next
                        flipped = false
                        qr = "idle"
                        bumpSeed = false
                    }
                    session.pulse(.selection)
                } else {
                    withAnimation(CheinMotion.swipeBackCancel) { drag = 0 }
                }
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 80_000_000)
                    swiping = false
                }
            }
    }

    private var pills: some View {
        L13Flow(spacing: CheinRadius.xs) {
            deckPill(
                L13Copy.companionSeats,
                symbol: "person.2",
                badge: "1",
                chevron: false,
                access: CheinCopy(zh: "同行座位，1 个待领取", en: "Companion seats, 1 to claim")
            ) {
                session.sheet = .companionSeats
                session.pulse(.selection)
            }
            deckPill(L13Copy.inviteCompanion, symbol: "person.2", badge: nil, chevron: false, access: nil) {
                session.sheet = .squadInvite
                session.pulse(.selection)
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
            .background(CheinColor.secondaryFill, in: Capsule())
            .overlay {
                Capsule().stroke(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text((access ?? title).text(lang)))
    }

    private var startButton: some View {
        let title = current.completed ? L13Copy.viewRecord : L13Copy.startGame
        return Button(action: start) {
            ZStack {
                Capsule()
                    .fill(L13TicketPaint.launchFill)
                    .scaleEffect(x: launching ? 1 : 0.001, y: 1, anchor: .leading)
                Capsule()
                    .fill(CheinColor.textPrimary.opacity(0.9))
                    .frame(width: 64)
                    .rotationEffect(.degrees(-18))
                    .offset(x: lit ? 300 : -90)
                    .allowsHitTesting(false)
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
            .frame(width: L13PresentMetrics.startWidth)
            .frame(minHeight: CheinSpace.cta)
            .background(CheinColor.primaryFill, in: Capsule())
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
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
            withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: 1.1).delay(0.12)) { lit = true }
        }
        .animation(.timingCurve(0.4, 0, 0.2, 1, duration: 0.5), value: launching)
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

    private func go(to next: Int) {
        guard next >= 0, next < tickets.count, next != index, !launching else { return }
        withAnimation(CheinMotion.push) {
            index = next
            flipped = false
            qr = "idle"
            bumpSeed = false
            drag = 0
        }
        session.pulse(.selection)
    }

    private func flip() {
        guard !launching else { return }
        if current.locked {
            if current.tag?.zh == L13Copy.refunding.zh {
                session.toast(L13Copy.refundLocked, haptic: .warning)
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
        session.go(CheinLink.to("ticket-detail"))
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
        guard qr == "loading" else { return }
        let bump = bumpSeed
        try? await Task.sleep(nanoseconds: bump ? 700_000_000 : 650_000_000)
        guard !Task.isCancelled, qr == "loading" else { return }
        if bump { seed += 1 }
        qr = "ready"
    }

    private func finishLaunch() async {
        guard launching else { return }
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        guard !Task.isCancelled, launching else { return }
        session.ticketID = current.id
        session.go(CheinLink.to("play-session"))
        launching = false
    }
}

private struct L13TicketFace: View {
    let ticket: L13Ticket
    let flipped: Bool
    let qr: String
    let seed: Int
    let dragging: Bool
    let drag: CGFloat
    let onFlip: () -> Void
    let onRetry: () -> Void
    let onFull: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack {
            front
                .opacity(flipped ? 0 : 1)
                .allowsHitTesting(!flipped)
            if !ticket.locked {
                back
                    .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
                    .opacity(flipped ? 1 : 0)
                    .allowsHitTesting(flipped)
            }
        }
        .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
        .animation(.timingCurve(0.2, 0.9, 0.25, 1.08, duration: 0.62), value: flipped)
    }

    private var front: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack(alignment: .top) {
                LinearGradient(colors: [CheinColor.surface, CheinColor.ground], startPoint: .top, endPoint: .bottom)
                cover
                    .padding(.horizontal, w * 14.5 / L13PresentMetrics.deckWidth)
                    .padding(.top, h * 154 / L13PresentMetrics.deckHeight)
                    .padding(.bottom, h * 14.5 / L13PresentMetrics.deckHeight)
                VStack(spacing: 0) {
                    Text(ticket.title.text(lang))
                        .font(.chein(.title2, weight: .semibold))
                        .tracking(0.5)
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, h * 54 / L13PresentMetrics.deckHeight)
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
                .padding(.horizontal, w * 25 / L13PresentMetrics.deckWidth)
                Image(systemName: "arrow.up.right")
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: 33, height: 33)
                    .background(L13TicketPaint.badge(ticket.id), in: Circle())
                    .padding(.top, h * 14.5 / L13PresentMetrics.deckHeight)
                    .padding(.trailing, w * 17 / L13PresentMetrics.deckWidth)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .accessibilityHidden(true)
                holes
                specular
            }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.l))
        .grayscale(ticket.locked ? 1 : 0)
        .opacity(ticket.locked ? 0.55 : 1)
        .contentShape(Rectangle())
        .onTapGesture(perform: onFlip)
    }

    private var cover: some View {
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
                        .frame(minHeight: 32)
                        .background(CheinColor.primaryText, in: Capsule())
                        .contentShape(Rectangle().inset(by: -6))
                }
                .buttonStyle(.plain)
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

    private var codeBox: some View {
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
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CheinCopy(zh: "重新生成入场码", en: "Regenerate the entry code").text(lang)))
            } else if qr == "ready" {
                L13QRCode(seed: ticket.id + "\(seed)")
                    .padding(CheinRadius.xs)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onFlip)
            } else {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onFlip)
            }
        }
        .frame(maxWidth: L13PresentMetrics.walletCode, maxHeight: L13PresentMetrics.walletCode)
        .aspectRatio(1, contentMode: .fit)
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
    @State private var live: String
    @State private var bright = true
    @State private var land: Bool
    @State private var seed = 0
    @State private var left = 30
    @State private var retrying = false
    @State private var brightTold: Date?

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
        _land = State(initialValue: state == "landscape")
    }

    private var ticket: L13Ticket { L13Fixtures.ticket(session.ticketID) }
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
            case "normal", "error", "offline", "landscape":
                present
            default:
                present
            }
        }
        .modifier(L13Chrome(title: L13Copy.entryCode, trailing: .ticketDetailMenu))
        .onAppear(perform: announceBright)
        .onChange(of: live) { _, _ in announceBright() }
        .task(id: live) { await tick() }
    }

    private var loading: some View {
        RoundedRectangle(cornerRadius: CheinRadius.l, style: .continuous)
            .fill(CheinColor.surface)
            .frame(width: L13PresentMetrics.cardWidth, height: L13PresentMetrics.ticketLoadHeight)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.top, CheinSpace.side)
            .accessibilityLabel(Text(L13Copy.entryCode.text(lang)))
    }

    private var present: some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
                if live == "offline" {
                    L13ErrBanner(copy: L13Copy.offlineBanner)
                }
                card
                    .rotationEffect(.degrees(land ? 90 : 0))
                    .scaleEffect(land ? 0.8 : 1)
                    .padding(.vertical, land ? L13PresentMetrics.landMargin : 0)
                    .animation(CheinMotion.push, value: land)
                L13PresentTools(bright: bright, land: land, onBright: toggleBright, onLand: toggleLand, onWallet: openWallet)
                L13Text(copy: L13Copy.dynamicNote, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                Button {
                    live = "used"
                    session.pulse(.light)
                } label: {
                    Text(CheinCopy(zh: "模拟：工作人员扫码核销", en: "Simulate: staff scans and redeems").text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
            .padding(CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop)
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

    private var card: some View {
        VStack(spacing: CheinSpace.side) {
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
            qrBlock
            countdown
            meta
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.card)
        .frame(maxWidth: L13PresentMetrics.cardWidth)
        .frame(maxWidth: .infinity)
        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.l))
        .overlay { holes }
        .brightness(bright ? 0.08 : 0)
        .shadow(color: CheinColor.textPrimary.opacity(bright ? 0.25 : 0), radius: bright ? 30 : 0)
        .animation(CheinMotion.push, value: bright)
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
        ZStack {
            if live == "error" {
                L13QRCode(seed: "error", dimmed: true)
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
                    .buttonStyle(.plain)
                }
                .padding(CheinSpace.side)
            } else {
                Button(action: refresh) {
                    L13QRCode(seed: ticket.id + "\(seed)")
                        .padding(CheinRadius.s)
                        .overlay { if live != "offline" { L13ScanBand() } }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CheinCopy(zh: "点击刷新二维码", en: "Tap to refresh the QR code").text(lang)))
            }
        }
        .frame(maxWidth: L13PresentMetrics.codeBox, maxHeight: L13PresentMetrics.codeBox)
        .aspectRatio(1, contentMode: .fit)
        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.m))
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .overlay {
            RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                .stroke(CheinColor.primaryText.opacity(0.08), lineWidth: 0.5)
        }
    }

    private var countdown: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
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
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var meta: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L13Dash(color: CheinColor.primaryText.opacity(0.15))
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
                    HStack(spacing: CheinRadius.xs) {
                        Text(shortNumber)
                            .font(.chein(.footnote, weight: .semibold))
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                        Image(systemName: "doc.on.doc")
                            .font(.chein(.caption))
                    }
                    .foregroundStyle(CheinColor.primaryText)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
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
                .font(.chein(.footnote, weight: .semibold))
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
            VStack(spacing: CheinSpace.side) {
                L13ResultRing(symbol: "checkmark", tint: CheinColor.success, fill: CheinColor.success.opacity(0.18))
                L13Text(copy: L13Copy.redeemed, style: .title2, weight: .bold, alignment: .center)
                L13Text(copy: L13Copy.redeemedEntry, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                L13Text(
                    copy: CheinCopy(
                        zh: "\(ticket.title.zh) · \(order.ticket.zh) × \(order.qty)",
                        en: "\(ticket.title.en) · \(order.ticket.en) × \(order.qty)"
                    ),
                    style: .subhead,
                    color: CheinColor.textSecondary,
                    alignment: .center
                )
                CheinButton(L13Copy.startGame.text(lang), haptic: .medium) {
                    session.ticketID = ticket.id
                    session.go(CheinLink.to("play-session"))
                }
                CheinButton(L13Copy.backTickets.text(lang), kind: .secondary, haptic: .selection) {
                    session.back()
                }
            }
            .padding(CheinSpace.side)
        }
    }

    private var expired: some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
                L13ResultRing(symbol: "clock", tint: CheinColor.textSecondary, fill: CheinColor.surface)
                L13Text(copy: L13Copy.expiredTicket, style: .title2, weight: .bold, alignment: .center)
                L13Text(copy: L13Copy.expiredTicketDetail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                CheinButton(L13Copy.otherSessions.text(lang), haptic: .light) {
                    session.go(CheinLink.to("activity-list"))
                }
                CheinButton(L13Copy.viewOrder.text(lang), kind: .secondary, haptic: .light) {
                    session.orderID = ticket.orderID
                    session.go(CheinLink.to("order-detail"))
                }
            }
            .padding(CheinSpace.side)
        }
    }

    private func toggleBright() {
        bright.toggle()
        session.toast(bright ? L13Copy.maxBright : L13Copy.brightRestored, haptic: .light)
    }

    private func toggleLand() {
        land.toggle()
        session.pulse(.selection)
    }

    private func openWallet() {
        session.sheet = .walletPass
        session.pulse(.light)
    }

    private func refresh() {
        seed += 1
        left = 30
        session.toast(L13Copy.codeRefreshed, haptic: .light)
    }

    private func retry() {
        guard !retrying else { return }
        retrying = true
        session.pulse(.light)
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
        session.toast(L13Copy.maxBright, haptic: .light)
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
