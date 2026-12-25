import CoreGraphics
import SwiftUI
import Testing
@testable import CheinAssets

// ui-1 point 11: CheinAssets has no test target of its own; L01FrameTests is the nearest one that depends on it.
// These read the bundled drawings through `CheinVectorFile` (the reader `CheinVectorArt` draws from).

@MainActor @Test func theFigureReadsAsThirtyOneShapesInsideItsFrame() throws {
    let drawing = try #require(CheinVectorFile.drawing("empty/empty_state_figure.svg"))
    #expect(drawing.size.width == 150.375)
    #expect(drawing.size.height == 180)
    #expect(drawing.shapes.count == 31)
    let frame = CGRect(origin: .zero, size: drawing.size).insetBy(dx: -0.5, dy: -0.5)
    for shape in drawing.shapes {
        let box = shape.path.cgPath.boundingBoxOfPath
        #expect(!box.isEmpty)
        #expect(frame.contains(box))
    }
}

@MainActor @Test func theGroundReadsAsOneShapeInsideItsFrame() throws {
    let drawing = try #require(CheinVectorFile.drawing("empty/empty_state_bg.svg"))
    #expect(drawing.size.width == 260)
    #expect(drawing.size.height == 249.85)
    #expect(drawing.shapes.count == 1)
    let box = try #require(drawing.shapes.first).path.cgPath.boundingBoxOfPath
    #expect(!box.isEmpty)
    #expect(CGRect(origin: .zero, size: drawing.size).contains(box))
}

@MainActor @Test func pathDataReadsEveryCommandTheDrawingsUse() {
    // M, L, H, V, C, Z and a relative command, packed as the files pack them (no space before a minus or a letter).
    let path = CheinVectorFile.path("M10 10L20 10H30V20C30 25 25 30 20 30l-10-10Z")
    let box = path.cgPath.boundingBoxOfPath
    #expect(abs(box.minX - 10) < 0.001)
    #expect(abs(box.minY - 10) < 0.001)
    #expect(abs(box.maxX - 30) < 0.001)
    #expect(abs(box.maxY - 30) < 0.001)
}

@MainActor @Test func aFileWithoutAViewBoxReadsAsNothing() {
    #expect(CheinVectorFile.read("<svg><path d=\"M0 0L1 1Z\" fill=\"white\"/></svg>") == nil)
    #expect(CheinVectorFile.drawing("empty/missing.svg") == nil)
}
