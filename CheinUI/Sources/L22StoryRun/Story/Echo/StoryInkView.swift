import CheinDesign
import SRCore
import SRStory
import CoreText
import SwiftUI

/// 玩家写过的一句，用当时的字写出来。
/// `live`：当着玩家的面再写一遍，快慢照当时的停顿；`cut`：墨不够，最后几个字还是印刷体，没写成。
public struct StoryInkView: View {
    private let said: StorySaid, maxSize: Double, cut: Bool, live: Bool
    private var minSize = 18.0, keepsLines = false, centered = false, hurry = false
    private var onWritten: () -> Void = {}

    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var began: Date?
    @State private var isDry = false
    @State private var memo = StoryInkMemo()

    public init(said: StorySaid, maxSize: Double, cut: Bool, live: Bool) {
        self.said = said; self.maxSize = maxSize; self.cut = cut; self.live = live
        keepsLines = said.fontSize == maxSize
    }

    /// 正文里的那几句：断行照当时，字号跟着系统放大。
    init(echo said: StorySaid, size: Double) {
        self.init(said: said, maxSize: size, cut: false, live: false)
        keepsLines = true
    }

    /// 结局开头单独的那一句。`hurry` 变成 true 就直接写完。
    init(solo said: StorySaid, maxSize: Double, minSize: Double, cut: Bool, live: Bool, hurry: Bool, onWritten: @escaping () -> Void) {
        self.init(said: said, maxSize: maxSize, cut: cut, live: live)
        self.minSize = minSize; self.hurry = hurry; self.onWritten = onWritten
        keepsLines = false; centered = true
    }

    private var isWriting: Bool { live && !reduceMotion && !hurry && !isDry }

    public var body: some View {
        let ask = StoryInkAsk(text: said.text, lines: keepsLines ? said.lines : nil, maxSize: maxSize, minSize: minSize, face: skin.bodyFont)
        StoryInkFit(ask: ask, memo: memo) {
            GeometryReader { box in
                let width = Double(box.size.width) - StoryInkMap.pad * 2, height = Double(box.size.height) - StoryInkMap.pad * 2
                let made = memo.layout(ask, width: width, height: height + 0.5)
                StoryInkSheet(layout: made, timeline: memo.timeline(made, said: said, cut: cut), memo: memo, cut: cut,
                              isLive: live, began: began, hurry: hurry, isOver: isDry)
                    .offset(x: centered ? max(0, (width - made.width) / 2) : 0)
            }
        }
        .task(id: isWriting) {
            guard isWriting else { return }
            guard began == nil else { isDry = true; onWritten(); return } // 滑走又回来：不重写
            began = .now
            guard (try? await Task.sleep(for: .seconds(StoryInkTimeline.duration(count: said.text.count)))) != nil else { return }
            onWritten()
            guard (try? await Task.sleep(for: .seconds(StoryInkTimeline.drying))) != nil else { return }
            isDry = true
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(StoryEchoCopy.wrote(said.text).text(lang))
        .accessibilityAddTraits(.isStaticText)
    }
}

enum StoryEchoCopy {
    static let done = CheinCopy(zh: "已完成", en: "Done")
    static let picked = CheinCopy(zh: "你圈出的那一张", en: "The one you circled")
    static func wrote(_ text: String) -> CheinCopy { CheinCopy(zh: "你写的：\(text)", en: "You wrote: \(text)") }
    static func side(_ name: String) -> CheinCopy { CheinCopy(zh: "支线：\(name)", en: "Side story: \(name)") }
}

// MARK: - 尺寸

struct StoryInkAsk: Equatable {
    var text: String, lines: [String]?, maxSize: Double, minSize: Double, face: String?
}

/// 逐帧画的时候不重新断行。
final class StoryInkMemo {
    private struct Key: Equatable { var ask: StoryInkAsk, width: Double, height: Double }
    private var last: (key: Key, layout: StoryInkLayout)?
    private var clock: (layout: StoryInkLayout, said: StorySaid, cut: Bool, timeline: StoryInkTimeline)?
    private var drawn: (layout: StoryInkLayout, look: Look, face: String?, cut: Bool, density: Int, film: Bool, art: StoryInkArt)?

    func layout(_ ask: StoryInkAsk, width: Double, height: Double) -> StoryInkLayout {
        let key = Key(ask: ask, width: width, height: height)
        if let last, last.key == key { return last.layout }
        let measure = StoryInkType.measure(ask.face)
        var made: StoryInkLayout?
        if let lines = ask.lines { // 当时的断行放得下就照旧
            let kept = StoryInkLayout(text: ask.text, fontSize: ask.maxSize, width: width, keep: lines, measure: measure)
            if kept.height <= height { made = kept }
        }
        let layout = made ?? StoryInkLayout(text: ask.text, fontSize: StoryInkLayout.fit(ask.text, width: width, height: height, from: ask.maxSize, to: ask.minSize, measure: measure),
                                            width: width, measure: measure)
        last = (key, layout)
        return layout
    }

    func timeline(_ layout: StoryInkLayout, said: StorySaid, cut: Bool) -> StoryInkTimeline {
        if let clock, clock.layout == layout, clock.said == said, clock.cut == cut { return clock.timeline }
        let made = StoryInkTimeline(length: layout.length, count: said.text.count, dwell: said.dwell, cut: cut ? layout.cutAt : nil)
        clock = (layout, said, cut, made)
        return made
    }

    /// 字形和噪点拼的图：句子、字号、主题、屏幕倍数变了才重画。
    func art(_ layout: StoryInkLayout, look: Look, face: String?, cut: Bool, density: Int, film: Bool) -> StoryInkArt {
        if let drawn, drawn.layout == layout, drawn.look == look, drawn.face == face, drawn.cut == cut, drawn.density == density, drawn.film == film { return drawn.art }
        let made = StoryInkArt.make(layout, look: look, face: face, cut: cut, density: density, film: film)
        drawn = (layout, look, face, cut, density, film, made)
        return made
    }

    /// 写好的样子；`blank` 是一个字都还没写，只有印刷体。
    func still(_ plate: StoryInkPlate, layout: StoryInkLayout, timeline: StoryInkTimeline, skin: StorySkin, blank: Bool) -> CGImage? {
        let tints = StoryInkPress.Tints(skin), cut = plate.map.printY > 0
        let key = StoryInkShelf.Key(layout: layout, end: timeline.end, dwell: clock?.said.dwell ?? [], look: skin.look, tints: tints, cut: cut, blank: blank, density: plate.map.density)
        return StoryInkShelf.shared.image(key) {
            let field = StoryInkField(layout, map: plate.map, look: skin.look, timeline: timeline, elapsed: nil, blank: blank)
            let made = StoryInkPress.image(plate, field: field, look: skin.look, tints: tints)
            return StoryInkArt.image(made.bytes, width: made.width, height: made.height, channels: 4, alpha: .premultipliedLast)
        }
    }
}

enum StoryInkType {
    /// 中文一字一格；西文和数字照正文字体量。
    static func measure(_ face: String?) -> StoryInkLayout.Measure {
        let base: CGFloat = 100
        let font = face.map { CTFontCreateWithName($0 as CFString, base, nil) }
            ?? CTFontCreateUIFontForLanguage(.system, base, nil) ?? CTFontCreateWithName("Helvetica" as CFString, base, nil)
        return { character, size in
            let text = NSAttributedString(string: String(character), attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
            return CTLineGetTypographicBounds(CTLineCreateWithAttributedString(text), nil, nil, nil) / Double(base) * size
        }
    }
}

/// 按给的宽和高算出字号和高度。画布四边多出一圈，给晕开的地方留位置，不占版面。
private struct StoryInkFit: Layout {
    var ask: StoryInkAsk, memo: StoryInkMemo

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 330, height = proposal.height ?? .infinity
        let made = memo.layout(ask, width: min(width, 4000), height: height)
        return CGSize(width: width.isFinite ? width : made.width, height: made.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let box = bounds.insetBy(dx: -StoryInkMap.pad, dy: -StoryInkMap.pad)
        for view in subviews { view.place(at: box.origin, proposal: ProposedViewSize(box.size)) }
    }
}
