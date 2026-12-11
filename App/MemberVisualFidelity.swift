import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Lane vf-member (12-11): mini-program literals that no `CYDS` token covers on the member pages
/// (`subpackageMember/**`). Unit rule from the MP: pt = rpx × screenWidth / 750; px = pt.
/// Values are read from the page `.wxss` files and quoted next to each call site.
enum MemberVF {
    /// The mini-program canvas is 750 rpx wide on every device.
    private static let canvasWidth: CGFloat = 750
    /// The MP design board (375 pt) before a window scene exists.
    private static let fallbackScreenWidth: CGFloat = 375
    private static var cachedScreenWidth: CGFloat = 0

    /// The screen's shorter side in points, read once from the first window scene.
    static var screenWidth: CGFloat {
        if cachedScreenWidth > 0 { return cachedScreenWidth }
        #if canImport(UIKit)
        if Thread.isMainThread {
            let width = MainActor.assumeIsolated { () -> CGFloat in
                let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
                guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return 0 }
                let bounds = scene.screen.bounds
                return min(bounds.width, bounds.height)
            }
            if width > 0 {
                cachedScreenWidth = width
                return width
            }
        }
        #endif
        return fallbackScreenWidth
    }

    /// `N rpx` in points on this screen (0.5 pt per rpx on a 375 pt phone).
    static func rpx(_ value: CGFloat) -> CGFloat { value * screenWidth / canvasWidth }

    /// An MP `rgba(r, g, b, a)` / `#RRGGBB` literal.
    static func rgba(_ red: Double, _ green: Double, _ blue: Double, _ alpha: Double = 1) -> Color {
        Color(.sRGB, red: red / 255, green: green / 255, blue: blue / 255, opacity: alpha)
    }

}
