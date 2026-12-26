import CheinDesign
import Foundation
import CheinRoute
import Testing
@testable import L10Teams

// 举报队伍 sends the fixed Chinese reasons.

@Suite struct L10LeftoversTests {
    @Test func reportReasonsAreTheSourceLabels() {
        let sent: [String] = L10TeamReportReason.allCases.map { (reason: L10TeamReportReason) -> String in reason.sent }
        #expect(sent == ["广告或营销骚扰", "色情低俗或违法内容", "诈骗或虚假信息", "辱骂或人身攻击", "其他问题"])
        let english: [String] = L10TeamReportReason.allCases.map { (reason: L10TeamReportReason) -> String in reason.copy.en }
        #expect(english.allSatisfy { (text: String) -> Bool in !text.isEmpty && !text.unicodeScalars.contains { (scalar: Unicode.Scalar) -> Bool in (0x4E00...0x9FFF).contains(scalar.value) } })
    }
}
