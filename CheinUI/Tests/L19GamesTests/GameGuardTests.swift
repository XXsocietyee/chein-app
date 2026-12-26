import Foundation
import Testing
@testable import L19Games

private let installed = URL(fileURLWithPath: "/App.app/proto/games")
private let world = installed.appendingPathComponent("world/index.html")
private let monopoly = installed.appendingPathComponent("monopoly.html")

@Test func gamesRootIsTheBundledGamesFolder() {
    #expect(L19GamePolicy.gamesRoot(for: world)?.path == installed.path)
    #expect(L19GamePolicy.gamesRoot(for: monopoly)?.path == installed.path)
    #expect(L19GamePolicy.gamesRoot(for: URL(fileURLWithPath: "/App.app/index.html")) == nil)
    #expect(L19GamePolicy.gamesRoot(for: URL(string: "https://example.com/games/a.html")!) == nil)
}

@Test func navigationStaysOnTheBundledGameFiles() {
    let root = L19GamePolicy.gamesRoot(for: world)
    let allowed = [
        world.absoluteString,
        world.absoluteString + "?nav=go",
        monopoly.absoluteString + "?nav=arrive",
        installed.appendingPathComponent("world/assets/city/citytokyo.js").absoluteString,
        "about:blank",
        "about:srcdoc",
        "blob:file:///7d2a5d4e-0000-4000-8000-000000000000",
        "data:text/html,hi",
    ]
    for link in allowed {
        #expect(L19GamePolicy.allows(URL(string: link), gamesRoot: root), "\(link)")
    }
    let cancelled = [
        "https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js",
        "http://example.com/",
        "file:///App.app/Info.plist",
        "file:///App.app/proto/games/../secret.txt",
        "file:///App.app/proto/games-copy/monopoly.html",
        "file:///App.app/proto/games",
        "tel:10086",
        "mailto:a@example.com",
        "javascript:alert(1)",
        "vmglyph://Noto/0-255",
    ]
    for link in cancelled {
        #expect(!L19GamePolicy.allows(URL(string: link), gamesRoot: root), "\(link)")
    }
    #expect(!L19GamePolicy.allows(nil, gamesRoot: root))
    #expect(!L19GamePolicy.allows(world, gamesRoot: nil))
}

@Test func onlyTheWorldBuildGetsThreeJS() {
    #expect(L19GamePolicy.usesThree(world))
    #expect(L19GamePolicy.usesThree(URL(fileURLWithPath: "/App.app/games/world/index.html")))
    #expect(!L19GamePolicy.usesThree(monopoly))
    #expect(!L19GamePolicy.usesThree(installed.appendingPathComponent("mist.html")))
    #expect(!L19GamePolicy.usesThree(URL(string: "https://example.com/games/world/index.html")!))
}

@Test func motionIsGrantedOnlyToTheGameMainFrame() {
    #expect(L19GamePolicy.grantsMotion(frameURL: world, isMainFrame: true, game: world))
    #expect(L19GamePolicy.grantsMotion(frameURL: URL(string: world.absoluteString + "?nav=go"), isMainFrame: true, game: world))
    #expect(!L19GamePolicy.grantsMotion(frameURL: world, isMainFrame: false, game: world))
    #expect(!L19GamePolicy.grantsMotion(frameURL: monopoly, isMainFrame: true, game: world))
    #expect(!L19GamePolicy.grantsMotion(frameURL: URL(string: "about:blank"), isMainFrame: true, game: world))
    #expect(!L19GamePolicy.grantsMotion(frameURL: nil, isMainFrame: true, game: world))
}

@Test func networkRuleBlocksEveryHTTPLoad() throws {
    let rules = try #require(JSONSerialization.jsonObject(with: Data(L19GamePolicy.blockNetworkRules.utf8)) as? [[String: [String: String]]])
    #expect(rules.count == 1)
    #expect(rules.first?["trigger"]?["url-filter"] == "^https?://")
    #expect(rules.first?["action"]?["type"] == "block")
}

@Test func orientWorldUsesTheWorldTitleAndCover() {
    #expect(L19GameFile.title(for: "orient-world") == L19GameFile.title(for: "orienteering"))
    #expect(L19GameFile.cover(for: "orient-world") == L19GameFile.cover(for: "orienteering"))
}

@Test func bundledThreeJSIsTheCDNFile() throws {
    let url = try #require(L19GamePolicy.vendorURL(L19GamePolicy.threePath))
    let size = try #require(try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)
    #expect(size.intValue == 603445)
    #expect(L19GamePolicy.vendorURL("vendor/three/LICENSE") != nil)
}

@Test func onlyASecondEndSoonAfterAReloadIsAFailure() {
    let now = Date(timeIntervalSince1970: 1_000_000)
    #expect(L19GamePolicy.mayReload(now: now, last: nil))
    #expect(!L19GamePolicy.mayReload(now: now, last: now))
    #expect(!L19GamePolicy.mayReload(now: now, last: now.addingTimeInterval(-59)))
    #expect(L19GamePolicy.mayReload(now: now, last: now.addingTimeInterval(-60)))
    // the phone's clock was set back
    #expect(L19GamePolicy.mayReload(now: now, last: now.addingTimeInterval(30)))
}
