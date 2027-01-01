#if canImport(UIKit)
import CoreGraphics
import SRCore

enum SRPassportArtFor {
    static func make(_ look: Look, content: SRPassportContent, page: CGSize, scale: CGFloat) -> any SRPassportArt {
        switch look {
        case .stardust: SRPassportStardust(content: content, page: page, scale: scale)
        case .paper: SRPassportPaper(content: content, page: page, scale: scale)
        case .survival: SRPassportSurvival(content: content, page: page, scale: scale)
        case .cyber: SRPassportCyber(content: content, page: page, scale: scale)
        }
    }
}
#endif
