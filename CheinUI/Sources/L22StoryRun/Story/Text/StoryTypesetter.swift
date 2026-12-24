import CoreText
import SRCore
import SRStory
import SwiftUI
#if canImport(UIKit)
import UIKit
typealias StoryFont = UIFont
typealias StoryInk = UIColor
typealias StoryPicture = UIImage
#elseif canImport(AppKit)
import AppKit  // 验收放行 S02：只在 Mac 上画图比对时用，手机上走 UIKit
typealias StoryFont = NSFont
typealias StoryInk = NSColor
typealias StoryPicture = NSImage
#endif

/// 排一段字要的全部条件；有一样变了就重排。
struct StoryTypeStyle: Hashable {
    var text: String, fontName: String?, size: CGFloat, bold: Bool, tracking: CGFloat, lineHeight: CGFloat, ink: Color
    /// 句尾留几个空位、每个多宽。
    var slots = 0, slotWidth: CGFloat = 0

    var font: StoryFont {
        if let fontName, let font = StoryFont(name: fontName, size: size) { return Self.squeezed(font) }
        return .systemFont(ofSize: size, weight: bold ? .semibold : .regular)
    }

    /// 挨着的标点挤紧（字体自带的 `chws`）：网页里楷体的「，《」「。）」就是这样，浏览器默认开着，系统排版要自己开。
    private static func squeezed(_ font: StoryFont) -> StoryFont {
        let feature: [String: Any] = [kCTFontOpenTypeFeatureTag as String: "chws", kCTFontOpenTypeFeatureValue as String: 1]
        let descriptor = font.fontDescriptor.addingAttributes([.featureSettings: [feature]])
        let made: StoryFont? = StoryFont(descriptor: descriptor, size: font.pointSize)
        return made ?? font
    }
}

/// 用 TextKit 2 排好的一段。画字和找字是同一份排版。
final class StoryTypeset {
    let plan: StoryTextPlan
    private let rows: [(fragment: NSTextLineFragment, top: CGFloat)]
    /// 行片段靠它们活着。
    private let storage: NSTextContentStorage
    private let manager: NSTextLayoutManager
    private let breaker: StoryLineBreaker

    init(_ style: StoryTypeStyle, width: CGFloat) {
        let chars = Array(style.text) + Array(repeating: StoryTextFlow.slot, count: style.slots)
        let storage = NSTextContentStorage(), manager = NSTextLayoutManager(), breaker = StoryLineBreaker(chars)
        let container = NSTextContainer(size: CGSize(width: max(1, width), height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        manager.textContainer = container
        manager.delegate = breaker
        storage.addTextLayoutManager(manager)
        let font = style.font
        let written = NSMutableAttributedString(string: style.text, attributes: [
            .font: font, .kern: style.tracking, .foregroundColor: StoryInk(style.ink),
        ])
        // 楷体自己带挤标点，系统的字没有，要自己收
        if style.fontName == nil {
            var starts: [Int] = [], at = 0
            for c in style.text { starts.append(at); at += c.utf16.count }
            for i in StoryTextFlow.squeezes(Array(style.text)) { written.addAttribute(.kern, value: style.tracking - style.size / 2, range: NSRange(location: starts[i], length: 1)) }
        }
        for _ in 0..<style.slots {
            let gap = NSTextAttachment()
            gap.image = StoryPicture()
            gap.bounds = CGRect(x: 0, y: 0, width: style.slotWidth, height: 1)
            written.append(NSAttributedString(attachment: gap))
        }
        storage.attributedString = written
        manager.ensureLayout(for: manager.documentRange)

        // UTF-16 位置换成第几个字。
        var starts: [Int] = [], at = 0
        for c in chars { starts.append(at); at += c.utf16.count }
        starts.append(at)

        // 最后一行只剩一个字：定好从哪儿换行，再排一遍。
        var heads: [Int] = []
        manager.enumerateTextLayoutFragments(from: manager.documentRange.location, options: [.ensuresLayout]) { fragment in
            let base = storage.offset(from: storage.documentRange.location, to: fragment.rangeInElement.location)
            for line in fragment.textLineFragments where line.characterRange.length > 0 { heads.append(breaker.index(utf16: base + line.characterRange.location)) }
            return true
        }
        if let last = StoryTextFlow.lastBreak(lines: heads, in: chars) {
            breaker.last = last
            manager.invalidateLayout(for: manager.documentRange)
            manager.ensureLayout(for: manager.documentRange)
        }

        var rows: [(NSTextLineFragment, CGFloat)] = [], lines: [StoryTextLine] = []
        manager.enumerateTextLayoutFragments(from: manager.documentRange.location, options: [.ensuresLayout]) { fragment in
            let base = storage.offset(from: storage.documentRange.location, to: fragment.rangeInElement.location)
            for line in fragment.textLineFragments where line.characterRange.length > 0 {
                let local = line.characterRange
                let range = breaker.index(utf16: base + local.location)..<breaker.index(utf16: base + local.location + local.length)
                guard !range.isEmpty else { continue }
                let bounds = line.typographicBounds
                var edges = range.map { Double(line.locationForCharacter(at: starts[$0] - base).x) }
                edges.append(Double(bounds.width))
                for i in edges.indices.dropFirst() { edges[i] = max(edges[i], edges[i - 1]) }
                // 行距照原型：字在行高里居中。
                let top = CGFloat(rows.count) * style.lineHeight + (style.lineHeight - bounds.height) / 2
                rows.append((line, top))
                lines.append(StoryTextLine(range: range, edges: edges))
            }
            return true
        }
        self.storage = storage
        self.manager = manager
        self.breaker = breaker
        self.rows = rows.map { (fragment: $0.0, top: $0.1) }
        plan = StoryTextPlan(chars: chars, lines: lines, lineHeight: Double(style.lineHeight))
    }

    func draw(line: Int, in context: CGContext) {
        guard rows.indices.contains(line) else { return }
        rows[line].fragment.draw(at: CGPoint(x: 0, y: rows[line].top), in: context)
    }
}

/// 标点不落在行首：TextKit 每次想换行都来问一声。
private final class StoryLineBreaker: NSObject, NSTextLayoutManagerDelegate {
    private let chars: [Character]
    private var indexes: [Int] = []
    /// 过了这个字就不许再换行。
    var last = Int.max

    init(_ chars: [Character]) {
        self.chars = chars
        for (i, c) in chars.enumerated() { indexes.append(contentsOf: repeatElement(i, count: c.utf16.count)) }
        indexes.append(chars.count)
        super.init()
    }

    func index(utf16: Int) -> Int { indexes[min(max(0, utf16), indexes.count - 1)] }

    func textLayoutManager(_ textLayoutManager: NSTextLayoutManager, shouldBreakLineBefore location: any NSTextLocation, hyphenating: Bool) -> Bool {
        let at = textLayoutManager.offset(from: textLayoutManager.documentRange.location, to: location)
        let i = index(utf16: at)
        return i <= last && StoryTextFlow.mayBreak(before: i, in: chars)
    }
}

/// 排版的缓存。SwiftUI 会反复问大小，也可能不在主线程问，所以上锁。
final class StoryTypeCache: @unchecked Sendable {
    private let lock = NSLock()
    private var hits: [(style: StoryTypeStyle, width: CGFloat, set: StoryTypeset)] = []
    private var last: (plan: StoryTextPlan, origin: CGPoint)?

    func typeset(_ style: StoryTypeStyle, width: CGFloat) -> StoryTypeset {
        lock.lock()
        defer { lock.unlock() }
        if let hit = hits.first(where: { $0.style == style && abs($0.width - width) < 0.5 }) { return hit.set }
        let made = StoryTypeset(style, width: width)
        hits.append((style, width, made))
        if hits.count > 3 { hits.removeFirst() }
        return made
    }

    /// 最近一次在屏幕上的位置，给 `StoryGlyphLocator`。
    var place: (plan: StoryTextPlan, origin: CGPoint)? {
        get { lock.withLock { last } }
        set { lock.withLock { last = newValue } }
    }
}

/// 高度由排好的行数定，字号多大都不截断。画布四边多出 `bleed`，字的虚边和影子不被切掉。
struct StoryTypeLayout: Layout {
    static let bleed: CGFloat = 24
    let cache: StoryTypeCache, style: StoryTypeStyle, metrics: StoryTextMetrics, scale: CGFloat

    /// 字放到最大时一段可以有几千点高，超过一张画布的上限，所以长段分成几张画布接着画。
    static func parts(_ text: String) -> Int { max(1, (text.count + 119) / 120) }

    static func rows(_ part: Int, of parts: Int, count: Int) -> Range<Int> { count * part / parts..<count * (part + 1) / parts }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let offered = proposal.width ?? 330
        let width = offered.isFinite ? max(1, offered) : 330
        let rows = cache.typeset(style, width: width).plan.lines.count
        return CGSize(width: width, height: metrics.height(lines: rows, scale: Double(scale)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        let count = cache.typeset(style, width: bounds.width).plan.lines.count, step = style.lineHeight
        for (part, view) in subviews.enumerated() {
            let rows = Self.rows(part, of: subviews.count, count: count)
            let extra = metrics.ruled && part == subviews.count - 1 ? 1 : 0
            view.place(at: CGPoint(x: bounds.minX - Self.bleed, y: bounds.minY + CGFloat(rows.lowerBound) * step - Self.bleed),
                       proposal: ProposedViewSize(width: bounds.width + Self.bleed * 2, height: CGFloat(rows.count + extra) * step + Self.bleed * 2))
        }
    }
}
