import CheinDesign
import MapKit
import SwiftUI

struct V4FogLiftingMoment: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var playToken = 0
    @State private var skipToken = 0
    @State private var revealed = 0
    @State private var successTick = 0
    @State private var runID = UUID()
    @State private var position: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 31.2304, longitude: 121.4737),
            span: MKCoordinateSpan(latitudeDelta: 0.018, longitudeDelta: 0.018)
        )
    )

    private let columns = 4
    private let rows = 6
    private var tileCount: Int { columns * rows }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                Text(V4MomentsCopy.fogTitle.text(lang))
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.primary)
                Spacer()
                Text("\(revealed)/\(tileCount) \(V4MomentsCopy.fogLit.text(lang))")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, CheinSpace.side)

            Map(position: $position) {
                Marker(V4MomentsCopy.fogTitle.text(lang), coordinate: CLLocationCoordinate2D(latitude: 31.2304, longitude: 121.4737))
            }
            .mapStyle(.standard(emphasis: .muted))
            .mapControls {
                MapCompass()
            }
            .overlay {
                fogGrid
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            .padding(.horizontal, CheinSpace.side)
            .accessibilityLabel(V4MomentsCopy.fog.text(lang))
            .accessibilityValue("\(revealed)/\(tileCount)")
        }
        .padding(.top, CheinSpace.cardGap)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(.systemGroupedBackground))
        .v4MomentChrome(
            title: V4MomentsCopy.fog.text(lang),
            playToken: $playToken,
            skipToken: $skipToken,
            lang: lang
        )
        .sensoryFeedback(.success, trigger: successTick)
        .accessibilityIdentifier("v4.moments.fog.stage")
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

    private var fogGrid: some View {
        VStack(spacing: 2) {
            ForEach(0..<rows, id: \.self) { row in
                HStack(spacing: 2) {
                    ForEach(0..<columns, id: \.self) { col in
                        fogTile(row * columns + col)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func fogTile(_ index: Int) -> some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(Color(.systemBackground).opacity(index < revealed ? 0 : 0.82))
            .overlay {
                if index >= revealed {
                    Image(systemName: "cloud.fog.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @MainActor
    private func play() async {
        let token = runID
        revealed = 0
        if reduceMotion {
            withAnimation(V4MomentsMotion.fade) { settleNow() }
            successTick += 1
            return
        }
        for step in 1...tileCount {
            try? await Task.sleep(for: .milliseconds(70))
            guard token == runID else { return }
            withAnimation(CheinMotion.pop) { revealed = step }
        }
        successTick += 1
    }

    private func settleNow() {
        revealed = tileCount
    }
}
