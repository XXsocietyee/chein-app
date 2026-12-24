#if canImport(UIKit)
import SRCore
import SwiftUI
import UIKit

/// 假画，只给预览用：四套真的画（a7-page1、a7-page2）合进来就不走它了。
/// 先后照 SRPassportBook：各站，照片和印，清点。
struct SRPassportPreviewArt: SRPassportArt {
    let content: SRPassportContent, page: CGSize, scale: CGFloat
    var count: Int { content.book.count }
    init(content: SRPassportContent, page: CGSize, scale: CGFloat) { self.content = content; self.page = page; self.scale = scale }

    private let ink = UIColor(red: 0.122, green: 0.176, blue: 0.667, alpha: 1)

    private func draw(_ size: CGSize, _ body: (CGContext) -> Void) -> CGImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale; format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: format).image { body($0.cgContext) }.cgImage!
    }
    private func write(_ text: String, _ size: CGFloat, _ at: CGPoint, _ color: UIColor) {
        (text as NSString).draw(at: at, withAttributes: [.font: UIFont.systemFont(ofSize: size, weight: .heavy), .foregroundColor: color])
    }
    private func ring(_ c: CGContext, _ at: CGPoint, _ r: CGFloat, _ name: String, isDashed: Bool = false) {
        ink.setStroke(); c.setLineWidth(isDashed ? 0.8 : 3); c.setLineDash(phase: 0, lengths: isDashed ? [3, 3] : [])
        c.strokeEllipse(in: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2))
        if !isDashed { write(name, r * 0.3, CGPoint(x: at.x - r * 0.15 * CGFloat(name.count), y: at.y - r * 0.2), ink) }
    }
    private var sealSpot: CGPoint { CGPoint(x: page.width * SRPassportCamera.seal.x, y: page.height * SRPassportCamera.seal.y) }
    private var sealSize: CGFloat { page.width * SRPassportCamera.seal.r }

    func sheet(_ index: Int) -> SRPassportSheet {
        func paper(_ isStamped: Bool) -> CGImage {
            draw(page) { c in
                UIColor(red: 0.90, green: 0.92, blue: 0.97, alpha: 1).setFill(); c.fill(CGRect(origin: .zero, size: page))
                let book = content.book, isLow = index % 2 == 1
                if index < book.front.count { for p in content.places(index, page.width, page.height) { if let b = p.stamp { ring(c, CGPoint(x: b.midX, y: b.midY), b.width / 2, content.name(p.stop)) } else if let b = p.picture { write(content.name(p.stop), b.height * 0.2, CGPoint(x: b.x, y: b.midY), ink) } } }
                if book.isTally(index), isLow { write(content.closing, page.width * 0.05, CGPoint(x: page.width * 0.05, y: page.height * 0.7), ink) }
                if book.isSeal(index), isLow {
                    write(content.city, page.width * 0.07, CGPoint(x: page.width * 0.05, y: page.height * 0.3), ink)
                    ring(c, sealSpot, sealSize * 0.95, content.city, isDashed: !isStamped)
                }
            }
        }
        return SRPassportSheet(ink: paper(false), stamped: content.book.isSeal(index) && index % 2 == 1 ? paper(true) : nil, glow: nil, shine: draw(page) { c in
            UIColor(red: 0.5, green: 0.3, blue: 0.9, alpha: 0.5).setStroke()
            for y in stride(from: CGFloat(4), to: page.height, by: 8) { c.stroke(CGRect(x: 0, y: y, width: page.width, height: 0.01), width: 0.5) }
        })
    }
    func cover() -> CGImage {
        draw(page) { c in
            UIColor(red: 0.09, green: 0.024, blue: 0.13, alpha: 1).setFill(); c.fill(CGRect(origin: .zero, size: page))
            write(content.date.components(separatedBy: ".").first ?? "", page.width * 0.085, CGPoint(x: page.width * 0.4, y: page.height * 0.42), .white)
        }
    }
    func back() -> CGImage { cover() }
    func desk(_ size: CGSize) -> CGImage { draw(size) { c in UIColor(red: 0.42, green: 0.05, blue: 0.09, alpha: 1).setFill(); c.fill(CGRect(origin: .zero, size: size)) } }
    func photo(_ index: Int, _ size: CGSize) -> CGImage? { content.stops.compactMap(\.photo).dropFirst(index).first }
    func stop(_ index: Int, _ size: CGSize) -> CGImage { content.stops[index].photo ?? cover() }
    func item(_ index: Int, _ size: CGSize) -> CGImage { content.items[index].picture ?? cover() }
    func seal() -> CGImage { draw(CGSize(width: sealSize * 2, height: sealSize * 2)) { c in ring(c, CGPoint(x: sealSize, y: sealSize), sealSize * 0.95, content.city) } }
}

#if DEBUG
private enum SRPassportSample {
    static func picture(_ hue: CGFloat) -> CGImage {
        UIGraphicsImageRenderer(size: CGSize(width: 160, height: 160)).image { UIColor(hue: hue, saturation: 0.5, brightness: 0.8, alpha: 1).setFill(); $0.fill(CGRect(x: 0, y: 0, width: 160, height: 160)) }.cgImage!
    }
    static let content = SRPassportContent(title: "最后一件失物", city: "失物招领处", number: "", date: "2026.12.24", echo: "", start: [], end: [], kilometres: 2.4,
                                           stops: ["门口", "柜台", "库房", "站台"].enumerated().map { .init(name: $1, day: "", photo: picture(CGFloat($0) / 5), point: nil) },
                                           items: ["雨伞", "钥匙"].enumerated().map { .init(name: $1, picture: picture(0.6 + CGFloat($0) / 6)) }, dice: [12, 20, 17], ending: "", sticker: picture(0.12))
}
#Preview("护照 · 走一遍") { SRPassportView(content: SRPassportSample.content, look: .paper) {} }
#Preview("护照 · 飞进来") { SRPassportFrame(content: SRPassportSample.content, look: .stardust, ms: 700) }
#Preview("护照 · 连翻") { SRPassportFrame(content: SRPassportSample.content, look: .paper, ms: 3050) }
#Preview("护照 · 盖章") { SRPassportFrame(content: SRPassportSample.content, look: .survival, ms: 6200) }
#Preview("护照 · 合上") { SRPassportFrame(content: SRPassportSample.content, look: .cyber, ms: 11600) }
#endif
#endif
