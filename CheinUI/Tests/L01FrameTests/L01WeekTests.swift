import CheinDesign
@testable import L01Frame
import Testing

@Test func l01WeekStartsOnMondayInChinese() {
    for region in 1...7 {
        #expect(L01Week.marks(.zh, region: region) == ["一", "二", "三", "四", "五", "六", "日"])
        #expect(L01Week.index(ofWeekday: 2, .zh, region: region) == 0)
        #expect(L01Week.index(ofWeekday: 1, .zh, region: region) == 6)
    }
}

@Test func l01WeekFollowsTheRegionInEnglish() {
    #expect(L01Week.marks(.en, region: 1) == ["S", "M", "T", "W", "T", "F", "S"])
    #expect(L01Week.index(ofWeekday: 1, .en, region: 1) == 0)
    #expect(L01Week.index(ofWeekday: 7, .en, region: 1) == 6)
    #expect(L01Week.marks(.en, region: 2) == ["M", "T", "W", "T", "F", "S", "S"])
    #expect(L01Week.index(ofWeekday: 1, .en, region: 2) == 6)
    #expect(L01Week.marks(.en, region: 7) == ["S", "S", "M", "T", "W", "T", "F"])
    #expect(L01Week.index(ofWeekday: 7, .en, region: 7) == 0)
}
