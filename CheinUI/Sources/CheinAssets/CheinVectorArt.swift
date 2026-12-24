import CheinDesign
import Foundation
import SwiftUI

/// A prototype drawing bundled as SVG (`assets/…/*.svg`), drawn as vectors at any size, aspect-fit and centred in its
/// frame. Only what the bundled drawings use is read: `viewBox`, and each `<path>` with `d` (M, L, H, V, C, Z, absolute
/// or relative) and a solid `fill` (#RRGGBB, white, black). A file that cannot be read draws nothing. Decoration only:
/// hidden from VoiceOver.
public struct CheinVectorArt: View {
    private let path: String

    /// `path` relative to `assets/`, as the prototype names it: `CheinVectorArt("empty/empty_state_figure.svg")`.
    public init(_ path: String) {
        self.path = path
    }

    public var body: some View {
        let drawing = CheinVectorFile.drawing(path)
        Canvas { context, size in
            guard let drawing, drawing.size.width > 0, drawing.size.height > 0 else { return }
            let scale = min(size.width / drawing.size.width, size.height / drawing.size.height)
            let move = CGAffineTransform(
                a: scale, b: 0, c: 0, d: scale,
                tx: (size.width - drawing.size.width * scale) / 2,
                ty: (size.height - drawing.size.height * scale) / 2
            )
            // As the drawings' own `clipPath`: nothing outside the viewBox.
            context.clip(to: Path(CGRect(origin: .zero, size: drawing.size).applying(move)))
            for shape in drawing.shapes {
                context.fill(shape.path.applying(move), with: .color(shape.color))
            }
        }
        .accessibilityHidden(true)
    }
}

/// One filled shape of a drawing, in the drawing's own units.
struct CheinVectorShape {
    let path: Path
    let color: Color
}

/// A read drawing: its `viewBox` size and its shapes in paint order.
struct CheinVectorDrawing {
    let size: CGSize
    let shapes: [CheinVectorShape]
}

/// Reads bundled SVG drawings once and keeps them.
@MainActor enum CheinVectorFile {
    private static var cache: [String: CheinVectorDrawing] = [:]

    static func drawing(_ path: String) -> CheinVectorDrawing? {
        if let hit = cache[path] { return hit }
        guard !path.isEmpty,
              let url = Bundle.module.url(forResource: path, withExtension: nil, subdirectory: "assets")
                ?? Bundle.module.url(forResource: "assets/" + path, withExtension: nil),
              let text = try? String(contentsOf: url, encoding: .utf8),
              let drawing = read(text) else { return nil }
        cache[path] = drawing
        return drawing
    }

    /// The drawing in `text`, or nil without a usable `viewBox`.
    static func read(_ text: String) -> CheinVectorDrawing? {
        guard let box = attribute("viewBox", in: text) else { return nil }
        let numbers = box.split(whereSeparator: { $0 == " " || $0 == "," }).compactMap { Double($0) }
        guard numbers.count == 4, numbers[2] > 0, numbers[3] > 0 else { return nil }
        var shapes: [CheinVectorShape] = []
        var rest = text[...]
        while let open = rest.range(of: "<path") {
            guard let close = rest[open.upperBound...].range(of: ">") else { break }
            let tag = String(rest[open.lowerBound..<close.upperBound])
            rest = rest[close.upperBound...]
            guard let data = attribute("d", in: tag),
                  let fill = attribute("fill", in: tag),
                  let color = color(fill) else { continue }
            shapes.append(CheinVectorShape(path: path(data), color: color))
        }
        return CheinVectorDrawing(size: CGSize(width: numbers[2], height: numbers[3]), shapes: shapes)
    }

    /// The value of ` name="…"` in `text` (the first one).
    static func attribute(_ name: String, in text: String) -> String? {
        guard let start = text.range(of: " " + name + "=\"") else { return nil }
        let after = text[start.upperBound...]
        guard let end = after.firstIndex(of: "\"") else { return nil }
        return String(after[..<end])
    }

    static func color(_ fill: String) -> Color? {
        switch fill.lowercased() {
        case "white": return .white
        case "black": return .black
        default:
            guard fill.hasPrefix("#"), fill.count == 7, let value = UInt32(fill.dropFirst(), radix: 16) else { return nil }
            return Color(
                red: Double((value >> 16) & 0xFF) / 255,
                green: Double((value >> 8) & 0xFF) / 255,
                blue: Double(value & 0xFF) / 255
            )
        }
    }

    /// SVG path data → Path. M L H V C Z (and their relative forms); a pair after M is a line, as SVG has it.
    /// Another command ends the reading (the shape keeps what was read).
    static func path(_ data: String) -> Path {
        var path = Path()
        let bytes = Array(data.utf8)
        var index = 0
        var command: UInt8 = 0
        var current = CGPoint.zero
        var start = CGPoint.zero

        func isSeparator(_ byte: UInt8) -> Bool { byte == 32 || byte == 44 || byte == 9 || byte == 10 || byte == 13 }
        func isDigit(_ byte: UInt8) -> Bool { byte >= 48 && byte <= 57 }
        func isCommand(_ byte: UInt8) -> Bool {
            ((byte >= 65 && byte <= 90) || (byte >= 97 && byte <= 122)) && byte != 69 && byte != 101
        }
        func skip() {
            while index < bytes.count, isSeparator(bytes[index]) { index += 1 }
        }
        func number() -> CGFloat? {
            skip()
            let begin = index
            if index < bytes.count, bytes[index] == 45 || bytes[index] == 43 { index += 1 }
            var digits = 0
            while index < bytes.count, isDigit(bytes[index]) { index += 1; digits += 1 }
            if index < bytes.count, bytes[index] == 46 {
                index += 1
                while index < bytes.count, isDigit(bytes[index]) { index += 1; digits += 1 }
            }
            guard digits > 0 else {
                index = begin
                return nil
            }
            if index < bytes.count, bytes[index] == 101 || bytes[index] == 69 {
                var look = index + 1
                if look < bytes.count, bytes[look] == 45 || bytes[look] == 43 { look += 1 }
                if look < bytes.count, isDigit(bytes[look]) {
                    index = look
                    while index < bytes.count, isDigit(bytes[index]) { index += 1 }
                }
            }
            guard let text = String(bytes: bytes[begin..<index], encoding: .ascii), let value = Double(text) else { return nil }
            return CGFloat(value)
        }
        func point(relative: Bool) -> CGPoint? {
            guard let x = number(), let y = number() else { return nil }
            return relative ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
        }

        reading: while true {
            skip()
            guard index < bytes.count else { break }
            let byte = bytes[index]
            if isCommand(byte) {
                command = byte
                index += 1
                if byte == 90 || byte == 122 {
                    path.closeSubpath()
                    current = start
                }
                continue
            }
            let relative = command >= 97
            switch command {
            case 77, 109: // M m
                guard let to = point(relative: relative) else { break reading }
                path.move(to: to)
                current = to
                start = to
                command = relative ? 108 : 76
            case 76, 108: // L l
                guard let to = point(relative: relative) else { break reading }
                path.addLine(to: to)
                current = to
            case 72, 104: // H h
                guard let x = number() else { break reading }
                current = CGPoint(x: relative ? current.x + x : x, y: current.y)
                path.addLine(to: current)
            case 86, 118: // V v
                guard let y = number() else { break reading }
                current = CGPoint(x: current.x, y: relative ? current.y + y : y)
                path.addLine(to: current)
            case 67, 99: // C c
                guard let one = point(relative: relative),
                      let two = point(relative: relative),
                      let to = point(relative: relative) else { break reading }
                path.addCurve(to: to, control1: one, control2: two)
                current = to
            default:
                break reading
            }
        }
        return path
    }
}

/// The drawing of `.xcx-art .fig` alone: the white ground (`empty_state_bg.svg`, inset 8 pt at the top and 6 pt at
/// the sides) under the figure (`empty_state_figure.svg`), in a 168 × 150 frame. At the accessibility text sizes it
/// is drawn at 60 %, so the text beside or under it keeps the room. Hidden from VoiceOver.
public struct CheinEmptyFigure: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    private let width: CGFloat
    private let height: CGFloat

    public init(width: CGFloat = 168, height: CGFloat = 150) {
        self.width = width
        self.height = height
    }

    private var scale: CGFloat { typeSize.isAccessibilitySize ? 0.6 : 1 }

    public var body: some View {
        ZStack {
            CheinVectorArt("empty/empty_state_bg.svg")
                .padding(.top, 8 * scale * height / 150)
                .padding(.horizontal, 6 * scale * width / 168)
            CheinVectorArt("empty/empty_state_figure.svg")
        }
        .frame(width: width * scale, height: height * scale)
        .accessibilityHidden(true)
    }
}

/// The prototype's empty drawing (`.xcx-art`, roam.js): the white ground (`empty_state_bg.svg`, inset 8 pt at the top
/// and 6 pt at the sides) under the figure (`empty_state_figure.svg`) in a 168 × 150 frame, the title 18 pt below it,
/// and, where the page has one, one primary action 12 pt below. 48 pt above, 24 pt at the sides, 8 pt below.
/// The drawing is hidden from VoiceOver and the title is read; at the accessibility text sizes the drawing gets
/// smaller, the text does not.
public struct CheinEmptyArt: View {
    private let title: String
    private let actionTitle: String?
    private let action: (() -> Void)?

    public init(_ title: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.title = title
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        VStack(spacing: 0) {
            CheinEmptyFigure()
            Text(title)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 18)
            if let actionTitle, let action {
                CheinButton(actionTitle, action: action)
                    .padding(.top, 12)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 48)
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }
}
