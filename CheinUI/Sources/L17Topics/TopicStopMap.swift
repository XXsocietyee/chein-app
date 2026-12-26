import CheinDesign
import CheinRoute
import Foundation
import MapKit
import SwiftUI

// ui-2 · 12-26: a stop of a live theme's 路线 opens its place: a MapKit map with the stop's name and address, and
// 在地图中打开 hands it to the phone's Maps app. The app answers only for a stop of a chapter the server lets this player read
// and only with the point the server sent; any other stop stays a plain row.
//
// Coordinates: the server sends GCJ-02 inside mainland China, the datum MapKit itself draws there, so the point goes onto
// the map and to Maps unchanged (as `L02SearchMapLive` and `POIDetailLiveView`).

/// The place of one route stop, as the server sent it.
public struct L17LiveStopPlace: Sendable, Equatable, Identifiable {
    public let nodeID: Int
    public let name: String
    public let address: String
    public let latitude: Double
    public let longitude: Double
    public var id: Int { nodeID }

    public init(nodeID: Int, name: String, address: String, latitude: Double, longitude: Double) {
        self.nodeID = nodeID
        self.name = name
        self.address = address
        self.latitude = latitude
        self.longitude = longitude
    }
}

@MainActor public protocol L17TopicStopMapData: AnyObject {
    /// Nil for a stop the server keeps from this player (a locked chapter) or sent without a usable point.
    func l17StopPlace(topicID: Int, nodeID: Int) -> L17LiveStopPlace?
}

enum L17StopMapRules {
    @MainActor static var provider: (any L17TopicStopMapData)? {
        guard let provider = L17Live.provider else { return nil }
        return provider as? any L17TopicStopMapData
    }

    /// A point MapKit can show: finite, in range, and not the 0 the server sends for "none".
    static func usable(latitude: Double?, longitude: Double?) -> Bool {
        guard let latitude, let longitude, latitude.isFinite, longitude.isFinite else { return false }
        guard abs(latitude) <= 90, abs(longitude) <= 180 else { return false }
        return latitude != 0 && longitude != 0
    }

    /// The place of a live stop, or nil when the row stays plain.
    @MainActor static func place(topicID: Int?, nodeID: Int) -> L17LiveStopPlace? {
        guard let topicID, topicID > 0, nodeID > 0, let provider else { return nil }
        guard let place = provider.l17StopPlace(topicID: topicID, nodeID: nodeID),
              usable(latitude: place.latitude, longitude: place.longitude),
              !place.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return place
    }
}

/// The stop's sheet: map, name, address and 在地图中打开.
struct L17StopMapSheet: View {
    let place: L17LiveStopPlace

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang

    private var point: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L17SheetHeader(title: L17Copy("站点位置", "Stop location")) { dismiss() }
                Map(initialPosition: .region(MKCoordinateRegion(center: point, latitudinalMeters: 600, longitudinalMeters: 600))) {
                    Marker(place.name, coordinate: point)
                        .tint(CheinColor.textPrimary)
                }
                .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
                .frame(height: 260)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .accessibilityLabel(Text(L17Copy("\(place.name)的地图", "Map of \(place.name)").text(lang)))
                L17Text(CheinCopy(zh: place.name, en: place.name), style: .title3, weight: .semibold)
                if !place.address.isEmpty {
                    L17Text(CheinCopy(zh: place.address, en: place.address), style: .subhead, color: CheinColor.textSecondary)
                        .textSelection(.enabled)
                }
                Button(action: openInMaps) {
                    Label(L17Copy("在地图中打开", "Open in Maps").text(lang), systemImage: "map")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.ground)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background(CheinColor.textPrimary, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(L17PressStyle())
                .padding(.top, 6)
                .accessibilityHint(Text(L17Copy("在地图 App 中查看步行路线", "Shows the walking route in the Maps app").text(lang)))
            }
            .padding(L17Metric.inset)
        }
        .background(CheinPaper.ground.ignoresSafeArea())
    }

    /// Apple Maps, walking, to the stop's point (the hand-over of `POIDetailLiveView`).
    private func openInMaps() {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: point))
        item.name = place.name
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
    }
}
