import CheinAssets
import CheinDesign
import SRCore
import SRStory
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// 卡面上可有可无的东西，全部由主机从服务器读回来再传进来；没有就不画。
public struct StoryCardExtras {
    /// 顶上那行大字；nil 用「收下《主题》的纪念」。
    public var heading: String?
    public var cover: Image?
    public var place: String?, date: String?, serial: String?
    /// 背面：路线图、章名、拍过的照片。
    public var map: Image?, chapters: [String], photos: [Image]
    /// 宠物的图；nil 时去 CheinAssets 找，再没有就写名字。
    public var petPicture: Image?

    public init(heading: String? = nil, cover: Image? = nil, place: String? = nil, date: String? = nil, serial: String? = nil,
                map: Image? = nil, chapters: [String] = [], photos: [Image] = [], petPicture: Image? = nil) {
        self.heading = heading; self.cover = cover; self.place = place; self.date = date; self.serial = serial
        self.map = map; self.chapters = chapters; self.photos = photos; self.petPicture = petPicture
    }
}

extension StoryCardHue {
    var color: Color { let p = parts; return Color(.sRGB, red: p[0] / 255, green: p[1] / 255, blue: p[2] / 255, opacity: 1) }
}

/// 卡面自己的字体：卡是一张画，整张一起放大缩小，所以字号固定在卡的坐标里。
enum StoryCardFont {
    static func body(_ skin: StorySkin, _ size: Double, _ weight: Font.Weight = .regular) -> Font {
        skin.bodyFont.map { Font.custom($0, fixedSize: size).weight(weight) } ?? .system(size: size, weight: weight)
    }
    static func hand(_ skin: StorySkin, _ size: Double) -> Font {
        skin.handFont.map { Font.custom($0, fixedSize: size) } ?? body(skin, size, .medium)
    }

    /// 真字体量出来的半角字宽；汉字就是一个字号宽。先在 100 号量一次，别的字号按比例。
    static func measure(_ text: String, name: String?, bold: Bool) -> StoryCardWords.Measure {
        #if canImport(UIKit)
        let font = name.flatMap { UIFont(name: $0, size: 100) } ?? UIFont.systemFont(ofSize: 100, weight: bold ? .bold : .medium)
        var wide: [Character: Double] = [:]
        for c in Set(text) where !StoryCardWords.isWide(c) {
            wide[c] = Double((String(c) as NSString).size(withAttributes: [.font: font]).width) / 100
        }
        return { c, size in StoryCardWords.isWide(c) ? size : (wide[c] ?? 0.5) * size }
        #else
        return StoryCardWords.plainWidth
        #endif
    }

    /// 可以断开的地方：凡是不在一个词中间的位置。
    static func wordStarts(_ text: String) -> Set<Int> {
        let t = StoryCardWords.clean(text)
        var inside = Set<Int>()
        t.enumerateSubstrings(in: t.startIndex..<t.endIndex, options: [.byWords, .substringNotRequired]) { _, range, _, _ in
            let a = t.distance(from: t.startIndex, to: range.lowerBound), b = t.distance(from: t.startIndex, to: range.upperBound)
            if b - a > 1 { inside.formUnion((a + 1)..<b) }
        }
        return Set(0..<t.count).subtracting(inside)
    }
}

// MARK: - 正面

/// 卡的正面，300 × 420。屏幕上和分享图用的是同一个视图。
struct StoryCardFront: View {
    let title: String
    let ending: String
    let hero: StoryCardWords.Hero?
    let dice: [StoryCardDie]
    let pet: Pet
    let extras: StoryCardExtras
    @Environment(\.storySkin) private var skin

    var body: some View {
        ZStack(alignment: .topLeading) {
            StoryCardGround()
            if let cover = extras.cover {
                cover.resizable().aspectRatio(contentMode: .fill)
                    .frame(width: 300, height: 158).clipped()
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0.62), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
            }
            StoryCardPet(pet: pet, picture: extras.petPicture)
                .offset(x: 220, y: extras.cover == nil ? 18 : 82)
            if let hero {
                heroText(hero)
                    .frame(width: 257, height: dice.isEmpty ? 206 : 134, alignment: .leading)
                    .offset(x: 23, y: extras.cover == nil ? 110 : 142)
            }
            ForEach(Array(dice.enumerated()), id: \.offset) { _, die in
                StoryDieFace(roll: die.roll, size: die.size, turn: die.turn)
                    .offset(x: 10 + die.x - die.size / 2, y: 272 + die.y - die.size / 2)
                    .zIndex(die.top ? 1 : 0)
            }
            footer.frame(width: 256, height: 404, alignment: .bottom).offset(x: 22)
        }
        .frame(width: 300, height: 420)
        .foregroundStyle(skin.ink)
    }

    @ViewBuilder private func heroText(_ hero: StoryCardWords.Hero) -> some View {
        let starts = StoryCardFont.wordStarts(hero.text)
        switch hero {
        case .said(let said):
            let measure = StoryCardFont.measure(said.text, name: skin.handFont ?? skin.bodyFont, bold: false)
            StoryCardInk(lines: StoryCardWords.front(hero, dice: !dice.isEmpty, wordStarts: starts, measure: measure))
        case .ending(let text):
            let lines = StoryCardWords.front(hero, dice: !dice.isEmpty, wordStarts: starts,
                                             measure: StoryCardFont.measure(text, name: skin.bodyFont, bold: true))
            StoryCardRows(lines: lines, font: StoryCardFont.body(skin, lines.size, .bold))
        }
    }

    private var footer: some View {
        VStack(spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(verbatim: title).font(StoryCardFont.body(skin, 15, .bold)).frame(maxWidth: .infinity, alignment: .leading)
                if !ending.isEmpty {
                    Text(verbatim: ending).font(StoryCardFont.body(skin, 13, .medium)).foregroundStyle(skin.accent).layoutPriority(1)
                }
            }
            let place = [extras.place, extras.date].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
            if !place.isEmpty || extras.serial?.isEmpty == false {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(verbatim: place).frame(maxWidth: .infinity, alignment: .leading)
                    if let serial = extras.serial { Text(verbatim: serial) }
                }
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(skin.inkSoft)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }
}

// MARK: - 背面

/// 路线图、章名、支线里写过的话。
struct StoryCardBack: View {
    let title: String
    let side: StorySaid?
    let extras: StoryCardExtras
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang

    private var bare: Bool { extras.map == nil && extras.chapters.isEmpty }
    private var showsPhotos: Bool { side == nil && !extras.photos.isEmpty }

    var body: some View {
        ZStack {
            StoryCardGround()
            VStack(alignment: .leading, spacing: 14) {
                if let map = extras.map {
                    map.resizable().aspectRatio(contentMode: .fill)
                        .frame(width: 268, height: 190)
                        .clipShape(RoundedRectangle(cornerRadius: min(14, StoryCardGround.corner(skin.look)), style: .continuous))
                }
                if !extras.chapters.isEmpty { chapters }
                if bare {
                    Text(verbatim: title).font(StoryCardFont.body(skin, 22, .bold)).lineLimit(3).minimumScaleFactor(0.6)
                }
                if let side {
                    StoryCardInk(lines: StoryCardWords.back(side, wordStarts: StoryCardFont.wordStarts(side.text),
                                                            measure: StoryCardFont.measure(side.text, name: skin.handFont ?? skin.bodyFont, bold: false)))
                        .frame(height: 60, alignment: .leading)
                        .padding(.leading, 4)
                } else if showsPhotos {
                    HStack(spacing: 6) {
                        ForEach(Array(extras.photos.prefix(3).enumerated()), id: \.offset) { _, photo in
                            Color.clear.frame(height: 64)
                                .overlay { photo.resizable().aspectRatio(contentMode: .fill) }
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                }
            }
            .padding(16)
            .frame(width: 300, height: 420, alignment: bare ? .leading : .topLeading)
        }
        .frame(width: 300, height: 420)
        .foregroundStyle(skin.ink)
    }

    /// 章再多也排得下：一列不够排两列，再不够就压行高。
    private var chapters: some View {
        let all = Array(extras.chapters.enumerated())
        let room = 388.0 - (extras.map == nil ? 0 : 204) - (side != nil || showsPhotos ? 78 : 0)
        let columns = Double(all.count) * 26 > room ? 2 : 1
        let rows = (all.count + columns - 1) / columns
        let height = min(26, room / Double(max(1, rows)))
        return HStack(alignment: .top, spacing: 8) {
            ForEach(0..<columns, id: \.self) { column in
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(all.dropFirst(column * rows).prefix(rows), id: \.offset) { index, name in
                        HStack(spacing: 8) {
                            Text(verbatim: StoryCardWords.chapterNumber(index, english: lang == .en))
                                .font(StoryCardFont.body(skin, height * 0.46, .bold))
                                .foregroundStyle(skin.ground)
                                .frame(width: height * 0.77, height: height * 0.77)
                                .background(skin.accent, in: Circle())
                            Text(verbatim: name).font(StoryCardFont.body(skin, height * 0.5, .medium)).lineLimit(1).minimumScaleFactor(0.6)
                        }
                        .frame(height: height)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

// MARK: - 零件

/// 四套主题的卡底，颜色只从皮肤取。
struct StoryCardGround: View {
    @Environment(\.storySkin) private var skin

    static func corner(_ look: Look) -> CGFloat {
        switch look { case .stardust, .survival: 22; case .paper: 6; case .cyber: 14 }
    }

    var body: some View {
        ZStack {
            skin.ground
            switch skin.look {
            case .stardust: RadialGradient(colors: [skin.ink.opacity(0.10), skin.ink.opacity(0)], center: .top, startRadius: 0, endRadius: 340)
            case .paper: skin.ink.opacity(0.03)
            case .survival: skin.ink.opacity(0.14)
            case .cyber: LinearGradient(colors: [skin.accent.opacity(0.18), skin.accent.opacity(0)], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
    }
}

/// 断好的几行，一行一个 Text，不再让系统重新断。
struct StoryCardRows: View {
    let lines: StoryCardLines
    let font: Font

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(lines.lines.enumerated()), id: \.offset) { _, line in
                Text(verbatim: line).font(font).lineLimit(1).fixedSize().frame(height: lines.lineHeight)
            }
        }
        .scaleEffect(lines.scale, anchor: .leading)
        .frame(height: lines.height * lines.scale, alignment: .leading)
    }
}

/// 写过的话的占位画法。A2-d 的 `StoryInkView(said:maxSize:cut:live:)` 合进来以后由组长换掉。
private struct StoryCardInk: View {
    let lines: StoryCardLines
    @Environment(\.storySkin) private var skin

    var body: some View {
        let rows = StoryCardRows(lines: lines, font: StoryCardFont.hand(skin, lines.size))
        switch skin.look {
        case .stardust: rows.foregroundStyle(skin.ink).shadow(color: skin.ink.opacity(0.35), radius: 5)
        case .paper: rows.foregroundStyle(skin.ink)
        case .survival:
            rows.foregroundStyle(skin.ground)
                .padding(.horizontal, 5)
                .background(StoryCardTorn().fill(skin.ink))
                .padding(.horizontal, -5)
        case .cyber: rows.foregroundStyle(skin.accent).shadow(color: skin.accent.opacity(0.8), radius: 6)
        }
    }
}

/// 末世那块撕过的底：边上的毛口由位置定，每次都一样。
private struct StoryCardTorn: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let step: CGFloat = 5
        func bite(_ t: CGFloat, _ k: CGFloat) -> CGFloat { (sin(t * 0.61 + k) + sin(t * 1.73 + k * 2)) * 1.3 }
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        for x in stride(from: r.minX, through: r.maxX, by: step) { p.addLine(to: CGPoint(x: x, y: r.minY + bite(x, 1))) }
        for y in stride(from: r.minY, through: r.maxY, by: step) { p.addLine(to: CGPoint(x: r.maxX + bite(y, 2), y: y)) }
        for x in stride(from: r.maxX, through: r.minX, by: -step) { p.addLine(to: CGPoint(x: x, y: r.maxY + bite(x, 3))) }
        for y in stride(from: r.maxY, through: r.minY, by: -step) { p.addLine(to: CGPoint(x: r.minX + bite(y, 4), y: y)) }
        p.closeSubpath()
        return p
    }
}

/// 这一局的宠物，64 × 64，脚底对齐。图还没进来时在同样大小里写它的名字。
private struct StoryCardPet: View {
    let pet: Pet
    let picture: Image?
    @Environment(\.storySkin) private var skin

    var body: some View {
        Group {
            if let shown { shown.resizable().scaledToFit() } else {
                Text(verbatim: pet.name)
                    .font(StoryCardFont.hand(skin, 22)).lineLimit(1).minimumScaleFactor(0.5)
                    .foregroundStyle(skin.accent)
                    .shadow(color: skin.ground, radius: 3)
            }
        }
        .frame(width: 64, height: 64, alignment: .bottom)
    }

    private var shown: Image? {
        if let picture { return picture }
        #if canImport(UIKit)
        return CheinAssets.uiImage("story-run/pet/\(pet.rawValue).png").map { Image(uiImage: $0) }
        #else
        return nil
        #endif
    }
}

/// 一颗掷过的二十面骰，画法和路径照原型 `D20`（40 × 40）。正文句尾、结局、纪念卡都用它。
struct StoryDieFace: View {
    let roll: DieResult, size: Double
    var turn = 0.0
    @Environment(\.storySkin) private var skin
    @Environment(\.accessibilityDifferentiateWithoutColor) private var withoutColor

    private static let hex: [(Double, Double)] = [(20, 1.5), (36.5, 11), (36.5, 29), (20, 38.5), (3.5, 29), (3.5, 11)]
    private static let face: [(Double, Double)] = [(20, 9), (30.5, 27), (9.5, 27)]
    private static let ridges: [[(Double, Double)]] = [
        [(20, 1.5), (20, 9)], [(36.5, 11), (20, 9), (3.5, 11)], [(36.5, 11), (30.5, 27)], [(3.5, 11), (9.5, 27)],
        [(36.5, 29), (30.5, 27)], [(3.5, 29), (9.5, 27)], [(20, 38.5), (30.5, 27), (9.5, 27), (20, 38.5)]
    ]

    var body: some View {
        let tint = StoryCardTint(look: skin.look, pal: skin.pal, ok: roll.ok, lucky: roll.lucky), unit = size / 40
        ZStack {
            outline(Self.hex, unit, closed: true).fill(tint.outer.color)
            outline(Self.face, unit, closed: true).fill(tint.inner.color)
            ForEach(Self.ridges.indices, id: \.self) { i in
                outline(Self.ridges[i], unit, closed: false).stroke(tint.edge.color, style: StrokeStyle(lineWidth: 1.1 * unit, lineJoin: .round))
            }
            outline(Self.hex, unit, closed: true)
                .stroke(tint.edge.color, style: StrokeStyle(lineWidth: 1.3 * unit, lineJoin: .round, dash: withoutColor && !roll.ok ? [CGFloat(3 * unit), CGFloat(2 * unit)] : []))
            Text(verbatim: "\(roll.shown)")
                .font(.system(size: size * 0.37, weight: .bold))
                .lineLimit(1).minimumScaleFactor(0.4)
                .frame(width: size * 0.6)
                .foregroundStyle(tint.number.color)
                .shadow(color: roll.lucky ? .clear : tint.number.color.opacity(0.75), radius: 4.5)
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(turn))
    }

    private func outline(_ points: [(Double, Double)], _ unit: Double, closed: Bool) -> Path {
        var p = Path()
        p.addLines(points.map { CGPoint(x: $0.0 * unit, y: $0.1 * unit) })
        if closed { p.closeSubpath() }
        return p
    }
}
