// 只给对照画图用，不进产品。没编译、没跑（云端没有 Swift）。
// 和 L13Orders 的源码编进同一个模块（draw.sh），画真的 L13TicketWalletView；改前改后用的是同一份本文件。
// 用法：WalletShot <输出目录>。画出 780×1688 的 PNG，有一张不稳定或没停到该停的票就退出 1。
import AppKit
import CheinDesign
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

// MARK: - 替身。同一模块里的同名类型优先于 import 进来的，产品源码不用动

/// ImageRenderer 画不出系统的滚动视图（底下是 AppKit 的），这里只留「内容从顶上排、超出裁掉」。
struct ScrollView<Content: View>: View {
    private let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        Color.clear
            .overlay(alignment: .top) { content.frame(maxWidth: .infinity).fixedSize(horizontal: false, vertical: true) }
            .clipped()
    }
}

/// CheinAssets 的图在 Mac 上只有一块灰。封面换成现画的渐变，按文件名分颜色，每次都一样。
struct CheinPicture: View {
    private let path: String
    init(_ path: String) { self.path = path }
    var body: some View {
        let hue = Double(path.unicodeScalars.reduce(0) { ($0 * 31 + Int($1.value)) % 360 }) / 360
        LinearGradient(
            colors: [Color(hue: hue, saturation: 0.7, brightness: 0.9), Color(hue: hue, saturation: 0.9, brightness: 0.3)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }
}

/// CouponViews.swift 没有条件地 import UIKit，Mac 上编不了，draw.sh 不编它。Screen.swift 要这两个名字，票夹不会走到。
struct L13CouponWalletView: View {
    let state: String
    var body: some View { EmptyView() }
}
struct L13CouponDetailView: View {
    let state: String
    let ref: String?
    var body: some View { EmptyView() }
}

// 导航条的这几个名字 Mac 上没有。图里本来就不画导航条，只为编得过。
extension ToolbarItemPlacement {
    static var topBarLeading: ToolbarItemPlacement { .automatic }
    static var topBarTrailing: ToolbarItemPlacement { .automatic }
}
extension ToolbarPlacement {
    static var navigationBar: ToolbarPlacement { .automatic }
}
enum WalletBarTitle { case automatic, inline, large }
extension View {
    func navigationBarTitleDisplayMode(_ mode: WalletBarTitle) -> some View { self }
}

// MARK: - 场景

@MainActor
private struct WalletScene {
    let name: String
    var tickets: [L13Ticket] = []
    var state = "normal"
    var focus: String?
    var typeSize: DynamicTypeSize = .large
    var reduceMotion = false

    static let all: [WalletScene] = [
        WalletScene(name: "1-one", tickets: [ticket(1, team: true)]),
        WalletScene(name: "2-three-middle", tickets: three, focus: "w2"),
        WalletScene(name: "3-completed", tickets: [ticket(1, completed: true)]),
        WalletScene(name: "4-empty", state: "empty"),
        WalletScene(name: "5-large-type", tickets: [ticket(1, team: true)], typeSize: .accessibility3),
        WalletScene(name: "6-reduce-motion", tickets: [ticket(1, team: true)], reduceMotion: true),
    ]
    /// 不存盘。和第 2 张一样，就说明页面的 task 没跑，票没转到中间。
    static let unturned = WalletScene(name: "three-first", tickets: three)

    private static var three: [L13Ticket] { [ticket(1), ticket(2), ticket(3)] }

    /// 编号用 w1…w3：L13Pictures 只给这几个编号配封面，别的编号画的是线路图标。
    private static func ticket(_ n: Int, team: Bool = false, completed: Bool = false) -> L13Ticket {
        L13Ticket(
            id: "w\(n)",
            title: CheinCopy(zh: "最后一件失物", en: "The Last Lost Item"),
            subtitle: CheinCopy(zh: "城市定向 · 剩 \(n * 10) 天", en: "City Orienteering · \(n * 10) days left"),
            tag: nil,
            expiry: completed ? nil : CheinCopy(zh: "\(n * 10) 天内过期", en: "Expires in \(n * 10) days"),
            tone: .ok,
            team: team ? L13TeamRef(title: CheinCopy(zh: "测试小队", en: "Test team"), count: "2/4") : nil,
            orderID: "o\(n)",
            locked: false,
            completed: completed,
            noGame: false,
            play: ["activityId": "\(n)"]
        )
    }

    var page: AnyView {
        // 不接线上数据：tickets 直接从 liveTickets 来，页面不会去读网络。
        let session = L13Session(data: nil)
        session.liveTickets = tickets
        return AnyView(
            L13TicketWalletView(state: state, focus: focus)
                .tint(CheinColor.textPrimary)
                .environmentObject(session)
                // 动画全关：按钮上那道光一出现就到终点（按钮外面），不看什么时候画。
                .transaction { $0.animation = nil; $0.disablesAnimations = true }
                .frame(width: WalletShot.size.width, height: WalletShot.size.height)
                .background(CheinPaper.ground)
                .environment(\.cheinLang, .zh)
                .environment(\.locale, Locale(identifier: "zh_CN"))
                .environment(\.colorScheme, .dark)
                .environment(\.dynamicTypeSize, typeSize)
                // 公开的那个只读；带下划线的是 SwiftUI 自己留的可写版本。
                .environment(\._accessibilityReduceMotion, reduceMotion)
        )
    }
}

// MARK: - 画

/// 平常用 ImageRenderer。WALLET_HOST=window 换成屏幕外的真窗口：ImageRenderer 不跑页面的 task 时用，两边要用同一种。
@MainActor
private final class WalletCanvas {
    private let renderer: ImageRenderer<AnyView>?
    private let host: NSHostingView<AnyView>?
    private let window: NSWindow?

    init(_ page: AnyView) {
        let box = CGRect(origin: .zero, size: WalletShot.size)
        if ProcessInfo.processInfo.environment["WALLET_HOST"] == "window" {
            let host = NSHostingView(rootView: page)
            host.frame = box
            let window = NSWindow(contentRect: box, styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = host
            window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
            window.orderFrontRegardless()
            self.host = host; self.window = window; self.renderer = nil
        } else {
            let renderer = ImageRenderer(content: page)
            renderer.scale = WalletShot.scale
            renderer.proposedSize = ProposedViewSize(WalletShot.size)
            renderer.isOpaque = true
            self.renderer = renderer; self.host = nil; self.window = nil
        }
    }

    func close() { window?.close() }

    /// 统一成 8 位 sRGB，免得显示器不同、位深不同。
    func png() -> Data? {
        let width = Int(WalletShot.size.width * WalletShot.scale), height = Int(WalletShot.size.height * WalletShot.scale)
        guard let image = renderer?.cgImage ?? hosted(width, height), image.width == width, image.height == height,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let data = NSMutableData()
        guard let flat = context.makeImage(),
              let file = CGImageDestinationCreateWithData(data as CFMutableData, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(file, flat, nil)
        return CGImageDestinationFinalize(file) ? data as Data : nil
    }

    private func hosted(_ width: Int, _ height: Int) -> CGImage? {
        guard let host, let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
                                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        rep.size = WalletShot.size
        host.cacheDisplay(in: host.bounds, to: rep)
        return rep.cgImage
    }
}

@main
@MainActor
enum WalletShot {
    static let size = CGSize(width: 390, height: 844)
    static let scale: CGFloat = 2

    static func main() {
        guard CommandLine.arguments.count == 2 else { fail("用法：WalletShot <输出目录>") }
        _ = NSApplication.shared.setActivationPolicy(.prohibited)
        let out = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        let unturned = draw(.unturned)
        for scene in WalletScene.all {
            let data = draw(scene)
            if scene.focus != nil, data == unturned { fail("\(scene.name)：票没转到中间，页面的 task 没跑。改用 WALLET_HOST=window 再画，两边都要重画") }
            do {
                try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
                try data.write(to: out.appendingPathComponent(scene.name + ".png"))
            } catch { fail("\(scene.name)：写不进去，\(error)") }
            print("画好 \(scene.name)")
        }
    }

    /// 先画一次让页面出现，等 0.6 秒让 task 和 onAppear 跑完，再隔 0.2 秒画一次，连着两张一样才算停住。
    private static func draw(_ scene: WalletScene) -> Data {
        let canvas = WalletCanvas(scene.page)
        defer { canvas.close() }
        _ = canvas.png()
        spin(0.6)
        var last = canvas.png()
        for _ in 0..<15 {
            spin(0.2)
            let next = canvas.png()
            if let next, next == last { return next }
            last = next
        }
        fail(last == nil ? "\(scene.name)：画不出来，或尺寸不是 780×1688" : "\(scene.name)：等了 3 秒还在动")
    }

    private static func spin(_ seconds: TimeInterval) {
        let end = Date(timeIntervalSinceNow: seconds)
        while Date() < end {
            if !RunLoop.main.run(mode: .default, before: end) { usleep(5_000) }
        }
    }

    private static func fail(_ line: String) -> Never {
        FileHandle.standardError.write(Data((line + "\n").utf8))
        exit(1)
    }
}
