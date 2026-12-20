import XCTest
@testable import QuestifyCore

final class ExternalGameLinkImportTests: XCTestCase {
    func testAllowListedHTTPSLinkPasses() {
        XCTAssertNil(ExternalGameLinkPolicy.check("https://studio.itch.io/night-walk"))
        XCTAssertNil(ExternalGameLinkPolicy.check("https://playcanv.as/p/AbCdEf/"))
        XCTAssertTrue(ExternalGameKind.webglLink.acceptsLink)
        XCTAssertTrue(ExternalGameKind.htmlPackage.acceptsPackage)
        XCTAssertEqual(ExternalGameKind.arScene.runtime, "AR")
    }

    func testRejectedLinks() {
        XCTAssertEqual(ExternalGameLinkPolicy.check("http://studio.itch.io/game"), .scheme)
        XCTAssertEqual(ExternalGameLinkPolicy.check("https://127.0.0.1/game"), .host)
        XCTAssertEqual(ExternalGameLinkPolicy.check("https://localhost/game"), .host)
        XCTAssertEqual(ExternalGameLinkPolicy.check("https://user:pass@studio.itch.io/game"), .userInfo)
        XCTAssertEqual(ExternalGameLinkPolicy.check("https://studio.itch.io:8443/game"), .port)
        XCTAssertEqual(ExternalGameLinkPolicy.check("https://studio.itch.io/../secret"), .path)
        XCTAssertEqual(ExternalGameLinkPolicy.check("https://evil.example/game"), .hostNotAllowed)
    }

    func testNavigationStaysOnTheSubmittedHost() {
        XCTAssertTrue(ExternalGameLinkPolicy.allowsNavigation(to: URL(string: "https://studio.itch.io/play")!, submittedHost: "studio.itch.io"))
        XCTAssertFalse(ExternalGameLinkPolicy.allowsNavigation(to: URL(string: "https://cdn.itch.zone/play")!, submittedHost: "studio.itch.io"))
        XCTAssertFalse(ExternalGameLinkPolicy.allowsNavigation(to: URL(string: "http://studio.itch.io/play")!, submittedHost: "studio.itch.io"))
    }

    func testHTMLFileAndStoredZipBecomeAPreviewPackage() throws {
        let html = Data("<html><body>hi</body></html>".utf8)
        let single = try ExternalGameHtmlPackageLoader.load(fileName: "riddle.html", data: html).get()
        XCTAssertEqual(single.entry, "index.html")
        XCTAssertEqual(single.files["index.html"], html)

        let zip = storedZip([
            ("Story/index.html", html),
            ("Story/game.js", Data("console.log(1)".utf8))
        ])
        let packed = try ExternalGameHtmlPackageLoader.load(fileName: "story.zip", data: zip, gameKind: .storyGame).get()
        XCTAssertEqual(packed.entry, "index.html")
        XCTAssertEqual(Set(packed.files.keys), ["index.html", "game.js"])
        XCTAssertEqual(packed.gameKind, .storyGame)
        let archive = try XCTUnwrap(ExternalGameHtmlPackageLoader.reviewArchive(packed))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: archive) as? [String: Any])
        XCTAssertNotNil(object["manifest"])
        XCTAssertNotNil(object["files"])
    }

    func testZipTraversalIsRefused() {
        let zip = storedZip([("../escape.html", Data("<html></html>".utf8))])
        XCTAssertEqual(ExternalGameHtmlPackageLoader.load(fileName: "bad.zip", data: zip).failure, .unsafePath)
    }

    private func storedZip(_ files: [(String, Data)]) -> Data {
        var out = Data()
        for (name, payload) in files {
            let nameData = Data(name.utf8)
            var local = Data()
            local.append(contentsOf: [0x50, 0x4b, 0x03, 0x04])
            local.append(contentsOf: [20, 0, 0, 0, 0, 0, 0, 0, 0, 0])
            local.append(contentsOf: u32(0))
            local.append(contentsOf: u32(UInt32(payload.count)))
            local.append(contentsOf: u32(UInt32(payload.count)))
            local.append(contentsOf: u16(UInt16(nameData.count)))
            local.append(contentsOf: [0, 0])
            local.append(nameData)
            local.append(payload)
            out.append(local)
        }
        return out
    }

    private func u16(_ value: UInt16) -> [UInt8] { [UInt8(value & 0xff), UInt8(value >> 8)] }
    private func u32(_ value: UInt32) -> [UInt8] {
        [UInt8(value & 0xff), UInt8((value >> 8) & 0xff), UInt8((value >> 16) & 0xff), UInt8(value >> 24)]
    }
}

private extension Result where Failure == ExternalGameHtmlPackageIssue {
    var failure: ExternalGameHtmlPackageIssue? {
        if case .failure(let issue) = self { return issue }
        return nil
    }
}
