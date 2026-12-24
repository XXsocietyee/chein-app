import Testing
@testable import L09ClubOffice

/// The office share sheet: previews keep the approved five rows; Release and live sessions keep only 复制链接, the one
/// row that writes the pasteboard (beside the system share above it).
@MainActor
@Test func liveOfficeShareKeepsOnlyTheRealCopy() {
    let board = OfficeShareSheet.board
    #expect(OfficeShareSheet.shown(board, samplesAllowed: true).map { $0.0.zh } == ["微信好友", "朋友圈", "复制链接", "生成海报", "保存图片"])
    #expect(OfficeShareSheet.shown(board, samplesAllowed: false).map { $0.0.zh } == ["复制链接"])
}
