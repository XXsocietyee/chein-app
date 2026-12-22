import Foundation
import Testing
@testable import L19Games

// studio2-games: the catalog, the row data, the checks for every row type, search, shuffle and the pick.

private func game(_ id: String) throws -> Studio2GamesGame { try #require(Studio2GamesCatalog.game(id)) }

private func filled(_ id: String, _ change: (inout Studio2GamesContent) -> Void = { _ in }) throws -> Studio2GamesContent {
    var c = Studio2GamesContent.blank(for: try game(id))
    change(&c)
    return c
}

// MARK: catalog

@Test func studio2GamesHas42UniqueIdsInSixGroups() {
    #expect(Studio2GamesCatalog.groups.count == 6)
    #expect(Studio2GamesCatalog.all.count == 42)
    #expect(Set(Studio2GamesCatalog.all.map(\.id)).count == 42)
    #expect(Studio2GamesCatalog.groups.map { $0.games.count } == [8, 11, 7, 6, 5, 5])
    #expect(Studio2GamesCatalog.problems.isEmpty)
}

@Test func studio2GamesEveryGameHasRowsAndLimits() {
    for g in Studio2GamesCatalog.all {
        #expect(!g.rows.isEmpty, "\(g.id)")
        #expect(!g.name.zh.isEmpty && !g.name.en.isEmpty, "\(g.id)")
        #expect(!g.symbol.isEmpty, "\(g.id)")
        for row in g.rows {
            switch row.kind {
            case .options, .order, .pairs, .groups, .answer, .count, .number:
                #expect(row.range.lowerBound <= row.range.upperBound, "\(g.id)")
                #expect(row.range != 0...0 || row.kind == .count, "\(g.id) needs limits")
            case .question, .window, .picture, .none:
                break
            }
        }
        // Every non-empty form can be filled to a valid state (the blank form plus typing).
        #expect(Studio2GamesContent.blank(for: g).count == (g.row(.count)?.start ?? 0), "\(g.id)")
    }
}

@Test func studio2GamesLimitsMatchTheBrief() throws {
    #expect(try game("qa").row(.options)?.range == 2...8)
    #expect(try game("sort").row(.order)?.range == 2...8)
    #expect(try game("match").row(.pairs)?.range == 2...4)
    #expect(try game("classify").row(.groups)?.range == 2...8)
    #expect(try game("quietHold").row(.count)?.range == 2...15)
    #expect(try game("countdown").row(.count)?.range == 3...30)
    #expect(try game("stopwatch").row(.count)?.range == 2...30)
    #expect(try game("reaction").row(.count)?.range == 300...10_000)
    #expect(try game("ballShake").row(.count)?.range == 3...24)
    #expect(try game("walk").row(.count)?.range == 10...300)
    #expect(try game("steps").row(.count)?.range == 5...300)
    #expect(try game("compass").row(.count)?.range == 0...359)
    #expect(try game("slowTask").row(.count)?.range == 2...30)
    #expect(try game("estimate").row(.number)?.range == 0...999_999)
    #expect(try game("bingo").row(.options)?.range == 9...9)
    #expect(try game("hangman").row(.answer)?.pool == 5...16)
    #expect(try game("hangman").row(.answer)?.range == 2...8)
    #expect(try game("musicCorner").row(.options)?.range == 3...8)
    #expect(try game("blindTaste").row(.options)?.range == 2...6)
    #expect(try game("imageGuess").row(.options)?.range == 2...6)
    #expect(try game("mixer").row(.pairs)?.range == 2...4)
    #expect(try game("mixer").row(.pairs)?.levels == 0...3)
    #expect(try game("hiddenObject").row(.options)?.range == 3...8)
    #expect(try game("compare").row(.options)?.correct == 2)
    // Studio engine (StudioKitRules.parse)
    #expect(try game("branch").row(.options)?.range == 2...4)
    #expect(try game("branch").row(.options)?.outcomes == true)
    #expect(try game("profile").row(.options)?.range == 2...6)
    #expect(try game("profile").row(.options)?.outcomes == true)
    #expect(try game("scan").row(.answer)?.range == 3...24)
    #expect(try game("scan").row(.answer)?.code == "CHEIN-")
    #expect(try game("photoCheck").row(.count)?.range == 0...2)
    #expect(try game("photoCheck").row(.count)?.choices.count == 3)
    #expect(try game("barter").row(.pairs)?.pick == true)
    for id in ["steps", "walk", "compass", "photoCheck", "scan", "timeWindow"] {
        let off = try #require(try game(id).rows.first(where: { $0.offsite }), "\(id)")
        #expect(off.range == 2...2 && off.correct == 1, "\(id)")
    }
    #expect(Studio2GamesCatalog.all.filter { $0.rows.contains(where: \.offsite) }.count == 6)
    #expect(try game("jigsaw").row(.picture) != nil)
    #expect(try game("imageGuess").row(.picture) != nil)
    #expect(try game("imageGuess").row(.options)?.range == 2...6)
    #expect(Studio2GamesCatalog.pictures.map(\.id) == ["moon", "sun", "star", "leaf", "key", "boat", "bird", "clock", "door", "bell"])
    #expect(try game("branch").hint.zh == "每个选择有自己的结果")
    #expect(try game("photoCheck").hint.zh == "拍到指定的东西")
    #expect(try game("qa").row(.options)?.correct == 1)
}

// MARK: search

@Test func studio2GamesSearchMatchesNameAndHintNotGroup() {
    let names = { (q: String) in Studio2GamesCatalog.search(q).flatMap(\.games).map(\.id) }
    #expect(names("排") == ["sort", "silentOrder"])
    #expect(names("一起") == ["silentOrder"]) // hint only
    #expect(names("探索") == ["walk", "compass"]) // not the whole 探索与档案 group
    #expect(names("问答与剧情").isEmpty)
    #expect(names("coin") == ["coinFlip"])
    #expect(names("滑雪").isEmpty)
    #expect(names("  ").count == 42)
}

// MARK: validation, one test per row type

@Test func studio2GamesQuestionRow() throws {
    let qa = try game("qa")
    let ok = try filled("qa") { $0.options = ["一", "三"]; $0.correct = [1] }
    #expect(Studio2GamesValidator.issue(qa.rows[0], question: " ", content: ok) == .questionMissing)
    #expect(Studio2GamesValidator.isReady(qa, question: "几下？", content: ok))
    // An optional note may stay empty.
    #expect(Studio2GamesValidator.isReady(try game("ballShake"), question: "", content: try filled("ballShake")))
}

@Test func studio2GamesAnswerRow() throws {
    let row = try #require(try game("typeIn").row(.answer))
    #expect(Studio2GamesValidator.issue(row, question: "", content: try filled("typeIn")) == .answerMissing)
    #expect(Studio2GamesValidator.issue(row, question: "", content: try filled("typeIn") { $0.answer = String(repeating: "字", count: 21) }) == .answerLength(1...20))
    #expect(Studio2GamesValidator.issue(row, question: "", content: try filled("typeIn") { $0.answer = "绿" }) == nil)

    let spell = try #require(try game("hangman").row(.answer))
    let base = try filled("hangman") { $0.answer = "邮差" }
    #expect(Studio2GamesValidator.issue(spell, question: "", content: base) == .poolCount(5...16))
    var c = base
    c.pool = "邮差梧桐老"
    #expect(Studio2GamesValidator.issue(spell, question: "", content: c) == nil)
    c.pool = "邮邮梧桐老"
    #expect(Studio2GamesValidator.issue(spell, question: "", content: c) == .poolRepeats)
    c.pool = "邮梧桐老周"
    #expect(Studio2GamesValidator.issue(spell, question: "", content: c) == .poolMissesAnswer)
    c.answer = "邮"
    #expect(Studio2GamesValidator.issue(spell, question: "", content: c) == .answerLength(2...8))
}

@Test func studio2GamesOptionsRow() throws {
    let row = try #require(try game("qa").row(.options))
    var c = try filled("qa")
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .emptyItem)
    c.options = ["一下"]
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .tooFew(2))
    c.options = Array(repeating: "x", count: 9).enumerated().map { "\($0.offset)" }
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .tooMany(8))
    c.options = ["一下", "三下", "一下"]
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .repeated)
    c.options = ["一下", "三下", "十二下"]
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .noCorrect)
    c.correct = [0, 1]
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .onlyOneCorrect)
    c.correct = [1]
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == nil)

    let two = try #require(try game("compare").row(.options))
    c.correct = [1]
    #expect(Studio2GamesValidator.issue(two, question: "", content: c) == .needTwoCorrect)
    c.correct = [0, 2]
    #expect(Studio2GamesValidator.issue(two, question: "", content: c) == nil)

    // No correct answer needed (random draw), and the fixed true/false labels.
    let draw = try #require(try game("random").row(.options))
    #expect(Studio2GamesValidator.issue(draw, question: "", content: try filled("random") { $0.options = ["甲", "乙"] }) == nil)
    let tf = try filled("trueFalse")
    #expect(tf.options == ["对", "错"])
}

@Test func studio2GamesOrderRow() throws {
    let row = try #require(try game("sort").row(.order))
    let c = { (rows: [String]) in try filled("sort") { $0.order = rows } }
    #expect(Studio2GamesValidator.issue(row, question: "", content: try c(["外白渡桥"])) == .tooFew(2))
    #expect(Studio2GamesValidator.issue(row, question: "", content: try c(["外白渡桥", "外白渡桥"])) == .repeated)
    #expect(Studio2GamesValidator.issue(row, question: "", content: try c(["外白渡桥", "", "和平饭店"])) == .emptyItem)
    #expect(Studio2GamesValidator.issue(row, question: "", content: try c((1...9).map { "\($0)" })) == .tooMany(8))
    #expect(Studio2GamesValidator.issue(row, question: "", content: try c(["外白渡桥", "和平饭店"])) == nil)
}

@Test func studio2GamesPairsRow() throws {
    let row = try #require(try game("match").row(.pairs))
    var c = try filled("match")
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .pairIncomplete)
    c.pairs = [Studio2GamesPair(left: "猫", right: "鱼"), Studio2GamesPair(left: "狗", right: "鱼")]
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .repeated)
    c.pairs[1].right = "骨"
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == nil)
    // No text may appear twice across both columns.
    c.pairs[1].right = "猫"
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .repeated)
    c.pairs[1].right = "骨"
    c.pairs = [c.pairs[0]]
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .tooFew(2))

    let mixer = try #require(try game("mixer").row(.pairs))
    var m = try filled("mixer")
    m.pairs = [Studio2GamesPair(left: "鼓", level: 1), Studio2GamesPair(left: "琴", level: 4)]
    #expect(Studio2GamesValidator.issue(mixer, question: "", content: m) == .levelRange(0...3))
    m.pairs[1].level = 3
    #expect(Studio2GamesValidator.issue(mixer, question: "", content: m) == nil)
}

@Test func studio2GamesGroupsRow() throws {
    let row = try #require(try game("classify").row(.groups))
    var c = try filled("classify")
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .groupUnnamed)
    c.bins = [Studio2GamesBin(name: "甜", items: ["糖"]), Studio2GamesBin(name: "咸", items: [""])]
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .groupEmpty)
    c.bins[1].items = ["盐"]
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == nil)
    c.bins[1].items = (1...8).map { "咸\($0)" }
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .groupTotal(2...8))
    c.bins[1].items = ["糖"]
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .repeated)
}

@Test func studio2GamesNumberRow() throws {
    let row = try #require(try game("estimate").row(.number))
    var c = try filled("estimate")
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .numberMissing)
    c.number = "1000000"
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .numberRange(0...999_999))
    c.number = "1200"
    c.tolerance = "abc"
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .toleranceInvalid)
    c.tolerance = "50"
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .unitMissing)
    c.unit = "分钟"
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == nil)
    c.number = "12.5"
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .numberMissing)
    c.number = "1200"
    #expect(Studio2GamesValidator.guessCounts("1240", content: c))
    #expect(!Studio2GamesValidator.guessCounts("1260", content: c))
}

@Test func studio2GamesCountRow() throws {
    let row = try #require(try game("ballShake").row(.count))
    #expect(Studio2GamesValidator.issue(row, question: "", content: try filled("ballShake") { $0.count = 25 }) == .countRange(3...24))
    #expect(Studio2GamesValidator.issue(row, question: "", content: try filled("ballShake") { $0.count = 3 }) == nil)
    for g in Studio2GamesCatalog.all {
        guard let r = g.row(.count) else { continue }
        #expect(r.range.contains(r.start), "\(g.id) starts inside its limits")
    }
}

@Test func studio2GamesWindowAndNoneRows() throws {
    let row = try #require(try game("timeWindow").row(.window))
    var c = try filled("timeWindow")
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == nil)
    c.windowStart = 22 * 60
    c.windowEnd = 2 * 60 // past midnight is fine
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == nil)
    c.windowEnd = c.windowStart
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .windowSame)
    #expect(Studio2GamesValidator.isReady(try game("coinFlip"), question: "", content: Studio2GamesContent()))
}

@Test func studio2GamesOutcomeRow() throws {
    let row = try #require(try game("branch").row(.options))
    var c = try filled("branch") { $0.options = ["左边", "右边"] }
    #expect(c.outcomes.count == 2)
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .outcomeMissing)
    c.outcomes = ["你遇到了邮差", "你看到了钟楼"]
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == nil)
    c.outcomes[1] = String(repeating: "长", count: 301)
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .textTooLong(300))
    c.outcomes[1] = String(repeating: "长", count: 300)
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == nil)
    c.outcomes[1] = "一\n二"
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .textTooLong(300))
    c.options = ["一", "二", "三", "四", "五"]
    #expect(Studio2GamesValidator.issue(row, question: "", content: c) == .tooMany(4))
}

@Test func studio2GamesScanCodeAndOffsiteRows() throws {
    let scan = try game("scan")
    let code = try #require(scan.row(.answer))
    let off = try #require(scan.row(.options))
    var c = try filled("scan")
    #expect(Studio2GamesValidator.issue(code, question: "", content: c) == .codeMissing)
    c.answer = "ab"
    #expect(Studio2GamesValidator.issue(code, question: "", content: c) == .codeInvalid(3...24))
    c.answer = "ab-12"
    #expect(Studio2GamesValidator.issue(code, question: "", content: c) == .codeInvalid(3...24))
    c.answer = "ab12" // small letters are fine
    #expect(Studio2GamesValidator.issue(code, question: "", content: c) == nil)
    c.options = ["门口有 AB12", "钟楼"]
    c.correct = [1]
    #expect(Studio2GamesValidator.issue(off, question: "", content: c) == .optionShowsCode)
    c.options = ["邮筒", "钟楼"]
    #expect(Studio2GamesValidator.issue(off, question: "", content: c) == nil)
    c.correct = []
    #expect(Studio2GamesValidator.issue(off, question: "", content: c) == .noCorrect)

    let steps = try #require(try game("steps").rows.first(where: { $0.offsite }))
    #expect(Studio2GamesValidator.issue(steps, question: "", content: try filled("steps")) == .emptyItem)
    #expect(Studio2GamesValidator.issue(steps, question: "", content: try filled("steps") { $0.options = ["甲", "甲"]; $0.correct = [0] }) == .repeated)
}

@Test func studio2GamesPictureChoiceAndBarterRows() throws {
    let pic = try #require(try game("jigsaw").row(.picture))
    #expect(Studio2GamesValidator.issue(pic, question: "", content: try filled("jigsaw")) == .pictureMissing)
    #expect(Studio2GamesValidator.issue(pic, question: "", content: try filled("jigsaw") { $0.picture = "moon" }) == nil)
    #expect(Studio2GamesValidator.issue(pic, question: "", content: try filled("jigsaw") { $0.picture = "cat" }) == .pictureMissing)

    let choice = try #require(try game("photoCheck").row(.count))
    #expect(Studio2GamesValidator.issue(choice, question: "", content: try filled("photoCheck") { $0.count = 2 }) == nil)
    #expect(Studio2GamesValidator.issue(choice, question: "", content: try filled("photoCheck") { $0.count = 3 }) == .countRange(0...2))

    let barter = try #require(try game("barter").row(.pairs))
    var c = try filled("barter")
    c.pairs = [Studio2GamesPair(left: "邮票", right: "明信片"), Studio2GamesPair(left: "信封", right: "火漆")]
    #expect(Studio2GamesValidator.issue(barter, question: "", content: c) == .markBothSides)
    c.correct = [1, -1]
    #expect(Studio2GamesValidator.issue(barter, question: "", content: c) == .markBothSides)
    c.correct = [1, 0] // different rows are fine
    #expect(Studio2GamesValidator.issue(barter, question: "", content: c) == nil)
    c.pairs[1].right = "邮票"
    #expect(Studio2GamesValidator.issue(barter, question: "", content: c) == .repeated)
}

/// Fills a game's form the way an author would, to a state the studio engine accepts.
private func valid(_ g: Studio2GamesGame) -> (question: String, content: Studio2GamesContent) {
    var c = Studio2GamesContent.blank(for: g)
    for row in g.rows {
        switch row.kind {
        case .answer:
            if row.code != nil {
                c.answer = "ab12"
            } else if row.pool != nil {
                c.answer = "邮差"
                c.pool = "邮差梧桐老"
            } else {
                c.answer = String(repeating: "绿", count: row.range.lowerBound)
            }
        case .options:
            if row.fixed.isEmpty { c.options = (0..<row.range.lowerBound).map { "\(g.id)项\($0)" } }
            c.correct = Array(0..<row.correct)
            if row.outcomes { c.outcomes = c.options.map { "\($0) 之后" } }
        case .order:
            c.order = (0..<row.range.lowerBound).map { "序\($0)" }
        case .pairs:
            c.pairs = (0..<row.range.lowerBound).map { Studio2GamesPair(left: "左\($0)", right: "右\($0)", level: 1) }
            if row.pick { c.correct = [0, 1] }
        case .groups:
            c.bins = [Studio2GamesBin(name: "甲组", items: ["一"]), Studio2GamesBin(name: "乙组", items: ["二"])]
        case .number:
            c.number = "12"
            c.tolerance = "1"
            c.unit = "分钟"
        case .count:
            c.count = row.start
        case .picture:
            c.picture = "moon"
        case .question, .window, .none:
            break
        }
    }
    return ("问题", c)
}

/// Walks all 42 games: each fills to a valid form, and every option, item and label stops at 80 characters,
/// "|" and line breaks; match and barter texts are unique across both columns.
@Test func studio2GamesEveryGameMeetsTheEngineLimits() {
    let long = String(repeating: "长", count: Studio2GamesValidator.textLimit + 1)
    let exact = String(repeating: "长", count: Studio2GamesValidator.textLimit)
    for g in Studio2GamesCatalog.all {
        let (q, c) = valid(g)
        #expect(Studio2GamesValidator.isReady(g, question: q, content: c), "\(g.id): \(Studio2GamesValidator.issues(g, question: q, content: c).map(\.issue))")
        for row in g.rows {
            switch row.kind {
            case .options:
                #expect(row.range.upperBound <= 9 && row.range.lowerBound >= 2, "\(g.id)")
                guard row.fixed.isEmpty else { continue }
                for bad in [long, "a|b", "a\nb"] {
                    var b = c
                    b.options[0] = bad
                    #expect(Studio2GamesValidator.issue(row, question: q, content: b) == .textTooLong(80), "\(g.id) options")
                }
                var ok = c
                ok.options[0] = exact
                #expect(Studio2GamesValidator.issue(row, question: q, content: ok) == nil, "\(g.id) 80 is fine")
            case .order:
                #expect(row.range == 2...8, "\(g.id)")
                for bad in [long, "a|b"] {
                    var b = c
                    b.order[0] = bad
                    #expect(Studio2GamesValidator.issue(row, question: q, content: b) == .textTooLong(80), "\(g.id) order")
                }
            case .pairs:
                #expect(row.range == 2...4, "\(g.id)")
                var b = c
                b.pairs[0].left = "a|b"
                #expect(Studio2GamesValidator.issue(row, question: q, content: b) == .textTooLong(80), "\(g.id) pairs left")
                if row.levels == nil {
                    var r = c
                    r.pairs[1].right = long
                    #expect(Studio2GamesValidator.issue(row, question: q, content: r) == .textTooLong(80), "\(g.id) pairs right")
                    var d = c
                    d.pairs[1].right = d.pairs[0].left
                    #expect(Studio2GamesValidator.issue(row, question: q, content: d) == .repeated, "\(g.id) unique across columns")
                }
            case .groups:
                var b = c
                b.bins[0].name = long
                #expect(Studio2GamesValidator.issue(row, question: q, content: b) == .textTooLong(80), "\(g.id) group name")
                var i = c
                i.bins[1].items[0] = "a|b"
                #expect(Studio2GamesValidator.issue(row, question: q, content: i) == .textTooLong(80), "\(g.id) group item")
            case .number:
                var b = c
                b.unit = "a|b"
                #expect(Studio2GamesValidator.issue(row, question: q, content: b) == .textTooLong(80), "\(g.id) unit")
            case .answer where row.code == nil:
                var b = c
                b.answer = String(repeating: "绿", count: max(0, row.range.lowerBound - 1)) + "|"
                #expect(Studio2GamesValidator.issue(row, question: q, content: b) != nil, "\(g.id) answer with |")
            case .count:
                var b = c
                b.count = row.range.upperBound + 1
                #expect(Studio2GamesValidator.issue(row, question: q, content: b) == .countRange(row.range), "\(g.id)")
            default:
                break
            }
        }
    }
}

// MARK: shuffle

@Test func studio2GamesShuffleNeverReturnsTheSolvedOrder() {
    var rng = SystemRandomNumberGenerator()
    let cases: [[String]] = [["a", "b"], ["a", "b", "c"], ["a", "b", "a", "a"], ["x", "x", "y"], (1...8).map { "\($0)" }]
    for items in cases {
        for _ in 0..<2_000 {
            let out = Studio2GamesShuffle.shuffled(items, using: &rng)
            #expect(out != items)
            #expect(out.sorted() == items.sorted())
        }
    }
    // All rows the same: there is no other order.
    #expect(Studio2GamesShuffle.shuffled(["a", "a"], using: &rng) == ["a", "a"])
}

// MARK: model and pick

@MainActor
@Test func studio2GamesFinishReturnsThePickOnlyWhenReady() throws {
    let model = Studio2GamesModel()
    model.pick("sort")
    model.add()
    #expect(model.writing?.id == "sort")
    #expect(model.finish("sort") == nil)
    #expect(model.showIssues)
    model.setQuestion("sort", "从北往南")
    model.update("sort") { $0.order = ["外白渡桥", "和平饭店"] }
    #expect(!model.showIssues) // clears once the form is right
    let pick = try #require(model.finish("sort"))
    #expect(pick.gameID == "sort")
    #expect(pick.question == "从北往南")
    #expect(pick.content.order == ["外白渡桥", "和平饭店"])
    let data = try JSONEncoder().encode(pick)
    #expect(try JSONDecoder().decode(Studio2GamesPick.self, from: data) == pick)
}

@MainActor
@Test func studio2GamesOrderRowsStopAtEightAndTryIsShuffled() {
    let model = Studio2GamesModel()
    for _ in 0..<10 { model.addOrderRow("sort") }
    #expect(model.content("sort").order.count == 8)
    model.update("sort") { $0.order = ["一", "二", "三"] }
    model.startTry("sort")
    #expect(model.tryOrder != ["一", "二", "三"])
    #expect(!model.trySolved("sort"))
    model.tryOrder = ["一", "二", "三"]
    #expect(model.trySolved("sort"))
}

@MainActor
@Test func studio2GamesCorrectMarksKeepTheLimit() {
    let model = Studio2GamesModel()
    model.update("compare") { $0.options = ["a", "b", "c"] }
    model.toggleCorrect("compare", 0)
    model.toggleCorrect("compare", 1)
    model.toggleCorrect("compare", 2)
    #expect(model.content("compare").correct == [1, 2])
    model.update("qa") { $0.options = ["a", "b"] }
    model.toggleCorrect("qa", 0)
    model.toggleCorrect("qa", 1)
    #expect(model.content("qa").correct == [1])
    model.removeOption("qa", at: 0)
    #expect(model.content("qa").correct == [0])
}

@MainActor
@Test func studio2GamesModelKeepsOutcomesMarksAndCode() throws {
    let model = Studio2GamesModel()
    #expect(model.content("branch").outcomes.count == 2)
    model.addOption("branch")
    model.addOption("branch")
    model.addOption("branch") // stops at 4
    #expect(model.content("branch").options.count == 4)
    #expect(model.content("branch").outcomes.count == 4)
    model.removeOption("branch", at: 0)
    #expect(model.content("branch").outcomes.count == 3)

    model.markBarter("barter", side: 0, index: 1)
    model.markBarter("barter", side: 1, index: 0)
    #expect(model.content("barter").correct == [1, 0])
    model.removePairs("barter", at: IndexSet(integer: 0))
    #expect(model.content("barter").correct == [0, -1])

    model.update("scan") { $0.answer = " ab12 "; $0.options = ["邮筒", "钟楼"]; $0.correct = [0] }
    let pick = try #require(model.finish("scan"))
    #expect(pick.content.answer == "AB12")
}

@MainActor
@Test func studio2GamesHasChangesOnlyAfterTyping() {
    let model = Studio2GamesModel()
    #expect(!model.hasChanges)
    _ = model.content("qa") // reading a blank form is not a change
    model.update("qa") { _ in }
    #expect(!model.hasChanges)
    model.setQuestion("qa", "  ")
    #expect(!model.hasChanges)
    model.update("qa") { $0.options[0] = "一下" }
    #expect(model.hasChanges)
    let other = Studio2GamesModel()
    other.setQuestion("sort", "从北往南")
    #expect(other.hasChanges)
}

@MainActor
@Test func studio2GamesReviewStates() async {
    #expect(Studio2GamesModel(state: "search").visibleGroups.flatMap(\.games).map(\.id) == ["sort", "silentOrder"])
    #expect(Studio2GamesModel(state: "none").visibleGroups.isEmpty)
    #expect(Studio2GamesModel(state: "group").selected == "scratchCard")
    #expect(Studio2GamesModel(state: "nook").writing?.id == "qa")
    #expect(Studio2GamesModel(state: "try").mode == .tryIt)
    let loading = Studio2GamesModel(state: "loading")
    await loading.load()
    #expect(loading.phase == .loading)
    let error = Studio2GamesModel(state: "error")
    await error.load()
    #expect(error.phase == .failed)
    await error.retry()
    #expect(error.phase == .ready)
    let normal = Studio2GamesModel()
    await normal.load()
    #expect(normal.phase == .ready)
    #expect(normal.selected == "diceRoll")
}

// MARK: answers stay private

@Test func studio2GamesAnswersNeverAppearInDescriptions() {
    var c = Studio2GamesContent()
    c.answer = "绿色邮筒"
    c.options = ["秘密选项"]
    let pick = Studio2GamesPick(gameID: "typeIn", question: "颜色？", content: c)
    for text in [String(describing: c), String(reflecting: c), String(describing: pick), String(reflecting: pick), "\(pick)"] {
        #expect(!text.contains("绿色邮筒"))
        #expect(!text.contains("秘密选项"))
    }
    #expect(Mirror(reflecting: c).children.isEmpty)
}
