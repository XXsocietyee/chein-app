#if DEBUG
import Testing
@testable import L13Orders

/// QA-290: the fixture world's tickets (k1–k3) reach 票夹 with their string ids.
@Test func fixtureTicketsKeepStringIDsAndOpenAThemeWhenUnused() {
    let rows = L13FixtureTickets.tickets(
        records: [
            ["id": "k1", "title": "外滩夜行", "when": "12月12日 19:30", "status": "待使用"],
            ["id": "k3", "title": "苏州河胶片计划", "when": "11月30日", "status": "已使用"]
        ],
        orders: [["id": "o1", "title": "外滩夜行 · 2 张"]],
        themes: ["9914601", "9913301"]
    )
    #expect(rows.map(\.id) == ["k1", "k3"])
    #expect(rows[0].orderID == "o1")
    #expect(rows[0].play["theme"] == "9914601")
    #expect(!rows[0].completed)
    #expect(rows[1].completed)
    #expect(rows[1].play.isEmpty)
    #expect(L13FixtureTickets.isFixtureID("k1"))
    #expect(!L13FixtureTickets.isFixtureID("42"))
}
#endif
