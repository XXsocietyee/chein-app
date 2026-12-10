import SwiftUI

// Per-look chapter gates (wave 2 parity with the mini-program looks lane `chapter-flip/gates.js` and the prototype
// `web/src/world/gates.js`, `prism.js`, `paper.js`). One gate per look, drawn behind / instead of the big number of
// `CYChapterGate`:
//   星尘 → pyramid: a three-sided pyramid whose faces are the chapter images; each chapter turns one face forward
//   城市 → board:   a station-board 5×7 dot-matrix chapter number, the dark cells drawn too, dots light in order
//   纸本 → brush:   「第N章」 written stroke by stroke in brush script, then a red stone seal is pressed
//   末世 → fog:     the look's sky, the number written like lightning, then the fog parts halfway
//   圣诞 → knit:    the knitted panel flip-up (in `CYChapterGate` itself)
//   no look       → dots: the original numeral gate
// Motion uses the three frozen springs only (standard 400/30 for the moving part, soft 260/26 for large fields),
// one haptic when the gate lands, and no motion at all under Reduce Motion (the final frame is drawn).

/// Which gate a look opens with (MP `gates.js variantFor`).
enum CYChapterGateVariant: String, Equatable {
    case dots, pyramid, board, brush, fog, knit

    static func variant(for look: CYThemeLook?) -> CYChapterGateVariant {
        guard let look else { return .dots }
        switch look.style {
        case .stardust: return look.isXmas ? .knit : .pyramid
        case .cyber: return .board
        case .paper: return .brush
        case .survival: return .fog
        }
    }
}

/// 1 → 一, 10 → 十, 12 → 十二, 20 → 二十, 35 → 三十五 (MP `gates.js chineseNo`): the zh-Hans spell-out numbering.
enum CYChineseNumeral {
    private static let speller: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "zh-Hans")
        formatter.numberStyle = .spellOut
        return formatter
    }()

    static func text(_ value: Int) -> String {
        let n = max(0, value)
        guard n < 100 else { return String(n) }
        return speller.string(from: NSNumber(value: n)) ?? String(n)
    }
}

/// The station-board 5×7 font (MP `gates.js FONT`, prototype `gateDots`). Two digits, zero-padded.
enum CYGateBoardFont {
    static let glyphs: [Character: String] = [
        "0": "01110100011001110101110011000101110", "1": "00100011000010000100001000010001110",
        "2": "01110100010000100010001000100011111", "3": "11111000100010000010000011000101110",
        "4": "00010001100101010010111110001000010", "5": "11111100001111000001000011000101110",
        "6": "00110010001000011110100011000101110", "7": "11111000010001000100010000100001000",
        "8": "01110100011000101110100011000101110", "9": "01110100011000101111000010001001100",
    ]

    struct Cell: Equatable { let column: Int; let row: Int; let on: Bool }

    /// Cells of the two-digit number, in reading order; columns run 0…10 (a blank column between the digits).
    static func cells(_ number: Int) -> [Cell] {
        let text = String(String(format: "%02d", max(0, number) % 100).suffix(2))
        var cells: [Cell] = []
        for (k, digit) in text.enumerated() {
            let bits = Array(glyphs[digit] ?? glyphs["0"]!)
            for row in 0..<7 {
                for column in 0..<5 {
                    cells.append(Cell(column: k * 6 + column, row: row, on: bits[row * 5 + column] == "1"))
                }
            }
        }
        return cells
    }
}

/// The art of one gate. `landed` turns true once the moving part has settled (the host plays one haptic).
struct CYChapterGateArt: View {
    let variant: CYChapterGateVariant
    let look: CYThemeLook
    let number: Int
    var images: [String] = []
    @Binding var landed: Bool
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        Group {
            switch variant {
            case .pyramid: CYGatePyramid(number: number, images: images, look: look, landed: $landed)
            case .board: CYGateBoard(number: number, look: look, landed: $landed)
            case .brush: CYGateBrush(number: number, look: look, landed: $landed)
            case .fog: CYGateFogNumber(number: number, look: look, landed: $landed)
            case .dots, .knit: EmptyView()
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - 星尘 pyramid

/// Three faces round a vertical axis, each a triangle carrying one chapter image. Chapter N turns face (N-1) % 3 to the
/// front; the first chapter rises into place. Faces behind the axis are hidden (no depth sort in SwiftUI).
struct CYGatePyramid: View {
    let number: Int
    let images: [String]
    let look: CYThemeLook
    @Binding var landed: Bool
    @QuestifyReduceMotion private var reduceMotion
    @State private var turn: Double = 0
    @State private var risen = false

    private var target: Double { Double(max(0, number - 1) % 3) * -120 }

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                ForEach(0..<3, id: \.self) { face in
                    let angle = turn + Double(face) * 120
                    let facing = cos(angle * .pi / 180)
                    faceView(face)
                        .frame(width: side * 0.78, height: side * 0.72)
                        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), anchor: .center,
                                          anchorZ: -side * 0.78 * 0.289, perspective: 0.5)
                        .opacity(facing > 0.05 ? 0.35 + 0.65 * facing : 0)
                        .zIndex(facing)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .offset(y: risen || reduceMotion ? 0 : side * 0.18)
            .opacity(risen || reduceMotion ? 1 : 0)
        }
        .onAppear {
            let from = number <= 1 ? target : target + 120
            if reduceMotion { turn = target; risen = true; landed = true; return }
            turn = from
            withAnimation(CYMotion.springSoft) { risen = true }
            withAnimation(CYMotion.springStandard.delay(0.12)) { turn = target } completion: { landed = true }
        }
    }

    private func faceView(_ face: Int) -> some View {
        let colors = look.colors
        let url = images.isEmpty ? nil : images[(face + max(0, number - 1) / 3 * 3) % images.count]
        return ZStack {
            LinearGradient(colors: [colors.a.swiftUIColor.opacity(0.55), colors.bg.swiftUIColor],
                           startPoint: .top, endPoint: .bottom)
            if let url, !url.isEmpty {
                CYAsyncImage(url: URL(string: url)) { phase in
                    if case .success(let image) = phase { image.resizable().scaledToFill() } else { Color.clear }
                }
            }
            LinearGradient(colors: [.clear, colors.bg.swiftUIColor.opacity(0.35)], startPoint: .center, endPoint: .bottom)
        }
        .clipShape(CYGateTriangle())
        .overlay(CYGateTriangle().stroke(colors.a.swiftUIColor.opacity(0.35), lineWidth: 1))
    }
}

/// An upright isosceles triangle (one pyramid face).
struct CYGateTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - 城市 board

/// Station-board dot matrix. Unlit cells are drawn dim; lit dots come on left to right over ~0.5 s.
struct CYGateBoard: View {
    let number: Int
    let look: CYThemeLook
    @Binding var landed: Bool
    @QuestifyReduceMotion private var reduceMotion
    @State private var start = Date()

    var body: some View {
        let cells = CYGateBoardFont.cells(number)
        let lit = look.colors.a.swiftUIColor
        let ghost = look.colors.ink.swiftUIColor.opacity(0.1)
        TimelineView(.animation(paused: reduceMotion || landed)) { context in
            let progress = reduceMotion ? 1 : min(1, context.date.timeIntervalSince(start) / 0.55)
            Canvas { canvas, size in
                let cell = min(size.width / 11, size.height / 7)
                let origin = CGPoint(x: (size.width - cell * 11) / 2, y: (size.height - cell * 7) / 2)
                for item in cells {
                    let rect = CGRect(x: origin.x + CGFloat(item.column) * cell + cell * 0.12,
                                      y: origin.y + CGFloat(item.row) * cell + cell * 0.12,
                                      width: cell * 0.76, height: cell * 0.76)
                    let on = item.on && Double(item.column) / 11 <= progress
                    canvas.fill(Path(ellipseIn: rect), with: .color(on ? lit : ghost))
                }
            }
        }
        .onAppear {
            start = Date()
            if reduceMotion { landed = true; return }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(600))
                landed = true
            }
        }
    }
}

// MARK: - 纸本 brush + seal

/// 「第N章」 in brush script, one character after another (left to right wipe), then a stone seal pressed beside it.
struct CYGateBrush: View {
    let number: Int
    let look: CYThemeLook
    @Binding var landed: Bool
    @QuestifyReduceMotion private var reduceMotion
    @State private var written = 0
    @State private var sealed = false
    @Environment(\.locale) private var locale

    /// 「第三章」 one brush character at a time in Chinese; "Chapter 3" one word at a time in English.
    private var characters: [String] {
        let chinese = LocaleDisplay.isChinese(locale)
        let numeral = chinese ? CYChineseNumeral.text(max(1, number)) : String(max(1, number))
        let title = appLocalized("chapterGate.brush.title \(numeral)", locale: locale)
        return chinese ? title.map(String.init) : title.split(separator: " ").map(String.init)
    }

    var body: some View {
        let ink = look.colors.ink.swiftUIColor
        HStack(alignment: .bottom, spacing: CYSpacing.md) {
            HStack(spacing: LocaleDisplay.isChinese(locale) ? 2 : CYSpacing.sm) {
                ForEach(Array(characters.enumerated()), id: \.offset) { index, character in
                    Text(verbatim: character)
                        // English words are wider than the brush characters: a smaller size keeps "Chapter 12" on one line.
                        .font(CYGateBrushFont.kai(LocaleDisplay.isChinese(locale) ? 64 : 44, cjk: LocaleDisplay.isChinese(locale)))
                        .foregroundStyle(ink)
                        .mask(alignment: .leading) {
                            Rectangle().scaleEffect(x: index < written || reduceMotion ? 1 : 0, anchor: .leading)
                        }
                }
            }
            CYGateSeal(text: "城瘾")
                .frame(width: 52, height: 52)
                .scaleEffect(sealed || reduceMotion ? 1 : 1.35)
                .opacity(sealed || reduceMotion ? 1 : 0)
                .rotationEffect(.degrees(-4))
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .task {
            if reduceMotion { written = characters.count; sealed = true; landed = true; return }
            for index in characters.indices {
                withAnimation(.easeOut(duration: 0.22)) { written = index + 1 }
                try? await Task.sleep(for: .milliseconds(240))
            }
            withAnimation(CYMotion.springStandard) { sealed = true } completion: { landed = true }
        }
    }
}

/// Kaiti at a fixed display size (the gate's art, not body text): Kaiti SC where present, else the bundled CY WenKai
/// (`CYStoryFont.candidates(.kai)`). Latin ("Chapter 3") stays on Georgia, always on iOS, so it keeps the serif.
enum CYGateBrushFont {
    static func kai(_ size: CGFloat, cjk: Bool = true) -> Font {
        if cjk, let name = CYStoryFont.installedName(.kai) ?? CYStoryFont.installedName(.song) {
            return .custom(name, fixedSize: size).weight(.black)
        }
        return .custom("Georgia", fixedSize: size).weight(.black)
    }
}

/// Red stone seal: vermilion square, white text cut in, inner frame (prototype `paper.js sealCanvas`).
struct CYGateSeal: View {
    let text: String
    var body: some View {
        let vermilion = CYRGB(hex: 0xBA261E).swiftUIColor
        ZStack {
            RoundedRectangle(cornerRadius: 4, style: .continuous).fill(vermilion)
            RoundedRectangle(cornerRadius: 2, style: .continuous).inset(by: 4).stroke(Color.white.opacity(0.9), lineWidth: 1.5)
            Text(verbatim: text)
                .font(CYGateBrushFont.kai(17))
                .foregroundStyle(Color.white)
                .lineLimit(1)
                .fixedSize()
        }
        .compositingGroup()
    }
}

// MARK: - 末世 fog

/// The number written like lightning (one bright flash, then it holds) while two fog banks part halfway.
struct CYGateFogNumber: View {
    let number: Int
    let look: CYThemeLook
    @Binding var landed: Bool
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var parted = false
    @State private var flash = false

    var body: some View {
        let ink = look.colors.ink.swiftUIColor
        ZStack {
            // The 42 pt hero number (`data2XL`) drawn at the gate's 120 pt; the storm flash brightens it (no glow).
            Text(verbatim: number == 0 ? "00" : String(format: "%02d", number))
                .cyText(.data2XL, weight: .heavy, monospacedDigit: true)
                .scaleEffect(120 / 42)
                .foregroundStyle(ink)
                .brightness(flash ? 0.35 : 0)
            if !reduceTransparency {
                GeometryReader { proxy in
                    let w = proxy.size.width
                    ZStack {
                        fogBank.offset(x: parted || reduceMotion ? -w * 0.42 : -w * 0.08)
                        fogBank.offset(x: parted || reduceMotion ? w * 0.42 : w * 0.08)
                    }
                    .frame(width: w, height: proxy.size.height)
                }
                .allowsHitTesting(false)
            }
        }
        .onAppear {
            if reduceMotion { parted = true; landed = true; return }
            withAnimation(.easeOut(duration: 0.12)) { flash = true }
            withAnimation(CYMotion.fade.delay(0.16)) { flash = false }
            withAnimation(CYMotion.springSoft.delay(0.2)) { parted = true } completion: { landed = true }
        }
    }

    private var fogBank: some View {
        Ellipse()
            .fill(look.colors.mute.swiftUIColor.opacity(0.55))
            .frame(maxWidth: .infinity)
            .blur(radius: 28)
    }
}

// MARK: - Sky behind the 末世 gate

/// The 末世 sky as a two-stop gradient from the look colours (the palette is the sky: 晴 / 雪 / 雷暴 / 沙尘暴 / 雾).
struct CYGateSky: View {
    let look: CYThemeLook
    var body: some View {
        LinearGradient(colors: [look.colors.mute.swiftUIColor.opacity(0.6), look.colors.bg.swiftUIColor],
                       startPoint: .top, endPoint: .bottom)
    }
}
