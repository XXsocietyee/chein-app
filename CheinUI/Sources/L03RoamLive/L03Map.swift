import SwiftUI
import CheinDesign

struct L03Viewport {
    var x: Double = 0
    var y: Double = 0
    var w: Double = 1
    var h: Double = 1
    static let full = L03Viewport()
}

struct L03Map: View {
    var lit: Set<String> = []
    var showFog = true
    var showLabels = true
    var showRoute = false
    var routeProgress: Double = 0
    var pins: [L03POI] = []
    var showPins = true
    var pinLabels = false
    var done: Set<String> = []
    var dot: (Double, Double)?
    var runners: [L03Runner] = []
    var teams: [L03Team] = []
    var clusters: [L03Cluster] = []
    var viewport = L03Viewport.full
    var onPin: (L03POI) -> Void = { _ in }
    var onRunner: (L03Runner) -> Void = { _ in }
    var onTeam: (L03Team) -> Void = { _ in }
    var onCluster: (L03Cluster) -> Void = { _ in }
    @Environment(\.cheinLang) private var lang

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                Canvas { context, canvasSize in
                    draw(context: &context, size: canvasSize)
                }
                .accessibilityHidden(true)
                if showLabels {
                    ForEach(L03Data.districts) { district in
                        let on = !showFog || lit.contains(district.id)
                        Text(district.name.text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(on ? CheinColor.warning : CheinColor.textTertiary)
                            .position(point(district.x, district.y, size))
                            .allowsHitTesting(false)
                    }
                }
                if clusters.isEmpty, showPins {
                    ForEach(pins) { poi in
                        Button { onPin(poi) } label: {
                            pinFace(poi)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                        .position(point(poi.x, poi.y, size))
                        .accessibilityLabel(poi.name.text(lang))
                    }
                }
                ForEach(clusters) { cluster in
                    Button { onCluster(cluster) } label: {
                        Text("\(cluster.count)")
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .padding(.horizontal, L03Measure.tight)
                            .background(CheinColor.accent, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .position(point(cluster.x, cluster.y, size))
                    .accessibilityLabel("\(cluster.name.text(lang)) \(cluster.count)")
                }
                ForEach(runners) { runner in
                    Button { onRunner(runner) } label: {
                        Text(runner.mark)
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                            .background(runner.sameTeam ? CheinColor.success : CheinColor.accent, in: Circle())
                            .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: L03Measure.tight / 4))
                    }
                    .buttonStyle(.plain)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .position(point(runner.x, runner.y, size))
                    .accessibilityLabel(runner.name.text(lang))
                }
                ForEach(teams) { team in
                    Button { onTeam(team) } label: {
                        Text("\(team.faces)")
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.accent, in: Circle())
                            .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: L03Measure.tight / 4))
                    }
                    .buttonStyle(.plain)
                    .position(point(team.x, team.y, size))
                    .accessibilityLabel(team.name.text(lang))
                }
                if let dot {
                    Circle()
                        .fill(CheinColor.accent)
                        .frame(width: CheinRadius.m, height: CheinRadius.m)
                        .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: L03Measure.tight / 4))
                        .position(point(dot.0, dot.1, size))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
        }
        .background(CheinColor.surface)
    }

    private func point(_ x: Double, _ y: Double, _ size: CGSize) -> CGPoint {
        CGPoint(
            x: (x - viewport.x) / viewport.w * size.width,
            y: (y - viewport.y) / viewport.h * size.height
        )
    }

    private func pinFace(_ poi: L03POI) -> some View {
        VStack(spacing: 0) {
            if pinLabels {
                Text(poi.name.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ZStack {
                Circle()
                    .fill(done.contains(poi.id) ? CheinColor.warning : L03Paint.color(poi.tone))
                    .frame(width: CheinRadius.l, height: CheinRadius.l)
                if done.contains(poi.id) {
                    Image(systemName: "checkmark")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                } else {
                    Circle()
                        .fill(CheinColor.primaryFill)
                        .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                }
            }
        }
    }

    private func draw(context: inout GraphicsContext, size: CGSize) {
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(CheinColor.surface))
        let cellW = size.width / viewport.w / 4 * 0.78
        let cellH = size.height / viewport.h / 6 * 0.72
        for district in L03Data.districts {
            let on = !showFog || lit.contains(district.id)
            let origin = point(district.x, district.y, size)
            let rect = CGRect(x: origin.x - cellW / 2, y: origin.y - cellH / 2, width: cellW, height: cellH)
            let path = Path(roundedRect: rect, cornerRadius: CheinRadius.s)
            context.fill(path, with: .color(on ? CheinColor.warning.opacity(0.38) : CheinColor.ground))
        }
        var river = Path()
        river.move(to: point(0, 0.40, size))
        river.addQuadCurve(to: point(1, 0.42, size), control: point(0.5, 0.36, size))
        context.stroke(river, with: .color(CheinColor.accent.opacity(0.7)), lineWidth: CheinRadius.xs)
        guard showRoute else { return }
        let pts = L03Data.liveRoute.map { point($0.0, $0.1, size) }
        stroke(pts, through: 1, color: CheinColor.textTertiary, width: CheinRadius.xs / 2, context: &context)
        stroke(pts, through: routeProgress, color: CheinColor.warning, width: CheinRadius.xs / 2, context: &context)
    }

    private func stroke(_ pts: [CGPoint], through progress: Double, color: Color, width: CGFloat, context: inout GraphicsContext) {
        guard pts.count > 1 else { return }
        var lengths: [CGFloat] = [0]
        for index in 1..<pts.count {
            let dx = pts[index].x - pts[index - 1].x
            let dy = pts[index].y - pts[index - 1].y
            lengths.append(lengths[index - 1] + hypot(dx, dy))
        }
        let total = lengths.last ?? 1
        let limit = total * CGFloat(max(0, min(1, progress)))
        var path = Path()
        path.move(to: pts[0])
        if limit <= 0 { return }
        for index in 1..<pts.count {
            if lengths[index] <= limit {
                path.addLine(to: pts[index])
            } else {
                let span = lengths[index] - lengths[index - 1]
                let t = span == 0 ? 0 : (limit - lengths[index - 1]) / span
                let x = pts[index - 1].x + (pts[index].x - pts[index - 1].x) * t
                let y = pts[index - 1].y + (pts[index].y - pts[index - 1].y) * t
                path.addLine(to: CGPoint(x: x, y: y))
                break
            }
        }
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
}

struct L03MapList: View {
    var pois: [L03POI]
    var status: (L03POI) -> String
    var done: Set<String>
    var runners: [L03Runner]
    var lit: Set<String>
    var onPOI: (L03POI) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(L03Text.pins.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
            ForEach(pois) { poi in
                Button { onPOI(poi) } label: {
                    HStack(spacing: CheinSpace.cardGap) {
                        Circle().fill(L03Paint.color(poi.tone)).frame(width: CheinRadius.s, height: CheinRadius.s)
                        VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                            Text(poi.name.text(lang))
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textPrimary)
                            Text(poi.kind.text(lang) + " · " + status(poi))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: L03Measure.tight)
                        if done.contains(poi.id) {
                            Image(systemName: "checkmark")
                                .foregroundStyle(CheinColor.success)
                        }
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Text(L03Text.people.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.top, CheinSpace.side)
            ForEach(runners) { runner in
                HStack(spacing: CheinSpace.cardGap) {
                    Text(runner.mark)
                        .font(.chein(.footnote, weight: .bold))
                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                        .background(CheinColor.secondaryFill, in: Circle())
                        .foregroundStyle(CheinColor.textPrimary)
                    VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                        Text(runner.name.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                        Text(runnerLine(runner))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            Text(L03Text.blocksLit.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.top, CheinSpace.side)
            Text(litText)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func runnerLine(_ runner: L03Runner) -> String {
        let meters = L03Data.approxMeters(runnerXPercent: runner.x * 100)
        return "\(L03Text.about.text(lang))\(meters)\(L03Text.metersUnit.text(lang)) · \(runner.note.text(lang))"
    }

    private var litText: String {
        let names = L03Data.names(in: lit, lang: lang)
        if names.isEmpty { return L03Text.noneYet.text(lang) }
        return names.joined(separator: lang == .en ? ", " : "、")
    }
}
