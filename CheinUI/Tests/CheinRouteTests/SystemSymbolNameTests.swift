import Foundation
import Testing
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Pictures 27: 同意记录 named `doc.badge.checkmark`, which is no system symbol, so its tile was empty. Every literal
/// `systemName: "…"` and `systemImage: "…"` under CheinUI/Sources must be a name the system knows.
private let sourcesDir = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent() // CheinRouteTests
    .deletingLastPathComponent() // Tests
    .deletingLastPathComponent() // CheinUI
    .appendingPathComponent("Sources")

private struct SymbolLiteral {
    let file: String
    let line: Int
    let name: String
}

private func symbolLiterals() throws -> [SymbolLiteral] {
    // A plain literal only: no interpolation, no escapes.
    let pattern = try NSRegularExpression(pattern: #"\b(?:systemName|systemImage):\s*"([^"\\]+)""#)
    var found: [SymbolLiteral] = []
    guard let walker = FileManager.default.enumerator(at: sourcesDir, includingPropertiesForKeys: nil) else { return found }
    for case let url as URL in walker where url.pathExtension == "swift" {
        let text = try String(contentsOf: url, encoding: .utf8)
        let relative = url.path.replacingOccurrences(of: sourcesDir.path + "/", with: "")
        for (index, line) in text.components(separatedBy: "\n").enumerated() {
            let range = NSRange(line.startIndex..<line.endIndex, in: line)
            for match in pattern.matches(in: line, range: range) {
                guard let name = Range(match.range(at: 1), in: line) else { continue }
                found.append(SymbolLiteral(file: relative, line: index + 1, name: String(line[name])))
            }
        }
    }
    return found
}

private func systemKnows(_ name: String) -> Bool {
    #if canImport(UIKit)
    return UIImage(systemName: name) != nil
    #elseif canImport(AppKit)
    return NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil
    #else
    return true
    #endif
}

@Test func everyLiteralSymbolNameIsOneTheSystemKnows() throws {
    let literals = try symbolLiterals()
    #expect(literals.count > 100)
    for literal in literals where !systemKnows(literal.name) {
        Issue.record("\(literal.file):\(literal.line): \"\(literal.name)\" is not a system symbol")
    }
}

@Test func consentHistoryRowNamesARealSymbol() {
    #expect(systemKnows("checkmark.rectangle.portrait"))
}
