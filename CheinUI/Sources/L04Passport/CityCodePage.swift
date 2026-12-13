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
    /// `data-params='{"poiId":"…"}'` — the card is titled with that 据点's name (`RJ.poi(params.poiId || 'p1').name`).
    var params: [String: String] = [:]
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session
    @State private var mode: String
    @State private var seed = 7
    @State private var codeSeed = 7
    @State private var seconds = 30
    @State private var shown = 30
    @State private var cycle = 0
    @State private var refreshing = false

    init(state: String, params: [String: String] = [:]) {
        self.state = state
        self.params = params
        _mode = State(initialValue: state)
    }

    private var placeName: CheinCopy {
        let id = params["poiId"] ?? "p1"
        return L04Data.places.first(where: { $0.id == id })?.name ?? L04Copy.riverside
    }

    private var failed: Bool { mode == "error" }
    private var cardInk: Color { failed ? CheinColor.textPrimary : CheinColor.primaryText }
    private var cardFill: Color { failed ? CheinColor.surface : CheinColor.primaryFill }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            content
        }
        .l04SwipeBack { session.pop() }
        // Keyed on the mode too, so the 30 s countdown starts again after 出码失败 → 重试 or 正在出码 → 立即刷新.
        .task(id: "\(mode)-\(cycle)") {
            guard mode == "normal" else { return }
            while Task.isCancelled == false {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                if mode != "normal" { return }
                seconds -= 1
                if seconds <= 0 {
                    seconds = 30
                    withAnimation(CheinMotion.glass) {
                        seed += 1
                        codeSeed = seed
                    }
                }
                shown = seconds
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch mode {
        case "signed-out":
            gate(symbol: "person", title: L04Copy.loginToView, detail: L04Copy.loginCode, action: L04Copy.login) {
                session.open(CheinLink.to("login"))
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
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(cardInk)
                    .l04Wrap(.center)
                Text(L04Copy.network.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(cardInk.opacity(0.6))
                    .l04Wrap(.center)
                L04SpinButton(title: L04Copy.retry, compact: true) {
                    seconds = 30
                    shown = 30
                    withAnimation(CheinMotion.push) { mode = "normal" }
                }
            } else {
                Text(placeName.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(cardInk)
                    .l04Wrap(.center)
                    .padding(.top, CheinHit.minimum)
                qr
                Text(mode == "loading" ? L04Copy.issuing.text(lang) : countdown.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(cardInk.opacity(0.45))
                    .l04Wrap(.center)
                    .l04Counter(shown)
                if mode != "loading" {
                    Text(L04QR.digits(seed: codeSeed))
                        .font(.chein(.caption, weight: .semibold))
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
                // A new code crossfades in over the old one instead of snapping.
                .id(seed)
                .transition(.opacity)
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
            L04Hexagon()
                .fill(CheinColor.primaryFill)
                .padding(CheinRadius.s)
        }
        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        .clipShape(CheinRadius.continuous(CheinRadius.s))
        .overlay {
            CheinRadius.continuous(CheinRadius.s)
                .strokeBorder(CheinColor.primaryFill, lineWidth: 4)
        }
        .accessibilityHidden(true)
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
        .accessibilityLabel(Text(L04Copy.refreshNow.text(lang)))
    }

    private func refreshNow() {
        guard refreshing == false else { return }
        refreshing = true
        withAnimation(CheinMotion.glass) { seed += 1 }
        seconds = 31
        if mode == "loading" { mode = "normal" }
        cycle += 1
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            session.succeed()
            refreshing = false
            session.say(L04Copy.codeRefreshed)
        }
    }

    private var countdown: CheinCopy {
        if shown == 30 { return L04Copy.c("30s 后自动刷新", "30s until refresh") }
        return L04Copy.refreshIn(shown)
    }
}
