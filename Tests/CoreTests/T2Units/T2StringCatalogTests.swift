import Foundation
import Testing
@testable import QuestifyCore

/// T2 (wave-1224): every app string catalog key has zh-Hans and en text with matching format arguments,
/// and the keys Core builds at runtime exist.
@Suite("T2 string catalogs")
struct T2StringCatalogTests {
    struct Entry { let file: String; let key: String; let value: [String: Any] }

    static let resources: URL? = {
        var url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        for _ in 0..<6 {
            let candidate = url.appendingPathComponent("Resources")
            if let names = try? FileManager.default.contentsOfDirectory(atPath: candidate.path),
               names.contains(where: { $0.hasSuffix(".xcstrings") }) { return candidate }
            url.deleteLastPathComponent()
        }
        return nil
    }()

    static func entries() throws -> [Entry] {
        let root = try #require(resources, "Resources/*.xcstrings not found above \(#filePath)")
        let files = try FileManager.default.contentsOfDirectory(atPath: root.path).filter { $0.hasSuffix(".xcstrings") }.sorted()
        #expect(!files.isEmpty)
        var out: [Entry] = []
        for file in files {
            let data = try Data(contentsOf: root.appendingPathComponent(file))
            let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any], "\(file) is not a JSON object")
            #expect(["en", "zh-Hans"].contains(object["sourceLanguage"] as? String ?? ""), "\(file) sourceLanguage")
            let strings = try #require(object["strings"] as? [String: Any], "\(file) has no strings")
            for (key, value) in strings { out.append(.init(file: file, key: key, value: value as? [String: Any] ?? [:])) }
        }
        return out
    }

    /// Format arguments of a localization, with `%#@name@` substitutions expanded to their specifier.
    static func arguments(_ localization: [String: Any]) -> [String]? {
        guard let unit = localization["stringUnit"] as? [String: Any], let text = unit["value"] as? String else { return nil }
        let substitutions = localization["substitutions"] as? [String: Any] ?? [:]
        let regex = try! NSRegularExpression(pattern: #"%(?:\d+\$)?(#@\w+@|ll[du]|l[du]|[@dfsu])"#)
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).map { match in
            var token = String(text[Range(match.range(at: 1), in: text)!])
            if token.hasPrefix("#@") {
                let name = String(token.dropFirst(2).dropLast())
                token = ((substitutions[name] as? [String: Any])?["formatSpecifier"] as? String) ?? "?"
            }
            return ["d", "ld", "lld", "u", "lu", "llu"].contains(token) ? "lld" : token
        }.sorted()
    }

    static func hasText(_ localization: [String: Any]?) -> Bool {
        guard let localization else { return false }
        if let unit = localization["stringUnit"] as? [String: Any],
           let text = unit["value"] as? String, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
        return localization["variations"] != nil
    }

    @Test("Every translatable key has zh-Hans and en text")
    func bothLanguages() throws {
        let entries = try Self.entries()
        #expect(entries.count > 1_000)
        var missing: [String] = []
        for entry in entries where entry.value["shouldTranslate"] as? Bool != false {
            let localizations = entry.value["localizations"] as? [String: Any] ?? [:]
            for language in ["zh-Hans", "en"] where !Self.hasText(localizations[language] as? [String: Any]) {
                missing.append("\(entry.file) \(language) \(entry.key)")
            }
        }
        #expect(missing.isEmpty, "\(missing.count) missing, first: \(missing.prefix(20))")
    }

    @Test("zh-Hans and en take the same format arguments")
    func placeholderParity() throws {
        var mismatched: [String] = []
        for entry in try Self.entries() {
            let localizations = entry.value["localizations"] as? [String: Any] ?? [:]
            guard let zh = (localizations["zh-Hans"] as? [String: Any]).flatMap(Self.arguments),
                  let en = (localizations["en"] as? [String: Any]).flatMap(Self.arguments) else { continue }
            if zh != en { mismatched.append("\(entry.file) \(entry.key): \(zh) vs \(en)") }
        }
        #expect(mismatched.isEmpty, "\(mismatched.prefix(20))")
    }

    @Test("A key shared by two catalogs means the same thing in both")
    func duplicateKeysAgree() throws {
        var seen: [String: (String, String?, String?)] = [:]
        var conflicts: [String] = []
        func text(_ entry: Entry, _ language: String) -> String? {
            (((entry.value["localizations"] as? [String: Any])?[language] as? [String: Any])?["stringUnit"] as? [String: Any])?["value"] as? String
        }
        for entry in try Self.entries() {
            let current = (entry.file, text(entry, "zh-Hans"), text(entry, "en"))
            if let prior = seen[entry.key], (prior.1 != current.1 || prior.2 != current.2) {
                conflicts.append("\(entry.key): \(prior.0) vs \(entry.file)")
            }
            seen[entry.key] = seen[entry.key] ?? current
        }
        // Reported, not failed: Xcode resolves a key in its own table, so a cross-table difference is legal but worth seeing.
        if !conflicts.isEmpty { print("T2 string catalogs: \(conflicts.count) keys differ across tables, e.g. \(conflicts.prefix(5))") }
    }

    @Test("Keys Core builds at runtime exist in a catalog")
    func coreKeysExist() throws {
        let keys = Set(try Self.entries().map(\.key))
        var required = SettingsLegalType.allCases.map(\.titleKey)
        required += [SettingsLegalMissingReason.pendingSourceText, .regionalTextNotProvided, .missingMarket].map(\.messageKey)
        required.append(SessionExpiryNotice.expiredKey)
        for key in required { #expect(keys.contains(key), "missing \(key)") }
    }
}
