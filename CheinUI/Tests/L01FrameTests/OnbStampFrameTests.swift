import CoreGraphics
import Testing
@testable import L01Frame

@Test func stampCameraLayoutMatchesTheMiniProgramOnA390Frame() throws {
    let card = try #require(OnbStampGeometry.layout(width: 390, height: 844, statusBarHeight: 54, frameRatio: 0.74))
    #expect(card.screenL == 14)
    #expect(card.screenT == 106)
    #expect(card.screenW == 362)
    #expect(card.screenH == 352)
    #expect(card.frameW == 208)
    #expect(card.frameH == 260)
    #expect(card.frameL == 91)
    #expect(card.frameT == 152)
    #expect(card.shutterL == 164)
    #expect(card.shutterT == 378)
    #expect(card.shutterS == 62)
    #expect(card.backL == 26)
    #expect(card.backT == 118)
    #expect(card.reviewL == 14)
    #expect(card.reviewT == 474)
    #expect(card.reviewW == 362)
    #expect(card.cropPercent == 57)
    #expect(card.cardFrame == CGRect(x: 77, y: 46, width: 208, height: 260))
}

@Test func stampFrameRatioClampsAndPinchDamps() {
    #expect(OnbStampGeometry.clamp(0.1) == 0.4)
    #expect(OnbStampGeometry.clamp(2) == 0.9)
    #expect(OnbStampGeometry.clamp(.nan) == 0.74)
    #expect(abs(OnbStampGeometry.pinched(0.74, scale: 2) - 0.7844) < 0.000_001)
    #expect(OnbStampGeometry.layout(width: 0, height: 800, statusBarHeight: 0, frameRatio: 0.74) == nil)
}

@Test func stampCropKeepsAStrictFourByFive() {
    let square = OnbStampCropper.rect(
        imageWidth: 1000, imageHeight: 1000,
        viewportWidth: 200, viewportHeight: 250,
        frameLeft: 0, frameTop: 0, frameWidth: 200, frameHeight: 250
    )
    #expect(square?.sourceX == 100)
    #expect(square?.sourceY == 0)
    #expect(square?.sourceWidth == 800)
    #expect(square?.sourceHeight == 1000)
    #expect(square?.outputWidth == 800)
    #expect(square?.outputHeight == 1000)

    let full = OnbStampCropper.rect(
        imageWidth: 800, imageHeight: 1000,
        viewportWidth: 800, viewportHeight: 1000,
        frameLeft: 0, frameTop: 0, frameWidth: 800, frameHeight: 1000
    )
    #expect(full?.outputWidth == 800)
    #expect(full?.outputHeight == 1000)
    #expect(OnbStampCropper.rect(
        imageWidth: 0, imageHeight: 10,
        viewportWidth: 10, viewportHeight: 10,
        frameLeft: 0, frameTop: 0, frameWidth: 10, frameHeight: 10
    ) == nil)
}
