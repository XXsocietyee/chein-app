import SwiftUI
import CheinDesign

/// 落印 — the shared check-in ceremony (proto/pages/gameplay/zz-seal.js).
/// A check-in button becomes press-and-hold (600 ms ring); when the ring closes the seal drops,
/// bleeds ink, thumps the screen, then flies into the passport and a "漫游护照 N 枚" chip ticks up.
enum L03SealText {
    static let hold = CheinCopy(zh: "按住盖印", en: "Hold to stamp")
    static let holdToast = CheinCopy(zh: "按住按钮盖印", en: "Hold the button to stamp")
    static let arriveTitle = CheinCopy(zh: "到站，盖印", en: "Arrive and stamp")
    static let label = CheinCopy(zh: "城瘾", en: "Chein")
    static let passport = CheinCopy(zh: "漫游护照", en: "Roam passport")
    static func unit(_ count: Int) -> CheinCopy { CheinCopy(zh: "枚", en: count == 1 ? " stamp" : " stamps") }
    static let holdA11y = CheinCopy(zh: "，按住盖印", en: ", hold to stamp")
}

struct L03SealRequest: Identifiable, Equatable {
    let id = UUID()
    var glyph: String
    var title: String
    var sub: String
    var label: String
}

/// `.§arracts`: the first view takes one part of the row, the second two; the row is as tall as the taller one.
struct L03OneTwoRow: Layout {
    var spacing: CGFloat = 10

    private func width(_ index: Int, of total: CGFloat) -> CGFloat {
        let unit: CGFloat = max(0, total - spacing) / 3
        return index == 0 ? unit : unit * 2
    }

    private func height(_ total: CGFloat, _ subviews: Subviews) -> CGFloat {
        var tallest: CGFloat = 0
        for (index, view) in subviews.enumerated() {
            let size: CGSize = view.sizeThatFits(ProposedViewSize(width: width(index, of: total), height: nil))
            tallest = max(tallest, size.height)
        }
        return tallest
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let total: CGFloat = proposal.replacingUnspecifiedDimensions().width
        return CGSize(width: total, height: height(total, subviews))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x: CGFloat = bounds.minX
        for (index, view) in subviews.enumerated() {
            let share: CGFloat = width(index, of: bounds.width)
            view.place(at: CGPoint(x: x, y: bounds.midY), anchor: .leading, proposal: ProposedViewSize(width: share, height: bounds.height))
            x += share + spacing
        }
    }
}

/// Press-and-hold check-in button. Early release cancels; a plain tap explains the hold.
struct L03SealHoldButton: View {
    let title: String
    var compact = false
    /// Label only, plain white pill (prototype arrival card `打卡`); still press-and-hold to stamp.
    var plain = false
    /// The check mark before the label; the arrival card's 打卡 has none.
    var mark = true
    let onSealed: () -> Void
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @State private var progress: Double = 0
    @State private var holding = false
    @State private var fired = false
    @State private var startTaps = 0
    @State private var ticker: Task<Void, Never>?

    private static let holdSeconds = 0.6

    var body: some View {
        // One line where it fits; English on a narrow phone and the largest text take the hold line under the title.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: L03Measure.tight) {
                if !plain && mark {
                    Image(systemName: "checkmark")
                        .font(.chein(.body, weight: .semibold))
                }
                titleText.lineLimit(1)
                if !plain { holdLine.lineLimit(1) }
            }
            VStack(spacing: 2) {
                titleText.fixedSize(horizontal: false, vertical: true)
                if !plain { holdLine.fixedSize(horizontal: false, vertical: true) }
            }
        }
        .foregroundStyle(CheinColor.primaryText)
        .padding(.vertical, L03Measure.tight / 2)
        .padding(.horizontal, CheinSpace.side + L03Measure.tight / 2)
        .frame(maxWidth: compact ? nil : .infinity, minHeight: CheinSpace.cta)
        .background {
            ZStack {
                shape.fill(CheinColor.primaryFill)
                shape.fill(
                    AngularGradient(
                        stops: [
                            .init(color: CheinPaper.seal.opacity(0.55), location: 0),
                            .init(color: CheinPaper.seal.opacity(0.55), location: progress),
                            .init(color: CheinPaper.seal.opacity(0), location: min(1, progress + 0.0001))
                        ],
                        center: .center,
                        startAngle: .degrees(-90),
                        endAngle: .degrees(270)
                    )
                )
            }
        }
        .overlay(shape.strokeBorder(CheinPaper.seal.opacity(plain && progress == 0 ? 0 : 0.55), lineWidth: 2))
        .clipShape(shape)
        .scaleEffect(holding ? 0.97 : 1)
        .animation(CheinMotion.press, value: holding)
        .contentShape(shape)
        .gesture(press)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title + L03SealText.holdA11y.text(lang))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onSealed() }
        .cheinHaptic(.light, trigger: startTaps)
        .onDisappear { ticker?.cancel() }
    }

    /// The capsule of the one-line button; its corners stay when the words need more lines, so no word is cut by them.
    private var shape: RoundedRectangle { CheinRadius.continuous(CheinSpace.cta / 2) }

    private var titleText: some View {
        Text(title)
            .font(.chein(.body, weight: .semibold))
            .multilineTextAlignment(.center)
    }

    private var holdLine: some View {
        HStack(spacing: L03Measure.tight / 2) {
            Circle()
                .stroke(CheinColor.primaryText.opacity(0.75), lineWidth: 2)
                .frame(width: CheinRadius.s + 2, height: CheinRadius.s + 2)
            Text(L03SealText.hold.text(lang))
                .font(.chein(.footnote, weight: .semibold))
        }
        .opacity(0.85)
    }

    private var press: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { _ in
                guard !holding, !fired else { return }
                holding = true
                startTaps += 1
                let begin = Date()
                ticker?.cancel()
                ticker = Task {
                    while !Task.isCancelled {
                        let p = min(1, Date().timeIntervalSince(begin) / Self.holdSeconds)
                        progress = p
                        if p >= 1 {
                            fired = true
                            holding = false
                            onSealed()
                            try? await Task.sleep(for: .milliseconds(300))
                            progress = 0
                            fired = false
                            return
                        }
                        try? await Task.sleep(for: .milliseconds(16))
                    }
                }
            }
            .onEnded { _ in
                guard holding else { return }
                holding = false
                if !fired {
                    ticker?.cancel()
                    if progress < 0.25 { chrome.say(L03SealText.holdToast, lang) }
                    progress = 0
                }
            }
    }
}

/// Hosts the seal ceremony above `content` and thumps it at the moment of impact.
struct L03SealStage: ViewModifier {
    @Binding var request: L03SealRequest?
    /// 漫游护照 N 枚 after the seal: the prototype's own count, so never on a live walk.
    var counts = true
    var onLanded: () -> Void
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang
    @State private var thump: CGFloat = 0
    @State private var chipShown = false

    func body(content: Content) -> some View {
        content
            .offset(y: thump)
            .overlay {
                if let request {
                    L03SealCeremony(request: request, reduceMotion: reduceMotion, onImpact: impact) {
                        self.request = nil
                        if counts { chrome.seals += 1 }
                        onLanded()
                        if counts { showChip() }
                    }
                    .id(request.id)
                }
            }
            .overlay(alignment: .topLeading) {
                if chipShown {
                    HStack(spacing: L03Measure.tight * 0.75) {
                        CheinRadius.continuous(L03Measure.tight / 2)
                            .fill(CheinColor.textPrimary)
                            .frame(width: CheinSpace.side, height: CheinSpace.side)
                        Text("\(L03SealText.passport.text(lang)) \(chrome.seals)\(L03SealText.unit(chrome.seals).text(lang))")
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, CheinRadius.s)
                    .frame(minHeight: CheinSpace.sectionTop)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.leading, CheinSpace.side)
                    .padding(.top, L03Measure.hudDrop)
                    .transition(.scale(scale: 0.9).combined(with: .opacity).combined(with: .offset(y: 6)))
                    .allowsHitTesting(false)
                    .accessibilityAddTraits(.isStaticText)
                }
            }
    }

    private func impact() {
        guard !reduceMotion else { return }
        thump = 3
        withAnimation(CheinMotion.pop) { thump = 0 }
    }

    private func showChip() {
        withAnimation(reduceMotion ? nil : CheinMotion.pop) { chipShown = true }
        Task {
            try? await Task.sleep(for: .milliseconds(1500))
            withAnimation(reduceMotion ? nil : CheinMotion.glass) { chipShown = false }
        }
    }
}

extension View {
    func l03SealStage(_ request: Binding<L03SealRequest?>, counts: Bool = true, onLanded: @escaping () -> Void) -> some View {
        modifier(L03SealStage(request: request, counts: counts, onLanded: onLanded))
    }
}

fileprivate struct L03SealCeremony: View {
    let request: L03SealRequest
    let reduceMotion: Bool
    let onImpact: () -> Void
    let onDone: () -> Void
    @State private var wash = false
    @State private var paper = false
    @State private var shown = false
    @State private var landed = false
    @State private var bleed = false
    @State private var flying = false
    @State private var contact = 0
    @State private var settle = 0

    private var side: CGFloat { CheinSpace.rowHeight * 2 + CheinSpace.hit }

    var body: some View {
        GeometryReader { geo in
            let target = CGSize(width: geo.size.width / 2 - CheinSpace.rowHeight, height: -geo.size.height * 0.46 + CheinSpace.rowHeight)
            ZStack {
                CheinColor.ground.opacity(wash ? 0.62 : 0)
                    .background(Material.ultraThinMaterial.opacity(wash ? 0.6 : 0))
                    .ignoresSafeArea()
                VStack(spacing: CheinSpace.sectionTop + CheinSpace.side) {
                    seal
                        .scaleEffect(scale)
                        .rotationEffect(.degrees(rotation))
                        .offset(flying ? target : .zero)
                        .opacity(shown ? (flying ? 0.9 : 1) : 0)
                    VStack(spacing: L03Measure.tight / 2) {
                        Text(request.title)
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        if !request.sub.isEmpty {
                            Text(request.sub)
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .opacity(wash ? 1 : 0)
                    .offset(y: wash ? 0 : L03Measure.tight)
                }
                .padding(.bottom, CheinSpace.sectionTop + CheinSpace.titleToContent)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(request.sub.isEmpty ? request.title : "\(request.title)，\(request.sub)")
        .accessibilityAddTraits(.updatesFrequently)
        .cheinHaptic(.heavy, trigger: contact)
        .cheinHaptic(.success, trigger: settle)
        .task { await run() }
    }

    private var scale: CGFloat {
        if reduceMotion { return 1 }
        if flying { return 0.16 }
        if landed { return 1 }
        return 1.4
    }

    private var rotation: Double {
        if reduceMotion { return -2 }
        if flying { return 14 }
        if landed { return -2 }
        return -8
    }

    private var seal: some View {
        ZStack {
            CheinRadius.continuous(CheinSpace.sectionTop - 2)
                .fill(CheinColor.primaryFill)
                .padding(-(CheinSpace.titleToContent + 2))
                .rotationEffect(.degrees(-3))
                .shadow(color: CheinColor.ground.opacity(0.45), radius: CheinSpace.titleToContent, y: CheinSpace.side + 2)
                .opacity(paper && !flying ? 1 : 0)
            Circle()
                .fill(RadialGradient(colors: [CheinColor.textPrimary.opacity(0.13), CheinColor.textPrimary.opacity(0)], center: .center, startRadius: 0, endRadius: side * 0.7))
                .padding(-L03Measure.tight - 2)
                .scaleEffect(bleed ? 1.6 : 0.7)
                .opacity(bleed ? 0 : (landed && !reduceMotion ? 0.9 : 0))
            CheinRadius.continuous(CheinRadius.card)
                .fill(CheinPaper.seal)
                .overlay(CheinRadius.continuous(CheinRadius.card - 5).strokeBorder(CheinColor.primaryFill, lineWidth: 4).padding(5))
                .overlay {
                    VStack(spacing: 0) {
                        Text(String(request.glyph.prefix(2)))
                            .font(.chein(.largeTitle, weight: .black))
                            .fontDesign(.serif)
                            .scaleEffect(request.glyph.count > 1 ? 1.2 : 1.75)
                            .foregroundStyle(CheinColor.primaryFill)
                            .frame(maxHeight: .infinity)
                        Text(request.label)
                            .font(.chein(.caption, weight: .bold))
                            .tracking(2.4)
                            .foregroundStyle(CheinColor.primaryFill.opacity(0.9))
                            .padding(.bottom, CheinRadius.s)
                    }
                }
        }
        .frame(width: side, height: side)
    }

    private func run() async {
        if reduceMotion {
            withAnimation(CheinMotion.glass) {
                wash = true
                paper = true
                shown = true
                landed = true
            }
            settle += 1
            try? await Task.sleep(for: .milliseconds(1100))
            withAnimation(CheinMotion.glass) {
                wash = false
                shown = false
            }
            try? await Task.sleep(for: .milliseconds(260))
            onDone()
            return
        }
        withAnimation(CheinMotion.glass) {
            wash = true
            paper = true
            shown = true
        }
        try? await Task.sleep(for: .milliseconds(40))
        withAnimation(CheinMotion.glass) { landed = true }
        try? await Task.sleep(for: .milliseconds(260))
        contact += 1
        onImpact()
        withAnimation(CheinMotion.sheet) { bleed = true }
        try? await Task.sleep(for: .milliseconds(120))
        settle += 1
        try? await Task.sleep(for: .milliseconds(830))
        withAnimation(CheinMotion.sheet) {
            wash = false
            flying = true
        }
        try? await Task.sleep(for: .milliseconds(620))
        onDone()
    }
}
