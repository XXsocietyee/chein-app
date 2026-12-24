import CoreGraphics
import Foundation
#if canImport(UIKit)
import SwiftUI
import UIKit
#endif

/// 从票夹点「开始游戏」到游玩页这一次：票夹那一屏的样子，和票在哪。
/// 游玩页拿它当第一帧接着演进场。拿一次就没；过 5 秒、换了账号也作废。
@MainActor
public final class CheinGameLaunch {
    public static let shared = CheinGameLaunch()

    /// 单位是点，page 是整屏的图。cover 是票上那张图；切不出来就是整张票。
    public struct Shot {
        public let page: CGImage, cover: CGImage, ticket: CGRect, size: CGSize, scale: CGFloat
        public init(page: CGImage, cover: CGImage, ticket: CGRect, size: CGSize, scale: CGFloat) {
            self.page = page; self.cover = cover; self.ticket = ticket; self.size = size; self.scale = scale
        }
    }

    /// 游玩那边装上：这一局有没有进场。`known` 只看记住的，`ask` 去问。nil 是还不知道。
    public var known: ([String: String]) -> Bool? = { _ in false }
    public var ask: ([String: String]) async -> Bool? = { _ in false }
    public var account: () -> String? = { nil }

    private var held: (shot: Shot, play: [String: String], account: String?, at: Date)?

    public init() {}

    /// 铺色那一秒里等答复，最多再等 3 秒。没有进场的马上答，不多等。
    public func enters(_ play: [String: String], fill: Duration = .seconds(1), patience: Duration = .seconds(3)) async -> Bool {
        let start = ContinuousClock.now
        var said = known(play)
        if said == nil {
            let ask = ask
            said = await withTaskGroup(of: Bool?.self) { group in
                group.addTask { await ask(play) }
                group.addTask { try? await Task.sleep(for: fill + patience); return nil }
                let first = await group.next() ?? nil
                group.cancelAll()
                return first
            }
        }
        guard said == true, !Task.isCancelled else { return false }
        try? await Task.sleep(until: start + fill, clock: .continuous)
        return !Task.isCancelled
    }

    public func hold(_ shot: Shot, for play: [String: String], now: Date = Date()) { held = (shot, Self.scope(play), account(), now) }

    /// 拿走的那一份，只给同一局用。
    public struct Taken {
        public let shot: Shot
        fileprivate let play: [String: String]
        public func fits(_ params: [String: String]) -> Bool { play == CheinGameLaunch.scope(params) }
    }

    /// 只给同一个账号。问过一次就没了。
    public func take(now: Date = Date()) -> Taken? {
        defer { held = nil }
        guard let held, held.account == account(), now.timeIntervalSince(held.at) < 5 else { return nil }
        return Taken(shot: held.shot, play: held.play)
    }

    fileprivate nonisolated static func scope(_ play: [String: String]) -> [String: String] { play.filter { ["activityId", "topicId"].contains($0.key) } }

    #if canImport(UIKit)
    fileprivate weak var card: UIView?

    /// 拍下票夹这一屏。票不在屏上就不拍，照平常换页。art 是票面那张画的原图：票上只露出一块，进场要整张。
    @discardableResult
    public func hold(for play: [String: String], art: CGImage? = nil) -> Bool {
        held = nil
        guard let card, let window = card.window, window.bounds.width > 0 else { return false }
        let ticket = card.convert(card.bounds, to: window), format = UIGraphicsImageRendererFormat(for: window.traitCollection)
        format.opaque = true; format.preferredRange = .standard
        let picture = UIGraphicsImageRenderer(size: window.bounds.size, format: format).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: false) }
        guard let page = picture.cgImage else { return false }
        let k = picture.scale, cut = { (r: CGRect) in page.cropping(to: CGRect(x: r.minX * k, y: r.minY * k, width: r.width * k, height: r.height * k).integral) }
        // 票面四周 18 点、邮票边 7 点，里面是一张方图
        guard let cover = art ?? cut(CGRect(x: ticket.minX + 25, y: ticket.minY + 25, width: ticket.width - 50, height: ticket.width - 50)) ?? cut(ticket) else { return false }
        hold(Shot(page: page, cover: cover, ticket: ticket, size: window.bounds.size, scale: k), for: play)
        return true
    }

    /// 换页不带系统的推动画：前后是同一张图，动了反而看得出。
    public func quietly(_ change: () -> Void) {
        UIView.setAnimationsEnabled(false)
        var now = Transaction(); now.disablesAnimations = true
        withTransaction(now, change)
        // 换页要到下一轮才真的发生
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            UIView.setAnimationsEnabled(true)
        }
    }
    #endif
}

#if canImport(UIKit)
/// 垫在正中那张票底下，什么都不画，只为了知道票在屏上哪里。
public struct CheinGameLaunchCard: UIViewRepresentable {
    private let isCurrent: Bool
    public init(isCurrent: Bool) { self.isCurrent = isCurrent }
    public func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false; view.backgroundColor = .clear; view.isAccessibilityElement = false
        return view
    }
    public func updateUIView(_ view: UIView, context: Context) { if isCurrent { CheinGameLaunch.shared.card = view } }
}
#endif
