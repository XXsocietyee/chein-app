import Foundation
import Testing
@testable import QuestifyCore

/// T2 (wave-1224): decoding of API models from synthetic JSON — missing and extra fields,
/// unknown enum values, number/string tolerance and date formats. No real user data.
private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
    try JSONDecoder().decode(type, from: Data(json.utf8))
}

@Suite("T2 PlayWireValue")
struct T2PlayWireValueTests {
    @Test("Scalars keep their JSON kind")
    func scalars() throws {
        let value = try decode(PlayWireValue.self, #"{"b":true,"i":42,"n":1.5,"s":"42","z":null,"a":[1,"x"],"o":{"k":false}}"#)
        #expect(value["b"] == .bool(true))
        #expect(value["i"] == .integer(42))
        #expect(value["n"] == .number(1.5))
        #expect(value["s"] == .string("42"))
        #expect(value["z"] == .null)
        #expect(value["a"] == .array([.integer(1), .string("x")]))
        #expect(value["o"]["k"].bool == false)
        #expect(value["missing"] == .null)
        #expect(value["s"].integer == nil)
        #expect(value["s"].tolerantInteger == 42)
        #expect(value["i"].double == 42)
        #expect(value["b"].integer == nil)
    }

    @Test("Integers beyond 2^53 are not exposed as exact Int; beyond Int64 they are numbers")
    func largeIntegers() throws {
        #expect(try decode(PlayWireValue.self, "9007199254740991").integer == 9_007_199_254_740_991)
        #expect(try decode(PlayWireValue.self, "9007199254740993").integer == nil)
        let huge = try decode(PlayWireValue.self, "9223372036854775808")
        #expect(huge.integer == nil)
        #expect(huge.double == 9_223_372_036_854_775_808)
    }

    @Test("Round-trips through JSON")
    func roundTrip() throws {
        let value: PlayWireValue = .object(["a": .array([.integer(1), .number(2.5), .null, .bool(false), .string("é")])])
        let data = try JSONEncoder().encode(value)
        #expect(try JSONDecoder().decode(PlayWireValue.self, from: data) == value)
        #expect(throws: (any Error).self) { try JSONEncoder().encode(PlayWireValue.number(.infinity)) }
    }
}

@Suite("T2 EnvironmentExpiryClock")
struct T2EnvironmentExpiryClockTests {
    static func read(_ json: String) throws -> EnvironmentExpiryClock {
        EnvironmentExpiryClock.read(try decode(PlayWireValue.self, json), clientNow: Date(timeIntervalSince1970: 4_000_000_000))
    }

    @Test("null waits for the source; a non-object is unknown")
    func shapes() throws {
        #expect(try Self.read("null") == .waitingSource)
        #expect(try Self.read("[]") == .unknown)
        #expect(try Self.read(#""VALID""#) == .unknown)
        #expect(try Self.read("{}") == .waitingSource)
    }

    @Test("Server status words decide; unknown words are unknown, never valid")
    func statusWords() throws {
        #expect(try Self.read(#"{"status":"VALID"}"#).isValid)
        #expect(try Self.read(#"{"validity":" ACTIVE "}"#).isValid)
        let expired = try Self.read(#"{"status":"EXPIRED"}"#)
        #expect(expired.expired && !expired.isValid)
        #expect(try Self.read(#"{"status":"WAITING_SOURCE"}"#).availability == .waitingSource)
        #expect(try Self.read(#"{"status":"valid"}"#).availability == .unknown)
        #expect(try Self.read(#"{"status":"SOMETHING_NEW"}"#).availability == .unknown)
    }

    @Test("Server instants: numbers, numeric strings and aliases; client time never mints success")
    func instants() throws {
        let live = try Self.read(#"{"asOf":"1000","expiresAtMs":2000}"#)
        #expect(live.isValid && live.serverNow == 1000 && live.expiresAt == 2000)
        let past = try Self.read(#"{"serverNow":2000,"validUntil":2000}"#)
        #expect(past.expired && !past.isValid)
        let lone = try Self.read(#"{"expiresAt":99999999999999}"#)
        #expect(lone.availability == .waitingSource && !lone.isValid)
        #expect(try Self.read(#"{"serverNow":0,"expiresAt":5}"#).serverNow == nil)
        #expect(try Self.read(#"{"serverNow":-3,"expiresAt":5}"#).availability == .waitingSource)
        #expect(try Self.read(#"{"capturedAtMs":12.0}"#).capturedAt == 12)
    }

    @Test("An explicit expired flag beats the timestamps")
    func expiredFlag() throws {
        #expect(try Self.read(#"{"expired":false,"serverNow":9,"expiresAt":1}"#).isValid)
        #expect(try Self.read(#"{"expired":true}"#).expired)
    }
}

@Suite("T2 compliance models")
struct T2ComplianceDecodingTests {
    @Test("Consent: only docType is required; extra fields are ignored")
    func consent() throws {
        let minimal = try decode(ComplianceConsent.self, #"{"docType":"privacy_policy"}"#)
        #expect(minimal.docVersion == nil && minimal.scene == nil && minimal.eventType == nil)
        let full = try decode(ComplianceConsent.self, #"""
            {"docType":"privacy_policy","docVersion":"v2.1","scene":"home_city_location","scopeType":null,"scopeId":null,
             "eventType":"AGREE","occurredAt":"2026-12-01T08:00:00Z","newServerField":{"x":1}}
            """#)
        #expect(full.matches(.homeCityLocation, event: .agree))
        #expect(!full.matches(.homeCityLocation, event: .revoke))
        #expect(!full.matches(.roamLocation, event: .agree))
        #expect(throws: (any Error).self) { try decode(ComplianceConsent.self, #"{"scene":"x"}"#) }
        // An unknown event type decodes but matches nothing.
        let future = try decode(ComplianceConsent.self, #"{"docType":"privacy_policy","scene":"home_city_location","eventType":"WITHDRAW"}"#)
        #expect(!future.matches(.homeCityLocation, event: .agree) && !future.matches(.homeCityLocation, event: .revoke))
    }

    @Test("Merchant consent subjects carry their scope; invalid scope ids are refused")
    func subjects() throws {
        let fields = try ComplianceSubject.merchantOnsite(authoritativeMerchantID: 12).fields()
        #expect(fields["scopeId"] as? Int == 12)
        #expect(fields["scopeType"] as? String == "MERCHANT")
        #expect(throws: ComplianceFailure.invalidInput) { try ComplianceSubject.merchantOnsite(authoritativeMerchantID: 0).fields() }
        #expect(try ComplianceSubject.signup.fields().keys.sorted() == ["docType", "scene"])
        #expect(ComplianceSubject.roamLocation.isLocationScene && ComplianceSubject.homeCityLocation.isLocationScene)
        #expect(!ComplianceSubject.signup.isLocationScene)
    }

    @Test("Session validity: positive account, known market, namespace")
    func session() {
        #expect(ComplianceSession(accountID: 1, epoch: 0, market: "CN", namespace: "n").valid)
        #expect(ComplianceSession(accountID: 1, epoch: 0, market: "US", namespace: "n").valid)
        #expect(!ComplianceSession(accountID: 0, epoch: 0, market: "CN", namespace: "n").valid)
        #expect(!ComplianceSession(accountID: 1, epoch: 0, market: "cn", namespace: "n").valid)
        #expect(!ComplianceSession(accountID: 1, epoch: 0, market: "CN", namespace: "").valid)
    }

    @Test("Deregistration: missing status is UNKNOWN, never eligible")
    func deregistrationMissingStatus() throws {
        let value = try decode(ComplianceDeregistration.self, "{}")
        #expect(value.status == "UNKNOWN")
        #expect(!value.eligible && !value.pending && !value.startable && !value.completed)
        #expect(value.blockers.isEmpty)
        #expect(value.verificationMethod == nil && value.verificationAvailableOnThisDevice)
    }

    @Test("Deregistration: a present but malformed verification method is UNKNOWN and not usable")
    func deregistrationVerification() throws {
        #expect(try decode(ComplianceDeregistration.self, #"{"status":"ELIGIBLE","verificationMethod":7}"#).verificationMethod == "UNKNOWN")
        #expect(try !decode(ComplianceDeregistration.self, #"{"verificationMethod":7}"#).verificationAvailableOnThisDevice)
        #expect(try decode(ComplianceDeregistration.self, #"{"verificationMethod":null}"#).verificationMethod == nil)
        #expect(try decode(ComplianceDeregistration.self, #"{"verificationMethod":"APPLE"}"#).verifiesWithApple)
        #expect(try !decode(ComplianceDeregistration.self, #"{"verificationMethod":"WECHAT"}"#).verificationAvailableOnThisDevice)
    }

    @Test("Deregistration: legacy WAITING is pending only with an ISO-8601 server date", arguments: [
        ("2026-12-29T10:00:00Z", true), ("2026-12-29T10:00:00.123+08:00", true), ("2026-12-29 10:00:00", false),
        ("2026-12-29", false), ("", false), ("1767000000000", false),
    ])
    func waitingDates(_ date: String, _ pending: Bool) throws {
        let value = try decode(ComplianceDeregistration.self, #"{"status":"WAITING","executeAfter":"\#(date)"}"#)
        #expect(value.pending == pending)
    }

    @Test("Deregistration: state words")
    func deregistrationStates() throws {
        #expect(try decode(ComplianceDeregistration.self, #"{"status":"PENDING"}"#).pending)
        #expect(try decode(ComplianceDeregistration.self, #"{"status":"CANCELLED","executeAfter":"2026-12-29T10:00:00Z"}"#).cancellationConfirmed)
        #expect(try !decode(ComplianceDeregistration.self, #"{"status":"CANCELLED","executeAfter":"2026-12-29T10:00:00Z"}"#).pending)
        for status in ["NORMAL", "CANCELLED", "FAILED"] {
            #expect(try decode(ComplianceDeregistration.self, #"{"status":"\#(status)"}"#).startable)
        }
        let blocked = try decode(ComplianceDeregistration.self, #"{"status":"BLOCKED","blockers":["BALANCE","ORDER"],"extra":1}"#)
        #expect(blocked.blocked && blocked.blockers == ["BALANCE", "ORDER"] && !blocked.startable)
    }
}

@Suite("T2 roam player decoding")
struct T2RoamPlayerDecodingTests {
    @Test("Coordinates are truncated to three decimals before storage")
    func coarsens() throws {
        let player = try decode(RoamPlayer.self, #"{"memberId":3,"nickname":" 阿城 ","lat":34.2617891,"lng":"108.9423456"}"#)
        let coordinate = try #require(player.approximateCoordinate)
        #expect(coordinate.latitude == 34.261)
        #expect(coordinate.longitude == 108.942)
        #expect(player.nickname == "阿城")
        #expect(player.isDisplayable)
        let negative = try decode(RoamPlayer.self, #"{"memberId":3,"lat":-33.8688197,"lng":-151.2092955}"#)
        #expect(negative.approximateCoordinate == RoamCoordinate(latitude: -33.868, longitude: -151.209))
        let alreadyCoarse = try decode(RoamPlayer.self, #"{"memberId":3,"lat":34.261,"lng":108.942}"#)
        #expect(alreadyCoarse.approximateCoordinate == RoamCoordinate(latitude: 34.261, longitude: 108.942))
    }

    @Test("Missing, malformed or out-of-range coordinates hide the player")
    func hiddenWithoutCoordinate() throws {
        for json in [#"{"memberId":3}"#, #"{"memberId":3,"lat":91,"lng":10}"#, #"{"memberId":3,"lat":"x","lng":10}"#,
                     #"{"memberId":3,"lat":null,"lng":10}"#] {
            #expect(try decode(RoamPlayer.self, json).approximateCoordinate == nil, "\(json)")
        }
        #expect(try !decode(RoamPlayer.self, #"{"lat":1,"lng":1}"#).isDisplayable)
    }

    @Test("Counters: absent stays nil, present is clamped, unknown renders —")
    func counters() throws {
        let absent = try decode(RoamPlayer.self, #"{"memberId":3}"#)
        #expect(absent.explorePct == nil && absent.shops == nil && absent.elapsedSec == nil)
        #expect(RoamPlayer.exploreText(absent.explorePct) == "—")
        let clamped = try decode(RoamPlayer.self, #"{"memberId":3,"explorePct":140,"shops":-2,"elapsedSec":-5,"unknownField":[1]}"#)
        #expect(clamped.explorePct == 99 && clamped.shops == 0 && clamped.elapsedSec == 0)
        #expect(RoamPlayer.exploreText(0) == "0%")
        #expect(RoamPlayer.walkingMinutesText(125) == "2")
        #expect(RoamPlayer.shopsText(nil) == "—")
    }
}

@Suite("T2 order detail decoding")
struct T2OrderDetailDecodingTests {
    @Test("Minimal order: id only, everything else absent")
    func minimal() throws {
        let order = try decode(OrderLifecycleDetail.self, #"{"id":5}"#)
        #expect(order.id == 5 && order.payableAmount == nil && order.entitlements.isEmpty && order.currency == nil)
        #expect(throws: (any Error).self) { try decode(OrderLifecycleDetail.self, #"{"id":0}"#) }
        #expect(throws: (any Error).self) { try decode(OrderLifecycleDetail.self, "{}") }
    }

    @Test("Money: numbers only, never strings or negatives; a non-positive refund quote is dropped")
    func money() throws {
        #expect(try decode(OrderLifecycleDetail.self, #"{"id":5,"payableAmount":19.9}"#).payableAmount == Decimal(string: "19.9"))
        #expect(throws: (any Error).self) { try decode(OrderLifecycleDetail.self, #"{"id":5,"payableAmount":"19.9"}"#) }
        #expect(throws: (any Error).self) { try decode(OrderLifecycleDetail.self, #"{"id":5,"payableAmount":-1}"#) }
        #expect(try decode(OrderLifecycleDetail.self, #"{"id":5,"cancelRefundAmount":0}"#).cancelRefundAmount == nil)
        #expect(try decode(OrderLifecycleDetail.self, #"{"id":5,"cancelRefundAmount":"9"}"#).cancelRefundAmount == nil)
        #expect(try decode(OrderLifecycleDetail.self, #"{"id":5,"cancelRefundAmount":9.5}"#).cancelRefundAmount == Decimal(string: "9.5"))
    }

    @Test("Purchase kind: known codes map, unknown codes are nil, strings pass through")
    func purchaseKind() throws {
        #expect(try decode(OrderLifecycleDetail.self, #"{"id":5,"purchaseKind":2}"#).purchaseKind == "SELF_PASS")
        #expect(try decode(OrderLifecycleDetail.self, #"{"id":5,"purchaseKind":9}"#).purchaseKind == nil)
        #expect(try decode(OrderLifecycleDetail.self, #"{"id":5,"purchaseKind":"EXPLORE_PASS"}"#).purchaseKind == "EXPLORE_PASS")
    }

    @Test("Currency is trimmed and upper-cased; blank is nil")
    func currency() throws {
        #expect(try decode(OrderLifecycleDetail.self, #"{"id":5,"currency":" usd "}"#).currency == "USD")
        #expect(try decode(OrderLifecycleDetail.self, #"{"id":5,"currency":"  "}"#).currency == nil)
        #expect(try decode(OrderLifecycleDetail.self, #"{"id":5,"currency":840}"#).currency == nil)
    }

    @Test("First scan time: text, integer and integral double forms; garbage stays nil", arguments: [
        (#""2026-12-01 10:00:00""#, "2026-12-01 10:00:00"), ("1767225600000", "1767225600000"), ("1767225600000.0", "1767225600000"),
        ("0", "0"), (#""  ""#, nil), ("1.5", nil), ("true", nil), ("{}", nil),
        // 2^63 overflows Int64 and decodes as a Double. It used to pass a `<=` guard and trap in Int64(_:).
        ("9223372036854775808", nil), ("-9223372036854775808", "-9223372036854775808"),
    ] as [(String, String?)])
    func scanTime(_ raw: String, _ expected: String?) throws {
        let order = try decode(OrderLifecycleDetail.self, #"{"id":5,"firstSuccessfulScanAt":\#(raw)}"#)
        #expect(order.firstSuccessfulScanAt == expected)
    }

    @Test("Owner fields come from cmsActivity, else cmsTopic, with string-tolerant integers")
    func owner() throws {
        let order = try decode(OrderLifecycleDetail.self, #"""
            {"id":5,"cmsTopic":{"name":"城墙夜游","memberId":"77","teamMode":1,"teamMaxMembers":"4","startTime":"2026-12-24","productType":1},
             "refundInfo":{"refundable":true,"deadline":"2026-12-23"}}
            """#)
        #expect(order.title == "城墙夜游" && order.ownerMemberID == 77 && order.teamMaxMembers == 4)
        #expect(order.ownerStartDate == "2026-12-24" && order.productType == 1)
        #expect(order.refundable == true && order.refundDeadline == "2026-12-23")
    }
}

@Suite("T2 unread total decoding")
struct T2UnreadTotalDecodingTests {
    @Test("Only explicit non-negative integers count", arguments: [
        (#"{"code":200,"data":3}"#, 3), (#"{"code":200,"data":"12"}"#, 12), (#"{"code":200,"data":{"total":4,"unread":9}}"#, 4),
        (#"{"code":200,"data":{"unread":"9"}}"#, 9), (#"{"code":200,"data":7.0}"#, 7),
    ] as [(String, Int)])
    func counts(_ json: String, _ expected: Int) throws {
        #expect(try IMUnreadTotalService.decode(Data(json.utf8)) == expected)
    }

    @Test("Everything else is a failed read, never 0 and never a crash", arguments: [
        #"{"code":200,"data":null}"#, #"{"code":200}"#, #"{"code":200,"data":true}"#, #"{"code":200,"data":-1}"#,
        #"{"code":200,"data":"007"}"#, #"{"code":200,"data":1.5}"#, #"{"code":500,"data":3}"#, "not json",
        // 2^63: decodes as a Double equal to Double(Int.max); `<=` let it through to a trapping Int(_:).
        #"{"code":200,"data":9223372036854775808}"#, #"{"code":200,"data":1e300}"#,
    ])
    func failures(_ json: String) {
        #expect(throws: (any Error).self) { try IMUnreadTotalService.decode(Data(json.utf8)) }
    }
}
