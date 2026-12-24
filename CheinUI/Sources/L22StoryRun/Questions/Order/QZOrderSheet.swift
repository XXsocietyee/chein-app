import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 一条或一整张的底：影子、纸、边。不随时间变，拆出来免得每帧重画。
struct QZOrderPaper: View, Equatable {
    var look: Look, palette: Palette, width: Double, height: Double
    /// 题面里的第几条，只用来错开纹理。
    var index: Int
    var isWhole = false

    private var skin: Skin { .of(look, palette) }
    private var shape: QZOrderShape { QZOrderShape(look: look, width: width, height: height) }

    var body: some View {
        let ink = QZOrderInk(skin), light = skin.isLight
        ZStack {
            switch look {
            case .paper:
                shape.fill(Color(ink.fiber))
                grain(QZOrderShape(look: look, width: width, height: height, inset: 2.6), ink.sheet)
            case .survival:
                grain(shape, ink.sheet)
                ZStack {
                    shape.stroke(Color.black.opacity(0.42), lineWidth: 2.4).offset(y: -0.9)
                    shape.stroke(Color.white.opacity(0.3), lineWidth: 1.5).offset(y: 0.8)
                }
                .clipShape(shape)
            case .cyber:
                grain(shape, ink.sheet)
                if isWhole { rim(Color(ink.rim)) } else {
                    shape.stroke(Color(skin.ink).opacity(0.2), lineWidth: 1)
                    Canvas { c, _ in
                        let p = QZOrderLayout.pad
                        for x in [p + 6, p + width - 6] { for y in [p + 6, p + height - 6] {
                            c.fill(Path(ellipseIn: CGRect(x: x - 1.3, y: y - 1.3, width: 2.6, height: 2.6)), with: .color(Color(skin.ink).opacity(0.3)))
                        } }
                    }
                }
            case .stardust:
                grain(shape, isWhole ? RGBA(0x121212) : ink.sheet)
                if light && !isWhole { shape.stroke(Color.black.opacity(0.08), lineWidth: 0.5) }
            }
        }
        .frame(width: width + QZOrderLayout.pad * 2, height: height + QZOrderLayout.pad * 2)
        .drawingGroup()
    }

    private func grain(_ shape: QZOrderShape, _ color: RGBA) -> some View {
        shape.fill(Color(color)).colorEffect(ShaderLibrary.bundle(.module).qz_order_sheet(
            .float4(look.qzOrderCode, Double(index), height, isWhole ? 1.0 : 0.0), .float2(width, QZOrderInk.photo(skin)), .image(QZOrderFace.noise)))
    }

    /// 整块灯箱亮起来的那圈边。
    private func rim(_ color: Color) -> some View {
        let p = QZOrderLayout.pad, box = Path(roundedRect: CGRect(x: p + 4, y: p + 4, width: width - 8, height: height - 8), cornerRadius: 3)
        let layers: [(Double, Double)] = [(15, 0.09), (10, 0.16), (6, 0.36), (3.2, 0.95)]
        return ZStack {
            ForEach(0..<layers.count, id: \.self) { i in box.stroke(color.opacity(layers[i].1), style: StrokeStyle(lineWidth: layers[i].0, lineJoin: .round)) }
            box.stroke(Color.white.opacity(0.95), style: StrokeStyle(lineWidth: 1.3, lineJoin: .round))
        }
        .clipShape(shape)
    }
}

/// 句子。`rows` 是从上到下每一条折好的行。
struct QZOrderWords: View, Equatable {
    var rows: [[String]], look: Look, layout: QZOrderLayout, color: RGBA

    var body: some View {
        let nudge = QZOrderEdge.y(60, look) * 0.6, font = Font(QZOrderFace.text(look, layout.fontSize)), ruler = QZOrderFace.measure(look)
        let placed: [[[QZOrderLayout.Piece]]] = rows.map { lines in lines.map { line in QZOrderLayout.pieces(line) { ruler($0, layout.fontSize) } } }
        Canvas { c, _ in
            for (n, lines) in placed.enumerated() {
                let start = QZOrderLayout.pad + Double(n) * layout.row + (layout.row - Double(lines.count) * layout.lineHeight) / 2 + nudge
                for (k, line) in lines.enumerated() {
                    for piece in line {
                        c.draw(Text(piece.text).font(font).foregroundStyle(Color(color)),
                               at: CGPoint(x: QZOrderLayout.pad + layout.textX + piece.x, y: start + (Double(k) + 0.5) * layout.lineHeight), anchor: .leading)
                    }
                }
            }
        }
        .frame(width: layout.width + QZOrderLayout.pad * 2, height: Double(rows.count) * layout.row + QZOrderLayout.pad * 2)
    }
}

/// 大词和走过的痕迹。`shift` 是这一块从整张的哪个高度开始。
struct QZOrderReveal: View {
    var look: Look, skin: Skin, layout: QZOrderLayout, word: Path, height: Double, shift: Double, index: Int
    var isWhole = false, time = 0.0, wordAt = -1.0, tornTop = 0.0, tornBottom = 0.0, isDead = false, reduced = false
    /// 前 `rows` 个是每一行的时刻，后面是拍的每一下。
    var data: [Float] = [0, 0], rows = 2

    private func first(_ ink: QZOrderInk) -> RGBA {
        switch look {
        case .paper: return ink.wash
        case .survival: return skin.deep
        case .cyber, .stardust: return ink.tube
        }
    }

    var body: some View {
        let ink = QZOrderInk(skin), full = height + QZOrderLayout.pad * 2, wide = layout.revealWidth
        ZStack {
            Color.black
            // 服务器没说对、也没给露的字之前，这里连词的影子都没有
            if isWhole || wordAt >= 0 {
                word.offsetBy(dx: -layout.revealX, dy: QZOrderLayout.pad - shift).fill(Color.white)
            }
        }
        .frame(width: wide, height: full)
        .clipped()
        .layerEffect(ShaderLibrary.bundle(.module).qz_order_trace(
            .float4(layout.revealX, height, Double(index), look.qzOrderCode), .float4(tornTop, tornBottom, isDead ? 1.0 : 0.0, isWhole ? 1.0 : 0.0),
            .float4(time, wordAt, reduced ? 1.0 : 0.0, QZOrderInk.photo(skin)), .float2(layout.column, Double(rows)),
            .color(Color(first(ink))), .color(Color(ink.wet)), .floatArray(data), .image(QZOrderFace.noise)), maxSampleOffset: CGSize(width: 6, height: 6))
        .frame(width: layout.width + QZOrderLayout.pad * 2, height: full, alignment: .trailing)
        .offset(x: -QZOrderLayout.pad)
    }
}

/// 灯管照在箱子上的光。
struct QZOrderHalo: View, Equatable {
    var word: Path, layout: QZOrderLayout, height: Double, shift: Double, color: RGBA

    var body: some View {
        let p = QZOrderLayout.pad, far = 48.0
        // 每条只拿自己那截字去化开，往外散，不在条边上切
        let glow = word.offsetBy(dx: p, dy: p - shift).fill(Color(color))
            .frame(width: layout.width + p * 2, height: height + p * 2)
            .clipped()
            .padding(far)
            .blur(radius: 14.6)
        ZStack {
            glow
            glow.opacity(0.5).blendMode(.plusLighter)
        }
        .drawingGroup()
        .padding(-far)
    }
}

/// 长合以后的那一张。飞回故事、留在故事里的都是它。
struct QZOrderWhole: View {
    var look: Look, palette: Palette, layout: QZOrderLayout, lines: [[String]], word: Path
    /// 末世的金线描到几成。
    var gold = 1.0

    var body: some View {
        let skin = Skin.of(look, palette), ink = QZOrderInk(skin)
        ZStack {
            QZOrderPaper(look: look, palette: palette, width: layout.width, height: layout.height, index: 0, isWhole: true).equatable()
            if look == .cyber {
                QZOrderHalo(word: word, layout: layout, height: layout.height, shift: 0, color: ink.tube).equatable()
                    .clipShape(QZOrderShape(look: look, width: layout.width, height: layout.height)).blendMode(.plusLighter).opacity(0.85)
            }
            QZOrderReveal(look: look, skin: skin, layout: layout, word: word, height: layout.height, shift: 0, index: 0, isWhole: true)
            QZOrderWords(rows: lines, look: look, layout: layout, color: look == .stardust ? QZOrderInk.developed : ink.text).equatable()
            if look == .survival { QZOrderGold(layout: layout, progress: gold, color: skin.gold) }
        }
        .frame(width: layout.width + QZOrderLayout.pad * 2, height: layout.height + QZOrderLayout.pad * 2)
    }
}

/// 末世：金线从右往左把每条缝描上。
struct QZOrderGold: View {
    var layout: QZOrderLayout, progress: Double, color: RGBA

    var body: some View {
        Canvas { c, _ in
            let n = layout.lines.count, w = layout.width, p = QZOrderLayout.pad
            for k in 1..<max(2, n) where n > 1 {
                let long = min(1, max(0, progress * 1.35 - Double(k - 1) * 0.35 / Double(n))) * w
                guard long > 1 else { continue }
                var path = Path()
                for x in stride(from: w, through: w - long, by: -1.5) {
                    let at = CGPoint(x: p + x, y: p + Double(k) * layout.row + QZOrderEdge.y(x, .survival))
                    if x == w { path.move(to: at) } else { path.addLine(to: at) }
                }
                c.stroke(path, with: .color(Color(color)), style: StrokeStyle(lineWidth: 3.1, lineCap: .round, lineJoin: .round))
                c.stroke(path, with: .color(Color(RGBA(0xfff6d6, 0.75))), style: StrokeStyle(lineWidth: 0.9, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(width: layout.width + QZOrderLayout.pad * 2, height: layout.height + QZOrderLayout.pad * 2)
    }
}

/// 做完以后留在故事里的那一张，静态。
public struct QZOrderKeepsake: View {
    private let context: QZContext, layout: QZOrderLayout, word: Path, spoken: String, texts: [String]

    public init(question: QZQuestion, answer: QZPayload, context: QZContext) {
        self.context = context
        var items: [QZItem] = [], given: String?
        if case let .order(all, w) = question.body { items = all; given = w }
        if case let .order(ids) = answer {
            let sorted = ids.compactMap { id in items.first { $0.id == id } }
            if sorted.count == items.count { items = sorted }
        }
        let letters = QZOrderWord(given)
        texts = items.map(\.text)
        layout = QZOrderFace.layout(texts, context, hasWord: question.hasWord)
        word = QZOrderFace.word(letters, layout, context.look)
        spoken = QZOrderVoice.right(given)
    }

    public var body: some View {
        QZOrderWhole(look: context.look, palette: context.palette, layout: layout, lines: layout.lines, word: word)
            .frame(width: context.width)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(texts.joined(separator: "，然后，"))
            .accessibilityValue(spoken)
    }
}
