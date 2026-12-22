import Foundation

/// QA-313: where the search map (`pages/searchmap/index`) opens. MP pages/searchmap/index.js starts on a fixed centre
/// (上海, data.latitude / longitude) and reads GPS only when the player taps 定位. Here the map opens on the city chosen
/// on 首页 (`homeIndex.manualCity`, the key the CheinUI home and `SessionHomeFeedView` write), then the 漫游 area,
/// then 上海, so the player never types coordinates: they move the map and tap 搜索这一带. No device location is read.
/// The centres are the existing city-hall table (`HomeCityCentre`); a public city centre is the only point sent.
enum SearchMapStartArea {
    static let homeCityKey = "homeIndex.manualCity"
    /// MP searchmap's default centre city.
    static let fallbackCity = "上海"

    static func resolve(homeCity: String?, roamArea: RoamSearchArea?) -> RoamSearchArea? {
        if let city = homeCity?.trimmingCharacters(in: .whitespacesAndNewlines), !city.isEmpty,
           let centre = HomeCityCentre.coordinate(for: city) {
            return RoamSearchArea(coordinate: centre, label: city)
        }
        if let roamArea { return roamArea }
        return HomeCityCentre.coordinate(for: fallbackCity).map { RoamSearchArea(coordinate: $0, label: fallbackCity) }
    }

    static func storedHomeCity(_ defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: homeCityKey)
    }
}
