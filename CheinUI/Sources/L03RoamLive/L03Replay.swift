import SwiftUI
import CheinDesign
import CheinAssets

/// 回放 — the walk replays on the recap (proto/pages/gameplay/zz-replay.js).
/// The walked route draws itself with a moving head while the map plane tilts and zooms; stops pop in
/// as seals; stats count up; then the share card settles. "隐藏起终点" (on by default) clips the first
/// and last 150 m so a walk that starts or ends at home doesn't reveal it.
enum L03ReplayText {
    static let replayPrefix = CheinCopy(zh: "回放 · ", en: "Replay · ")
    static let again = CheinCopy(zh: "重播", en: "Replay")
    static let againA11y = CheinCopy(zh: "重新回放", en: "Replay again")
    static let km = CheinCopy(zh: "公里", en: "km")
    static let mins = CheinCopy(zh: "分钟", en: "min")
    static let stamps = CheinCopy(zh: "枚印章", en: "stamps")
    static let cityPct = CheinCopy(zh: "城市 %", en: "City %")
    static let privacy = CheinCopy(zh: "隐藏起终点 · 前后 150 米不显示", en: "Hide first and last 150 m")
    static let privacyA11y = CheinCopy(zh: "隐藏起终点", en: "Hide start and end")
    static let privacyOn = CheinCopy(zh: "已隐藏起终点 · 前后 150 米", en: "First and last 150 m hidden")
    static let privacyOff = CheinCopy(zh: "显示完整路线", en: "Show full route")
    static let brand = CheinCopy(zh: "城瘾 · CITY SEAL", en: "Chein · CITY SEAL")
    static let stampShort = CheinCopy(zh: "印章", en: "Stamps")
    static let city = CheinCopy(zh: "城市", en: "City")
    static let shareCard = CheinCopy(zh: "分享卡片", en: "Share card")
    static let saveImage = CheinCopy(zh: "保存图片", en: "Save image")
    static let share = CheinCopy(zh: "分享", en: "Share")
    static let saved = CheinCopy(zh: "已保存到相册", en: "Saved to Photos")
    static let shanghai = CheinCopy(zh: "上海", en: "Shanghai")
    static let title = CheinCopy(zh: "湖南路 · 自由漫游", en: "Hunan Road · Free roam")
    static let today = CheinCopy(zh: "今天", en: "Today")

    static func a11y(_ title: String, km: Double, stamps: Int, _ lang: CheinLang) -> String {
        lang == .en
            ? "\(title) route replay: \(String(format: "%.1f", km)) km, \(stamps) stamps"
            : "\(title) 路线回放：\(String(format: "%.1f", km)) 公里，\(stamps) 枚印章"
    }
}

struct L03ReplayRecord {
    var title: String
    var when: String
    var km: Double
    var mins: Int
    var stamps: Int
    var pct: Double
    var glyph: String
}

/// The prototype polyline (400 × 300 city) and the stop fractions.
fileprivate enum L03ReplayGeo {
    static let route: [CGPoint] = [
        CGPoint(x: 40, y: 250), CGPoint(x: 70, y: 214), CGPoint(x: 96, y: 196), CGPoint(x: 120, y: 160),
        CGPoint(x: 150, y: 150), CGPoint(x: 182, y: 128), CGPoint(x: 210, y: 132), CGPoint(x: 238, y: 104),
        CGPoint(x: 262, y: 96), CGPoint(x: 292, y: 120), CGPoint(x: 318, y: 112), CGPoint(x: 340, y: 84),
        CGPoint(x: 362, y: 60)
    ]
    static let stops: [Double] = [0.12, 0.33, 0.52, 0.7, 0.88]
    static let glyphs = ["印", "游", "定", "点", "章"]

    static let lengths: [CGFloat] = {
        var acc: [CGFloat] = [0]
        for i in 1..<route.count {
            let a = route[i - 1]
            let b = route[i]
            acc.append(acc[i - 1] + hypot(b.x - a.x, b.y - a.y))
        }
        return acc
    }()

    static var total: CGFloat { lengths.last ?? 1 }

    static func point(at f: Double) -> CGPoint {
        let target = total * CGFloat(min(1, max(0, f)))
        for i in 1..<route.count where lengths[i] >= target {
            let span = max(0.0001, lengths[i] - lengths[i - 1])
            let t = (target - lengths[i - 1]) / span
            let a = route[i - 1]
            let b = route[i]
            return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        }
        return route[route.count - 1]
    }

    static func map(_ p: CGPoint, in rect: CGRect) -> CGPoint {
        CGPoint(x: rect.minX + p.x / 400 * rect.width, y: rect.minY + p.y / 300 * rect.height)
    }
}

fileprivate struct L03ReplayPath: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for (i, p) in L03ReplayGeo.route.enumerated() {
            let q = L03ReplayGeo.map(p, in: rect)
            if i == 0 { path.move(to: q) } else { path.addLine(to: q) }
        }
        return path
    }
}

/// Route + head + seal stops drawn into a 400 × 300 frame.
fileprivate struct L03ReplayDrawing: View {
    var from: Double
    var upto: Double
    var clipped: Bool
    var showHead: Bool
    var popped: Set<Int>
    var compact = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let rect = CGRect(origin: .zero, size: geo.size)
            ZStack(alignment: .topLeading) {
                L03ReplayPath()
                    .trim(from: clipped ? from : 0, to: clipped ? 1 - from : 1)
                    .stroke(CheinColor.textPrimary.opacity(0.18), style: StrokeStyle(lineWidth: compact ? 2 : 3, lineCap: .round, dash: [2, 6]))
                L03ReplayPath()
                    .trim(from: from, to: max(from, upto))
                    .stroke(CheinColor.replayRoute, style: StrokeStyle(lineWidth: compact ? 3 : 5, lineCap: .round, lineJoin: .round))
                    .shadow(color: CheinColor.replayRoute.opacity(0.8), radius: 6)
                if clipped {
                    ForEach([from, 1 - from], id: \.self) { f in
                        Circle()
                            .strokeBorder(CheinColor.textPrimary.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [2, 2]))
                            .frame(width: 10, height: 10)
                            .position(L03ReplayGeo.map(L03ReplayGeo.point(at: f), in: rect))
                    }
                }
                ForEach(Array(L03ReplayGeo.stops.enumerated()), id: \.offset) { index, f in
                    let on = popped.contains(index)
                    Text(L03ReplayGeo.glyphs[index])
                        .font(.chein(.caption, weight: .black))
                        .fontDesign(.serif)
                        .foregroundStyle(CheinColor.primaryFill)
                        .frame(width: compact ? 16 : 22, height: compact ? 16 : 22)
                        .background(CheinColor.collectionInk, in: CheinRadius.continuous(5))
                        .overlay(CheinRadius.continuous(5).strokeBorder(CheinColor.primaryFill, lineWidth: 2))
                        .rotationEffect(.degrees(-6))
                        .scaleEffect(on || reduceMotion ? 1 : 1.8)
                        .opacity(on ? 1 : 0)
                        .animation(reduceMotion ? nil : CheinMotion.pop, value: on)
                        .position(L03ReplayGeo.map(L03ReplayGeo.point(at: f), in: rect))
                        .accessibilityHidden(true)
                }
                if showHead {
                    ZStack {
                        Circle().fill(CheinColor.replayRoute.opacity(0.3)).frame(width: 22, height: 22)
                        Circle().fill(CheinColor.primaryFill).frame(width: 12, height: 12)
                            .overlay(Circle().stroke(CheinColor.replayRoute, lineWidth: 3))
                    }
                    .position(L03ReplayGeo.map(L03ReplayGeo.point(at: upto), in: rect))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct L03ReplayBlock: View {
    let record: L03ReplayRecord
    var onShare: () -> Void
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var k: Double = 0
    @State private var count: Double = 0
    @State private var hideEnds = true
    @State private var landed = false
    @State private var cardPop = false
    @State private var run = 0
    @State private var privTaps = 0
    @State private var stampTicks = 0

    private var clip: Double { hideEnds ? min(0.2, 0.15 / max(record.km, 0.1)) : 0 }
    private var eased: Double { k < 0.5 ? 2 * k * k : 1 - pow(-2 * k + 2, 2) / 2 }
    private var upto: Double { clip + (1 - 2 * clip) * eased }
    private var arc: Double { sin(min(1, k * 1.15) * .pi) }
    private var tilt: Double { reduceMotion || landed ? 0 : arc * 38 }
    private var zoom: CGFloat { reduceMotion || landed ? 1 : 1 + CGFloat(arc) * 0.18 }
    private var popped: Set<Int> {
        var set = Set<Int>()
        for (i, f) in L03ReplayGeo.stops.enumerated() where f <= upto && f >= clip && f <= 1 - clip { set.insert(i) }
        return set
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            stage
            stats
            privacyRow
            shareCard
            HStack(spacing: CheinSpace.cardGap) {
                CheinButton(L03ReplayText.saveImage.text(lang), kind: .secondary) { chrome.say(L03ReplayText.saved, lang) }
                CheinButton(L03ReplayText.share.text(lang)) { onShare() }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, L03Measure.tight / 2)
        }
        .padding(.bottom, CheinSpace.side + 2)
        .task(id: run) { await play() }
        .cheinHaptic(.selection, trigger: privTaps)
        .cheinHaptic(.rigid, trigger: stampTicks)
        .onChange(of: popped.count) { old, new in if new > old, !landed { stampTicks += 1 } }
    }

    private var stage: some View {
        ZStack(alignment: .bottom) {
            GeometryReader { geo in
                ZStack {
                    CheinPicture("gameplay/map-9914601-dark.jpg")
                    RadialGradient(colors: [.clear, CheinColor.ground.opacity(0.7)],
                                   center: UnitPoint(x: 0.5, y: 0.45), startRadius: 0, endRadius: geo.size.width * 0.7)
                    L03ReplayDrawing(from: clip, upto: upto, clipped: hideEnds, showHead: k < 1 && !landed, popped: popped)
                        .aspectRatio(4.0 / 3.0, contentMode: .fit)
                        .frame(width: geo.size.width * 1.24 * 0.76, height: geo.size.height * 1.2 * 0.8)
                }
                .frame(width: geo.size.width * 1.24, height: geo.size.height * 1.2)
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
                .scaleEffect(zoom, anchor: UnitPoint(x: 0.5, y: 0.6))
                .rotation3DEffect(.degrees(tilt), axis: (x: 1, y: 0, z: 0), anchor: UnitPoint(x: 0.5, y: 0.6), perspective: 0.55)
                .offset(y: CGFloat(-tilt * 0.6))
            }
            .clipped()
            LinearGradient(colors: [CheinColor.ground.opacity(0), CheinColor.ground], startPoint: .top, endPoint: .bottom)
                .frame(height: CheinSpace.rowHeight + CheinSpace.sectionTop - 2)
                .allowsHitTesting(false)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: L03Measure.tight / 4) {
                    Text(L03ReplayText.replayPrefix.text(lang) + record.when)
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                    Text(record.title)
                        .font(.chein(.title3, weight: .heavy))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: L03Measure.tight)
                Button { run += 1 } label: {
                    Label(L03ReplayText.again.text(lang), systemImage: "play.fill")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minHeight: CheinHit.minimum)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .buttonStyle(L03PressStyle())
                .accessibilityLabel(L03ReplayText.againA11y.text(lang))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.s + 2)
        }
        .frame(height: L03Measure.recapMap)
        .background(CheinColor.ground)
        .clipShape(UnevenRoundedRectangle(cornerRadii: .init(topLeading: 0, bottomLeading: CheinRadius.l, bottomTrailing: CheinRadius.l, topTrailing: 0), style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L03ReplayText.a11y(record.title, km: record.km, stamps: record.stamps, lang))
    }

    private var stats: some View {
        HStack(spacing: 0) {
            statCell(String(format: "%.1f", record.km * count), L03ReplayText.km.text(lang))
            Divider().overlay(CheinColor.secondaryFill)
            statCell("\(Int((Double(record.mins) * count).rounded()))", L03ReplayText.mins.text(lang))
            Divider().overlay(CheinColor.secondaryFill)
            statCell("\(Int((Double(record.stamps) * count).rounded()))", L03ReplayText.stamps.text(lang))
            Divider().overlay(CheinColor.secondaryFill)
            statCell(String(format: "%.1f", record.pct * count), L03ReplayText.cityPct.text(lang))
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(CheinColor.surface.opacity(0.6), in: CheinRadius.continuous(CheinRadius.m))
        .overlay(CheinRadius.continuous(CheinRadius.m).strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
    }

    private func statCell(_ value: String, _ label: String) -> some View {
        VStack(spacing: L03Measure.tight / 4) {
            Text(value)
                .font(.chein(.title3, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
            Text(label)
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CheinRadius.s)
    }

    private var privacyRow: some View {
        let privacy = Binding(get: { hideEnds }, set: { on in
            guard on != hideEnds else { return }
            hideEnds = on
            privTaps += 1
            chrome.say(on ? L03ReplayText.privacyOn : L03ReplayText.privacyOff, lang)
        })
        return Button { privacy.wrappedValue.toggle() } label: {
            HStack(spacing: CheinRadius.s) {
                Text(L03ReplayText.privacy.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Toggle("", isOn: .constant(hideEnds))
                    .labelsHidden()
                    .tint(CheinColor.success)
                    .allowsHitTesting(false)
            }
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L03PressStyle())
        .simultaneousGesture(DragGesture().onEnded { value in
            let delta = value.translation
            guard abs(delta.width) > max(abs(delta.height), CheinSpace.side) else { return }
            privacy.wrappedValue = delta.width > 0
        })
        .accessibilityRepresentation {
            Toggle(L03ReplayText.privacyA11y.text(lang), isOn: privacy)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var shareCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                    Text(L03ReplayText.brand.text(lang))
                        .font(.chein(.caption, weight: .bold))
                        .tracking(2)
                        .foregroundStyle(CheinColor.primaryText.opacity(0.55))
                    Text(record.title)
                        .font(.chein(.title3, weight: .heavy))
                        .fontDesign(.serif)
                        .foregroundStyle(CheinColor.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: L03Measure.tight)
                Text(record.glyph)
                    .font(.chein(.title3, weight: .black))
                    .fontDesign(.serif)
                    .foregroundStyle(CheinColor.primaryFill)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.sealInk, in: CheinRadius.continuous(CheinRadius.s))
                    .rotationEffect(.degrees(-6))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.top, CheinSpace.side + 2)
            .padding(.bottom, L03Measure.tight)
            ZStack {
                CheinPicture("gameplay/map-9914601-light.jpg")
                L03ReplayDrawing(from: clip, upto: 1 - clip, clipped: hideEnds, showHead: false, popped: Set(0..<5), compact: true)
                    .aspectRatio(4.0 / 3.0, contentMode: .fit)
                    .scaleEffect(0.88)
            }
            .frame(height: 150)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, 18)
            .padding(.vertical, 4)
            HStack(spacing: 0) {
                cardStat(String(format: "%.1f", record.km), L03ReplayText.km.text(lang))
                cardStat("\(record.mins)", L03ReplayText.mins.text(lang))
                cardStat("\(record.stamps)", L03ReplayText.stampShort.text(lang))
                cardStat(String(format: "%.1f%%", record.pct), L03ReplayText.city.text(lang))
            }
            .padding(.vertical, CheinRadius.s)
            HStack {
                Text("\(record.when) · \(L03ReplayText.shanghai.text(lang))")
                Spacer()
                Text("chein.city")
            }
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.primaryText.opacity(0.55))
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.bottom, CheinSpace.side)
        }
        .background {
            CheinRadius.continuous(CheinRadius.l)
                .fill(CheinColor.replayPaper)
        }
        .shadow(color: CheinColor.ground.opacity(0.45), radius: CheinSpace.titleToContent, y: CheinSpace.titleToContent - 4)
        .scaleEffect(cardPop ? 1.01 : 1)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, L03Measure.tight / 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L03ReplayText.shareCard.text(lang))
    }

    private func cardStat(_ value: String, _ label: String) -> some View {
        VStack(spacing: L03Measure.tight / 4) {
            Text(value)
                .font(.chein(.body, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(CheinColor.primaryText)
            Text(label)
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.primaryText.opacity(0.55))
        }
        .frame(maxWidth: .infinity)
    }

    private func play() async {
        landed = false
        k = 0
        count = 0
        if reduceMotion {
            k = 1
            count = 1
            landed = true
            return
        }
        try? await Task.sleep(for: .milliseconds(350))
        let start = Date()
        while !Task.isCancelled {
            let t = Date().timeIntervalSince(start)
            k = min(1, t / 4.2)
            let kc = min(1, t / 0.9)
            count = 1 - pow(1 - kc, 3)
            if k >= 1 { break }
            try? await Task.sleep(for: .milliseconds(16))
        }
        guard !Task.isCancelled else { return }
        withAnimation(CheinMotion.push) { landed = true }
        try? await Task.sleep(for: .milliseconds(150))
        withAnimation(CheinMotion.pop) { cardPop = true }
        try? await Task.sleep(for: .milliseconds(220))
        withAnimation(CheinMotion.pop) { cardPop = false }
    }
}
