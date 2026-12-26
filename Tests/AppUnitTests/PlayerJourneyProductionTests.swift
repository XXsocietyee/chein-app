import XCTest
import L05Journey
@testable import Questify

@MainActor final class PlayerJourneyProductionTests: XCTestCase {
    private let bundle = "invalid.example.questify.ios"
    private let realm = "cn-prod"

    func testShippedChinaConstructsTheReadersAndPurchaseStaysUnreachable() async throws {
        let recorder = PathRecorder()
        let composition = RegionalLaunchConfiguration.shippedComposition(build: .init(
            market: "CN", baseURL: ReviewedMarketLaunch.chinaProductionBaseURL, bundleIdentifier: bundle, realm: realm),
            makeTransport: { recorder })
        let source = try XCTUnwrap(composition.playerJourneySource())
        let reader = try XCTUnwrap(composition.playerPWaveReader())
        let host = try XCTUnwrap(composition.publicCatalogHost())
        XCTAssertFalse(reader.capabilities.allows(.affiliateCenter))
        XCTAssertFalse(reader.capabilities.allows(.cityPass))
        XCTAssertTrue(reader.capabilities.allows(.battleReport))
        XCTAssertTrue(reader.capabilities.allows(.inviteLanding))
        XCTAssertTrue(reader.capabilities.allows(.ticketSeats))
        XCTAssertTrue(reader.capabilities.allows(.themeCollection))
        let bindings = MPParityBindings.none.fillingPlayerJourneyReads(source: source, token: { "player-token" })
        XCTAssertNotNil(bindings.journeyLanding)
        XCTAssertNotNil(bindings.journeySeats)
        XCTAssertNotNil(bindings.journeyReport)
        XCTAssertNotNil(bindings.journeySettle)
        XCTAssertNotNil(bindings.journeyPromo)
        XCTAssertNil(bindings.passGift)
        XCTAssertFalse(PublicCatalogHost.moneyEnabled)
        XCTAssertFalse(MPCommerceGate.purchasesEnabled)
        XCTAssertFalse(MPCommerceGate.claimsEnabled)
        XCTAssertFalse(MPCommerceGate.payoutEnabled)

        let scope = try PWaveSessionScope(accountID: 7, epoch: 1, namespace: "cn")
        _ = try await source.report(topicID: "12", token: "player-token")
        _ = try await reader.themeCatalog(.list, fields: [:], token: nil, scope: scope, currentScope: { scope })
        XCTAssertEqual(recorder.paths, ["api/play/player-journey/report", "api/public-catalog/list"])
        let summary = try await source.affiliate(token: "player-token")
        XCTAssertTrue(summary.ok)
        XCTAssertThrowsError(try source.issueReferral(targetType: 1, targetID: "3", token: "player-token"))
        XCTAssertThrowsError(try source.giftClaim(token: "gift", requestID: "req", sessionToken: "player-token"))
        XCTAssertThrowsError(try reader.quoteProduct(requestID: "req", token: "player-token"))
        XCTAssertThrowsError(try reader.claimProductGift(credential: "gift", requestID: "req", token: "player-token"))
        XCTAssertThrowsError(try host.quote(requestID: "req", token: "player-token"))
        XCTAssertThrowsError(try host.order(requestID: "req", token: "player-token"))
        XCTAssertThrowsError(try host.pay(orderNo: "1", requestID: "req", token: "player-token"))
        XCTAssertEqual(recorder.paths, ["api/play/player-journey/report", "api/public-catalog/list", "api/marketing/affiliate/summary"])

        XCTAssertNil(RegionalLaunchConfiguration.composition.playerJourneySource())
        XCTAssertNil(RegionalLaunchConfiguration.composition.playerPWaveReader())
        XCTAssertNil(RegionalLaunchConfiguration.composition.publicCatalogHost())
        let market = RegionalLaunchConfiguration.reviewedMarketComposition(
            market: .china, baseURL: ReviewedMarketLaunch.chinaProductionBaseURL, bundleIdentifier: bundle, realm: realm)
        XCTAssertNil(market.playerJourneySource())
        XCTAssertNil(market.publicCatalogHost())
        let gatesOnly = try ReviewedAppDeployment(market: .china, baseURL: ReviewedMarketLaunch.chinaProductionBaseURL,
            approvedBaseURLs: [.china: [ReviewedMarketLaunch.chinaProductionBaseURL]],
            verifiedCapabilities: [.domesticChinaPhone], bundleIdentifier: bundle, realm: "gates-only",
            productionGatesEnabled: true, playerWritesEnabled: false)
        let closed = RegionalLaunchConfiguration.makeComposition(reviewed: gatesOnly, build: .init(
            market: "CN", baseURL: ReviewedMarketLaunch.chinaProductionBaseURL, bundleIdentifier: bundle, realm: "gates-only"))
        XCTAssertNil(closed.playerJourneySource())
        XCTAssertNil(closed.playerPWaveReader())
        XCTAssertNil(closed.publicCatalogHost())

        let player = try playerContext(composition)
        let transport = composition.transport()
        transport.current = {
            .init(epoch: player.session.epoch, accountID: player.session.accountID, role: player.role, token: player.session.token)
        }
        let base = player.baseURL
        // fix-r10 MKT-3-1b: the gift claim is admitted on production (MP `market/gift/index.js:101-123`); the
        // landing journey stub still throws, and the market/gift page sends it through `PlatformPassGiftClaimSource`.
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/marketing/product/gifts/claim"))
        // The share credential is admitted without enabling payouts. kind(for:) is nil.
        // Attribution claim and registration pay stay closed.
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/marketing/referral/token"))
        XCTAssertFalse(ReleaseMoneyWriteSwitch.payoutEnabled)
        XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: "/api/marketing/referral/token"))
        await assertClosed { try await transport.send(self.jsonRequest(base.appendingPathComponent("api/marketing/attribution/claim"), #"{"token":"x"}"#, token: player.session.token)) }
        await assertClosed { try await transport.send(self.jsonRequest(base.appendingPathComponent("api/registration/pay"), #"{"payAmount":1}"#, token: player.session.token)) }
        await assertClosed { try await transport.send(self.jsonRequest(base.appendingPathComponent("api/login"), "{}", token: player.session.token)) }
        await assertClosed { try await transport.send(self.jsonRequest(base.appendingPathComponent("api/roam/presence"), #"{"lat":1}"#, token: player.session.token)) }
        XCTAssertFalse(ReleaseMoneyWriteSwitch.blocks("/api/play/player-journey/report"))
        XCTAssertTrue(ReleaseMoneyWriteSwitch.blocks("/api/registration/pay"))
    }

    private func assertClosed(_ body: () async throws -> some Any) async {
        do { _ = try await body(); XCTFail("expected the call to stay closed") }
        catch { XCTAssertEqual(error as? APIError, .notConfigured) }
    }

    private func playerContext(_ composition: AppCompositionRoot) throws -> RuntimeDependencyContext {
        let namespace = try XCTUnwrap(composition.reviewed?.storageScope.service)
        let base = try XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL))
        let session = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: namespace, token: "player-token")
        return RuntimeDependencyContext(market: .china, baseURL: base, role: "player", session: session)
    }

    private func jsonRequest(_ url: URL, _ body: String, token: String) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = Data(body.utf8)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(token, forHTTPHeaderField: "Authorization")
        return request
    }
}

private final class PathRecorder: HTTPTransport {
    var paths: [String] = []
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        let relative = request.url?.path.split(separator: "/").drop(while: { $0 != "api" }).joined(separator: "/") ?? ""
        paths.append(relative)
        return (Data(#"{"code":200,"data":{"state":"VALID"}}"#.utf8), 200)
    }
}

/// Answers by the last part of the path; a path without an answer is a plain 200.
private final class ScriptedJourneyTransport: HTTPTransport, @unchecked Sendable {
    var answers: [String: String] = [:]
    private(set) var tokens: [String?] = []
    /// The last part of every path asked for, in order.
    private(set) var asked: [String] = []
    /// Asked before an answer goes back: an async pause for a test that changes something during a read.
    var before: (@Sendable (String) async -> Void)?
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        asked.append(request.url?.lastPathComponent ?? "")
        await before?(request.url?.lastPathComponent ?? "")
        tokens.append(request.value(forHTTPHeaderField: "Authorization"))
        let answer = answers[request.url?.lastPathComponent ?? ""] ?? #"{"code":200,"data":{}}"#
        return (Data(answer.utf8), 200)
    }
}

/// journey-landing on live data (12-26): an ended sign-in and a landing read before the account is back.
@MainActor extension PlayerJourneyProductionTests {
    private static let valid = #"{"code":200,"data":{"state":"VALID","nextAction":"CLAIM_GIFT","product":{"topicId":12,"topicTitle":"江岸"}}}"#
    private static let ended = #"{"code":401,"msg":"登录已过期"}"#

    private func source(_ transport: ScriptedJourneyTransport) throws -> JourneyLoopSource {
        try JourneyLoopSource(configuration: APIConfiguration(baseURL: XCTUnwrap(URL(string: "https://journey.example"))),
                              transport: transport, endpointClass: .nonProduction)
    }

    private func settled(_ model: PlayerJourneyLandingModel, _ done: (JourneyLandingPhase) -> Bool) async {
        for _ in 0..<200 where !done(model.phase) { try? await Task.sleep(nanoseconds: 5_000_000) }
    }

    private func content(_ phase: JourneyLandingPhase) -> JourneyLandingContent? {
        if case .ready(let content) = phase { return content }
        return nil
    }

    func testAClaimAnswered401KeepsTheButtonAndEndsTheSignIn() async throws {
        let transport = ScriptedJourneyTransport()
        let link = try XCTUnwrap(JourneyLandingLink(query: ["k": "g", "t": "gift-1"]))
        transport.answers = [try JourneyPath.last(.gift): Self.valid, try JourneyPath.last(.giftClaim): Self.ended]
        var expired: [String] = []
        let model = PlayerJourneyLandingModel(link: link, source: try source(transport), token: { "player-token" },
                                              onSignInExpired: { expired.append($0) })
        model.load()
        await settled(model) { self.content($0) != nil }
        XCTAssertEqual(content(model.phase)?.primary, .claimGift)
        model.primary()
        await settled(model) { _ in !expired.isEmpty }
        XCTAssertEqual(expired, ["player-token"])
        XCTAssertEqual(content(model.phase)?.primary, .claimGift)
        XCTAssertEqual(content(model.phase)?.busy, false)
        XCTAssertEqual(content(model.phase)?.claimDone, false)
        XCTAssertNil(content(model.phase)?.actionError)
    }

    func testAReadAnswered401GoesOutAgainAsAGuest() async throws {
        let transport = ScriptedJourneyTransport()
        let link = try XCTUnwrap(JourneyLandingLink(query: ["k": "g", "t": "gift-1"]))
        let gift = try JourneyPath.last(.gift)
        transport.answers = [gift: Self.ended]
        var token: String? = "player-token"
        let answer = Self.valid
        let model = PlayerJourneyLandingModel(link: link, source: try source(transport), token: { token }, onSignInExpired: { _ in
            token = nil
            transport.answers = [gift: answer]
        })
        model.load()
        await settled(model) { self.content($0) != nil }
        XCTAssertEqual(content(model.phase)?.primary, .claimGift)
        XCTAssertEqual(transport.tokens, ["player-token", nil])
    }

    func testOnlyALandingWithoutAClaimIsReadAgainForTheAccount() {
        var content = JourneyLandingContent(headline: .gift, inviter: nil, title: nil, seatNo: nil, facts: [], tiles: [],
                                            activeMode: nil, primary: .claimGift)
        XCTAssertTrue(L05InviteLandingMapping.readsAgain(.loading))
        XCTAssertTrue(L05InviteLandingMapping.readsAgain(.failed))
        XCTAssertTrue(L05InviteLandingMapping.readsAgain(.ready(content)))
        content.busy = true
        XCTAssertFalse(L05InviteLandingMapping.readsAgain(.ready(content)))
        content.busy = false
        content.claimDone = true
        XCTAssertFalse(L05InviteLandingMapping.readsAgain(.ready(content)))
    }
}

/// journey-seats, journey-settle and journey-report bindings (12-26).
@MainActor extension PlayerJourneyProductionTests {
    private static let lobby = #"{"code":200,"data":{"registrationId":15,"topicId":12,"ownerType":1,"ownerId":12,"seatCount":2,"freeSeats":1,"buyerIsCaller":true,"readOnly":false,"seats":[{"seatNo":1,"state":"BUYER"},{"seatNo":2,"state":"AVAILABLE"}]}}"#

    private func seats(_ transport: ScriptedJourneyTransport) throws -> PlayerJourneySeatsModel {
        PlayerJourneySeatsModel(registrationID: "15", source: try source(transport), token: { "player-token" })
    }

    private func seatsContent(_ model: PlayerJourneySeatsModel) -> JourneySeatsContent? {
        if case .ready(let content) = model.phase { return content }
        return nil
    }

    func testAFailedFirstReadOfTheSeatExtrasGoesOutAgain() async throws {
        let transport = ScriptedJourneyTransport()
        transport.answers = [try JourneyPath.last(.seats): Self.lobby, "info-to-user": #"{"code":503,"msg":"busy"}"#]
        let model = try seats(transport)
        await model.refresh()
        XCTAssertNotNil(seatsContent(model))
        XCTAssertNil(seatsContent(model)?.headName)
        transport.answers["info-to-user"] = #"{"code":200,"data":{"name":"江岸"}}"#
        await model.refresh()
        XCTAssertEqual(seatsContent(model)?.headName, "江岸")
        // Answered: the next read of the seats asks for it no more.
        await model.refresh()
        XCTAssertEqual(transport.asked.filter { $0 == "info-to-user" }.count, 2)
        XCTAssertEqual(transport.asked.filter { $0 == (try? JourneyPath.last(.choices)) }.count, 1)
    }

    func testALinkThatWentOutDuringAFailedReadIsNotOfferedAgain() async throws {
        let transport = ScriptedJourneyTransport()
        let seatsPath = try JourneyPath.last(.seats)
        let three = #"{"code":200,"data":{"registrationId":15,"topicId":12,"ownerType":1,"ownerId":12,"seatCount":3,"freeSeats":1,"buyerIsCaller":true,"readOnly":false,"seats":[{"seatNo":1,"state":"BUYER"},{"seatNo":2,"state":"INVITED","invitationId":44},{"seatNo":3,"state":"AVAILABLE"}]}}"#
        transport.answers = [seatsPath: three,
                             try JourneyPath.last(.seatInvite): #"{"code":200,"data":{"invitationId":44,"token":"share-token"}}"#]
        let model = try seats(transport)
        await model.refresh()
        model.requestInvite()
        for _ in 0..<200 where seatsContent(model)?.inviteShareURL == nil { try? await Task.sleep(nanoseconds: 5_000_000) }
        // A build without a public link origin makes no seat link at all.
        try XCTSkipIf(PublicContentShareLink.journeyLanding(JourneyLinkIntake(kind: .seat, token: "share-token", activityID: nil, topicID: 12)) == nil)
        XCTAssertNotNil(seatsContent(model)?.inviteShareURL)
        for _ in 0..<200 where model.reads < 2 { try? await Task.sleep(nanoseconds: 5_000_000) }
        transport.answers[seatsPath] = #"{"code":503,"msg":"busy"}"#
        await model.refresh()
        XCTAssertEqual(model.phase, .failed)
        model.inviteShared()
        transport.answers[seatsPath] = three
        await model.refresh()
        XCTAssertNotNil(seatsContent(model))
        XCTAssertNil(seatsContent(model)?.inviteShareURL)
    }

    func testTheSeatsReadAnswers401And404AsThemselves() async throws {
        let transport = ScriptedJourneyTransport()
        let path = try JourneyPath.last(.seats)
        var expired: [String] = []
        let model = PlayerJourneySeatsModel(registrationID: "15", source: try source(transport), token: { "player-token" },
                                            onSignInExpired: { expired.append($0) })
        transport.answers = [path: #"{"code":404,"msg":"报名不存在"}"#]
        await model.refresh()
        XCTAssertEqual(model.phase, .missing)
        XCTAssertEqual(expired, [])
        transport.answers = [path: Self.ended]
        await model.refresh()
        XCTAssertEqual(model.phase, .auth)
        XCTAssertEqual(expired, ["player-token"])
    }

    func testARefusedSettleReadsAsGoneAndAnEndedSignInAsSignedOut() async throws {
        let transport = ScriptedJourneyTransport()
        let path = try JourneyPath.last(.report)
        var scope = JourneyRunScope()
        scope.topicID = "12"
        for (answer, phase) in [(#"{"code":403,"msg":"无权查看"}"#, JourneySettlePhase.failed(gone: true)), (Self.ended, .auth),
                                (#"{"code":503}"#, .failed(gone: false))] {
            var expired = 0
            transport.answers = [path: answer]
            let model = PlayerJourneySettleModel(scope: scope, source: try source(transport), token: { "player-token" },
                                                 onSignInExpired: { _ in expired += 1 })
            model.load()
            for _ in 0..<200 where model.phase == .loading { try? await Task.sleep(nanoseconds: 5_000_000) }
            XCTAssertEqual(model.phase, phase)
            XCTAssertEqual(expired, phase == .auth ? 1 : 0)
        }
    }

    func testASettleLinkWithAnEventOnlyTakesTheRouteOfTheReport() async throws {
        let transport = ScriptedJourneyTransport()
        transport.answers = [
            try JourneyPath.last(.report): #"{"code":200,"data":{"activityId":5,"topicId":12,"scopeKind":"RUN","runState":"COMPLETED","completionKind":"LEGITIMATE_COMPLETION"}}"#,
            "info-to-user": #"{"code":200,"data":{"name":"江岸","imgUrl":"https://cdn.example.com/cover.jpg"}}"#
        ]
        var scope = JourneyRunScope()
        scope.activityID = "5"
        let model = PlayerJourneySettleModel(scope: scope, source: try source(transport), token: { "player-token" })
        XCTAssertEqual(model.rank.tabs, [])
        model.load()
        for _ in 0..<200 where model.topicName == nil { try? await Task.sleep(nanoseconds: 5_000_000) }
        XCTAssertEqual(model.rank.tabs, [JourneyRankScope(kind: .quest, scopeID: "12")])
        XCTAssertEqual(model.rank.scope?.kind, .quest)
        guard case .ready(let report) = model.phase else { return XCTFail("ready") }
        XCTAssertEqual(report.coverURL, "https://cdn.example.com/cover.jpg")
        // Read again: the new report has the cover too, without asking for the route a second time.
        model.load()
        for _ in 0..<200 {
            if case .ready(let again) = model.phase, again.coverURL != nil { break }
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        guard case .ready(let again) = model.phase else { return XCTFail("ready again") }
        XCTAssertEqual(again.coverURL, "https://cdn.example.com/cover.jpg")
        XCTAssertEqual(transport.asked.filter { $0 == "info-to-user" }.count, 1)
    }

    func testTheChristmasCityTakesItsRoutesFromTheCatalogueAndTheirPublishedTopics() throws {
        let catalog = try XCTUnwrap(XmasHuntCatalogSource.bundled())
        let source = try XCTUnwrap(catalog.cities.first { $0.id == "hk" })
        let topics = source.routes.compactMap(\.topicId)
        let first = try XCTUnwrap(topics.first)
        func row(_ id: Int, _ kind: OfficialRoute.Kind) -> OfficialRoute {
            OfficialRoute(id: String(id), name: "", city: "", previewImage: "", distanceKm: 0, totalMinutes: 0, kind: kind)
        }
        // A preset row with the same number is not a published topic.
        XCTAssertEqual(L05XmasHuntMapping.published([row(first, .topic), row(topics[1], .preset)]), [first])
        let city = L05XmasHuntMapping.city(source, published: [first])
        XCTAssertEqual(city.trees.count, source.trees.count)
        XCTAssertEqual(city.routes.map(\.topicID), [String(first)] + Array(repeating: nil, count: source.routes.count - 1))
        for (mapped, route) in zip(city.routes, source.routes) {
            XCTAssertEqual(mapped.name.zh, route.name)
            XCTAssertEqual(mapped.stops.map { city.trees[$0].name.zh }, source.trees(of: route).map(\.name))
        }
        XCTAssertEqual(L05XmasHuntMapping.kilometers(4), "4")
        XCTAssertEqual(L05XmasHuntMapping.kilometers(3.3), "3.3")
    }

    func testATeamBoardForMembersOnlyHasNoRetry() {
        let team = JourneyRankScope(kind: .team, scopeID: "7")
        func state(_ code: String) -> JourneyRankState {
            let envelope = JourneyEnvelope(httpStatus: 200, code: code, netFail: false, message: "no", dataJSON: nil, receiptReread: false)
            return JourneyRankState(tabs: [team], scope: team, phase: PlayerJourneyProjection.teamMembers(envelope))
        }
        XCTAssertEqual(L05SettleMapping.rank(state("403")).phase, .membersOnly)
        XCTAssertEqual(L05SettleMapping.rank(state("409")).phase, .failed)
        XCTAssertEqual(L05SettleMapping.rank(state("503")).phase, .failed)
    }

    func testAJourneySentenceIsSaidInTheLanguageOfThePage() {
        let chinese = Locale(identifier: "zh-Hans"), english = Locale(identifier: "en")
        // The model wrote it in Chinese, the page is English, and the other way round.
        let keys: [String.LocalizationValue] = ["mp.seats.invite.failed", "mp.seats.cancel.failed"]
        let refused = appLocalized("mp.seats.invite.failed", locale: chinese)
        XCTAssertEqual(L05AppSentence.shown(refused, in: english, keys: keys), appLocalized("mp.seats.invite.failed", locale: english))
        let withdrawn = appLocalized("mp.seats.cancel.failed", locale: english)
        XCTAssertEqual(L05AppSentence.shown(withdrawn, in: chinese, keys: keys), appLocalized("mp.seats.cancel.failed", locale: chinese))
        // A sentence of the server stays as it came.
        XCTAssertEqual(L05AppSentence.shown("席位已满", in: english, keys: keys), "席位已满")
        for locale in [chinese, english] {
            XCTAssertEqual(L05SettleMapping.note(appLocalized("mp.settle.rate.netKept", locale: locale)), .kept)
            XCTAssertEqual(L05SettleMapping.note(appLocalized("mp.settle.rate.unavailable", locale: locale)), .blocked)
            XCTAssertEqual(L05SettleMapping.note(appLocalized("mp.settle.rate.failed", locale: locale)), .denied)
        }
    }

    func testTheRankMenuNeverTouchesABoardThatAnswered() {
        let quest = JourneyRankScope(kind: .quest, scopeID: "12")
        let team = JourneyRankScope(kind: .team, scopeID: "7")
        var state = JourneyRankState(tabs: [quest], more: [], scope: quest, period: .week, phase: .empty)
        XCTAssertFalse(state.install((tabs: [quest, team], more: [JourneyRankScope(kind: .world)]), settle: true))
        XCTAssertEqual(state.phase, .empty)
        XCTAssertEqual(state.period, .week)
        XCTAssertEqual(state.tabs, [quest, team])
        XCTAssertEqual(state.more, [])
        // The tab the player picked during the read stays; the choices' own team id is another board.
        state.scope = JourneyRankScope(kind: .team, scopeID: "6")
        XCTAssertTrue(state.install((tabs: [quest, team], more: []), settle: true))
        XCTAssertEqual(state.scope, team)
        // The report keeps the team-to-team tab that was found before.
        state.tabs.append(JourneyRankScope(kind: .teams))
        XCTAssertFalse(state.install((tabs: [quest, team], more: []), settle: false))
        XCTAssertEqual(state.tabs.last?.kind, .teams)
    }
}

/// The last part of a journey route's path, from the parity table itself.
private enum JourneyPath {
    static func last(_ name: JourneyLoopSource.Journey) throws -> String {
        try XCTUnwrap(JourneyLoopSource.journey(name).path.split(separator: "/").last.map(String.init))
    }
}

/// r17-L05 funnel fixes (mirrors chengyin feat/r17-L05).
@MainActor final class R17L05FunnelTests: XCTestCase {
    func testReferralViewCarriesTokenAsRef() {
        let topic = PlayerJourneyProjection.LandingTarget(isActivity: false, id: "12")
        XCTAssertEqual(PlayerJourneyProjection.targetRoute(topic, referralToken: "tok_1"),
                       MPParityRoute(miniProgramPath: "pages/topic/index/index", query: ["id": "12", "ref": "tok_1"]))
        XCTAssertEqual(PlayerJourneyProjection.targetRoute(topic),
                       MPParityRoute(miniProgramPath: "pages/topic/index/index", query: ["id": "12"]))
        let activity = PlayerJourneyProjection.LandingTarget(isActivity: true, id: "5")
        XCTAssertNotNil(PlayerJourneyProjection.targetRoute(activity, referralToken: "tok_1"))
    }

    func testSettleMomentsCardOpensPublicDetail() {
        XCTAssertEqual(MPParityRoute(miniProgramPath: "subpackageJourney/pages/settle/index", query: ["pub": "1", "topicId": "9", "ref": "a%2Bb"]),
                       .screen(page: "pages/topic/index/index", query: ["id": "9", "ref": "a%2Bb"]))
        XCTAssertEqual(MPParityRoute(miniProgramPath: "subpackageJourney/pages/settle/index", query: ["pub": "1", "activityId": "4", "topicId": "9"]),
                       .screen(page: "pages/activity/detail/index", query: ["id": "4"]))
        XCTAssertNil(MPParityRoute(miniProgramPath: "subpackageJourney/pages/settle/index", query: ["pub": "1"]))
        if case .journeySettle = MPParityRoute(miniProgramPath: "subpackageJourney/pages/settle/index", query: ["topicId": "9", "runId": "3"]) {} else {
            XCTFail("a signed-in settle link still opens the settle report")
        }
    }

    func testColdStartTopicLinkClosesToHome() {
        let topic = MiniProgramPageLink(path: "pages/topic/index/index", query: ["id": "9"])!
        XCTAssertTrue(NativeEntryLandingView.closesToHome(.miniProgramPage(topic)))
        let promo = MiniProgramPageLink(path: "subpackageJourney/pages/promo/index", query: [:])!
        XCTAssertFalse(NativeEntryLandingView.closesToHome(.miniProgramPage(promo)))
    }
}
