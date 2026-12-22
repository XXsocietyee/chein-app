import SwiftUI
import MapKit

/// 开场路线飞越 (mini-program `components/route-fly` + `play-fly.js _openRouteFly`, prototype `vmOpening`),
/// as an Apple Maps flyover: the smoothed route (`PlayRouteFlyLayout`, same path and kilometres as the
/// mini-program) is drawn on MapKit, the camera eases from the whole route to each stop in order and settles
/// on the first one, and the route card (公里 / 站 / chapter list) rests below with one 出发 button.
/// Reduce Motion: the whole route at once, no camera travel. Display only: it sends nothing.
@MainActor struct NR2RouteFlyView: View {
    struct Stop: Identifiable {
        let id: Int
        let order: Int
        let name: String
        let coordinate: CLLocationCoordinate2D
    }
    struct Chapter: Identifiable {
        let id: Int
        let title: String
        let stops: Int
    }
    let title: String
    let stops: [Stop]
    let chapters: [Chapter]
    var tint: Color = CYColor.brand
    /// r17-L31 `/api/play/nodes` `totalMileage` / `totalTime`: the card reads the server distance first, like `_routeKm`.
    var serverKilometres: Double? = nil
    var totalTimeSeconds: Double? = nil
    let onGo: () -> Void
    @State private var camera: MapCameraPosition = .automatic
    @State private var focused: Int?
    /// Stop number badge: grows with Dynamic Type instead of a fixed 26 pt text frame (native-rules R4).
    @ScaledMetric(relativeTo: .caption) private var badgeSize: CGFloat = 26
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    private var layout: PlayRouteFlyLayout.Layout? {
        PlayRouteFlyLayout.layout(stops.map { (longitude: $0.coordinate.longitude, latitude: $0.coordinate.latitude) })
    }

    var body: some View {
        NavigationStack {
            map
                .safeAreaInset(edge: .bottom, spacing: 0) { card }
                .navigationTitle(Text(verbatim: title))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("playx.cancel") { dismiss() }
                    }
                }
                .task { await fly() }
        }
        .accessibilityIdentifier("play.nr2.routeFly")
    }

    private var map: some View {
        Map(position: $camera) {
            if let layout {
                MapPolyline(coordinates: layout.coordinates.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) })
                    .stroke(tint, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
            ForEach(stops) { stop in
                Annotation(stop.name, coordinate: stop.coordinate) {
                    Text(verbatim: "\(stop.order)")
                        .font(.caption.bold()).monospacedDigit()
                        .foregroundStyle(.white)
                        .frame(width: badgeSize, height: badgeSize)
                        .background(stop.id == focused ? tint : Color.secondary, in: Circle())
                        .overlay(Circle().stroke(.white, lineWidth: 2))
                        .accessibilityHidden(true)
                }
            }
        }
        .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll))
        .mapControls { MapCompass() }
        .accessibilityIdentifier("play.nr2.routeFly.map")
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 20) {
                if let km = PlayRouteFlyLayout.routeKilometres(server: serverKilometres, layout: layout) {
                    reading(PlayDepartureBrief.format(km), unit: "play.brief.unit.km")
                }
                if let minutes = PlayRouteFlyLayout.routeMinutes(totalTimeSeconds: totalTimeSeconds) {
                    reading("\(minutes)", unit: "play.brief.unit.minutes")
                }
                reading("\(stops.count)", unit: "play.brief.unit.stops")
                if !chapters.isEmpty { reading("\(chapters.count)", unit: "play.brief.unit.chapters") }
            }
            if !chapters.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(chapters.enumerated()), id: \.element.id) { index, chapter in
                        LabeledContent {
                            Text("play.nr2.route.stops \(chapter.stops)").monospacedDigit()
                        } label: {
                            Text(verbatim: Self.chapterNumeral(index) + " · " + chapter.title).lineLimit(1)
                        }
                        .font(.subheadline)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            Button {
                dismiss()
                onGo()
            } label: {
                Text("play.brief.go").frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier("play.nr2.routeFly.go")
        }
        .padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    private func reading(_ value: String, unit: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value).font(.title2.bold()).monospacedDigit()
            Text(unit).font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    /// `play-fly.js CN`: 一 … 十, then Arabic numerals.
    static func chapterNumeral(_ index: Int) -> String {
        let numerals = Array("一二三四五六七八九十")
        return index >= 0 && index < numerals.count ? String(numerals[index]) : String(index + 1)
    }

    private func fly() async {
        let coordinates = stops.map(\.coordinate)
        guard !coordinates.isEmpty else { return }
        camera = .region(CYMapRegion.boundingRegion(coordinates: coordinates))
        guard !reduceMotion, stops.count > 1 else { focused = stops.first?.id; return }
        try? await Task.sleep(for: .milliseconds(700))
        // Each leg is a short glide; the whole flight stays under ~8 s like the mini-program clip.
        let step = min(1.6, max(0.6, 7.0 / Double(stops.count)))
        for stop in stops {
            guard !Task.isCancelled else { return }
            focused = stop.id
            withAnimation(.smooth(duration: step)) {
                camera = .camera(MapCamera(centerCoordinate: stop.coordinate, distance: 1400, heading: 0, pitch: 55))
            }
            try? await Task.sleep(for: .seconds(step))
        }
        guard !Task.isCancelled, let first = stops.first else { return }
        focused = first.id
        withAnimation(.smooth(duration: 1.2)) {
            camera = .camera(MapCamera(centerCoordinate: first.coordinate, distance: 900, heading: 0, pitch: 45))
        }
    }
}
