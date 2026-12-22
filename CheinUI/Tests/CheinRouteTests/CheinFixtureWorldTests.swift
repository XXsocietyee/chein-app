#if DEBUG
import Foundation
import Testing
@testable import CheinRoute

/// F11: the DEBUG fixture world loader (`--fixture-world`, `--fixture-role`, `--fixture-domains`) and the per-domain
/// files under handoff/fixtures/.
private let fixturesDir = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent() // CheinRouteTests
    .deletingLastPathComponent() // Tests
    .deletingLastPathComponent() // CheinUI
    .deletingLastPathComponent() // repo root
    .appendingPathComponent("handoff/fixtures")

@Suite struct CheinFixtureWorldTests {

@MainActor @Test func fixtureWorldIsOffWithoutTheArgument() {
    #expect(!CheinFixtureWorld.requested(["App"]))
    #expect(CheinFixtureWorld.requested(["App", "--fixture-world"]))
    var called = false
    let loaded = CheinFixtureInstall.run(arguments: ["App", "--fixture-role", "director"], bundle: .main) { _, _ in called = true }
    #expect(loaded.isEmpty)
    #expect(!called)
}

@Test func roleArgumentParsesAndDefaultsToMember() {
    #expect(CheinFixtureWorld.role(["App", "--fixture-world"]) == .member)
    #expect(CheinFixtureWorld.role(["App", "--fixture-world", "--fixture-role", "director"]) == .director)
    #expect(CheinFixtureWorld.role(["App", "--fixture-role", "MERCHANT"]) == .merchant)
    #expect(CheinFixtureWorld.role(["App", "--fixture-role", "leader"]) == .leader)
    #expect(CheinFixtureWorld.role(["App", "--fixture-role", "boss"]) == .member)
    // A flag right after is not a value.
    #expect(CheinFixtureWorld.role(["App", "--fixture-role", "--fixture-world"]) == .member)
    #expect(CheinFixtureWorld.role(["App", "--fixture-role"]) == .member)
}

@Test func domainsArgumentLimitsTheSwap() {
    #expect(CheinFixtureWorld.domains(["App"]) == Set(CheinFixtureDomain.allCases))
    #expect(CheinFixtureWorld.domains(["App", "--fixture-domains", "clubs, Orders,nope"]) == [.clubs, .orders])
    #expect(CheinFixtureWorld.domains(["App", "--fixture-domains", "nope"]).isEmpty)
}

@Test func roleBlockOverridesTheTopLevel() throws {
    let json = Data(#"{"title":"base","count":2,"roles":{"director":{"title":"office","extra":[1,2,3]}}}"#.utf8)
    let member = try CheinFixtureWorld.document(json: json, role: .member)
    #expect(member.str("title") == "base")
    #expect(member["roles"] == nil)
    #expect(member.str("role") == "member")
    #expect(member.list("extra").isEmpty)
    let director = try CheinFixtureWorld.document(json: json, role: .director)
    #expect(director.str("title") == "office")
    #expect(director.int("count") == 2)
    #expect(director.list("extra").count == 3)
    #expect(director.str("role") == "director")
}

@Test func nodeAccessorsAreLenient() throws {
    let node = try CheinFixtureNode(json: Data(#"{"n":3,"f":2.5,"s":"7","b":true,"c":{"zh":"你好","en":"Hi"},"z":"仅中文","l":["a",1]}"#.utf8))
    #expect(node.int("n") == 3)
    #expect(node.str("n") == "3")
    #expect(node.double("f") == 2.5)
    #expect(node.int("s") == 7)
    #expect(node.bool("b"))
    #expect(node.str("b") == "true")
    #expect(node.int("b") == 1)
    #expect(node.copy("c").en == "Hi")
    #expect(node.copy("c").zh == "你好")
    #expect(node.copy("z").en == "仅中文")
    #expect(node.strings("l") == ["a", "1"])
    #expect(node.optStr("missing") == nil)
    #expect(node.int("missing", 9) == 9)
    #expect(throws: CheinFixtureError.notAnObject) { try CheinFixtureWorld.document(json: Data("[1]".utf8), role: .member) }
    #expect(throws: CheinFixtureError.malformed) { try CheinFixtureNode(json: Data("{".utf8)) }
}

@Test func everyDomainHasAValidFileForEveryRole() throws {
    for domain in CheinFixtureDomain.allCases {
        let url = fixturesDir.appendingPathComponent("\(domain.fileName).json")
        let data = try Data(contentsOf: url)
        for role in CheinFixtureRole.allCases {
            let doc = try CheinFixtureWorld.document(json: data, role: role)
            #expect(doc.str("role") == role.rawValue, "\(domain) \(role)")
            #expect(doc.keys.count > 1, "\(domain) has data")
        }
    }
}

/// Public repo: fixture files must hold invented data only (no phone numbers, no real hosts).
@Test func fixtureFilesHoldNoRealContactData() throws {
    let files = try FileManager.default.contentsOfDirectory(at: fixturesDir, includingPropertiesForKeys: nil)
        .filter { $0.pathExtension == "json" }
    #expect(files.count >= CheinFixtureDomain.allCases.count)
    let phone = try NSRegularExpression(pattern: #"(?<!\d)1[3-9]\d{9}(?!\d)"#)
    let url = try NSRegularExpression(pattern: #"https?://([A-Za-z0-9.-]+)"#)
    for file in files {
        let text = try String(contentsOf: file, encoding: .utf8)
        let all = NSRange(text.startIndex..., in: text)
        #expect(phone.firstMatch(in: text, range: all) == nil, "\(file.lastPathComponent) has an unmasked phone number")
        for match in url.matches(in: text, range: all) {
            guard let r = Range(match.range(at: 1), in: text) else { continue }
            let host = String(text[r])
            #expect(host == "example.com" || host.hasSuffix(".example.com") || host == "example.org", "\(file.lastPathComponent): \(host)")
        }
    }
}

@MainActor @Test func installLoadsOnlyRequestedDomainsFromABundle() throws {
    // A throwaway bundle directory holding two domain files.
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("fixture-world-\(UUID().uuidString).bundle")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    try Data(#"{"a":1,"roles":{"leader":{"a":2}}}"#.utf8).write(to: dir.appendingPathComponent("fixture-clubs-1224.json"))
    try Data(#"{"b":1}"#.utf8).write(to: dir.appendingPathComponent("fixture-orders-1224.json"))
    let bundle = try #require(Bundle(url: dir))
    var seen: [CheinFixtureDomain: Int] = [:]
    let all = CheinFixtureInstall.run(arguments: ["App", "--fixture-world", "--fixture-role", "leader"], bundle: bundle) { d, doc in
        seen[d] = doc.int("a", doc.int("b"))
    }
    #expect(all == [.clubs, .orders])
    #expect(seen[.clubs] == 2)
    #expect(seen[.orders] == 1)
    seen = [:]
    let some = CheinFixtureInstall.run(arguments: ["App", "--fixture-world", "--fixture-domains", "orders"], bundle: bundle) { d, _ in seen[d] = 1 }
    #expect(some == [.orders])
    #expect(seen.keys.sorted { $0.rawValue < $1.rawValue } == [.orders])
}
}
#endif
