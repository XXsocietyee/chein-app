import Foundation
import Testing
@testable import QuestifyCore

/// T2 (wave-1224): market, backend, language and kit/look configuration resolution.
@Suite("T2 regional configuration")
struct T2RegionalConfigurationTests {
    @Test("Build market metadata fails closed", arguments: [
        (nil, RegionalConfigurationError.missingMarket), ("", .missingMarket), ("  ", .missingMarket),
        ("cn", .unsupportedMarket), ("JP", .unsupportedMarket), ("CHINA", .unsupportedMarket),
    ] as [(String?, RegionalConfigurationError)])
    func badMarkets(_ value: String?, _ error: RegionalConfigurationError) {
        #expect(throws: error) { try RegionalConfiguration.market(buildValue: value) }
    }

    @Test("Known markets resolve, whitespace tolerated")
    func goodMarkets() throws {
        #expect(try RegionalConfiguration.market(buildValue: " CN ") == .china)
        #expect(try RegionalConfiguration.market(buildValue: "US") == .unitedStates)
    }

    @Test("Backend URLs need an exact, same-market approval; an empty URL is offline")
    func backendApproval() throws {
        let approved: [RegionalMarket: Set<String>] = [.china: ["https://api.example.com"], .unitedStates: ["https://us.example.com"]]
        #expect(try RegionalConfiguration(market: .china, baseURL: "https://api.example.com", approvedBaseURLs: approved).apiConfiguration != nil)
        #expect(try RegionalConfiguration(market: .china, baseURL: "  ", approvedBaseURLs: approved).apiConfiguration == nil)
        #expect(try RegionalConfiguration(market: .china, baseURL: nil).apiConfiguration == nil)
        for url in ["https://us.example.com", "https://api.example.com/", "https://evil.api.example.com", "https://api.example.com:8443"] {
            #expect(throws: (any Error).self, "\(url)") { try RegionalConfiguration(market: .china, baseURL: url, approvedBaseURLs: approved) }
        }
    }

    @Test("API configuration refuses non-HTTPS, reserved, credentialed or traversal URLs", arguments: [
        "http://api.example.com", "https://api.example.invalid", "https://user:pw@api.example.com", "https://api.example.com?x=1",
        "https://api.example.com/#f", "https://api.example.com/a/../b", "ftp://api.example.com",
    ])
    func apiConfigurationRefuses(_ url: String) throws {
        let value = try #require(URL(string: url))
        #expect(throws: APIError.invalidConfiguration) { try APIConfiguration(baseURL: value) }
    }

    @Test("Phone contract follows the market")
    func phoneContract() throws {
        #expect(try RegionalConfiguration(market: .china).phoneContract == .chinaDomestic11Digits)
        #expect(try RegionalConfiguration(market: .unitedStates).phoneContract == .internationalE164)
    }
}

@Suite("T2 app language resolution")
struct T2AppLanguageTests {
    @Test("Device default: any zh* is Simplified Chinese, everything else English", arguments: [
        (["zh-Hans-CN"], AppLanguage.simplifiedChinese), (["zh-Hant-TW"], .simplifiedChinese), (["ZH"], .simplifiedChinese),
        (["en-US", "zh-Hans"], .english), (["ja-JP"], .english), ([], .english),
    ] as [([String], AppLanguage)])
    func deviceDefault(_ preferred: [String], _ expected: AppLanguage) {
        #expect(AppLanguage.deviceDefault(preferredLanguages: preferred) == expected)
    }

    @Test("Stored values win; unknown stored values mean System, never a guess")
    func storedValues() {
        for market in RegionalMarket.allCases {
            #expect(market.language(storedValue: "en", preferredLanguages: ["zh-Hans"]) == .english)
            #expect(market.language(storedValue: "zh-Hans", preferredLanguages: ["en"]) == .simplifiedChinese)
            #expect(market.language(storedValue: "system", preferredLanguages: ["en"]) == .system)
            #expect(market.language(storedValue: "fr", preferredLanguages: ["en"]) == .system)
            #expect(market.language(storedValue: nil, preferredLanguages: ["zh-Hans"]) == .simplifiedChinese)
            #expect(market.language(storedValue: nil, preferredLanguages: ["en"]) == .english)
        }
        #expect(RegionalMarket.china.defaultLanguage == .simplifiedChinese)
        #expect(RegionalMarket.unitedStates.defaultLanguage == .english)
    }

    @Test("Preference reads and writes the shared key without persisting the derived default")
    func preference() throws {
        let suite = "t2.language.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preference = AppLanguagePreference(defaults: defaults, market: .china, preferredLanguages: ["en-GB"])
        #expect(preference.language == .english)
        #expect(defaults.string(forKey: AppLanguage.storageKey) == nil)
        preference.select(.simplifiedChinese)
        #expect(defaults.string(forKey: AppLanguage.storageKey) == "zh-Hans")
        #expect(preference.language == .simplifiedChinese)
        #expect(AppLanguagePreference(defaults: defaults, market: nil, preferredLanguages: ["en"]).language == .simplifiedChinese)
    }

    @Test("Language identity: overrides, endonyms and Chinese detection")
    func identity() {
        #expect(AppLanguage.system.w8Override == nil)
        #expect(AppLanguage.english.w8Override == "en")
        #expect(AppLanguage.simplifiedChinese.endonym == "简体中文")
        #expect(AppLanguage.system.isChinese(systemLanguageCode: "zh-Hans"))
        #expect(!AppLanguage.system.isChinese(systemLanguageCode: "en"))
        #expect(AppLanguage.simplifiedChinese.isChinese(systemLanguageCode: "en"))
        #expect(!AppLanguage.english.isChinese(systemLanguageCode: "zh"))
    }
}

@Suite("T2 kits and looks")
struct T2KitConfigurationTests {
    @Test("Every play kit appears exactly once in the source priority, so none can be unreachable")
    func priorityCoversEveryKit() {
        #expect(PlayKitScreenKind.priority.count == PlayKitScreenKind.allCases.count)
        #expect(Set(PlayKitScreenKind.priority) == Set(PlayKitScreenKind.allCases))
    }

    @Test("Every kit has a server action family (bingo/walk excepted by design)")
    func actionsForEveryKit() {
        for kind in PlayKitScreenKind.allCases {
            #expect(PlayKitActionCatalog.actions[kind.rawValue] != nil, "\(kind)")
        }
    }

    @Test("Progress kits are never also challenges; focused stages include every challenge")
    func kitTraits() {
        for kind in PlayKitScreenKind.allCases {
            #expect(!(kind.isProgress && kind.isChallenge), "\(kind)")
            if kind.isChallenge { #expect(kind.isFocusedStage, "\(kind)") }
            #expect(PlayKitScreenKind(rawValue: kind.id) == kind)
        }
    }

    @Test("An empty segment is never complete, for any kit")
    func emptySegmentsAreIncomplete() {
        for kind in PlayKitScreenKind.allCases {
            #expect(!PlayKitScreenProjection(kind: kind, segment: .null).complete, "\(kind)")
            #expect(!PlayKitScreenProjection(kind: kind, segment: .object([:])).complete, "\(kind)")
        }
    }

    @Test("Kit options drop blank and duplicate ids and fall back to the id as the label")
    func options() {
        let rows: PlayWireValue = .array([.object(["id": .string("a"), "label": .string("甲")]), .object(["id": .string("a")]),
                                          .object(["id": .string("")]), .object(["id": .string("b"), "t": .string("乙")]),
                                          .object(["id": .string("c")]), .integer(3)])
        #expect(PlayKitOption.read(rows).map(\.id) == ["a", "b", "c"])
        #expect(PlayKitOption.read(rows).map(\.label) == ["甲", "乙", "c"])
        #expect(PlayKitOption.read(.null).isEmpty)
    }

    @Test("Pilot gate is off for every event unless a debug pilot set names it")
    func pilotGate() {
        #expect(!PlayKitPilotGate.allows(eventID: nil))
        #expect(!PlayKitPilotGate.allows(eventID: 1))
    }

    @Test("Topic look presets have unique ids and names")
    func lookPresets() {
        let presets = TopicLookStyleCopy.presets
        #expect(!presets.isEmpty)
        #expect(Set(presets.map(\.id)).count == presets.count)
        #expect(Set(presets.map(\.name)).count == presets.count)
        #expect(presets.allSatisfy { !$0.id.isEmpty && !$0.name.isEmpty })
    }
}
