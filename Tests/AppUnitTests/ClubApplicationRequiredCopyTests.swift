import Foundation
import XCTest
@testable import Questify

final class ClubApplicationRequiredCopyTests: XCTestCase {
    func testRequiredLabelAndFailureAreAvailableInBothLanguages() throws {
        for locale in ["en","zh-Hans"] {
            let label = String(localized:"club.admission.messageLabel",table:"ClubApplicationMessage",locale:Locale(identifier:locale))
            let failure = String(localized:"club.admission.messageRequired",table:"ClubApplicationMessage",locale:Locale(identifier:locale))
            XCTAssertFalse(label.isEmpty); XCTAssertNotEqual(label,"club.admission.messageLabel")
            XCTAssertFalse(failure.isEmpty); XCTAssertNotEqual(failure,"club.admission.messageRequired")
            XCTAssertFalse(label.lowercased().contains("optional")); XCTAssertFalse(label.contains("选填"))
        }
    }

    /// u3-allin13: the list's inline join keeps the server's refusal only as a short Chinese sentence on a Chinese page.
    func testInlineJoinRefusalKeepsOnlyAChineseServerSentenceOnAChinesePage() {
        let zh = Locale(identifier: "zh-Hans"), en = Locale(identifier: "en")
        XCTAssertEqual(ClubInlineJoinReason.text(" 俱乐部人数已满 ", locale: zh), "俱乐部人数已满")
        XCTAssertNil(ClubInlineJoinReason.text("俱乐部人数已满", locale: en))
        XCTAssertNil(ClubInlineJoinReason.text("Club is full", locale: zh))
        XCTAssertNil(ClubInlineJoinReason.text("系统error请稍后", locale: zh))
        XCTAssertNil(ClubInlineJoinReason.text(String(repeating: "满", count: 81), locale: zh))
        XCTAssertNil(ClubInlineJoinReason.text(nil, locale: zh))
    }
}
