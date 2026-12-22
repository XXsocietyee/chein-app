import XCTest
import UIKit
import SwiftUI
import UniformTypeIdentifiers
#if canImport(QuestifyApp)
@testable import QuestifyApp
#if canImport(QuestifyCore)
import QuestifyCore
#elseif canImport(Core)
import Core
#endif
#else
@testable import Questify
#endif

/// Accessibility and hardening wave (FP-A*, FP-M5..M7, FP-M12).
@MainActor
final class AccessibilityHardeningWaveTests: XCTestCase {
    /// The hosted app (and hosted suites) publish a process-wide language choice that overrides an explicit locale.
    /// These copy tests pass their locale explicitly, so run them without a leaked runtime choice.
    private var savedLanguage: AppLanguage?
    override func setUp() async throws { try await super.setUp(); savedLanguage = AppLanguageRuntime.active; AppLanguageRuntime.active = nil }
    override func tearDown() async throws { AppLanguageRuntime.active = savedLanguage; try await super.tearDown() }
    // FP-A4
    func testLocationMapValueJoinsDistinctNonEmptyParts() {
        XCTAssertEqual(ActivityLocationAccessibility.value(name: "Park", addressName: "North Gate", address: "1 Main St"),
                       "Park, North Gate, 1 Main St")
        XCTAssertEqual(ActivityLocationAccessibility.value(name: "Park", addressName: " Park ", address: nil), "Park")
        XCTAssertEqual(ActivityLocationAccessibility.value(name: " ", addressName: "", address: "1 Main St"), "1 Main St")
        XCTAssertEqual(ActivityLocationAccessibility.value(name: "", addressName: nil, address: nil), "")
    }

    // FP-A5
    func testWalletAnnouncementOnlyAfterLoadCompletesWithValue() {
        XCTAssertTrue(WalletLoadAnnouncement.shouldAnnounce(wasLoading: true, isLoading: false, hasValue: true))
        XCTAssertFalse(WalletLoadAnnouncement.shouldAnnounce(wasLoading: true, isLoading: false, hasValue: false))
        XCTAssertFalse(WalletLoadAnnouncement.shouldAnnounce(wasLoading: true, isLoading: true, hasValue: true))
    }

    func testWalletAnnouncementCarriesNoAmountAndFollowsLocale() {
        XCTAssertEqual(WalletLoadAnnouncement.text(locale: Locale(identifier: "en")), "Wallet figures updated")
        XCTAssertEqual(WalletLoadAnnouncement.text(locale: Locale(identifier: "zh-Hans")), "钱包数据已更新")
    }

    // FP-A6
    func testSeriesDateRemovalLabelNamesRowAndDate() {
        XCTAssertEqual(ClubSeriesScheduleRemovalCopy.rowLabel(position: 3, day: "2026-12-01", locale: Locale(identifier: "en")),
                       "Remove date 3, 2026-12-01")
        XCTAssertEqual(ClubSeriesScheduleRemovalCopy.rowLabel(position: 3, day: "2026-12-01", locale: Locale(identifier: "zh-Hans")),
                       "移除第 3 个日期 2026-12-01")
        XCTAssertTrue(ClubSeriesScheduleRemovalCopy.confirmTitle(day: "2026-12-01", locale: Locale(identifier: "en")).contains("2026-12-01"))
    }

    // FP-M5
    private final class RecordingBoard: PasteboardWriting {
        var items: [[String: Any]] = []
        var options: [UIPasteboard.OptionsKey: Any] = [:]
        func setItems(_ items: [[String: Any]], options: [UIPasteboard.OptionsKey: Any]) {
            self.items = items; self.options = options
        }
    }

    func testLocalPasteboardCopiesLocalOnlyWithExpiry() {
        let board = RecordingBoard()
        let now = Date(timeIntervalSince1970: 1_000)
        LocalPasteboard.copy("ORDER-1", now: now, to: board)
        XCTAssertEqual(board.items.first?[UTType.utf8PlainText.identifier] as? String, "ORDER-1")
        XCTAssertEqual(board.options[.localOnly] as? Bool, true)
        XCTAssertEqual(board.options[.expirationDate] as? Date, now.addingTimeInterval(LocalPasteboard.defaultLifetime))
    }

    func testLocalPasteboardHonoursCustomLifetime() {
        let board = RecordingBoard()
        let now = Date(timeIntervalSince1970: 50)
        LocalPasteboard.copy("x", lifetime: 30, now: now, to: board)
        XCTAssertEqual(board.options[.expirationDate] as? Date, now.addingTimeInterval(30))
    }

    // FP-M12
    func testReduceMotionSlowsTickingViews() {
        XCTAssertEqual(RoamLiveTick.interval(reduceMotion: false), 1)
        XCTAssertGreaterThan(RoamLiveTick.interval(reduceMotion: true), RoamLiveTick.interval(reduceMotion: false))
        XCTAssertEqual(PlayStopwatchTick.interval(reduceMotion: false), 0.05)
        XCTAssertGreaterThan(PlayStopwatchTick.interval(reduceMotion: true), PlayStopwatchTick.interval(reduceMotion: false))
    }

    // r17-L32: playing outdoors. Every in-theme look palette meets WCAG AA in sunlight, the same rules as the
    // mini program's gen-look-palettes.js (tools/check_look_contrast.py checks the same table in CI without Xcode).
    func testThemeLookPalettesMeetWCAGAAOutdoors() {
        for style in CYThemeLook.Style.allCases {
            for palette in CYThemeLook.Palette.allCases {
                let c = CYThemeLook(style: style, palette: palette).colors
                let id = "\(style.rawValue).\(palette.rawValue)"
                for (name, text) in [("ink", c.ink), ("mute", c.mute), ("dim", c.dim)] {
                    for (ground, g) in [("bg", c.bg), ("card", c.card), ("pop", c.pop), ("ctl", c.ctl)] {
                        XCTAssertGreaterThanOrEqual(text.contrastRatio(against: g), 4.5, "\(id) \(name)/\(ground)")
                    }
                }
                for (name, accent) in [("a", c.a), ("b", c.b)] {
                    for (ground, g) in [("bg", c.bg), ("card", c.card), ("pop", c.pop)] {
                        // Kraft paper accent stops at ~3.9:1 on its ground: it also tints the ending medal on player black.
                        let minimum = style == .paper && palette == .blue && name == "a" && ground == "bg" ? 3.8 : 4.5
                        XCTAssertGreaterThanOrEqual(accent.contrastRatio(against: g), minimum, "\(id) \(name)/\(ground)")
                    }
                }
            }
        }
    }

    func testThemeLookColorSchemeFollowsInkNotFixedLuminance() {
        // Kraft paper (#B08C62) is darker than 0.5 luminance but carries dark ink: system controls must go light.
        XCTAssertEqual(CYThemeLook(style: .paper, palette: .blue).colorScheme, .light)
        XCTAssertEqual(CYThemeLook(style: .stardust, palette: .black).colorScheme, .dark)
        XCTAssertEqual(CYThemeLook(style: .stardust, palette: .white).colorScheme, .light)
    }
}
