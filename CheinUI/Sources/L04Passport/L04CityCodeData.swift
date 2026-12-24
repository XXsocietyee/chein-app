import SwiftUI
import CheinDesign
import CheinRoute

// MARK: - citynode-code live source (std-poi-detail-1223)

/// Where one city-node code stands. The code itself comes from the server (`api/verify/citynode/issue`); the page
/// never makes one up.
public enum L04CityCodePhase: Equatable, Sendable {
    case loading
    /// The server's code and the seconds it stays valid.
    case ready(code: String, seconds: Int)
    case signedOut
    /// The issue is not approved here, or the server says the node has no code: 这个核销码打不开.
    case closed
    /// The read failed; the server's own reason when it sent one.
    case failed(String?)
}

/// One code of one node, as the app's `VerificationCodeCoordinator` issues it.
@MainActor public protocol L04CityCodeSource: AnyObject {
    var phase: L04CityCodePhase { get }
    /// Issues the code (again after a failure).
    func start() async
    /// Once a second while shown: counts down and reissues at expiry.
    func tick() async
    /// The page left: the code is dropped.
    func stop()
}

/// Live data for `citynode-code`. The app registers `L04CityCodeLive` (App/CheinDataL04CityCodeLive.swift); without it
/// a hosted call keeps the missing-param box and previews keep the sample card.
@MainActor public protocol L04CityCodeData: AnyObject {
    /// The issue is approved for this player here; entries to the page show only then.
    var isOpen: Bool { get }
    func source(poiID: Int) -> L04CityCodeSource
}

enum L04CityCodeWire {
    @MainActor static var data: L04CityCodeData? { CheinData.resolve(L04CityCodeData.self) }

    /// A node id is a positive integer; anything else (`p1`, empty) has no code.
    static func poiID(_ raw: String?) -> Int? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), let value = Int(raw), value > 0 else { return nil }
        return value
    }
}

/// citynode-code with the server's code: the `.§qrcard` of the approved HTML (white card, the QR, the countdown, the
/// hint under it, the round ✕), drawn from `L04CityCodeSource`.
struct CityCodeLivePage: View {
    let data: L04CityCodeData
    let poiID: Int
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinLocalBack) private var localBack
    @Environment(\.l04HasSystemBack) private var hasSystemBack
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var session: L04Session
    @State private var source: L04CityCodeSource?
    @State private var phase: L04CityCodePhase = .loading
    @State private var attempt = 0

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            content
        }
        .task(id: "\(attempt)-\(scenePhase == .active)") { await run() }
        .onDisappear { source?.stop() }
    }

    /// Issue, then tick once a second while the page is in front; a code is never kept in the background.
    private func run() async {
        guard scenePhase == .active else {
            source?.stop()
            return
        }
        let current = source ?? data.source(poiID: poiID)
        source = current
        phase = .loading
        await current.start()
        phase = current.phase
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1))
            if Task.isCancelled { return }
            await current.tick()
            if phase != current.phase {
                withAnimation(CheinMotion.glass) { phase = current.phase }
            }
        }
    }

    private func closeCode() {
        source?.stop()
        if session.path.isEmpty, let localBack {
            localBack()
        } else {
            session.pop()
        }
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .signedOut:
            gate(symbol: "person", title: L04Copy.loginCode, action: L04Copy.login) {
                session.open(CheinLink.to("login"))
            }
        case .closed:
            gate(symbol: "info.circle", title: L04Copy.codeWontOpen, action: L04Copy.back) { closeCode() }
        default:
            VStack(spacing: 0) {
                ticket
                if case .ready = phase {
                    Text(L04Copy.showMerchant.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.72))
                        .l04Wrap(.center)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinRadius.s + CheinRadius.xs / 4)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, CheinSpace.sectionTop + CheinSpace.side + CheinRadius.m)
        }
    }

    private func gate(symbol: String, title: CheinCopy, action: CheinCopy, run: @escaping () -> Void) -> some View {
        VStack(spacing: CheinSpace.sectionTop) {
            if !hasSystemBack {
                HStack {
                    CheinBackButton { closeCode() }
                    Spacer()
                }
                .padding(.horizontal, CheinSpace.side)
            }
            L04StateBox(symbol: symbol, title: title, detail: nil, actionTitle: action, style: .halo, action: run)
            Spacer(minLength: 0)
        }
    }

    private var failed: Bool {
        if case .failed = phase { return true }
        return false
    }

    private var cardInk: Color { failed ? CheinColor.textPrimary : CheinColor.primaryText }
    private var cardFill: Color { failed ? CheinColor.surface : CheinCityStamp.paper }

    private var ticket: some View {
        VStack(spacing: CheinRadius.s) {
            switch phase {
            case .failed(let message):
                Image(systemName: "tray")
                    .font(L04Font(.largeTitle))
                    .foregroundStyle(cardInk)
                    .padding(.top, CheinSpace.side)
                    .accessibilityHidden(true)
                Text(message ?? L04Copy.c("暂时无法生成核销码，请稍后重试", "Can't generate a code right now. Try again later.").text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(cardInk)
                    .l04Wrap(.center)
                L04SpinButton(title: L04Copy.retry, compact: true) { attempt += 1 }
            case .ready(let code, let seconds):
                L04QRCode(text: code)
                    .frame(width: L04Metric.qr, height: L04Metric.qr)
                    .background(CheinCityStamp.paper)
                    .accessibilityLabel(Text(L04Copy.codeTitle.text(lang)))
                    .id(code)
                    .transition(.opacity)
                Text(L04Copy.refreshIn(seconds).text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(cardInk.opacity(0.47))
                    .l04Wrap(.center)
                    .l04Counter(seconds)
            default:
                ZStack {
                    CheinColor.primaryText.opacity(0.06)
                    ProgressView().tint(CheinColor.primaryText)
                }
                .frame(width: L04Metric.qr, height: L04Metric.qr)
            }
        }
        // `.§qrcard`: 312 pt wide, 25 pt padding, 16 pt corners.
        .padding(25)
        .frame(maxWidth: 312)
        .background(cardFill, in: CheinRadius.continuous(CheinRadius.m))
        .overlay(alignment: .topTrailing) { close }
        .padding(.horizontal, CheinSpace.side)
    }

    private var close: some View {
        L04Hit(haptic: .light) { closeCode() } label: {
            // `.§qrx`: a 40pt light-grey disc with a white cross, 12pt in from the corner, inside a 44pt hit area.
            Image(systemName: "xmark")
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(failed ? CheinColor.textPrimary : CheinCityStamp.paper)
                .frame(width: CheinHit.minimum - CheinRadius.xs / 2, height: CheinHit.minimum - CheinRadius.xs / 2)
                .background(
                    failed ? CheinColor.secondaryFill : CheinColor.primaryText.opacity(0.14),
                    in: Circle()
                )
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Circle())
        }
        .padding(CheinRadius.xs + CheinRadius.xs / 4)
        .accessibilityLabel(Text(L04Copy.close.text(lang)))
    }
}
