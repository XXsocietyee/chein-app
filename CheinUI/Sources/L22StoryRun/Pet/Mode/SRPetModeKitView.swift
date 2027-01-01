#if canImport(UIKit)
import SwiftUI
import UIKit

/// 删字、新旧对照、拼合三个动手模块的样子，由 SRPetPlayKitView 来用。规则都在 SRPetModeKit。
struct SRPetModeKitView: View {
    let content: SRPetModeKitContent, look: DGLook, colors: SRPetModeColors
    var variant = 0
    let feel: (DGFeel) -> Void, say: (String) -> Void, onSolved: () -> Void
    private var material: SRPetModeMaterial { let all = SRPetModeMaterial.all(look); return all[min(all.count - 1, max(0, variant))] }

    var body: some View {
        switch content {
        case .unpack, .dial: EmptyView()   // 拆开、数一数在 SRPetPlayKitView 里画
        case .trim(let text, let keep, let need): SRPetModeKitTrim(rule: .init(text: text, keep: keep, need: need), m: material, colors: colors, isSerif: look == .paper, feel: feel, say: say, onSolved: onSolved)
        case .overlay(let before, let after): SRPetModeKitOverlay(before: before, after: after, colors: colors, feel: feel, onSolved: onSolved)
        case .join(let picture, let columns, let rows, let ratio): SRPetModeKitJoin(rule: .init(columns: columns, rows: rows, ratio: ratio), picture: picture, colors: colors, feel: feel, onSolved: onSolved)
        }
    }
}

private extension String { var tint: Color { SRGroundRGB(hex: self).color } }
private extension SRPetModeMaterial { var face: LinearGradient { LinearGradient(colors: [SRGroundRGB(hex: light).mixed(.white, 0.12).color, light.tint, dark.tint], startPoint: .topLeading, endPoint: .bottomTrailing) } }

/// 东西自己先动一下示范；五秒没碰再来一次，手一碰就停。减弱动态时一直亮着不动。
private struct SRPetModeShow: ViewModifier {
    let isBusy: Bool
    @Binding var isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    func body(content: Content) -> some View {
        content.task(id: isBusy) {
            guard !isBusy else { isOn = false; return }
            if reduced { isOn = true; return }
            var nudge = DGNudge()
            try? await Task.sleep(for: .seconds(0.6))
            while !Task.isCancelled {
                if nudge.tick(now: ProcessInfo.processInfo.systemUptime, busy: false) { isOn = true; try? await Task.sleep(for: .seconds(0.45)); isOn = false }
                try? await Task.sleep(for: .seconds(0.3))
            }
        }
    }
}
private extension View { func shows(_ isOn: Binding<Bool>, busy: Bool) -> some View { modifier(SRPetModeShow(isBusy: busy, isOn: isOn)) } }

/// 取一张作者给的图，解码在后台。
private struct SRPetModePicture: ViewModifier {
    let url: URL?
    @Binding var image: CGImage?
    func body(content: Content) -> some View { content.task(id: url) { if let url { image = await SRPetLoader.image(url) } } }
}

private let kitWidth = SRPetModeKit.width

/// 做成了在底下写一句。位置一直留着，出来的时候别的不挪。
private struct SRPetModeKitDone: View {
    let text: String, isOn: Bool, colors: SRPetModeColors
    var body: some View { Text(text).font(.headline).foregroundStyle(colors.ink.color).opacity(isOn ? 1 : 0).accessibilityHidden(!isOn) }
}

// MARK: 按

private struct SRPetModeKitTrim: View {
    @State var rule: SRPetModeKit.Trim
    let m: SRPetModeMaterial, colors: SRPetModeColors, isSerif: Bool, feel: (DGFeel) -> Void, say: (String) -> Void, onSolved: () -> Void
    @State private var isTouching = false
    @State private var hasTouched = false
    @State private var demo = false
    @State private var read = 0
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        let cell = kitWidth / Double(SRPetModeKit.Trim.columns), rows = (rule.letters.count + SRPetModeKit.Trim.columns - 1) / SRPetModeKit.Trim.columns
        let dot = min(20, max(6, (kitWidth - 130) / Double(max(1, rule.keep)) - 6))   // 字留得多就小一点，一排放得下
        VStack(spacing: 14) {
            ZStack(alignment: .topLeading) {
                ForEach(rule.letters.indices, id: \.self) { i in
                    let isCut = rule.cut.contains(i), order = rule.kept.firstIndex(of: i) ?? 0, isRead = rule.isSolved && !isCut && order < read
                    ZStack {
                        Text(rule.letters[i]).font(.system(size: 27, weight: .semibold, design: isSerif ? .serif : .default)).foregroundStyle(isRead ? m.mark.tint : m.ink.tint.opacity(isCut ? 0.46 : 1))
                        Slash().trim(from: 0, to: isCut || demo && i == 0 ? 1 : 0).stroke(m.mark.tint, style: StrokeStyle(lineWidth: 4, lineCap: .round)).padding(4)
                    }
                    .frame(width: cell, height: SRPetModeKit.Trim.rowHeight).scaleEffect(isRead ? 1.22 : 1).opacity(rule.isSolved && isCut ? 0 : 1)
                    .offset(x: Double(i % SRPetModeKit.Trim.columns) * cell, y: Double(i / SRPetModeKit.Trim.columns) * SRPetModeKit.Trim.rowHeight)
                    .accessibilityElement(children: .ignore).accessibilityLabel(rule.letters[i]).accessibilityValue(isCut ? "划掉了" : "留着").accessibilityAddTraits(.isButton).accessibilityAction { hasTouched = true; rule.toggle(i); feel(.tap) }
                }
            }
            .frame(width: kitWidth, height: Double(rows) * SRPetModeKit.Trim.rowHeight, alignment: .topLeading).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                hasTouched = true
                let hit = isTouching ? rule.move(g.location.x, g.location.y) : rule.down(g.startLocation.x, g.startLocation.y)
                isTouching = true; if hit { feel(.tap) }
            }.onEnded { _ in isTouching = false; rule.up() })
            HStack {
                HStack(alignment: .firstTextBaseline, spacing: 0) { Text("\(rule.kept.count)").font(.title.weight(.semibold).monospacedDigit()); Text(" / \(rule.keep)").font(.callout.weight(.semibold).monospacedDigit()) }.foregroundStyle(m.ink.tint).lineLimit(1).accessibilityElement(children: .combine)
                Spacer()
                HStack(spacing: 6) { ForEach(0..<rule.keep, id: \.self) { i in Circle().fill(rule.kept.count <= rule.keep && i < rule.kept.count ? m.mark.tint : m.ink.tint.opacity(0.16)).frame(width: dot, height: dot).scaleEffect(rule.isReady ? 1.12 : 1) } }.accessibilityHidden(true)
            }.padding(.horizontal, 14)
            SRPetModeAction(title: "就这样", colors: colors, isPrimary: true) {
                switch rule.submit() {
                case .notReady: break
                case .missing(let words): feel(.answerWrong); say(words.isEmpty ? "好像少了点什么。" : words)
                case .ok: feel(.answerRight)
                }
            }.disabled(!rule.isReady).opacity(rule.isReady ? 1 : 0.4).padding(.horizontal, 14)
        }
        .padding(.vertical, 18).background(m.face, in: RoundedRectangle(cornerRadius: 14)).frame(width: kitWidth)
        .animation(reduced ? nil : .easeOut(duration: 0.2), value: rule).animation(reduced ? nil : .easeOut(duration: 0.2), value: read).animation(reduced ? nil : .easeInOut(duration: 0.3), value: demo)
        .shows($demo, busy: hasTouched)
        .task(id: rule.isSolved) {
            guard rule.isSolved else { return }
            // 留下的字一个一个亮过去，像在念。
            for i in 1...max(1, rule.kept.count) { read = i; feel(.tap); try? await Task.sleep(for: .milliseconds(reduced ? 1 : 170)) }
            try? await Task.sleep(for: .seconds(0.5)); if !Task.isCancelled { onSolved() }
        }
    }
    private struct Slash: Shape {
        func path(in r: CGRect) -> Path { var p = Path(); p.move(to: CGPoint(x: r.minX, y: r.midY - 3)); p.addCurve(to: CGPoint(x: r.maxX, y: r.midY - 5), control1: CGPoint(x: r.width * 0.33, y: r.midY - 9), control2: CGPoint(x: r.width * 0.6, y: r.midY + 6)); p.move(to: CGPoint(x: r.minX + 2, y: r.midY + 6)); p.addLine(to: CGPoint(x: r.maxX - 2, y: r.midY + 3)); return p }
    }
}

// MARK: 对

private struct SRPetModeKitOverlay: View {
    let before: URL, after: URL, colors: SRPetModeColors, feel: (DGFeel) -> Void, onSolved: () -> Void
    @State private var old: CGImage?
    @State private var new: CGImage?
    @State private var rule = SRPetModeKit.Overlay(height: 230)
    @State private var isTouching = false
    @State private var hasTouched = false
    @State private var demo = false
    @State private var hasBar = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        VStack(spacing: 12) { board; SRPetModeKitDone(text: "对上了", isOn: rule.isSolved, colors: colors) }
    }
    private var board: some View {
        let h = rule.height, near = rule.closeness
        return ZStack(alignment: .topLeading) {
            picture(new, h)
            picture(old, h).mask(alignment: .leading) { Rectangle().frame(width: kitWidth * rule.wipe) }
                .scaleEffect(0.72 + 0.28 * near).rotationEffect(.degrees(-7 * (1 - near))).opacity(rule.isFit ? 1 : 1 - near * 0.35)
                .shadow(color: .black.opacity(rule.isFit ? 0 : 0.45), radius: 14, y: 10)
                .offset(x: (rule.x + (demo ? 0.08 : 0)) * kitWidth, y: (rule.y - (demo ? 0.12 : 0)) * h)
            if hasBar { Rectangle().fill(.white).frame(width: 3, height: h).overlay(Circle().fill(.white).frame(width: 44, height: 44).shadow(radius: 6, y: 4).overlay(Arrows().fill(Color(white: 0.07)).frame(width: 26, height: 14))).offset(x: kitWidth * rule.wipe - 1.5) }
        }
        .frame(width: kitWidth, height: h).clipShape(RoundedRectangle(cornerRadius: 12)).contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { g in
            hasTouched = true
            let was = rule.isFit
            if !isTouching { isTouching = true; if !was || hasBar { rule.down(g.startLocation.x, g.startLocation.y) } }
            if !was || hasBar { rule.move(g.location.x, g.location.y) }
        }.onEnded { _ in isTouching = false; rule.up() })
        .animation(reduced ? nil : .easeInOut(duration: 0.4), value: demo).animation(reduced ? nil : .easeOut(duration: 0.3), value: rule.isFit)
        .shows($demo, busy: hasTouched)
        .modifier(SRPetModePicture(url: before, image: $old)).modifier(SRPetModePicture(url: after, image: $new))
        .onChange(of: new == nil) { _, _ in if let new, !hasTouched { rule = SRPetModeKit.Overlay(height: min(300, kitWidth * Double(new.height) / Double(max(1, new.width)))) } }
        .accessibilityElement(children: .ignore).accessibilityLabel(rule.isFit ? "左右滑着看新旧" : "把旧的叠到新的上").accessibilityValue("\(Int(rule.progress * 100))%").accessibilityAddTraits(.isButton).accessibilityAction { hasTouched = true; rule.assist(); feel(.tap) }
        .task(id: rule.isFit) {
            guard rule.isFit else { return }
            feel(.dieSettle); try? await Task.sleep(for: .seconds(reduced ? 0.1 : 0.7)); hasBar = true
            // 自己先滑半幅给他看。
            for k in 1...30 where !isTouching && rule.wiped < 0.5 { rule.slide(1 - 0.5 * sin(Double(k) / 30 * .pi / 2)); try? await Task.sleep(for: .milliseconds(reduced ? 1 : 16)) }
        }
        .task(id: rule.isSolved) { guard rule.isSolved else { return }; try? await Task.sleep(for: .seconds(0.7)); if !Task.isCancelled { onSolved() } }
    }
    /// 圆钮上左右两个箭头，中间连着。
    private struct Arrows: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            let w = r.width, y = r.midY, b = r.height * 0.1
            p.addLines([CGPoint(x: r.minX, y: y), CGPoint(x: r.minX + w * 0.3, y: r.minY), CGPoint(x: r.minX + w * 0.3, y: y - b), CGPoint(x: r.minX + w * 0.7, y: y - b), CGPoint(x: r.minX + w * 0.7, y: r.minY), CGPoint(x: r.maxX, y: y),
                        CGPoint(x: r.minX + w * 0.7, y: r.maxY), CGPoint(x: r.minX + w * 0.7, y: y + b), CGPoint(x: r.minX + w * 0.3, y: y + b), CGPoint(x: r.minX + w * 0.3, y: r.maxY)])
            p.closeSubpath()
            return p
        }
    }
    @ViewBuilder private func picture(_ image: CGImage?, _ h: Double) -> some View {
        if let image { Image(decorative: image, scale: 1).resizable().scaledToFill().frame(width: kitWidth, height: h).clipped() } else { Rectangle().fill(.gray.opacity(0.35)).frame(width: kitWidth, height: h) }
    }
}

// MARK: 拼

private struct SRPetModeKitJoin: View {
    @State var rule: SRPetModeKit.Join
    let picture: URL, colors: SRPetModeColors, feel: (DGFeel) -> Void, onSolved: () -> Void
    @State private var image: CGImage?
    @State private var isTouching = false
    @State private var hasTouched = false
    @State private var demo = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        VStack(spacing: 12) { board; SRPetModeKitDone(text: "拼好了", isOn: rule.isSolved, colors: colors) }
    }
    private var board: some View {
        let pw = rule.pieceWidth, ph = rule.pieceHeight, top = rule.pieces.last { !$0.isIn }?.index
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 10).fill(colors.ink.color.opacity(0.09)).frame(width: rule.width, height: rule.height)
            ForEach(0..<(rule.columns * rule.rows), id: \.self) { i in Rectangle().strokeBorder(colors.ink.color.opacity(0.35), lineWidth: 0.75).opacity(rule.isSolved ? 0 : 1).frame(width: pw, height: ph).offset(x: Double(i % rule.columns) * pw, y: Double(i / rule.columns) * ph) }
            ForEach(rule.pieces, id: \.index) { p in
                piece(p).frame(width: pw, height: ph).overlay(Rectangle().strokeBorder(.white.opacity(p.isIn ? 0 : 0.35), lineWidth: 1))
                    .shadow(color: .black.opacity(p.isIn ? 0 : 0.4), radius: p.index == rule.held ? 14 : 7, y: p.index == rule.held ? 12 : 5)
                    .rotationEffect(.degrees(p.tilt)).offset(x: p.x, y: p.y - (demo && p.index == top ? 14 : 0))
                    .animation(reduced || p.index == rule.held ? nil : .timingCurve(0.2, 0.9, 0.3, 1.1, duration: 0.28), value: p)
            }
        }
        .frame(width: rule.width, height: rule.boardHeight, alignment: .topLeading).contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { g in
            hasTouched = true
            if !isTouching { isTouching = true; if rule.down(g.startLocation.x, g.startLocation.y) { feel(.dieGrab) } }
            rule.move(g.location.x, g.location.y)
        }.onEnded { _ in isTouching = false; if rule.up() { feel(.dieSettle) } })
        .animation(reduced ? nil : .easeInOut(duration: 0.35), value: demo)
        .shows($demo, busy: hasTouched).modifier(SRPetModePicture(url: picture, image: $image))
        .accessibilityElement(children: .ignore).accessibilityLabel("拼合，还剩 \(rule.left) 块").accessibilityAddTraits(.isButton).accessibilityAction { hasTouched = true; rule.assist(); feel(.dieSettle) }
        .task(id: rule.isSolved) { guard rule.isSolved else { return }; try? await Task.sleep(for: .seconds(0.9)); if !Task.isCancelled { onSolved() } }
    }
    @ViewBuilder private func piece(_ p: SRPetModeKit.Join.Piece) -> some View {
        if let image {
            Image(decorative: image, scale: 1).resizable().frame(width: rule.width, height: rule.height).offset(x: -p.homeX, y: -p.homeY).frame(width: rule.pieceWidth, height: rule.pieceHeight, alignment: .topLeading).clipped()
        } else { Rectangle().fill(colors.pad.color).overlay(Text("\(p.index + 1)").font(.title.bold()).foregroundStyle(colors.ink.color)) }   // 图没到也能拼：先写上号
    }
}
#endif
