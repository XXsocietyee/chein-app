import CoreLocation
import Foundation
import CheinDesign
import CheinRoute
#if canImport(MapKit)
import MapKit
#endif

// ui-1 place-card (design/ui1-1222 phone A3): the one place a 地点卡 shows, how other lanes hand it over, and the
// walking route. Lanes cannot import L03RoamLive, so the hand-over is the page params of `place-card`
// (`PlaceCardPlace.Key`); inside this lane use `PlaceCardPlace` directly.

/// One place: name, coordinate, address, optional phone, opening text, photo, meeting time. Anything the server did
/// not send stays nil and its row or button is left out.
public struct PlaceCardPlace: Identifiable, Hashable, Sendable {
    /// Page params of `place-card`. Only `name`, `lat` and `lng` are required.
    public enum Key {
        public static let name = "name"
        /// Short line under the name, e.g. 集合点 · 上海徐汇.
        public static let subtitle = "sub"
        /// GCJ-02 in mainland China (as the roam data and the mini-program use), WGS-84 elsewhere.
        public static let latitude = "lat"
        public static let longitude = "lng"
        public static let address = "addr"
        public static let phone = "phone"
        /// Opening text as the server sends it (全天, 10:00–22:00 …).
        public static let opening = "open"
        /// https photo URL.
        public static let photo = "photo"
        /// Meeting time: ISO 8601, or Unix seconds / milliseconds.
        public static let meeting = "meet"
        /// Zone id of the place (e.g. Asia/Shanghai) as the server sends it for the event. The meeting time is shown
        /// in it (`CheinZone` rule 2); without one it is the phone's zone.
        public static let zone = "tz"
        /// City node id (`api/city/nodes/{id}`): only then 收藏 can show.
        public static let poi = "poi"
        /// The node's current favourite flag from the same read ("1" / "0").
        public static let favourited = "fav"
    }

    public var name: String
    public var subtitle: String?
    public var latitude: Double
    public var longitude: Double
    public var address: String?
    public var phone: String?
    public var opening: String?
    public var photo: URL?
    public var meeting: Date?
    public var poiID: Int?
    public var favourited: Bool
    /// False when a node came without its flag (`Key.favourited`, as from the search map): the card reads it, so 收藏 is
    /// never drawn over a saved place, where the server's toggle would take it out of the likes.
    public var favouritedKnown: Bool = true
    /// Roam point id (`roam` param, PlaceCardVisitors.swift): only then 谁来过 can show.
    public var roamID: Int? = nil
    /// The place's zone id from the server, nil when it sent none (`Key.zone`).
    public var zoneID: String? = nil

    /// The zone the meeting time is shown in: the place's, else by market (`CheinZone` rule 2). `phone`: the phone's
    /// zone (tests pass one).
    public func meetingZone(phone: TimeZone = CheinZone.player) -> TimeZone { CheinZone.place(zoneID, phone: phone) }

    public var id: String { "\(name)|\(latitude)|\(longitude)" }

    public init(
        name: String, subtitle: String? = nil, latitude: Double, longitude: Double, address: String? = nil,
        phone: String? = nil, opening: String? = nil, photo: URL? = nil, meeting: Date? = nil,
        poiID: Int? = nil, favourited: Bool = false
    ) {
        self.name = name
        self.subtitle = Self.clean(subtitle)
        self.latitude = latitude
        self.longitude = longitude
        self.address = Self.clean(address)
        self.phone = Self.clean(phone)
        self.opening = Self.clean(opening)
        self.photo = photo
        self.meeting = meeting
        self.poiID = poiID
        self.favourited = favourited
    }

    /// From `place-card` page params; nil without a name or a usable coordinate (never a made-up place).
    public init?(params: [String: String]) {
        guard let name = Self.clean(params[Key.name]),
              let lat = params[Key.latitude].flatMap(Double.init), let lng = params[Key.longitude].flatMap(Double.init),
              Self.usable(latitude: lat, longitude: lng) else { return nil }
        let photo = params[Key.photo].flatMap(URL.init(string:)).flatMap { $0.scheme == "https" ? $0 : nil }
        let poi = params[Key.poi].flatMap(Int.init).flatMap { $0 > 0 ? $0 : nil }
        self.init(
            name: name, subtitle: params[Key.subtitle], latitude: lat, longitude: lng, address: params[Key.address],
            phone: params[Key.phone], opening: params[Key.opening], photo: photo,
            meeting: params[Key.meeting].flatMap(Self.date), poiID: poi, favourited: params[Key.favourited] == "1"
        )
        favouritedKnown = poi == nil || params[Key.favourited] != nil
        roamID = Self.roamID(params)
        zoneID = Self.clean(params[Key.zone])
    }

    /// The params another lane passes to `CheinRoute.view("place-card", params:)`.
    public var params: [String: String] {
        var out = [Key.name: name, Key.latitude: String(latitude), Key.longitude: String(longitude)]
        out[Key.subtitle] = subtitle
        out[Key.address] = address
        out[Key.phone] = phone
        out[Key.opening] = opening
        out[Key.photo] = photo?.absoluteString
        out[Key.meeting] = meeting.map { String(Int($0.timeIntervalSince1970)) }
        out[Key.poi] = poiID.map(String.init)
        if poiID != nil, favouritedKnown { out[Key.favourited] = favourited ? "1" : "0" }
        out[Key.roam] = roamID.map(String.init)
        out[Key.zone] = zoneID
        return out
    }

    public var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }

    /// A dialable `tel:` URL, or nil when the phone text has no digits.
    var phoneURL: URL? {
        guard let phone else { return nil }
        let digits = phone.filter { $0.isNumber || $0 == "+" }
        guard digits.contains(where: \.isNumber) else { return nil }
        return URL(string: "tel:" + digits)
    }

    /// Apple Maps link for the share sheet (the place only, never the viewer's position).
    var shareURL: URL? {
        var parts = URLComponents(string: "https://maps.apple.com/")
        parts?.queryItems = [URLQueryItem(name: "ll", value: "\(latitude),\(longitude)"), URLQueryItem(name: "q", value: name)]
        return parts?.url
    }

    /// 高德地图 walking route (`dev=0`: the coordinate is already GCJ-02, as `PlatformExternalMaps` sends it).
    var amapURL: URL? {
        var parts = URLComponents()
        parts.scheme = "iosamap"
        parts.host = "path"
        parts.queryItems = [
            URLQueryItem(name: "sourceApplication", value: "Chein"),
            URLQueryItem(name: "dlat", value: String(latitude)),
            URLQueryItem(name: "dlon", value: String(longitude)),
            URLQueryItem(name: "dname", value: name),
            URLQueryItem(name: "dev", value: "0"),
            URLQueryItem(name: "t", value: "2")
        ]
        return parts.url
    }

    static func usable(latitude: Double, longitude: Double) -> Bool {
        latitude.isFinite && longitude.isFinite && latitude != 0 && longitude != 0 && abs(latitude) <= 90 && abs(longitude) <= 180
    }

    static func clean(_ text: String?) -> String? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }

    static func date(_ raw: String) -> Date? {
        if let number = Double(raw), number > 0 {
            return Date(timeIntervalSince1970: number > 100_000_000_000 ? number / 1000 : number)
        }
        let iso = ISO8601DateFormatter()
        if let date = iso.date(from: raw) { return date }
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return iso.date(from: raw)
    }
}

/// Copy (zh-Hans / en), in the lane's `CheinCopy` style.
enum PlaceCardText {
    static let title = CheinCopy(zh: "地点卡", en: "Place")
    static let route = CheinCopy(zh: "路线", en: "Route")
    static let call = CheinCopy(zh: "电话", en: "Call")
    static let save = CheinCopy(zh: "收藏", en: "Save")
    static let saved = CheinCopy(zh: "已收藏", en: "Saved")
    static let walk = CheinCopy(zh: "步行", en: "Walk")
    static let distance = CheinCopy(zh: "距离", en: "Distance")
    static let open = CheinCopy(zh: "开放", en: "Open")
    static let address = CheinCopy(zh: "地址", en: "Address")
    static let rating = CheinCopy(zh: "评分", en: "Rating")
    static let meet = CheinCopy(zh: "集合", en: "Meet")
    static let share = CheinCopy(zh: "分享", en: "Share")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let appleMaps = CheinCopy(zh: "Apple 地图", en: "Apple Maps")
    static let amap = CheinCopy(zh: "高德地图", en: "Amap")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")
    static let routeMenu = CheinCopy(zh: "步行前往", en: "Walk there")
    static let mapLabel = CheinCopy(zh: "地图", en: "Map")
    static let mapWithYou = CheinCopy(zh: "地图，显示你和地点之间的步行路线", en: "Map with the walking route from you to the place")
    static let saveFailed = CheinCopy(zh: "收藏失败", en: "Couldn't save")
    static let missing = CheinCopy(zh: "没有这个地点", en: "No place to show")
    static let working = CheinCopy(zh: "计算中", en: "Calculating")

    static func minutes(_ seconds: TimeInterval, _ lang: CheinLang) -> String {
        let m = max(1, Int((seconds / 60).rounded()))
        if m < 60 { return lang == .en ? "\(m) min" : "\(m) 分钟" }
        let h = m / 60, rest = m % 60
        if lang == .en { return rest == 0 ? "\(h) h" : "\(h) h \(rest) min" }
        return rest == 0 ? "\(h) 小时" : "\(h) 小时 \(rest) 分"
    }

    static func meters(_ meters: Double, _ lang: CheinLang) -> String {
        if meters < 1000 {
            let m = max(10, Int((meters / 10).rounded()) * 10)
            return lang == .en ? "\(m) m" : "\(m) 米"
        }
        let km = (meters / 100).rounded() / 10
        let text = km == km.rounded() ? String(Int(km)) : String(format: "%.1f", km)
        return lang == .en ? "\(text) km" : "\(text) 公里"
    }

    /// 12 月 27 日 14:00 / Dec 27, 14:00 (the design's spacing), in the zone of the place: an event time follows
    /// `CheinZone` rule 2 (the place's zone, the phone's when the server sent none), as on every other event page.
    static func meeting(_ date: Date, _ lang: CheinLang, timeZone: TimeZone = CheinZone.player) -> String {
        let f = DateFormatter()
        f.timeZone = CheinZone.fixed(timeZone)
        f.locale = Locale(identifier: lang == .en ? "en_US_POSIX" : "zh_Hans_CN")
        f.dateFormat = lang == .en ? "MMM d, HH:mm" : "M 月 d 日 HH:mm"
        return f.string(from: date)
    }
}

/// 收藏 for city nodes. The app registers the live call it already has (`api/city/nodes/{id}/favorite`, the POI
/// detail's toggle) with `CheinData.register(PlaceCardFavouriteData.self, PlaceCardFavouriteLive(...))`. Without it,
/// or for a place that is not a city node, the button is left out.
@MainActor
public protocol PlaceCardFavouriteData: AnyObject {
    /// False while signed out or when the write is not approved: the button is left out.
    var isAvailable: Bool { get }
    /// Toggles and returns the new state from the server.
    func toggle(poiID: Int) async throws -> Bool
}

@MainActor
public final class PlaceCardFavouriteLive: PlaceCardFavouriteData {
    private let available: @MainActor () -> Bool
    private let toggleCall: @MainActor (Int) async throws -> Bool

    public init(available: @escaping @MainActor () -> Bool, toggle: @escaping @MainActor (Int) async throws -> Bool) {
        self.available = available
        self.toggleCall = toggle
    }

    public var isAvailable: Bool { available() }
    public func toggle(poiID: Int) async throws -> Bool { try await toggleCall(poiID) }
}

/// The walking line and its time and distance. No location permission → nothing is asked and only the pin shows;
/// offline or a failed request → only the pin.
@MainActor
final class PlaceCardRouteModel: ObservableObject {
    enum Phase: Equatable {
        case idle
        case loading
        case pinOnly
        case route(seconds: TimeInterval, meters: Double)
    }

    @Published private(set) var phase: Phase = .idle
    #if canImport(MapKit)
    @Published private(set) var polyline: MKPolyline?
    #endif
    private var started = false

    /// Authorised now, without asking.
    static var locationAllowed: Bool {
        switch CLLocationManager().authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse: return true
        default: return false
        }
    }

    func load(to place: PlaceCardPlace) async {
        guard !started else { return }
        started = true
        guard Self.locationAllowed else { phase = .pinOnly; return }
        #if canImport(MapKit)
        phase = .loading
        let request = MKDirections.Request()
        // The current-location item lets MapKit match the device fix to the map's coordinate system.
        request.source = MKMapItem.forCurrentLocation()
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: place.coordinate))
        request.transportType = .walking
        do {
            let response = try await MKDirections(request: request).calculate()
            guard let route = response.routes.first else { phase = .pinOnly; return }
            polyline = route.polyline
            phase = .route(seconds: route.expectedTravelTime, meters: route.distance)
        } catch {
            phase = .pinOnly
        }
        #else
        phase = .pinOnly
        #endif
    }

    /// The walking line's points, start (you) first; empty without a line.
    var lineCoordinates: [CLLocationCoordinate2D] {
        #if canImport(MapKit)
        guard let polyline, polyline.pointCount > 1 else { return [] }
        var points = [CLLocationCoordinate2D](repeating: CLLocationCoordinate2D(), count: polyline.pointCount)
        polyline.getCoordinates(&points, range: NSRange(location: 0, length: polyline.pointCount))
        return points
        #else
        return []
        #endif
    }

    #if DEBUG
    /// Previews and CheinHost fixtures only. The line is set before the phase, so framing sees it.
    func fixture(_ phase: Phase, line: [CLLocationCoordinate2D] = []) {
        started = true
        #if canImport(MapKit)
        if line.count > 1 { polyline = MKPolyline(coordinates: line, count: line.count) }
        #endif
        self.phase = phase
    }
    #endif
}
