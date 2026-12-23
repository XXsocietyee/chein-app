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
            let image = await Self.fetch(url)
            guard let self else { return }
            self.loading[sheet] = nil
            if let image, !Task.isCancelled { self.cache.put(image, for: sheet) }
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
        let cell = sheet.size.cell, at = sheet.origin(frame: frame)
        Canvas { context, size in
            guard let one = image.cropping(to: CGRect(x: at.x, y: at.y, width: cell.width, height: cell.height)) else { return }
            context.draw(Image(decorative: one, scale: 1), in: CGRect(origin: .zero, size: size))
        }
        .aspectRatio(CGFloat(cell.width) / CGFloat(cell.height), contentMode: .fit)
        .accessibilityHidden(true)
    }
}
