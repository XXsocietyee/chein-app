import CoreGraphics
import Foundation

/// Stamp-camera geometry from the mini-program `layout.js` / `crop.js`.
/// The viewfinder card is the prototype `.cam` (inset 14, height 352, shutter 62 on a 390-wide frame).
/// The crop is that card's centered 4:5 frame, cover-mapped onto the photo. Nothing here talks to a server.
enum OnbStampGeometry {
    static let protoWidth: CGFloat = 390
    static let defaultRatio: CGFloat = 0.74
    static let minRatio: CGFloat = 0.4
    static let maxRatio: CGFloat = 0.9
    /// `.cam` shadow `0 18px 44px rgba(0,0,0,.7)`.
    static let cardShadowY: CGFloat = 18
    static let cardShadowBlur: CGFloat = 44

    static func clamp(_ value: CGFloat) -> CGFloat {
        let ratio = value.isFinite ? value : defaultRatio
        return min(maxRatio, max(minRatio, ratio))
    }

    /// Pinch damping from `index.js`: `ratio * (1 + (scale - 1) * 0.06)`.
    static func pinched(_ ratio: CGFloat, scale: CGFloat) -> CGFloat {
        clamp(ratio * (1 + (scale - 1) * 0.06))
    }

    static func layout(width: CGFloat, height: CGFloat, statusBarHeight: CGFloat, frameRatio: CGFloat) -> OnbStampLayout? {
        guard width.isFinite, height.isFinite, width > 0, height > 0 else { return nil }
        let status = max(0, statusBarHeight.isFinite ? statusBarHeight : 0)
        let k = width / protoWidth
        let inset = jsRound(14 * k)
        let screenT = max(jsRound(96 * k), status + 52)
        let screenL = inset
        let screenW = max(4, width - inset * 2)
        let screenH = max(160, min(jsRound(352 * k), height - screenT - jsRound(24 * k)))
        let screenB = screenT + screenH
        let safeRatio = clamp(frameRatio)
        let rawFrameW = min(screenW * safeRatio, (screenH / 1.25) * safeRatio)
        let frameW = max(4, floor(rawFrameW / 4) * 4)
        let frameH = (frameW / 4) * 5
        let shutterS = jsRound(62 * k)
        return OnbStampLayout(
            screenL: screenL,
            screenT: screenT,
            screenW: screenW,
            screenH: screenH,
            frameL: jsRound(screenL + (screenW - frameW) / 2),
            frameT: jsRound(screenT + (screenH - frameH) / 2),
            frameW: frameW,
            frameH: frameH,
            shutterL: jsRound(width / 2 - shutterS / 2),
            shutterT: jsRound(screenB - jsRound(18 * k) - shutterS),
            shutterS: shutterS,
            backL: screenL + jsRound(12 * k),
            backT: screenT + jsRound(12 * k),
            reviewL: screenL,
            reviewT: screenB + jsRound(16 * k),
            reviewW: screenW
        )
    }

    /// `Math.round` for positive values: half away from zero.
    private static func jsRound(_ value: CGFloat) -> CGFloat {
        value.rounded(.toNearestOrAwayFromZero)
    }
}

struct OnbStampLayout: Equatable, Sendable {
    var screenL: CGFloat
    var screenT: CGFloat
    var screenW: CGFloat
    var screenH: CGFloat
    var frameL: CGFloat
    var frameT: CGFloat
    var frameW: CGFloat
    var frameH: CGFloat
    var shutterL: CGFloat
    var shutterT: CGFloat
    var shutterS: CGFloat
    var backL: CGFloat
    var backT: CGFloat
    var reviewL: CGFloat
    var reviewT: CGFloat
    var reviewW: CGFloat

    /// `cropScaleLabel`: `round(frameW / screenW * 100)`.
    var cropPercent: Int {
        guard screenW > 0 else { return 0 }
        return Int((frameW / screenW * 100).rounded(.toNearestOrAwayFromZero))
    }

    /// Frame inside the viewfinder card. `crop.js` subtracts the card origin.
    var cardFrame: CGRect {
        CGRect(x: frameL - screenL, y: frameT - screenT, width: frameW, height: frameH)
    }

    var cardSize: CGSize { CGSize(width: screenW, height: screenH) }
}

struct OnbStampCrop: Equatable, Sendable {
    var sourceX: CGFloat
    var sourceY: CGFloat
    var sourceWidth: CGFloat
    var sourceHeight: CGFloat
    var outputWidth: CGFloat
    var outputHeight: CGFloat
}

enum OnbStampCropper {
    /// Cover-map the oriented photo into the viewfinder and cut the 4:5 frame.
    /// Returns nil when `crop.js` would throw.
    static func rect(
        imageWidth: CGFloat,
        imageHeight: CGFloat,
        viewportWidth: CGFloat,
        viewportHeight: CGFloat,
        frameLeft: CGFloat,
        frameTop: CGFloat,
        frameWidth: CGFloat,
        frameHeight: CGFloat
    ) -> OnbStampCrop? {
        let numbers = [imageWidth, imageHeight, viewportWidth, viewportHeight, frameWidth, frameHeight]
        guard numbers.allSatisfy({ $0.isFinite && $0 > 0 }), frameLeft.isFinite, frameTop.isFinite else { return nil }
        let scale = max(viewportWidth / imageWidth, viewportHeight / imageHeight)
        let renderedWidth = imageWidth * scale
        let renderedHeight = imageHeight * scale
        let offsetLeft = (viewportWidth - renderedWidth) / 2
        let offsetTop = (viewportHeight - renderedHeight) / 2
        var sourceX = clamp((frameLeft - offsetLeft) / scale, 0, imageWidth)
        var sourceY = clamp((frameTop - offsetTop) / scale, 0, imageHeight)
        let sourceRight = clamp((frameLeft + frameWidth - offsetLeft) / scale, 0, imageWidth)
        let sourceBottom = clamp((frameTop + frameHeight - offsetTop) / scale, 0, imageHeight)
        var sourceWidth = sourceRight - sourceX
        var sourceHeight = sourceBottom - sourceY
        guard sourceWidth > 0, sourceHeight > 0 else { return nil }
        let targetRatio: CGFloat = 4 / 5
        if sourceWidth / sourceHeight > targetRatio {
            let adjustedWidth = sourceHeight * targetRatio
            sourceX += (sourceWidth - adjustedWidth) / 2
            sourceWidth = adjustedWidth
        } else if sourceWidth / sourceHeight < targetRatio {
            let adjustedHeight = sourceWidth / targetRatio
            sourceY += (sourceHeight - adjustedHeight) / 2
            sourceHeight = adjustedHeight
        }
        let outputWidth = max(4, floor(sourceWidth / 4) * 4)
        return OnbStampCrop(
            sourceX: sourceX,
            sourceY: sourceY,
            sourceWidth: sourceWidth,
            sourceHeight: sourceHeight,
            outputWidth: outputWidth,
            outputHeight: outputWidth * 5 / 4
        )
    }

    private static func clamp(_ value: CGFloat, _ minValue: CGFloat, _ maxValue: CGFloat) -> CGFloat {
        min(maxValue, max(minValue, value))
    }
}
