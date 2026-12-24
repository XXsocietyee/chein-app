import Foundation
import Testing
@testable import QuestifyCore

@Suite("AgePolicy")
struct AgePolicyTests {
    private let cn = AgePolicy(market: .china)
    private let us = AgePolicy(market: .unitedStates)
    private let cnTeen = AgePolicy(market: .china, teenAccessEnabled: true, source: .reviewedDeploymentConfiguration)
    private let usTeen = AgePolicy(market: .unitedStates, teenAccessEnabled: true, source: .serverFlag)

    private func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        AgePolicy.calendar.date(from: DateComponents(year: y, month: m, day: d))!
    }

    // MARK: phase 1 — exactly as shipped

    @Test("Teen access is off by default and the minimum age is 18 in both markets")
    func phaseOneDefaults() {
        for policy in [cn, us] {
            #expect(policy.teenAccessEnabled == false)
            #expect(policy.minimumAge == 18)
            #expect(policy.guardianFlowOpen == false)
            #expect(policy.admits(.adult))
            for band in AgeBand.allCases where band != .adult {
                #expect(policy.admits(band) == false)
            }
        }
    }

    @Test("Phase 1: adults get every feature, every minor band (and unknown) none", arguments: AgeGatedFeature.allCases)
    func phaseOneGates(feature: AgeGatedFeature) {
        for policy in [cn, us] {
            #expect(policy.decision(feature, for: .adult) == .allowed)
            for band in AgeBand.allCases where band != .adult {
                #expect(policy.decision(feature, for: band) == .denied)
            }
        }
    }

    // MARK: bands

    @Test("Band lower bounds per market")
    func bandBounds() {
        #expect(cn.bandLowerBounds == [14, 16, 18])
        #expect(us.bandLowerBounds == [13, 16, 18])
        #expect(cnTeen.minimumAge == 14)
        #expect(usTeen.minimumAge == 13)
    }

    @Test("Age to band", arguments: [
        (RegionalMarket.china, 13, AgeBand.underMinimum), (.china, 14, .teenEarly), (.china, 15, .teenEarly),
        (.china, 16, .teenLate), (.china, 17, .teenLate), (.china, 18, .adult),
        (.unitedStates, 12, .underMinimum), (.unitedStates, 13, .teenEarly), (.unitedStates, 15, .teenEarly),
        (.unitedStates, 16, .teenLate), (.unitedStates, 17, .teenLate), (.unitedStates, 40, .adult)
    ])
    func ageToBand(market: RegionalMarket, age: Int, band: AgeBand) {
        #expect(AgePolicy(market: market).band(age: age) == band)
    }

    @Test("Unknown age is a minor")
    func unknownIsMinor() {
        #expect(cn.band(age: nil) == .unknown)
        #expect(cn.band(adultFrom: nil) == .unknown)
        #expect(AgeBand.unknown.isMinor)
        #expect(cnTeen.admits(.unknown) == false)
        for feature in AgeGatedFeature.allCases {
            #expect(cnTeen.decision(feature, for: .unknown) == .denied)
            #expect(usTeen.decision(feature, for: .unknown) == .denied)
        }
        #expect(cn.timePolicy(for: .unknown)?.dailyLimitMinutes == 60)
    }

    // MARK: phase 2 (flag on)

    @Test("Phase 2 gates")
    func phaseTwoGates() {
        #expect(cnTeen.admits(.teenEarly) && cnTeen.admits(.teenLate))
        #expect(cnTeen.admits(.underMinimum) == false)
        #expect(cnTeen.guardianFlowOpen)
        #expect(usTeen.guardianFlowOpen == false)

        #expect(cnTeen.decision(.eventRegistration, for: .teenEarly) == .allowedWith([.familyFlaggedEventOnly, .guardianCoRegistration]))
        #expect(usTeen.decision(.eventRegistration, for: .teenLate) == .allowedWith([.familyFlaggedEventOnly]))
        #expect(cnTeen.decision(.paidOrders, for: .teenLate) == .allowedWith([.guardianConsent]))
        #expect(usTeen.decision(.paidOrders, for: .teenEarly) == .allowedWith([.storeParentalConsent]))
        #expect(cnTeen.decision(.clubJoin, for: .teenEarly) == .allowedWith([.guardianConsent]))
        #expect(usTeen.decision(.clubJoin, for: .teenEarly) == .allowed)
        for feature in [AgeGatedFeature.directMessagesWithNonConnections, .publicLocationVisibility, .merchantSide, .studioPublishing] {
            for policy in [cnTeen, usTeen] {
                #expect(policy.decision(feature, for: .teenEarly) == .denied)
                #expect(policy.decision(feature, for: .teenLate) == .denied)
                #expect(policy.decision(feature, for: .adult) == .allowed)
            }
        }
        for feature in AgeGatedFeature.allCases {
            #expect(cnTeen.decision(feature, for: .underMinimum) == .denied)
        }
    }

    @Test("Declared Age Range gates: US [13, 16, 18], CN [18]")
    func declaredGates() {
        #expect(us.declaredAgeGates == [13, 16, 18])
        #expect(usTeen.declaredAgeGates == [13, 16, 18])
        #expect(cn.declaredAgeGates == [18])
    }

    // MARK: time policy

    @Test("CN minor time policy, US none")
    func timePolicy() {
        let early = cn.timePolicy(for: .teenEarly)
        #expect(early?.dailyLimitMinutes == 60)
        #expect(early?.breakReminderMinutes == 30)
        #expect(early?.guardianOverridable == true)
        #expect(cn.timePolicy(for: .teenLate)?.dailyLimitMinutes == 120)
        #expect(cn.timePolicy(for: .adult) == nil)
        #expect(us.timePolicy(for: .teenEarly) == nil)
        let quiet = MinorTimePolicy(dailyLimitMinutes: 60)
        #expect(quiet.isQuiet(hour: 22) && quiet.isQuiet(hour: 0) && quiet.isQuiet(hour: 5))
        #expect(!quiet.isQuiet(hour: 6) && !quiet.isQuiet(hour: 21))
    }

    // MARK: storage

    @Test("Record keeps only the band and the 18th birthday")
    func record() {
        let record = cn.record(birthDate: day(2010, 6, 15), on: day(2026, 12, 22))
        #expect(record.band == .teenLate)
        #expect(record.adultFrom == day(2028, 6, 15))
        #expect(cn.band(adultFrom: record.adultFrom, on: day(2028, 6, 14)) == .teenLate)
        #expect(cn.band(adultFrom: record.adultFrom, on: day(2028, 6, 15)) == .adult)
        #expect(cn.band(adultFrom: record.adultFrom, on: day(2026, 6, 14)) == .teenEarly)
        #expect(cn.band(adultFrom: record.adultFrom, on: day(2024, 6, 14)) == .underMinimum)
        #expect(us.band(adultFrom: record.adultFrom, on: day(2023, 6, 15)) == .teenEarly)
        #expect(us.band(adultFrom: record.adultFrom, on: day(2023, 6, 14)) == .underMinimum)
    }

    @Test("29 February birthday turns 18 on 1 March in a common year")
    func leapDay() {
        let record = us.record(birthDate: day(2008, 2, 29), on: day(2026, 2, 28))
        #expect(record.adultFrom == day(2026, 3, 1))
        #expect(record.band == .teenLate)
        #expect(us.record(birthDate: day(2008, 2, 29), on: day(2026, 3, 1)).band == .adult)
    }

    @Test("Wire values are stable (shared with the backend)")
    func wireValues() {
        #expect(AgeBand.allCases.map(\.rawValue) == ["UNKNOWN", "UNDER_MINIMUM", "TEEN_EARLY", "TEEN_LATE", "ADULT"])
        #expect(AgeGatedFeature.allCases.map(\.rawValue) == [
            "CLUB_JOIN", "EVENT_REGISTRATION", "DM_NON_CONNECTION", "PUBLIC_LOCATION", "PAID_ORDER", "MERCHANT_SIDE", "STUDIO_PUBLISH"
        ])
    }

    // MARK: the system's age range at first start

    private static let replies: [SystemAgeReply?] = [
        nil, .range(lower: 18, upper: nil), .range(lower: 16, upper: 18), .range(lower: nil, upper: 13), .declined, .unavailable
    ]

    @Test("China and an unknown market never ask and keep the app's own question", arguments: [RegionalMarket.china, nil])
    func otherMarketsNeverAsk(market: RegionalMarket?) {
        #expect(SystemAgeCheck.runs(in: market) == false)
        for eligibility in [SystemAgeEligibility.applies, .doesNotApply, .unavailable] {
            #expect(SystemAgeCheck.asks(market: market, eligibility: eligibility) == false)
            for reply in Self.replies {
                #expect(SystemAgeCheck.access(market: market, eligibility: eligibility, reply: reply) == .ownQuestion)
            }
        }
    }

    @Test("US: the system is asked only when age features apply")
    func asksOnlyWhenEligible() {
        #expect(SystemAgeCheck.runs(in: .unitedStates))
        #expect(SystemAgeCheck.asks(market: .unitedStates, eligibility: .applies))
        for eligibility in [SystemAgeEligibility.doesNotApply, .unavailable] {
            #expect(SystemAgeCheck.asks(market: .unitedStates, eligibility: eligibility) == false)
            for reply in Self.replies {
                #expect(SystemAgeCheck.access(market: .unitedStates, eligibility: eligibility, reply: reply) == .ownQuestion)
            }
        }
    }

    private func access(_ reply: SystemAgeReply?) -> AgeAccess {
        SystemAgeCheck.access(market: .unitedStates, eligibility: .applies, reply: reply)
    }

    @Test("18 or over is open and skips the app's question, whatever it stored earlier")
    func adultRangeOpens() {
        #expect(access(.range(lower: 18, upper: nil)) == .open)
        #expect(access(.range(lower: 21, upper: nil)) == .open)
        for confirmed in [true, false] {
            for declined in [true, false] {
                #expect(SystemAgeCheck.signInStep(.open, confirmedEarlier: confirmed, declinedEarlier: declined) == .proceed)
            }
        }
    }

    @Test("Under 18 closes, also when the app's question was confirmed earlier", arguments: [
        SystemAgeReply.range(lower: nil, upper: 13), .range(lower: 13, upper: 16), .range(lower: 16, upper: 18), .range(lower: 16, upper: 17)
    ])
    func minorRangeCloses(reply: SystemAgeReply) {
        #expect(access(reply) == .closed)
        #expect(SystemAgeCheck.signInStep(access(reply), confirmedEarlier: true, declinedEarlier: false) == .blocked)
        #expect(SystemAgeCheck.canAskAgain(reply) == false)
    }

    @Test("Declined, or a range that does not show 18, is never adult and may be asked again", arguments: [
        SystemAgeReply.declined, .range(lower: nil, upper: nil), .range(lower: 16, upper: nil)
    ])
    func declinedIsNeverAdult(reply: SystemAgeReply) {
        #expect(access(reply) == .closed)
        #expect(SystemAgeCheck.signInStep(access(reply), confirmedEarlier: true, declinedEarlier: false) == .blocked)
        #expect(SystemAgeCheck.canAskAgain(reply))
    }

    @Test("An error, or no answer yet, never locks: the app's own question decides as before")
    func errorNeverLocks() {
        for reply in [SystemAgeReply.unavailable, nil] {
            #expect(access(reply) == .ownQuestion)
            #expect(SystemAgeCheck.canAskAgain(reply) == false)
        }
        #expect(SystemAgeCheck.signInStep(.ownQuestion, confirmedEarlier: false, declinedEarlier: false) == .ask)
        #expect(SystemAgeCheck.signInStep(.ownQuestion, confirmedEarlier: true, declinedEarlier: false) == .proceed)
        #expect(SystemAgeCheck.signInStep(.ownQuestion, confirmedEarlier: false, declinedEarlier: true) == .blocked)
        #expect(SystemAgeCheck.signInStep(.ownQuestion, confirmedEarlier: true, declinedEarlier: true) == .blocked)
    }

    @Test("Asking again: a new answer counts, an error keeps the earlier one")
    func askingAgain() {
        let adult = SystemAgeReply.range(lower: 18, upper: nil)
        #expect(SystemAgeCheck.latest(adult, after: .declined) == adult)
        #expect(access(SystemAgeCheck.latest(adult, after: .range(lower: 16, upper: 18))) == .open)
        #expect(SystemAgeCheck.latest(.unavailable, after: .declined) == .declined)
        #expect(SystemAgeCheck.latest(.unavailable, after: nil) == .unavailable)
    }
}
