import SRCore
import SRSkins

/// Keep the shell's controls opaque even over photographs. Only the fill changes
/// when the draft isn't ready. SwiftUI supplies the disabled accessibility trait.
public struct QZBoardPaint: Sendable {
    public let surface: RGBA, ink: RGBA, mark: RGBA, wire: RGBA

    public init(_ skin: Skin) {
        if skin.look.choiceStyle == .dot {
            let page = QZChoiceDotPage.of(skin, 1)
            surface = page.ground
            ink = page.ink
            mark = QZChoiceDotPage.stop(skin)
            wire = page.ink
        } else {
            let slip = QZChoiceBambooInk(skin)
            surface = slip.sheet
            ink = Self.readable(slip.deep, on: slip.sheet)
            mark = slip.glow
            wire = slip.wire
        }
    }

    public static func confirm(_ skin: Skin, active: Bool) -> (fill: RGBA, ink: RGBA) {
        let fill = active ? skin.proceed.fill : skin.control
        return (fill, readable(active ? skin.proceed.ink : skin.deep, on: fill))
    }

    private static func readable(_ preferred: RGBA, on fill: RGBA) -> RGBA {
        if QZChoiceDotPage.contrast(preferred, fill) >= 4.5 { return preferred }
        let dark = RGBA(0), light = RGBA(0xffffff)
        return QZChoiceDotPage.contrast(dark, fill) > QZChoiceDotPage.contrast(light, fill) ? dark : light
    }
}
