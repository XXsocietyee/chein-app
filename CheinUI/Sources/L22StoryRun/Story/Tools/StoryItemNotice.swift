import CheinDesign
import SRStory
import SwiftUI

/// 获得一件东西：从右边滑进来，2.6 秒以后自己走。不挡点按，旁白念一次。
public struct StoryItemNotice: View {
    public static let stay = StoryNoticeMotion.stay
    private let item: StoryThing, loaded: Bool, names: StoryStatNames, onDone: () -> Void
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    @State private var isIn = false

    /// `loaded`：装进背包了；不是就放在待领取。
    public init(item: StoryThing, loaded: Bool, names: StoryStatNames = StoryStatNames(), onDone: @escaping () -> Void) { self.item = item; self.loaded = loaded; self.names = names; self.onDone = onDone }

    public var body: some View {
        let title = StoryToolsCopy.gained(item).text(lang), note = (loaded ? StoryToolsCopy.loaded(item, names) : StoryToolsCopy.waits).text(lang)
        HStack(spacing: 12) {
            StoryThingArt(thing: item, size: 44)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: title).font(StorySkin.ui(15 * unit, .bold)).foregroundStyle(skin.ink).frame(minHeight: 19.5 * unit)
                Text(verbatim: note).font(StorySkin.ui(12.5 * unit, .medium)).foregroundStyle(Color(skin.base.mute)).frame(minHeight: 17.5 * unit)
            }
        }
        .padding(.leading, 9).padding(.trailing, 13).padding(.vertical, 9)
        .background(Color(skin.base.panel), in: UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 18, bottomTrailingRadius: 18, topTrailingRadius: 6, style: .continuous))
        .shadow(color: .black.opacity(0.4), radius: 20, y: 14)
        .opacity(isIn ? 1 : 0)
        .animation(.easeInOut(duration: StoryNoticeMotion.fade), value: isIn)
        .visualEffect { [isHome = isIn || reduceMotion] content, proxy in
            content.offset(x: isHome ? 0 : proxy.size.width * CGFloat(StoryNoticeMotion.hidden))
        }
        .animation(reduceMotion ? nil : slide, value: isIn)
        .frame(maxWidth: StoryNoticeMotion.width * max(1, min(unit, 1.35)), alignment: .trailing)
        .padding(.trailing, StoryNoticeMotion.trailing)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            AccessibilityNotification.Announcement(title + "，" + note).post()
            isIn = true
            guard (try? await Task.sleep(for: .seconds(Self.stay))) != nil else { return }
            isIn = false
            guard (try? await Task.sleep(for: .seconds(StoryNoticeMotion.gone))) != nil else { return }
            onDone()
        }
    }

    private var slide: Animation {
        let c = StoryNoticeMotion.curve
        return .timingCurve(c.0, c.1, c.2, c.3, duration: StoryNoticeMotion.slide)
    }
}

public extension View {
    /// 盖在故事页上。每读回一份就和上一份比，多出来的一件件提示；`paused` 时先攒着（正在做题、开着卡片）。
    func storyItemNotices(_ read: StoryToolsRead?, paused: Bool = false) -> some View { modifier(StoryItemNotices(read: read, paused: paused)) }
}

private struct StoryItemNotices: ViewModifier {
    let read: StoryToolsRead?, paused: Bool
    @State private var gains = StoryItemGains()
    func body(content: Content) -> some View {
        content
            .overlay(alignment: .topTrailing) {
                if !paused, let item = gains.showing {
                    StoryItemNotice(item: item, loaded: !item.waiting, names: read?.names ?? StoryStatNames()) { gains.next() }.id(item.source).padding(.top, StoryNoticeMotion.top)
                }
            }
            .onChange(of: read, initial: true) { if let read { gains.take(read) } }
    }
}
