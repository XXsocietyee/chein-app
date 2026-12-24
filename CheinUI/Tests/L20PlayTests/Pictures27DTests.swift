import Foundation
import Testing
@testable import L20Play

// PICTURES-27D (12-24): repairs found in the pictures of batch 27, one test per point.

// 3. play-hub's large title and play-recap's docked buttons stood at 20 pt while the cards stand at 16 pt.
@Test func paperPagesUseTheSamePageEdgeAsTheirCards() {
    #expect(PlayMeasure.edge(paper: true) == 16)
    #expect(PlayMeasure.edge(paper: false) == 16)
}

private func l20Source(_ file: String) throws -> String {
    let here = URL(fileURLWithPath: #filePath)
    let url = here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/L20Play").appendingPathComponent(file)
    return try String(contentsOf: url, encoding: .utf8)
}

private func slice(_ text: String, from start: String, to end: String) throws -> Substring {
    let a = try #require(text.range(of: start), "\(start) is missing")
    let b = try #require(text.range(of: end, range: a.upperBound..<text.endIndex), "\(end) is missing after \(start)")
    return text[a.upperBound..<b.lowerBound]
}

// 1. play-scan: the camera's dark layer was drawn inside the scroll view, which clipped it under the bar.
@Test func scanDarkLayerIsDrawnByThePageNotInsideTheScrollView() throws {
    let text = try l20Source("Arrive.swift")
    // One place draws the layer: the shared modifier.
    #expect(text.components(separatedBy: "backgroundPreferenceValue(L20PlayScanHoleKey.self)").count == 2)
    let dim = try slice(text, from: "struct L20ScanDim", to: "\n}\n")
    #expect(dim.contains("backgroundPreferenceValue(L20PlayScanHoleKey.self)"))
    #expect(dim.contains(".ignoresSafeArea()"))
    // play-scan puts it on its full-screen stack, after (outside) the scroll view.
    let scan = try slice(text, from: "struct PlayScanPage", to: "private var hasReveal")
    let scroll = try #require(scan.range(of: ".scrollBounceBehavior(.basedOnSize)"))
    #expect(scan[scroll.upperBound...].contains(".modifier(L20ScanDim())"))
    let camera = try slice(text, from: "private func camera(compact: Bool)", to: "private func round(")
    #expect(!camera.contains("L20ScanDim"))
    // play-proof's camera uses the same layer.
    let proof = try slice(text, from: "private var captureScreen", to: "private func scoring(")
    #expect(proof.contains(".modifier(L20ScanDim())"))
}

// 2. poi-challenge: 提交 while off was grey text on a grey capsule (opacity on the label and the fill apart).
@Test func playBusyButtonsDimAsOneLayerWhenOff() throws {
    for (file, start, end) in [("FidAKit.swift", "struct FidABusyButton", "private struct FidAPressStyle"),
                               ("FidEViews.swift", "struct FidEBusyButton", "struct FidEPackRays")] {
        let body = try slice(try l20Source(file), from: start, to: end)
        let dim = try #require(body.range(of: ".opacity(CheinButton.capsuleOpacity(isEnabled: enabled"), "\(start) has no kit dim")
        let group = try #require(body.range(of: ".compositingGroup()"), "\(start) dims without .compositingGroup()")
        #expect(group.upperBound <= dim.lowerBound)
        #expect(!body.contains(".opacity(enabled ?"), "\(start) still dims with its own value")
    }
}

// 4. play-lead: the squad map stood one card gap (16 pt) under the bar; PlayScreen's leading spacer added it.
@MainActor @Test func leadMapStartsRightUnderTheBar() throws {
    for state in ["leader", "not-started", "member", "broadcast", "verify"] {
        #expect(PlayLeadPage.underBar(state), "\(state) keeps a gap above its first block")
    }
    #expect(!PlayLeadPage.underBar("settle"))
    #expect(!PlayLeadPage.underBar("settled"))
    let chrome = try l20Source("Chrome.swift")
    let plain = try slice(chrome, from: "@ViewBuilder private var plainBody", to: "extension PlayScreen where Bottom == EmptyView")
    #expect(plain.contains("if largeTitle != nil || !underBar { Color.clear.frame(height: 0) }"))
    let team = try slice(try l20Source("Team.swift"), from: "struct PlayLeadPage", to: "private var settle: some View")
    #expect(team.contains(".l20UnderBar(Self.underBar(session.state))"))
    // The old per-state compensation is gone (it would now pull 核销门票 under the bar).
    #expect(!team.contains(".padding(.top, -CheinSpace.cardGap)"))
}
