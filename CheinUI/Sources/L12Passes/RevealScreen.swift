import CheinDesign
import CheinRoute
import SwiftUI

struct PassRevealScreen: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    @State private var stopped = false
    @State private var showSkip = false
    @State private var showGradient: Bool
    @State private var showEyebrow: Bool
    @State private var showHeadline: Bool
    @State private var showParagraph: Bool
    @State private var showButton: Bool
    @State private var keyMode: L12KeyArt.Mode
    @State private var skipTaps = 0
    /// Live: the viewer is a merchant account (the pass is for players only).
    @State private var liveMerchant = false
    /// Live: the active pass's end date.
    @State private var liveUntil: String?
    /// Live: how many themes the active pass opens (nil keeps the sample 12).
    @State private var liveCount: Int?

    private var active: Bool { state == "active" }
    private var merchant: Bool { state == "merchant" || liveMerchant }

    private func loadLive() async {
        guard let data = L12Live.data else { return }
        if case .loaded(let value) = await data.membership() {
            liveMerchant = value.pageState == "merchant"
            liveUntil = value.validTo
            liveCount = value.libraryCount
        }
    }

    init(state: String, showsBack: Bool) {
        self.state = state
        self.showsBack = showsBack
        let open = state == "active"
        _showGradient = State(initialValue: open)
        _showEyebrow = State(initialValue: open)
        _showHeadline = State(initialValue: open)
        _showParagraph = State(initialValue: open)
        _showButton = State(initialValue: open)
        _keyMode = State(initialValue: open ? .idle : .intro)
    }

    var body: some View {
        L12Nav(title: "", showsBack: showsBack, clear: !merchant) {
            if merchant {
                L12Status(symbol: "lock", title: L12Copy.merchantNone.text(lang))
                    .padding(.top, CheinSpace.side)
            } else if state == "normal" || state == "active" {
                stage
            }
        }
        .task { await play() }
        .task { await loadLive() }
    }

    private var stage: some View {
        ZStack(alignment: .bottom) {
            backdrop
            key
            gold
            copyBlock
            if showSkip && !showButton {
                skip
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea(edges: .top)
    }

    private var backdrop: some View {
        GeometryReader { geo in
            ZStack {
                CheinColor.ground
                // .ticketing-a-ky: #0A0908 with a faint #1A1410 ellipse (90 % × 55 %) at 50 % 30 %, gone by 70 %
                RadialGradient(
                    colors: [CheinColor.warning.opacity(0.07), CheinColor.ground.opacity(0)],
                    center: UnitPoint(x: 0.5, y: 0.3),
                    startRadius: L12Metric.none,
                    endRadius: geo.size.height * 0.385
                )
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var key: some View {
        VStack {
            L12KeyArt(mode: keyMode, size: CheinSpace.rowHeight * 3)
                .frame(width: CheinSpace.rowHeight * 5 + CheinSpace.side, height: CheinSpace.rowHeight * 7)
                .mask {
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0),
                            .init(color: CheinColor.textPrimary, location: 0.08),
                            .init(color: CheinColor.textPrimary, location: 0.92),
                            .init(color: .clear, location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .padding(.top, CheinSpace.rowHeight + L12Metric.tight)
            Spacer(minLength: L12Metric.none)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var gold: some View {
        GeometryReader { geo in
            // .grad: transparent 0 → #2A1E08 30 % → #8A6414 55 % → #D4A72C 80 % → #F2CF63 100 %
            // amber stops lifted towards #F2CF63 gold by a white layer that only shows past 55 %
            ZStack {
                LinearGradient(
                    stops: [
                        .init(color: CheinColor.ground.opacity(0), location: 0),
                        .init(color: CheinColor.warning.opacity(0.14), location: 0.3),
                        .init(color: CheinColor.warning.opacity(0.5), location: 0.55),
                        .init(color: CheinColor.warning.opacity(0.82), location: 0.8),
                        .init(color: CheinColor.warning, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                LinearGradient(
                    stops: [
                        .init(color: CheinColor.textPrimary.opacity(0), location: 0.55),
                        .init(color: CheinColor.textPrimary.opacity(0.12), location: 0.8),
                        .init(color: CheinColor.textPrimary.opacity(0.38), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .frame(height: geo.size.height * 0.62)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .offset(y: showGradient ? geo.size.height * 0.14 : geo.size.height)
            // transform 1.1s cubic-bezier(.2,.7,.2,1): a long, critically damped rise
            .animation(reduceMotion ? nil : L12RevealMotion.rise, value: showGradient)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var copyBlock: some View {
        VStack(spacing: CheinSpace.titleToContent) {
            VStack(spacing: L12Metric.tight + L12Metric.hair) {
                Text(active ? L12Copy.passActive.text(lang) : L12Copy.passSpaced.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .tracking(4)
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.72))
                    .rise(showEyebrow, distance: L12Metric.tight + 1, reduce: reduceMotion)
                Text(active ? (liveCount.map { CheinCopy(zh: "\($0) 个主题，全部可玩", en: "\($0) themes, all playable") } ?? L12Copy.allPlayable).text(lang) : L12Copy.winKey.text(lang))
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .rise(showHeadline, distance: L12Metric.tight + 1, reduce: reduceMotion)
                Text(active ? (liveUntil.map { CheinCopy(zh: "到 \($0)", en: "Until \($0)") } ?? L12Copy.untilDec29).text(lang) : L12Copy.holdPass.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.78))
                    .rise(showParagraph, distance: L12Metric.tight + 1, reduce: reduceMotion)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .shadow(color: CheinColor.ground.opacity(0.45), radius: L12Metric.tight, y: 1)
            CheinButton(active ? L12Copy.openLibrary.text(lang) : L12Copy.start.text(lang)) {
                if active {
                    session.open(CheinLink.to("market-library"))
                } else {
                    session.open(CheinLink.to("market-membership"))
                }
            }
            .opacity(showButton ? 1 : 0)
            .offset(y: showButton ? 0 : L12Metric.tight + 1)
            .allowsHitTesting(showButton)
            .accessibilityHidden(!showButton)
            .animation(reduceMotion ? nil : L12RevealMotion.text, value: showButton)
        }
        .padding(.horizontal, CheinSpace.sectionTop)
        .padding(.bottom, CheinSpace.sectionTop + CheinSpace.side)
    }

    private var skip: some View {
        VStack {
            HStack {
                Spacer(minLength: L12Metric.none)
                Button {
                    skipTaps += 1
                    settle()
                } label: {
                    Text(L12Copy.skip.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.75))
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L12LibraryPressStyle())
                .accessibilityLabel(L12Copy.skip.text(lang))
                .cheinHaptic(.selection, trigger: skipTaps)
            }
            Spacer(minLength: L12Metric.none)
        }
        .padding(.trailing, CheinSpace.side + L12Metric.hair)
        .padding(.top, CheinSpace.rowHeight + CheinSpace.fieldHeight - L12Metric.tight)
    }

    private func play() async {
        if state == "merchant" { return }
        if active || reduceMotion {
            revealAll()
            return
        }
        try? await Task.sleep(nanoseconds: 600_000_000)
        guard !Task.isCancelled, !stopped else { return }
        showSkip = true
        try? await Task.sleep(nanoseconds: 2_400_000_000)
        guard !Task.isCancelled, !stopped else { return }
        showGradient = true
        try? await Task.sleep(nanoseconds: 400_000_000)
        guard !Task.isCancelled, !stopped else { return }
        showEyebrow = true
        try? await Task.sleep(nanoseconds: 150_000_000)
        guard !Task.isCancelled, !stopped else { return }
        showHeadline = true
        try? await Task.sleep(nanoseconds: 200_000_000)
        guard !Task.isCancelled, !stopped else { return }
        showParagraph = true
        try? await Task.sleep(nanoseconds: 300_000_000)
        guard !Task.isCancelled, !stopped else { return }
        finish()
    }

    private func settle() {
        stopped = true
        keyMode = .idle
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            revealAll()
        }
    }

    private func revealAll() {
        showSkip = false
        showGradient = true
        showEyebrow = true
        showHeadline = true
        showParagraph = true
        showButton = true
    }

    private func finish() {
        showSkip = false
        showButton = true
    }
}

private extension View {
    func rise(_ on: Bool, distance: CGFloat, reduce: Bool) -> some View {
        opacity(on ? 1 : 0)
            .offset(y: on ? 0 : distance)
            .accessibilityHidden(!on)
            .animation(reduce ? nil : L12RevealMotion.text, value: on)
    }
}

/// The reveal's slow timings, derived from the design springs:
/// `.grad` rises over 1.1 s, each `.in` line fades + lifts 9 px over .55 s.
fileprivate enum L12RevealMotion {
    static let rise: Animation = CheinMotion.sheet.speed(0.3)
    static let text: Animation = CheinMotion.push.speed(0.65)
}
