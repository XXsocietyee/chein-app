import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Mini-program literal metrics for the lane vf-templates-publish pages (owner 12-11: "≥98% similar to the
/// mini-program"). Pages use the CY components and `CYDS` tokens first (they carry the MP token values); this
/// helper only converts a page-specific `.wxss` literal no token covers: `N rpx` → points = N × screenWidth / 750,
/// `N px` → points 1:1. Same rule as `CYMP.rpx` (lane mp-tokens), kept local so these pages build on either base.
enum VFTP {
    /// The mini-program canvas is 750 rpx wide whatever the device.
    static let canvasWidth: CGFloat = 750
    /// Width used before a window scene exists (the 375 pt design board of the mini-program).
    static let fallbackScreenWidth: CGFloat = 375

    /// Points per rpx: 0.5 on a 375 pt phone, 0.52 on 390 pt, 0.5733 on 430 pt.
    static var scale: CGFloat { screenWidth / canvasWidth }

    /// `N rpx` in points on this screen.
    static func rpx(_ value: CGFloat) -> CGFloat { value * scale }
    /// `N px` in points (1:1).
    static func px(_ value: CGFloat) -> CGFloat { value }

    /// The screen width in points (shorter side), read once from the first window scene and cached.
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

    nonisolated(unsafe) private static var cachedScreenWidth: CGFloat = 0
}
