#if DEBUG
import SwiftUI

@MainActor final class TicketWalletFixtureReader: TicketWalletReading {
    enum Scenario: String { case content, empty, partial, partialEmpty, failure, unauthorized, unconfigured, unavailable, guest, refreshed, sessionChange, carousel, pair }
    let scenario: Scenario
    private(set) var scope = UUID()
    private(set) var isAuthenticated: Bool
    var isConfigured: Bool { scenario != .unconfigured }
    var isOfflineExample: Bool { true }
    private var detailReads = 0
    init(scenario: Scenario = .content) { self.scenario = scenario; isAuthenticated = scenario != .guest }
    func signOut() { isAuthenticated = false; scope = UUID() }
    /// 20:25 sweep: fixture ticket names follow the launch language. 13:03 sweep: the English names were still
    /// "Sample … ticket" placeholders, so both languages now read as real tickets (Core keeps its synthetic names for its tests).
    private static let ticketNames: [(String, String, String)] = [
        ("Sample exploration ticket", "West Lake Night Walk", "西湖夜游探索票"),
        ("Sample activity ticket", "Riverside Night Ride", "滨江夜骑活动票"),
        ("Sample expired ticket", "Old Town Tea Trail", "老城茶街线"),
        ("Sample unknown ticket", "Canal Lantern Walk", "运河灯影漫步"),
        ("Sample unpaid ticket", "Lingyin Temple Morning Hike", "灵隐晨徒步")
    ]
    /// 11-29 02:15 sweep: the West Lake ticket read "Apr 20, 2030". Fixture dates sit near the fixture "today"
    /// (late Nov 2026): the route ticket was used yesterday, the session starts next week.
    private static let fixtureDay = "2026-11-28"
    private static let fixtureSessionStart = "2026-12-05 19:30:00"
    private static func localized(_ json: String) -> String {
        let zh = Locale.preferredLanguages.first?.hasPrefix("zh") == true
        var out = json
        for (source, en, zhName) in ticketNames {
            let name: String = zh ? zhName : en
            out = out.replacingOccurrences(of: "\"name\":\"\(source)\"", with: "\"name\":\"\(name)\"")
        }
        return out.replacingOccurrences(of: "2030-04-20", with: Self.fixtureDay)
    }
    /// mp-mine r3: the session ticket carries a start time and place, so the sweep shows the MP P-27 card line
    /// (「12月5日 19:30 · 西湖文化广场」) instead of a bare 场次.
    private static func withSession(_ json: String) -> String {
        let zh = Locale.preferredLanguages.first?.hasPrefix("zh") == true
        let place = zh ? "西湖文化广场" : "West Lake Culture Square"
        return json.replacingOccurrences(of: "\"productType\":1}", with: "\"productType\":1,\"startDate\":\"\(fixtureSessionStart)\",\"addressName\":\"\(place)\"}")
    }
    /// cloud-1205 wallet-springs: extra usable 城市定向 tickets so the peek carousel shows neighbours, edge strips and
    /// the counter (`e4-tickets-carousel`: five tickets, wraps; `e4-tickets-pair`: two, one-sided peek). Clones of 901.
    private static let carouselNames: [(String, String)] = [
        ("Grand Canal Lantern Route", "大运河灯影线"),
        ("Hefang Street Night Market", "河坊街夜市线"),
        ("Xixi Wetland Dawn Trail", "西溪湿地晨径"),
        ("Baidi Causeway Story Walk", "白堤故事漫步")
    ]
    private static func carouselRouteJSON(extra: Int) -> String {
        let zh = Locale.preferredLanguages.first?.hasPrefix("zh") == true
        let rows = carouselNames.prefix(extra).enumerated().map { offset, names in
            let id = 911 + offset
            let name = zh ? names.1 : names.0
            return "{\"id\":\(id),\"ownerType\":1,\"ownerId\":\(111 + offset),\"registrationStatus\":2,\"verificationStatus\":1,\"registrationNo\":\"EXAMPLE-ROUTE-\(id)\",\"participateDate\":\"\(fixtureDay)\",\"cmsTopic\":{\"name\":\"\(name)\",\"productType\":2}}"
        }
        return "{\"code\":200,\"data\":[" + rows.joined(separator: ",") + "]}"
    }
    private func check() throws {
        guard isAuthenticated else { throw APIError.unauthorized }
        switch scenario {
        case .failure: throw APIError.httpStatus(503)
        case .unauthorized: throw APIError.unauthorized
        case .unconfigured: throw APIError.notConfigured
        default: break
        }
    }
    func ticketWallet() async throws -> TicketWalletSnapshot {
        try check()
        if scenario == .empty { return TicketWalletSnapshot(tickets: []) }
        if scenario == .partialEmpty { return TicketWalletSnapshot(tickets: [], partialFailure: .init(lane: .activity, issue: .network)) }
        struct Envelope: Decodable { let data: [TicketWalletTicket] }
        let routes = try JSONDecoder().decode(Envelope.self, from: Data(Self.localized(TicketWalletSyntheticFixtures.routeListJSON).utf8)).data
        if scenario == .partial { return TicketWalletSnapshot(tickets: routes, partialFailure: .init(lane: .activity, issue: .failure)) }
        if scenario == .carousel || scenario == .pair {
            let extra = try JSONDecoder().decode(Envelope.self, from: Data(Self.carouselRouteJSON(extra: scenario == .carousel ? 4 : 1).utf8)).data
            let activities = try JSONDecoder().decode(Envelope.self, from: Data(Self.withSession(Self.localized(TicketWalletSyntheticFixtures.activityListJSON)).utf8)).data
            return TicketWalletSnapshot(tickets: routes + extra + activities)
        }
        let activities = try JSONDecoder().decode(Envelope.self, from: Data(Self.withSession(Self.localized(TicketWalletSyntheticFixtures.activityListJSON)).utf8)).data
        return TicketWalletSnapshot(tickets: routes + activities)
    }
    func ticketDetail(id: Int) async throws -> TicketWalletTicket {
        try check()
        if scenario == .unavailable { throw TicketWalletReadFailure.unavailable }
        detailReads += 1
        if scenario == .refreshed, detailReads > 1 {
            return try JSONDecoder().decode(TicketWalletTicket.self, from: Data("{\"id\":\(id),\"registrationStatus\":3,\"verificationStatus\":0,\"cmsTopic\":{\"name\":\"Sample canceled after refresh\"}}".utf8))
        }
        let json = Self.localized(TicketWalletSyntheticFixtures.detailJSON).replacingOccurrences(of: "\"id\":901", with: "\"id\":\(id)")
        return try JSONDecoder().decode(TicketWalletTicket.self, from: Data(json.utf8))
    }
}

@MainActor struct TicketWalletFixtureHostView: View {
    /// TicketWalletView and its detail read `@EnvironmentObject AppSession`; without one the fixture quit at launch (18:15 sweep, e4-tickets).
    @StateObject private var session = AppSession()
    @State private var reader: TicketWalletFixtureReader
    @State private var revision = 0
    /// mp-mine r3 (Next round 3): design fixtures e4-tickets-empty / -error / -guest pass their state here so the
    /// sweep shows the MP 还没有票 / 票夹没能打开 / 登录后查看票夹 shells. Nil keeps the UI-test launch argument.
    private let showsStateActions: Bool
    init(scenario: TicketWalletFixtureReader.Scenario? = nil) {
        let args = ProcessInfo.processInfo.arguments
        let index = args.firstIndex(of: "--uitesting-ticket-wallet-scenario")
        let raw = index.flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil }
        let resolved = scenario ?? raw.flatMap(TicketWalletFixtureReader.Scenario.init(rawValue:)) ?? .content
        _reader = State(initialValue: TicketWalletFixtureReader(scenario: resolved))
        showsStateActions = scenario != nil
    }
    var body: some View {
        VStack(spacing: 0) {
            if reader.scenario == .sessionChange {
                Button("ticketWallet.fixture.signOut") { reader.signOut(); revision += 1 }
                    .accessibilityIdentifier("ticketWallet.fixture.signOut")
            }
            if reader.scenario == .unavailable || reader.scenario == .refreshed {
                NavigationStack { TicketWalletDetailView(id: 901, reader: reader) }
            } else if showsStateActions {
                TicketWalletView(reader: reader, onSignIn: {}, onExplore: {})
            } else { TicketWalletView(reader: reader) }
        }
        .id(revision)
        .environmentObject(session)
    }
}
#endif
