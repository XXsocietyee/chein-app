#if canImport(UIKit)
import CoreGraphics
import SRCore

/// 这一套外观用谁画。四套画法还没合进来，先都用预览那一份；合进来以后改成各自的名字：
/// SRPassportStardust、SRPassportPaper、SRPassportSurvival、SRPassportCyber。
enum SRPassportArtFor {
    static func make(_ look: Look, content: SRPassportContent, page: CGSize, scale: CGFloat) -> any SRPassportArt {
        switch look {
        case .stardust: SRPassportPreviewArt(content: content, page: page, scale: scale)
        case .paper: SRPassportPreviewArt(content: content, page: page, scale: scale)
        case .survival: SRPassportPreviewArt(content: content, page: page, scale: scale)
        case .cyber: SRPassportPreviewArt(content: content, page: page, scale: scale)
        }
    }
}
#endif
