import XCTest
@testable import Questify

/// G6-a11y (docs/parity-g6/a11y.md): spoken joins and pairs follow the reader's language, never the source punctuation.
@MainActor
final class G6AccessibilityCopyTests: XCTestCase {
    private var savedLanguage: AppLanguage?
    override func setUp() async throws { try await super.setUp(); savedLanguage = AppLanguageRuntime.active; AppLanguageRuntime.active = nil }
    override func tearDown() async throws { AppLanguageRuntime.active = savedLanguage; try await super.tearDown() }

    private let en = Locale(identifier: "en")
    private let zh = Locale(identifier: "zh-Hans")

    func testJoinedListSkipsBlankPartsAndUsesReaderComma() {
        XCTAssertEqual(appJoinedList(["Lin", "", " ", "Night guard"], locale: en), "Lin, Night guard")
        XCTAssertEqual(appJoinedList(["林", "守夜人"], locale: zh), "林\u{FF0C}守夜人")
        XCTAssertEqual(appJoinedList(["", "Only"], locale: en), "Only")
        XCTAssertEqual(appJoinedList([], locale: en), "")
    }

    func testSuspectTestimonyIsQuotedInTheReaderStyle() {
        let spoken = appJoinedList(["Lin", appQuoted("I was home", locale: en)], locale: en)
        XCTAssertEqual(spoken, "Lin, \u{201C}I was home\u{201D}")
        XCTAssertFalse(spoken.contains("\u{300C}"))
    }

    func testLabelValuePairHasNoFullWidthColonInEnglish() {
        let english = appLocalized("g6a11y.labelValue \("Time") \("9 PM")", locale: en)
        XCTAssertEqual(english, "Time: 9 PM")
        let chinese = appLocalized("g6a11y.labelValue \("时间") \("21 点")", locale: zh)
        XCTAssertEqual(chinese, "时间\u{FF1A}21 点")
    }

    func testRedeemNextOtherIsLocalizedInBothLanguages() {
        XCTAssertEqual(appLocalized("g6a11y.cityRedeem.nextOther", locale: en), "Redeem another player or stop")
        XCTAssertEqual(appLocalized("g6a11y.cityRedeem.nextOther", locale: zh), "核销其他玩家或节点")
    }
}
