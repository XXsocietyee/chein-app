import Testing
@testable import L10Teams

@MainActor struct L10TableNameTests {
    @Test func aChineseNameNeverLeavesOneCharacterAlone() {
        #expect(L10TablesTableView.balanced("下班顺路组") == "下班顺\n路组")
        #expect(L10TablesTableView.balanced("慢慢走拍照队") == "慢慢走\n拍照队")
        #expect(L10TablesTableView.balanced("就两个人") == "就两个人")
        #expect(L10TablesTableView.balanced("City walk") == "City walk")
        #expect(L10TablesTableView.balanced("") == "")
    }
}
