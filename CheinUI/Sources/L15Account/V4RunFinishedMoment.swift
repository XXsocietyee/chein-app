import CheinDesign
import SwiftUI

struct V4RunFinishedMoment: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var playToken = 0
    @State private var skipToken = 0
    @State private var km: Double = 0
    @State private var minutes: Int = 0
    @State private var stamps: Int = 0
    @State private var routeProgress: CGFloat = 0
    @State private var successTick = 0
    @State private var runID = UUID()

    private let targetKm = 3.2
    private let targetMinutes = 42
    private let targetStamps = 5

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
                Text(V4MomentsCopy.finishTitle.text(lang))
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.primary)

                routeCard

                Grid(horizontalSpacing: CheinSpace.cardGap, verticalSpacing: CheinSpace.cardGap) {
                    GridRow {
                        stat(value: String(format: "%.1f", km), label: V4MomentsCopy.km.text(lang))
                        stat(value: "\(minutes)", label: V4MomentsCopy.minutes.text(lang))
                        stat(value: "\(stamps)", label: V4MomentsCopy.stamps.text(lang))
                    }
                }

                ShareLink(item: V4MomentsCopy.shareBody(lang: lang)) {
                    Label(V4MomentsCopy.share.text(lang), systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("v4.moments.finish.share")
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinSpace.cardGap)
        }
        .background(Color(.systemGroupedBackground))
        .v4MomentChrome(
            title: V4MomentsCopy.finish.text(lang),
            playToken: $playToken,
            skipToken: $skipToken,
            lang: lang,
            shareText: V4MomentsCopy.shareBody(lang: lang)
        )
        .sensoryFeedback(.success, trigger: successTick)
        .accessibilityIdentifier("v4.moments.finish.stage")
        .task { await play() }
        .onChange(of: playToken) { _, _ in
            runID = UUID()
            Task { await play() }
        }
        .onChange(of: skipToken) { _, _ in
            runID = UUID()
            settleNow()
        }
    }

    private var routeCard: some View {
        Canvas { context, size in
            let path = routePath(in: size)
            context.stroke(
                path,
                with: .color(Color.secondary.opacity(0.25)),
                style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round)
            )
            context.stroke(
                path.trimmedPath(from: 0, to: routeProgress),
                with: .color(CheinColor.replayRoute),
                style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round)
            )
        }
        .frame(maxWidth: .infinity)
        .frame(height: 220)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
        .accessibilityLabel(V4MomentsCopy.finishTitle.text(lang))
        .accessibilityValue("\(Int(routeProgress * 100))%")
    }

    private func stat(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.largeTitle.weight(.bold))
                .monospacedDigit()
                .contentTransition(.numericText())
                .foregroundStyle(.primary)
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CheinSpace.cardGap)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func routePath(in size: CGSize) -> Path {
        let points: [CGPoint] = [
            CGPoint(x: 0.10, y: 0.78),
            CGPoint(x: 0.22, y: 0.62),
            CGPoint(x: 0.34, y: 0.58),
            CGPoint(x: 0.46, y: 0.40),
            CGPoint(x: 0.58, y: 0.44),
            CGPoint(x: 0.70, y: 0.28),
            CGPoint(x: 0.86, y: 0.22)
        ]
        var path = Path()
        for (index, point) in points.enumerated() {
            let mapped = CGPoint(x: point.x * size.width, y: point.y * size.height)
            if index == 0 { path.move(to: mapped) }
            else { path.addLine(to: mapped) }
        }
        return path
    }

    @MainActor
    private func play() async {
        let token = runID
        km = 0
        minutes = 0
        stamps = 0
        routeProgress = 0
        if reduceMotion {
            withAnimation(V4MomentsMotion.fade) { settleNow() }
            successTick += 1
            return
        }
        withAnimation(CheinMotion.push) { routeProgress = 1 }
        let steps = 24
        for step in 1...steps {
            try? await Task.sleep(for: .milliseconds(50))
            guard token == runID else { return }
            let t = Double(step) / Double(steps)
            withAnimation(CheinMotion.glass) {
                km = (targetKm * t * 10).rounded() / 10
                minutes = Int((Double(targetMinutes) * t).rounded())
                stamps = Int((Double(targetStamps) * t).rounded())
            }
        }
        settleNow()
        successTick += 1
    }

    private func settleNow() {
        km = targetKm
        minutes = targetMinutes
        stamps = targetStamps
        routeProgress = 1
    }
}
