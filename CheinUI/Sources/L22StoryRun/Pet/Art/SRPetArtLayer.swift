#if canImport(UIKit)
import SwiftUI
import UIKit

/// 把一组东西画出来。已经有画布的地方（宠物模式、小游戏）直接叫它，不用再叠一层。
@MainActor struct SRPetArtPaint {
    let camera: DGCamera, store: SRPetArtStore, time: Double
    /// 今天过了几个小时，大钟走真的时间。
    var hours = 0.0
    var still = false, displayScale = 3.0

    /// 后一层先铺影子，再从远到近画；前一层只画挡在宠物前面的。pet 是宠物离镜头多远，nil 就全在后一层。
    func draw(_ items: [SRPetArtItem], pet: Double?, half: SRPetArtPlan.Half, _ context: GraphicsContext) {
        if half == .behind { store.beginFrame(); shadows(items, context) }
        for i in SRPetArtPlan.order(items, pet: pet, half: half) { draw(items[i], context) }
    }

    func draw(_ item: SRPetArtItem, _ context: GraphicsContext) {
        let sheets = SRPetArtPlan.sheets(item, camera: camera, look: store.look, time: time, hours: hours, still: still)
        guard let base = sheets.first else { return }
        let detail = SRPetArtDetail.need(pixels: base.width * displayScale, native: SRPetArtDetail.nativeWidth(item.code))
        store.prepare(item.code, detail: detail)
        // 底图没到，上面会动的也不画，免得半空里飘着两根针。
        guard let picture = store.picture(base.file, detail: detail) else { return }
        draw(base, picture, context)
        for sheet in sheets.dropFirst() { if let p = store.picture(sheet.file, detail: detail) { draw(sheet, p, context) } }
        guard item.mark > 0 else { return }
        var c = context
        c.opacity *= base.alpha
        c.concatenate(CGAffineTransform(base.matrix))
        SRPetArtSeal.draw(item.mark, on: item.code, width: base.width, c)
    }

    /// 不在地上的一张：飞进托盘的那块、盖章时举到眼前的纸。正中对着画布的原点，unit 是网页一个单位多少点。
    func loose(_ code: String, unit: Double, mark: Int = 0, _ context: GraphicsContext) {
        guard let small = SRPetArtTable.small(code), let file = SRPetArtSource.names[code]?.base else { return }
        let h = small.height * unit, w = h * small.ratio
        guard let picture = store.picture(file, detail: SRPetArtDetail.need(pixels: w * displayScale, native: SRPetArtDetail.nativeWidth(code))) else { return }
        context.draw(picture.image, in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
        if mark > 0 { SRPetArtSeal.draw(mark, on: code, width: w, context) }
    }

    /// 影子一起先画，谁也不压着谁的影子。图还没到的没有影子。
    func shadows(_ items: [SRPetArtItem], _ context: GraphicsContext) {
        guard let gradient = Self.soft(store.look) else { return }
        for item in items {
            guard let s = SRPetArtPlan.shadow(item, camera: camera, look: store.look), let file = SRPetArtSource.names[item.code]?.base, store.has(file) else { continue }
            var c = context
            c.opacity *= s.alpha
            c.translateBy(x: s.x, y: s.y); c.scaleBy(x: 1, y: s.halfHeight / s.halfWidth)
            let r = s.halfWidth
            c.fill(Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)), with: .radialGradient(gradient, center: .zero, startRadius: 0, endRadius: r))
        }
    }
    private static var softs: [DGLook: Gradient] = [:]
    private static func soft(_ look: DGLook) -> Gradient? {
        if let g = softs[look] { return g }
        guard let hex = SRPetArtShadow.color(look) else { return nil }
        let color = SRGroundRGB(hex: hex).color, g = Gradient(stops: SRPetArtShadow.stops.map { Gradient.Stop(color: color.opacity($0.alpha), location: $0.at) })
        softs[look] = g
        return g
    }

    private func draw(_ sheet: SRPetArtSheet, _ picture: SRPetArtStore.Picture, _ context: GraphicsContext) {
        var c = context
        c.opacity *= sheet.alpha
        c.concatenate(CGAffineTransform(sheet.matrix))
        let h = sheet.width / picture.ratio
        c.draw(picture.image, in: CGRect(x: -sheet.width * sheet.pivotX, y: -h * sheet.pivotY, width: sheet.width, height: h))
    }
}

/// 做成了盖的章：两道红圈，中间是第几站。位置、大小照网页 props.js 的 paper()。画布的原点是纸的正中。
private enum SRPetArtSeal {
    static func draw(_ mark: Int, on code: String, width: Double, _ context: GraphicsContext) {
        guard code.hasPrefix("c:"), let paper = SRPetArtTable.small(code) else { return }
        let isTall = paper.ratio < 1, w = isTall ? 200.0 : 300.0, h = isTall ? 270.0 : 200.0, red = SRGroundRGB(hex: "#a5281b").color
        var c = context
        c.opacity *= 0.86
        c.scaleBy(x: width / w, y: width / w)
        c.translateBy(x: w * 0.2, y: h * (isTall ? 0.3 : -0.18)); c.rotate(by: .radians(-0.22))
        for (r, line) in [(40, 4), (32, 2)] as [(Double, Double)] { c.stroke(Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)), with: .color(red), lineWidth: line) }
        c.draw(c.resolve(Text(verbatim: "\(mark)").font(.system(size: 30, weight: .bold)).foregroundColor(red)), at: .zero)
    }
}

private extension CGAffineTransform {
    init(_ m: SRPetArtMatrix) { self.init(a: m.a, b: m.b, c: m.c, d: m.d, tx: m.tx, ty: m.ty) }
}

/// 单独的一层台面。宠物夹在中间：后一层放它底下，前一层放它上面，两层用同一个 store、同一组东西。
struct SRPetArtLayer: View {
    @ObservedObject var store: SRPetArtStore
    let camera: DGCamera, items: [SRPetArtItem], time: Double
    var pet: Double?, half = SRPetArtPlan.Half.behind, hours = 0.0, still = false
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Canvas { context, _ in
            _ = store.arrived   // 图到了重画一次
            SRPetArtPaint(camera: camera, store: store, time: time, hours: hours, still: still, displayScale: displayScale).draw(items, pet: pet, half: half, context)
        }
        .frame(width: camera.width, height: camera.height)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// 托盘按钮、故事页角落里那张小图。代号没有图、还没到，就空着。
struct SRPetArtIcon: View {
    let code: String
    /// 盖的第几个章，0 是没盖。
    var mark = 0
    @State private var image: CGImage?
    var body: some View {
        ZStack {
            if let image {
                Image(decorative: image, scale: 1).resizable().scaledToFit()
                    .overlay { if mark > 0 { Canvas { c, size in c.translateBy(x: size.width / 2, y: size.height / 2); SRPetArtSeal.draw(mark, on: code, width: size.width, c) } } }
            }
        }
        .task(id: code) {
            image = nil
            guard let url = SRPetArtSource.buttonFile(code).flatMap({ SRPetArtSource.url($0, .pic) }) else { return }
            let next = await SRPetArtLoader.image(url, detail: .full)
            if !Task.isCancelled { image = next }
        }
        .accessibilityHidden(true)
    }
}
#endif
