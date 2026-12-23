#if canImport(UIKit) && DEBUG
import SwiftUI

/// 一套主题看六样东西：没做完的在上面，做完的在下面；动着的那一份是进度来回走。图要联网。
private struct SRPetArtSample: View {
    let look: DGLook, palette: DGPalette, isDone: Bool
    var moving = false
    @StateObject private var store: SRPetArtStore
    @Environment(\.accessibilityReduceMotion) private var reduced
    private static let names = ["tree", "rail", "gate", "clock", "well", "mailbox"]   // 灯是石桥栏上那两盏

    init(_ look: DGLook, _ palette: DGPalette = .standard, isDone: Bool, moving: Bool = false) {
        self.look = look; self.palette = palette; self.isDone = isDone; self.moving = moving
        _store = StateObject(wrappedValue: SRPetArtStore(look: look))
    }
    var body: some View {
        let tone = SRGroundTone.make(look: look, palette: palette)
        VStack(spacing: 0) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 0) { ForEach(0..<3, id: \.self) { column in cell(Self.names[row * 3 + column], tone) } }
            }
        }
        .background(SRGroundRGB(hex: tone.ground).color).ignoresSafeArea()
        .onDisappear { store.close() }
    }
    private func cell(_ name: String, _ tone: SRGroundTone) -> some View {
        GeometryReader { g in
            let camera = DGCamera(width: g.size.width, height: g.size.height)
            TimelineView(.animation(minimumInterval: 1 / 30.0, paused: reduced)) { line in
                let t = line.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600), u = moving ? (1 - cos(t)) / 2 : 0
                let item = SRPetArtItem.standing(name, at: DGGround(distance: 46, x: 0), play: play(u, t))
                ZStack {
                    SRGroundView(tone: tone, camera: camera, scroll: SRGroundScroll(), light: SRGroundLight(die: nil, pet: DGGround(distance: 46, x: 0), air: true))
                    SRPetArtLayer(store: store, camera: camera, items: item.map { [$0] } ?? [], time: t, hours: 10.15, still: reduced)
                }
            }
        }
        .clipped()
    }
    private func play(_ u: Double, _ t: Double) -> SRPetArtPlay {
        var p = SRPetArtPlay.progress(u, isDone: isDone)
        if moving { p.turned = t * 2.4; p.speed = 2.4 }
        return p
    }
}

/// 五只头顶都有纸：个头不同，纸跟着自己的头顶走。前面压一块饼干、后面立一棵树，看宠物夹在中间对不对。
private struct SRPetArtCaps: View {
    let look: DGLook, palette: DGPalette
    var mark = 0
    @StateObject private var store: SRPetArtStore
    @State private var stills: [DGPet: CGImage] = [:]

    init(_ look: DGLook, _ palette: DGPalette = .standard, mark: Int = 0) {
        self.look = look; self.palette = palette; self.mark = mark
        _store = StateObject(wrappedValue: SRPetArtStore(look: look))
    }
    var body: some View {
        VStack(spacing: 0) { ForEach(DGPet.allCases, id: \.self) { row($0) } }
            .background(SRGroundRGB(hex: SRGroundTone.make(look: look, palette: palette).ground).color).ignoresSafeArea()
            .task { for pet in DGPet.allCases { stills[pet] = await SRPetLoader.image(SRPetSource.still(pet, .small)) } }
            .onDisappear { store.close() }
    }
    private func row(_ pet: DGPet) -> some View {
        GeometryReader { g in
            let camera = DGCamera(width: g.size.width, height: g.size.height), spot = DGGround(distance: 42, x: 0), size = 4.4
            TimelineView(.animation(minimumInterval: 1 / 30.0)) { line in
                let t = line.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600), items = items(pet, spot, size, t)
                ZStack(alignment: .topLeading) {
                    SRPetArtLayer(store: store, camera: camera, items: items, time: t, pet: spot.distance, half: .behind)
                    if let image = stills[pet] {
                        let foot = camera.project(spot), h = size * foot.scale * SRPetPlace.cellHeight, w = h * SRPetPlace.cellAspect
                        Image(decorative: image, scale: 1).resizable().frame(width: w, height: h).offset(x: foot.x - w / 2, y: foot.y - h * (1 - SRPetPlace.foot))
                    }
                    SRPetArtLayer(store: store, camera: camera, items: items, time: t, pet: spot.distance, half: .inFront)
                }
            }
        }
        .clipped()
    }
    private func items(_ pet: DGPet, _ spot: DGGround, _ size: Double, _ t: Double) -> [SRPetArtItem] {
        let cap = SRPetArtCap.place(tall: SRPetShape.of(pet).tall, time: t).item("c:letter", at: spot, size: size, mark: mark)
        let cookie = SRPetArtItem(SRPetArtSource.cookie, at: DGGround(distance: spot.distance - 0.3, x: spot.x + 1.2), height: 1.4)
        return [cap, cookie] + [SRPetArtItem.standing("tree", at: DGGround(distance: 60, x: 6), size: 0.7)].compactMap { $0 }
    }
}

#Preview("纸本-默认-没做完") { SRPetArtSample(.paper, isDone: false) }
#Preview("纸本-默认-做完") { SRPetArtSample(.paper, isDone: true) }
#Preview("末世-默认-没做完") { SRPetArtSample(.survival, isDone: false) }
#Preview("末世-蓝-做完") { SRPetArtSample(.survival, .blue, isDone: true) }
#Preview("城市-默认-没做完") { SRPetArtSample(.cyber, isDone: false) }
#Preview("城市-默认-做完") { SRPetArtSample(.cyber, isDone: true) }
#Preview("星尘-默认-没做完") { SRPetArtSample(.stardust, isDone: false) }
#Preview("星尘-默认-做完") { SRPetArtSample(.stardust, isDone: true) }
#Preview("纸本-蓝-正在动") { SRPetArtSample(.paper, .blue, isDone: false, moving: true) }
#Preview("纸本-默认-五只头顶的纸") { SRPetArtCaps(.paper) }
#Preview("末世-默认-五只头顶的纸") { SRPetArtCaps(.survival) }
#Preview("城市-默认-五只头顶的纸盖了章") { SRPetArtCaps(.cyber, mark: 3) }
#Preview("星尘-默认-五只头顶的纸") { SRPetArtCaps(.stardust) }
#endif
