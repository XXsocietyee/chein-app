import SwiftUI
import MapKit
import CheinDesign

/// official-route with live stops (`.r4-map.sm`): the street map with the route's own stops and the line through them,
/// not walked yet. The rows under it open a stop, so the map takes no touches and VoiceOver reads the rows.
struct L03RouteStopsMap: View {
    let route: L03WalkRoute

    private var points: [CLLocationCoordinate2D] {
        route.line.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
    }

    var body: some View {
        // `.automatic` frames everything drawn below.
        Map(initialPosition: .automatic, interactionModes: []) {
            MapPolyline(coordinates: points)
                .stroke(L03MapInk.walk.opacity(0.6), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                Annotation("", coordinate: point, anchor: .center) {
                    Circle()
                        .fill(L03MapInk.rgb(142, 142, 147))
                        .frame(width: 14, height: 14)
                        .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: 2))
                }
                .annotationTitles(.hidden)
            }
        }
        // The same muted, dark street map as roam-nearby.
        .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
        .environment(\.colorScheme, .dark)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
