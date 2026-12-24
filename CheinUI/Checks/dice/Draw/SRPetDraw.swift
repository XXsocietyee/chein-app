// 只给画图用，不进产品。画图的机器没有显卡，SpriteKit 和 Metal 画出来是空白，这里换成二维画布来画。
// 位置、大小、弯多少、第几格、毛飞到哪，全从正式代码的 Logic/ 里问，这里不另写数。
import ImageIO
import SwiftUI
@testable import L22StoryRun

/// 动作图从本机文件夹读：PET_SHEETS 里的 <宠物>-<动作>.webp。
@MainActor enum SRPetDrawSheets {
    private static var cells: [String: CGImage] = [:], sheets: [String: CGImage] = [:]
    static func sheet(_ pet: DGPet, _ clip: DGPetClip) -> CGImage? {
        let name = "\(pet.rawValue)-\(clip.rawValue)"
        if let old = sheets[name] { return old }
        guard let folder = ProcessInfo.processInfo.environment["PET_SHEETS"],
              let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: folder).appendingPathComponent(name + ".webp") as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        sheets[name] = image
        return image
    }
    static func cell(_ pet: DGPet, _ clip: DGPetClip, frame: Int) -> CGImage? {
        let name = "\(pet.rawValue)-\(clip.rawValue)-\(frame)"
        if let old = cells[name] { return old }
        guard let image = sheet(pet, clip) else { return nil }
        let r = SRPetSheet.info(clip).rect(frame: frame, imageWidth: image.width, imageHeight: image.height)
        let one = image.cropping(to: CGRect(x: r.x, y: r.y, width: r.width, height: r.height))
        cells[name] = one
        return one
    }
}

/// 这一刻的样子：画它要的全在这里。
struct SRPetDrawPose {
    struct Layer { var clip: DGPetClip, frame: Int, alpha: Double }
    var pet: DGPet, camera: DGCamera, place: SRPetPlace, body: SRPetBody, isFlipped = false
    var layers: [Layer], puffs = SRPetPuffs(), wet = 0.0, time = 0.0, line: String?
}

/// 宠物替身：影子、倒影、按网格贴的那一格、飞着的毛。换掉的只有 SRPetCanvas 和 SRPetSoftView。
struct SRPetDrawView: View {
    let pose: SRPetDrawPose
    var top = 60.0
    @State private var size = CGSize(width: 120, height: 46)

    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { c, _ in
                shadow(c); reflect(c)
                for l in pose.layers {
                    guard let image = SRPetDrawSheets.cell(pose.pet, l.clip, frame: l.frame) else { missing(c); continue }
                    var layer = c
                    layer.opacity *= l.alpha
                    layer.drawLayer { warp(Image(decorative: image, scale: 1), .of(width: Double(image.width), height: Double(image.height)), $0) }
                }
                puffs(c)
            }
            if let line = pose.line {
                let at = SRPetPlace.bubble(head: pose.place.head, width: size.width, height: size.height, screen: pose.camera.width, top: top)
                SRPetBubble(text: line, tail: at.tail).frame(maxWidth: 270).fixedSize()
                    .background { GeometryReader { g in Color.clear.onChange(of: g.size, initial: true) { _, now in size = now } } }
                    .position(x: at.x, y: at.y)
            }
        }
        .frame(width: pose.camera.width, height: pose.camera.height, alignment: .topLeading)
    }

    /// 没找到图：画个粉框，不装作有。
    private func missing(_ c: GraphicsContext) {
        let t = pose.place.touch
        c.stroke(Path(CGRect(x: t.x, y: t.y, width: t.width, height: t.height)), with: .color(.pink), lineWidth: 3)
    }
    private func shadow(_ c: GraphicsContext) {
        let s = pose.place.shadow
        guard pose.place.shadowAlpha > 0, s.width > 0 else { return }
        var d = c
        d.opacity *= pose.place.shadowAlpha
        d.translateBy(x: s.x + s.width / 2, y: s.y + s.height / 2); d.scaleBy(x: s.width / 2, y: s.height / 2)
        d.fill(Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)),
               with: .radialGradient(Gradient(stops: [.init(color: .black, location: 0), .init(color: .black.opacity(0.45), location: 0.45), .init(color: .clear, location: 1)]), center: .zero, startRadius: 0, endRadius: 1))
    }
    private func puffs(_ c: GraphicsContext) {
        for one in pose.puffs.all {
            let q = SRPetPuffs.look(one, camera: pose.camera), color = SRGroundRGB(hex: one.color).color
            guard q.width > 0 else { continue }
            var d = c
            d.opacity *= q.alpha
            d.fill(Path(ellipseIn: CGRect(x: q.x - q.width / 2, y: q.y - q.width / 2, width: q.width, height: q.width)),
                   with: .radialGradient(Gradient(stops: [.init(color: color, location: 0), .init(color: color.opacity(0.55), location: 0.35), .init(color: color.opacity(0), location: 1)]), center: CGPoint(x: q.x, y: q.y), startRadius: 0, endRadius: q.width / 2))
        }
    }

    /// 一格图拆成 14×14 块，每块两个三角，各自拉到网上那三点去。
    private func warp(_ image: Image, _ kind: SRPetCell, _ c: GraphicsContext) {
        let p = pose.place.cell, w = p.width * kind.across, h = p.height * kind.up, cell = CGRect(x: p.x + (p.width - w) / 2, y: p.y + (p.height - h) / 2, width: w, height: h)
        let n = SRPetMesh.count, from = SRPetMesh.rest, to = SRPetMesh.points(pose.body, flipped: pose.isFlipped, cell: kind)
        // 源图上的点，和它该去的屏幕上的点。网是从左下往上数的。
        func source(_ i: Int) -> CGPoint { CGPoint(x: Double(from[i].x) * cell.width, y: (1 - Double(from[i].y)) * cell.height) }
        func target(_ i: Int) -> CGPoint {
            let x = Double(to[i].x)
            return CGPoint(x: cell.minX + (pose.isFlipped ? 1 - x : x) * cell.width, y: cell.minY + (1 - Double(to[i].y)) * cell.height)
        }
        for j in 0..<n {
            for i in 0..<n {
                let a = j * (n + 1) + i, b = a + 1, d = a + n + 1, e = d + 1
                for three in [[a, b, d], [e, d, b]] {
                    let s = three.map(source), t = three.map(target)
                    guard let m = Self.affine(s, t) else { continue }
                    // 每个三角往外撑一点点，不然缝里透出底色。
                    let mid = CGPoint(x: (t[0].x + t[1].x + t[2].x) / 3, y: (t[0].y + t[1].y + t[2].y) / 3)
                    var path = Path()
                    path.addLines(t.map { p in
                        let far = max(0.001, hypot(p.x - mid.x, p.y - mid.y)), k = (far + 0.8) / far
                        return CGPoint(x: mid.x + (p.x - mid.x) * k, y: mid.y + (p.y - mid.y) * k)
                    })
                    path.closeSubpath()
                    var one = c
                    one.clip(to: path); one.concatenate(m)
                    one.draw(image, in: CGRect(x: 0, y: 0, width: cell.width, height: cell.height))
                }
            }
        }
    }
    private static func affine(_ s: [CGPoint], _ t: [CGPoint]) -> CGAffineTransform? {
        let ux = s[1].x - s[0].x, uy = s[1].y - s[0].y, vx = s[2].x - s[0].x, vy = s[2].y - s[0].y, det = ux * vy - uy * vx
        guard abs(det) > 1e-9 else { return nil }
        let px = t[1].x - t[0].x, py = t[1].y - t[0].y, qx = t[2].x - t[0].x, qy = t[2].y - t[0].y
        let a = (px * vy - qx * uy) / det, c = (qx * ux - px * vx) / det, b = (py * vy - qy * uy) / det, d = (qy * ux - py * vx) / det
        return CGAffineTransform(a: a, b: b, c: c, d: d, tx: t[0].x - a * s[0].x - c * s[0].y, ty: t[0].y - b * s[0].x - d * s[0].y)
    }

    /// 湿地上的倒影，一条一条的，摆法和 SRPetCanvas.reflect 一样。
    private func reflect(_ c: GraphicsContext) {
        let p = pose.place, foot = p.ground.y + (p.ground.y - (p.cell.y + p.cell.height * (1 - SRPetPlace.foot))), tall = p.cell.height * p.scaleY
        for l in pose.layers {
            guard let cell = SRPetDrawSheets.cell(pose.pet, l.clip, frame: l.frame) else { continue }
            let kind = SRPetCell.of(width: Double(cell.width), height: Double(cell.height)), wide = p.cell.width * kind.across
            for band in SRPetReflection.strips(time: pose.time, wet: pose.wet) {
                let up = (band.low + band.high) / 2 * tall, h = (band.high - band.low) * tall
                var d = c
                d.opacity *= band.alpha * l.alpha
                d.translateBy(x: p.cell.x + p.cell.width / 2 + band.shift * p.cell.width + p.shear * up, y: foot + up)
                d.scaleBy(x: p.scaleX * (pose.isFlipped ? -1 : 1), y: -1)
                if band.blur > 0.3 { d.addFilter(.blur(radius: band.blur * 0.4)) }
                d.clip(to: Path(CGRect(x: -wide / 2, y: -h / 2, width: wide, height: h)))
                d.draw(Image(decorative: cell, scale: 1), in: CGRect(x: -wide / 2, y: -h / 2 - (1 - SRPetPlace.foot - band.high + kind.inner.y * kind.up) * tall, width: wide, height: tall * kind.up))
            }
        }
    }
}
