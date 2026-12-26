import CheinDesign
import Foundation
import Testing
@testable import L10Teams

/// Team times at the place (`timezone` of /api/team/nearby rows and /api/team/info `session`), and refusals in English.
@Suite struct L10PlaceTimeTests {
    private let shanghai: TimeZone = TimeZone(identifier: "Asia/Shanghai")!
    private let losAngeles: TimeZone = TimeZone(identifier: "America/Los_Angeles")!

    /// 2026-01-03 19:30 in Shanghai (a Saturday), 03:30 PST the same day in Los Angeles.
    private var start: Date {
        var calendar: Calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = shanghai
        return calendar.date(from: DateComponents(year: 2026, month: 1, day: 3, hour: 19, minute: 30))!
    }

    private var longBefore: Date { start.addingTimeInterval(-30 * 24 * 3600) }

    @Test func pickupLineAtAKnownPlaceIsThePlacesTimeWithItsZoneName() {
        let line: String? = L10LiveCopy.sessionLine(name: "Night walk", start: start, lang: .en, now: longBefore,
                                                    zone: shanghai, place: losAngeles, phone: shanghai)
        #expect(line == "Night walk · Jan 3 03:30 PST")
    }

    @Test func pickupLineWithoutAPlaceOrOnThePlacesPhoneHasNoZoneName() {
        let today: String? = L10LiveCopy.sessionLine(name: "Night walk", start: start, lang: .en, now: longBefore, zone: shanghai)
        #expect(today == "Night walk · Jan 3 19:30")
        let same: String? = L10LiveCopy.sessionLine(name: "Night walk", start: start, lang: .en, now: longBefore,
                                                    zone: shanghai, place: losAngeles, phone: losAngeles)
        #expect(same == "Night walk · Jan 3 03:30")
    }

    @Test func teamDetailLineUsesTheSessionsPlaceZone() {
        let session: L10TeamSessionData = L10TeamSessionData(activityID: 7, name: "Night walk", start: start,
                                                             placeName: nil, placeZone: losAngeles)
        let parts: L10EventLine.Parts? = L10EventLine.parts(session, joined: 2, capacity: 4, lang: .en,
                                                            timeZone: shanghai, phone: shanghai)
        #expect(parts?.subtitle == "Sat Jan 3 03:30 PST · 2/4")
        let unknown: L10TeamSessionData = L10TeamSessionData(activityID: 7, name: "Night walk", start: start, placeName: nil)
        let today: L10EventLine.Parts? = L10EventLine.parts(unknown, joined: 2, capacity: 4, lang: .en, timeZone: shanghai)
        #expect(today?.subtitle == "Sat Jan 3 19:30 · 2/4")
    }

    @Test func refusalOnTheEnglishPageIsAlwaysOurOwnLine() {
        let general: CheinCopy = L10Refusal.general
        #expect(L10Refusal.words(code: nil, message: "Team members cannot do that now", else: general) == general)
        #expect(L10Refusal.words(code: nil, message: "活动审核中", else: general) == CheinCopy(zh: "活动审核中", en: general.en))
        #expect(L10Refusal.words(code: nil, message: String(repeating: "长", count: 81), else: general) == general)
    }
}
