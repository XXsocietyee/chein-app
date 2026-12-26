import SwiftUI
#if canImport(MapKit)
import MapKit
#endif
import CheinDesign
import CheinAssets

// 本局战报 · top of the page (ui-1 run-report, design/ui1-1222 C1): a flat dark map of the walked route and a ruler
// with one mark per stop. Dragging follows the finger 1:1; release settles on the nearest stop (projected from the
// finger's speed) with a spring that starts at the finger's speed and can be caught again; one light haptic per stop.
// Map marker, photo, name and time change together. VoiceOver: one adjustable element ("第 3 站，慎成里…，14:26"),
// swipe up / down = next / previous, plus named 上一站 / 下一站 actions. Reduce Motion: release jumps to the stop.

// MARK: - Position model

/// The ruler's position in stops (2.5 = halfway between the 3rd and 4th). Owns the settle spring so a new touch can
/// stop it where it is.
@MainActor
final class JourneyReportRulerModel: ObservableObject {
    @Published private(set) var position: Double = 0
    @Published private(set) var count: Int = 0
    private var spring: Task<Void, Never>?
    private var dragStart: Double?

    /// Design spring (`v += ((t − x)·170 − v·26)·dt`): stiffness 170, damping 26, unit mass, in stops.
    static let stiffness = 170.0
    static let damping = 26.0
    /// Release projection: the design's `round(cur − vx·120 / G)` with vx in px/ms, i.e. 0.12 s of travel.
    static let projection = 0.12

    var lastIndex: Int { max(0, count - 1) }
    /// The stop the needle is on (nearest), clamped.
    var stop: Int { Int(min(Double(lastIndex), max(0, position)).rounded()) }

    func configure(count: Int) {
        guard count != self.count else { return }
        cancel()
        self.count = count
        position = Double(max(0, count - 1)) // opens on the last stop: the whole walked line is white
    }

    func cancel() {
        spring?.cancel()
        spring = nil
    }

    func dragChanged(translation: CGFloat, spacing: CGFloat) {
        if dragStart == nil {
            cancel() // caught mid-flight
            dragStart = position
        }
        guard let start = dragStart, spacing > 0 else { return }
        var v = start - Double(translation / spacing)
        let end = Double(lastIndex)
        if v < 0 { v *= 0.35 } // rubber band past the ends
        if v > end { v = end + (v - end) * 0.35 }
        position = v
    }

    /// `velocity` is the finger's horizontal speed in points per second. No-op unless a horizontal drag is live.
    func dragEnded(velocity: CGFloat, spacing: CGFloat, reduceMotion: Bool) {
        guard dragStart != nil else { return }
        dragStart = nil
        guard spacing > 0 else { return }
        let stopsPerSecond = -Double(velocity / spacing)
        let target = Int(min(Double(lastIndex), max(0, (position + stopsPerSecond * Self.projection).rounded())))
        settle(to: target, velocity: stopsPerSecond, reduceMotion: reduceMotion)
    }

    /// The system cancelled the drag (no `onEnded`): forget where it started and settle on the nearest stop.
    func dragCancelled(reduceMotion: Bool) {
        guard dragStart != nil else { return }
        dragStart = nil
        settle(to: stop, velocity: 0, reduceMotion: reduceMotion)
    }

    func step(_ delta: Int, reduceMotion: Bool) {
        settle(to: min(lastIndex, max(0, stop + delta)), velocity: 0, reduceMotion: reduceMotion)
    }

    func settle(to target: Int, velocity: Double, reduceMotion: Bool) {
        cancel()
        let goal = Double(min(lastIndex, max(0, target)))
        guard !reduceMotion else {
            position = goal
            return
        }
        spring = Task { @MainActor [weak self] in
            var v = velocity
            var last = ContinuousClock.now
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 8_000_000)
                guard let self, !Task.isCancelled else { return }
                let now = ContinuousClock.now
                var dt = min(0.032, Self.seconds(now - last))
                last = now
                var x = self.position
                while dt > 0 {
                    let h = min(dt, 1.0 / 240)
                    v += ((goal - x) * Self.stiffness - v * Self.damping) * h
                    x += v * h
                    dt -= h
                }
                if abs(goal - x) < 0.001 && abs(v) < 0.01 {
                    self.position = goal
                    return
                }
                self.position = x
            }
        }
    }

    private static func seconds(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
}

// MARK: - Copy

enum JourneyReportScrubberCopy {
    static func stopLine(_ index: Int, time: String?, lang: CheinLang) -> String {
        let n = index + 1
        if let time { return lang == .en ? "Stop \(n) · \(time)" : "第 \(n) 站 · \(time)" }
        return lang == .en ? "Stop \(n)" : "第 \(n) 站"
    }

    /// VoiceOver value: "第 3 站，慎成里与“石库门”的由来，14:26" / "Stop 3, …, 14:26".
    static func spoken(_ index: Int, stop: JourneyReportStop, lang: CheinLang) -> String {
        let n = index + 1
        let name = stop.name.text(lang)
        if lang == .en { return stop.time.map { "Stop \(n), \(name), \($0)" } ?? "Stop \(n), \(name)" }
        return stop.time.map { "第 \(n) 站，\(name)，\($0)" } ?? "第 \(n) 站，\(name)"
    }

    /// The labels under the ruler's stop ticks: the stops' times when every stop has one, else the stop numbers for
    /// all of them, so one ruler never mixes times and numbers (20:40, 5, 6).
    static func rulerLabels(_ stops: [JourneyReportStop]) -> [String] {
        let times = stops.compactMap(\.time)
        if !stops.isEmpty, times.count == stops.count { return times }
        return stops.indices.map { "\($0 + 1)" }
    }

    static let rulerLabel = CheinCopy(zh: "站点刻度", en: "Stop timeline")
    static let previous = CheinCopy(zh: "上一站", en: "Previous stop")
    static let next = CheinCopy(zh: "下一站", en: "Next stop")
    static let routeLabel = CheinCopy(zh: "本局路线", en: "This run's route")
}

// MARK: - Hero

/// Map + title block + current stop + ruler. Shown only when the run has at least one coordinate.
struct JourneyReportHero: View {
    let path: JourneyReportPath
    let stops: [JourneyReportStop]
    /// Nil: the server sent no result, so no pill.
    let pill: CheinCopy?
    let title: CheinCopy
    let subtitle: CheinCopy
    @ObservedObject var ruler: JourneyReportRulerModel
    @Environment(\.cheinLang) private var lang

    /// `.jr1-map`: 418 px below the bar and the 100 px (`--jr1-up`) behind the clock and the bar. Not text: the map
    /// keeps its height at every text size.
    static let mapHeight: CGFloat = 418 + 100

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                JourneyReportMap(path: path, stops: stops, position: ruler.position)
                    .frame(height: Self.mapHeight)
                    .frame(maxWidth: .infinity)
                LinearGradient(
                    stops: [
                        // `.jr1-fd` stays clear to 259 px below the bar; its dark top is the page's own fade.
                        .init(color: JourneyReportPalette.fadeClear, location: 0),
                        .init(color: JourneyReportPalette.fadeClear, location: 0.69),
                        .init(color: JourneyReportPalette.ground, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                JourneyReportTitleBlock(pill: pill, title: title, subtitle: subtitle)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.s)
            }
            JourneyReportStopRow(stops: stops, index: ruler.stop)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs)
            JourneyReportRuler(stops: stops, model: ruler)
                .padding(.top, CheinRadius.s)
        }
    }
}

/// `.tt`: white result pill, 32 px heavy name (hero title for the nav bar), date · place · km.
struct JourneyReportTitleBlock: View {
    /// Nil: the server sent no result, so no pill.
    let pill: CheinCopy?
    let title: CheinCopy
    let subtitle: CheinCopy
    var onMap: Bool = true
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let pill {
                Text(pill.text(lang))
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(JourneyReportPalette.onInk)
                    .padding(.horizontal, CheinRadius.s - 2)
                    .padding(.vertical, 3)
                    .background(JourneyReportPalette.ink, in: Capsule())
            }
            Text(title.text(lang))
                .font(.chein(.largeTitle, weight: .heavy))
                .foregroundStyle(JourneyReportPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, pill == nil ? 0 : 7)
                .accessibilityAddTraits(.isHeader)
            if !subtitle.text(lang).isEmpty {
                Text(subtitle.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(onMap ? JourneyReportPalette.ink2OnMap : JourneyReportPalette.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// `.stp`: the current stop's photo (the latest photo up to it), name and "第 n 站 · time".
struct JourneyReportStopRow: View {
    let stops: [JourneyReportStop]
    let index: Int
    @ScaledMetric(relativeTo: .body) private var thumb: CGFloat = 58
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if stops.indices.contains(index) {
            let stop = stops[index]
            HStack(spacing: CheinRadius.s) {
                JourneyReportThumb(photo: Self.photo(stops, upTo: index), number: index + 1, size: thumb, radius: 13)
                VStack(alignment: .leading, spacing: 0) {
                    Text(stop.name.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(JourneyReportPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(JourneyReportScrubberCopy.stopLine(index, time: stop.time, lang: lang))
                        .font(.chein(.footnote))
                        .monospacedDigit()
                        .foregroundStyle(JourneyReportPalette.ink2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, minHeight: thumb, alignment: .leading)
            .accessibilityHidden(true) // the ruler speaks the same stop
        }
    }

    /// The design keeps the last photo taken at or before the stop; none yet → the stop number.
    static func photo(_ stops: [JourneyReportStop], upTo index: Int) -> String? {
        guard stops.indices.contains(index) else { return nil }
        for i in stride(from: index, through: 0, by: -1) {
            if let photo = stops[i].photo, !photo.isEmpty { return photo }
        }
        return nil
    }
}

/// A rounded photo tile (asset path or https), or the stop number on a grey tile.
struct JourneyReportThumb: View {
    let photo: String?
    let number: Int
    let size: CGFloat
    let radius: CGFloat

    var body: some View {
        ZStack {
            JourneyReportPalette.line
            if let photo, photo.hasPrefix("https://"), let url = URL(string: photo) {
                AsyncImage(url: url) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    JourneyReportPalette.line
                }
            } else if let photo {
                CheinPicture(photo)
            } else {
                Text("\(number)")
                    .font(.chein(.subhead, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(JourneyReportPalette.ink2)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .accessibilityHidden(true)
    }
}

// MARK: - Map

/// Flat dark MapKit map: grey line = whole route, white line = walked up to the ruler, a dot per stop, the walker.
/// Not interactive (it is the page's header and the ruler drives it). The Apple logo and legal link are lifted above
/// the title block with safe-area padding so the fade never covers them.
struct JourneyReportMap: View {
    let path: JourneyReportPath
    let stops: [JourneyReportStop]
    let position: Double
    @ScaledMetric(relativeTo: .title) private var legalLift: CGFloat = 96
    @Environment(\.cheinLang) private var lang

    var body: some View {
        #if canImport(MapKit)
        let distance = path.distance(atStop: position)
        Map(initialPosition: .rect(Self.frame(path.points)), interactionModes: []) {
            if path.drawsLine {
                MapPolyline(coordinates: path.coordinates)
                    .stroke(JourneyReportPalette.routeLeft, style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
                MapPolyline(coordinates: path.walked(to: distance).map(\.coordinate))
                    .stroke(JourneyReportPalette.ink, style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round))
            }
            ForEach(Array(stops.compactMap(\.point).enumerated()), id: \.offset) { _, point in
                Annotation("", coordinate: point.coordinate, anchor: .center) {
                    Circle()
                        .fill(JourneyReportPalette.ground)
                        .overlay(Circle().stroke(JourneyReportPalette.ink, lineWidth: 2.5))
                        .frame(width: 12, height: 12)
                }
            }
            if let walker = path.point(at: distance) {
                Annotation("", coordinate: walker.coordinate, anchor: .center) {
                    Circle()
                        .fill(JourneyReportPalette.ink)
                        .overlay(Circle().stroke(JourneyReportPalette.ground, lineWidth: 4))
                        .frame(width: 18, height: 18)
                        .padding(2)
                        .background(Circle().fill(JourneyReportPalette.ink))
                        .padding(16)
                        .background(Circle().fill(JourneyReportPalette.halo))
                }
            }
        }
        .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll, showsTraffic: false))
        .environment(\.colorScheme, .dark)
        .safeAreaPadding(.bottom, legalLift)
        .accessibilityElement()
        .accessibilityLabel(Text(JourneyReportScrubberCopy.routeLabel.text(lang)))
        #else
        JourneyReportPalette.card
        #endif
    }

    #if canImport(MapKit)
    /// The route's bounds with room around it; the extra room at the bottom keeps the line above the title block.
    static func frame(_ points: [JourneyReportPoint]) -> MKMapRect {
        let mapPoints = points.map { MKMapPoint($0.coordinate) }
        guard let first = mapPoints.first else { return .world }
        var minX = first.x, maxX = first.x, minY = first.y, maxY = first.y
        for p in mapPoints {
            minX = min(minX, p.x); maxX = max(maxX, p.x)
            minY = min(minY, p.y); maxY = max(maxY, p.y)
        }
        let floor = 800.0 // ≈ 120 m at Shanghai's latitude, so a single stop is not a street-level zoom
        let w = max(maxX - minX, floor), h = max(maxY - minY, floor)
        return MKMapRect(x: minX - w * 0.2, y: minY - h * 0.3, width: w * 1.4, height: h * 1.9)
    }
    #endif
}

// MARK: - Ruler

/// One major tick per stop, five minor ticks between stops, under the ticks the stops' times (or the stop numbers for
/// all, when one stop has no time), a fixed white needle in the middle and faded edges. Each label is also a button that settles on its stop.
struct JourneyReportRuler: View {
    let stops: [JourneyReportStop]
    @ObservedObject var model: JourneyReportRulerModel
    /// Gap between two stops (`G = 66`). Scales with text so the times never collide.
    @ScaledMetric(relativeTo: .caption) private var spacing: CGFloat = 66
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang
    /// Locked on the first movement; `@GestureState` resets it even when the system cancels the drag.
    @GestureState private var axis: Axis?

    private static let tickArea: CGFloat = 40

    var body: some View {
        VStack(spacing: 0) {
            ticks
            labels
        }
        .frame(maxWidth: .infinity)
        .clipped()
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black, location: 0.22),
                    .init(color: .black, location: 0.78),
                    .init(color: .clear, location: 1)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
        .overlay(alignment: .top) {
            Capsule()
                .fill(JourneyReportPalette.ink)
                .frame(width: 3, height: Self.tickArea)
                .padding(.top, 6)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        // Simultaneous so a vertical swipe that starts on the ruler still scrolls the page; the axis is locked on
        // the first movement and only a horizontal drag moves the ruler.
        .simultaneousGesture(
            DragGesture(minimumDistance: 4)
                .updating($axis) { value, locked, _ in
                    if locked == nil {
                        // A drag that starts at the leading edge belongs to the system swipe back.
                        locked = value.startLocation.x < CheinSpace.sectionTop ? .vertical
                            : (abs(value.translation.width) >= abs(value.translation.height) ? .horizontal : .vertical)
                    }
                    guard locked == .horizontal else { return }
                    model.dragChanged(translation: value.translation.width, spacing: spacing)
                }
                .onEnded { value in
                    // Only acts when a horizontal drag is live (the model keeps its start).
                    model.dragEnded(velocity: value.velocity.width, spacing: spacing, reduceMotion: reduceMotion)
                }
        )
        .onChange(of: axis) { _, locked in
            // Gesture state went back to nil: after onEnded this is a no-op; after a system cancel it settles.
            if locked == nil { model.dragCancelled(reduceMotion: reduceMotion) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(JourneyReportScrubberCopy.rulerLabel.text(lang)))
        .accessibilityValue(Text(spokenValue))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: model.step(1, reduceMotion: true)
            case .decrement: model.step(-1, reduceMotion: true)
            @unknown default: break
            }
        }
        .accessibilityAction(named: Text(JourneyReportScrubberCopy.previous.text(lang))) { model.step(-1, reduceMotion: true) }
        .accessibilityAction(named: Text(JourneyReportScrubberCopy.next.text(lang))) { model.step(1, reduceMotion: true) }
        .cheinHaptic(.light, trigger: model.stop) // one light tap each time the needle reaches another stop
    }

    private var spokenValue: String {
        let index = model.stop
        guard stops.indices.contains(index) else { return "" }
        return JourneyReportScrubberCopy.spoken(index, stop: stops[index], lang: lang)
    }

    private var ticks: some View {
        Canvas { context, size in
            let v = model.position
            let lit = min(Double(model.lastIndex), max(0, v)) + 0.01
            let mid = size.width / 2
            for i in stops.indices {
                for j in 0..<6 {
                    if i == stops.count - 1 && j > 0 { break }
                    let p = Double(i) + Double(j) / 6
                    let x = mid + CGFloat(p - v) * spacing
                    guard x > -4 && x < size.width + 4 else { continue }
                    let major = j == 0
                    let rect = CGRect(x: x - 1, y: major ? 11 : 18, width: 2, height: major ? 28 : 14)
                    let colour = p <= lit ? JourneyReportPalette.ink : (major ? JourneyReportPalette.tickMajor : JourneyReportPalette.tickMinor)
                    context.fill(Path(roundedRect: rect, cornerRadius: 1), with: .color(colour))
                }
            }
        }
        .frame(height: Self.tickArea)
        .accessibilityHidden(true)
    }

    private var labels: some View {
        let current = model.stop
        let texts = JourneyReportScrubberCopy.rulerLabels(stops)
        return HStack(spacing: 0) {
            ForEach(Array(texts.enumerated()), id: \.offset) { index, text in
                Button {
                    model.settle(to: index, velocity: 0, reduceMotion: reduceMotion)
                } label: {
                    Text(text)
                        .font(.chein(.caption, weight: index == current ? .semibold : .regular))
                        .monospacedDigit()
                        .foregroundStyle(index == current ? JourneyReportPalette.ink : JourneyReportPalette.tickMajor)
                        .frame(width: spacing)
                        .frame(minHeight: CheinSpace.hit, alignment: .top)
                        .padding(.top, 4)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHidden(true)
            }
        }
        .fixedSize()
        .offset(x: (CGFloat(stops.count - 1) / 2 - CGFloat(model.position)) * spacing)
        .frame(width: 1) // the strip is wider than the screen; centre it without widening the ruler
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Body parts (C2)

/// One of the three numbers (`.g3`).
struct JourneyReportNumber: Equatable {
    let value: String
    let label: CheinCopy
}

/// `.g3`: equal columns of big tabular numbers on a dark card. At accessibility sizes the columns stack.
struct JourneyReportNumbers: View {
    let items: [JourneyReportNumber]
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CheinRadius.s)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                VStack(spacing: 0) {
                    Text(item.value)
                        .font(.chein(.title2, weight: .bold))
                        .monospacedDigit()
                        // A long time or a very large score stays one whole number in its third of the card.
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(.horizontal, CheinRadius.xs / 2)
                        .foregroundStyle(JourneyReportPalette.ink)
                    Text(item.label.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(JourneyReportPalette.ink2)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 13)
        .background(JourneyReportPalette.card, in: RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
        .padding(.horizontal, CheinSpace.side)
    }
}

/// `.gl`: a dark rounded card of rows (each row draws its own hairline above it, except the first).
struct JourneyReportGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(JourneyReportPalette.card, in: RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
            .padding(.horizontal, CheinSpace.side)
    }
}

/// The 1 px `#232326` line between card rows.
struct JourneyReportHairline: ViewModifier {
    let shown: Bool

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if shown {
                Rectangle().fill(JourneyReportPalette.line).frame(height: 1).accessibilityHidden(true)
            }
        }
    }
}

/// `.gl .r` (15 px): title, value (bold white when `strong`), chevron when it opens something.
struct JourneyReportRow: View {
    let title: CheinCopy
    var value: CheinCopy? = nil
    var strong: Bool = false
    var divider: Bool = true
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if let action {
                Button(action: action) { row(chevron: true) }
                    .buttonStyle(JourneyReportRowStyle())
            } else {
                row(chevron: false).accessibilityElement(children: .combine)
            }
        }
        .modifier(JourneyReportHairline(shown: divider))
    }

    private func row(chevron: Bool) -> some View {
        // At the accessibility sizes the value goes under the title instead of squeezing beside it.
        let stacked = typeSize.isAccessibilitySize
        let pair = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs / 2))
            : AnyLayout(HStackLayout(spacing: CheinRadius.s - 1))
        return HStack(spacing: CheinRadius.s - 1) {
            pair {
                Text(title.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(JourneyReportPalette.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let value {
                    Text(value.text(lang))
                        .font(.chein(.subhead, weight: strong ? .semibold : .regular))
                        .monospacedDigit()
                        .foregroundStyle(strong ? JourneyReportPalette.ink : JourneyReportPalette.ink2)
                        .multilineTextAlignment(stacked ? .leading : .trailing)
                        .fixedSize(horizontal: false, vertical: stacked)
                }
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(JourneyReportPalette.ink3)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.hit, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// `.gl .r` in 节点: the stop's photo (opens the photo) or its number, name over kind, points.
struct JourneyReportNodeRow: View {
    let number: Int
    let name: CheinCopy
    /// Nil (live data without a completion mode) shows the name alone.
    let kind: CheinCopy?
    let score: Int?
    let photo: String?
    var divider: Bool = true
    var action: (() -> Void)? = nil
    @ScaledMetric(relativeTo: .body) private var tile: CGFloat = 38
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Group {
            if let action {
                Button(action: action) { row }
                    .buttonStyle(JourneyReportRowStyle())
                    .accessibilityHint(Text(CheinCopy(zh: "看照片", en: "Shows the photo").text(lang)))
            } else {
                row.accessibilityElement(children: .combine)
            }
        }
        .modifier(JourneyReportHairline(shown: divider))
    }

    private var row: some View {
        HStack(spacing: CheinRadius.s - 1) {
            JourneyReportThumb(photo: photo, number: number, size: tile, radius: 9)
            VStack(alignment: .leading, spacing: 0) {
                Text(name.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(JourneyReportPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let kind, !kind.text(lang).isEmpty {
                    Text(kind.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(JourneyReportPalette.ink2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let score {
                Text("\(score)")
                    .font(.chein(.subhead))
                    .monospacedDigit()
                    .foregroundStyle(JourneyReportPalette.ink2)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.hit, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// Pressed state for card rows.
struct JourneyReportRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? JourneyReportPalette.line : JourneyReportPalette.fadeClear)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.wbtn` / `.gbtn`: 52 pt capsules, white 分享 and grey 结算.
struct JourneyReportCapsuleStyle: ButtonStyle {
    let prominent: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(prominent ? JourneyReportPalette.onInk : JourneyReportPalette.ink)
            .multilineTextAlignment(.center)
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(prominent ? JourneyReportPalette.ink : JourneyReportPalette.secondaryFill, in: Capsule())
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

extension JourneyReportRoute {
    /// What `JourneyReportPage` shows when no live route is passed: the sample in DEBUG builds, nothing in release.
    static var fixture: JourneyReportRoute? {
        #if DEBUG
        return .sample()
        #else
        return nil
        #endif
    }
}

#if DEBUG
#Preview("ruler") {
    struct Host: View {
        @StateObject private var ruler = JourneyReportRulerModel()
        let route = JourneyReportRoute.sample()
        var body: some View {
            ScrollView {
                if let path = JourneyReportPath.build(route) {
                    JourneyReportHero(
                        path: path, stops: route.stops,
                        pill: CheinCopy(zh: "通关", en: "Cleared"),
                        title: L05ReportData.theme,
                        subtitle: CheinCopy(zh: "12月10日 · 3.2 公里", en: "Dec 10 · 3.2 km"),
                        ruler: ruler
                    )
                }
            }
            .background(JourneyReportPalette.ground)
            .onAppear { ruler.configure(count: route.stops.count) }
        }
    }
    return Host()
}
#endif
