#if canImport(UIKit)
import CoreGraphics
import Metal
import UIKit

/// 宠物此刻的那一格图，搬到显卡上：影子要它的轮廓，身上的光要它的颜色。
/// 图早就解好码了，这里只在换了一格的时候缩成 256 见方（身上的光要看清一缕一缕的毛，用 512）画一次；一块画布、三张贴图轮着用，不每帧新建。
@MainActor final class SRWinPetPicture {
    private struct Key: Equatable { var image: ObjectIdentifier, unit: CGRect, alpha: Double }
    private let context: CGContext, textures: [MTLTexture], shape: SRPetShape, side: Int
    private var index = 0, keys: [Key]?, needsLevels = false
    var texture: MTLTexture { textures[index] }

    /// levels：要不要一层层缩小的图。影子要，身上的光只看原大的那张。
    init?(device: MTLDevice, shape: SRPetShape, side: Int = 256, levels: Bool = true) {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: side, height: side, mipmapped: levels)
        d.usage = .shaderRead; d.storageMode = .shared
        let made = (0..<3).compactMap { _ in device.makeTexture(descriptor: d) }
        guard made.count == 3, let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                                       bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        self.context = context; textures = made; self.shape = shape; self.side = side
        context.interpolationQuality = .medium
    }

    /// 换了一格就重画；没换什么都不做。
    func update(_ layers: [SRPetPlayer.Layer]) {
        let now = layers.map { Key(image: ObjectIdentifier($0.image), unit: $0.unit, alpha: $0.alpha) }
        guard now != keys else { return }
        keys = now
        let side = CGFloat(side), all = CGRect(x: 0, y: 0, width: side, height: side)
        context.setAlpha(1); context.clear(all)
        for l in layers {
            let w = CGFloat(l.image.width), h = CGFloat(l.image.height)
            guard let one = l.image.cropping(to: CGRect(x: l.unit.minX * w, y: l.unit.minY * h, width: l.unit.width * w, height: l.unit.height * h).integral) else { continue }
            // 这张贴图一律是放宽的那种格子，旧格子的图画在正中间
            let inner = l.cell == .wide ? all : { let q = SRPetCell.wide.inner; return CGRect(x: q.x * side, y: q.y * side, width: q.width * side, height: q.height * side) }()
            context.setAlpha(CGFloat(l.alpha)); context.draw(one, in: inner)
        }
        if layers.isEmpty {
            context.setFillColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1)
            for o in SRWinPetPose.stand(shape) { context.fillEllipse(in: CGRect(x: (o.u - o.ru) * side, y: (o.v - o.rv) * side, width: o.ru * 2 * side, height: o.rv * 2 * side)) }
        }
        guard let data = context.data else { return }
        index = (index + 1) % textures.count   // 上一张显卡可能还在读
        texture.replace(region: MTLRegionMake2D(0, 0, self.side, self.side), mipmapLevel: 0, withBytes: data, bytesPerRow: context.bytesPerRow)
        needsLevels = texture.mipmapLevelCount > 1
    }

    /// 离光越远影子越糊，靠一层层缩小的图。要在画之前叫。
    func prepare(_ buffer: MTLCommandBuffer) {
        guard needsLevels, let blit = buffer.makeBlitCommandEncoder() else { return }
        needsLevels = false
        blit.generateMipmaps(for: texture); blit.endEncoding()
    }
}
#endif
