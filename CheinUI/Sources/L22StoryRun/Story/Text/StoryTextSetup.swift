import SRCore
import SRStory
import SwiftUI

// 约定的视图签名装不下的几样，走环境值：主机不给也能用。

private struct StoryTextPaceKey: EnvironmentKey { static let defaultValue = StoryTextPace.reading }
private struct StoryRevealScopeKey: EnvironmentKey { static let defaultValue = "" }
private struct StoryStillKey: EnvironmentKey { static let defaultValue = false }
private struct StoryImageOpenKey: EnvironmentKey { static let defaultValue: (@MainActor @Sendable (URL, String, CGRect) -> Void)? = nil }
private struct StoryReadingKey: EnvironmentKey { static let defaultValue: String? = nil }
private struct StoryGlyphLocatorKey: EnvironmentKey { static let defaultValue: StoryGlyphLocator? = nil }

public extension EnvironmentValues {
    /// 一章的第一段用 `.opening`；封面还盖着时用 `.hold`，揭开后改掉就开始写。
    var storyTextPace: StoryTextPace {
        get { self[StoryTextPaceKey.self] }
        set { self[StoryTextPaceKey.self] = newValue }
    }
    /// 哪个账号、哪一局、哪一章、哪一块。只在同一个范围里算「演过了」；重开一局换一个就会重演。
    var storyRevealScope: String {
        get { self[StoryRevealScopeKey.self] }
        set { self[StoryRevealScopeKey.self] = newValue }
    }
    /// 应用里自己的「动态效果」开关。和系统的减弱动态任一打开就不动。
    var storyStill: Bool {
        get { self[StoryStillKey.self] }
        set { self[StoryStillKey.self] = newValue }
    }
    /// 点图看大图：地址、图片说明、图现在在屏幕上的框。不给就点不动。
    var storyImageOpen: (@MainActor @Sendable (URL, String, CGRect) -> Void)? {
        get { self[StoryImageOpenKey.self] }
        set { self[StoryImageOpenKey.self] = newValue }
    }
    /// 正在朗读的那一段原文：字下面有一道线。没在读就是 nil。
    var storyReading: String? {
        get { self[StoryReadingKey.self] }
        set { self[StoryReadingKey.self] = newValue }
    }
    /// 要拿字的位置时，在外面建一个放进来。
    var storyGlyphLocator: StoryGlyphLocator? {
        get { self[StoryGlyphLocatorKey.self] }
        set { self[StoryGlyphLocatorKey.self] = newValue }
    }
}

/// 这次打开应用期间，哪些图揭过、哪些字写过。列表回收了视图也还记得。
@MainActor @Observable
public final class StoryRevealLedger {
    public static let shared = StoryRevealLedger()
    @ObservationIgnored var images = StoryImageMemory()
    @ObservationIgnored var texts = StoryTextMemory()
    /// 每加一次，正在手写的全部立刻写完。
    private(set) var rush = 0

    /// 纸本正在写的字全部马上写完。另外三套照网页：点一下不催，本来就不到两秒。
    public func finishAll() {
        texts.liftPen()
        rush += 1
    }
}

public extension View {
    /// 放在整页上：纸本还在写时，点哪里都全部写完；滑动不算点。不挡原来的点按和滑动。
    func storyTapFinishesText() -> some View {
        simultaneousGesture(TapGesture().onEnded { StoryRevealLedger.shared.finishAll() })
    }
}

/// 某个字现在在屏幕上哪里。给题目那组让字飞出来用。
///
///     let locator = StoryGlyphLocator()
///     page.environment(\.storyGlyphLocator, locator)
///     locator.frames(of: "雨伞", in: 那一段的原文)   // 每个字一个框，屏幕坐标；不在屏幕上的段落是空的
@MainActor
public final class StoryGlyphLocator {
    private var places: [String: () -> (plan: StoryTextPlan, origin: CGPoint)?] = [:]
    private var owners: [String: ObjectIdentifier] = [:]

    public nonisolated init() {}

    /// `nth`：这个词在这一段里第几次出现，从 0 数。
    public func frames(of word: String, in text: String, nth: Int = 0) -> [CGRect] {
        guard let place = places[text]?() else { return [] }
        return place.plan.boxes(of: word, nth: nth).map {
            CGRect(x: place.origin.x + $0.x, y: place.origin.y + $0.y, width: $0.width, height: $0.height)
        }
    }

    public func frame(ofCharacterAt index: Int, in text: String) -> CGRect? {
        guard let place = places[text]?(), let box = place.plan.box(at: index) else { return nil }
        return CGRect(x: place.origin.x + box.x, y: place.origin.y + box.y, width: box.width, height: box.height)
    }

    func add(_ text: String, owner: AnyObject, _ place: @escaping () -> (plan: StoryTextPlan, origin: CGPoint)?) {
        owners[text] = ObjectIdentifier(owner)
        places[text] = place
    }

    func remove(_ text: String, owner: AnyObject) {
        guard owners[text] == ObjectIdentifier(owner) else { return }
        owners[text] = nil
        places[text] = nil
    }
}
