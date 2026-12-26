import CheinDesign
import Testing
@testable import L05Journey

/// The landing's rules, 收集册 and 结算: what the server sent, in both languages.
@MainActor
@Suite struct JourneyWordsWave7Tests {
    // MARK: journey-landing

    /// 关 would say that there are no hints: a rule says whose they are, and an unknown one says nothing.
    @Test func aRuleNamesWhoSharesIt() {
        func value(_ scope: L05LandingRule.Scope?) -> CheinCopy? {
            JourneyLandingLivePage.ruleValue(L05LandingRule(kind: .hint, on: true, scope: scope))
        }
        #expect(value(.member) == CheinCopy(zh: "各自", en: "Each player"))
        #expect(value(.team) == CheinCopy(zh: "全队共享", en: "Shared by the team"))
        #expect(value(.world) == CheinCopy(zh: "全场共享", en: "Shared by everyone"))
        #expect(value(nil) == nil)
    }

    @Test func theTeamRowShowsItsCount() {
        let team = L05LandingRule(kind: .team, on: true, count: "3/5", scope: .team)
        #expect(JourneyLandingLivePage.ruleValue(team) == CheinCopy(zh: "3/5", en: "3/5"))
    }

    // MARK: the day of a badge

    @Test func anOldBadgeNamesItsYear() {
        let now = L05JourneyLive.day("2026-12-05", lang: .zh, thisYear: 2026)
        #expect(now == CheinCopy(zh: "12月5日", en: "Dec 5"))
        let old = L05JourneyLive.day("2025-12-05 21:14:00", lang: .en, thisYear: 2026)
        #expect(old == CheinCopy(zh: "2025年12月5日", en: "Dec 5, 2025"))
        // New Year: a badge of the evening before belongs to the old year.
        #expect(L05JourneyLive.day("2026-12-31", lang: .zh, thisYear: 2027)?.zh == "2026年12月31日")
    }

    @Test func aDayThatCannotBeReadIsNoDay() {
        for value in [nil, "", "2026-12", "yesterday, 9 pm", "2026/12/05"] {
            #expect(L05JourneyLive.day(value, lang: .zh, thisYear: 2026) == nil)
        }
    }

    /// Lit without a readable day: 已点亮, never a made-up date; a locked badge says how it is earned.
    @Test func aBadgeSaysOnlyWhatIsKnown() {
        func badge(_ obtained: String?, locked: Bool, condition: String = "") -> L05Badge {
            L05JourneyLive.badge(L05JourneyBadgeLive(
                id: "1", code: "NIGHT", family: .city, name: "夜行者", nameEn: "", track: 0, statement: "", condition: condition,
                obtained: obtained, locked: locked, image: ""))
        }
        #expect(badge("2000-01-02", locked: false).meta == CheinCopy(zh: "2000年1月2日", en: "Jan 2, 2000"))
        #expect(badge(nil, locked: false).meta.en == "Lit up")
        #expect(badge(nil, locked: true).meta.zh == "尚未点亮")
        #expect(badge("2000-01-02", locked: true, condition: " 走完 3 条路线 ").meta.zh == "走完 3 条路线")
        #expect(badge(nil, locked: false).name.en == "夜行者")
    }

    // MARK: 物品卡

    private func object(_ category: String, title: String = "旧相机") -> L05Object {
        let live = L05JourneyObjectLive(id: "7", title: title, category: category, place: "外滩", picture: "https://example.invalid/a.png",
                                        generating: false)
        return L05JourneyLive.object(live, index: 5)
    }

    /// The server left the category out: the object is not filed under 其他.
    @Test func anObjectWithoutACategoryNamesNone() {
        for raw in ["", "spaceship"] {
            let unknown = object(raw)
            #expect(unknown.category == CheinCopy(zh: "", en: ""))
            #expect(unknown.key.isEmpty)
            // It still has a symbol to draw.
            #expect(unknown.symbol == "tag")
        }
        #expect(object("other").category.zh == "其他")
        #expect(object("books").category.en == "Books")
        #expect(object("books").key == "books")
    }

    @Test func anObjectKeepsItsServerPictureAndANameToShow() {
        #expect(object("books").picture == "https://example.invalid/a.png")
        #expect(object("books", title: "  ").title == CheinCopy(zh: "藏品", en: "Collectible"))
        #expect(object("books").tone == 1)
    }

    /// A new name changes the name only: the object stays without a category when it had none.
    @Test func renamingChangesNothingElse() {
        let renamed = L05JourneyLive.renamed(object(""), title: "新名字")
        #expect(renamed.title.zh == "新名字")
        #expect(renamed.id == "7")
        #expect(renamed.category.zh.isEmpty)
        #expect(renamed.key.isEmpty)
        #expect(renamed.remote == "https://example.invalid/a.png")
    }

    // MARK: 排行榜

    /// 前 N% only for a share that can be true.
    @Test func anImpossibleShareIsLeftOut() {
        #expect(L05SettleRankBoard.ownPlaceCopy(1, percent: 1).en == "Me · No. 1 · Top 1%")
        #expect(L05SettleRankBoard.ownPlaceCopy(900, percent: 100).zh == "我 · 第 900 名 · 前 100%")
        for percent in [0, -3, 101] {
            #expect(L05SettleRankBoard.ownPlaceCopy(9, percent: percent) == CheinCopy(zh: "我 · 第 9 名", en: "Me · No. 9"))
        }
    }
}
