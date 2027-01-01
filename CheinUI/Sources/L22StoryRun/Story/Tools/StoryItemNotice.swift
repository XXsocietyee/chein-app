import CheinDesign
import SRStory
import SRCore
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
        let title = StoryToolsCopy.gained(item).text(lang)
        HStack(spacing: 12) {
            StoryThingArt(thing: item, size: 44)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: title).font(StorySkin.ui(15 * unit, .bold)).foregroundStyle(skin.ink).frame(minHeight: 19.5 * unit)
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
            AccessibilityNotification.Announcement(title).post()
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
    func storyItemNotices(_ read: StoryToolsRead?, paused: Bool = false, marked: Set<String> = [], roadStore: RunStore? = nil) -> some View {
        modifier(StoryItemNotices(marked: marked, read: read, paused: paused, roadStore: roadStore))
    }
}

/// Preference reduction follows the chapter order even when a single scroll passes several rows.
struct StoryReachedLines: PreferenceKey {
    static let defaultValue: [StoryBagLine] = []
    static func reduce(value: inout [StoryBagLine], nextValue: () -> [StoryBagLine]) { value += nextValue() }
}

struct StoryNoticeCoverKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        let next = nextValue()
        value = value || next
    }
}

struct StoryReachedItems: PreferenceKey {
    static let defaultValue = Set<String>()
    static func reduce(value: inout Set<String>, nextValue: () -> Set<String>) { value.formUnion(nextValue()) }
}

private struct StoryItemNotices: ViewModifier {
    let marked: Set<String>
    @State private var lines: [StoryBagLine] = []
    @State private var reached = Set<String>()
    @State private var toast: StoryRoadPickup.Item?
    @Environment(\.cheinLang) private var lang
    let read: StoryToolsRead?, paused: Bool
    @Environment(\.scenePhase) private var phase
    let roadStore: RunStore?
    @State private var covered = false
    private var reading: Bool { !paused && !covered && phase == .active }
    @State private var taking = false
    @State private var spot: CGRect?
    @State private var gains = StoryItemGains()
    func body(content: Content) -> some View {
        content
            .environment(\.storyBagRead, read)
            .onPreferenceChange(StoryBagSpotKey.self) { spot = $0 }
            .onPreferenceChange(StoryNoticeCoverKey.self) { covered = $0 }
            .onPreferenceChange(StoryReachedLines.self) { lines = $0 }
            .onPreferenceChange(StoryReachedItems.self) { reached = $0 }
            .safeAreaInset(edge: .top, spacing: 0) {
                if reading, let item = gains.showing {
                    StoryItemNotice(item: item, loaded: !item.waiting) { gains.next() }.id(item.source)
                } else if reading, let toast {
                    Text(verbatim: (lang == .en ? "Found " : "获得 ") + toast.name)
                        .font(.headline).transition(.opacity).task(id: toast.id) {
                            try? await Task.sleep(for: .seconds(StoryItemNotice.stay))
                            if !Task.isCancelled { self.toast = nil }
                        }
                } else if reading, let read, !read.roster.isEmpty {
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
                    VStack(spacing: 0) {
                        if reading, let roadStore, read.roadMeters != nil {
                            roadButton(read, StoryBagInbox.open(read), roadStore)
                        }
                        StoryWalkingVoiceView(hit: reading ? read.walkingVoice : nil, people: read.roster)
                            .id(read.journalScope)
                    }
                }
            }
            .onChange(of: roadStore != nil) { update() }
            .onChange(of: read?.journalScope) { toast = nil }
            .onChange(of: read, initial: true) { update() }
            .onChange(of: marked) { update() }
            .onChange(of: reading) { update() }
            .onChange(of: lines) { update() }
            .onChange(of: reached) { update() }
    }

    @ViewBuilder private func roadButton(_ read: StoryToolsRead, _ inbox: StoryBagInbox, _ store: RunStore) -> some View {
        if inbox.road.walk.available {
            if let part = read.roadPart, let stop = read.current?.id, let run = read.run,
               RunRules.allows(.takePart(stop: stop, part: part), in: run) {
                Button {
                    guard !taking, store.busy == nil else { return }
                    taking = true
                    Task { @MainActor in
                        defer { taking = false }
                        guard store.run == run else { return }
                        await store.takePart(stop: stop, part: part, session: run.sessionId)
                    }
                } label: {
                    Label(SRPetModePart(rawValue: part)?.name ?? part, systemImage: "bag.badge.plus")
                        .font(.body).frame(minHeight: 44)
                }
                .disabled(taking || store.busy != nil).buttonStyle(.bordered)
            } else if let item = inbox.road.carrying, read.roadSource == item {
                localButton(item, inbox, read)
            }
        }
    }

    private func localButton(_ item: StoryRoadPickup.Item, _ inbox: StoryBagInbox, _ read: StoryToolsRead) -> some View {
        Button {
            let blocked = read.blockedPickups.union(inbox.picked)
            if let found = inbox.road.tap(item.id, source: read.roadSource, excluding: blocked) {
                inbox.picked.insert(found.id)
                toast = found
                AccessibilityNotification.Announcement(found.name).post()
            }
        } label: {
            Label(item.name, systemImage: "bag.badge.plus").font(.body).frame(minHeight: 44)
        }
        .buttonStyle(.bordered)
    }

    private func update() {
        guard let read, !read.isCarol else { gains = StoryItemGains(); return }
        let inbox = StoryBagInbox.open(read)
        if reading {
            for line in lines where read.roster.contains(where: { $0.id == line.castId }) && !inbox.journal.conversations.contains(where: { $0.id == line.id }) {
                inbox.journal.receive(line, readOnly: false, carol: read.isCarol)
            }
        }
        gains.takeConfirmed(read, marked: marked, visible: reading ? reached : [], restored: inbox.picked)
        inbox.picked.formUnion(gains.picked)
        let blocked = read.blockedPickups.union(inbox.picked)
        guard roadStore != nil, reading else { return }
        inbox.road.walk.advance(stop: read.current?.id, meters: read.roadMeters)
        let source = inbox.road.walk.available ? read.roadSource : nil
        inbox.road.dig(source, excluding: blocked)
    }
}
