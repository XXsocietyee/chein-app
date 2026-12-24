#if canImport(UIKit)
import UIKit

/// 全 App 一份。进场、骰子的光、染色都问它几倍。
@MainActor enum SRSharpness {
    private static let key = "story.sharp"
    private static var now = SRSharp(step: UserDefaults.standard.integer(forKey: key))
    static func scale(_ screen: CGFloat) -> CGFloat { CGFloat(now.scale(Double(screen))) }
    static func frame(at seconds: Double) { if now.frame(at: seconds) { UserDefaults.standard.set(now.step, forKey: key) } }
}
extension UIView {
    /// 画之前叫：和现在这一档不一样才改，不白白重新要画布。
    @MainActor func sharpen() {
        guard let window else { return }
        let want = SRSharpness.scale(window.screen.scale)
        if abs(contentScaleFactor - want) > 0.01 { contentScaleFactor = want }
    }
}
#endif
