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

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state)
    }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            VStack(spacing: CheinSpace.sectionTop) {
                content
            }
            .padding(.top, CheinSpace.sectionTop)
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
            L04StateBox(symbol: "person", title: L04Copy.loginToView, detail: L04Copy.loginCode, actionTitle: L04Copy.login) {
                session.open("login")
            }
        case "missing-param":
            L04StateBox(symbol: "qrcode", title: L04Copy.codeWontOpen, actionTitle: L04Copy.back) {
                session.pop()
            }
        case "error":
            card {
                VStack(spacing: CheinSpace.side) {
                    close
                    Image(systemName: "tray")
                        .font(L04Font(.largeTitle))
                        .foregroundStyle(CheinColor.primaryText)
                    Text(L04Copy.issueFailed.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                    Text(L04Copy.network.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.primaryText)
                }
            }
            L04BusyButton(title: L04Copy.retry) { mode = "normal" }
                .padding(.horizontal, CheinSpace.side)
        default:
            card {
                VStack(spacing: CheinSpace.side) {
                    close
                    Text(L04Copy.riverside.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .l04Wrap(.center)
                    qr
                    Text(mode == "loading" ? L04Copy.issuing.text(lang) : L04Copy.refreshIn(seconds).text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.primaryText)
                        .l04Wrap(.center)
                    if mode != "loading" {
                        Text(L04QR.digits(seed: seed))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.primaryText)
                    }
                }
            }
            Text(L04Copy.showMerchant.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap(.center)
                .padding(.horizontal, CheinSpace.side)
            L04BusyButton(title: L04Copy.refreshNow, kind: .secondary, busyTitle: L04Copy.codeRefreshed) {
                seed += 1
                seconds = 30
                cycle += 1
                session.say(L04Copy.codeRefreshed)
            }
            .padding(.horizontal, CheinSpace.side)
            .disabled(mode == "loading")
        }
    }

    private var close: some View {
        HStack {
            Spacer()
            L04Hit(haptic: .light) { session.pop() } label: {
                Image(systemName: "xmark")
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Circle())
            }
            .accessibilityLabel(Text(L04Copy.close.text(lang)))
        }
    }

    private var qr: some View {
        ZStack {
            if mode == "loading" {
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
                RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                    .fill(CheinColor.primaryText)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .overlay {
                        Text(L04Copy.brand.zh)
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryFill)
                    }
            }
        }
        .frame(width: L04Metric.qr, height: L04Metric.qr)
        .background(CheinColor.primaryFill)
        .accessibilityLabel(Text(L04Copy.codeTitle.text(lang)))
    }

    private func card<Inner: View>(@ViewBuilder _ inner: () -> Inner) -> some View {
        inner()
            .padding(CheinSpace.side)
            .frame(maxWidth: L04Metric.photoWidth)
            .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
    }
}
