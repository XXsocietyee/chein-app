import CoreGraphics
import Foundation
import ImageIO
import Testing
import CheinRoute
@testable import L01Frame

private struct OnbRGB {
    var r: UInt8
    var g: UInt8
    var b: UInt8
    var isRed: Bool { r > 200 && g < 60 && b < 60 }
    var isGreen: Bool { g > 200 && r < 60 && b < 60 }
    var isBlue: Bool { b > 200 && r < 60 && g < 60 }
}

/// An image filled with `paint(context, width, height)` in Core Graphics coordinates (y up).
private func onbImage(width: Int, height: Int, paint: (CGContext, CGFloat, CGFloat) -> Void) -> CGImage? {
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
          let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
    paint(context, CGFloat(width), CGFloat(height))
    return context.makeImage()
}

/// Pixel at (x, y) counted from the image's top-left.
private func onbPixel(_ image: CGImage, x: Int, y: Int) -> OnbRGB {
    let width = image.width
    let height = image.height
    var bytes = [UInt8](repeating: 0, count: width * height * 4)
    bytes.withUnsafeMutableBytes { raw in
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width * 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    }
    let i = (y * width + x) * 4
    return OnbRGB(r: bytes[i], g: bytes[i + 1], b: bytes[i + 2])
}

private let onbRed = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
private let onbGreen = CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1)
private let onbBlue = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)

/// A viewfinder whose 4:5 frame fills the whole card.
private func onbFullFrame(width: CGFloat, height: CGFloat) -> OnbStampLayout {
    OnbStampLayout(
        screenL: 0, screenT: 0, screenW: width, screenH: height,
        frameL: 0, frameT: 0, frameW: width, frameH: height,
        shutterL: 0, shutterT: 0, shutterS: 0,
        backL: 0, backT: 0, reviewL: 0, reviewT: 0, reviewW: width
    )
}

@Test func stampPhotoCropKeepsTheTopOfThePhotoOnTop() throws {
    // top half red, bottom half blue (Core Graphics y runs up)
    let photo = try #require(onbImage(width: 40, height: 50) { context, w, h in
        context.setFillColor(onbBlue)
        context.fill(CGRect(x: 0, y: 0, width: w, height: h / 2))
        context.setFillColor(onbRed)
        context.fill(CGRect(x: 0, y: h / 2, width: w, height: h / 2))
    })
    let stamp = try #require(OnbStampRender.crop(photo, layout: onbFullFrame(width: 40, height: 50)))
    #expect(stamp.width == 40)
    #expect(stamp.height == 50)
    #expect(onbPixel(stamp, x: 20, y: 5).isRed)
    #expect(onbPixel(stamp, x: 20, y: 45).isBlue)
}

@Test func stampPhotoCropCutsTheCentredFrameOutOfAWidePhoto() throws {
    // 80 × 50: left quarter red, middle half green, right quarter blue → the 4:5 cover crop is the green middle
    let photo = try #require(onbImage(width: 80, height: 50) { context, _, h in
        context.setFillColor(onbRed)
        context.fill(CGRect(x: 0, y: 0, width: 20, height: h))
        context.setFillColor(onbGreen)
        context.fill(CGRect(x: 20, y: 0, width: 40, height: h))
        context.setFillColor(onbBlue)
        context.fill(CGRect(x: 60, y: 0, width: 20, height: h))
    })
    let stamp = try #require(OnbStampRender.crop(photo, layout: onbFullFrame(width: 40, height: 50)))
    #expect(stamp.width == 40)
    #expect(stamp.height == 50)
    #expect(onbPixel(stamp, x: 2, y: 25).isGreen)
    #expect(onbPixel(stamp, x: 37, y: 25).isGreen)
}

@Test func stampPhotoCropFollowsTheViewfinderFrame() throws {
    // The 390-wide layout: the frame is 208 × 260 at (77, 46) inside a 362 × 352 card.
    let card = try #require(OnbStampGeometry.layout(width: 390, height: 844, statusBarHeight: 54, frameRatio: 0.74))
    let photo = try #require(onbImage(width: 362, height: 352) { context, w, h in
        context.setFillColor(onbBlue)
        context.fill(CGRect(x: 0, y: 0, width: w, height: h))
        // the frame area (top-left origin 77, 46) painted red: CG y = 352 - 46 - 260 = 46
        context.setFillColor(onbRed)
        context.fill(CGRect(x: 77, y: 46, width: 208, height: 260))
    })
    let stamp = try #require(OnbStampRender.crop(photo, layout: card))
    #expect(stamp.width == 208)
    #expect(stamp.height == 260)
    #expect(onbPixel(stamp, x: 3, y: 3).isRed)
    #expect(onbPixel(stamp, x: 204, y: 256).isRed)
}

@Test func stampPhotoCropCapsTheOutputWidth() throws {
    let photo = try #require(onbImage(width: 800, height: 1000) { context, w, h in
        context.setFillColor(onbGreen)
        context.fill(CGRect(x: 0, y: 0, width: w, height: h))
    })
    let stamp = try #require(OnbStampRender.crop(photo, layout: onbFullFrame(width: 800, height: 1000), maxOutputWidth: 402))
    #expect(stamp.width == 400)
    #expect(stamp.height == 500)
    #expect(onbPixel(stamp, x: 200, y: 250).isGreen)
}

@Test func stampPhotoJPEGCarriesNoLocation() throws {
    let photo = try #require(onbImage(width: 40, height: 50) { context, w, h in
        context.setFillColor(onbRed)
        context.fill(CGRect(x: 0, y: 0, width: w, height: h))
    })
    let jpeg = try #require(OnbStampRender.jpeg(photo))
    #expect(jpeg.count > 4)
    #expect(jpeg[jpeg.startIndex] == 0xFF)
    #expect(jpeg[jpeg.startIndex + 1] == 0xD8)
    let source = try #require(CGImageSourceCreateWithData(jpeg as CFData, nil))
    let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
    #expect(properties[kCGImagePropertyGPSDictionary] == nil)
    #expect(properties[kCGImagePropertyPixelWidth] as? Int == 40)
    #expect(properties[kCGImagePropertyPixelHeight] as? Int == 50)
}

@Test func stampPhotoStaysOnThePhone() throws {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("onb-stamp-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = OnbStampStore(directory: directory)
    #expect(store.load() == nil)
    let first = Data([0xFF, 0xD8, 0x01, 0xFF, 0xD9])
    let url = try store.save(first)
    #expect(url == store.fileURL)
    #expect(store.load() == first)
    let second = Data([0xFF, 0xD8, 0x02, 0xFF, 0xD9])
    try store.save(second)
    #expect(store.load() == second)
    #expect(throws: (any Error).self) { try store.save(Data()) }
    store.remove()
    #expect(store.load() == nil)
}

@Test func onbStampIsNativeWhenLive() {
    // Signed-in / live sessions render the native stamp camera; the old mapping stays for guests and the host.
    #expect(CheinSessionPage.nativeWhenLive.contains("onb-stamp"))
    #expect(CheinSessionPage.path(for: "onb-stamp") == "subpackageP3/pages/stamp-camera/index/index")
    #expect(L01Frame.pages.contains { $0.id == "onb-stamp" })
}
