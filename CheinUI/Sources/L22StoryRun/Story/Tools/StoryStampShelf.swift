import CheinAssets
import CheinDesign
import SRCore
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
            if !stamps.isEmpty {
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 8) { ForEach(stamps) { StoryStampView(stamp: $0) } }.padding(.horizontal, 30).padding(.top, 6).padding(.bottom, 12)
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, -30)
            }
        }
    }
}

/// 一枚。四种材料四种形状，有照片就用照片。
struct StoryStampView: View {
    let stamp: StoryStamp
    @Environment(\.storySkin) private var skin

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
    private var paper: Color { StoryPaint.stampPaper }
    private var print: Color { StoryPaint.stampInk }

    private var postage: some View {
        VStack(alignment: .leading, spacing: 3) {
            picture(paper: StoryPaint.stampBlank, ink: print).frame(width: 60, height: 58).clipped()
            Text(verbatim: stamp.name).font(.system(size: 8, weight: .bold, design: .serif)).foregroundStyle(StoryPaint.dark).lineLimit(1)  // 验收放行 S10：印在纸章上的字，纸章是一张画，名字由旁白念
            Text(verbatim: number).font(.system(size: 7, weight: .bold, design: .serif)).foregroundStyle(print)  // 验收放行 S10：印在纸章上的字，纸章是一张画，名字由旁白念
        }
        .frame(width: 60).padding(7)
        .background(paper)
        .clipShape(StoryPerforated())
        .shadow(color: .black.opacity(0.3), radius: 5, y: 3)
    }

    private var medal: some View {
        VStack(spacing: 6) {
            ZStack {
                picture(paper: skin.ink.opacity(0.12), ink: skin.ink).clipShape(Circle()).padding(4)
                Circle().strokeBorder(skin.accent.opacity(0.8), lineWidth: 1)
                StoryConstellation(seed: stamp.number).stroke(StoryPaint.light.opacity(0.85), style: StrokeStyle(lineWidth: 0.8, lineCap: .round)).padding(14)
                StoryConstellation(seed: stamp.number, dots: 1.8).fill(StoryPaint.light).padding(14)
            }
            .frame(width: 72, height: 72)
            label
        }
        .frame(width: 80)
    }

    private var pin: some View {
        let floor = skin.base.floor, symbol = floor.snow > 0 ? "snowflake" : floor.sun > 0 ? "sun.max.fill" : floor.rain > 0.8 ? "cloud.bolt.rain.fill" : floor.rain > 0 ? "cloud.rain.fill" : "cloud.fog.fill"
        return VStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 22, style: .continuous).fill(LinearGradient(colors: [skin.accent.opacity(0.9), Color(skin.base.accent2)], startPoint: .top, endPoint: .bottom))
                .frame(width: 72, height: 72)
                .overlay { Image(systemName: symbol).font(.system(size: 30)).foregroundStyle(StoryPaint.light).shadow(color: .black.opacity(0.4), radius: 3) }  // 验收放行 S10：印在纸章上的字，纸章是一张画，名字由旁白念
                .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(StoryPaint.light.opacity(0.5), lineWidth: 1.5) }
            label
        }
        .frame(width: 80)
    }

    private var ticket: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: "STATION " + number).font(.system(size: 8, weight: .bold, design: .monospaced)).opacity(0.7)  // 验收放行 S10：印在纸章上的字，纸章是一张画，名字由旁白念
                Text(verbatim: stamp.name).font(.system(size: 13, weight: .heavy)).lineLimit(2)  // 验收放行 S10：印在纸章上的字，纸章是一张画，名字由旁白念
            }
            .padding(.horizontal, 12).frame(width: 112, alignment: .leading)
            Line().stroke(style: StrokeStyle(lineWidth: 1, dash: [3, 3])).frame(width: 1).opacity(0.6)
            Text(verbatim: "\(stamp.number)").font(.system(size: 20, weight: .black, design: .monospaced)).frame(width: 40)  // 验收放行 S10：印在纸章上的字，纸章是一张画，名字由旁白念
        }
        .foregroundStyle(skin.ground).frame(height: 62)
        .background(skin.accent).clipShape(StoryTicketShape(cut: 113))
    }

    private var label: some View { Text(verbatim: stamp.name).font(.caption2).foregroundStyle(skin.ink).lineLimit(1) }

    private func picture(paper: Color, ink: Color) -> some View {
        paper.overlay {
            StoryThingPicture(url: stamp.photo) { Text(verbatim: "\(stamp.number)").font(.system(size: 26, weight: .black, design: .serif)).foregroundStyle(ink.opacity(0.7)) }  // 验收放行 S10：印在纸章上的字，纸章是一张画，名字由旁白念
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

private struct Line: Shape {
    func path(in rect: CGRect) -> Path { Path { $0.move(to: CGPoint(x: rect.midX, y: rect.minY)); $0.addLine(to: CGPoint(x: rect.midX, y: rect.maxY)) } }
}

/// 邮票的齿孔。
private struct StoryPerforated: Shape {
    func path(in rect: CGRect) -> Path {
        let r = 2.2
        func holes(_ length: Double) -> [Double] { let n = max(1, Int(length / 7)); return (0..<n).map { (Double($0) + 0.5) * length / Double(n) } }
        var cut = Path()
        for x in holes(rect.width) { for y in [rect.minY, rect.maxY] { cut.addEllipse(in: CGRect(x: rect.minX + x - r, y: y - r, width: r * 2, height: r * 2)) } }
        for y in holes(rect.height) { for x in [rect.minX, rect.maxX] { cut.addEllipse(in: CGRect(x: x - r, y: rect.minY + y - r, width: r * 2, height: r * 2)) } }
        return Path(rect).subtracting(cut)
    }
}

private struct StoryTicketShape: Shape {
    let cut: Double
    func path(in rect: CGRect) -> Path {
        let r = 6.0, all = Path(roundedRect: rect, cornerRadius: 8)
        return all.subtracting(Path { p in for y in [rect.minY, rect.maxY] { p.addEllipse(in: CGRect(x: rect.minX + cut - r, y: y - r, width: r * 2, height: r * 2)) } })
    }
}

/// 每一站一个固定的小星座。
private struct StoryConstellation: Shape {
    let seed: Int
    var dots: Double?
    func path(in rect: CGRect) -> Path {
        let points = (0..<5).map { i -> CGPoint in
            let a = Double((seed * 37 + i * 61) % 100) / 100, b = Double((seed * 53 + i * 29) % 100) / 100
            return CGPoint(x: rect.minX + rect.width * (Double(i) / 4 * 0.8 + a * 0.2), y: rect.minY + rect.height * b)
        }
        return Path { p in
            if let dots { for q in points { p.addEllipse(in: CGRect(x: q.x - dots, y: q.y - dots, width: dots * 2, height: dots * 2)) } } else { p.addLines(points) }
        }
    }
}
