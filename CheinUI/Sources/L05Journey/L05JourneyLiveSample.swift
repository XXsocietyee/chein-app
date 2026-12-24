#if DEBUG
import Foundation
import CheinRoute

/// `<page>@live` picture states (PAGE-STANDARD "Pictures for 27"): the REAL live view of journey-report, journey-xmas,
/// p3-badge-wall, p3-stamp-album and p3-object-cards, fed by scripted answers that arrive late (a loading frame first),
/// in CheinHost and previews only. No real player, address or place of a player: public places and generic names.
/// The app never shows it (DEBUG only; `L05JourneyFlow` installs it only for the state `live`).
@MainActor enum L05LiveSample {
    static let pages: Set<String> = ["journey-report", "journey-xmas", "p3-badge-wall", "p3-stamp-album", "p3-object-cards"]

    /// For `state == "live"` on one of `pages`: registers the scripted providers and answers the state the page
    /// opens in (`normal`), else returns `state` unchanged.
    static func start(pageID: String, state: String) -> String {
        guard state == "live", pages.contains(pageID) else { return state }
        CheinData.register(L05JourneyData.self, L05JourneyLiveSampleData())
        CheinData.register(JourneyReportData.self, JourneyReportLiveSampleData())
        return "normal"
    }

    /// The link params a live report arrives with.
    static let reportParams: [String: String] = ["activityId": "9", "runId": "55"]

    /// Scripted answers come after a short wait, as a server's would.
    static func late() async {
        try? await Task.sleep(nanoseconds: 700_000_000)
    }
}

@MainActor private final class L05JourneyLiveSampleData: L05JourneyData {
    private var objects: [L05JourneyObjectLive] = [
        L05JourneyObjectLive(id: "o1", title: "旧书摊的诗集", category: "books", place: "福州路", picture: "", generating: false),
        L05JourneyObjectLive(id: "o2", title: "生煎", category: "food", place: "黄河路", picture: "", generating: false),
        L05JourneyObjectLive(id: "o3", title: "帆布包", category: "bags", place: "武康路", picture: "", generating: true),
        L05JourneyObjectLive(id: "o4", title: "铁皮青蛙", category: "toys", place: "城隍庙", picture: "", generating: false)
    ]

    let l05IsSignedIn = true
    let l05StampCameraEnabled = true

    func l05Promo() async -> CheinLoad<L05JourneyPromoLive> {
        await L05LiveSample.late()
        return .empty
    }

    func l05Xmas() async -> CheinLoad<L05JourneyXmasLive> {
        await L05LiveSample.late()
        return .loaded(L05JourneyXmasLive(cities: L05Xmas.cities.enumerated().map { index, city in
            L05JourneyXmasCity(id: city.id, trees: city.trees.count, routes: city.routes.count, lit: index == 1 ? 1 : 0)
        }))
    }

    func l05Badges() async -> CheinLoad<L05JourneyBadgeWallLive> {
        await L05LiveSample.late()
        func badge(_ id: String, _ family: L05JourneyBadgeLive.Family, _ name: String, _ en: String, track: Int = 0,
                   statement: String = "", condition: String = "", obtained: String? = nil, locked: Bool = false) -> L05JourneyBadgeLive {
            L05JourneyBadgeLive(id: id, code: id, family: family, name: name, nameEn: en, track: track, statement: statement,
                                condition: condition, obtained: obtained, locked: locked, image: "")
        }
        return .loaded(L05JourneyBadgeWallLive(badges: [
            badge("explorer", .identity, "城市探索者", "City explorer", track: 0, statement: "走完第一条路线", obtained: "2026-11-02"),
            badge("bund", .city, "外滩源", "Rockbund", obtained: "2026-12-10"),
            badge("night", .achievement, "夜行者", "Night walker", obtained: "2026-12-18"),
            badge("creator", .identity, "路线创作者", "Route maker", track: 1, condition: "发布一条路线", locked: true)
        ], partial: false))
    }

    func l05Stamps(page: Int, pageSize: Int) async -> CheinLoad<L05JourneyStampPageLive> {
        await L05LiveSample.late()
        guard page <= 1 else { return .loaded(L05JourneyStampPageLive(stamps: [], hasMore: false)) }
        let pictures = ["fe-night.jpg", "shanghai-slice.jpg", "flavor-tour.jpg", "city-camera.jpg"]
        let captions = ["外滩夜色", "梧桐区", "弄堂早点", "苏州河"]
        let dates = ["12.18", "12.10", "11.28", "11.02"]
        return .loaded(L05JourneyStampPageLive(stamps: pictures.indices.map { index in
            L05JourneyStampLive(id: "s\(index + 1)", picture: pictures[index], caption: captions[index], date: dates[index])
        }, hasMore: false))
    }

    func l05Objects(category: String) async -> CheinLoad<L05JourneyObjectsLive> {
        await L05LiveSample.late()
        let picked = category == "all" || category.isEmpty ? objects : objects.filter { $0.category == category }
        return picked.isEmpty ? .empty : .loaded(L05JourneyObjectsLive(objects: picked))
    }

    func l05RenameObject(id: String, title: String) async -> L05JourneyRenameResult {
        await L05LiveSample.late()
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = objects.firstIndex(where: { $0.id == id }) else { return .failed(message: nil) }
        objects[index].title = trimmed
        return .renamed(title: trimmed)
    }

    func l05SaveStamp(jpeg: Data, caption: String) async -> L05JourneyStampSaveResult {
        await L05LiveSample.late()
        return .saved(id: 7001)
    }
}

@MainActor private final class JourneyReportLiveSampleData: JourneyReportData {
    let journeyReportAccount: String? = "sample"

    func journeyReport(_ ask: JourneyReportAsk) async -> CheinLoad<JourneyReportLive> {
        await L05LiveSample.late()
        let names = ["外滩源", "圆明园路", "乍浦路桥", "北苏州路"]
        let scores = [150, 120, 160, 145]
        return .loaded(JourneyReportLive(
            account: "sample", legacy: false, result: .cleared, finished: true, inProgress: false,
            dateText: "12月18日", nodesText: "4/4", elapsedText: "1:14", score: 575, rank: 2,
            penaltyText: "-20", backpackItems: 3, runID: ask.runID, activityID: ask.activityID, topicID: ask.topicID,
            nodes: names.indices.map { JourneyReportLiveNode(id: "\($0 + 1)", name: names[$0], assist: nil, score: scores[$0], photoURL: nil) },
            shareURL: nil
        ))
    }

    func journeyReportMemory(_ ask: JourneyReportAsk, runID: String?) async -> CheinLoad<JourneyReportLiveMemory> {
        await L05LiveSample.late()
        return .empty
    }

    func journeyReportPlay(_ ask: JourneyReportAsk, runID: String?) async -> CheinLoad<JourneyReportLivePlay> {
        await L05LiveSample.late()
        // Public places along the Bund (no player's own location).
        let stops = [
            JourneyReportLiveStop(nodeID: 1, name: "外滩源", latitude: 31.2433, longitude: 121.4880),
            JourneyReportLiveStop(nodeID: 2, name: "圆明园路", latitude: 31.2421, longitude: 121.4879),
            JourneyReportLiveStop(nodeID: 3, name: "乍浦路桥", latitude: 31.2449, longitude: 121.4905),
            JourneyReportLiveStop(nodeID: 4, name: "北苏州路", latitude: 31.2456, longitude: 121.4870)
        ]
        let choices = [
            JourneyReportLiveChoice(fromNodeID: 1, toNodeID: 2, at: "2026-12-18 19:02:10"),
            JourneyReportLiveChoice(fromNodeID: 2, toNodeID: 3, at: "2026-12-18 19:31:40")
        ]
        return .loaded(JourneyReportLivePlay(topicName: "外滩夜行", stops: stops, choices: choices))
    }

    func journeyReportNearby(_ ask: JourneyReportAsk, report: JourneyReportLive, play: JourneyReportLivePlay?) async -> JourneyReportLiveNearby? {
        await L05LiveSample.late()
        return JourneyReportLiveNearby(activityID: 12, title: "苏州河晨跑", coverURL: nil, distanceMeters: 640)
    }
}
#endif
