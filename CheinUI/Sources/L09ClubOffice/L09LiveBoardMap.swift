import CheinAssets
import CheinDesign
import SwiftUI
#if canImport(MapKit)
import MapKit
#endif

/// `.tsb-hero` of the team detail (club-live-board@team): the system map with the team's route, the numbered stops
/// (done ones filled vermilion) and the members' faces at the current stop. MapKit only, never a drawn map.
/// The route below is the prototype's preview route (CheinHost / previews); the live projection carries no positions,
/// so live boards never show this hero.
struct L09LiveBoardMapHero: View {
    let done: Int
    let faces: [String]
    @Environment(\.cheinLang) private var lang

    /// Preview route along the north Bund (外白渡桥 → 邮政大楼 → 苏州河), one coordinate per stop.
    static let route: [(Double, Double)] = [
        (31.2396, 121.4905), (31.2421, 121.4911), (31.2446, 121.4902), (31.2440, 121.4869),
        (31.2452, 121.4840), (31.2470, 121.4858), (31.2482, 121.4889), (31.2474, 121.4921)
    ]

    var body: some View {
        content
            .frame(maxWidth: .infinity)
            .frame(height: 360)
            .clipped()
            .accessibilityElement()
            .accessibilityLabel(Text(CheinCopy(
                zh: "队伍位置：第 \(min(done + 1, Self.route.count)) 站附近，共 \(Self.route.count) 站",
                en: "Team position: near stop \(min(done + 1, Self.route.count)) of \(Self.route.count)"
            ).text(lang)))
    }

    @ViewBuilder private var content: some View {
        #if canImport(MapKit)
        let points = Self.route.map { CLLocationCoordinate2D(latitude: $0.0, longitude: $0.1) }
        let here = points[min(max(done, 0), points.count - 1)]
        Map(initialPosition: .region(MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 31.2442, longitude: 121.4882),
            latitudinalMeters: 1500, longitudinalMeters: 1500
        )), interactionModes: []) {
            MapPolyline(coordinates: points)
                .stroke(CheinPaper.ink.opacity(0.85), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                if index != min(max(done, 0), points.count - 1) {
                    Annotation("", coordinate: point) { stopMark(index) }
                }
            }
            Annotation("", coordinate: here) { faceCluster }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .environment(\.colorScheme, .dark)
        .allowsHitTesting(false)
        #else
        CheinColor.surface
        #endif
    }

    private func stopMark(_ index: Int) -> some View {
        let stamped = index < done
        return Circle()
            .fill(stamped ? CheinPaper.seal : CheinColor.ground)
            .frame(width: 18, height: 18)
            .overlay {
                Text(verbatim: "\(index + 1)")
                    .font(.chein(.caption, weight: .bold))
                    .dynamicTypeSize(.large)
                    .foregroundStyle(stamped ? CheinPaper.onSeal : CheinPaper.ink)
            }
            .overlay(Circle().strokeBorder(CheinPaper.ink, lineWidth: 1.2))
    }

    /// The members' faces stacked two by two at the current stop, as `.tsb-hero` shows them.
    private var faceCluster: some View {
        let shown = Array(faces.prefix(4))
        return LazyVGrid(columns: [GridItem(.fixed(28), spacing: 2), GridItem(.fixed(28), spacing: 2)], spacing: 2) {
            ForEach(Array(shown.enumerated()), id: \.offset) { _, face in
                CheinPicture(face)
                    .frame(width: 28, height: 28)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(CheinPaper.ink, lineWidth: 2))
            }
        }
        .frame(width: 58)
    }
}
