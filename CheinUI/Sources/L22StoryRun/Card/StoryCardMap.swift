import CoreGraphics
import MapKit  // 验收放行 S02：系统库，任务书 A2-S 指定用 MKMapSnapshotter
import SRCore
import SRSkins
import SRStory
import SwiftUI
#if os(iOS)
import UIKit
#endif

/// 纪念卡背面的路线图：一张静态底图，上面一条发光的线和站号圆点。照网页 `.sc__map`。
/// 底图没取到之前、取不到的时候，底是主题自己的颜色，线和站号照画。
struct StoryCardMap: View {
    let route: StoryCardRoute
    @State private var maps = StoryCardMaps.shared
    @Environment(\.storySkin) private var skin

    var body: some View {
        let accent = Color(skin.base.accent), size = StoryCardRoute.dot * 2 * route.dotScale
        ZStack {
            if let ground = maps.image(route, light: skin.base.isLight) {
                ground.resizable()
            } else {
                Color(StoryCardRoute.paper(skin.base))
            }
            Path { $0.addLines(route.path.map { CGPoint(x: $0.x, y: $0.y) }) }
                .stroke(accent, style: StrokeStyle(lineWidth: StoryCardRoute.line, lineCap: .round, lineJoin: .round))
                .shadow(color: accent, radius: StoryCardRoute.lineGlow)
            ForEach(Array(route.dots.enumerated()), id: \.offset) { index, dot in
                Circle().fill(accent)
                    .shadow(color: accent, radius: StoryCardRoute.dotGlow)
                    .overlay {
                        // 网页四套主题的站号都是白字。
                        Text(verbatim: String(route.stops[index].number))
                            .font(StoryCardFont.plain(StoryCardRoute.digits * route.dotScale, .bold))
                            .foregroundStyle(StoryPaint.light)
                            .lineLimit(1).minimumScaleFactor(0.6)
                            .offset(y: StoryCardRoute.digitsDown)
                    }
                    .frame(width: size, height: size)
                    .position(x: dot.x, y: dot.y)
            }
        }
        .frame(width: StoryCardRoute.width, height: StoryCardRoute.height)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        // 卡存成图时不等人，所以底图放在公用的地方，取到过就直接画得出来。
        .task(id: StoryCardMaps.Key(stops: route.stops, light: skin.base.isLight)) { maps.load(route, light: skin.base.isLight) }
    }
}

/// 取过的底图，只放在内存里。同一条路线、同一种明暗只取一次；没取到的，下次再打开卡时再取。
@MainActor
@Observable
final class StoryCardMaps {
    struct Key: Hashable { let stops: [StoryCardStop], light: Bool }

    static let shared = StoryCardMaps()
    private var images: [Key: Image] = [:]
    @ObservationIgnored private var asking: Set<Key> = []

    func image(_ route: StoryCardRoute, light: Bool) -> Image? { images[Key(stops: route.stops, light: light)] }

    /// 卡收起来也接着取完，不会取一半又重来。
    func load(_ route: StoryCardRoute, light: Bool) {
        let key = Key(stops: route.stops, light: light)
        guard images[key] == nil, asking.insert(key).inserted else { return }
        Task {
            let image = await Self.take(route, light: light)
            asking.remove(key)
            guard let image else { return }
            if images.count >= 4 { images.removeAll() }
            images[key] = image
        }
    }

    private static func take(_ route: StoryCardRoute, light: Bool) async -> Image? {
        let options = MKMapSnapshotter.Options(), world = MKMapSize.world, area = route.area
        options.mapRect = MKMapRect(x: area.x * world.width, y: area.y * world.height, width: area.width * world.width, height: area.height * world.height)
        options.size = CGSize(width: StoryCardRoute.width, height: StoryCardRoute.height)
        let plain = MKStandardMapConfiguration(elevationStyle: .flat)
        plain.pointOfInterestFilter = .excludingAll
        options.preferredConfiguration = plain
        #if os(iOS)
        options.traitCollection = UITraitCollection { traits in
            traits.userInterfaceStyle = light ? .light : .dark
            traits.displayScale = 3
        }
        #elseif os(macOS)
        options.appearance = NSAppearance(named: light ? .aqua : .darkAqua)
        #endif
        guard let shot = try? await MKMapSnapshotter(options: options).start(), fits(shot, route) else { return nil }
        #if os(iOS)
        return Image(uiImage: shot.image)
        #elseif os(macOS)
        return Image(nsImage: shot.image)
        #else
        return nil
        #endif
    }

    /// 系统要是没按要的范围取，线就会画错地方：对不上的底图不用。macOS 的图从下往上数，所以上下两种都认。
    private static func fits(_ shot: MKMapSnapshotter.Snapshot, _ route: StoryCardRoute) -> Bool {
        zip(route.stops, route.path).allSatisfy { stop, at in
            let p = shot.point(for: CLLocationCoordinate2D(latitude: stop.latitude, longitude: stop.longitude))
            let x = Double(p.x), y = Double(p.y)
            return abs(x - at.x) < 3 && min(abs(y - at.y), abs(StoryCardRoute.height - y - at.y)) < 3
        }
    }
}

#if DEBUG
/// 编出来的八站，形状照网页那张假城市，不是真的路线。
private enum StoryCardMapSample {
    static let shape = [(276.5, 1013.2), (399.8, 863.3), (424.8, 724.2), (584.7, 556.9), (725.7, 431.7), (837.9, 267.8), (1010.1, 265.9), (1153.2, 149.0)]
    static func route(_ spread: Double = 1) -> [StoryCardStop] {
        shape.enumerated().map { StoryCardStop(number: $0.offset + 1, latitude: 31.23 - ($0.element.1 - 580) * 1e-5 * spread, longitude: 121.47 + ($0.element.0 - 715) * 1.17e-5 * spread) }
    }
    static func back(_ look: Look, _ pal: Palette = .standard, spread: Double = 1) -> some View {
        StoryCardBack(title: "最后一件失物", side: StorySaid(text: "在墨点旁边写上「我来过」"),
                      extras: StoryCardExtras(chapters: ["最后一夜", "簿子上的名字", "对岸的灯"], route: route(spread)))
            .environment(\.storySkin, StorySkin(look, pal))
    }
}

#Preview("背面地图 · 四套", traits: .sizeThatFitsLayout) {
    HStack(spacing: 12) { ForEach([Look.stardust, .paper, .survival, .cyber], id: \.self) { StoryCardMapSample.back($0) } }
}
#Preview("背面地图 · 浅色", traits: .sizeThatFitsLayout) {
    HStack(spacing: 12) { StoryCardMapSample.back(.stardust, .white); StoryCardMapSample.back(.paper, .red); StoryCardMapSample.back(.survival, .white) }
}
#Preview("背面地图 · 站挤在一起", traits: .sizeThatFitsLayout) { StoryCardMapSample.back(.cyber, spread: 0.02) }
#endif
