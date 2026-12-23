import CheinAssets
import CheinDesign
import SRCore
import SRSkins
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
    /// 背面最下面那一行印刷的话：支线里没写过话、也没拍过照片时才用。
    public var note: String?
    /// 背面：没有 `map` 时按这几站自己画路线图；坐标能用的不到两站就没有这一块。坐标照服务器给的，不换算。
    public var route: [StoryCardStop]
    /// 宠物的图；nil 时用公用的静止图，没下来之前写名字。
    public var petPicture: Image?

    public init(heading: String? = nil, cover: Image? = nil, place: String? = nil, date: String? = nil, serial: String? = nil,
                map: Image? = nil, chapters: [String] = [], photos: [Image] = [], petPicture: Image? = nil, note: String? = nil, route: [StoryCardStop] = []) {
        self.heading = heading; self.cover = cover; self.place = place; self.date = date; self.serial = serial
        self.map = map; self.chapters = chapters; self.photos = photos; self.petPicture = petPicture; self.note = note; self.route = route
    }
}

/// 卡面自己的字体：卡是一张画，整张一起放大缩小，所以字号固定在卡的坐标里。
enum StoryCardFont {
    static func body(_ skin: StorySkin, _ size: Double, _ weight: Font.Weight = .regular) -> Font {
        skin.bodyFont.map { Font.custom($0, fixedSize: size).weight(weight) } ?? .system(size: size, weight: weight)  // 验收放行 S10：卡是一张画，整张一起放大，字号在卡的坐标里
    }
    /// 卡上的小字：四套主题都是系统字，网页也没让它们跟着纸本换。
    static func plain(_ size: Double, _ weight: Font.Weight) -> Font { .system(size: size, weight: weight) }  // 验收放行 S10：同上
    /// 主题名：纸本是宋体，其余系统字。
    static func title(_ skin: StorySkin, _ size: Double) -> Font {
        skin.look == .paper ? .custom("NotoSerifSC-Bold", fixedSize: size) : plain(size, .heavy)  // 验收放行 S10：同上
    }
    static func hand(_ skin: StorySkin, _ size: Double) -> Font {
        skin.handFont.map { Font.custom($0, fixedSize: size) } ?? body(skin, size, .medium)  // 验收放行 S10：卡是一张画，整张一起放大，字号在卡的坐标里
    }

    /// 真字体量出来的半角字宽；汉字就是一个字号宽。先在 100 号量一次，别的字号按比例。
    static func measure(_ text: String, name: String?, bold: Bool) -> StoryCardWords.Measure {
        #if canImport(UIKit)
        let font = name.flatMap { UIFont(name: $0, size: 100) } ?? UIFont.systemFont(ofSize: 100, weight: bold ? .bold : .medium)  // 验收放行 S10：只用来量字宽，不显示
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
    /// 画进分享图里的那张：末世的玻璃后面没有天。
    var shared = false
    @Environment(\.storySkin) private var skin

    private var look: StoryCardLook { StoryCardLook(skin.base, shared: shared) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            StoryCardGround(shared: shared)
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
                StoryDie(roll: die.roll, size: die.size, glowing: true)
                    .overlay { StoryCardDieRim(roll: die.roll) }
                    .rotationEffect(.degrees(die.turn))
                    .offset(x: 10 + die.x - die.size / 2, y: 272 + die.y - die.size / 2)
                    .zIndex(die.top ? 1 : 0)
            }
            footer.frame(width: 256, height: 404, alignment: .bottom).offset(x: 22)
        }
        .frame(width: 300, height: 420)
        .foregroundStyle(Color(look.ink))
    }

    @ViewBuilder private func heroText(_ hero: StoryCardWords.Hero) -> some View {
        let starts = StoryCardFont.wordStarts(hero.text)
        switch hero {
        case .said(let said):
            let measure = StoryCardFont.measure(said.text, name: skin.handFont ?? skin.bodyFont, bold: false)
            StoryCardInk(said: said, lines: StoryCardWords.front(hero, dice: !dice.isEmpty, wordStarts: starts, measure: measure), width: 254)
        case .ending(let text):
            let lines = StoryCardWords.quote(text, dice: !dice.isEmpty, wordStarts: starts,
                                             measure: StoryCardFont.measure(text, name: skin.bodyFont, bold: true))
            StoryCardRows(lines: lines, font: StoryCardFont.body(skin, lines.size, .bold))
        }
    }

    private var footer: some View {
        VStack(spacing: 7.6) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(verbatim: title).font(StoryCardFont.title(skin, 15)).frame(maxWidth: .infinity, alignment: .leading)
                if !ending.isEmpty {
                    Text(verbatim: ending).font(StoryCardFont.plain(13, .medium)).foregroundStyle(Color(look.accent)).layoutPriority(1)
                }
            }
            .frame(height: 18)
            let place = [extras.place, extras.date].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
            if !place.isEmpty || extras.serial?.isEmpty == false {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(verbatim: place).font(.system(size: 11, weight: .semibold, design: .monospaced)).tracking(1.54)  // 验收放行 S10：同上，卡面上的字
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let serial = extras.serial {
                        Text(verbatim: serial).font(.system(size: 11, weight: .bold, design: .monospaced)).layoutPriority(1)  // 验收放行 S10：同上，卡面上的字
                    }
                }
                .foregroundStyle(Color(look.mute))
                .frame(height: 11)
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

    private var look: StoryCardLook { StoryCardLook(skin.base) }
    private var route: StoryCardRoute? { extras.map == nil ? StoryCardRoute(extras.route) : nil }
    private var showsPhotos: Bool { side == nil && !extras.photos.isEmpty }

    var body: some View {
        let route = self.route, mapped = extras.map != nil || route != nil, bare = !mapped && extras.chapters.isEmpty
        ZStack {
            StoryCardGround()
            VStack(alignment: .leading, spacing: 14) {
                if let map = extras.map {
                    map.resizable().aspectRatio(contentMode: .fill)
                        .frame(width: 268, height: 190)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else if let route {
                    StoryCardMap(route: route)
                }
                if !extras.chapters.isEmpty { chapters(mapped: mapped).padding(.horizontal, 2).padding(.vertical, -3) }
                if bare {
                    Text(verbatim: title).font(StoryCardFont.body(skin, 22, .bold)).lineLimit(3).minimumScaleFactor(0.6)
                }
                if let side {
                    StoryCardInk(said: side, lines: StoryCardWords.back(side, wordStarts: StoryCardFont.wordStarts(side.text),
                                                            measure: StoryCardFont.measure(side.text, name: skin.handFont ?? skin.bodyFont, bold: false)), width: 256)
                        .frame(height: 60, alignment: .topLeading)
                } else if showsPhotos {
                    HStack(spacing: 6) {
                        ForEach(Array(extras.photos.prefix(3).enumerated()), id: \.offset) { _, photo in
                            Color.clear.frame(height: 64)
                                .overlay { photo.resizable().aspectRatio(contentMode: .fill) }
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                } else if let note = extras.note, !note.isEmpty {
                    Text(verbatim: "“\(note)”").font(StoryCardFont.plain(13, .regular)).lineSpacing(5).lineLimit(3).foregroundStyle(Color(look.mute))
                }
            }
            .padding(16)
            .frame(width: 300, height: 420, alignment: bare ? .leading : .topLeading)
        }
        .frame(width: 300, height: 420)
        .foregroundStyle(Color(look.ink))
    }

    /// 章再多也排得下：一列不够排两列，再不够就压行高。
    private func chapters(mapped: Bool) -> some View {
        let all = Array(extras.chapters.enumerated())
        let room = 388.0 - (mapped ? 204 : 0) - (side != nil || showsPhotos ? 78 : 0)
        let columns = Double(all.count) * 26 > room ? 2 : 1
        let rows = (all.count + columns - 1) / columns
        let height = min(26, room / Double(max(1, rows)))
        return HStack(alignment: .top, spacing: 8) {
            ForEach(0..<columns, id: \.self) { column in
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(all.dropFirst(column * rows).prefix(rows), id: \.offset) { index, name in
                        HStack(spacing: 8) {
                            Text(verbatim: StoryCardWords.chapterNumber(index, english: lang == .en))
                                .font(StoryCardFont.plain(height * 0.46, .bold))
                                .foregroundStyle(Color(look.ground))
                                .frame(width: height * 0.77, height: height * 0.77)
                                .background(Color(look.accent), in: Circle())
                            Text(verbatim: name).font(StoryCardFont.plain(height * 0.5, .medium)).lineLimit(1).minimumScaleFactor(0.6)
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

/// 四套主题的卡底，数在 `StoryCardLook`。
struct StoryCardGround: View {
    var shared = false
    @Environment(\.storySkin) private var skin

    var body: some View {
        switch StoryCardLook(skin.base, shared: shared).fill {
        case .flat(let color): Color(color)
        case .glow(let top, let edge):
            // 网页是 360 × 336 的椭圆：先画 360 的圆，再压扁。
            RadialGradient(colors: [Color(top), Color(edge)], center: .top, startRadius: 0, endRadius: 360)
                .frame(width: 300, height: 450)
                .scaleEffect(x: 1, y: 336 / 360, anchor: .top)
                .frame(width: 300, height: 420, alignment: .top)
        case .slope(let stops, let degrees):
            let line = StoryCardLook.line(degrees: degrees, width: 300, height: 420)
            LinearGradient(stops: stops.map { .init(color: Color($0.color), location: $0.at) },
                           startPoint: UnitPoint(x: line.x0, y: line.y0), endPoint: UnitPoint(x: line.x1, y: line.y1))
        }
    }
}

/// 卡上那几颗外面多描的一圈，和骰子的棱同一个颜色。照 `.ec-hex`。
private struct StoryCardDieRim: View {
    let roll: DieResult
    @Environment(\.storySkin) private var skin

    var body: some View {
        let state: SRDieMark.State = roll.lucky ? .lucky(roll.shown) : roll.ok ? .passed(roll.shown) : .failed(roll.shown)
        let die = SRDieSkin.make(look: DGLook(rawValue: skin.look.rawValue)!, palette: DGPalette(rawValue: skin.pal.rawValue)!)
        let edge = SRDieMark.make(skin: die, state: state, glowing: true).edge
        Canvas { context, size in
            let k = size.width / 40
            var path = Path()
            path.addLines(SRDieMark.outline.map { CGPoint(x: $0.0 * k, y: $0.1 * k) })
            path.closeSubpath()
            context.stroke(path, with: .color(Color(RGBA(UInt32(edge.dropFirst(), radix: 16) ?? 0))), style: StrokeStyle(lineWidth: 1.3 * k, lineJoin: .round))
        }
        .accessibilityHidden(true)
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

/// 写过的那句，用当时的笔迹，四种材料和写的时候一样。字号先按卡上的地方定好；最小的字号也放不下就整句缩小。
private struct StoryCardInk: View {
    let said: StorySaid, lines: StoryCardLines, width: Double

    var body: some View {
        StoryInkView(said: said, maxSize: lines.size, cut: false, live: false)
            .frame(width: width, height: lines.height)
            .scaleEffect(lines.scale, anchor: .topLeading)
            .frame(width: width, height: lines.height * lines.scale, alignment: .topLeading)
    }
}

/// 这一局的宠物，64 × 64，脚底对齐。图还没进来时在同样大小里写它的名字。
private struct StoryCardPet: View {
    let pet: Pet
    let picture: Image?
    @Environment(\.storySkin) private var skin

    var body: some View {
        Group {
            if let picture { picture.resizable().scaledToFit() } else {
                Text(verbatim: pet.name)
                    .font(StoryCardFont.hand(skin, 22)).lineLimit(1).minimumScaleFactor(0.5)
                    .foregroundStyle(skin.accent)
                    .shadow(color: skin.ground, radius: 3)
            }
        }
        .frame(width: 64, height: 64, alignment: .bottom)
    }

}
