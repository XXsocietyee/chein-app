#if DEBUG
import SwiftUI

/// 圣诞寻树 previews (`--design-fixture xmas-…`) until the 31 server topics exist. Synthetic city, made-up tree names
/// and coordinates, image URLs that point at a placeholder OSS path (no bundled photos, no story text — the repo is
/// public). `xmas-cities`, `xmas-route` (route picker), `xmas-route-picked`, `xmas-finale`, `xmas-card`,
/// `xmas-done`, `xmas-gate` (knitted chapter opener), `xmas-reading` (knit + calm snow), `xmas-pop` (the 圣诞 pop-up).
enum XmasHuntFixtures {
    static let imageBase = "https://chengyin-oss.oss-cn-shanghai.aliyuncs.com/upload/xfer-20261207/xmas/placeholder/"

    static var city: XmasCity {
        func tree(_ n: Int, _ lat: Double, _ lng: Double, kind: String, free: Bool = true) -> XmasTree {
            XmasTree(id: "demo-\(n)", name: "示例树 \(n) · 示例地点", lat: lat, lng: lng, kind: kind, free: free,
                     fee: free ? nil : "¥30", image: imageBase + "tree-\(n).jpg", address: "示例路 \(n) 号",
                     en: XmasLocalizedText(name: "Sample tree \(n) · Sample place", address: "\(n) Sample Road"))
        }
        let trees = [
            tree(1, 31.2290, 121.4560, kind: "mall"), tree(2, 31.2312, 121.4572, kind: "street"),
            tree(3, 31.2325, 121.4531, kind: "hotel"), tree(4, 31.2302, 121.4480, kind: "shop", free: false),
            tree(5, 31.2216, 121.4420, kind: "landmark"), tree(6, 31.2190, 121.4395, kind: "market"),
            tree(7, 31.2338, 121.4625, kind: "street"), tree(8, 31.2372, 121.4688, kind: "mall"),
        ]
        let routes = [
            XmasRoute(id: "demo-a", name: "示例路线 · 大树一条线", km: 4.0, mins: 99,
                      start: .init(name: "示例起点", lat: 31.2283, lng: 121.4555, how: "地铁示例站 2 号口",
                                   en: XmasLocalizedText(name: "Sample start", how: "Sample Station, Exit 2")),
                      stops: ["demo-1", "demo-2", "demo-3", "demo-4", "demo-5"], path: nil, topicId: 9_990_001,
                      en: XmasLocalizedText(name: "Sample route · A line of big trees")),
            XmasRoute(id: "demo-b", name: "示例路线 · 江边慢慢走", km: 2.6, mins: 70,
                      start: .init(name: "示例广场", lat: 31.2300, lng: 121.4600, how: nil,
                                   en: XmasLocalizedText(name: "Sample Square")),
                      stops: ["demo-7", "demo-8"], path: nil, topicId: nil,
                      en: XmasLocalizedText(name: "Sample route · A slow riverside walk")),
            XmasRoute(id: "demo-c", name: "示例路线 · 市集小店", km: 3.1, mins: 85,
                      start: .init(name: "示例市集", lat: 31.2260, lng: 121.4470, how: nil,
                                   en: XmasLocalizedText(name: "Sample Market")),
                      stops: ["demo-5", "demo-6", "demo-4"], path: nil, topicId: 9_990_003,
                      en: XmasLocalizedText(name: "Sample route · Market stalls")),
        ]
        return XmasCity(id: "demo", name: "示例城", blurb: "梧桐小马路到江边，大树小店一路收集", bestTime: "16:00 出发，蓝调时刻亮灯",
                        trees: trees, routes: routes,
                        en: XmasLocalizedText(name: "Sample City", blurb: "From plane-tree lanes to the river, collecting big trees and little shops",
                                              bestTime: "Set off at 4 PM; the lights come on at blue hour"))
    }

    /// The fixture's language (the app's chosen one), for the card and finale that store plain text.
    static var locale: Locale { AppLanguageRuntime.active?.locale ?? .current }
    static var shownCity: XmasCity { city.localized(for: locale) }
    static var ending: String { LocaleDisplay.isChinese(locale) ? "示例结局" : "Sample ending" }
    static var badges: [String] {
        LocaleDisplay.isChinese(locale) ? ["点灯人", "暖手", "守夜"] : ["Lamplighter", "Warm hands", "Night watch"]
    }

    static var tiles: [XmasCardTile] {
        let city = shownCity
        return city.trees(of: city.routes[0]).enumerated().map { index, tree in
            XmasCardTile(treeID: tree.id, name: tree.shortName, imageURL: tree.image, own: index.isMultiple(of: 2),
                         badge: index < 3 ? badges[index] : nil, earned: index < 2)
        }
    }

    static var card: XmasCardRecord {
        XmasCardRecord(serial: XmasCardSerial(number: "No.42817", code: "K7QD-3MZP"), city: shownCity.name,
                       route: shownCity.routes[0].name, date: "2026.12.24", ending: ending, tiles: tiles,
                       prize: XmasPrize.standard(locale: locale).title)
    }

    static var store: XmasCardStore {
        let defaults = UserDefaults(suiteName: "xmas-fixture") ?? .standard
        let store = XmasCardStore(account: "fixture", defaults: defaults)
        if store.all().isEmpty { store.add(card) }
        return store
    }

    @MainActor static func make(_ name: String) -> AnyView {
        let look = CYThemeLook(style: .stardust, palette: .xmas)
        switch name {
        case "xmas-cities":
            return AnyView(NavigationStack {
                XmasCityListView(catalog: XmasHuntCatalog(cities: [city]), cardCount: 1, onMyCards: {}) { _ in }
            })
        case "xmas-route", "xmas-route-picked":
            return AnyView(NavigationStack {
                PlayXmasRoutePicker(city: city, topicDestination: { id in AnyView(Text(verbatim: "topic \(id)")) })
            })
        case "xmas-finale":
            return AnyView(XmasFinaleFlow(tiles: tiles, cityName: shownCity.name, routeName: shownCity.routes[0].name, ending: ending,
                                          store: store, onAnotherRoute: {}, onHome: {}))
        case "xmas-card":
            return AnyView(ZStack { CYKnitTexture(yoke: true).ignoresSafeArea(); XmasCardView(record: card) {} }.cyThemePlay(look))
        case "xmas-done":
            return AnyView(ZStack {
                CYKnitTexture().ignoresSafeArea()
                XmasDoneSheet(cardCount: 3, ending: ending, onMyCards: {}, onAnotherRoute: {}, onHome: {})
            }.cyThemePlay(look))
        case "xmas-gate":
            return AnyView(CYChapterGate(number: 2, total: 5, title: "第二节", subtitle: "示例副标题。", autoAdvanceAfter: nil,
                                         onContinue: {}, look: look).cyThemePlay(look))
        case "xmas-reading":
            return AnyView(ZStack {
                CYStoryAtmosphereBackground(look: look, scene: .awake).ignoresSafeArea()
                VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    Text(verbatim: "第一节").cyText(.pageTitle).cyLookTitle()
                    Text(verbatim: "示例段落：这里只放一句占位文字，用来检查毛衣底纹上的字是否清楚。").cyText(.body)
                    Text(verbatim: "第二句占位文字。").cyText(.body).foregroundStyle(look.colors.mute.swiftUIColor)
                }
                .padding(CYDS.Space.pageX)
            }.cyThemePlay(look))
        case "xmas-pop":
            return AnyView(ZStack {
                CYStoryAtmosphereBackground(look: look, scene: .awake).ignoresSafeArea()
                Color.clear.cyCardSheet(isPresented: .constant(true)) {
                    CYFloatingCard("xmasHunt.title") {
                        Text(verbatim: "示例弹层内容。").cyText(.body).padding(.horizontal, CYDS.Space.pageX)
                    } footer: {
                        Button {} label: { Text("xmasHunt.route.choose") }.buttonStyle(.cy(.primary))
                    }
                }
            }.cyThemePlay(look))
        default:
            return AnyView(Text(verbatim: "Unknown fixture \(name)"))
        }
    }
}

/// Every look × palette as a reading page and a pop-up (`--design-fixture look-<style>-<palette>`, e.g. `look-paper-blue`).
enum LookPaletteFixtures {
    @MainActor static func make(_ name: String) -> AnyView {
        let parts = name.split(separator: "-").map(String.init)
        guard parts.count == 3, let style = CYThemeLook.Style(rawValue: parts[1].uppercased()) else {
            return AnyView(Text(verbatim: "Unknown fixture \(name)"))
        }
        let palette = CYThemeLook.Palette(rawValue: parts[2] == "black" ? "DEFAULT" : parts[2].uppercased()) ?? .black
        let look = CYThemeLook(style: style, palette: palette)
        return AnyView(ZStack {
            CYStoryAtmosphereBackground(look: look, scene: .awake).ignoresSafeArea()
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                HStack(spacing: 0) { Text(look.styleTitleKey); Text(verbatim: " · "); Text(look.paletteTitleKey) }
                    .cyText(.caption).foregroundStyle(look.colors.mute.swiftUIColor)
                Text(verbatim: "第一章").cyText(.pageTitle).cyLookTitle()
                Text(verbatim: "示例段落：检查纸、天气与时段下的正文是否清楚。").cyText(.body)
                Spacer()
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Text(verbatim: "弹层示例").cyText(.sectionTitle).cyLookTitle()
                    Text(verbatim: "弹层不描边，表面随外观变化。").cyText(.body)
                    Button {} label: { Text(verbatim: "继续") }.buttonStyle(.cy(.primary))
                }
                .padding(CYDS.Space.x5)
                .cyPopSurface(.modal)
            }
            .padding(CYDS.Space.pageX)
        }.cyThemePlay(look))
    }
}
#endif
