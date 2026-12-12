import SwiftUI
import CheinDesign

struct L13TicketWalletView: View {
    let state: String
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    @State private var index = 0
    @State private var flipped = false
    @State private var qr: String = "idle"
    @State private var seed = 1
    @State private var drag: CGFloat = 0

    private var tickets: [L13Ticket] { L13Fixtures.tickets }
    private var current: L13Ticket { tickets[min(max(index, 0), tickets.count - 1)] }

    var body: some View {
        ZStack {
            if showsDeck {
                L13ToneColor.ink(current.tone).opacity(0.22)
                    .ignoresSafeArea()
            }
            VStack(alignment: .leading, spacing: 0) {
                L13LargeTitle(copy: L13Copy.tickets)
                deckOrStatus
                Spacer(minLength: 0)
            }
        }
        .modifier(L13Chrome(title: L13Copy.tickets, showsHeading: false, clear: true, trailing: .ticketWalletMenu))
        .safeAreaInset(edge: .bottom) {
            if showsDeck && !current.locked && !current.noGame {
                L13Pill(title: (current.completed ? L13Copy.viewRecord : L13Copy.startGame).text(lang)) {
                    start()
                }
                .padding(CheinSpace.side)
            }
        }
        .onAppear(perform: applyState)
        .task(id: qr) {
            guard qr == "loading" else { return }
            try? await Task.sleep(nanoseconds: 650_000_000)
            if qr == "loading" { qr = "ready" }
        }
    }

    private var showsDeck: Bool {
        switch state {
        case "loading", "empty", "error", "signed-out", "focus-missing": false
        default: true
        }
    }

    @ViewBuilder
    private var deckOrStatus: some View {
        switch state {
        case "loading":
            VStack(spacing: CheinSpace.side) {
                RoundedRectangle(cornerRadius: CheinRadius.l, style: .continuous)
                    .fill(CheinColor.surface)
                    .aspectRatio(2.0 / 3.0, contentMode: .fit)
                    .padding(.horizontal, CheinSpace.sectionTop)
                L13Text(copy: L13Copy.loadingTickets, style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
            }
            .padding(.top, CheinSpace.sectionTop)
        case "error":
            L13StatusBlock(title: L13Copy.walletError, detail: L13Copy.walletErrorDetail, symbol: "exclamationmark.triangle", actionTitle: L13Copy.retry) {
                session.pulse(.success)
            }
        case "focus-missing":
            L13StatusBlock(title: L13Copy.focusMissing, detail: L13Copy.focusMissingDetail, symbol: "exclamationmark.triangle", actionTitle: L13Copy.retry) {
                session.pulse(.success)
            }
        case "signed-out":
            L13StatusBlock(title: L13Copy.walletLogin, detail: L13Copy.walletLoginDetail, symbol: "person", actionTitle: L13Copy.logIn) {
                session.go("login")
            }
        case "empty":
            L13StatusBlock(title: L13Copy.noTickets, detail: L13Copy.noTicketsDetail, symbol: "ticket", actionTitle: L13Copy.explore) {
                session.go("activity-list")
            }
        default:
            deck
        }
    }

    private var deck: some View {
        VStack(spacing: CheinSpace.side) {
            if let team = current.team, !flipped {
                Button {
                    session.go("team-detail")
                } label: {
                    HStack(spacing: CheinSpace.side) {
                        Text(L13Copy.myTeam.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                        Text(team.title.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(team.count)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(.ultraThinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            card(current)
                .aspectRatio(2.0 / 3.0, contentMode: .fit)
                .padding(.horizontal, CheinSpace.sectionTop)
                .offset(x: drag)
                .gesture(swipe)
                .contextMenu {
                    Button(L13Copy.showCode.text(lang)) { openCode() }
                    Button(L13Copy.share.text(lang)) { session.openShare() }
                    Button(L13Copy.transfer.text(lang)) { session.toast(L13Copy.transferOutcome, haptic: .selection) }
                    Button(L13Copy.addCalendar.text(lang)) { session.toast(L13Copy.calendarAdded, haptic: .success) }
                    Button(L13Copy.requestRefund.text(lang), role: .destructive) { confirmRefund() }
                }
            if tickets.count > 1 {
                Text(L13Copy.count(index + 1, tickets.count).text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            HStack(spacing: CheinSpace.side) {
                if index > 0 {
                    neighbor(tickets[index - 1], forward: false)
                }
                if index < tickets.count - 1 {
                    neighbor(tickets[index + 1], forward: true)
                }
            }
            if state == "normal" {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.side) {
                        L13Pill(title: L13Copy.companionSeats.text(lang), role: .secondary, fills: false, tall: false) {
                            session.sheet = .companionSeats
                        }
                        L13Pill(title: L13Copy.inviteCompanion.text(lang), role: .secondary, fills: false, tall: false) {
                            session.sheet = .squadInvite
                        }
                        L13Pill(title: L13Copy.byTheme.text(lang), role: .secondary, fills: false, tall: false) {
                            session.go("topic-tickets")
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
        }
        .padding(.top, CheinSpace.side)
    }

    private func neighbor(_ ticket: L13Ticket, forward: Bool) -> some View {
        Button {
            move(forward ? 1 : -1)
        } label: {
            Text(ticket.title.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(L13Copy.adjacentTicket(next: forward, name: ticket.title.text(lang)).text(lang)))
    }

    private func card(_ ticket: L13Ticket) -> some View {
        ZStack {
            front(ticket)
                .opacity(flipped ? 0 : 1)
            if !ticket.locked {
                back(ticket)
                    .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
                    .opacity(flipped ? 1 : 0)
            }
        }
        .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
        .animation(CheinMotion.pop, value: flipped)
        .onTapGesture { flip() }
    }

    private func front(_ ticket: L13Ticket) -> some View {
        VStack(spacing: CheinSpace.side) {
            HStack {
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(L13ToneColor.ink(ticket.tone), in: Circle())
            }
            Text(ticket.title.text(lang))
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(ticket.subtitle.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let tag = ticket.tag {
                Text(tag.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                .fill(L13ToneColor.ink(ticket.tone).opacity(0.25))
                .overlay {
                    Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                        .font(.chein(.largeTitle))
                        .foregroundStyle(CheinColor.textTertiary)
                }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.l))
        .opacity(ticket.locked ? 0.55 : 1)
    }

    private func back(_ ticket: L13Ticket) -> some View {
        VStack(spacing: CheinSpace.side) {
            Text(ticket.title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if ticket.completed {
                VStack(spacing: CheinRadius.s) {
                    L13Text(copy: L13Copy.cleared, style: .title3, weight: .bold, color: CheinColor.success, alignment: .center)
                    L13Text(copy: L13Copy.clearedNoCode, style: .footnote, color: CheinColor.primaryText, alignment: .center)
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity)
                .background(CheinColor.success.opacity(0.15), in: CheinRadius.continuous(CheinRadius.m))
            } else if qr == "loading" {
                L13Text(copy: L13Copy.generating, style: .subhead, color: CheinColor.primaryText, alignment: .center)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3)
                    .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.m))
            } else if qr == "error" {
                Button {
                    qr = "loading"
                    seed += 1
                    session.pulse(.light)
                } label: {
                    L13Text(copy: L13Copy.regenerate, style: .body, weight: .semibold, color: CheinColor.primaryText, alignment: .center)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.m))
            } else if qr == "ready" {
                L13QRCode(seed: ticket.id + "\(seed)")
                    .padding(CheinSpace.side)
                    .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.m))
            }
            if let expiry = ticket.expiry {
                Text(expiry.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.primaryText.opacity(0.6))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !ticket.completed {
                Button {
                    session.ticketID = ticket.id
                    session.go("ticket-detail")
                } label: {
                    Label(L13Copy.showFull.text(lang), systemImage: "qrcode")
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryFill)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryText, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.l))
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: CheinSpace.side)
            .onChanged { value in
                guard !flipped else { return }
                if abs(value.translation.width) > abs(value.translation.height) {
                    drag = value.translation.width
                }
            }
            .onEnded { value in
                defer { drag = 0 }
                guard !flipped, abs(value.translation.width) > CheinSpace.rowHeight else { return }
                move(value.translation.width < 0 ? 1 : -1)
            }
    }

    private func move(_ delta: Int) {
        let next = index + delta
        guard next >= 0, next < tickets.count else { return }
        index = next
        flipped = false
        qr = "idle"
        session.pulse(.selection)
    }

    private func flip() {
        if current.locked {
            let tag = current.tag?.text(lang) ?? ""
            if current.tag?.zh == L13Copy.refunding.zh {
                session.toast(L13Copy.refundLocked, haptic: .warning)
            } else {
                session.toast(L13Copy.lockedLater(tag), haptic: .warning)
            }
            return
        }
        flipped.toggle()
        if flipped && !current.completed {
            qr = "loading"
        } else if !flipped {
            qr = "idle"
        }
        session.pulse(.light)
    }

    private func applyState() {
        if state == "locked" {
            index = tickets.firstIndex { $0.locked } ?? 0
            flipped = false
        } else if state == "flipped" || state == "qr-error" {
            index = 0
            flipped = true
            qr = state == "qr-error" ? "error" : "ready"
        }
    }

    private func start() {
        if current.completed {
            session.orderID = current.orderID
            session.go("order-detail", state: "done")
            return
        }
        session.ticketID = current.id
        session.go("play-session")
        session.pulse(.medium)
    }

    private func openCode() {
        guard !current.locked else { flip(); return }
        session.ticketID = current.id
        session.go("ticket-detail")
    }

    private func confirmRefund() {
        session.ask(L13Dialog(
            title: L13Copy.refundAsk,
            message: L13Copy.refundAskDetail,
            confirm: L13Copy.requestRefund,
            cancel: L13Copy.notNow,
            destructive: true,
            onConfirm: {
                session.orderID = current.orderID
                session.go("refund")
            }
        ))
    }
}

struct L13TicketDetailView: View {
    let state: String
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    @State private var bright = true
    @State private var land = false
    @State private var seed = 0
    @State private var left = 30
    @State private var retrying = false

    private var ticket: L13Ticket { L13Fixtures.ticket(session.ticketID) }
    private var order: L13Order { session.order(id: ticket.orderID) }

    var body: some View {
        Group {
            switch state {
            case "loading":
                L13Skeleton(rows: 5)
            case "used":
                used
            case "expired":
                expired
            default:
                present
            }
        }
        .modifier(L13Chrome(title: L13Copy.entryCode, trailing: .ticketDetailMenu))
        .onAppear {
            if state == "landscape" { land = true }
            if bright && state == "normal" {
                session.toast(L13Copy.maxBright, haptic: .light)
            }
        }
        .task(id: state) {
            guard state == "normal" || state == "landscape" else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                left -= 1
                if left <= 0 {
                    left = 30
                    seed += 1
                }
            }
        }
    }

    private var present: some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
                if state == "offline" {
                    L13Banner(copy: L13Copy.offlineBanner, symbol: "wifi.slash")
                }
                card
                    .rotationEffect(.degrees(land ? 90 : 0))
                    .animation(CheinMotion.push, value: land)
                tools
                L13Text(copy: L13Copy.dynamicNote, style: .caption, color: CheinColor.textTertiary, alignment: .center)
            }
            .padding(CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop)
        }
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
                .foregroundStyle(CheinColor.primaryText.opacity(0.6))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            qr
            countdown
            meta
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.l))
        .opacity(bright ? 1 : 0.85)
    }

    @ViewBuilder
    private var qr: some View {
        if state == "error" {
            ZStack {
                L13QRCode(seed: "error", dimmed: true)
                VStack(spacing: CheinSpace.side) {
                    Text(L13Copy.codeFailed.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        retrying = true
                        session.pulse(.light)
                        Task {
                            try? await Task.sleep(nanoseconds: 700_000_000)
                            retrying = false
                            session.toast(L13Copy.codeRefreshed, haptic: .success)
                        }
                    } label: {
                        Text((retrying ? L13Copy.generating : L13Copy.tapRetry).text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.primaryFill)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.primaryText, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        } else {
            Button(action: refresh) {
                L13QRCode(seed: ticket.id + "\(seed)")
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(L13Copy.qrCode.text(lang)))
        }
    }

    private var countdown: some View {
        HStack(spacing: CheinSpace.side) {
            if state == "offline" {
                Text(L13Copy.offlineCode.text(lang))
            } else if state == "error" {
                Text(L13Copy.codeMissing.text(lang))
            } else {
                Text(L13Copy.qrSeconds(left).text(lang))
            }
            if state != "error" {
                Button(action: refresh) {
                    Label(L13Copy.refresh.text(lang), systemImage: "arrow.clockwise")
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
        }
        .font(.chein(.caption))
        .foregroundStyle(CheinColor.primaryText.opacity(0.6))
        .fixedSize(horizontal: false, vertical: true)
    }

    private var meta: some View {
        VStack(spacing: CheinRadius.s) {
            metaRow(L13Copy.ticketType, L13Copy.times(order.qty, order.ticket.text(lang)).text(lang))
            metaRow(L13Copy.validUntil, (ticket.expiry ?? L13Copy.dash).text(lang))
            Button {
                session.copyOutcome(order.number, L13Copy.orderCopied)
            } label: {
                metaRow(L13Copy.orderNumber, shortNumber)
            }
            .buttonStyle(.plain)
        }
    }

    private var shortNumber: String {
        let number = order.number
        guard number.count > 10 else { return number }
        return "\(number.prefix(6))…\(number.suffix(4))"
    }

    private func metaRow(_ label: CheinCopy, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.primaryText.opacity(0.55))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinSpace.side)
            Text(value)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minHeight: CheinHit.minimum)
    }

    private var tools: some View {
        HStack(spacing: CheinSpace.side) {
            tool(L13Copy.brighten, "sun.max", bright) {
                bright.toggle()
                session.toast(bright ? L13Copy.maxBright : L13Copy.brightRestored, haptic: .light)
            }
            tool(L13Copy.landscape, "rotate.right", land) {
                land.toggle()
                session.pulse(.selection)
            }
            tool(L13Copy.wallet, "wallet.pass", false) {
                session.sheet = .walletPass
                session.pulse(.light)
            }
        }
    }

    private func tool(_ title: CheinCopy, _ symbol: String, _ on: Bool, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            VStack(spacing: CheinRadius.s) {
                Image(systemName: symbol)
                    .font(.chein(.body))
                Text(title.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            .padding(CheinRadius.s)
            .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(.plain)
    }

    private func refresh() {
        seed += 1
        left = 30
        session.toast(L13Copy.codeRefreshed, haptic: .light)
    }

    private var used: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: "checkmark")
                .font(.chein(.title1, weight: .bold))
                .foregroundStyle(CheinColor.success)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
            L13Text(copy: L13Copy.redeemed, style: .title2, weight: .bold, alignment: .center)
            L13Text(copy: L13Copy.redeemedEntry, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            L13Text(copy: L13Copy.ticketLine(ticket.title.text(lang), order.qty, order.ticket.text(lang)), style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            L13Pill(title: L13Copy.startGame.text(lang)) {
                session.ticketID = ticket.id
                session.go("play-session")
            }
            L13Pill(title: L13Copy.backTickets.text(lang), role: .secondary) { session.back() }
        }
        .padding(CheinSpace.side)
    }

    private var expired: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: "clock")
                .font(.chein(.title1, weight: .bold))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
            L13Text(copy: L13Copy.expiredTicket, style: .title2, weight: .bold, alignment: .center)
            L13Text(copy: L13Copy.expiredTicketDetail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            L13Pill(title: L13Copy.otherSessions.text(lang)) { session.go("activity-list") }
            L13Pill(title: L13Copy.viewOrder.text(lang), role: .secondary) {
                session.orderID = ticket.orderID
                session.go("order-detail")
            }
        }
        .padding(CheinSpace.side)
    }
}
