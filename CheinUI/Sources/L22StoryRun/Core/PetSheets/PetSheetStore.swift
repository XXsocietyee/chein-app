import CheinAssets
import ImageIO
import SRCore
import SwiftUI

/// 宠物的图。图在服务器上，下过一次系统的网络缓存就留着；解开的只留 SheetCache 的份额。
@MainActor @Observable
final class PetSheetStore {
    private var cache = SheetCache<CGImage>()
    @ObservationIgnored private var loading: [PetSheet: Task<Void, Never>] = [:]

    /// 现在就能画的那张；没有就去下，同时先拿 idle 顶着。
    func image(_ sheet: PetSheet) -> (sheet: PetSheet, image: CGImage)? {
        if let hit = cache.peek(sheet) { return (sheet, hit) }
        let idle = PetSheet(sheet.pet, .idle, sheet.size)
        return cache.peek(idle).map { (idle, $0) }
    }

    /// 要用之前先叫一声：开场就备好 idle，走到骰子前备好 cheer 和 sad。
    func load(_ sheet: PetSheet) {
        guard loading[sheet] == nil else { return }
        guard cache.get(sheet) == nil else { return }
        let url = sheet.url
        loading[sheet] = Task { [weak self] in
            var wait = 2.0
            while !Task.isCancelled {
                if let image = await Self.fetch(url) {
                    guard let self, !Task.isCancelled else { return }
                    self.cache.put(image, for: sheet)
                    self.loading[sheet] = nil
                    return
                }
                // 没网：隔一会儿再试，有网了自己换回来
                try? await Task.sleep(for: .seconds(wait))
                wait = min(30, wait * 2)
            }
        }
    }

    func trim() { cache.trim() }
    func leave() {
        loading.values.forEach { $0.cancel() }
        loading = [:]
        cache.clear()
    }

    private nonisolated static func fetch(_ url: URL) async -> CGImage? {
        guard let (data, response) = try? await URLSession.shared.data(from: url), (response as? HTTPURLResponse)?.statusCode == 200,
              let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }
}

/// 一格宠物。高宽比和格子一样，脚底位置每个动作、每只宠物都相同，外面按同一个框摆就行。
struct PetFrame: View {
    var sheet: PetSheet
    var image: CGImage
    var frame: Int

    var body: some View {
        let cell = sheet.cell, at = sheet.origin(frame: frame), spill = sheet.spill, seat = sheet.size.cell
        Color.clear.aspectRatio(CGFloat(seat.width) / CGFloat(seat.height), contentMode: .fit).overlay { GeometryReader { box in Canvas { context, size in
            guard let one = image.cropping(to: CGRect(x: at.x, y: at.y, width: cell.width, height: cell.height)) else { return }
            context.draw(Image(decorative: one, scale: 1), in: CGRect(origin: .zero, size: size))
        }
        // 放宽的那几张往框外多画一圈，框还是原来那么大
        .frame(width: box.size.width * spill.across, height: box.size.height * spill.up)
        .position(x: box.size.width / 2, y: box.size.height / 2) } }
        .accessibilityHidden(true)
    }
}

/// 画这只宠物：图到了画动作，没到先画它的 idle，一张都没有（没网）先画包里那张阿蓬。
/// 只是先顶着，玩家选的是谁、名字叫什么都不变。
struct PetPicture: View {
    var store: PetSheetStore
    var sheet: PetSheet
    /// 从这个动作开始算过了几秒。
    var seconds: Double
    var reduced = false

    var body: some View {
        Group {
            if let ready = store.image(sheet) {
                PetFrame(sheet: ready.sheet, image: ready.image, frame: ready.sheet.act.frame(at: seconds, reduced: reduced))
            } else {
                CheinPicture("story-run/peng-still.webp", mode: .fit)
                    .aspectRatio(360.0 / 381.0, contentMode: .fit)
                    .accessibilityHidden(true)
            }
        }
        .onAppear { store.load(sheet) }
        .onChange(of: sheet) { _, next in store.load(next) }
    }
}
