import Foundation
import SRCore

/// 一章的正文照作者排的一块一块放。遇到第一个没做完的站就停，后面一句不露。
public enum StoryBody {
    /// 服务器给的一块，原样。
    public struct Source: Equatable, Sendable {
        public struct Picture: Equatable, Sendable {
            public var url: URL, line: String
            public init(url: URL, line: String = "") { self.url = url; self.line = line }
        }
        public var type: String, key: String, content: String, cap: String, node: Int?, pictures: [Picture], alt: String
        public init(type: String, key: String = "", content: String = "", cap: String = "", node: Int? = nil, pictures: [Picture] = [], alt: String = "") {
            self.type = type; self.key = key; self.content = content; self.cap = cap; self.node = node; self.pictures = pictures; self.alt = alt
        }
    }

    /// `aspect` 写 0：正文里的图按原图长宽放全，不裁。
    static let whole = 0.0

    /// `station` 给出一站的几块，nil 是这一局里没有这一站；`done` 是做完的站；`shown` 是章首那张，正文里不再放一次。
    /// 一起给出主机不用再接的站：放进来的，和停住以后才轮到、却先做完的（它的话要等前面那站做完再露）。
    public static func blocks(chapter: String, _ sources: [Source], done: Set<Int>, shown: URL?, station: (Int) -> [StoryBlock]?) -> (blocks: [StoryBlock], stations: Set<Int>) {
        let ahead = Set(sources.compactMap(\.node)).intersection(done)
        var out: [StoryBlock] = [], placed: Set<Int> = [], ids: Set<String> = []
        func add(_ key: String, _ kind: StoryBlock.Kind) {
            let id = StoryWeave.blockID(chapter: chapter, key: key)
            if ids.insert(id).inserted { out.append(StoryBlock(id: id, kind: kind)) }
        }
        func say(_ source: Source, _ key: String) { let words = plain(source.content); if !words.isEmpty { add(key, .text(words)) } }
        // 骰子的位置认服务器的段落 key；没写或写重了就按第几块起名
        var seen: Set<String> = []
        let named = sources.enumerated().map { i, source in (source, !source.key.isEmpty && seen.insert(source.key).inserted ? source.key : "b\(i)") }
        for (source, key) in named where source.type == "cap" && source.cap == "open" { say(source, key) }
        walk: for (source, key) in named {
            switch source.type {
            case "node":
                guard let node = source.node, let own = station(node) else { break walk }
                guard placed.insert(node).inserted else { continue }
                out += own
                guard done.contains(node) else { return (out, placed.union(ahead)) }
            // 选哪条路由这一站的题来问；没问以前，后面的不露
            case "branch": return (out, placed.union(ahead))
            case "text", "line", "voice", "reveal": say(source, key)
            case "image", "gallery", "dream":
                for (j, picture) in source.pictures.enumerated() where picture.url != shown {
                    add("\(key).\(j)", .image(picture.url, alt: j == 0 && !source.alt.isEmpty ? source.alt : picture.line, aspect: whole))
                    let line = plain(picture.line)
                    if !line.isEmpty { add("\(key).\(j).line", .text(line)) }
                }
            default: continue
            }
        }
        // 走到这里有两种：全放完了，或者碰到这一局里没有的站。后一种不说章末那几句
        guard sources.allSatisfy({ $0.type != "node" || $0.node.map(placed.contains) == true }) else { return (out, placed.union(ahead)) }
        for (source, key) in named where source.type == "cap" && source.cap == "end" { say(source, key) }
        return (out, placed.union(ahead))
    }

    /// 作者写在正文里的记号换成字：`[手写]` 去掉，`{玩家}` 是「你」，`{name|兜底词}` 用兜底词。空行去掉。
    static func plain(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline).compactMap { raw -> String? in
            var line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("[手写]") { line = line.dropFirst("[手写]".count).trimmingCharacters(in: .whitespaces) }
            line = line.replacingOccurrences(of: "{玩家}", with: "你").replacingOccurrences(of: "{身份}", with: "")
            line = line.replacingOccurrences(of: #"\{[a-zA-Z][a-zA-Z0-9_]{0,15}\|([^}]{1,20})\}"#, with: "$1", options: .regularExpression)
            return line.isEmpty ? nil : line
        }.joined(separator: "\n")
    }
}
