import CheinDesign
import Foundation
import SwiftUI
import Testing

/// Review 12-22: the agreement links under login and 保存你的印章 are underlined, as `.fk-legal a` in the prototype.
@Test func legalLineUnderlinesOnlyItsLinks() throws {
    let source = try AttributedString(markdown: "继续即表示你同意 [用户协议](chein-legal://terms) 和 [隐私政策](chein-legal://privacy)")
    let line = CheinLegalLine.underliningLinks(source)
    let runs = Array(line.runs)
    let linked = runs.filter { $0.link != nil }
    #expect(linked.count == 2)
    let solid = Text.LineStyle(pattern: .solid)
    #expect(linked.allSatisfy { underline($0) == solid })
    #expect(runs.filter { $0.link == nil }.allSatisfy { underline($0) == nil })
    #expect(String(line.characters) == String(source.characters))
}

/// The SwiftUI underline of a run (UIKit has an attribute of the same name).
private func underline(_ run: AttributedString.Runs.Run) -> Text.LineStyle? {
    run.underlineStyle
}
