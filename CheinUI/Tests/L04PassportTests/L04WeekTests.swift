import CheinDesign
@testable import L04Passport
import Testing

@Test func l04WeekStartsOnMondayInChinese() {
    for region in 1...7 {
        #expect(L04Week.marks(.zh, region: region) == ["一", "二", "三", "四", "五", "六", "日"])
        #expect(L04Week.index(ofWeekday: 2, .zh, region: region) == 0)
        #expect(L04Week.index(ofWeekday: 1, .zh, region: region) == 6)
    }
}

@Test func l04WeekFollowsTheRegionInEnglish() {
    #expect(L04Week.marks(.en, region: 1) == ["S", "M", "T", "W", "T", "F", "S"])
    #expect(L04Week.index(ofWeekday: 1, .en, region: 1) == 0)
    #expect(L04Week.index(ofWeekday: 7, .en, region: 1) == 6)
    #expect(L04Week.marks(.en, region: 2) == ["M", "T", "W", "T", "F", "S", "S"])
    #expect(L04Week.index(ofWeekday: 1, .en, region: 2) == 6)
    #expect(L04Week.marks(.en, region: 7) == ["S", "S", "M", "T", "W", "T", "F"])
    #expect(L04Week.index(ofWeekday: 7, .en, region: 7) == 0)
}
