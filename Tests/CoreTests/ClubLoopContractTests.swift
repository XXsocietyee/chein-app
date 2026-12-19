import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// Club loop contracts (chengyin #418 RSVP, #428 calendar, #426 check-in, #422 Local Legend, #419 pick-up teams).
/// The JSON bodies are the examples from `docs/api/club-loop-*.md`.
@MainActor final class ClubLoopContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [(Data, Int)] = []
        var failNext = false
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            if failNext { failNext = false; throw URLError(.timedOut) }
            return replies.isEmpty ? (Data(), 200) : replies.removeFirst()
        }
        func reply(_ json: String, status: Int = 200) { replies.append((Data(json.utf8), status)) }
        func body(_ index: Int) -> [String: Any] {
            (requests[index].httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]) ?? [:]
        }
    }

    private let base = URL(string: "https://club-loop.test/")!

    private func client(_ t: Recorder, on: Set<ClubLoopFeature> = Set(ClubLoopFeature.allCases), token: String? = "test-token") throws -> ClubLoopClient {
        ClubLoopClient(configuration: try APIConfiguration(baseURL: base), transport: t, token: { token },
                       features: { on.contains($0) })
    }

    private func ok(_ data: String) -> String { #"{"code":200,"msg":"操作成功","data":\#(data)}"# }

    // MARK: flags

    func testFeatureKeysAreKnownAndOffByDefault() throws {
        for feature in ClubLoopFeature.allCases {
            XCTAssertTrue(LaunchFeatureFlags.knownKeys.contains(feature.rawValue))
            XCTAssertFalse(LaunchFeatureFlags.allOff.isOn(feature.rawValue))
        }
        let flags = try LaunchFeatureFlags.decode(Data(#"{"code":200,"data":{"clubRsvp":true,"pickupTeams":1,"localLegend":"true"}}"#.utf8))
        XCTAssertTrue(flags.isOn("clubRsvp"))
        XCTAssertFalse(flags.isOn("pickupTeams"))
        XCTAssertFalse(flags.isOn("localLegend"))
    }

    func testSwitchOffSendsNothing() async throws {
        let t = Recorder()
        let c = try client(t, on: [])
        do { _ = try await c.rsvpSummary(activityID: 501); XCTFail() } catch {
            XCTAssertEqual(error as? ClubLoopFailure, .featureOff(.clubRsvp))
        }
        do { _ = try await c.pickupTeams(activityID: 10); XCTFail() } catch {
            XCTAssertEqual(error as? ClubLoopFailure, .featureOff(.pickupTeams))
        }
        XCTAssertTrue(t.requests.isEmpty)
    }

    func testServerSwitchOff404MapsToFeatureOff() async throws {
        let t = Recorder()
        t.reply(#"{"code":404,"msg":"活动回复功能暂未开放"}"#)
        do { _ = try await client(t).rsvpSummary(activityID: 501); XCTFail() } catch {
            XCTAssertEqual(error as? ClubLoopFailure, .featureOff(.clubRsvp))
        }
    }

    func testChinaProductionHostIsRefused() async throws {
        let t = Recorder()
        let c = ClubLoopClient(configuration: try APIConfiguration(baseURL: URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)!),
                               transport: t, token: { "test-token" }, features: { _ in true })
        do { _ = try await c.myMedals(); XCTFail() } catch {
            XCTAssertEqual(error as? ClubLoopFailure, .productionRefused)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }

    func testSignedOutSendsNothing() async throws {
        let t = Recorder()
        do { _ = try await client(t, token: nil).myMedals(); XCTFail() } catch {
            XCTAssertEqual(error as? ClubLoopFailure, .signedOut)
        }
        XCTAssertTrue(t.requests.isEmpty)
        t.reply(#"{"code":401,"msg":"请先登录"}"#)
        do { _ = try await client(t).myMedals(); XCTFail() } catch {
            XCTAssertEqual(error as? ClubLoopFailure, .signedOut)
        }
    }

    // MARK: RSVP

    func testReplyRequestAndSummaryDecode() async throws {
        let t = Recorder()
        t.reply(ok(#"""
        {"activityId":501,"myResponse":"GOING","counts":{"going":12,"interested":5,"cant":3},
         "faces":[{"nickname":"阿柚","avatar":"https://x/a.jpg"}],"canSeeGuests":true,"host":false,"checkedIn":false,
         "openForReplies":true,"event":{"id":501,"title":"外滩夜行 · 周五夜游","coverUrl":"https://x/cover.jpg",
         "startAt":"2026-12-20T11:30:00Z","endAt":"2026-12-20T13:30:00Z","timezone":"Asia/Shanghai",
         "placeName":"外白渡桥北堍","address":"黄浦区中山东一路","cancelled":false,"ended":false}}
        """#))
        let summary = try await client(t).reply(activityID: 501, response: .going, shareToken: "AbCdEfGhIjKlMnOpQrStUv")
        XCTAssertEqual(t.requests[0].url?.path, "/api/club/event/rsvp")
        XCTAssertEqual(t.requests[0].httpMethod, "POST")
        XCTAssertEqual(t.requests[0].value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(t.body(0)["response"] as? String, "GOING")
        XCTAssertEqual(t.body(0)["shareToken"] as? String, "AbCdEfGhIjKlMnOpQrStUv")
        XCTAssertEqual(summary.myResponse, .going)
        XCTAssertEqual(summary.counts, ClubRsvpCounts(going: 12, interested: 5, cant: 3))
        XCTAssertEqual(summary.event?.timezone, "Asia/Shanghai")
        XCTAssertEqual(summary.faces?.first?.nickname, "阿柚")
    }

    func testRsvpReasonCodesComeFromData() async throws {
        let t = Recorder()
        t.reply(#"{"code":409,"msg":"活动已结束","data":{"reason":"EVENT_ENDED"}}"#)
        do { _ = try await client(t).reply(activityID: 501, response: .cant); XCTFail() } catch {
            let failure = error as? ClubLoopFailure
            XCTAssertEqual(failure?.reason, "EVENT_ENDED")
            XCTAssertEqual(failure.map(ClubLoopMessage.of)?.en, "This event has ended")
        }
    }

    func testGuestsShareLinkInviteAndPhotos() async throws {
        let t = Recorder()
        t.reply(ok(#"""
        {"response":"GOING","items":[{"rsvpId":88,"guest":false,"nickname":"阿柚","avatar":"https://x","host":true,"repliedAt":"2026-12-18T09:00:00Z"},
         {"rsvpId":87,"guest":true,"nickname":"小*","avatar":null,"repliedAt":"2026-12-18T08:00:00Z"}],"nextBeforeId":null}
        """#))
        t.reply(ok(#"{"activityId":501,"token":"AbCdEfGhIjKlMnOpQrStUv","path":"/e/AbCdEfGhIjKlMnOpQrStUv","createdAt":"2026-12-18T09:00:00Z","rewarded":false}"#))
        t.reply(ok(#"""
        {"token":"AbCdEfGhIjKlMnOpQrStUv","event":{"id":501,"title":"外滩夜行 · 周五夜游","coverUrl":"https://x","startAt":"2026-12-20T11:30:00Z",
         "endAt":"2026-12-20T13:30:00Z","timezone":"Asia/Shanghai","placeName":"外白渡桥北堍","address":"黄浦区中山东一路","cancelled":false,"ended":false},
         "club":{"id":77,"name":"外滩夜行俱乐部","logo":"https://x","city":"上海"},"host":{"nickname":"阿柚","avatar":"https://x"},
         "counts":{"going":12,"interested":5},"faces":[{"nickname":"阿柚","avatar":"https://x"}],"membersOnly":false,
         "guestReplyAllowed":true,"contactTypes":["PHONE","EMAIL"]}
        """#))
        t.reply(ok(#"""
        {"activityId":501,"total":28,"items":[{"photoId":70,"url":"https://x/signed","nickname":"阿柚","avatar":"https://x","mine":false,
         "createdAt":"2026-12-20T14:02:00Z"}],"nextBeforeId":41,"canUpload":true,"canModerate":false}
        """#))
        let c = try client(t)
        let guests = try await c.guests(activityID: 501, response: .going)
        XCTAssertEqual(guests.items.map(\.rsvpId), [88, 87])
        XCTAssertNil(guests.nextBeforeId)
        let link = try await c.shareLink(activityID: 501)
        XCTAssertEqual(link.rewarded, false)
        XCTAssertEqual(ClubEventInviteLink.url(shareHost: URL(string: "https://chein.app")!, path: link.path)?.absoluteString,
                       "https://chein.app/e/AbCdEfGhIjKlMnOpQrStUv")
        let invite = try await c.invite(token: "AbCdEfGhIjKlMnOpQrStUv")
        XCTAssertEqual(t.requests[2].httpMethod, "GET")
        XCTAssertNil(t.requests[2].value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(invite.club?.name, "外滩夜行俱乐部")
        XCTAssertNil(invite.counts?.cant)
        let wall = try await c.photos(activityID: 501)
        XCTAssertEqual(wall.total, 28)
        XCTAssertEqual(wall.nextBeforeId, 41)
    }

    func testInviteLinkAndGuestContactNormalisation() {
        XCTAssertEqual(ClubEventInviteLink.token(from: URL(string: "https://chein.app/e/AbCdEfGhIjKlMnOpQrStUv")!), "AbCdEfGhIjKlMnOpQrStUv")
        XCTAssertNil(ClubEventInviteLink.token(from: URL(string: "https://chein.app/e/short")!))
        XCTAssertNil(ClubEventInviteLink.token(from: URL(string: "https://chein.app/x/AbCdEfGhIjKlMnOpQrStUv")!))
        XCTAssertEqual(ClubLoopClient.normalizedContact("+86 138-0000 (0000)", type: .phone), "+8613800000000")
        XCTAssertNil(ClubLoopClient.normalizedContact("12345", type: .phone))
        XCTAssertEqual(ClubLoopClient.normalizedContact(" Deer@Example.COM ", type: .email), "deer@example.com")
        XCTAssertNil(ClubLoopClient.normalizedContact("deer@", type: .email))
    }

    func testInviteReplyValidatesBeforeSending() async throws {
        let t = Recorder()
        let c = try client(t)
        do { _ = try await c.inviteReply(token: "AbCdEfGhIjKlMnOpQrStUv", response: .going, name: " ", contactType: .phone, contact: "13800000000"); XCTFail() } catch {
            XCTAssertEqual(error as? ClubLoopFailure, .invalidInput("name"))
        }
        XCTAssertTrue(t.requests.isEmpty)
        t.reply(ok(#"{"activityId":501,"myResponse":"GOING","counts":{"going":13,"interested":5}}"#))
        let result = try await c.inviteReply(token: "AbCdEfGhIjKlMnOpQrStUv", response: .going, name: "小鹿", contactType: .phone,
                                             contact: "+86 138 0000 0000")
        XCTAssertEqual(t.body(0)["contact"] as? String, "+8613800000000")
        XCTAssertEqual(result.counts?.going, 13)
    }

    // MARK: Calendar

    func testSubscribeOnceThenRotateForUrls() async throws {
        let t = Recorder()
        t.reply(ok(#"{"clubId":77,"scope":"CLUB","subscribed":true,"createdAt":"2026-12-18T09:00:00Z","lastFetchedAt":"2026-12-18T15:00:00Z","issued":false,"token":null,"path":null}"#))
        t.reply(ok(#"{"clubId":77,"scope":"CLUB","subscribed":true,"createdAt":"2026-12-18T09:00:00Z","lastFetchedAt":null,"issued":true,"token":"q3V","path":"/api/club/calendar/feed/q3Vabc.ics"}"#))
        let urls = try await client(t).calendarSubscriptionURLs(clubID: 77)
        XCTAssertEqual(t.body(0)["rotate"] as? Bool, false)
        XCTAssertEqual(t.body(1)["rotate"] as? Bool, true)
        XCTAssertEqual(urls.webcal.absoluteString, "webcal://club-loop.test/api/club/calendar/feed/q3Vabc.ics")
        XCTAssertEqual(urls.https.absoluteString, "https://club-loop.test/api/club/calendar/feed/q3Vabc.ics")
    }

    func testSubscriptionUrlsKeepBasePathAndRejectForeignPaths() {
        let base = URL(string: "https://api.test:8443/prod-api/")!
        XCTAssertEqual(ClubCalendarSubscriptionURLs.make(apiBase: base, path: "/api/club/calendar/feed/t.ics")?.webcal.absoluteString,
                       "webcal://api.test:8443/prod-api/api/club/calendar/feed/t.ics")
        XCTAssertNil(ClubCalendarSubscriptionURLs.make(apiBase: base, path: "/api/club/calendar/feed/../x.ics"))
        XCTAssertNil(ClubCalendarSubscriptionURLs.make(apiBase: base, path: "/other.ics"))
    }

    func testAllClubsScopeOmitsClubIdAndListDecodes() async throws {
        let t = Recorder()
        t.reply(ok(#"""
        {"clubId":77,"range":"UPCOMING","truncated":false,"items":[{"activityId":501,"title":"外滩夜行 · 周五夜游","clubId":77,
         "clubName":"外滩夜行俱乐部","startAt":"2026-12-20T11:30:00Z","endAt":"2026-12-20T13:30:00Z","timezone":"Asia/Shanghai",
         "placeName":"外白渡桥北堍","myResponse":"GOING","cancelled":false}]}
        """#))
        t.reply(ok(#"{"clubId":null,"revoked":true,"subscribed":false}"#))
        let c = try client(t)
        let list = try await c.calendarEvents(clubID: 77, range: .upcoming, limit: 99)
        XCTAssertEqual(t.body(0)["limit"] as? Int, 50)
        XCTAssertEqual(list.items.first?.myResponse, .going)
        let revoked = try await c.revokeCalendar(clubID: nil)
        XCTAssertNil(t.body(1)["clubId"])
        XCTAssertTrue(revoked.revoked)
    }

    // MARK: Check-in

    func testCheckinSendsAccuracyAndDecodesStamp() async throws {
        let t = Recorder()
        t.reply(ok(#"""
        {"activityId":100,"checkedIn":true,"alreadyCheckedIn":false,"method":"SELF_GPS","distanceM":37,"radiusM":200,
         "checkedInAt":"2026-12-20T11:31:02Z","checkedInAtMs":1766230262000,"timezone":"UTC",
         "stamp":{"title":"亲临现场","titleEn":"Attended in person","eventName":"外滩夜行 · 周五夜游","clubId":5,"clubName":"外滩夜行俱乐部",
                  "city":"上海","eventStartAt":"2026-12-20T11:30:00Z"},
         "inPerson":{"count":7,"unit":"次","levels":[
           {"code":"CLUB_INPERSON_BRONZE","name":"亲临现场 · 铜章","tier":"BRONZE","threshold":1,"unlocked":true},
           {"code":"CLUB_INPERSON_SILVER","name":"亲临现场 · 银章","tier":"SILVER","threshold":10,"unlocked":false}],
           "currentCode":"CLUB_INPERSON_BRONZE","nextCode":"CLUB_INPERSON_SILVER","remainingToNext":3},
         "newlyUnlocked":[]}
        """#))
        let result = try await client(t).checkIn(activityID: 100, latitude: 31.2421, longitude: 121.4901, coordSystem: .wgs84, accuracyMeters: 17.2)
        XCTAssertEqual(t.requests[0].url?.path, "/api/club/lead/checkin")
        XCTAssertEqual(t.body(0)["coordSystem"] as? String, "WGS84")
        XCTAssertEqual(t.body(0)["accuracyM"] as? Int, 18)
        XCTAssertEqual(result.distanceM, 37)
        XCTAssertEqual(result.stamp?.titleEn, "Attended in person")
        XCTAssertEqual(result.inPerson?.remainingToNext, 3)
    }

    func testInaccurateFixIsRefusedLocally() async throws {
        let t = Recorder()
        do {
            _ = try await client(t).checkIn(activityID: 100, latitude: 31, longitude: 121, coordSystem: .wgs84, accuracyMeters: 250)
            XCTFail()
        } catch {
            XCTAssertEqual((error as? ClubLoopFailure)?.reason, "CHECKIN_LOCATION_INACCURATE")
        }
        XCTAssertTrue(t.requests.isEmpty)
    }

    func testTooFarAndTooEarlyCarryFacts() async throws {
        let t = Recorder()
        t.reply(#"{"code":400,"msg":"距离太远","data":{"errorCode":"CHECKIN_TOO_FAR","distanceM":1200,"radiusM":200}}"#)
        t.reply(#"{"code":400,"msg":"未到时间","data":{"errorCode":"CHECKIN_TOO_EARLY","opensAt":"2026-12-20T11:00:00Z","opensAtMs":1766228400000}}"#)
        let c = try client(t)
        do { _ = try await c.checkIn(activityID: 100, latitude: 31, longitude: 121, coordSystem: .gcj02, accuracyMeters: nil); XCTFail() } catch {
            let failure = try XCTUnwrap(error as? ClubLoopFailure)
            XCTAssertEqual(ClubLoopMessage.of(failure), ClubLoopMessage(zh: "距集合点 1.2 公里", en: "1.2 km from the meeting point"))
        }
        do { _ = try await c.checkIn(activityID: 100, groupCode: "k7q-3mz"); XCTFail() } catch {
            guard case .rejected(400, "CHECKIN_TOO_EARLY", _, let facts)? = error as? ClubLoopFailure else { return XCTFail() }
            XCTAssertEqual(facts?.opensAtMs, 1766228400000)
        }
        XCTAssertEqual(t.body(1)["code"] as? String, "K7Q3MZ")
    }

    func testCheckinTransportFailureIsUnknownNotOffline() async throws {
        let t = Recorder()
        t.failNext = true
        do { _ = try await client(t).checkIn(activityID: 100, groupCode: "K7Q3MZ"); XCTFail() } catch {
            XCTAssertEqual(error as? ClubLoopFailure, .unknown)
        }
    }

    func testLeaderViewAndMedals() async throws {
        let t = Recorder()
        t.reply(ok(#"""
        {"activityId":100,"eventName":"外滩夜行 · 周五夜游","isLeader":true,"timezone":"UTC","opensAt":"2026-12-20T11:00:00Z",
         "closesAt":"2026-12-20T13:30:00Z","groupCode":{"code":"K7Q3MZ","expiresAt":"2026-12-20T13:30:00Z","expiresAtMs":1766237400000},
         "counts":{"checkedIn":9,"registered":13,"notYet":4,"checkedInExcludingLeader":9,"countsTowardLeaderMedal":true},
         "roster":[{"memberId":7,"nickname":"阿柚","avatar":"https://x","method":"SELF_GPS","checkedInAt":"2026-12-20T11:12:00Z","checkedInAtMs":1766229120000}],
         "groupCodeStatus":{"active":true,"expiresAt":"2026-12-20T13:30:00Z"},
         "leaderMedal":{"count":7,"unit":"场","levels":[],"currentCode":"CLUB_LEADER_BRONZE","nextCode":"CLUB_LEADER_SILVER","remainingToNext":3,"minCheckinsPerEvent":3},
         "newlyUnlocked":[]}
        """#))
        t.reply(ok(#"""
        {"inPerson":{"count":7,"unit":"次","levels":[],"currentCode":"CLUB_INPERSON_BRONZE","nextCode":"CLUB_INPERSON_SILVER","remainingToNext":3},
         "leader":{"count":0,"unit":"场","levels":[],"currentCode":null,"nextCode":"CLUB_LEADER_BRONZE","remainingToNext":3,"minCheckinsPerEvent":3},
         "newlyUnlocked":[],"stamps":[{"activityId":100,"title":"亲临现场","titleEn":"Attended in person","eventName":"外滩夜行 · 周五夜游",
         "clubId":5,"clubName":"外滩夜行俱乐部","city":"上海","method":"SELF_GPS","checkedInAt":"2026-12-20T11:31:02Z",
         "checkedInAtMs":1766230262000,"eventStartAt":"2026-12-20T11:30:00Z"}],"timezone":"UTC"}
        """#))
        let c = try client(t)
        let leader = try await c.leaderView(activityID: 100, issueCode: true)
        XCTAssertEqual(leader.groupCode?.code, "K7Q3MZ")
        XCTAssertEqual(leader.counts?.notYet, 4)
        XCTAssertEqual(leader.leaderMedal?.minCheckinsPerEvent, 3)
        let medals = try await c.myMedals()
        XCTAssertNil(medals.leader?.currentCode)
        XCTAssertEqual(medals.stamps?.count, 1)
    }

    // MARK: Local Legend

    func testLegendPlaceAndRow() async throws {
        let t = Recorder()
        t.reply(ok(#"""
        {"placeType":"STATION","placeId":12,"name":"老建筑咖啡","coverImg":"https://x","windowDays":90,"timezone":"Asia/Shanghai",
         "today":"2026-12-19","state":"LEGEND","dataDays":34,"newPlace":true,"computedForDate":"2026-12-19","computedAt":1797622200000,
         "legend":{"rank":1,"memberId":3,"nickname":"小鹿","avatar":"https://x","visitDays":9,"lastVisitDay":"2026-12-17","me":false},
         "board":[{"rank":1,"memberId":3,"nickname":"小鹿","avatar":"x","visitDays":9,"lastVisitDay":"2026-12-17","me":false},
                  {"rank":2,"memberId":11,"nickname":"探索者","avatar":"x","visitDays":4,"lastVisitDay":"2026-12-18","me":true}],
         "visitorCount":42,"me":{"visitDays":4,"rank":2,"isLegend":false,"optedOut":false,"visitsToBecomeLegend":6},
         "weeks":{"me":[0,0,1,0,0,0,1,0,0,1,0,0,1],"rival":[1,0,1,1,0,1,0,1,1,0,1,1,1],"rivalRole":"LEGEND"},
         "perk":{"text":"每月一杯手冲","monthlyLimit":1,"merchantName":"老建筑咖啡","eligible":false},"canManagePerk":false}
        """#))
        t.reply(ok(#"{"placeType":"STATION","placeId":12,"windowDays":90,"legendNickname":null,"legendVisitDays":0,"myVisitDays":4,"isLegend":false,"optedOut":false}"#))
        let c = try client(t)
        let place = try await c.legendPlace(.station, id: 12)
        XCTAssertEqual(place.state, "LEGEND")
        XCTAssertEqual(place.weeks?.me.count, 13)
        XCTAssertEqual(place.me?.visitsToBecomeLegend, 6)
        let row = try await c.legendRow(.station, id: 12)
        XCTAssertNil(row.legendNickname)
        XCTAssertEqual(t.body(1)["placeType"] as? String, "STATION")
    }

    func testLegendPerkValidation() async throws {
        let t = Recorder()
        let c = try client(t)
        do { _ = try await c.saveLegendPerk(.station, id: 12, text: "   ", monthlyLimit: 1); XCTFail() } catch {
            XCTAssertEqual(error as? ClubLoopFailure, .invalidInput("text"))
        }
        do { _ = try await c.saveLegendPerk(.station, id: 12, text: "每月一杯手冲", monthlyLimit: 11); XCTFail() } catch {
            XCTAssertEqual(error as? ClubLoopFailure, .invalidInput("monthlyLimit"))
        }
        XCTAssertTrue(t.requests.isEmpty)
    }

    // MARK: Pick-up teams

    func testPickupListDecodes() async throws {
        let t = Recorder()
        t.reply(ok(#"""
        {"activity":{"activityId":10,"name":"外滩夜行档案","startAt":1766230200000,"endAt":1766241000000,"dissolveAt":1766241000000,
          "timezone":"UTC","recruitOpen":true},
         "viewer":{"hasTicket":true,"verified":false,"myTeamId":null,"myTeamIsPickup":false,"canCreate":true},
         "teams":[{"teamId":31,"title":"慢慢走拍照队","maxMembers":4,"joinedCount":2,"seatsLeft":2,"full":false,"mine":false,
           "leader":{"nickname":"小鹿","avatar":"https://x","verified":true,"leader":true},
           "members":[{"nickname":"小鹿","avatar":"https://x","verified":true,"leader":true},{"nickname":"阿哲","avatar":"https://x","verified":false,"leader":false}],
           "canJoin":false,"joinBlockers":["VERIFICATION_REQUIRED"]}],
         "maxMembersLimit":4}
        """#))
        let list = try await client(t).pickupTeams(activityID: 10)
        XCTAssertFalse(list.viewer.verified)
        XCTAssertEqual(list.teams.first?.joinBlockers, ["VERIFICATION_REQUIRED"])
        XCTAssertEqual(list.maxMembersLimit, 4)
    }

    func testPickupCreateCapsAtFour() async throws {
        let t = Recorder()
        let c = try client(t)
        do { _ = try await c.createPickupTeam(activityID: 10, maxMembers: 5, title: nil); XCTFail() } catch {
            XCTAssertEqual(error as? ClubLoopFailure, .invalidInput("maxMembers"))
        }
        XCTAssertTrue(t.requests.isEmpty)
        t.reply(#"{"code":200,"msg":"队伍已发起","data":{"teamId":31,"maxMembers":4,"joinedCount":1,"inviteCode":"7K3Q9M"}}"#)
        let created = try await c.createPickupTeam(activityID: 10, maxMembers: 4, title: "慢慢走拍照队")
        XCTAssertEqual(created.inviteCode, "7K3Q9M")
    }

    func testPickupRejectionUsesRootErrorCode() async throws {
        let t = Recorder()
        t.reply(#"{"code":500,"msg":"需要先完成身份验证","errorCode":"VERIFICATION_REQUIRED"}"#)
        do { _ = try await client(t).joinPickupTeam(teamID: 31); XCTFail() } catch {
            XCTAssertEqual((error as? ClubLoopFailure)?.reason, "VERIFICATION_REQUIRED")
        }
    }

    func testPickupJoinReusesRequestIdAfterUnknownOutcome() async throws {
        let t = Recorder()
        let c = try client(t)
        t.failNext = true
        do { _ = try await c.joinPickupTeam(teamID: 31); XCTFail() } catch {
            XCTAssertEqual(error as? ClubLoopFailure, .unknown)
        }
        let first = try XCTUnwrap(t.body(0)["requestId"] as? String)
        XCTAssertTrue(PickupRequestID.isValid(first))
        t.reply(ok(#"{"teamId":31,"joinedCount":3,"maxMembers":4,"alreadyJoined":true,"requestId":"\#(first)"}"#))
        let joined = try await c.joinPickupTeam(teamID: 31)
        XCTAssertEqual(t.body(1)["requestId"] as? String, first)
        XCTAssertEqual(joined.alreadyJoined, true)
        t.reply(ok(#"{"teamId":31,"joinedCount":3,"maxMembers":4,"alreadyJoined":true}"#))
        _ = try await c.joinPickupTeam(teamID: 31)
        XCTAssertNotEqual(t.body(2)["requestId"] as? String, first)
    }

    func testEveryReasonCodeHasBilingualCopy() {
        let codes = ["EVENT_NOT_FOUND", "MEMBERS_ONLY", "EVENT_CANCELLED", "EVENT_ENDED", "RESPONSE_INVALID", "GUESTS_HIDDEN",
                     "LINK_NOT_FOUND", "LINK_CHANGED", "LOGIN_REQUIRED", "NAME_INVALID", "NAME_REJECTED", "CONTACT_TYPE_INVALID",
                     "CONTACT_INVALID", "WALL_HIDDEN", "UPLOAD_CLOSED", "MEDIA_REQUIRED", "MEDIA_NOT_OWNED", "MEDIA_TYPE",
                     "MEDIA_REJECTED", "PHOTO_LIMIT", "PHOTO_ALREADY_POSTED", "PHOTO_NOT_FOUND", "NOT_ALLOWED", "PHOTO_NOT_VISIBLE",
                     "CLUB_NOT_FOUND", "CLUB_INVALID", "FEED_CHANGED", "FEED_NOT_FOUND", "RANGE_INVALID",
                     "CHECKIN_NOT_CLUB_EVENT", "CHECKIN_EVENT_UNAVAILABLE", "CHECKIN_NOT_ELIGIBLE", "CHECKIN_TIME_NOT_CONFIGURED",
                     "CHECKIN_TOO_EARLY", "CHECKIN_CLOSED", "CHECKIN_COORD_SYSTEM_UNSUPPORTED", "CHECKIN_LOCATION_INVALID",
                     "CHECKIN_LOCATION_INACCURATE", "CHECKIN_MEETING_POINT_MISSING", "CHECKIN_TOO_FAR", "CHECKIN_NOT_RECORDED",
                     "CHECKIN_CODE_INVALID", "CHECKIN_LEADER_ONLY", "RECRUIT_CLOSED", "TICKET_REQUIRED", "ALREADY_IN_GAME_TEAM",
                     "TEAM_CLOSED", "VERIFICATION_REQUIRED", "TEAM_UNDER_REVIEW", "TEAM_FULL"]
        let fallback = ClubLoopMessage.of(.rejected(status: 400, reason: "NOT_A_CODE", message: nil, facts: nil))
        for code in codes {
            let copy = ClubLoopMessage.of(.rejected(status: 400, reason: code, message: nil, facts: nil))
            XCTAssertNotEqual(copy, fallback, code)
            XCTAssertFalse(copy.zh.isEmpty || copy.en.isEmpty, code)
        }
    }
}
