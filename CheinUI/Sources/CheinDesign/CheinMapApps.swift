import Foundation
#if os(iOS)
import UIKit
#endif

/// The map apps an address opens in (`hs-addr`: 苹果地图 / 高德地图 / 腾讯地图). The address sheets have a name and an
/// address but no coordinates, so each link searches for that text. Only the place goes out, never the player's position.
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

    /// The search link for a place: its address, or its name when there is no address. Nil when both are missing.
    public func url(name: String, address: String) -> URL? {
        let name = Self.usable(name)
        let address = Self.usable(address)
        guard let query = address ?? name else { return nil }
        var parts = URLComponents()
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
        // URLComponents leaves "+" as it is, and a receiver reads it as a blank.
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return parts.url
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
    @MainActor public func open(name: String, address: String) async -> Bool {
        guard let url = self.url(name: name, address: address) else { return false }
        #if os(iOS)
        return await UIApplication.shared.open(url)
        #else
        return false
        #endif
    }
}
