#if canImport(UIKit)
import SRCore
import SRStory
import SwiftUI

/// 护照里写什么：都从这一局现成的东西里拿，没有的就空着，不编。
@MainActor enum StoryPassport {
    /// 照片要下载，先问好再翻开。网不好的那几张不等，那一站只写站名。
    static func content(_ page: StoryRunPage, _ run: RunState?, ending: StoryEnding, spot: @escaping (Int) -> StoryGeo?, pet: CGImage?) async -> SRPassportContent {
        let stops = page.chapters.flatMap(\.blocks).compactMap { if case .stop(let s) = $0.kind { s } else { nil } }
        let photos = await pictures(page.tools?.stops ?? []), home = stops.lazy.compactMap { spot($0.id) }.first
        var seen: Set<String> = []
        let made = (run?.made ?? []).filter { m in StoryHostKeepsake.key(m).map { seen.insert($0).inserted } ?? false }
        return SRPassportContent(
            title: page.title, city: page.card.place ?? "", number: run?.card?.serial ?? page.card.serial ?? "",
            date: (run?.card?.completedAt ?? page.card.date).map { String($0.prefix(10)).replacingOccurrences(of: "-", with: ".") } ?? "",
            echo: page.said?.text ?? "", start: [], end: [], kilometres: page.tools?.kilometres.flatMap { Double($0.filter { $0.isNumber || $0 == "." }) },
            stops: stops.map { s in .init(name: s.name, day: "", photo: photos[s.id], point: home.flatMap { h in spot(s.id).map { metres($0, from: h) } }) },
            items: made.map { .init(name: StoryHostKeepsake.name($0) ?? "", picture: StoryHostKeepsake.key($0).flatMap(StoryHostKeepsake.image).flatMap { draw($0.resizable().frame(width: 220, height: 220)) }) },
            dice: [run?.start, run?.mid, run?.end].compactMap { $0?.n }, ending: ending.name, sticker: pet,
            walked: SRPassportWords.walked(stops.map { if case .done = $0.state { true } else { false } }), clues: clues(page, run),
            key: StoryPlaceScope(account: page.account, run: run?.sessionId ?? page.run)?.key)
    }

    /// 手上几条线索：开局赢来的那条，加上主题给的。和「本局线索」那张卡数的是同一份，空的不算。
    static func clues(_ page: StoryRunPage, _ run: RunState?) -> Int {
        func isWritten(_ text: String?) -> Bool { !(text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return (isWritten(run?.clue) ? 1 : 0) + (page.tools?.clues ?? []).filter { isWritten($0.name) || isWritten($0.text) }.count
    }

    /// 往东、往北各几米。
    static func metres(_ a: StoryGeo, from h: StoryGeo) -> CGPoint {
        CGPoint(x: (a.longitude - h.longitude) * 111_320 * cos(h.latitude * .pi / 180), y: (a.latitude - h.latitude) * 110_540)
    }
    static func draw(_ view: some View) -> CGImage? { let r = ImageRenderer(content: view); r.scale = 3; return r.cgImage }

    private static func pictures(_ stops: [StoryToolsStop]) async -> [Int: CGImage] {
        await withTaskGroup(of: (Int, CGImage)?.self) { group in
            for one in stops { if let url = one.photo { group.addTask { await load(url).map { (one.id, $0) } } } }
            var all: [Int: CGImage] = [:]
            for await one in group { if let one { all[one.0] = one.1 } }
            return all
        }
    }
    private nonisolated static func load(_ url: URL) async -> CGImage? {
        guard let data = try? await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 6)).0, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 900] as CFDictionary)
    }
}
#endif
