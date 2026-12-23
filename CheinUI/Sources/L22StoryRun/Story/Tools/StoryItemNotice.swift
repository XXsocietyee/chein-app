import CheinDesign
import SRStory
import SwiftUI

/// 获得一件东西：从右边滑进来，停 2.6 秒自己走。不挡点按，旁白念一次。
public struct StoryItemNotice: View {
    public static let stay = 2.6
    private let item: StoryThing, loaded: Bool, onDone: () -> Void
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isIn = false

    /// `loaded`：装进背包了；不是就放在待领取。
    public init(item: StoryThing, loaded: Bool, onDone: @escaping () -> Void) { self.item = item; self.loaded = loaded; self.onDone = onDone }

    public var body: some View {
        let title = StoryToolsCopy.gained(item).text(lang), note = (loaded ? StoryToolsCopy.loaded(item) : StoryToolsCopy.waits).text(lang)
        HStack(spacing: 10) {
            StoryThingArt(thing: item, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title).font(.subheadline.weight(.bold)).foregroundStyle(skin.ink)
                Text(verbatim: note).font(.footnote).foregroundStyle(skin.inkSoft)
            }
        }
        .padding(.leading, 10).padding(.trailing, 14).padding(.vertical, 10)
        .background(Color(skin.base.panel), in: UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 20, topTrailingRadius: 6, style: .continuous))
        .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
        .frame(maxWidth: 290, alignment: .trailing)
        .padding(.trailing, 12)
        .offset(x: isIn || reduceMotion ? 0 : 320).opacity(isIn ? 1 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            AccessibilityNotification.Announcement(title + "，" + note).post()
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.55, bounce: 0.2)) { isIn = true }
            guard (try? await Task.sleep(for: .seconds(Self.stay))) != nil else { return }
            withAnimation(.easeIn(duration: 0.3)) { isIn = false }
            guard (try? await Task.sleep(for: .seconds(0.35))) != nil else { return }
            onDone()
        }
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
                    StoryItemNotice(item: item, loaded: !item.waiting) { gains.next() }.id(item.source).padding(.top, 64)
                }
            }
            .onChange(of: read, initial: true) { if let read { gains.take(read) } }
    }
}
