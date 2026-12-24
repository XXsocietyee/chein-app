import CheinDesign
import Foundation
import Testing
@testable import L18Publish

/// topic-merchant-info / topic-merchant-apply / topic-pricing-partner, what a live merchant or host sees: an accepted
/// co-op is hosting, step days in the approved form, no leftover dot, partner terms the server did not send left out.
@MainActor @Suite struct L18MerchantLiveTests {
    private func day(_ text: String) -> Date {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = TimeZone(identifier: "Asia/Shanghai")
        format.dateFormat = "yyyy-MM-dd"
        return format.date(from: text)!
    }

    @Test func anAcceptedCoopIsHostingUntilTheTopicEnds() {
        #expect(L18MerchantCoop.state(endDay: day("2026-12-31"), today: day("2026-12-24")) == "done")
        #expect(L18MerchantCoop.state(endDay: day("2026-12-31"), today: day("2026-12-31")) == "done")
        #expect(L18MerchantCoop.state(endDay: day("2026-12-31"), today: day("2027-01-01")) == "closed")
        #expect(L18MerchantCoop.state(endDay: nil, today: day("2027-01-01")) == "done")
    }

    @Test func stepDaysAreWrittenAsTheApprovedSteps() {
        #expect(L18MerchantDates.single("2026-12-13")?.zh == "12月13日")
        #expect(L18MerchantDates.single("2026-12-13 10:00:00")?.en == "Dec 13")
        #expect(L18MerchantDates.single("") == nil)
        #expect(L18MerchantDates.single("soon") == nil)
    }

    @Test func aMissingChapterLeavesNoDot() {
        let topic = CheinCopy(zh: "老建筑年份线索", en: "老建筑年份线索")
        let none = CheinCopy(zh: "", en: "")
        #expect(L18MerchantLine.join(topic, none).zh == "老建筑年份线索")
        #expect(L18MerchantLine.join(none, CheinCopy(zh: "第二章", en: "Chapter 2")).en == "Chapter 2")
        #expect(L18MerchantLine.join(topic, CheinCopy(zh: "第二章", en: "第二章")).zh == "老建筑年份线索 · 第二章")
    }

    @Test func partnerTermsWithoutTheirFigure() {
        #expect(L18PartnerTerms.known(mode: 1, share: "20", fee: nil))
        #expect(!L18PartnerTerms.known(mode: 1, share: "", fee: nil))
        #expect(!L18PartnerTerms.known(mode: 2, share: nil, fee: nil))
        #expect(L18PartnerTerms.known(mode: 0, share: nil, fee: nil))
        #expect(L18PartnerTerms.line(mode: 1, shareRate: 0, fixedFee: 0, known: false).zh == "分成型")
        let share: CheinCopy = L18PartnerTerms.line(mode: 1, shareRate: 20, fixedFee: 0, known: true)
        #expect(share.en == "Revenue share · 20%")
        #expect(!L18PartnerTerms.line(mode: 2, shareRate: 0, fixedFee: 15, known: true).en.contains("人"))
    }
}
