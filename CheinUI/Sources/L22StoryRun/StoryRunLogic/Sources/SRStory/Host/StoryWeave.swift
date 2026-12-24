import SRCore

/// 主机给的章节只有正文、图、站。路上那颗骰子、支线、没掷到时的那句话，按服务器说的位置插进去。
public enum StoryWeave {
    public static let rollID = "story.roll.mid", sideID = "story.side", missID = "story.miss"
    /// 正文块的 id 这样起，`place.afterKey` 才找得到：段落 key 只在一章里不重复。
    public static func blockID(chapter: String, key: String) -> String { "\(chapter)/\(key)" }

    /// `sideAnswer`：支线里写过的话，本机记着的更全；没有就用服务器的 `echo`。
    public static func chapters(_ base: [StoryChapter], run: RunState?, sideAnswer: StoryAnswer = .none) -> [StoryChapter] {
        guard let run else { return base }
        let base = split(base, run.place)
        // 开局那一掷在故事前面单独一屏，故事里不放它
        guard run.phase != .start, run.phase != .points, let at = spot(base, run.place) else { return base }
        let added = blocks(run, sideAnswer)
        guard !added.isEmpty else { return base }
        var out = base
        out[at.chapter].blocks.insert(contentsOf: added, at: at.block + 1)
        return out
    }

    /// 走完的站一律是做完的样子：服务器的 `answers` 里有它，或者这一次进来刚做完（`kept`）。
    /// 答对了没点「继续」就退出，走站那一份可能还没跟上，不能又摆出一张老站卡让人再点一次；还没点到的站不碰。
    public static func walked(_ chapters: [StoryChapter], run: RunState?, kept: Set<Int> = []) -> [StoryChapter] {
        let done = kept.union(run?.answers.map(\.stop) ?? [])
        guard !done.isEmpty else { return chapters }
        var out = chapters
        for c in out.indices { for b in out[c].blocks.indices {
            guard case .stop(var stop) = out[c].blocks[b].kind, done.contains(stop.id), !stop.isDone else { continue }
            stop.state = .done(.none)
            out[c].blocks[b].kind = .stop(stop)
        } }
        return out
    }

    /// 一页只留一张站卡：该去的那一站。它不在这一章，就留最前面没做完的那张。后面几站的卡等走到了再出来。
    /// 没开掷骰的不收，照旧。
    public static func oneEntry(_ chapter: StoryChapter, next: Int?, run: RunState?) -> StoryChapter {
        let open = chapter.blocks.compactMap(\.stop).filter { !$0.isDone }.map(\.id)
        guard run != nil, open.count > 1 else { return chapter }
        let keeps = next.flatMap { open.contains($0) ? $0 : nil } ?? open[0]
        var out = chapter
        out.blocks.removeAll { block in block.stop.map { !$0.isDone && $0.id != keeps } ?? false }
        return out
    }

    /// 骰子要放在一块正文的中间，那一块就从那儿分成两块。整局都这样分，不等骰子出来才分，读过的字才不会重新出一遍。
    static func split(_ chapters: [StoryChapter], _ place: RunState.Place) -> [StoryChapter] {
        guard let para = place.afterPara, para > 0, !place.afterKey.isEmpty, let at = spot(chapters, place) else { return chapters }
        let block = chapters[at.chapter].blocks[at.block]
        guard block.id == place.afterKey || block.id == blockID(chapter: chapters[at.chapter].id, key: place.afterKey), case .text(let text) = block.kind else { return chapters }
        let lines = text.split(separator: "\n").filter { !$0.allSatisfy(\.isWhitespace) }
        guard para < lines.count else { return chapters }
        var out = chapters
        out[at.chapter].blocks.replaceSubrange(at.block...at.block, with: [
            StoryBlock(id: block.id, kind: .text(lines[..<para].joined(separator: "\n"))),
            StoryBlock(id: block.id + "#2", kind: .text(lines[para...].joined(separator: "\n"))),
        ])
        return out
    }

    /// 骰子长在哪一章；还没长出来是 nil。
    public static func rollChapter(_ chapters: [StoryChapter]) -> Int? { chapters.firstIndex { $0.blocks.contains { $0.id == rollID } } }

    private static func blocks(_ run: RunState, _ said: StoryAnswer) -> [StoryBlock] {
        let pet = run.pet ?? .peng
        // 掷了还没决定要不要重掷：还是那颗没定的骰子，点了接着问。
        guard let mid = run.mid, mid.final else {
            return run.rollable == .mid || run.mid != nil ? [StoryBlock(id: rollID, kind: .rollEntry(label: pet.fill(run.say.mid)))] : []
        }
        var out = [StoryBlock(id: rollID, kind: .roll(mid))]
        if let side = run.side {
            let echo = run.echo.filter { $0.stop == 0 }.map { StorySaid(text: $0.text, after: $0.after.joined(separator: "\n")) }
            let answer = side.done && said == .none && !echo.isEmpty ? .said(echo) : said
            out.append(StoryBlock(id: sideID, kind: .side(StorySide(id: sideID, name: side.title, lines: side.lines.map(pet.fill), gift: pet.fill(side.gift ?? ""),
                                                                    done: side.done, answer: side.done ? answer : .none))))
        } else if !mid.ok, let miss = run.miss, !miss.isEmpty {
            out.append(StoryBlock(id: missID, kind: .text(pet.fill(miss))))
        }
        return out
    }

    /// 插在哪一块后面。有段落 key 就认它；没有就数这一站后面第几段，不越过下一站。那一站不在（分支绕过去了）就没有。
    static func spot(_ chapters: [StoryChapter], _ place: RunState.Place) -> (chapter: Int, block: Int)? {
        func find(_ chapter: Int, in range: Range<Int>) -> Int? {
            guard !place.afterKey.isEmpty else { return nil }
            let c = chapters[chapter], full = blockID(chapter: c.id, key: place.afterKey)
            return range.first { c.blocks[$0].id == full || c.blocks[$0].id == place.afterKey }
        }
        if let c = chapters.firstIndex(where: { $0.id == place.afterChapter }), let b = find(c, in: chapters[c].blocks.indices) { return (c, b) }
        for (c, chapter) in chapters.enumerated() {
            guard let stop = chapter.blocks.firstIndex(where: { $0.stop?.id == place.afterStop }) else { continue }
            let end = chapter.blocks[(stop + 1)...].firstIndex { $0.stop != nil } ?? chapter.blocks.endIndex
            if let b = find(c, in: stop + 1..<end) { return (c, b) }
            let lines = (stop + 1..<end).filter { if case .text = chapter.blocks[$0].kind { true } else { false } }
            return (c, lines.isEmpty ? stop : lines[min(max(1, place.afterLine), lines.count) - 1])
        }
        return nil
    }

    /// 结局：正文是主题自己的，圆满还是遗憾、多出来的几段听服务器的。
    public static func ending(_ base: StoryEnding, run: RunState?) -> StoryEnding {
        guard let run, let end = run.ending else { return base }
        var out = base
        out.perfect = switch end.version { case .whole: true; case .regret: false; case .plain: nil }
        let extra = end.lines.enumerated().map { StoryBlock(id: "story.ending.\($0.offset)", kind: .text((run.pet ?? .peng).fill($0.element))) }
        // 整段换掉的，图留着，只换字
        let kept = end.replace ? out.blocks.filter { if case .text = $0.kind { false } else { true } } : out.blocks
        if !extra.isEmpty { out.blocks = kept + extra }
        return out
    }
}

extension StoryBlock { var stop: StoryStop? { if case .stop(let stop) = kind { stop } else { nil } } }
