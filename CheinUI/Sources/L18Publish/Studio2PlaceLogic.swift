import CheinRoute
import CoreLocation
import Foundation

// studio2-place · 选地点: the pure parts of the page (no views, no MapKit calls), so they can be unit tested.

/// Coordinate systems on this page.
///
/// - The map. Inside mainland China, MapKit draws GCJ-02 map data, so a point read off the map with `MapProxy.convert`
///   is already GCJ-02. Outside China, it is WGS-84, and the two systems are the same there. The page stores map
///   points as they are and never converts them.
/// - Search results (`MKLocalSearch` map items) are in the map's own system, so they are stored as they are too.
/// - The device location (`CLLocationManager`) is WGS-84 everywhere. It is converted to GCJ-02 once, only to measure
///   the distance column, and it is never stored, logged or sent.
///
/// The conversion is the one in `Core/RuntimeLocationProjection.swift` (`projectWGS84`), copied here because
/// L18Publish cannot import QuestifyCore. It uses the same bounding box, so points outside the box come back unchanged.
enum Studio2PlaceGeo {
    static func gcj02(fromWGS84 c: CLLocationCoordinate2D) -> CLLocationCoordinate2D {
        let lng = c.longitude, lat = c.latitude
        guard isInConversionBox(c) else { return c }
        let x = lng - 105, y = lat - 35, pi = Double.pi
        var dlat = -100 + 2 * x + 3 * y + 0.2 * y * y + 0.1 * x * y + 0.2 * sqrt(abs(x))
        dlat += (20 * sin(6 * x * pi) + 20 * sin(2 * x * pi)) * 2 / 3
        dlat += (20 * sin(y * pi) + 40 * sin(y / 3 * pi)) * 2 / 3
        dlat += (160 * sin(y / 12 * pi) + 320 * sin(y * pi / 30)) * 2 / 3
        var dlng = 300 + x + 2 * y + 0.1 * x * x + 0.1 * x * y + 0.1 * sqrt(abs(x))
        dlng += (20 * sin(6 * x * pi) + 20 * sin(2 * x * pi)) * 2 / 3
        dlng += (20 * sin(x * pi) + 40 * sin(x / 3 * pi)) * 2 / 3
        dlng += (150 * sin(x / 12 * pi) + 300 * sin(x / 30 * pi)) * 2 / 3
        let rad = lat / 180 * pi, ee = 0.00669342162296594323, a = 6378245.0
        let magic = 1 - ee * sin(rad) * sin(rad), root = sqrt(magic)
        return CLLocationCoordinate2D(
            latitude: lat + dlat * 180 / ((a * (1 - ee)) / (magic * root) * pi),
            longitude: lng + dlng * 180 / (a / root * cos(rad) * pi)
        )
    }

    /// The same box as `RuntimeLocationProjection.projectWGS84`.
    static func isInConversionBox(_ c: CLLocationCoordinate2D) -> Bool {
        c.longitude >= 72.004 && c.longitude <= 137.8347 && c.latitude >= 0.8293 && c.latitude <= 55.8271
    }

    /// Metres between two points in the same system, through the one studio2 formula (`Studio2Place.metres`).
    static func metres(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        Studio2Place.metres(latitude: a.latitude, longitude: a.longitude, toLatitude: b.latitude, longitude: b.longitude)
    }

    /// 560 米 / 1.9 公里, as the HTML's distance column.
    static func distanceText(_ metres: Double, english: Bool) -> String {
        if metres < 1000 {
            let m = max(10, Int((metres / 10).rounded()) * 10)
            return english ? "\(m) m" : "\(m) 米"
        }
        let km = (metres / 100).rounded() / 10
        let text = km >= 10 ? String(Int(km.rounded())) : String(format: "%.1f", km)
        return english ? "\(text) km" : "\(text) 公里"
    }

    static func isValid(_ c: CLLocationCoordinate2D) -> Bool {
        CLLocationCoordinate2DIsValid(c) && !(c.latitude == 0 && c.longitude == 0)
    }
}

/// 到达范围: 20–200 metres. Dragging snaps to 5 m (HTML); VoiceOver and the keyboard step by 10 m.
enum Studio2PlaceRadius {
    static let range = Studio2Place.radiusRange
    static let dragStep = 5
    static let accessibilityStep = 10
    /// The white fill starts at 36 % of the bar so the label always sits inside it (HTML `.es .f`).
    static let fillFloor = 0.36

    static func clamped(_ value: Int) -> Int { min(max(value, range.lowerBound), range.upperBound) }

    /// 0…1 across the range.
    static func progress(_ value: Int) -> Double {
        Double(clamped(value) - range.lowerBound) / Double(range.upperBound - range.lowerBound)
    }

    /// Width of the white fill as a fraction of the bar.
    static func fill(_ value: Int) -> Double { fillFloor + progress(value) * (1 - fillFloor) }

    /// The finger's x as a fraction of the bar (may be outside 0…1) → the raw position on the range, unclamped.
    static func position(atBarFraction f: Double) -> Double { (f - fillFloor) / (1 - fillFloor) }

    /// The value for a finger position, snapped to 5 m and clamped.
    static func value(atBarFraction f: Double) -> Int {
        let q = min(max(position(atBarFraction: f), 0), 1)
        let steps = Double(range.upperBound - range.lowerBound) / Double(dragStep)
        return clamped(range.lowerBound + Int((q * steps).rounded()) * dragStep)
    }

    /// How far past an end the finger is (negative below 20, positive above 200, 0 inside).
    static func overshoot(atBarFraction f: Double) -> Double {
        let q = position(atBarFraction: f)
        return q > 1 ? q - 1 : (q < 0 ? q : 0)
    }

    /// The small stretch past an end: at most 4 % wider and 6 pt off centre (HTML).
    static func stretch(overshoot o: Double) -> (scale: Double, offset: Double) {
        guard o != 0 else { return (1, 0) }
        return (1 + min(0.04, abs(o) * 0.12), max(-6, min(6, o * 16)))
    }

    static func stepped(_ value: Int, up: Bool) -> Int {
        clamped(value + (up ? accessibilityStep : -accessibilityStep))
    }

    static func isAtEnd(_ value: Int) -> Bool { value == range.lowerBound || value == range.upperBound }
}

/// Changes only one chapter's place in a draft.
enum Studio2PlaceDraftEdit {
    enum Failure: Error, Equatable {
        case chapterMissing
    }

    static func chapter(_ id: String, in draft: Studio2Draft) -> Studio2Chapter? {
        draft.chapters.first(where: { $0.id == id })
    }

    static func applying(_ place: Studio2Place, chapterID: String, to draft: Studio2Draft) throws -> Studio2Draft {
        guard let index = draft.chapters.firstIndex(where: { $0.id == chapterID }) else { throw Failure.chapterMissing }
        var next = draft
        next.chapters[index].place = place
        return next
    }

    /// The other chapters that already have a place, numbered by their position in the story.
    static func others(in draft: Studio2Draft, excluding chapterID: String) -> [(number: Int, chapter: Studio2Chapter, place: Studio2Place)] {
        draft.chapters.enumerated().compactMap { index, chapter in
            guard chapter.id != chapterID, let place = chapter.place else { return nil }
            return (index + 1, chapter, place)
        }
    }

    /// A trimmed name; an empty name is allowed (the author can type one later) and saved as empty.
    static func place(name: String, address: String, at c: CLLocationCoordinate2D, radius: Int) -> Studio2Place {
        Studio2Place(name: name.trimmingCharacters(in: .whitespacesAndNewlines), address: address,
                     latitude: c.latitude, longitude: c.longitude, radius: radius)
    }
}

/// Splits a title into plain and matched runs from the completer's highlight ranges (UTF-16 `NSRange`s).
enum Studio2PlaceHighlight {
    struct Run: Equatable {
        var text: String
        var matched: Bool
    }

    static func runs(_ text: String, ranges: [NSRange]) -> [Run] {
        let ns = text as NSString
        let valid = ranges
            .filter { $0.location != NSNotFound && $0.length > 0 && $0.location + $0.length <= ns.length }
            .sorted { $0.location < $1.location }
        var out: [Run] = []
        var cursor = 0
        for r in valid where r.location >= cursor {
            if r.location > cursor { out.append(Run(text: ns.substring(with: NSRange(location: cursor, length: r.location - cursor)), matched: false)) }
            out.append(Run(text: ns.substring(with: r), matched: true))
            cursor = r.location + r.length
        }
        if cursor < ns.length { out.append(Run(text: ns.substring(from: cursor), matched: false)) }
        return out.isEmpty ? [Run(text: text, matched: false)] : out
    }
}

/// The card's name and address from a reverse lookup's fields.
enum Studio2PlaceAddress {
    static func name(areaOfInterest: String?, name: String?, thoroughfare: String?, subThoroughfare: String?) -> String {
        if let a = areaOfInterest?.trimmed, !a.isEmpty { return a }
        if let n = name?.trimmed, !n.isEmpty { return n }
        return street(thoroughfare: thoroughfare, subThoroughfare: subThoroughfare)
    }

    static func street(thoroughfare: String?, subThoroughfare: String?) -> String {
        [thoroughfare?.trimmed, subThoroughfare?.trimmed].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
    }

    static func address(thoroughfare: String?, subThoroughfare: String?, subLocality: String?, locality: String?) -> String {
        let street = street(thoroughfare: thoroughfare, subThoroughfare: subThoroughfare)
        if !street.isEmpty { return street }
        return [locality?.trimmed, subLocality?.trimmed].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// What to do when the map comes to rest.
///
/// A fly (page open, a search pick, 回到这一章的地点) records which camera centre it asked for and which place it
/// carries. When the camera settles within a few metres of that centre, the place is kept exactly: its coordinate, name
/// and address. Any other landing (a drag, a drag during the fly, a zoom that moved the point) is looked up.
enum Studio2PlaceLanding: Equatable {
    /// Metres between the camera centre we asked for and the one MapKit reports.
    static let tolerance: Double = 3

    struct Pending: Equatable {
        var requestedLatitude: Double
        var requestedLongitude: Double
        var target: Studio2Place
        /// The camera was already moved once so the target sits under the pin rather than at the map's centre.
        var corrected = false

        init(requested: CLLocationCoordinate2D, target: Studio2Place, corrected: Bool = false) {
            requestedLatitude = requested.latitude
            requestedLongitude = requested.longitude
            self.target = target
            self.corrected = corrected
        }

        var requested: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: requestedLatitude, longitude: requestedLongitude) }
        var targetCoordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: target.latitude, longitude: target.longitude) }
    }

    /// Keep the pending place as it is.
    case keep
    /// Nothing pending and the point under the pin did not really move (the keyboard, a zoom about the same point):
    /// keep the coordinate, name, address and a typed name as they are.
    case stay
    /// Keep it, but move the camera once more so the place sits under the pin.
    case correct
    /// Look up the point under the pin.
    case lookUp

    /// - Parameters:
    ///   - centre: the point the card describes now.
    ///   - centreLookedUp: the lookup for `centre` has finished (or the point came from a kept place).
    static func decide(cameraCentre: CLLocationCoordinate2D, underPin: CLLocationCoordinate2D?, pending: Pending?,
                       centre: CLLocationCoordinate2D? = nil, centreLookedUp: Bool = false) -> Studio2PlaceLanding {
        guard let pending else {
            if let underPin, let centre, centreLookedUp, !hasMoved(from: centre, to: underPin) { return .stay }
            return .lookUp
        }
        guard Studio2PlaceGeo.metres(cameraCentre, pending.requested) <= tolerance else { return .lookUp }
        guard let underPin, !pending.corrected else { return .keep }
        return Studio2PlaceGeo.metres(underPin, pending.targetCoordinate) <= tolerance ? .keep : .correct
    }

    /// The point under the pin really moved away from `centre` (more than the tolerance).
    static func hasMoved(from centre: CLLocationCoordinate2D?, to point: CLLocationCoordinate2D?) -> Bool {
        guard let centre, let point else { return true }
        return Studio2PlaceGeo.metres(centre, point) > tolerance
    }

    /// The camera centre that puts `target` under the pin, given how far the pin sits from the camera centre now.
    static func cameraCentre(for target: CLLocationCoordinate2D, cameraCentre: CLLocationCoordinate2D?, underPin: CLLocationCoordinate2D?) -> CLLocationCoordinate2D {
        guard let cameraCentre, let underPin else { return target }
        return CLLocationCoordinate2D(latitude: target.latitude + (cameraCentre.latitude - underPin.latitude),
                                      longitude: target.longitude + (cameraCentre.longitude - underPin.longitude))
    }
}

/// The card's name after a lookup: what the author typed stays until the map is moved again.
enum Studio2PlaceNaming {
    static func afterLookup(found: String?, current: String, typed: Bool) -> String {
        typed ? current : (found ?? "")
    }
}

/// 放在这里 is off while the map moves (the point under the pin is not final). A lookup still running is waited for
/// by `save()`, so the saved name always belongs to the saved point.
enum Studio2PlaceSaveGate {
    static func canSave(ready: Bool, hasCentre: Bool, mapMoving: Bool, saving: Bool) -> Bool {
        ready && hasCentre && !mapMoving && !saving
    }
}
