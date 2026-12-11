import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Mini-program literal values for the club pages (lane vf-clubs, owner 12-11: "≥98% similar to the mini-program").
/// The shared design system (`CYDS`, re-pointed to `chengyinhub-xcx/style/tokens.wxss` by lane mp-tokens) carries the
/// token values; this helper only converts the page-level wxss literals no token covers.
/// Unit rule (same as `tokens.wxss`): `rpx → pt = rpx × screenWidth / 750`, `px → pt` 1:1.
enum ClubMP {
    /// The mini-program canvas is 750 rpx wide whatever the device.
    static let canvasWidth: CGFloat = 750
    /// Width used before a window scene exists (the 375 pt design board of the mini-program).
    static let fallbackScreenWidth: CGFloat = 375

    /// Points per rpx: screen width / 750 (0.5 on a 375 pt phone, 0.52 on 390 pt).
    static var scale: CGFloat { screenWidth / canvasWidth }

    /// The screen width in points (the shorter side), read once from the first window scene and cached.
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

    private static var cachedScreenWidth: CGFloat = 0

    /// `N rpx` in points on this screen.
    static func rpx(_ value: CGFloat) -> CGFloat { value * scale }
}
