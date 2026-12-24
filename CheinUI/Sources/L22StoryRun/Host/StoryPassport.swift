#if canImport(UIKit)
import SRCore
import SRStory
import SwiftUI

/// 护照里写什么：都从这一局现成的东西里拿，没有的就空着，不编。背包里的东西、线索和背包那一屏是同一份（`page.tools`），不另写规则。
@MainActor enum StoryPassport {
    /// 护照上放的一样东西：背包里的，或者路上做出来的纪念物。
    struct Thing: Equatable { var name: String, url: URL?, keepsake: String? }

    /// 不等图：手上有几张印几张，late 是第几版，图又来了就再叫一次。cover 是主题封面。
    static func content(_ page: StoryRunPage, _ run: RunState?, ending: StoryEnding, spot: (Int) -> StoryGeo?, pet: CGImage?, cover: CGImage?, pictures: [URL: CGImage], late: Int) -> SRPassportContent {
        let stops = page.chapters.flatMap { chapter -> [(stop: StoryStop, urls: [URL])] in
            let common = picture(chapter, page)
            return held(chapter).map { one in (stop: one.stop, urls: [one.picture, common].compactMap { $0 }) }
        }
        let home = stops.lazy.compactMap { spot($0.stop.id) }.first
        let photos = Dictionary((page.tools?.stops ?? []).map { ($0.id, $0.photo.flatMap { pictures[$0] }) }, uniquingKeysWith: { $0 ?? $1 })
        // 图的先后：玩家拍的、这站配图、这一章的图、主题封面。几点到的，走站接口现在没给，不编
        let walked = stops.map { one -> SRPassportContent.Stop in
            let at = spot(one.stop.id), point = home.flatMap { h in at.map { metres($0, from: h) } }
            return SRPassportContent.Stop(name: one.stop.name, day: "", photo: photos[one.stop.id] ?? nil, point: point, picture: one.urls.compactMap { pictures[$0] }.first ?? cover)
        }
        let items = things(page, run).map { one -> SRPassportContent.Item in
            let picture = one.url.flatMap { pictures[$0] } ?? one.keepsake.flatMap(keepsake)
            return SRPassportContent.Item(name: one.name, picture: picture)
        }
        var content = SRPassportContent(
            title: page.title, city: page.card.place ?? "", number: run?.card?.serial ?? page.card.serial ?? "",
            date: (run?.card?.completedAt ?? page.card.date).map { String($0.prefix(10)).replacingOccurrences(of: "-", with: ".") } ?? "",
            echo: page.said?.text ?? "", start: [], end: [], kilometres: page.tools?.kilometres.flatMap { Double($0.filter { $0.isNumber || $0 == "." }) },
            stops: walked, items: items,
            dice: [run?.start, run?.mid, run?.end].compactMap { $0?.n }, ending: ending.name, sticker: pet,
            walked: SRPassportWords.walked(stops.map { if case .done = $0.stop.state { true } else { false } }), clues: clues(page, run),
            key: StoryPlaceScope(account: page.account, run: run?.sessionId ?? page.run)?.key)
        content.clue = clue(page, run); content.late = late
        return content
    }

    /// 纪念物画一次就留着，内容重写时不再画。
    private static var drawn: [String: CGImage] = [:]
    private static func keepsake(_ key: String) -> CGImage? {
        if let old = drawn[key] { return old }
        let image = StoryHostKeepsake.image(key).flatMap { draw($0.resizable().frame(width: 220, height: 220)) }
        drawn[key] = image
        return image
    }
    /// 一章里的站，和跟在它后面的那张配图（做完的站正文里放的那张）。
    private static func held(_ chapter: StoryChapter) -> [(stop: StoryStop, picture: URL?)] {
        var all: [(stop: StoryStop, picture: URL?)] = []
        for block in chapter.blocks {
            if case .stop(let stop) = block.kind { all.append((stop: stop, picture: nil)) }
            if case .image(let url, _, _) = block.kind, !all.isEmpty, all[all.count - 1].picture == nil { all[all.count - 1].picture = url }
        }
        return all
    }
    /// 这一章的图：背包、收藏那边用的那张，没有就用正文里第一站以前的那张。
    private static func picture(_ chapter: StoryChapter, _ page: StoryRunPage) -> URL? {
        if let url = page.tools?.covers[chapter.id] { return url }
        for block in chapter.blocks {
            if case .stop = block.kind { return nil }
            if case .image(let url?, _, _) = block.kind { return url }
        }
        return nil
    }

    /// 背包那一屏格子里的东西，再加做出来的纪念物，最多 12 件。待领取的还没到手，不算。
    static func things(_ page: StoryRunPage, _ run: RunState?) -> [Thing] {
        let bag = page.tools.map { StoryBagView($0).slots } ?? []
        var all = bag.compactMap { slot -> Thing? in if case .thing(let one) = slot { Thing(name: one.name.trimmingCharacters(in: .whitespacesAndNewlines), url: one.picture, keepsake: nil) } else { nil } }
        var seen: Set<String> = []
        for one in run?.made ?? [] {
            guard let key = StoryHostKeepsake.key(one), seen.insert(key).inserted else { continue }
            all.append(Thing(name: StoryHostKeepsake.name(one) ?? "", url: nil, keepsake: key))
        }
        return Array(all.filter { !$0.name.isEmpty || $0.url != nil || $0.keepsake != nil }.prefix(SRPassportContent.mostItems))
    }

    /// 背包那一屏写着的线索里最后一条。题目的答案、过关句不算线索，不露出来。
    static func clue(_ page: StoryRunPage, _ run: RunState?) -> String {
        guard let tools = page.tools else { return SRPassportClue.last([run?.clue ?? ""], secrets: []) }
        let texts = StoryBagView(tools).scraps.filter { $0.photo == nil && !$0.id.hasPrefix("photo:") }.compactMap(\.text)
        return SRPassportClue.last(texts, secrets: tools.stops.flatMap { [$0.answer, $0.pass].compactMap { $0 } })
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

    /// 要下载的图：玩家拍的在前，再是各站的配图、各章的图、东西的图。来一张给一张，取不到的不给。
    static func pictures(_ page: StoryRunPage, _ run: RunState?, but known: Set<URL>, got: (URL, CGImage) -> Void) async {
        var urls: [URL] = [], seen = known
        let chapters = page.chapters.filter { !held($0).isEmpty }
        let photos = (page.tools?.stops ?? []).map(\.photo), stops = chapters.flatMap { held($0).map(\.picture) }, others = chapters.map { picture($0, page) } + things(page, run).map(\.url)
        for url in (photos + stops + others).compactMap({ $0 }) where seen.insert(url).inserted { urls.append(url) }
        let all = urls
        let came = AsyncStream<(URL, CGImage)> { stream in
            let task = Task {
                await withTaskGroup(of: Void.self) { group in for url in all { group.addTask { if let image = await load(url) { stream.yield((url, image)) } } } }
                stream.finish()
            }
            stream.onTermination = { _ in task.cancel() }
        }
        for await (url, image) in came { got(url, image) }
    }
    private nonisolated static func load(_ url: URL) async -> CGImage? {
        guard let data = try? await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 6)).0, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 900] as CFDictionary)
    }
}
#endif
