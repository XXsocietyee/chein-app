#if DEBUG
import SwiftUI
import Observation

@MainActor @Observable final class ProfileSelfMedalsFixturePublicReader: SocialAccountReading, SquareReading {
    var identity = SocialAccountIdentity(accountID:81,epoch:1,role:"player")
    var presentationRevision: UInt64 = 1
    var scope = UUID()
    var isConfigured = true
    var isOfflineExample = true
    var isSignedIn: Bool { identity.accountID != nil }
    func publicProfile(memberID:Int) async throws -> SocialPublicProfile {
        try JSONDecoder().decode(SocialPublicProfile.self,from:Data("{\"id\":\(memberID),\"nickname\":\"\(iaFixtureText("Lin Yu", "林雨"))\"}".utf8))
    }
    func informationList() async throws -> [SocialInformation] { [] }
    func information(id:Int) async throws -> SocialInformation { throw APIError.notConfigured }
    func invitationHistory(page:Int) async throws -> SocialInviteHistory { throw APIError.notConfigured }
    func squareFeed(query:SquareQuery,cursor:SquareCursor?) async throws -> SquareFeedPage { .init(items:[],hasMore:false) }
    func squareDetail(id:Int) async throws -> SquarePost { throw APIError.notConfigured }
    func squareComments(postID:Int,pageNumber:Int) async throws -> SquareCommentPage { .init(items:[],pageNumber:pageNumber) }
}
@MainActor @Observable final class ProfileSelfMedalsFixtureReader: ProfileReading {
    var identity: ProfileReadIdentity? = .init(accountID:81,epoch:1)
    var isConfigured = true
    var reads = 0
    var scenario: String
    init(_ scenario:String="content") { self.scenario=scenario }
    /// The design sweep shows the same three badges as 我的 and the badge wall (`d2-me`, `e5b-badge-wall`), so the counts agree.
    var sweepBadges = false
    static func sweepRows() throws -> [ProfileMedal] {
        let owl: String = iaFixtureText("Night Owl", "夜猫子")
        let stamp: String = iaFixtureText("First Stamp", "第一枚印章")
        let market: String = iaFixtureText("Market Regular", "菜场常客")
        let a: String = "{\"badgeCode\":\"NIGHT_OWL\",\"medalName\":\"\(owl)\",\"getTime\":\"2026-10-01\",\"kind\":\"achievement\"}"
        let b: String = "{\"badgeCode\":\"FIRST_STAMP\",\"medalName\":\"\(stamp)\",\"getTime\":\"2026-09-12\",\"kind\":\"achievement\"}"
        let c: String = "{\"badgeCode\":\"MARKET_REGULAR\",\"medalName\":\"\(market)\",\"getTime\":\"2026-08-03\",\"kind\":\"achievement\"}"
        let json: String = "[" + a + "," + b + "," + c + "]"
        return try JSONDecoder().decode([ProfileMedal].self,from:Data(json.utf8))
    }
    static func rows() throws -> [ProfileMedal] {
        let city: String = iaFixtureText("Hangzhou city medal", "杭州城市勋章")
        let walker: String = iaFixtureText("City walker", "城市漫步者")
        let json: String = "[{\"templateId\":101,\"medalName\":\"\(city)\",\"getTime\":\"2026-01-01\",\"kind\":\"city\"},{\"badgeCode\":\"walker\",\"medalName\":\"\(walker)\",\"kind\":\"achievement\"}]"
        return try JSONDecoder().decode([ProfileMedal].self,from:Data(json.utf8))
    }
    func profileBadges() async throws -> ProfileBadgeWall {
        reads += 1;let count=reads
        if scenario == "delayed" { try? await Task.sleep(nanoseconds:800_000_000) }
        if scenario == "failure",count == 1 { throw APIError.httpStatus(503) }
        if scenario == "refreshFailure",count == 2 { throw APIError.httpStatus(503) }
        if scenario == "partial",count == 1 { return .init(identities:[],medals:nil) }
        let empty=scenario == "empty" || (scenario == "emptyRefresh" && count >= 2)
        let medals: [ProfileMedal]
        if empty { medals = [] } else if sweepBadges { medals = try Self.sweepRows() } else { medals = try Self.rows() }
        return .init(identities:[],medals:medals)
    }
    func profileOrders() async throws -> [ProfileOrder] { [] }
    func profileOrder(id:Int) async throws -> ProfileOrder { throw APIError.notConfigured }
    func profileParticipants() async throws -> [ProfileParticipant] { [] }
    func profileParticipant(id:Int) async throws -> ProfileParticipant { throw APIError.notConfigured }
}
@MainActor struct ProfileSelfMedalsFixtureHost: View {
    private let social: ProfileSelfMedalsFixturePublicReader
    private let reader: ProfileSelfMedalsFixtureReader
    private let memberID: Int
    /// The design sweep (`e4-self-medals`) shows the player screen only; UI tests keep the read counter and retire control.
    private let showsTestControls: Bool
    /// The design sweep opens on 成就 (the medals this fixture is named for); UI tests keep the default 帖文 tab.
    private let initialTab: String?
    init(scenario:String="content", showsTestControls:Bool=true, initialTab:String?=nil) {
        self.showsTestControls=showsTestControls
        self.initialTab=initialTab
        let social=ProfileSelfMedalsFixturePublicReader(),reader=ProfileSelfMedalsFixtureReader(scenario)
        // The design sweep is an online player screen: no offline banner (UI tests keep the offline example).
        social.isOfflineExample=showsTestControls
        reader.sweepBadges = !showsTestControls
        if scenario == "guest" { social.identity = .init(accountID:nil,epoch:1);reader.identity=nil }
        self.social=social;self.reader=reader;memberID=scenario == "other" ? 92 : 81
    }
    var body: some View {
        NavigationStack {
            SocialPublicProfileView(memberID:memberID,reader:social,squareReader:social,selfMedalsReader:reader,initialTab:initialTab)
                .safeAreaInset(edge:.bottom) {
                    if showsTestControls {
                    VStack {
                        Text(verbatim:"Medal reads: \(reader.reads)").accessibilityIdentifier("profile.selfMedalsFixture.reads")
                        Button("Retire synthetic account") {
                            social.identity = .init(accountID:82,epoch:2);social.presentationRevision += 1
                            reader.identity = .init(accountID:82,epoch:2)
                        }.accessibilityIdentifier("profile.selfMedalsFixture.retire")
                    }.cyText(.meta)
                    }
                }
        }
    }
}
#endif
