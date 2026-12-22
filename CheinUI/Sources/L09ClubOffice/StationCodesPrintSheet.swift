import CheinDesign
import CoreGraphics
import CoreText
import Foundation
#if canImport(CoreImage)
import CoreImage
import CoreImage.CIFilterBuiltins
#endif

// MARK: - station-codes: the QR symbol and the printed sheets
//
// The code comes from CoreImage's QR generator (correction level Q). Its modules are read back once into a plain
// matrix, so every drawing (preview, PDF) has sharp edges, never smoothing, and a quiet zone of exactly four modules.
// The sheets are drawn into a PDF in points with CoreGraphics + CoreText (works on iOS and macOS, so it is unit-tested);
// printing hands that PDF to the system print panel. Nothing goes through the photo library.

public struct StationCodesSymbol: Sendable, Equatable {
    /// Modules per side, without the quiet zone (21, 25, 29, …).
    public let size: Int
    /// Row-major, `true` = dark.
    public let modules: [Bool]
    public static let quietZone = 4

    public func isDark(_ x: Int, _ y: Int) -> Bool { modules[y * size + x] }

    /// Modules per side with the quiet zone on both sides.
    public var sideWithQuietZone: Int { size + 2 * Self.quietZone }

    /// The symbol for `code`, or nil when the code is not in our format or CoreImage is missing.
    public static func make(_ code: String) -> StationCodesSymbol? {
        guard StationCodesFormat.isValid(code) else { return nil }
        #if canImport(CoreImage)
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(code.utf8)
        filter.correctionLevel = "Q"
        guard let output = filter.outputImage else { return nil }
        let context = CIContext(options: [.useSoftwareRenderer: true])
        guard let image = context.createCGImage(output, from: output.extent) else { return nil }
        return read(image)
        #else
        return nil
        #endif
    }

    /// Reads a 1-pixel-per-module bitmap (the generator's own margin is dropped by finding the dark bounds).
    static func read(_ image: CGImage) -> StationCodesSymbol? {
        let w = image.width, h = image.height
        guard w > 0, h > 0, let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                                     space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue),
              let buffer = context.data else { return nil }
        context.interpolationQuality = .none
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let pixels = buffer.bindMemory(to: UInt8.self, capacity: w * h)
        var minX = w, minY = h, maxX = -1, maxY = -1
        for y in 0..<h { for x in 0..<w where pixels[y * w + x] < 128 {
            minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
        } }
        let n = maxX - minX + 1
        guard maxX >= 0, n == maxY - minY + 1, n >= 21, (n - 17) % 4 == 0 else { return nil }
        var modules = [Bool](repeating: false, count: n * n)
        for y in 0..<n { for x in 0..<n { modules[y * n + x] = pixels[(minY + y) * w + minX + x] < 128 } }
        return StationCodesSymbol(size: n, modules: modules)
    }

    /// A bitmap with the quiet zone, `scale` pixels per module, for the on-screen preview (draw with interpolation off).
    public func image(scale: Int = 1) -> CGImage? {
        let side = sideWithQuietZone * scale
        guard let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: side, height: side))
        context.setShouldAntialias(false)
        context.setFillColor(gray: 0, alpha: 1)
        for y in 0..<size { for x in 0..<size where isDark(x, y) {
            // CGContext's origin is bottom-left.
            let px = (x + Self.quietZone) * scale, py = side - (y + Self.quietZone + 1) * scale
            context.fill(CGRect(x: px, y: py, width: scale, height: scale))
        } }
        return context.makeImage()
    }
}

/// The printed pages, in PDF points (A4 = 595.28 × 841.89).
public enum StationCodesPDF {
    public static let pageSize = CGSize(width: 210 * 72 / 25.4, height: 297 * 72 / 25.4)
    static func points(_ mm: Double) -> CGFloat { CGFloat(mm * 72 / 25.4) }

    /// One PDF page per sheet; nil when nothing is selected or a code cannot be drawn.
    /// The words printed on the sheet, in the page's language (what is on screen is what comes out of the printer).
    public static func hint(_ lang: CheinLang) -> String { lang == .en ? "Scan with Chein" : "打开城瘾扫一扫" }
    public static func title(_ lang: CheinLang) -> String { lang == .en ? "Station codes" : "站点码" }
    public static func fileName(_ lang: CheinLang) -> String { lang == .en ? "station-codes.pdf" : "站点码.pdf" }

    public static func data(stations: [StationCodesStation], leftOut: Set<String>, size: StationCodesSize, lang: CheinLang = .zh) -> Data? {
        let pages = StationCodesPrintList.pages(stations, leftOut: leftOut, size: size)
        guard !pages.isEmpty else { return nil }
        let out = NSMutableData()
        var box = CGRect(origin: .zero, size: pageSize)
        guard let consumer = CGDataConsumer(data: out as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: &box, [kCGPDFContextTitle as String: title(lang)] as CFDictionary) else { return nil }
        for page in pages {
            context.beginPDFPage(nil)
            // Draw top-left first, like the paper on screen.
            context.translateBy(x: 0, y: pageSize.height)
            context.scaleBy(x: 1, y: -1)
            for (slot, station) in page.enumerated() {
                guard let symbol = StationCodesSymbol.make(station.code) else { context.endPDFPage(); context.closePDF(); return nil }
                draw(station, symbol: symbol, slot: slot, size: size, lang: lang, in: context)
            }
            context.endPDFPage()
        }
        context.closePDF()
        return out as Data
    }

    /// The rectangle of the code at `slot` on its page (quiet zone included), in top-left points. Tests read it back.
    public static func codeRect(slot: Int, size: StationCodesSize) -> CGRect {
        let cell = cellRect(slot: slot, size: size)
        let side = points(size.codeMillimetres)
        let text = textHeight(size)
        return CGRect(x: cell.midX - side / 2, y: cell.minY + (cell.height - side - text) / 2, width: side, height: side)
    }

    static func cellRect(slot: Int, size: StationCodesSize) -> CGRect {
        let w = pageSize.width / CGFloat(size.columns), h = pageSize.height / CGFloat(size.rows)
        return CGRect(x: CGFloat(slot % size.columns) * w, y: CGFloat(slot / size.columns) * h, width: w, height: h)
    }

    /// Name, the letters, and (not on stickers) 打开城瘾扫一扫, in millimetres.
    static func fontMillimetres(_ size: StationCodesSize) -> (name: Double, letters: Double, hint: Double) {
        switch size {
        case .four: return (6, 4, 3.2)
        case .one: return (12, 7, 5)
        case .stickers: return (4.2, 3.4, 0)
        }
    }

    static func textHeight(_ size: StationCodesSize) -> CGFloat {
        let f = fontMillimetres(size)
        return points(f.name + f.letters + f.hint + 6)
    }

    private static func draw(_ station: StationCodesStation, symbol: StationCodesSymbol, slot: Int, size: StationCodesSize, lang: CheinLang, in context: CGContext) {
        let cell = cellRect(slot: slot, size: size)
        if size.perSheet > 1 {
            // cut line
            context.saveGState()
            context.setStrokeColor(gray: 0.75, alpha: 1)
            context.setLineWidth(0.5)
            context.setLineDash(phase: 0, lengths: [4, 3])
            context.stroke(cell.insetBy(dx: 0.25, dy: 0.25))
            context.restoreGState()
        }
        let rect = codeRect(slot: slot, size: size)
        let module = rect.width / CGFloat(symbol.sideWithQuietZone)
        context.saveGState()
        context.setShouldAntialias(false)
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(rect)
        context.setFillColor(gray: 0, alpha: 1)
        for y in 0..<symbol.size {
            var x = 0
            while x < symbol.size {
                guard symbol.isDark(x, y) else { x += 1; continue }
                var end = x
                while end < symbol.size, symbol.isDark(end, y) { end += 1 }
                context.fill(CGRect(x: rect.minX + CGFloat(x + StationCodesSymbol.quietZone) * module,
                                    y: rect.minY + CGFloat(y + StationCodesSymbol.quietZone) * module,
                                    width: CGFloat(end - x) * module, height: module))
                x = end
            }
        }
        context.restoreGState()
        let f = fontMillimetres(size)
        let width = textWidth(size)
        let language = lang == .en ? "en" : "zh-Hans"
        var top = rect.maxY + points(2)
        top = line("\(station.number) · \(station.name)", font: font(points(f.name), bold: true, language: language), gray: 0, centerX: cell.midX, maxWidth: width, top: top, in: context) + points(1)
        top = line(station.code, font: CTFontCreateWithName("Menlo-Regular" as CFString, points(f.letters), nil), gray: 0, centerX: cell.midX, maxWidth: width, top: top, in: context) + points(1)
        if f.hint > 0 {
            _ = line(hint(lang), font: font(points(f.hint), bold: false, language: language), gray: 0.42, centerX: cell.midX, maxWidth: width, top: top, in: context)
        }
    }

    /// Text may use the cell's width minus 3 mm on each side; longer lines end in an ellipsis.
    static func textWidth(_ size: StationCodesSize) -> CGFloat {
        cellRect(slot: 0, size: size).width - 2 * points(3)
    }

    /// The station line as it is printed (bold name font), cut to `textWidth`. Tests measure it.
    static func nameLine(_ station: StationCodesStation, size: StationCodesSize, lang: CheinLang = .zh) -> CTLine {
        let f = fontMillimetres(size)
        return fitted("\(station.number) · \(station.name)", font: font(points(f.name), bold: true, language: lang == .en ? "en" : "zh-Hans"),
                      gray: 0, maxWidth: textWidth(size))
    }

    static func width(of line: CTLine) -> CGFloat {
        var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
        return CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
    }

    private static func font(_ size: CGFloat, bold: Bool, language: String) -> CTFont {
        let base = CTFontCreateUIFontForLanguage(.system, size, language as CFString) ?? CTFontCreateWithName("PingFangSC-Regular" as CFString, size, nil)
        guard bold else { return base }
        return CTFontCreateCopyWithSymbolicTraits(base, size, nil, .traitBold, .traitBold) ?? base
    }

    /// One line of text, cut with an ellipsis at the end when it is wider than `maxWidth`.
    static func fitted(_ text: String, font: CTFont, gray: CGFloat, maxWidth: CGFloat) -> CTLine {
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: gray, alpha: 1)
        ]
        let full = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes) as CFAttributedString)
        guard width(of: full) > maxWidth else { return full }
        let ellipsis = CTLineCreateWithAttributedString(NSAttributedString(string: "…", attributes: attributes) as CFAttributedString)
        return CTLineCreateTruncatedLine(full, Double(maxWidth), .end, ellipsis) ?? full
    }

    /// Draws one centred line, at most `maxWidth` wide, whose top is at `top` (top-left coordinates); returns its bottom.
    private static func line(_ text: String, font: CTFont, gray: CGFloat, centerX: CGFloat, maxWidth: CGFloat, top: CGFloat, in context: CGContext) -> CGFloat {
        let ctLine = fitted(text, font: font, gray: gray, maxWidth: maxWidth)
        var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
        let width = CGFloat(CTLineGetTypographicBounds(ctLine, &ascent, &descent, &leading))
        context.saveGState()
        // The page is flipped; flip the text back around its baseline.
        context.translateBy(x: centerX - width / 2, y: top + ascent)
        context.scaleBy(x: 1, y: -1)
        context.textPosition = .zero
        CTLineDraw(ctLine, context)
        context.restoreGState()
        return top + ascent + descent
    }
}
