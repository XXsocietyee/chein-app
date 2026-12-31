import CheinDesign
import SRStory
import SwiftUI

/// 获得一件东西：柔和渐显，2.6 秒以后自己走。不挡点按，旁白念一次。
public struct StoryItemNotice: View {
    public static let stay = StoryNoticeMotion.stay
    private let item: StoryThing, loaded: Bool, onDone: () -> Void
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isIn = false

    /// `loaded`：装进背包了；不是就放在待领取。
    public init(item: StoryThing, loaded: Bool, onDone: @escaping () -> Void) { self.item = item; self.loaded = loaded; self.onDone = onDone }

    public var body: some View {
        let title = StoryToolsCopy.gained(item).text(lang), note = (loaded ? StoryToolsCopy.loaded(item) : StoryToolsCopy.waits).text(lang)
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
        .animation(reduceMotion ? nil : .easeInOut(duration: StoryNoticeMotion.fade), value: isIn)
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
}

public extension View {
    /// 盖在故事页上。每读回一份就和上一份比，多出来的一件件提示；`paused` 时先攒着（正在做题、开着卡片）。
    func storyItemNotices(_ read: StoryToolsRead?, paused: Bool = false) -> some View { modifier(StoryItemNotices(read: read, paused: paused)) }
}

private struct StoryItemNotices: ViewModifier {
    let read: StoryToolsRead?, paused: Bool
    @Environment(\.scenePhase) private var phase
    @State private var spot: CGRect?
    @State private var gains = StoryItemGains()
    func body(content: Content) -> some View {
        content
            .environment(\.storyBagRead, read)
            .onPreferenceChange(StoryBagSpotKey.self) { spot = $0 }
            .safeAreaInset(edge: .top, spacing: 0) {
                if !paused, phase == .active, let item = gains.showing {
                    StoryItemNotice(item: item, loaded: !item.waiting) { gains.next() }.id(item.source)
                } else if !paused, phase == .active, let read, !read.roster.isEmpty {
                    let inbox = StoryBagInbox.open(read)
                    if let line = inbox.journal.active, let person = read.roster.first(where: { $0.id == line.castId }) {
                        StoryBagNotice(line: line, person: person, target: spot) {
                            inbox.journal.land(line.id)
                        }
                        .id(line.id)
                        .transition(.opacity)
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let read, !read.isCarol {
                    StoryWalkingVoiceView(hit: paused ? nil : read.walkingVoice, people: read.roster)
                        .id(read.journalScope)
                }
            }
            .onChange(of: read, initial: true) { if let read { gains.takeConfirmed(read) } else { gains = StoryItemGains() } }
    }
}
