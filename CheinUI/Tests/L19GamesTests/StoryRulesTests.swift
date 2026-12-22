import Foundation
import Testing
@testable import L19Games

// The story rules (`L19StoryRules`): seeded D20 checks, modifiers, item gates, chapter carry-over, kill/resume and the
// narrator's queue. All pure: no global state, no clock.

private let rules = L19StoryRules(
    items: [
        L19ItemDef(id: "paw", zh: "猫爪贴纸", en: "Sticker", bonuses: ["*": 1]),
        L19ItemDef(id: "key", zh: "铜钥匙", en: "Key", bonuses: ["climb": 2]),
        L19ItemDef(id: "cake", zh: "桂花糕", en: "Cake", consumable: true),
        L19ItemDef(id: "ticket", zh: "电影票", en: "Ticket"),
    ],
    stations: [
        L19StationRule(stationID: "s1", grants: ["paw"]),
        L19StationRule(stationID: "s2", grants: ["key"]),
        L19StationRule(
            stationID: "s3", grants: ["cake"],
            check: L19Check(id: "wall", target: 12, tag: "climb", scenes: [.success: "peek", .failure: "detour", .criticalFailure: "slip"]),
            criticalBonus: "ticket"
        ),
        L19StationRule(stationID: "s4", grants: ["ticket"], requires: ["key"], consumesRequired: true),
    ],
    role: L19Role(id: "scout", bonuses: ["climb": 1])
)

private func walk(_ progress: inout L19StoryProgress, _ ids: [String]) throws {
    for id in ids {
        if rules.stations[id]?.check != nil { _ = try progress.roll(id, rules: rules) }
        try progress.complete(id, rules: rules)
    }
}

// MARK: Seeded rolls

@Test func sameSeedSameRolls() {
    let seed = L19Seed(server: "run-42")
    let a = (0..<50).map { L19Dice.d20(seed: seed, checkID: "wall", attempt: $0) }
    let b = (0..<50).map { L19Dice.d20(seed: seed, checkID: "wall", attempt: $0) }
    #expect(a == b)
    #expect(a.allSatisfy { (1...20).contains($0) })
    // Retries are new numbers, not the same one again.
    #expect(Set(a).count > 5)
}

@Test func otherSeedOtherRolls() {
    let a = (0..<20).map { L19Dice.d20(seed: L19Seed(server: "run-1"), checkID: "wall", attempt: $0) }
    let b = (0..<20).map { L19Dice.d20(seed: L19Seed(server: "run-2"), checkID: "wall", attempt: $0) }
    #expect(a != b)
}

@Test func serverSeedHashIsStableFNV1a() {
    #expect(L19Seed(server: "").value == 0xcbf2_9ce4_8422_2325)
    #expect(L19Seed(server: "a").value == 0xaf63_dc4c_8601_ec8c)
}

@Test func rollsDoNotDependOnOrder() {
    let seed = L19Seed.fixture
    let first = L19Dice.d20(seed: seed, checkID: "b", attempt: 0)
    _ = L19Dice.d20(seed: seed, checkID: "a", attempt: 0)
    #expect(L19Dice.d20(seed: seed, checkID: "b", attempt: 0) == first)
}

@Test func everyFaceComesUp() {
    let faces = Set((0..<2000).map { L19Dice.d20(seed: L19Seed.fixture, checkID: "spread", attempt: $0) })
    #expect(faces == Set(1...20))
}

// MARK: Check rule

@Test func naturalTwentyAndOneAreCritical() {
    let check = L19Check(id: "c", target: 12, tag: "climb", scenes: [.success: "peek", .failure: "detour"])
    let penalty = [L19Modifier(source: .role("tired"), value: -10)]
    let bonus = [L19Modifier(source: .item("key"), value: 30)]
    let twenty = check.resolve(natural: 20, modifiers: penalty)
    #expect(twenty.outcome == .criticalSuccess)
    #expect(twenty.scene == "peek")
    let one = check.resolve(natural: 1, modifiers: bonus)
    #expect(one.outcome == .criticalFailure)
    #expect(one.scene == "detour")
}

@Test func totalAgainstTarget() {
    let check = L19Check(id: "c", target: 12, tag: "climb")
    let mods = [L19Modifier(source: .item("key"), value: 2), L19Modifier(source: .role("scout"), value: 1)]
    let hit = check.resolve(natural: 9, modifiers: mods)
    #expect(hit.total == 12)
    #expect(hit.bonus == 3)
    #expect(hit.outcome == .success)
    #expect(check.resolve(natural: 8, modifiers: mods).outcome == .failure)
}

@Test func modifiersComeFromBackpackAndRole() {
    let check = rules.stations["s3"]!.check!
    var pack = L19Backpack(capacity: 9)
    #expect(check.modifiers(backpack: pack, rules: rules) == [L19Modifier(source: .role("scout"), value: 1)])
    pack.add("paw")
    pack.add("key")
    pack.add("key")
    pack.add("cake")
    let mods = check.modifiers(backpack: pack, rules: rules)
    // Each item counts once; the cake gives nothing to climbing.
    #expect(mods == [
        L19Modifier(source: .item("paw"), value: 1),
        L19Modifier(source: .item("key"), value: 2),
        L19Modifier(source: .role("scout"), value: 1),
    ])
}

@Test func outcomeBranchesTheStation() throws {
    // Find seeds that produce each kind of outcome on the s3 check, then check what the station gave.
    var seen: Set<L19CheckOutcome> = []
    for n in 0..<400 {
        var progress = L19StoryProgress(themeID: "t", seed: L19Seed(UInt64(n)))
        try walk(&progress, ["s1", "s2"])
        let result = try progress.roll("s3", rules: rules)
        let done = try progress.complete("s3", rules: rules)
        seen.insert(result.outcome)
        #expect(result.bonus == 4) // sticker 1 + key 2 + scout 1
        switch result.outcome {
        case .criticalSuccess:
            #expect(done.granted == ["cake", "ticket"])
            #expect(progress.scenes["s3"] == "peek")
        case .success:
            #expect(done.granted == ["cake"])
            #expect(progress.scenes["s3"] == "peek")
        case .failure:
            #expect(progress.scenes["s3"] == "detour")
        case .criticalFailure:
            #expect(progress.scenes["s3"] == "slip")
        }
    }
    #expect(seen == Set(L19CheckOutcome.allCases))
}

// MARK: Items

@Test func stationNeedsItsItem() throws {
    var progress = L19StoryProgress(themeID: "t", seed: .fixture)
    #expect(progress.gate("s4", rules: rules) == .missing(["key"]))
    #expect(throws: L19StoryError.missing(["key"])) { try progress.complete("s4", rules: rules) }
    try walk(&progress, ["s1", "s2"])
    #expect(progress.gate("s4", rules: rules) == .open)
    let done = try progress.complete("s4", rules: rules)
    #expect(done.consumed == ["key"])
    #expect(!progress.backpack.contains("key"))
    #expect(progress.gate("s4", rules: rules) == .done)
}

@Test func checkMustBeRolledBeforeCompleting() throws {
    var progress = L19StoryProgress(themeID: "t", seed: .fixture)
    #expect(throws: L19StoryError.notRolled) { try progress.complete("s3", rules: rules) }
    _ = try progress.roll("s3", rules: rules)
    try progress.complete("s3", rules: rules)
    #expect(throws: L19StoryError.alreadyDone) { try progress.roll("s3", rules: rules) }
}

@Test func consumablesAreUsedOthersAreKept() throws {
    var progress = L19StoryProgress(themeID: "t", seed: .fixture)
    try walk(&progress, ["s1", "s2", "s3"])
    #expect(throws: L19StoryError.notConsumable) { try progress.use("key", rules: rules) }
    if progress.backpack.contains("cake") {
        try progress.use("cake", rules: rules)
        #expect(!progress.backpack.contains("cake"))
    }
    #expect(throws: L19StoryError.notHeld) { try progress.use("cake", rules: rules) }
    try progress.drop("paw")
    #expect(!progress.backpack.contains("paw"))
}

@Test func fullBackpackOverflows() throws {
    var progress = L19StoryProgress(themeID: "t", seed: .fixture, capacity: 1)
    try progress.complete("s1", rules: rules)
    let done = try progress.complete("s2", rules: rules)
    #expect(done.granted.isEmpty)
    #expect(done.overflow == ["key"])
    #expect(progress.backpack.items == ["paw"])
}

// MARK: Chapters and resume

@Test func backpackCarriesAcrossChapters() throws {
    var progress = L19StoryProgress(themeID: "t", seed: .fixture)
    try walk(&progress, ["s1", "s2"])
    progress.enterChapter(1)
    #expect(progress.chapter == 1)
    #expect(progress.backpack.items == ["paw", "key"])
    // The chapter-2 station still sees the chapter-1 key.
    #expect(progress.gate("s4", rules: rules) == .open)
    #expect(progress.modifiers(for: "s3", rules: rules).map(\.value).reduce(0, +) == 4)
}

@Test func killAndResumeContinuesTheSameRun() throws {
    var straight = L19StoryProgress(themeID: "t", seed: L19Seed(server: "run-7"))
    try walk(&straight, ["s1", "s2"])
    straight.enterChapter(1)
    straight.narration.enqueue(L19NarrationTrack.lines(stationID: "s2", zh: "一\n二", en: "One\nTwo"))
    straight.narration.advance()
    straight.narration.pause()

    // Kill: only the saved data survives.
    let saved = try straight.encoded()
    var resumed = try #require(L19StoryProgress.restore(saved, themeID: "t"))
    #expect(resumed == straight)
    #expect(resumed.narration.current?.zh == "二")
    #expect(resumed.narration.paused)

    // The next roll is the one the uninterrupted run would have made.
    let a = try straight.roll("s3", rules: rules)
    let b = try resumed.roll("s3", rules: rules)
    #expect(a == b)

    // A save from another theme or format is not taken.
    #expect(L19StoryProgress.restore(saved, themeID: "other") == nil)
    #expect(L19StoryProgress.restore(Data("{}".utf8), themeID: "t") == nil)
}

@Test func resumedRollIsNotRerolled() throws {
    var progress = L19StoryProgress(themeID: "t", seed: .fixture)
    let rolled = try progress.roll("s3", rules: rules)
    let restored = try #require(L19StoryProgress.restore(try progress.encoded(), themeID: "t"))
    #expect(restored.rolls["s3"] == rolled)
    #expect(restored.attempts["wall"] == 1)
}

@MainActor
@Test func runFinishRollsOnceAndKeepsTheResult() throws {
    let run = L19StoryRun(rules: rules, progress: L19StoryProgress(themeID: "t", seed: .fixture), store: nil)
    _ = run.finish("s1")
    _ = run.finish("s2")
    let done = try #require(run.finish("s3"))
    #expect(done.check != nil)
    #expect(run.progress.attempts["wall"] == 1)
    #expect(run.finish("s3") == nil)
    #expect(run.gate("s4") == .open)
}

// MARK: Narration

@Test func narrationCarriesOnAcrossStations() {
    var track = L19NarrationTrack()
    track.enqueue(L19NarrationTrack.lines(stationID: "s1", zh: "甲\n乙", en: "A\nB"))
    track.advance()
    track.enqueue(L19NarrationTrack.lines(stationID: "s2", zh: "丙", en: "C"))
    // Re-opening a station does not queue it again.
    track.enqueue(L19NarrationTrack.lines(stationID: "s1", zh: "甲\n乙", en: "A\nB"))
    #expect(track.lines.count == 3)
    #expect(track.current?.zh == "乙")
    track.advance()
    #expect(track.current?.stationID == "s2")
    track.advance()
    #expect(track.finished)
    #expect(track.output(enabled: true) == .idle)
}

@Test func narrationPauseKeepsTheCaption() {
    var track = L19NarrationTrack()
    track.enqueue(L19NarrationTrack.lines(stationID: "s1", zh: "甲", en: "A"))
    let line = track.current!
    #expect(track.output(enabled: false) == .off)
    #expect(track.output(enabled: true) == .speak(line))
    track.pause()
    #expect(track.output(enabled: true) == .holding(line))
    track.resume()
    #expect(track.output(enabled: true) == .speak(line))
}

// MARK: Fixture world

#if DEBUG
@Test func fixtureRulesExerciseEveryRule() throws {
    let ids = ["a", "b", "c", "d", "e", "f"]
    let fixture = L19FixtureWorld.fixtureRules(stopIDs: ids)
    #expect(fixture.stations.count == ids.count)
    #expect(fixture.stations["c"]?.check?.target == 12)
    #expect(fixture.stations["d"]?.requires == ["key"])
    var progress = L19StoryProgress(themeID: "fx", seed: .fixture)
    #expect(progress.gate("d", rules: fixture) == .missing(["key"]))
    for id in ids {
        if fixture.stations[id]?.check != nil { _ = try progress.roll(id, rules: fixture) }
        try progress.complete(id, rules: fixture)
    }
    #expect(progress.done == ids)
    #expect(!progress.backpack.contains("key"))
    // The fixture seed gives testers the same climb roll on every launch.
    var again = L19StoryProgress(themeID: "fx", seed: .fixture)
    for id in ["a", "b"] { try again.complete(id, rules: fixture) }
    #expect(try again.roll("c", rules: fixture) == progress.rolls["c"])
}
#endif
