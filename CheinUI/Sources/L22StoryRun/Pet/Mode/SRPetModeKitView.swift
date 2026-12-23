#if canImport(UIKit)
import SwiftUI
import UIKit

/// 五个动手模块的样子。布局一套，材质跟主题走；规则都在 SRPetModeKit。
struct SRPetModeKitView: View {
    let content: SRPetModeKitContent, look: DGLook, colors: SRPetModeColors
    var variant = 0
    let feel: (DGFeel) -> Void, say: (String) -> Void, onSolved: () -> Void
    private var material: SRPetModeMaterial { let all = SRPetModeMaterial.all(look); return all[min(all.count - 1, max(0, variant))] }

    var body: some View {
        switch content {
        case .unpack(let screws, let items): SRPetModeKitUnpack(rule: .init(screws: screws), items: items, m: material, feel: feel, onSolved: onSolved)
        case .trim(let text, let keep, let need): SRPetModeKitTrim(rule: .init(text: text, keep: keep, need: need), m: material, colors: colors, isSerif: look == .paper, feel: feel, say: say, onSolved: onSolved)
        case .overlay(let before, let after): SRPetModeKitOverlay(before: before, after: after, feel: feel, onSolved: onSolved)
        case .dial(let rows, let known, let picture): SRPetModeKitDial(rule: .init(answers: rows.map(\.answer)), rows: Array(rows.prefix(4)), known: known, picture: picture, m: material, colors: colors, feel: feel, say: say, onSolved: onSolved)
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

// MARK: 拧

private struct SRPetModeKitUnpack: View {
    @State var rule: SRPetModeKit.Unpack
    let items: [String], m: SRPetModeMaterial, feel: (DGFeel) -> Void, onSolved: () -> Void
    @State private var isTouching = false
    @State private var isStuck = false
    @State private var demo = false
    @State private var ticks = 0
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 14).fill(LinearGradient(colors: [Color(white: 0.05), Color(white: 0.12)], startPoint: .top, endPoint: .bottom))
            inside
            lid.offset(y: rule.isOpen ? -SRPetModeKit.Unpack.height * 1.25 : rule.lid).rotationEffect(.degrees(rule.isOpen ? -9 : rule.lid * 0.03)).offset(x: isStuck ? 3 : 0, y: rule.left == 0 && demo ? -9 : 0)
        }
        .frame(width: kitWidth, height: SRPetModeKit.Unpack.height)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged(drag).onEnded { _ in isTouching = false; rule.up() })
        .animation(reduced ? nil : .easeInOut(duration: 0.55), value: rule.isOpen).animation(reduced ? nil : .easeInOut(duration: 0.12), value: isStuck).animation(reduced ? nil : .easeInOut(duration: 0.35), value: demo)
        .shows($demo, busy: isTouching || rule.isOpen)
        .accessibilityElement(children: .ignore).accessibilityLabel(rule.left > 0 ? "拧开，还有 \(rule.left) 颗" : "掀开盖子").accessibilityAddTraits(.isButton)
        .accessibilityAction { rule.assist(); feel(.tap) }
        .task(id: rule.isOpen) {
            guard rule.isOpen else { return }
            feel(.bonusLeap); try? await Task.sleep(for: .seconds(items.isEmpty ? 0.7 : 1.5))
            if !Task.isCancelled { onSolved() }
        }
    }
    private func drag(_ g: DragGesture.Value) {
        if !isTouching {
            isTouching = true
            if !rule.down(g.startLocation.x, g.startLocation.y) { isStuck = true; feel(.answerWrong); Task { try? await Task.sleep(for: .milliseconds(120)); isStuck = false } }
        }
        let left = rule.left
        rule.move(g.location.x, g.location.y)
        if rule.left < left { feel(.dieSettle); return }
        let now = Int(rule.turned.reduce(0, +) / 24)
        if now != ticks { ticks = now; feel(.tap) }
    }
    private var inside: some View {
        let shown = Array(items.prefix(7)), step = shown.count > 5 ? 34.0 : 46
        return ZStack {
            ForEach(shown.indices, id: \.self) { i in
                let k = Double(i) - Double(shown.count - 1) / 2
                Text(shown[i].map { String($0) }.joined(separator: "\n")).font(.system(size: 17, weight: .semibold)).lineSpacing(1).minimumScaleFactor(0.5).padding(.top, 12)
                    .foregroundStyle("#33241a".tint).frame(width: 92, height: 138, alignment: .top)
                    .background(LinearGradient(colors: ["#f7edd6".tint, "#e2cfa6".tint], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 7)).shadow(color: .black.opacity(0.45), radius: 8, y: 6)
                    .rotationEffect(.degrees(rule.isOpen ? k * 5 : 0)).offset(x: rule.isOpen ? k * step : 0, y: rule.isOpen ? abs(k) * 6 : 60).scaleEffect(rule.isOpen ? 1 : 0.86)
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    private var lid: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 14).fill(m.face).overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(m.ink.tint.opacity(0.26), lineWidth: 1.5).padding(.horizontal, 62).padding(.vertical, 44))
            ForEach(rule.places.indices, id: \.self) { i in
                let off = rule.isOff(i), isNext = i == rule.turned.indices.first { !rule.isOff($0) }
                fastener.scaleEffect(1 + min(1, rule.turned[i] / SRPetModeKit.Unpack.loose) * 0.22)
                    .rotationEffect(.degrees(rule.angle[i] + (demo && isNext ? 46 : 0)))
                    .frame(width: 64, height: 64).offset(x: rule.places[i].x - 32, y: rule.places[i].y - 32 + (off ? 240 : 0)).opacity(off ? 0 : 1)
                    .animation(reduced ? nil : .easeIn(duration: 0.5), value: off)
            }
        }
    }
    @ViewBuilder private var fastener: some View {
        let mark = m.mark.tint, shine = LinearGradient(colors: [.white.opacity(0.85), mark, .black.opacity(0.75)], startPoint: .topLeading, endPoint: .bottomTrailing)
        switch m.fastener {
        case .screw: Circle().fill(LinearGradient(colors: ["#f4e7cf".tint, "#b49a72".tint, "#2c2115".tint], startPoint: .topLeading, endPoint: .bottomTrailing)).frame(width: 40, height: 40).overlay(RoundedRectangle(cornerRadius: 2).fill("#1b130b".tint).frame(width: 28, height: 6)).shadow(radius: 3, y: 3)
        case .wax: Ellipse().fill(LinearGradient(colors: ["#d9695b".tint, "#a03226".tint, "#5f1912".tint], startPoint: .topLeading, endPoint: .bottomTrailing)).frame(width: 50, height: 47).overlay { ZStack { Circle().strokeBorder("#3c0804".tint.opacity(0.55), lineWidth: 2); Rectangle().fill("#3c0804".tint.opacity(0.5)).frame(width: 3); Rectangle().fill("#3c0804".tint.opacity(0.5)).frame(height: 3) }.frame(width: 28, height: 28).clipShape(Circle()) }.shadow(radius: 3, y: 3)
        case .pin: Circle().fill(LinearGradient(colors: ["#fff3d2".tint, "#d8a64c".tint, "#7a5315".tint], startPoint: .topLeading, endPoint: .bottomTrailing)).frame(width: 36, height: 36).overlay(Capsule().fill("#462805".tint.opacity(0.42)).frame(width: 26, height: 12)).shadow(radius: 3, y: 3)
        case .star: Star().fill(LinearGradient(colors: [.white, "#ffe5a6".tint, "#c78b25".tint], startPoint: .topLeading, endPoint: .bottomTrailing)).frame(width: 44, height: 44)
        case .gem: RoundedRectangle(cornerRadius: 9).fill(shine).frame(width: 34, height: 34).rotationEffect(.degrees(45)).shadow(radius: 3, y: 3)
        case .led: Circle().fill("#0a0d12".tint).frame(width: 40, height: 40).overlay { ZStack { Circle().trim(from: 0, to: 0.25).stroke(mark, lineWidth: 8); Circle().trim(from: 0.5, to: 0.75).stroke(mark, lineWidth: 8) }.padding(8) }.shadow(color: mark, radius: 8)
        }
    }
    private struct Star: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.addLines((0..<10).map { i in let a = Double(i) * .pi / 5 - .pi / 2, d = (i % 2 == 0 ? 0.5 : 0.21) * r.width; return CGPoint(x: r.midX + cos(a) * d, y: r.midY + sin(a) * d) }); p.closeSubpath()
            return p
        }
    }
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
                Text("\(rule.kept.count) / \(rule.keep)").font(.title2.weight(.semibold).monospacedDigit()).foregroundStyle(m.ink.tint)
                Spacer()
                HStack(spacing: 6) { ForEach(0..<rule.keep, id: \.self) { i in Circle().fill(rule.kept.count <= rule.keep && i < rule.kept.count ? m.mark.tint : m.ink.tint.opacity(0.16)).frame(width: 14, height: 14) } }.accessibilityHidden(true)
            }.padding(.horizontal, 14)
            SRPetModeAction(title: "就这样", colors: colors, isPrimary: true) {
                switch rule.submit() {
                case .notReady: break
                case .missing(let words): feel(.answerWrong); say(words)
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
    let before: URL, after: URL, feel: (DGFeel) -> Void, onSolved: () -> Void
    @State private var old: CGImage?
    @State private var new: CGImage?
    @State private var rule = SRPetModeKit.Overlay(height: 230)
    @State private var isTouching = false
    @State private var hasTouched = false
    @State private var demo = false
    @State private var hasBar = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        let h = rule.height, near = rule.closeness
        ZStack(alignment: .topLeading) {
            picture(new, h)
            picture(old, h).mask(alignment: .leading) { Rectangle().frame(width: kitWidth * rule.wipe) }
                .scaleEffect(0.72 + 0.28 * near).rotationEffect(.degrees(-7 * (1 - near))).opacity(rule.isFit ? 1 : 1 - near * 0.35)
                .shadow(color: .black.opacity(rule.isFit ? 0 : 0.45), radius: 14, y: 10)
                .offset(x: (rule.x + (demo ? 0.08 : 0)) * kitWidth, y: (rule.y - (demo ? 0.12 : 0)) * h)
            if hasBar { Rectangle().fill(.white).frame(width: 3, height: h).overlay(Circle().fill(.white).frame(width: 44, height: 44).shadow(radius: 6, y: 4)).offset(x: kitWidth * rule.wipe - 1.5) }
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
    @ViewBuilder private func picture(_ image: CGImage?, _ h: Double) -> some View {
        if let image { Image(decorative: image, scale: 1).resizable().scaledToFill().frame(width: kitWidth, height: h).clipped() } else { Rectangle().fill(.gray.opacity(0.35)).frame(width: kitWidth, height: h) }
    }
}

// MARK: 拨

private struct SRPetModeKitDial: View {
    @State var rule: SRPetModeKit.Dial
    let rows: [SRPetModeRow], known: String?, picture: URL?, m: SRPetModeMaterial, colors: SRPetModeColors, feel: (DGFeel) -> Void, say: (String) -> Void, onSolved: () -> Void
    @State private var image: CGImage?
    @State private var active: Int?
    @State private var stuck: Int?
    @State private var demo = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        VStack(spacing: 14) {
            if picture != nil { ZStack { Rectangle().fill(.gray.opacity(0.3)); if let image { Image(decorative: image, scale: 1).resizable().scaledToFill() } }.frame(width: kitWidth, height: 200).clipShape(RoundedRectangle(cornerRadius: 12)).accessibilityHidden(true) }
            HStack(alignment: .bottom, spacing: 10) {
                if let known, !known.isEmpty { column("已知") { Text(known).font(.system(size: 34, weight: .bold)).minimumScaleFactor(0.4).lineLimit(1).foregroundStyle(m.ink.tint).frame(maxWidth: .infinity).frame(height: 112).background(m.dark.tint.opacity(0.62), in: RoundedRectangle(cornerRadius: 14)) } }
                ForEach(rows.indices, id: \.self) { i in column(rows[i].ask) { wheel(i) } }
            }
            SRPetModeAction(title: "打开", colors: colors, isPrimary: true) {
                guard let i = rule.submit() else { feel(.answerRight); return }
                stuck = i; feel(.answerWrong); say("「\(rows[i].ask)」再数一次"); Task { try? await Task.sleep(for: .milliseconds(300)); stuck = nil }
            }
        }
        .frame(width: kitWidth)
        .animation(reduced ? nil : .easeInOut(duration: 0.35), value: demo)
        .shows($demo, busy: !rule.touched.isEmpty || active != nil).modifier(SRPetModePicture(url: picture, image: $image))
        .task(id: rule.isSolved) { guard rule.isSolved else { return }; try? await Task.sleep(for: .seconds(0.7)); if !Task.isCancelled { onSolved() } }
    }
    private func column(_ title: String, @ViewBuilder _ body: () -> some View) -> some View {
        VStack(spacing: 8) { Text(title).font(.footnote.weight(.medium)).foregroundStyle(colors.ink.color).multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.6); body() }.frame(maxWidth: 110)
    }
    private func wheel(_ i: Int) -> some View {
        let shift = rule.offset[i] + (demo && i == 0 ? 0.35 : 0), base = Int(shift.rounded())
        return ZStack {
            ForEach(-2...2, id: \.self) { k in
                Text("\((((rule.values[i] + base + k) % 10) + 10) % 10)").font(.system(size: 38, weight: .bold).monospacedDigit()).foregroundStyle(m.ink.tint).offset(y: (Double(base + k) - shift) * 56)
            }
        }
        .frame(maxWidth: .infinity).frame(height: 112).background(LinearGradient(colors: [m.dark.tint, m.light.tint, m.dark.tint], startPoint: .top, endPoint: .bottom)).clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(m.mark.tint, lineWidth: rule.isSolved ? 2 : 0)).offset(x: stuck == i ? 4 : 0).animation(reduced ? nil : .easeInOut(duration: 0.08).repeatCount(3), value: stuck).contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { g in
            if active != i { active = i; rule.down(i, g.startLocation.y) }
            if rule.move(g.location.y) { feel(.tap) }
        }.onEnded { _ in active = nil; rule.up(); feel(.tap) })
        .accessibilityElement(children: .ignore).accessibilityLabel(rows[i].ask).accessibilityValue("\(rule.values[i])")
        .accessibilityAdjustableAction { way in rule.nudge(i, way == .increment ? 1 : -1); feel(.tap) }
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
        let pw = rule.pieceWidth, ph = rule.pieceHeight, top = rule.pieces.last { !$0.isIn }?.index
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 10).fill(colors.ink.color.opacity(0.09)).frame(width: rule.width, height: rule.height)
            ForEach(0..<(rule.columns * rule.rows), id: \.self) { i in Rectangle().strokeBorder(colors.ink.color.opacity(0.35), lineWidth: 0.75).frame(width: pw, height: ph).offset(x: Double(i % rule.columns) * pw, y: Double(i / rule.columns) * ph) }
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
        .task(id: rule.isSolved) { guard rule.isSolved else { return }; try? await Task.sleep(for: .seconds(0.45)); if !Task.isCancelled { onSolved() } }
    }
    @ViewBuilder private func piece(_ p: SRPetModeKit.Join.Piece) -> some View {
        if let image {
            Image(decorative: image, scale: 1).resizable().frame(width: rule.width, height: rule.height).offset(x: -p.homeX, y: -p.homeY).frame(width: rule.pieceWidth, height: rule.pieceHeight, alignment: .topLeading).clipped()
        } else { Rectangle().fill(colors.pad.color).overlay(Text("\(p.index + 1)").font(.title.bold()).foregroundStyle(colors.ink.color)) }   // 图没到也能拼：先写上号
    }
}
#endif
