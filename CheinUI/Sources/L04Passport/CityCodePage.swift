import SwiftUI
import CheinDesign

enum L04QR {
    static func cells(seed: Int) -> [Bool] {
        var hash = seed * 9301 + 49297
        var cells: [Bool] = []
        cells.reserveCapacity(625)
        for index in 0..<625 {
            let x = index % 25
            let y = index / 25
            let finder: (Int, Int) -> Bool = { originX, originY in
                x >= originX && x < originX + 7 && y >= originY && y < originY + 7
            }
            let on: Bool
            if finder(0, 0) || finder(18, 0) || finder(0, 18) {
                let localX = x >= 18 ? x - 18 : x
                let localY = y >= 18 ? y - 18 : y
                on = localX == 0 || localX == 6 || localY == 0 || localY == 6 || (localX >= 2 && localX <= 4 && localY >= 2 && localY <= 4)
            } else {
                hash = (hash * 9301 + 49297) % 233280
                on = Double(hash) / 233280 > 0.52
            }
            cells.append(on)
        }
        return cells
    }

    static func digits(seed: Int) -> String {
        if seed == 7 { return "CY 7012 8834" }
        return "CY 70\(10 + seed) \(8834 + seed * 7)"
    }
}

struct CityCodePage: View {
    let state: String
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session
    @State private var mode: String
    @State private var seed = 7
    @State private var seconds = 30
    @State private var cycle = 0
    @State private var refreshing = false

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state)
    }

    private var failed: Bool { mode == "error" }
    private var cardInk: Color { failed ? CheinColor.textPrimary : CheinColor.primaryText }
    private var cardFill: Color { failed ? CheinColor.surface : CheinColor.primaryFill }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            content
        }
        .task(id: cycle) {
            guard mode == "normal" else { return }
            while Task.isCancelled == false {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                if mode != "normal" { return }
                seconds -= 1
                if seconds <= 0 {
                    seconds = 30
                    seed += 1
                }
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch mode {
        case "signed-out":
            gate(symbol: "person", title: L04Copy.loginToView, detail: L04Copy.loginCode, action: L04Copy.login) {
                session.open("login")
            }
        case "missing-param":
            gate(symbol: "qrcode", title: L04Copy.codeWontOpen, detail: nil, action: L04Copy.back) {
                session.pop()
            }
        default:
            VStack(spacing: CheinSpace.sectionTop) {
                ticket
                if failed == false {
                    Text(L04Copy.showMerchant.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l04Wrap(.center)
                        .padding(.horizontal, CheinSpace.side)
                    refresh
                        .padding(.horizontal, CheinSpace.side)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, CheinSpace.sectionTop)
        }
    }

    private func gate(symbol: String, title: CheinCopy, detail: CheinCopy?, action: CheinCopy, run: @escaping () -> Void) -> some View {
        VStack(spacing: CheinSpace.sectionTop) {
            HStack {
                CheinBackButton { session.pop() }
                Spacer()
            }
            .padding(.horizontal, CheinSpace.side)
            L04StateBox(symbol: symbol, title: title, detail: detail, actionTitle: action, action: run)
            Spacer(minLength: 0)
        }
    }

    private var ticket: some View {
        VStack(spacing: CheinSpace.side) {
            if failed {
                Image(systemName: "tray")
                    .font(L04Font(.largeTitle))
                    .foregroundStyle(cardInk)
                    .padding(.top, CheinSpace.side)
                Text(L04Copy.issueFailed.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(cardInk)
                    .l04Wrap(.center)
                Text(L04Copy.network.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(cardInk.opacity(0.6))
                    .l04Wrap(.center)
                L04BusyButton(title: L04Copy.retry) { mode = "normal" }
            } else {
                Text(L04Copy.riverside.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(cardInk)
                    .l04Wrap(.center)
                    .padding(.top, CheinHit.minimum)
                qr
                Text(mode == "loading" ? L04Copy.issuing.text(lang) : L04Copy.refreshIn(seconds).text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(cardInk.opacity(0.45))
                    .l04Wrap(.center)
                if mode != "loading" {
                    Text(L04QR.digits(seed: seed))
                        .font(.system(.caption, design: .monospaced).weight(.semibold))
                        .foregroundStyle(cardInk.opacity(0.55))
                        .l04Wrap(.center)
                }
            }
        }
        .padding(CheinSpace.side + CheinRadius.xs)
        .frame(maxWidth: L04Metric.photoWidth)
        .background(cardFill, in: CheinRadius.continuous(CheinRadius.m))
        .overlay(alignment: .topTrailing) { close }
        .padding(.horizontal, CheinSpace.side)
    }

    private var close: some View {
        L04Hit(haptic: .light) { session.pop() } label: {
            Image(systemName: "xmark")
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(failed ? CheinColor.textPrimary : CheinColor.primaryText)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(
                    failed ? CheinColor.secondaryFill : CheinColor.primaryText.opacity(0.08),
                    in: Circle()
                )
        }
        .padding(CheinRadius.s)
        .accessibilityLabel(Text(L04Copy.close.text(lang)))
    }

    private var qr: some View {
        ZStack {
            if mode == "loading" {
                CheinColor.primaryText.opacity(0.06)
                ProgressView().tint(CheinColor.primaryText)
            } else {
                Canvas { context, size in
                    let cells = L04QR.cells(seed: seed)
                    let unit = size.width / 25
                    for index in cells.indices where cells[index] {
                        let rect = CGRect(
                            x: CGFloat(index % 25) * unit,
                            y: CGFloat(index / 25) * unit,
                            width: unit,
                            height: unit
                        )
                        context.fill(Path(rect), with: .color(CheinColor.primaryText))
                    }
                }
                mark
            }
        }
        .frame(width: L04Metric.qr, height: L04Metric.qr)
        .background(CheinColor.primaryFill)
        .clipShape(CheinRadius.continuous(CheinRadius.s))
        .accessibilityLabel(Text(L04Copy.codeTitle.text(lang)))
    }

    private var mark: some View {
        ZStack {
            CheinColor.primaryText
            markPath
                .fill(CheinColor.primaryFill)
                .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
        }
        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        .clipShape(CheinRadius.continuous(CheinRadius.s))
        .overlay {
            CheinRadius.continuous(CheinRadius.s)
                .strokeBorder(CheinColor.primaryFill, lineWidth: 4)
        }
        .accessibilityHidden(true)
    }

    private var markPath: Path {
        Path { path in
            let width: CGFloat = 22
            let height: CGFloat = 24
            path.move(to: CGPoint(x: width / 2, y: 0))
            path.addLine(to: CGPoint(x: width, y: height * 0.28))
            path.addLine(to: CGPoint(x: width, y: height * 0.72))
            path.addLine(to: CGPoint(x: width / 2, y: height))
            path.addLine(to: CGPoint(x: 0, y: height * 0.72))
            path.addLine(to: CGPoint(x: 0, y: height * 0.28))
            path.closeSubpath()
        }
    }

    private var refresh: some View {
        L04Hit(haptic: .medium) { refreshNow() } label: {
            HStack(spacing: CheinRadius.s) {
                if refreshing {
                    ProgressView().tint(CheinColor.textPrimary)
                }
                Text(L04Copy.refreshNow.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap(.center)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.secondaryFill, in: Capsule())
            .overlay {
                Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
            }
        }
        .disabled(refreshing)
        .accessibilityLabel(Text((refreshing ? L04Copy.codeRefreshed : L04Copy.refreshNow).text(lang)))
    }

    private func refreshNow() {
        guard refreshing == false else { return }
        refreshing = true
        seed += 1
        seconds = 30
        if mode == "loading" { mode = "normal" }
        cycle += 1
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            session.succeed()
            refreshing = false
            session.say(L04Copy.codeRefreshed)
        }
    }
}
