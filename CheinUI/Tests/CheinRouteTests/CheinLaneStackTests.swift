import Foundation
import Testing
@testable import CheinRoute

@Test func pushAppendsOnlyTheNewRoutes() {
    let step = CheinLanePath.plan(pushed: ["a"], next: ["a", "b"], hostCount: 3, base: 2)
    #expect(step.drop == 0)
    #expect(step.append == ["b"])
}

@Test func pushNeverDropsPagesOtherLanesPushedAboveThisOne() {
    // Topic detail (L17, base 0) pushed checkout; checkout (hosted L11) pushed one page. L17 then pushes tickets.
    let step = CheinLanePath.plan(pushed: ["checkout"], next: ["checkout", "tickets"], hostCount: 2, base: 0)
    #expect(step.drop == 0)
    #expect(step.append == ["tickets"])
}

@Test func popDropsThisLanesEntryAndEverythingAboveIt() {
    let step = CheinLanePath.plan(pushed: ["a", "b"], next: ["a"], hostCount: 5, base: 1)
    #expect(step.drop == 3)
    #expect(step.append.isEmpty)
}

@Test func replacingTheTopDropsThenAppends() {
    let step = CheinLanePath.plan(pushed: ["a", "b"], next: ["a", "c"], hostCount: 3, base: 1)
    #expect(step.drop == 1)
    #expect(step.append == ["c"])
}

@Test func unchangedPathIsANoOp() {
    let step = CheinLanePath.plan(pushed: ["a"], next: ["a"], hostCount: 4, base: 1)
    #expect(step.drop == 0)
    #expect(step.append.isEmpty)
}

@Test func systemBackTrimsTheLanePath() {
    #expect(CheinLanePath.trimmed(pushed: ["a", "b"], hostCount: 2, base: 1) == ["a"])
    #expect(CheinLanePath.trimmed(pushed: ["a", "b"], hostCount: 0, base: 1) == [])
    #expect(CheinLanePath.trimmed(pushed: ["a", "b"], hostCount: 3, base: 1) == nil)
}

/// QA-109: the root reappears (sync) before the lane path hears of the system back. The popped DM must not be pushed
/// again as a blank page; a route pushed after the pop survives.
@Test func syncAfterSystemBackFollowsThePopInsteadOfPushingAgain() {
    #expect(CheinLanePath.following(pop: [], previous: ["chat"], path: ["chat"]) == [])
    #expect(CheinLanePath.following(pop: ["a"], previous: ["a", "chat"], path: ["a", "chat", "next"]) == ["a", "next"])
    #expect(CheinLanePath.following(pop: ["a"], previous: ["a", "chat"], path: ["a"]) == ["a"])
    #expect(CheinLanePath.following(pop: [], previous: ["chat"], path: ["other"]) == ["other"])
}

/// A hosted lane pops one level at a time, whatever pushed the page below its root.
@Test func hostedPopKeepsOnlyThePagesBelow() {
    #expect(CheinLanePath.popped(["a", "b", "c"], at: 1) == ["a"])
    #expect(CheinLanePath.popped(["a", "b"], at: 0) == [])
    #expect(CheinLanePath.popped(["a"], at: 3) == ["a"])
}

/// QA-015: a lane screen that builds its own `NavigationStack` traps SwiftUI once it is shown inside another
/// lane's stack. Lanes use `CheinLaneStack` / `CheinNavigationRoot`; a raw stack is only allowed in a system sheet.
@Test func lanesNeverBuildARawNavigationStack() throws {
    let sources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources")
    let sheetOnly: Set<String> = ["CheinRoute/CheinLaneStack.swift", "L07Discord/Chrome.swift", "L03RoamLive/RoamWalkLiveView.swift",
                                  "L06Messages/PostComposeSheet.swift"]
    var offenders: [String] = []
    let files = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)
    while let file = files?.nextObject() as? URL {
        guard file.pathExtension == "swift" else { continue }
        let relative = String(file.path.dropFirst(sources.path.count + 1))
        guard !sheetOnly.contains(relative) else { continue }
        for (index, line) in try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n").enumerated() {
            let code = line.trimmingCharacters(in: .whitespaces)
            if !code.hasPrefix("//"), code.contains("NavigationStack(") || code.contains("NavigationStack {") {
                offenders.append("\(relative):\(index + 1)")
            }
        }
    }
    #expect(offenders.isEmpty, "Use CheinLaneStack / CheinNavigationRoot: \(offenders)")
}
