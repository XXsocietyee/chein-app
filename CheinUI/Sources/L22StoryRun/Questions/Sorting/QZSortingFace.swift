import CheinDesign
import CoreText
import SRCore
import SRQuestions
import SRSkins
import SwiftUI
#if canImport(UIKit)
import UIKit
private typealias QZSortingPlatformFont = UIFont
#else
import AppKit
private typealias QZSortingPlatformFont = NSFont
#endif

/// 字体、量字、画那一整张。
enum QZSortingFace {
    /// 纸本用楷体，另外三套系统字；类名粗一号（楷体只有一种粗细）。
    static func text(_ look: Look, _ size: Double, isHead: Bool) -> CTFont {
        look == .paper ? CTFontCreateWithName("CYWenKai-Regular" as CFString, size, nil) : QZSortingPlatformFont.systemFont(ofSize: size, weight: isHead ? .semibold : .medium) as CTFont
    }

    static func measure(_ look: Look) -> QZSortingLayout.Measure {
        let ruler = rulers[look] ?? QZSortingRuler(look)
        return { text, size, isHead in ruler.width(text, size, isHead) }
    }
    private static let rulers: [Look: QZSortingRuler] = Dictionary(uniqueKeysWithValues: Look.allCases.map { ($0, QZSortingRuler($0)) })
}

/// 一个字量一次，记住。排版的纯逻辑可能在别的线程上叫它，所以加锁。
private final class QZSortingRuler: @unchecked Sendable {
    private let lock = NSLock(), body: CTFont, head: CTFont
    private var bodyWidths: [Character: Double] = [:], headWidths: [Character: Double] = [:]

    init(_ look: Look) {
        body = QZSortingFace.text(look, 100, isHead: false); head = QZSortingFace.text(look, 100, isHead: true)
    }

    func width(_ text: String, _ size: Double, _ isHead: Bool) -> Double {
        lock.lock()
        defer { lock.unlock() }
        var sum = 0.0
        for c in text {
            if let w = isHead ? headWidths[c] : bodyWidths[c] { sum += w; continue }
            let key = NSAttributedString.Key(kCTFontAttributeName as String)
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: String(c), attributes: [key: isHead ? head : body]) as CFAttributedString)
            let w = Double(CTLineGetTypographicBounds(line, nil, nil, nil))
            if isHead { headWidths[c] = w } else { bodyWidths[c] = w }
            sum += w
        }
        return sum * size / 100
    }
}

/// 黑底白字，只给着色器取字用。字不变就不重画。
private struct QZSortingWords: View, Equatable {
    var labels: [QZSortingPicture.Label], look: Look, originY: Double

    var body: some View {
        Canvas { c, _ in
            for l in labels {
                let font = Font(QZSortingFace.text(look, l.size, isHead: l.isHead))
                c.draw(Text(l.text).font(font).foregroundStyle(Color.white), at: CGPoint(x: l.x, y: l.y - originY), anchor: l.isTrailing ? .trailing : .leading)
            }
        }
        .background(Color.black)
    }
}

/// 一整张：纸、石板、相纸、墙。左上角是画布的左上角（`canvasTop`）。
struct QZSortingSheet: View {
    var picture: QZSortingPicture, context: QZContext

    var body: some View {
        let skin = context.skin, ink = QZSortingInk(skin), heads = picture.isAcross ? -1 : (headBottom - picture.canvasTop) * 2
        QZSortingWords(labels: picture.labels, look: picture.look, originY: picture.canvasTop).equatable()
            .frame(width: picture.width, height: picture.canvasHeight)
            .layerEffect(ShaderLibrary.bundle(.module).qz_sorting_draw(
                .float3(skin.isLight ? 1.0 : 0.0, heads, ink.boost),
                .color(Color(ink.sheet)), .color(Color(ink.text)), .color(Color(ink.warm)), .color(Color(ink.cool)), .color(Color(ink.wash)),
                .floatArray(picture.packed()), .image(QZOrderFace.noise)), maxSampleOffset: CGSize(width: 90, height: 24))
    }

    /// 类名最后一行的下沿：再往下就是句子，会左右挪。
    private var headBottom: Double {
        let low = picture.labels.filter { $0.isHead }.map { $0.y + $0.size * 0.7 }.max() ?? picture.top
        return low + 2
    }
}

/// 留在故事里的那一张：比纸大一圈，四边是影子。题里做完停下来的也是它，位置一样。
struct QZSortingWhole: View {
    var picture: QZSortingPicture, context: QZContext

    var body: some View {
        QZSortingSheet(picture: picture, context: context)
            .offset(y: picture.canvasTop - picture.keepsakeTop)
            .frame(width: picture.width, height: picture.keepsakeHeight, alignment: .top)
    }
}

/// 玩家亲手划的那条线只在手机里记着：飞回故事时和刚才一模一样。重开以后没有了，就照归类重画一条。
@MainActor
enum QZSortingMemory {
    private struct Kept { var picture: QZSortingPicture, placement: [String: String] }
    private static var kept: [String: Kept] = [:]

    static func keep(_ picture: QZSortingPicture, _ placement: [String: String], _ question: QZQuestion) {
        if kept.count > 24 { kept.removeAll() }
        kept[question.id] = Kept(picture: picture, placement: placement)
    }

    static func picture(_ question: QZQuestion, _ placement: [String: String], _ context: QZContext) -> QZSortingPicture? {
        guard case let .sorting(bins, items) = question.body, bins.count > 1, !placement.isEmpty else { return nil }
        if let old = kept[question.id], old.placement == placement, old.picture.look == context.look, old.picture.width == context.width { return old.picture }
        let measure = QZSortingFace.measure(context.look)
        let (traces, last) = QZSortingStrips.replay(bins: bins, items: items, placement: placement, context: context.sortingDesk, measure: measure)
        let made = bins.count == 2 && last?.isLong != true ? last : QZSortingStrips.picture(bins: bins, items: items, placement: placement, traces: traces, context: context.sortingDesk, measure: measure)
        if let made { keep(made, placement, question) }
        return made
    }
}

/// 做完以后留在故事里的那一张，静态。没送到时重进，外壳给的是一轮，就画那一轮的线，还没分开。
public struct QZSortingKeepsake: View {
    private let question: QZQuestion, answer: QZPayload, context: QZContext

    public init(question: QZQuestion, answer: QZPayload, context: QZContext) {
        self.question = question; self.answer = answer; self.context = context
    }

    public var body: some View {
        if let picture {
            QZSortingWhole(picture: picture, context: context)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken)
        } else {
            Color.clear.frame(height: 1)
        }
    }

    private var confirmed: [String: String] { if case let .placement(map)? = question.confirmed { map } else { [:] } }
    private var placement: [String: String] { if case let .placement(map) = answer { map } else { confirmed } }

    private var picture: QZSortingPicture? {
        guard case let .round(bin, _, inside) = answer else { return QZSortingMemory.picture(question, placement, context) }
        guard case let .sorting(bins, items) = question.body, let k = bins.firstIndex(where: { $0.id == bin }) else { return nil }
        return QZSortingStrips.round(k, bins: bins, items: items, done: confirmed, inside: Set(inside), context: context.sortingDesk, measure: QZSortingFace.measure(context.look))?.picture
    }

    private var spoken: String {
        guard case let .sorting(bins, items) = question.body else { return "" }
        var map = placement
        if case let .round(bin, _, inside) = answer { for id in inside { map[id] = bin } }
        return bins.map { bin in bin.text + "：" + items.filter { map[$0.id] == bin.id }.map(\.text).joined(separator: "，") }.joined(separator: "。")
    }
}
