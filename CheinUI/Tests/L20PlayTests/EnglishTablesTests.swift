import Testing
@testable import L20Play

// The English of a play page comes from two tables: the prototype hits (`L20I18N.hits`, proto/i18n.js) and the
// lane's own entries (`L20EN.extra` and the per-wave tables merged into `L20EN.table`). A key in both must say the
// same thing, so the app reads what the approved HTML reads.
@Test func englishTablesAgreeWithThePrototype() {
    // Texts other branches are rewriting (share notes, load errors); they keep their entry until those land.
    let pending: Set<String> = ["已发送给微信好友", "网络异常，请重试", "权益加载失败，请重试", "网络未连接，显示的是上次缓存的内容"]
    for (key, english) in L20I18N.hits where !pending.contains(key) {
        #expect(L20EN.table[key] == english, "\(key)")
    }
}

@Test func playKitLinesUseProductWords() {
    #expect(L20Copy.s("明天 10:00 揭晓").en == "Revealed tomorrow at 10:00")
    #expect(L20Copy.s("目标由商家设定 · 低碳 +12 g").en == "Goal set by the merchant · Low carbon +12 g")
    #expect(L20EN.table["答案与容差都不下发 · 明天 10:00 揭晓"] == nil)
    #expect(L20EN.table["目标是商家配的，玩家改不得 · 低碳 +12 g"] == nil)
}
