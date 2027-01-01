import CheinAssets
import CheinDesign
import SRCore
import SRSkins
import SRStory
import SwiftUI

/// 路上收的那一排：邮票、星图徽章、天气徽章、车票。
struct StoryStampShelf: View {
    let stamps: [StoryStamp], all: Int
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(StoryToolsCopy.stamps(skin.look).text(lang)).font(StorySkin.ui(14 * unit, .bold)).foregroundStyle(skin.ink)
                Spacer(minLength: 8)
                Text(StoryToolsCopy.stampCount(stamps.count, all, skin.look).text(lang)).font(StorySkin.ui(12.5 * unit, .medium).monospacedDigit()).foregroundStyle(Color(skin.base.mute))
            }
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            if !stamps.isEmpty { StoryStampRow(stamps: stamps) }
        }
    }
}

/// 横着一排，放不下就往左滑。
struct StoryStampRow: View {
    let stamps: [StoryStamp]
    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 8) { ForEach(stamps) { StoryStampView(stamp: $0) } }.padding(.horizontal, 2).padding(.top, 6).padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
    }
}

/// 一枚。四种材料四种形状，有照片就用照片。小的放在背包里；大的是刚盖上那一下。
struct StoryStampView: View {
    let stamp: StoryStamp
    var isBig = false
    /// 盖上以后过了几秒。小的都是盖好的。
    var marked = 99.0
    /// 邮戳上刻的字，只有大的邮票有。
    var topic = ""
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang

    private var u: CGFloat { StoryStampSize(skin.look, big: isBig).unit }

    var body: some View {
        Group {
            switch skin.look {
            case .paper: postage
            case .stardust: medal
            case .survival: pin
            case .cyber: ticket
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: stamp.name)).accessibilityAddTraits(.isImage)
    }

    private var number: String { "No." + (stamp.number < 10 ? "0" : "") + "\(stamp.number)" }
    private var quiet: Color { Color(skin.base.mute) }

    // MARK: 纸本：邮票

    private var postage: some View {
        VStack(alignment: .leading, spacing: isBig ? 5 : 3) {
            picture(paper: StoryPaint.stampBlank, ink: StoryPaint.stampInk).saturation(0.82).contrast(1.06).frame(maxWidth: .infinity, maxHeight: .infinity).clipped()
            Text(verbatim: stamp.name).font(StorySkin.ui(isBig ? 11 : 7.5, .bold, serif: true)).foregroundStyle(Color(RGBA(0x1D1A16))).lineLimit(isBig ? 2 : 1)
            Text(verbatim: number).font(StorySkin.ui(isBig ? 8.5 : 5.5, .bold, serif: true)).tracking(isBig ? 0.68 : 0.44).foregroundStyle(StoryPaint.stampInk).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(u * 0.78).frame(width: u * 9, height: u * 11)
        .background(StoryPaint.stampPaper)
        .clipShape(StoryPerforated(unit: u))
        .overlay(alignment: .topTrailing) { if isBig { postmark.offset(x: 18, y: -14) } }
        .shadow(color: .black.opacity(0.35), radius: 9, y: 8)
    }

    /// 邮戳：从 1.5 倍、-22° 压下来，停在 -14°。
    private var postmark: some View {
        let q = StoryToolsFace.press(StoryStampFlight.part(marked, over: StoryStampFlight.press)), ink = StoryPaint.stampInk
        return ZStack {
            Circle().stroke(ink, lineWidth: 2.76).frame(width: 69, height: 69)
            Circle().stroke(ink, lineWidth: 1.15).frame(width: 50.6, height: 50.6)
            Text(verbatim: String(topic.prefix(4))).font(StorySkin.ui(11, .bold, serif: true)).tracking(1).foregroundStyle(ink)
            StoryPostWaves().stroke(ink, lineWidth: 2.3)
        }
        .frame(width: 92, height: 92)
        .rotationEffect(.degrees(-22 + 8 * q)).scaleEffect(1.5 - 0.5 * q)
        .opacity(0.78 * StoryStampFlight.part(marked, over: 0.12))
    }

    // MARK: 星尘：星图徽章

    private var medal: some View {
        let chart = StoryStarChart(index: stamp.number - 1, name: stamp.name), size = u * 136
        return VStack(spacing: isBig ? 9 : 5) {
            ZStack {
                Circle().fill(Color(RGBA(0x0E101A, 0.42)))
                Circle().fill(RadialGradient(colors: [Color(RGBA(0, 0)), Color(RGBA(0, 0.32))], center: .center, startRadius: size * 0.41, endRadius: size * 0.707))
                picture(paper: Color(RGBA(0x0D0F18)), ink: StoryPaint.light).saturation(0.65)
                    .overlay(StoryPaint.dark.opacity(0.42))
                    .overlay { RadialGradient(colors: [Color(RGBA(0x465ABE, 0.08)), Color(RGBA(0x060816, 0.6))], center: UnitPoint(x: 0.5, y: 0.38), startRadius: 0, endRadius: size * 0.55) }
                    .clipShape(Circle()).padding(size * 0.15)
                stars(chart, size)
                if isBig { StoryRingText(text: ring, size: size) }
                Circle().strokeBorder(StoryRim.chroma, lineWidth: max(1, u * 1.6))
            }
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(isBig ? 0.5 : 0.25), radius: u * 20, y: u * 18)
            Text(verbatim: stamp.name).font(StorySkin.ui(isBig ? 15 : 11.5, .semibold)).foregroundStyle(skin.ink).lineLimit(1).frame(minHeight: isBig ? 19.5 : 15)
            if isBig { small(number) }
        }
        .frame(width: isBig ? 156 : 80)
    }

    private var ring: String { let one = number + " · " + StoryToolsCopy.starRing.text(lang) + " · "; return one + one + one }

    private func stars(_ chart: StoryStarChart, _ size: CGFloat) -> some View {
        let k = Double(size) / 100, t = marked
        func at(_ s: StoryStarChart.Star) -> CGPoint { CGPoint(x: s.x * k, y: s.y * k) }
        return ZStack {
            Path { p in for s in chart.dust { p.addEllipse(in: CGRect(x: (s.x - s.r) * k, y: (s.y - s.r) * k, width: s.r * 2 * k, height: s.r * 2 * k)) } }.fill(StoryPaint.light.opacity(0.55))
            Path { $0.addLines(chart.stars.map(at)) }.trim(from: 0, to: StoryToolsFace.draw(StoryStampFlight.part(t, delay: 0.15, over: StoryStampFlight.draw)))
                .stroke(StoryPaint.light.opacity(0.86), style: StrokeStyle(lineWidth: 0.6 * k, lineCap: .round, lineJoin: .round))
            Path { $0.addLines(chart.branch.map(at)) }.trim(from: 0, to: StoryToolsFace.draw(StoryStampFlight.part(t, delay: 0.7, over: StoryStampFlight.draw)))
                .stroke(StoryPaint.light.opacity(0.86), style: StrokeStyle(lineWidth: 0.6 * k, lineCap: .round))
            ForEach(Array(chart.stars.enumerated()), id: \.offset) { i, s in
                Circle().fill(StoryPaint.light).shadow(color: StoryPaint.light.opacity(0.95), radius: 1.4 * k)
                    .frame(width: s.r * 2 * k, height: s.r * 2 * k)
                    .scaleEffect(StoryToolsFace.pop(StoryStampFlight.part(t, delay: 0.25 + Double(i) * 0.1, over: 0.45)))
                    .position(at(s))
            }
        }
        .frame(width: size, height: size)
    }

    // MARK: 末世：天气徽章

    private var pin: some View {
        let sky = StoryPinSky(skin.pal), c = sky.colors.map { Color($0) }, size = u * 124
        return VStack(spacing: 0) {
            Circle().fill(AngularGradient(colors: [0xF6F8FA, 0x9AA3AD, 0xEEF1F4, 0x78828D, 0xDFE4E8, 0xF6F8FA].map { Color(RGBA($0)) }, center: .center, angle: .degrees(120)))
                .overlay {
                    ZStack {
                        LinearGradient(stops: [.init(color: c[0], location: 0), .init(color: c[1], location: 0.55), .init(color: c[2], location: 1)], startPoint: .top, endPoint: .bottom)
                        icon(sky).frame(width: size * 0.49, height: size * 0.49).shadow(color: .black.opacity(0.35), radius: u, y: u * 1.5)
                        GeometryReader { box in
                            let w = box.size.width, h = box.size.height
                            Ellipse().fill(LinearGradient(colors: [StoryPaint.light.opacity(0.42), StoryPaint.light.opacity(0)], startPoint: .top, endPoint: .bottom))
                                .frame(width: w * 0.72, height: h * 0.38).position(x: w / 2, y: h * 0.24)
                            if isBig { shine(w) }
                        }
                    }
                    .clipShape(Circle()).padding(u * 6)
                }
                .frame(width: size, height: size)
                .shadow(color: .black.opacity(0.38), radius: u * 15, y: u * 14)
            Text(verbatim: stamp.name).font(StorySkin.ui(isBig ? 14 : 11, .bold)).foregroundStyle(StoryPaint.light).lineLimit(1).frame(maxWidth: isBig ? 116 : 62)
                .padding(.horizontal, isBig ? 20 : 10).padding(.vertical, isBig ? 7 : 4)
                .background { StoryRibbon(cut: u * 10).fill(LinearGradient(colors: [Color(RGBA(0x26303A)), Color(RGBA(0x161D24))], startPoint: .top, endPoint: .bottom)).shadow(color: .black.opacity(0.3), radius: 4, y: 4) }
                .padding(.top, isBig ? -20 : -9)
            if isBig { small(StoryToolsCopy.sky(sky).text(lang) + " · " + number).padding(.top, 8) }
        }
        .frame(width: isBig ? 156 : 82)
    }

    @ViewBuilder private func icon(_ sky: StoryPinSky) -> some View {
        let name = switch sky { case .storm: "cloud.bolt.fill"; case .rain: "cloud.rain.fill"; case .snow: "snowflake"; case .clear: "sun.max.fill"; case .fog: "cloud.fog.fill" }
        Image(systemName: name).resizable().scaledToFit().symbolRenderingMode(.palette)
            .foregroundStyle(StoryPaint.light, sky == .storm ? Color(RGBA(0xFFD54A)) : StoryPaint.light)
    }

    /// 珐琅上扫过去的一道光。
    private func shine(_ w: CGFloat) -> some View {
        let q = StoryToolsFace.draw(StoryStampFlight.part(marked, delay: 0.1, over: StoryStampFlight.sweep))
        return LinearGradient(colors: [StoryPaint.light.opacity(0), StoryPaint.light.opacity(0.7), StoryPaint.light.opacity(0)], startPoint: .leading, endPoint: .trailing)
            .frame(width: w * 0.6, height: w * 1.6).rotationEffect(.degrees(25)).position(x: w * (-0.6 + 2.2 * q), y: w / 2)
    }

    // MARK: 城市：车票

    private var ticket: some View {
        let dark = Color(RGBA(0x0B0C0F)), line = Color(skin.base.accent), size: CGFloat = isBig ? 19 : 11.5
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: u * 7) {
                Text(verbatim: "\(stamp.chapter)").font(StorySkin.ui(isBig ? 11 : 7, .heavy)).foregroundStyle(line).frame(width: u * 20, height: u * 20).background(dark, in: Circle())
                if isBig { Text(StoryToolsCopy.line(stamp.chapter).text(lang)).font(StorySkin.ui(11.5, .bold)).tracking(0.69).foregroundStyle(dark).lineLimit(1) }
            }
            .padding(.horizontal, u * 10).frame(maxWidth: .infinity, alignment: .leading).frame(height: u * 30).background(line)
            VStack(alignment: .leading, spacing: 3) {
                if isBig { Text(verbatim: "STATION " + number).font(StorySkin.ui(9, .bold).monospaced()).tracking(1.26).foregroundStyle(Color(RGBA(0x4B4E57))) }
                Text(verbatim: stamp.name).font(StorySkin.ui(size, .heavy)).foregroundStyle(Color(RGBA(0x111216))).lineLimit(1).frame(maxWidth: u * 204 * (isBig ? 0.75 : 0.74), alignment: .leading)
            }
            .padding(.top, u * 8).padding(.leading, u * 12).frame(maxHeight: .infinity, alignment: .top)
            LinearGradient(colors: [Color(RGBA(0x34343A)), Color(RGBA(0x141417))], startPoint: .top, endPoint: .bottom).frame(height: u * 17)
        }
        .overlay(alignment: .bottomTrailing) {
            if isBig {
                let q = StoryToolsFace.press(StoryStampFlight.part(marked, delay: 0.1, over: 0.3))
                Text(StoryToolsCopy.checked.text(lang)).font(StorySkin.ui(10, .bold).monospaced()).tracking(0.8).foregroundStyle(Color(RGBA(0xA3221B)))
                    .scaleEffect(1.4 - 0.4 * q).rotationEffect(.degrees(-6)).opacity(StoryStampFlight.part(marked, delay: 0.1, over: 0.15)).padding(.trailing, 10).padding(.bottom, 24)
            }
        }
        .frame(width: u * 204, height: u * 128)
        .background(Color(RGBA(0xEEECE5)))
        .clipShape(StoryTicketShape(corner: u * 10, hole: u * 8 * StoryToolsFace.pop(StoryStampFlight.part(marked, over: StoryStampFlight.punch))))
        .shadow(color: .black.opacity(0.45), radius: u * 8, y: u * 12)
    }

    private func small(_ text: String) -> some View { Text(verbatim: text).font(StorySkin.ui(11.5, .semibold)).tracking(1.15).foregroundStyle(quiet).lineLimit(1) }

    private func picture(paper: Color, ink: Color) -> some View {
        paper.overlay {
            StoryThingPicture(url: stamp.photo ?? stamp.cover) { Text(verbatim: "\(stamp.number)").font(StorySkin.ui(isBig ? 46 : 26, .black, serif: true)).foregroundStyle(ink.opacity(0.7)) }
                .scaledToFill()
        }
    }
}

/// 图；没有、还没下来、下不来，都先放后面那个。
struct StoryThingPicture<Fallback: View>: View {
    let url: URL?
    @ViewBuilder let fallback: Fallback
    var body: some View {
        if let url {
            CheinAsyncImage(url: url) { phase in
                if let image = phase.image { image.resizable().scaledToFit() } else { fallback }
            }
        } else { fallback }
    }
}

/// 邮票的齿孔：一格一个，压在边线上，四个角也有。
private struct StoryPerforated: Shape {
    let unit: CGFloat
    func path(in rect: CGRect) -> Path {
        let r = unit * 0.32, across = Int((rect.width / unit).rounded()), down = Int((rect.height / unit).rounded())
        var cut = Path()
        func hole(_ x: Int, _ y: Int) { cut.addEllipse(in: CGRect(x: rect.minX + CGFloat(x) * unit - r, y: rect.minY + CGFloat(y) * unit - r, width: r * 2, height: r * 2)) }
        for x in 0...across { hole(x, 0); hole(x, down) }
        for y in 1..<max(2, down) { hole(0, y); hole(across, y) }
        return Path(rect).subtracting(cut)
    }
}

/// 邮戳右边的三道水波，照网页的路径，80 格放大到 92。
private struct StoryPostWaves: Shape {
    func path(in rect: CGRect) -> Path {
        let k = rect.width / 80
        return Path { p in
            for y in [30.0, 40, 50] {
                p.move(to: CGPoint(x: rect.minX + 72 * k, y: rect.minY + y * k))
                p.addQuadCurve(to: CGPoint(x: rect.minX + 88 * k, y: rect.minY + y * k), control: CGPoint(x: rect.minX + 80 * k, y: rect.minY + (y + 4) * k))
            }
        }
    }
}

/// 两头剪成燕尾的带子。
private struct StoryRibbon: Shape {
    let cut: CGFloat
    func path(in r: CGRect) -> Path {
        Path { p in
            p.addLines([CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX - cut, y: r.midY), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.minX + cut, y: r.midY)])
            p.closeSubpath()
        }
    }
}

/// 车票：小圆角，右边打一个孔。
private struct StoryTicketShape: Shape {
    let corner: CGFloat, hole: CGFloat
    func path(in rect: CGRect) -> Path {
        let all = Path(roundedRect: rect, cornerRadius: corner), r = max(0, hole)
        guard r > 0 else { return all }
        return all.subtracting(Path(ellipseIn: CGRect(x: rect.minX + rect.width * 0.91 - r, y: rect.minY + rect.height * 0.64 - r, width: r * 2, height: r * 2)))
    }
}

/// 沿着圆边走一圈的小字，从左边起、顺时针。
private struct StoryRingText: View {
    let text: String, size: CGFloat
    var body: some View {
        let k = size / 100, letters = Array(text), wide = letters.map { $0.isASCII ? 3.2 : $0 == "·" ? 2.4 : 6.0 }, total = max(273.3, wide.reduce(0, +))
        ZStack {
            ForEach(letters.indices, id: \.self) { i in
                let turn = (wide[..<i].reduce(0, +) + wide[i] / 2) / total * 360 - 90
                Text(verbatim: String(letters[i])).font(StorySkin.ui(5.3 * k, .semibold)).foregroundStyle(StoryPaint.light.opacity(0.8))
                    .offset(y: -45.5 * k).rotationEffect(.degrees(turn))
            }
        }
        .frame(width: size, height: size)
    }
}
