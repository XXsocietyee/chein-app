import CoreGraphics
import ImageIO
import SRCore
import SRQuestions
import SRSkins
import SwiftUI
import UniformTypeIdentifiers

#if DEBUG
/// 预览用的图：现画几张存到临时目录，不带真实内容。
private enum QZImageDemoArt {
    static func question(_ base: QZQuestion, broken: Bool) -> QZQuestion {
        guard case let .image(items) = base.body else { return base }
        var next = base
        next.body = .image(items.enumerated().map { i, item in
            QZItem(id: item.id, text: item.text, image: broken && i == 1 ? URL(string: "https://example.invalid/none.jpg") : file(i))
        })
        return next
    }
    private static func file(_ i: Int) -> URL? {
        let shapes: [(Int, Int)] = [(900, 600), (600, 900), (800, 800), (1000, 560), (560, 1000), (900, 680)]
        let (w, h) = shapes[i % shapes.count], url = FileManager.default.temporaryDirectory.appendingPathComponent("qz-image-demo-\(i).jpg")
        if FileManager.default.fileExists(atPath: url.path) { return url }
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        let warm = CGFloat(i % 3) / 3
        c.setFillColor(CGColor(srgbRed: 0.75, green: 0.6 + warm * 0.3, blue: 0.45 + warm * 0.4, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
        c.setFillColor(CGColor(srgbRed: 0.18, green: 0.25 + warm * 0.2, blue: 0.3, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: w, height: h / 3))
        for k in 0...i {
            c.setFillColor(CGColor(srgbRed: 0.9 - warm * 0.5, green: 0.3 + warm * 0.4, blue: 0.2, alpha: 1))
            c.fillEllipse(in: CGRect(x: w * (k + 1) / (i + 3), y: h / 3, width: w / 6, height: w / 5))
        }
        guard let image = c.makeImage(), let to = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(to, image, nil)
        return CGImageDestinationFinalize(to) ? url : nil
    }
}

/// 预览用的假主机：不看对错，照设定回话。
private struct QZImageDemo: View {
    enum Way { case right, wrong, ended, waiting, offline }
    var look: Look = .paper, palette: Palette = .standard, way: Way = .right, long = false, reduced = false, broken = false
    @State private var session: QZSession?
    @State private var refusals = 0

    private var context: QZContext {
        var c = QZContext(look: look, palette: palette, pet: .gudu, reduced: reduced)
        c.refusals = refusals
        return c
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(context.skin.ground)
            if let session {
                Text(session.question.title).font(.system(size: 20, weight: .medium)).foregroundStyle(Color(context.skin.ink)).padding(.horizontal, 28).offset(y: 122)
                QZImageView(question: session.question, phase: session.phase, context: context, onEvent: handle)
            }
        }
        .frame(width: 390, height: 844)
        .onAppear {
            guard session == nil else { return }
            var fresh = QZSession(question: QZImageDemoArt.question(long ? QZSamples.longest(.image) : QZSamples.short(.image), broken: broken))
            fresh.entered()
            session = fresh
        }
    }

    private func handle(_ event: QZEvent) {
        switch event {
        case .touched: session?.touched()
        case let .submit(payload):
            guard let request = session?.submit(payload, now: 0) else { refusals += 1; return }
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                switch way {
                case .waiting: break
                case .offline: session?.offline(request.id)
                case .wrong: session?.receive(QZVerdict(.wrong), for: request.id, now: 0)
                case .ended: session?.receive(QZVerdict(.ended), for: request.id, now: 0)
                case .right: session?.receive(QZVerdict(.right), for: request.id, now: 0)
                }
            }
        default: break
        }
    }
}

#Preview("星尘") { QZImageDemo(look: .stardust) }
#Preview("纸本") { QZImageDemo(look: .paper) }
#Preview("末世") { QZImageDemo(look: .survival) }
#Preview("城市") { QZImageDemo(look: .cyber) }
#Preview("等回执") { QZImageDemo(look: .cyber, palette: .yellow, way: .waiting) }
#Preview("错：纸本") { QZImageDemo(look: .paper, way: .wrong) }
#Preview("错：末世") { QZImageDemo(look: .survival, way: .wrong) }
#Preview("错：城市") { QZImageDemo(look: .cyber, way: .wrong) }
#Preview("错：星尘") { QZImageDemo(look: .stardust, way: .wrong) }
#Preview("没做对就结束") { QZImageDemo(look: .paper, way: .ended) }
#Preview("没送到") { QZImageDemo(look: .paper, way: .offline) }
#Preview("最长题，六张") { QZImageDemo(look: .stardust, long: true) }
#Preview("减弱动态") { QZImageDemo(look: .survival, reduced: true) }
#Preview("有一张没下来") { QZImageDemo(look: .paper, broken: true) }
#Preview("题面里没有图") {
    QZImageView(question: QZSamples.short(.image), phase: .playing, context: QZContext(look: .cyber), onEvent: { _ in }).frame(width: 390, height: 844).background(.black)
}
#Preview("成品") {
    ScrollView {
        ForEach(Look.allCases, id: \.self) { look in
            let question = QZImageDemoArt.question(QZSamples.short(.image), broken: false)
            QZImageKeepsake(question: question, answer: QZSamples.answer(question.body), context: QZContext(look: look))
        }
    }
}
#endif
