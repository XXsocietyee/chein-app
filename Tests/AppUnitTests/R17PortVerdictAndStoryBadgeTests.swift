import XCTest
@testable import Questify

/// r17 #8 (c4 P1-2): the "correct" green and "wrong" red must read at 4.5:1 on every light look.
@MainActor
final class R17PortVerdictAndStoryBadgeTests: XCTestCase {
    func testEveryLightLookHasLegibleVerdictColours() {
        var lightLooks = 0
        for style in CYThemeLook.Style.allCases {
            for palette in CYThemeLook.Palette.allCases {
                let look = CYThemeLook(style: style, palette: palette)
                guard look.colors.bg.relativeLuminance > 0.18 else {
                    XCTAssertNil(look.lightVerdictSuccess, "dark looks keep their regular colours")
                    continue
                }
                lightLooks += 1
                let c = look.colors
                for verdict in [look.lightVerdictSuccess, look.lightVerdictDanger] {
                    let colour = try! XCTUnwrap(verdict)
                    XCTAssertGreaterThanOrEqual(colour.contrastRatio(against: c.bg), 4.5, "\(style) \(palette) bg")
                    XCTAssertGreaterThanOrEqual(colour.contrastRatio(against: c.card), 4.5, "\(style) \(palette) card")
                }
                XCTAssertGreaterThan(look.lightVerdictSuccess!.g, look.lightVerdictSuccess!.r, "success stays green")
                XCTAssertGreaterThan(look.lightVerdictDanger!.r, look.lightVerdictDanger!.g, "danger stays red")
            }
        }
        XCTAssertGreaterThanOrEqual(lightLooks, 6, "five light looks and kraft")
    }

    /// r17 #8: two topics may grant the same story code; each badge keeps its own "seen" key. Other medals keep theirs.
    func testStoryBadgeSeenKeyIsPerTopic() throws {
        func medal(_ json: String) throws -> ProfileBadgeSelection {
            .medal(try JSONDecoder().decode(ProfileMedal.self, from: Data(json.utf8)))
        }
        let a = try medal(#"{"badgeCode":"STORY_key","kind":"achievement","source":"story","topicId":11}"#)
        let b = try medal(#"{"badgeCode":"STORY_key","kind":"achievement","source":"story","topicId":12}"#)
        XCTAssertEqual(ObjectBadgeAlbumItem.seenKey(a), "medal.STORY_key@11")
        XCTAssertNotEqual(ObjectBadgeAlbumItem.seenKey(a), ObjectBadgeAlbumItem.seenKey(b))
        let achievement = try medal(#"{"badgeCode":"walker","kind":"achievement","topicId":11}"#)
        XCTAssertEqual(ObjectBadgeAlbumItem.seenKey(achievement), "medal.walker")
        let city = try medal(#"{"templateId":101,"kind":"city","topicId":11}"#)
        XCTAssertEqual(ObjectBadgeAlbumItem.seenKey(city), "medal.101")
    }
}
