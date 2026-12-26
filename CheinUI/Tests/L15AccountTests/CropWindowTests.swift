import CoreGraphics
import Testing
@testable import L15Account

// crop: a picked photo moves to its own edges, so the window shows what is cut.

@Test func aPortraitPhotoReachesItsTop() {
    // 3:4 at 520 pt wide is 693 pt tall: the sample's fixed 110 pt stopped far below the top.
    let limit = CropWindow.pan(drawn: CGSize(width: 520, height: 693), scale: 1, window: 300)
    #expect(limit.width == 110)
    #expect(limit.height == 196.5)
}

@Test func aLandscapePhotoNeverLeavesTheWindow() {
    let limit = CropWindow.pan(drawn: CGSize(width: 520, height: 390), scale: 1, window: 300)
    #expect(limit.height == 45)
}

@Test func aWidePhotoFillsTheWindow() {
    #expect(CropWindow.width(of: CGSize(width: 4000, height: 3000), window: 300) == 520)
    // 3:1 at 520 pt would be 173 pt tall in a 300 pt window.
    #expect(CropWindow.width(of: CGSize(width: 3000, height: 1000), window: 300) == 900)
    #expect(CropWindow.pan(drawn: CGSize(width: 900, height: 300), scale: 1, window: 300).height == 0)
}

@Test func thePhotoIsNotShownLargerThanItIsCut() {
    let scale = CropWindow.largestScale(drawn: CGSize(width: 520, height: 693), window: 300)
    #expect(abs(520 * scale / 300 - 4) < 0.001)
    #expect(CropWindow.largestScale(drawn: CGSize(width: 900, height: 300), window: 300) == AccountMetrics.cropMax)
}
