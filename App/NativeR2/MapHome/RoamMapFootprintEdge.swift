import SwiftUI
import MapKit
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// cloud-1209 roam-pages: MP pages/roam `footprintHint` (utils/roam-footprint-hint.js). One local highlight at the end
// of the latest saved walk, only while that end still borders ground the person has not walked. It draws no route,
// gives no direction, sends nothing to a server and never puts a coordinate into the copy. MP gates it on the
// `roamNpcEvent` feature flag; so does the app.

/// The pure rule, kept apart from the view so it reads like the MP helper.
enum RoamMapFootprintEdge {
    /// MP `_syncSparkCircles` footprint circle: radius 72 m.
    static let radiusMeters: CLLocationDistance = 72
    /// MP `hasUnexploredNeighbor`: the eight cells 160 m around the edge.
    static let neighbourMeters = 160.0
    static let flagKey = "roamNpcEvent"

    /// The edge of the latest saved walk with a track, or nil when there is none or every neighbour is walked.
    static func edge(in records: [RoamHistoryRecord]) -> RoamCoordinate? {
        var latest: (ts: Int64, point: RoamHistoryPoint)?
        var walked = Set<String>()
        for record in records {
            let track = record.track.filter(isValid)
            for point in track { walked.insert(geohash(latitude: point.lat, longitude: point.lng)) }
            guard let last = track.last else { continue }
            if latest == nil || record.ts > latest!.ts { latest = (record.ts, last) }
        }
        guard let edge = latest?.point, hasUnwalkedNeighbour(edge, walked: walked) else { return nil }
        return RoamCoordinate(latitude: edge.lat, longitude: edge.lng)
    }

    static func isValid(_ point: RoamHistoryPoint) -> Bool {
        point.lat.isFinite && point.lng.isFinite && abs(point.lat) <= 90 && abs(point.lng) <= 180
            && !(point.lat == 0 && point.lng == 0)
    }

    static func hasUnwalkedNeighbour(_ point: RoamHistoryPoint, walked: Set<String>) -> Bool {
        guard !walked.isEmpty else { return false }
        let dLat = neighbourMeters / 111_320
        let dLng = neighbourMeters / (111_320 * max(0.01, cos(point.lat * .pi / 180)))
        let offsets: [(Double, Double)] = [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)]
        return offsets.contains { offset in
            !walked.contains(geohash(latitude: point.lat + dLat * offset.0, longitude: point.lng + dLng * offset.1))
        }
    }

    /// Base-32 geohash, 7 characters by default (MP `geohash7`, about 150 m cells).
    static func geohash(latitude: Double, longitude: Double, precision: Int = 7) -> String {
        let alphabet = Array("0123456789bcdefghjkmnpqrstuvwxyz")
        var lat = (-90.0, 90.0), lng = (-180.0, 180.0)
        var even = true, bits = 0, value = 0
        var out = ""
        while out.count < precision {
            if even {
                let mid = (lng.0 + lng.1) / 2
                if longitude >= mid { value = (value << 1) | 1; lng.0 = mid } else { value = value << 1; lng.1 = mid }
            } else {
                let mid = (lat.0 + lat.1) / 2
                if latitude >= mid { value = (value << 1) | 1; lat.0 = mid } else { value = value << 1; lat.1 = mid }
            }
            even.toggle()
            bits += 1
            if bits == 5 {
                out.append(alphabet[value])
                bits = 0
                value = 0
            }
        }
        return out
    }
}

/// MP `prompt-slot topcard` 足迹边缘: label, one neutral line, close. The line never says where to go.
struct RoamMapFootprintEdgeCard: View {
    let onClose: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: CYDS.Space.x2) {
            Image(systemName: "shoeprints.fill")
                .cyText(.body, weight: .medium)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text("nativeR2.mapHome.footprintEdge.title")
                    .cyText(.label, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                Text("nativeR2.mapHome.footprintEdge.body")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            // Liquid Dark (std-refs §1): an inline card closes with a text link, not a drawn ✕.
            Button(action: onClose) {
                Text("liquid.action.gotIt")
                    .cyText(.label, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.link)
                    .padding(.horizontal, CYDS.Space.x3)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(CYLiquidPressStyle())
            .accessibilityIdentifier("roam.mapHome.footprintEdge.close")
        }
        .padding(.leading, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x1)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .accessibilityIdentifier("roam.mapHome.footprintEdge")
    }
}
