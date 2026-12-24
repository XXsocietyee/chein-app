import Foundation
#if os(iOS)
import UIKit
#endif

/// Where a place is, as the server stores it: GCJ-02 in mainland China, the system all three map apps draw there. Nil for
/// a missing, impossible or 0/0 point, so the link searches for the text.
public struct CheinMapPoint: Equatable, Sendable {
    public let latitude: Double
    public let longitude: Double

    public init?(latitude: Double?, longitude: Double?) {
        guard let latitude, let longitude, latitude.isFinite, longitude.isFinite,
              abs(latitude) <= 90, abs(longitude) <= 180, latitude != 0 || longitude != 0 else { return nil }
        self.latitude = latitude
        self.longitude = longitude
    }
}

/// The map apps an address opens in (`hs-addr`: 苹果地图 / 高德地图 / 腾讯地图). With a point the link opens that point;
/// without one it searches for the address text. Only the place goes out, never the player's position.
public enum CheinMapApp: String, CaseIterable, Sendable {
    case apple, amap, tencent

    public var title: CheinCopy {
        switch self {
        case .apple: return CheinCopy(zh: "苹果地图", en: "Apple Maps")
        case .amap: return CheinCopy(zh: "高德地图", en: "Amap")
        case .tencent: return CheinCopy(zh: "腾讯地图", en: "Tencent Maps")
        }
    }

    /// Said only when the system refused to open the app; an opened app needs no message.
    public var failure: CheinCopy {
        CheinCopy(zh: "无法打开" + title.zh, en: "Couldn't open " + title.en)
    }

    /// The scheme `canOpenURL` asks for (Info.plist `LSApplicationQueriesSchemes`); Apple Maps needs no question.
    public var queryScheme: String? {
        switch self {
        case .apple: return nil
        case .amap: return "iosamap"
        case .tencent: return "qqmap"
        }
    }

    /// The text without blanks around it; nil for an empty one and for the "—" that stands for no address.
    public static func usable(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || trimmed == "—" ? nil : trimmed
    }

    /// The link for a place: its point under its name, else a search for its address, or for its name when there is no
    /// address. Nil when name and address are both missing.
    public func url(name: String, address: String, point: CheinMapPoint? = nil) -> URL? {
        let name = Self.usable(name)
        let address = Self.usable(address)
        guard let query = address ?? name else { return nil }
        var parts = URLComponents()
        if let point {
            pin(point, title: name ?? query, address: address ?? query, in: &parts)
        } else {
            search(query, in: &parts)
        }
        // URLComponents leaves "+" as it is, and a receiver reads it as a blank.
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return parts.url
    }

    private func pin(_ point: CheinMapPoint, title: String, address: String, in parts: inout URLComponents) {
        let latitude = String(point.latitude)
        let longitude = String(point.longitude)
        switch self {
        case .apple:
            parts.scheme = "https"
            parts.host = "maps.apple.com"
            parts.path = "/"
            parts.queryItems = [
                URLQueryItem(name: "ll", value: latitude + "," + longitude),
                URLQueryItem(name: "q", value: title)
            ]
        case .amap:
            parts.scheme = "iosamap"
            parts.host = "viewMap"
            parts.queryItems = [
                URLQueryItem(name: "sourceApplication", value: "Chein"),
                URLQueryItem(name: "poiname", value: title),
                URLQueryItem(name: "lat", value: latitude),
                URLQueryItem(name: "lon", value: longitude),
                URLQueryItem(name: "dev", value: "0") // 0: already GCJ-02, not to be shifted again
            ]
        case .tencent:
            // `marker` is one value of key:value pairs split by ";", and "|" starts a second marker.
            let plain = { (text: String) in
                text.components(separatedBy: CharacterSet(charactersIn: ";|")).joined(separator: " ")
            }
            let marker = ["coord:" + latitude + "," + longitude, "title:" + plain(title), "addr:" + plain(address)]
            parts.scheme = "qqmap"
            parts.host = "map"
            parts.path = "/marker"
            parts.queryItems = [
                URLQueryItem(name: "marker", value: marker.joined(separator: ";")),
                URLQueryItem(name: "referer", value: "Chein")
            ]
        }
    }

    private func search(_ query: String, in parts: inout URLComponents) {
        switch self {
        case .apple:
            parts.scheme = "https"
            parts.host = "maps.apple.com"
            parts.path = "/"
            parts.queryItems = [URLQueryItem(name: "q", value: query)]
        case .amap:
            parts.scheme = "iosamap"
            parts.host = "poi"
            parts.queryItems = [
                URLQueryItem(name: "sourceApplication", value: "Chein"),
                URLQueryItem(name: "name", value: query),
                URLQueryItem(name: "dev", value: "0")
            ]
        case .tencent:
            parts.scheme = "qqmap"
            parts.host = "map"
            parts.path = "/search"
            parts.queryItems = [
                URLQueryItem(name: "keyword", value: query),
                URLQueryItem(name: "referer", value: "Chein")
            ]
        }
    }

    /// Apple Maps always, the other apps only when installed. Ask once when the sheet appears, never while drawing.
    @MainActor public static func installed() -> [CheinMapApp] {
        allCases.filter { app in
            guard let scheme = app.queryScheme else { return true }
            #if os(iOS)
            guard let probe = URL(string: scheme + "://") else { return false }
            return UIApplication.shared.canOpenURL(probe)
            #else
            return false
            #endif
        }
    }

    /// True only after the system has opened the app.
    @MainActor public func open(name: String, address: String, point: CheinMapPoint? = nil) async -> Bool {
        guard let url = self.url(name: name, address: address, point: point) else { return false }
        #if os(iOS)
        return await UIApplication.shared.open(url)
        #else
        return false
        #endif
    }
}
