import XCTest
import SwiftUI
import UIKit
@testable import Questify

/// G10-looks: `/api/play/nodes` `look` → `PlayThemeLookTokens` → `CYThemeLook` → the story surface tokens
/// (MP pages/play/look-tokens.wxss, utils/theme-look.js `normalizeLook`, utils/story-font.js).
@MainActor final class G10StoryLookTests: XCTestCase {
    private func result(_ extra: String = "", topicID: Int = 71) throws -> PlayNodesResult {
        let raw = #"{"topicId":\#(topicID),"playable":true,"nodes":[{"nodeId":1}],"chapters":[]\#(extra)}"#
        return try JSONDecoder().decode(PlayNodesResult.self, from: Data(raw.utf8))
    }

    private func surface(_ extra: String) throws -> CYStorySurface {
        let facts = PlayThemePresentationFacts.resolve(result: try result(extra), reader: nil)
        return try XCTUnwrap(CYStorySurface(look: facts?.look))
    }

    private final class Reader: PlayThemePresentationReading {
        var stored: PlayThemePresentationFacts?
        init(_ stored: PlayThemePresentationFacts?) { self.stored = stored }
        func facts(topicID: Int) -> PlayThemePresentationFacts? { topicID == 71 ? stored : nil }
    }

    // MARK: The play page's own response carries the look (no session reader needed)

    func testLookStringFromNodesPaintsTheStorySurface() throws {
        let paper = try surface(#","look":"{\"style\":\"PAPER\"}""#)
        XCTAssertEqual(paper.bg, CYRGB(hex: 0x1C1A18))
        XCTAssertEqual(paper.ink, CYRGB(hex: 0xEEE6D2))
        XCTAssertEqual(paper.mute, CYRGB(hex: 0xBDB299))
        XCTAssertEqual(paper.accent, CYRGB(hex: 0xD9A93F))
        XCTAssertEqual(paper.card, CYRGB(hex: 0x2A2724))
        XCTAssertEqual(paper.control, CYRGB(hex: 0x3A3631))
        XCTAssertEqual(paper.scheme, .dark)
        XCTAssertEqual(paper.face, .hand)
    }

    func testEachStyleDefaultPaletteMatchesLookTokens() throws {
        let stardust = try surface(#","look":{"style":"STARDUST"}"#)
        XCTAssertEqual(stardust.bg, CYRGB(hex: 0x0A0A0A))
        XCTAssertEqual(stardust.ink, CYRGB(hex: 0xF2F2F0))
        XCTAssertEqual(stardust.accent, CYRGB(hex: 0xE9E2D0))
        XCTAssertEqual(stardust.card, CYRGB(hex: 0x1D1D1C))
        let survival = try surface(#","look":{"style":"SURVIVAL"}"#)
        XCTAssertEqual(survival.bg, CYRGB(hex: 0x0E1012))
        XCTAssertEqual(survival.ink, CYRGB(hex: 0xE4E7E9))
        XCTAssertEqual(survival.accent, CYRGB(hex: 0xA99BFF)) // r17-L25: the mini-program look-tokens value
        XCTAssertEqual(survival.card, CYRGB(hex: 0x1F2123))
        let cyber = try surface(#","look":{"style":"CYBER"}"#)
        XCTAssertEqual(cyber.bg, CYRGB(hex: 0x0B0B0F))
        XCTAssertEqual(cyber.ink, CYRGB(hex: 0xECEBE4))
        XCTAssertEqual(cyber.accent, CYRGB(hex: 0xF3E600))
        XCTAssertEqual(cyber.card, CYRGB(hex: 0x1D1D20))
    }

    func testLightPalettesFlipTheSchemeAndInk() throws {
        let paper = try surface(#","look":"{\"style\":\"PAPER\",\"palette\":\"YELLOW\",\"storyFont\":\"SONG\"}""#)
        XCTAssertEqual(paper.bg, CYRGB(hex: 0xE4D0A6))
        XCTAssertEqual(paper.ink, CYRGB(hex: 0x2E2416))
        XCTAssertEqual(paper.accent, CYRGB(hex: 0x8A2B1C))
        XCTAssertEqual(paper.card, CYRGB(hex: 0xEAD8B2))
        XCTAssertEqual(paper.scheme, .light)
        XCTAssertEqual(paper.face, .song)
        let white = try surface(#","look":{"style":"stardust","palette":"white"}"#)
        XCTAssertEqual(white.bg, CYRGB(hex: 0xF5F6F8))
        XCTAssertEqual(white.ink, CYRGB(hex: 0x111318))
        XCTAssertEqual(white.scheme, .light)
    }

    func testCyberNeonParamChangesTheAccent() throws {
        let cyber = try surface(#","look":{"style":"CYBER","params":{"neon":"CYAN_PINK"},"storyFont":"BOLD"}"#)
        XCTAssertEqual(cyber.accent, CYRGB(hex: 0x2DE2E6))
        XCTAssertEqual(cyber.face, .bold)
        let red = try surface(#","look":{"style":"CYBER","params":{"neon":"RED_CYAN"}}"#)
        XCTAssertEqual(red.accent, CYRGB(hex: 0xFF2E4C))
    }

    /// theme-look.js:99-101: a look with no (or an unknown) style is STARDUST; an absent or empty look is legacy.
    func testNormalizeLookFallbacks() throws {
        let unknown = try surface(#","look":{"style":"NOPE","storyFont":"comic"}"#)
        XCTAssertEqual(unknown.bg, CYRGB(hex: 0x0A0A0A))
        XCTAssertEqual(unknown.face, .hand)
        let legacyKey = try surface(#","look_json":{"style":"CYBER"}"#)
        XCTAssertEqual(legacyKey.bg, CYRGB(hex: 0x0B0B0F))
        XCTAssertNil(PlayThemePresentationFacts.resolve(result: try result(), reader: nil)?.look)
        XCTAssertNil(PlayThemePresentationFacts.resolve(result: try result(#","look":"""#), reader: nil)?.look)
        XCTAssertNil(CYStorySurface(look: nil))
        XCTAssertNil(PlayThemePresentationFacts.resolve(result: nil, reader: nil))
    }

    /// play-look.js:55-57: a look that names no palette keeps each chapter's own atmosphere palette.
    func testLookWithoutPaletteTakesTheChapterPalette() throws {
        let facts = PlayThemePresentationFacts.resolve(result: try result(#","look":{"style":"SURVIVAL"}"#), reader: nil)
        let look = try XCTUnwrap(facts?.look)
        XCTAssertFalse(look.paletteSet)
        let red = try XCTUnwrap(CYStorySurface(look: look.resolved(chapterPalette: "RED")))
        XCTAssertEqual(red.bg, CYRGB(hex: 0x1C0A0A))
        XCTAssertEqual(red.accent, CYRGB(hex: 0x7FE6C4))
        let fixed = PlayThemePresentationFacts.resolve(result: try result(#","look":{"style":"SURVIVAL","palette":"BLUE"}"#), reader: nil)
        let blue = try XCTUnwrap(CYStorySurface(look: fixed?.look?.resolved(chapterPalette: "RED")))
        XCTAssertEqual(blue.bg, CYRGB(hex: 0x111A14))
    }

    // MARK: Response first, session reader only as a fill

    func testResponseLookWinsOverTheSessionReader() throws {
        var stale = PlayThemePresentationFacts()
        stale.look = CYThemeLook(style: .cyber)
        stale.aiGenerated = true
        stale.productType = 2
        let reader = Reader(stale)
        let own = PlayThemePresentationFacts.resolve(result: try result(#","look":{"style":"PAPER"}"#), reader: reader)
        XCTAssertEqual(own?.look?.style, .paper)
        XCTAssertEqual(own?.aiGenerated, true)
        XCTAssertEqual(own?.productType, 2)
        let filled = PlayThemePresentationFacts.resolve(result: try result(), reader: reader)
        XCTAssertEqual(filled?.look?.style, .cyber)
        let other = PlayThemePresentationFacts.resolve(result: try result(topicID: 72), reader: reader)
        XCTAssertNil(other?.look)
    }

    func testReaderCannotLeakPresentationAcrossReleasesOrAccounts() throws {
        var owner = PlayThemeFactsStore.Owner(accountID: 7, epoch: 1)
        let store = PlayThemeFactsStore { owner }
        store.accept(try result(#","publishedConfigVersion":2,"look":{"style":"PAPER"},"topicAiGenerated":true,"productType":1,"topicCover":"https://example.com/2.jpg""#))
        let same = PlayThemePresentationFacts.resolve(result: try result(#","publishedConfigVersion":2"#), reader: store)
        XCTAssertEqual(same?.look?.style, .paper)
        XCTAssertEqual(same?.aiGenerated, true)
        XCTAssertEqual(same?.productType, 1)
        XCTAssertNotNil(same?.coverURL)
        for extra in ["", #","publishedConfigVersion":3"#, #","publishedConfigVersion":2,"contentSnapshotVersion":2"#] {
            let other = PlayThemePresentationFacts.resolve(result: try result(extra), reader: store)
            XCTAssertNil(other?.look)
            XCTAssertNil(other?.productType)
            XCTAssertNil(other?.coverURL)
            XCTAssertEqual(other?.aiGenerated, false)
        }
        owner = .init(accountID: 8, epoch: 2)
        XCTAssertNil(store.facts(topicID: 71))
    }

    func testAllGameSectionsResolveEveryThemeSkin() {
        let kinds = PlayKitScreenKind.allCases
        XCTAssertTrue(kinds.allSatisfy { NativeGameKits.covers($0) })
        let sections = Set(PlayClientCapabilities.gameSections(nativeGames: true))
        var skins = Dictionary(uniqueKeysWithValues: kinds.map {
            ("game." + $0.rawValue.lowercased(), NativeGameSkin.name(for: $0))
        })
        skins["game.hangman"] = .qadark
        XCTAssertEqual(Set(skins.keys), sections)
        for style in CYThemeLook.Style.allCases {
            let look = CYThemeLook(style: style)
            for (section, name) in skins {
                let skin = NativeGameSkin.resolve(name, look: look)
                let context = "\(style.rawValue) \(section)"
                XCTAssertEqual(skin.bg, look.colors.bg, context)
                XCTAssertEqual(skin.ink, look.colors.ink, context)
                XCTAssertEqual(skin.accent, look.colors.a, context)
                XCTAssertEqual(skin.ok, NativeGameSkin.success, context)
                XCTAssertNotEqual(skin.ink, skin.bg, context)
            }
        }
    }

    func testCreatorKeepsDraftIdentityWhenNativeGamesAreDisabled() throws {
        for enabled in [true, false] {
            let items = TemplateGameplayPickerSheet.catalogItems(current: .manual, nativeGames: enabled)
            for id in ["barter", "mixer"] {
                let item = try XCTUnwrap(items.first { $0.id == id })
                XCTAssertEqual(item.isInfoOnly, !enabled)
                if enabled { XCTAssertEqual(item.payload, .namedSection(id)) }
            }
            XCTAssertEqual(items.first { $0.id == "sort" }?.isInfoOnly, false)
        }
    }

    func testServerFactsMapOneToOne() throws {
        let nodes = try result(#","topicAiGenerated":true,"productType":1,"look":{"style":"PAPER","transition":"INK","storyFont":"KAI"}"#)
        let facts = PlayThemePresentationFacts(server: nodes.themeFacts)
        XCTAssertTrue(facts.aiGenerated)
        XCTAssertEqual(facts.productType, 1)
        XCTAssertTrue(facts.skipsCardPack)
        XCTAssertEqual(facts.look?.transition, "INK")
        XCTAssertEqual(facts.look?.storyFont, "KAI")
        let tokens = try XCTUnwrap(nodes.themeFacts.look)
        XCTAssertEqual(CYThemeLook(tokens: tokens), facts.look)
    }

    // MARK: Story font and the 「[手写]」 paragraph

    func testStoryFontFaces() {
        XCTAssertEqual(CYStoryFont.face(storyFont: "SONG", hand: false), .song)
        XCTAssertEqual(CYStoryFont.face(storyFont: "kai", hand: false), .kai)
        XCTAssertEqual(CYStoryFont.face(storyFont: " HEI ", hand: false), .hei)
        XCTAssertEqual(CYStoryFont.face(storyFont: "BOLD", hand: false), .bold)
        XCTAssertEqual(CYStoryFont.face(storyFont: nil, hand: false), .hand)
        XCTAssertEqual(CYStoryFont.face(storyFont: "COMIC", hand: false), .hand)
    }

    /// index.wxss:1879 `.cy-story-note`: a 「[手写]」 paragraph is always the hand face, whatever the route font.
    func testHandParagraphIgnoresTheRouteFont() throws {
        for font in ["HAND", "SONG", "KAI", "HEI", "BOLD"] {
            XCTAssertEqual(CYStoryFont.face(storyFont: font, hand: true), .hand, font)
        }
        let song = try surface(#","look":{"style":"PAPER","storyFont":"SONG"}"#)
        XCTAssertEqual(song.face(hand: false), .song)
        XCTAssertEqual(song.face(hand: true), .hand)
    }

    func testFontCandidatesFollowAvailability() {
        XCTAssertEqual(CYStoryFont.installedName(.song, available: { $0 == "STSong" }), "STSong")
        XCTAssertEqual(CYStoryFont.installedName(.song, available: { _ in true }), "Songti SC")
        XCTAssertEqual(CYStoryFont.installedName(.kai, available: { _ in true }), "Kaiti SC")
        XCTAssertEqual(CYStoryFont.installedName(.hand, available: { _ in true }), "LongCang-Regular")
        XCTAssertNil(CYStoryFont.installedName(.kai, available: { _ in false }))
        XCTAssertNil(CYStoryFont.installedName(.hei, available: { _ in true }))
        XCTAssertNil(CYStoryFont.installedName(.bold, available: { _ in true }))
    }

    /// cloud-1209 cjk-serif: the bundled CJK faces are registered (UIAppFonts) and close the story-font lists.
    func testBundledCJKFacesLoadAndCascade() {
        for name in [CYCJKFace.serifRegular, CYCJKFace.serifBold, CYCJKFace.wenKai] {
            XCTAssertNotNil(UIFont(name: name, size: 17), name)
        }
        XCTAssertEqual(CYStoryFont.installedName(.hand, available: { $0 == CYCJKFace.wenKai }), CYCJKFace.wenKai)
        XCTAssertEqual(CYStoryFont.installedName(.song, available: { $0 == CYCJKFace.serifRegular }), CYCJKFace.serifRegular)
        let runs = CYCJKText.runs("\u{7B2C} 2 \u{7AE0}")
        XCTAssertEqual(runs.map { $0.text }, ["\u{7B2C}", " 2 ", "\u{7AE0}"])
        XCTAssertEqual(runs.map { $0.cjk }, [true, false, true])
        let paper = CYThemeLook(style: "PAPER")
        XCTAssertEqual(paper?.cjkFace(.reading, bold: false), CYCJKFace.wenKai)
        XCTAssertEqual(paper?.cjkFace(.title, bold: true), CYCJKFace.serifBold)
        XCTAssertNil(CYThemeLook(style: "CYBER")?.cjkFace(.title, bold: true))
    }

    // MARK: Story column (index.wxss:445, 1685-1689)

    func testStoryColumnMetrics() {
        XCTAssertEqual(CYStoryMetrics.bodySize, 17)
        XCTAssertEqual(CYStoryMetrics.lineHeightMultiple, 1.95)
        XCTAssertEqual(CYStoryMetrics.paragraphGap, 24)
        let insets = CYStoryMetrics.textInsets(page: 16)
        XCTAssertEqual(insets.leading, 32)
        XCTAssertEqual(insets.trailing, 16)
        let wide = CYStoryMetrics.textInsets(page: 64)
        XCTAssertEqual(wide.leading, 0)
        XCTAssertEqual(wide.trailing, 0)
    }

    func testSurvivalStoryTextCarriesAShade() throws {
        let facts = PlayThemePresentationFacts.resolve(result: try result(#","look":{"style":"SURVIVAL"}"#), reader: nil)
        XCTAssertTrue(CYStoryShade.applies(facts?.look))
        XCTAssertFalse(CYStoryShade.applies(CYThemeLook(style: .paper)))
        XCTAssertFalse(CYStoryShade.applies(nil))
    }
}
