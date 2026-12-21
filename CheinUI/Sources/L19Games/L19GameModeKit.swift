import CheinDesign
import CoreLocation
import Foundation
import MapKit
import SwiftUI

// Shared pieces of the native game-mode boards (城市大富翁 / 城市迷雾 / 城市定向), which replace the embedded
// proto/games HTML builds. Owner rules: MapKit only (no self-hosted tiles), a dark flat map in game, logic in WGS-84 and
// display in GCJ-02, haptics and no UI sounds, buttons (not swipes) for game actions.

/// Coordinates: game logic and the server speak WGS-84; MapKit's China map is drawn in GCJ-02, so every coordinate is
/// shifted once, here, right before it reaches the map.
enum L19Geo {
    /// 徐汇梧桐区 (湖南路 · 武康路), WGS-84: the board's centre in previews and the CheinHost fixture.
    static let wutong = CLLocationCoordinate2D(latitude: 31.2066, longitude: 121.4388)

    /// A prototype board position (`x`, `y` in % of the 402 × 874 board, fixture `mono.shops[].x/y`) as WGS-84, about
    /// 4–7 m per percent around `wutong` (the board's pins cluster like the owner's v9 board at walking zoom).
    static func board(_ x: Double, _ y: Double, around center: CLLocationCoordinate2D = wutong) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: center.latitude - (y - 50) * 0.00006, longitude: center.longitude + (x - 50) * 0.000045)
    }

    /// WGS-84 → GCJ-02 (the published national datum transform). Outside China the point is unchanged.
    static func display(_ point: CLLocationCoordinate2D) -> CLLocationCoordinate2D {
        let lat = point.latitude, lon = point.longitude
        guard lon > 72.004, lon < 137.8347, lat > 0.8293, lat < 55.8271 else { return point }
        let a = 6_378_245.0
        let ee = 0.006_693_421_622_965_943_23
        var dLat = shiftLat(lon - 105, lat - 35)
        var dLon = shiftLon(lon - 105, lat - 35)
        let radLat = lat / 180 * .pi
        var magic = sin(radLat)
        magic = 1 - ee * magic * magic
        let sqrtMagic = magic.squareRoot()
        dLat = (dLat * 180) / ((a * (1 - ee)) / (magic * sqrtMagic) * .pi)
        dLon = (dLon * 180) / (a / sqrtMagic * cos(radLat) * .pi)
        return CLLocationCoordinate2D(latitude: lat + dLat, longitude: lon + dLon)
    }

    private static func shiftLat(_ x: Double, _ y: Double) -> Double {
        var r = -100 + 2 * x + 3 * y + 0.2 * y * y + 0.1 * x * y + 0.2 * abs(x).squareRoot()
        r += (20 * sin(6 * x * .pi) + 20 * sin(2 * x * .pi)) * 2 / 3
        r += (20 * sin(y * .pi) + 40 * sin(y / 3 * .pi)) * 2 / 3
        r += (160 * sin(y / 12 * .pi) + 320 * sin(y * .pi / 30)) * 2 / 3
        return r
    }

    private static func shiftLon(_ x: Double, _ y: Double) -> Double {
        var r = 300 + x + 2 * y + 0.1 * x * x + 0.1 * x * y + 0.1 * abs(x).squareRoot()
        r += (20 * sin(6 * x * .pi) + 20 * sin(2 * x * .pi)) * 2 / 3
        r += (20 * sin(x * .pi) + 40 * sin(x / 3 * .pi)) * 2 / 3
        r += (150 * sin(x / 12 * .pi) + 300 * sin(x / 30 * .pi)) * 2 / 3
        return r
    }
}

/// The in-game map: MapKit, dark, flat (no pitch, no rotation, no 3D buildings), no points of interest — the board's
/// own pins are the only marks. Pan and zoom follow the finger.
struct L19ModeMap<Content: MapContent>: View {
    let center: CLLocationCoordinate2D
    var distance: CLLocationDistance = 1400
    let content: () -> Content

    init(center: CLLocationCoordinate2D, distance: CLLocationDistance = 1400, @MapContentBuilder content: @escaping () -> Content) {
        self.center = center
        self.distance = distance
        self.content = content
    }

    var body: some View {
        Map(
            initialPosition: .camera(MapCamera(centerCoordinate: L19Geo.display(center), distance: distance, heading: 0, pitch: 0)),
            interactionModes: [.pan, .zoom]
        ) {
            content()
        }
        .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll, showsTraffic: false))
        .environment(\.colorScheme, .dark)
        .background(L19ModeColor.board)
    }
}

/// For a map with no marks of its own (the fog veil, the passport backdrop): one invisible anchor.
enum L19ModeAnchor {
    @MapContentBuilder
    static func content(_ at: CLLocationCoordinate2D) -> some MapContent {
        Annotation("", coordinate: L19Geo.display(at), anchor: .center) {
            Color.clear.frame(width: 1, height: 1)
        }
        .annotationTitles(.hidden)
    }
}

/// A 44 pt glass circle on the map (search, locate, gear, 更多).
struct L19MapGlassButton: View {
    let system: String
    let label: CheinCopy
    var tint: Color? = nil
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(tint == nil ? CheinColor.textPrimary : Color.white)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background {
                    if let tint {
                        Circle().fill(tint)
                    } else {
                        Circle().fill(.ultraThinMaterial)
                        Circle().fill(Color.black.opacity(0.45))
                    }
                }
                .overlay(Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
        }
        .buttonStyle(L19Press())
        .accessibilityLabel(Text(label.text(lang)))
    }
}

/// Opaque graphite pop-up surface (CITY-MONOPOLY-PLAN §2.2): radius 36, thin light edge, no outline.
struct L19ModeSurface: ViewModifier {
    var radius: CGFloat = 36

    func body(content: Content) -> some View {
        content
            .background(
                LinearGradient(colors: [L19ModeColor.graphiteInner.opacity(0.9), L19ModeColor.graphite], startPoint: .top, endPoint: .bottom),
                in: RoundedRectangle(cornerRadius: radius, style: .continuous)
            )
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
    }
}

/// Two-line metric (预计到达 / 剩余时间 / 剩余距离; 用时 / 得分).
struct L19ModeMetric: View {
    let value: String
    let label: CheinCopy
    var alignment: HorizontalAlignment = .leading
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(value)
                .font(.chein(.title2, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
            Text(label.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
        }
    }
}

// MARK: - The gameplay fixture (Debug): handoff/fixtures/gameplay-fixture-1220.json

/// Reads the CheinHost gameplay fixture (`data.mono`, `data.play`) when the Debug bundle carries it. GP-A bundles the
/// file as `Resources/DebugFixtures/gameplay-fixture-1220.json`; until then (and in Release) nothing is read and the
/// boards fall back to their prototype data, which only previews and CheinHost (`CheinData.samplesAllowed`) may show.
enum L19ModeFixture {
    static let name = "gameplay-fixture-1220"

    static let data: [String: Any]? = {
        #if DEBUG
        let bundle = Bundle.main
        guard let url = bundle.url(forResource: name, withExtension: "json")
            ?? bundle.url(forResource: name, withExtension: "json", subdirectory: "DebugFixtures"),
            let raw = try? Data(contentsOf: url),
            let root = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
            let data = root["data"] as? [String: Any] else { return nil }
        return data
        #else
        return nil
        #endif
    }()

    static var mono: [String: Any]? { data?["mono"] as? [String: Any] }
}

extension Dictionary where Key == String, Value == Any {
    func modeStr(_ key: String) -> String? { self[key] as? String }
    func modeNum(_ key: String) -> Double? { (self[key] as? NSNumber)?.doubleValue }
    func modeInt(_ key: String) -> Int? { (self[key] as? NSNumber)?.intValue }
    func modeFlag(_ key: String) -> Bool { (self[key] as? NSNumber)?.boolValue ?? false }
}

/// Copy of the native game-mode boards (monopoly.js / monopoly.html wording; English from proto/i18n.js style).
enum L19ModeCopy {
    static let monoTitle = CheinCopy(zh: "城市大富翁", en: "City Monopoly")
    static let monoClosed = CheinCopy(zh: "城市大富翁暂未在这座城开放", en: "City Monopoly isn't open in this city yet")
    static let monoClosedDetail = CheinCopy(zh: "先去城市定向或自由探索看看。", en: "Try City Orienteering or Free Explore first.")
    static let monoEmpty = CheinCopy(zh: "附近 3 公里还没有棋盘店", en: "No board shops within 3 km")
    static let monoEmptyDetail = CheinCopy(zh: "换个街区，或请喜欢的店加入城瘾。", en: "Try another district, or invite a shop you like to join Chein.")
    static let pickDistrictTitle = CheinCopy(zh: "选择街区", en: "Choose a district")
    static let pickDistrict = CheinCopy(zh: "选择街区", en: "Choose a district")
    static let settings = CheinCopy(zh: "设置", en: "Settings")
    static let shopList = CheinCopy(zh: "用列表查看地图上的店", en: "Shops on the map as a list")
    static let locate = CheinCopy(zh: "回到我的位置", en: "Back to my location")
    static let located = CheinCopy(zh: "已回到你的位置", en: "Centred on you")
    static let photoSaved = CheinCopy(zh: "已保存照片 · 走到店 40 m 内才能打卡", en: "Photo saved · check in within 40 m of a shop")
    static let refreshed = CheinCopy(zh: "到店 30 秒 · 风化已刷新", en: "30 s at the shop · weathering refreshed")
    static let navHint = CheinCopy(zh: "沿湖南路走到店门口", en: "Follow Hunan Rd to the shop door")
}
