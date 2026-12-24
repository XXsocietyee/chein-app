#if canImport(UIKit)
import CheinAssets
import Metal
import UIKit

/// 从后台交回来的那一张。
struct SRSceneReliefPrint: @unchecked Sendable { let texture: MTLTexture? }

/// 底细那一张（SRSceneRelief）搬到显卡上：红是多亮，绿是多湿，蓝是多像缝。一兆多一点，在后台做一次。
/// 大图还没到就先拿包里的小图做：亮处糊一点，没有缝。
struct SRSceneReliefMap: @unchecked Sendable {
    private let pictures: [CGImage], layers: [SRScenePictures.Layer], wet: CGImage?, device: MTLDevice
    /// 用的是不是大图。
    let isWhole: Bool

    @MainActor init?(_ scene: SRScenePictures.Scene, device: MTLDevice) {
        self.device = device
        if let all = SRSceneShown.ground(scene), all.count == scene.layers.count { pictures = all; layers = scene.layers; isWhole = true }
        else if let small = CheinAssets.uiImage(scene.small)?.cgImage { pictures = [small]; layers = [SRScenePictures.Layer(top: 0, height: SRScenePictures.height, shift: 0)]; isWhole = false }
        else { return nil }
        wet = scene.puddles.flatMap { CheinAssets.uiImage($0)?.cgImage }
    }

    /// 费一点时间，别在主线程叫。
    func texture() -> MTLTexture? {
        let w = SRSceneRelief.width, h = SRSceneRelief.height, k = Double(h) / SRScenePictures.height
        // 画布的原点在左下角，图的行数从上往下数。
        let boxes = layers.map { CGRect(x: 0, y: Double(h) - ($0.top + $0.height) * k, width: Double(w), height: $0.height * k) }
        guard let light = Self.grey(w, h, Array(zip(pictures, boxes))),
              let water = Self.grey(w, h, wet.map { [($0, CGRect(x: 0, y: 0, width: w, height: h))] } ?? []) else { return nil }
        let seams = isWhole ? SRSceneRelief.seams(light, width: w, height: h) : [UInt8](repeating: 0, count: w * h)
        var bytes = [UInt8](repeating: 255, count: w * h * 4)
        for i in 0..<(w * h) { bytes[i * 4] = light[i]; bytes[i * 4 + 1] = water[i]; bytes[i * 4 + 2] = seams[i] }
        return Self.make(device, bytes, width: w, height: h)
    }

    /// 什么都还没做好时顶着的一个点：整块地一样亮。
    static func flat(_ device: MTLDevice, light: Double) -> MTLTexture? { make(device, [UInt8(min(255, max(0, light * 255))), 0, 0, 255], width: 1, height: 1) }

    private static func make(_ device: MTLDevice, _ bytes: [UInt8], width w: Int, height h: Int) -> MTLTexture? {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: w, height: h, mipmapped: false)
        d.usage = .shaderRead
        guard let out = device.makeTexture(descriptor: d) else { return nil }
        out.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: bytes, bytesPerRow: w * 4)
        return out
    }

    /// 黑底上画几张图，只留明暗。白的、带透明的图画出来就是它的透明度。
    private static func grey(_ w: Int, _ h: Int, _ all: [(CGImage, CGRect)]) -> [UInt8]? {
        guard let space = CGColorSpace(name: CGColorSpace.genericGrayGamma2_2),
              let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: space, bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        context.setFillColor(gray: 0, alpha: 1); context.fill(CGRect(x: 0, y: 0, width: w, height: h))
        context.interpolationQuality = .medium
        for (image, box) in all { context.draw(image, in: box) }
        guard let data = context.data else { return nil }
        return Array(UnsafeRawBufferPointer(start: data, count: w * h))
    }
}
#endif
