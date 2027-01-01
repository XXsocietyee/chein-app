import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 背包：三个数、收藏、物品／线索／任务三页；点开一件看详情。
struct StoryBagCard: View {
    let data: StoryToolsRead, busy: StoryThing.Source?
    /// 点三个数，看「我的状态」。
    var onStatus: () -> Void = {}
    let onAct: (StoryToolsAct) -> Void
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    @Environment(\.dynamicTypeSize) private var size
    @State private var tab = Tab.items
    @State private var opened: StoryThing.Source?
    /// 按了但做不了，原因写在按钮旁边。
    @State private var refused: (at: StoryThing.Source, why: StoryBagView.Block)?

    private enum Tab: CaseIterable { case items, clues, tasks, cast
        var name: CheinCopy { switch self { case .items: StoryToolsCopy.items; case .clues: StoryToolsCopy.clueTab; case .tasks: StoryToolsCopy.tasks; case .cast: CheinCopy(zh: "角色", en: "Cast") } }
    }

    var body: some View {
        let bag = StoryBagView(data)
        VStack(alignment: .leading, spacing: 14) {
            if !bag.stats.isEmpty {
                // 主题自己的数没有「我的状态」那一页，不能点。
                if data.offers(.status) {
                    Button(action: onStatus) { stats(bag.stats) }  // 验收放行 S16：附带看一眼，面板里没有必须做的一步
                        .buttonStyle(.plain).accessibilityHint(Text(StoryToolsCopy.status.text(lang)))
                } else { stats(bag.stats) }
            }
            ForEach(bag.zero, id: \.self) { kind in
                HStack(spacing: 12) {
                    StoryVitalGlyph(vital: kind).stroke(skin.ink, lineWidth: 2).frame(width: 24, height: 24).accessibilityHidden(true)
                    Text(StoryToolsCopy.zero(kind).text(lang)).font(.body.weight(.semibold)).foregroundStyle(skin.ink).frame(maxWidth: .infinity, alignment: .leading)
                    StoryToolsButton(StoryToolsCopy.recover, isPrimary: true) { onAct(.recover) }
                }
                .padding(14)
                .background(Color(StoryToolsFace.panel), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            if !data.isCarol && !data.offers(.settings) { StoryAudioSwitch().foregroundStyle(skin.ink) }
            StoryStampShelf(stamps: StoryStamp.all(data), all: data.stops.count)
            VStack(alignment: .leading, spacing: 14) {
                tabs
                Group {
                    if let thing = thing(bag) { detail(thing) } else {
                        switch tab {
                        case .items:
                            items(bag)
                            ForEach(StoryBagInbox.open(data).finds.filter { !data.blockedPickups.contains($0.id) }, id: \.id) { item in
                                Label(item.name, systemImage: "bag").font(.body)
                            }
                        case .clues: scraps(bag)
                        case .tasks: tasks(bag)
                        case .cast: StoryBagRoster(read: data)
                        }
                    }
                }
                .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut, value: tab)
        .animation(reduceMotion ? nil : .easeInOut, value: opened)
        .onChange(of: data) {
            refused = nil
            if data.roster.isEmpty && tab == .cast { pick(.items) }
        }
        .sensoryFeedback(.selection, trigger: tab)
    }

    private func close() { opened = nil }

    private var quiet: Color { Color(skin.base.mute) }

    /// 用掉、丢掉以后它就不在了，自己回到格子那一页。
    private func thing(_ bag: StoryBagView) -> StoryThing? {
        guard let opened else { return nil }
        return bag.slots.compactMap { if case .thing(let t) = $0 { t } else { nil } }.first { $0.source == opened }
    }

    private func act(_ what: StoryToolsAct, _ thing: StoryThing) {
        if let why = StoryBagView.block(what, in: data) {
            refused = (thing.source, why)
            AccessibilityNotification.Announcement(StoryToolsCopy.block(why).text(lang)).post()
        } else { refused = nil; onAct(what) }
    }

    // MARK: 三个数

    private func stats(_ stats: [StoryBagView.Stat]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: size.isAccessibilitySize ? 1 : min(3, stats.count)), spacing: 8) {
            ForEach(stats) { stat in
                let name = stat.kind.map { StoryToolsCopy.stat($0).text(lang) } ?? stat.name ?? "", tint = stat.kind.map(tint) ?? skin.accent
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        if let kind = stat.kind { StoryVitalGlyph(vital: kind).fill(tint).frame(width: 17, height: 17) }
                        Text(verbatim: stat.value).font(StorySkin.ui(19 * unit, .bold).monospacedDigit()).foregroundStyle(skin.ink).contentTransition(.opacity)
                    }
                    Text(verbatim: name).font(StorySkin.ui(12 * unit, .medium)).foregroundStyle(quiet).lineLimit(2)
                }
                .padding(.top, 9).padding(.horizontal, 12).padding(.bottom, 12)
                .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
                .overlay(alignment: .bottom) {
                    if let part = stat.part {
                        Capsule().fill(Color(StoryToolsFace.track)).frame(height: 2)
                            .overlay(alignment: .leading) { GeometryReader { Capsule().fill(skin.ink).frame(width: $0.size.width * part) } }
                            .padding(.horizontal, 12).padding(.bottom, 5)
                    }
                }
                .background(Color(StoryToolsFace.panel), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .contentShape(Rectangle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: name)).accessibilityValue(Text(verbatim: stat.max.map { "\(stat.value) / \($0)" } ?? stat.value))
            }
        }
        .animation(reduceMotion ? nil : .easeInOut, value: stats)
    }

    private func tint(_ kind: StatKind) -> Color { Color(StoryToolsFace.tint(kind)) }

    // MARK: 三页

    private var tabs: some View {
        let tabs = Tab.allCases.filter { $0 != .cast || !data.roster.isEmpty }
        let unread = !data.roster.isEmpty && StoryBagInbox.open(data).journal.badge > 0
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: size.isAccessibilitySize ? 1 : tabs.count)) {
            ForEach(tabs, id: \.self) { one in
                let isOn = one == tab
                Button { pick(one) } label: {  // 验收放行 S16：面板里没有必须做的一步；用、放下由主按钮突出
                    Text(one.name.text(lang)).font(StorySkin.ui(14.5 * unit, .semibold)).foregroundStyle(isOn ? Color(StoryToolsFace(skin.base).tabInk) : quiet)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background { if isOn { RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(StoryToolsFace(skin.base).tab)).padding(.vertical, 4) } }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .overlay(alignment: .topTrailing) { if one == .cast && unread { StoryBagDot() } }
                .accessibilityValue(Text(verbatim: one == .cast && unread ? (lang == .en ? "Unread" : "有未读对话") : ""))
                .accessibilityAddTraits(isOn ? [.isSelected] : [])
            }
        }
        .padding(.horizontal, 4)
        .background(Color(StoryToolsFace.tabs), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    /// 看着一件东西时点哪一页都回到那一页。
    private func pick(_ one: Tab) {
        tab = one; opened = nil
    }

    private func items(_ bag: StoryBagView) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if bag.capacity > 0 {
                HStack(spacing: 4) {
                    Text(StoryToolsCopy.used(bag.used, bag.capacity).text(lang)).font(StorySkin.ui(13 * unit, .medium)).foregroundStyle(quiet)
                    Spacer(minLength: 8)
                    ForEach(0..<StoryToolsFace.pips(bag.capacity), id: \.self) { i in
                        Capsule().fill(i < bag.used ? pip : Color(StoryToolsFace.pip)).frame(width: 14, height: 6)
                    }
                    .accessibilityHidden(true)
                }
                .padding(.bottom, 10)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: size.isAccessibilitySize ? 1 : 3), spacing: 10) {
                    ForEach(Array(bag.slots.enumerated()), id: \.offset) { _, slot in cell(slot) }
                }
                .padding(.bottom, 8)
            }
            if !bag.slots.contains(where: { $0 != .empty }), bag.waiting.isEmpty { empty(StoryToolsCopy.bagEmpty) }
            if !bag.waiting.isEmpty {
                Text(StoryToolsCopy.waiting.text(lang)).font(StorySkin.ui(12 * unit, .semibold)).tracking(lang == .en ? 0 : 1.92 * unit).foregroundStyle(quiet)
                    .padding(.vertical, 8).accessibilityAddTraits(.isHeader)
                ForEach(bag.waiting) { thing in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 12) {
                            StoryThingArt(thing: thing, size: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: thing.name).font(StorySkin.ui(14.5 * unit, .semibold)).foregroundStyle(skin.ink)
                                if let effect = StoryToolsCopy.effect(thing.effect) { Text(effect.text(lang)).font(StorySkin.ui(12.5 * unit, .medium)).foregroundStyle(quiet) }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            if case .other = thing.source { EmptyView() }
                            else { StoryToolsButton(StoryToolsCopy.take, isBusy: busy == thing.source) { act(.take(thing.source), thing) } }
                        }
                        reason(thing)
                    }
                    .padding(.vertical, 8)
                }
            }
        }
    }

    /// 星尘的强调色在弹层里是白的，用字色。
    private var pip: Color { skin.look == .stardust ? skin.ink : skin.accent }

    /// 空着的时候：格子照样在，下面一句话。
    private func empty(_ copy: CheinCopy) -> some View {
        Text(copy.text(lang)).font(StorySkin.ui(16 * unit, .bold)).foregroundStyle(skin.ink).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity).padding(.top, 18).padding(.bottom, 8).padding(.horizontal, 8)
    }

    private func cell(_ slot: StoryBagView.Slot) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous), line = Color(StoryToolsFace.slotLine)
        return Group {
            switch slot {
            case .empty:
                Color(StoryToolsFace.slot).aspectRatio(1, contentMode: .fit).clipShape(shape)
                    .overlay { shape.strokeBorder(line, lineWidth: 1) }.accessibilityHidden(true)
            case .thing(let thing):
                Button { opened = thing.source } label: {  // 验收放行 S11：三列方格，最窄的手机上一格约 98
                    // 平常是正方形；字号很大时跟着字长高。
                    ZStack {
                        Color.clear.aspectRatio(1, contentMode: .fit)
                        VStack(spacing: 6) {
                            StoryThingArt(thing: thing, size: 58)
                            Text(verbatim: thing.name).font(.body.weight(.semibold)).foregroundStyle(skin.ink).multilineTextAlignment(.center)
                        }
                        .padding(6)
                    }
                    .frame(maxWidth: .infinity)
                    .background(Color(StoryToolsFace.filled), in: shape)
                    .overlay { shape.strokeBorder(line, lineWidth: 1) }
                    .overlay(alignment: .topTrailing) {
                        if thing.count > 1 { Text(verbatim: "×\(thing.count)").font(StorySkin.ui(12 * unit, .bold).monospacedDigit()).foregroundStyle(skin.ink).padding(8) }
                    }
                    .contentShape(shape)
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder private func reason(_ thing: StoryThing) -> some View {
        if let refused, refused.at == thing.source {
            Text(StoryToolsCopy.block(refused.why).text(lang)).font(.footnote.weight(.semibold)).foregroundStyle(skin.ink)
                .frame(maxWidth: .infinity, alignment: .trailing).transition(.opacity)
        }
    }

    private func detail(_ thing: StoryThing) -> some View {
        let facts: [(CheinCopy, String)] = [StoryToolsCopy.effect(thing.effect).map { (StoryToolsCopy.effect, $0.text(lang)) }, (StoryToolsCopy.slots, "\(thing.slots)"),
                                            thing.from.map { (StoryToolsCopy.from, $0) }].compactMap { $0 }
        return VStack(spacing: 0) {
            StoryThingArt(thing: thing, size: 72).padding(.top, 6)
            Text(verbatim: thing.name).font(StorySkin.ui(19 * unit, .bold)).foregroundStyle(skin.ink).multilineTextAlignment(.center)
                .padding(.top, 12).accessibilityAddTraits(.isHeader)
            // 平常三格一排，字号大了排不下就竖着放。
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 8) { ForEach(Array(facts.enumerated()), id: \.offset) { _, fact in self.fact(fact.0, fact.1) } }
                VStack(spacing: 8) { ForEach(Array(facts.enumerated()), id: \.offset) { _, fact in self.fact(fact.0, fact.1) } }
            }
            .padding(.top, 16)
            HStack(spacing: 10) {
                if thing.canDrop { StoryToolsButton(StoryToolsCopy.drop, isWide: true, isBusy: busy == thing.source) { act(.drop(thing.source), thing) } }
                // 纪念品不能用，这里就是「收着」，回到格子那一页。
                if thing.canUse { StoryToolsButton(StoryToolsCopy.use, isPrimary: true, isWide: true, isBusy: busy == thing.source) { act(.use(thing.source), thing) } }
                else { StoryToolsButton(StoryToolsCopy.keep, isPrimary: true, isWide: true) { close() } }
            }
            .padding(.top, 30)
            reason(thing).multilineTextAlignment(.center).padding(.top, 8)
            Button { close() } label: {
                Text(StoryToolsCopy.back.text(lang)).font(StorySkin.ui(14 * unit, .semibold)).underline().foregroundStyle(quiet)
                    .frame(minWidth: 56, minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 8)
        }
        .frame(maxWidth: .infinity)
    }

    private func fact(_ name: CheinCopy, _ value: String) -> some View {
        VStack(spacing: 0) {
            Text(name.text(lang)).font(StorySkin.ui(12 * unit, .medium)).foregroundStyle(quiet).frame(minHeight: 16.8 * unit)
            Text(verbatim: value).font(StorySkin.ui(13.5 * unit, .bold)).foregroundStyle(skin.ink).multilineTextAlignment(.center).frame(minHeight: 18.9 * unit)
        }
        .padding(.vertical, 9).padding(.horizontal, 6)
        .frame(minWidth: 88 * unit, maxWidth: .infinity)
        .background(Color(StoryToolsFace.panel), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func scraps(_ bag: StoryBagView) -> some View {
        if bag.scraps.isEmpty { empty(StoryToolsCopy.noClue) } else {
            let photos = bag.scraps.compactMap { scrap in scrap.photo.map { ($0, scrap.text ?? "") } }
            if let album = StoryAlbum(photos: photos) { StoryAlbumView(album) }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 138 * unit), spacing: 10)], spacing: 10) {
                ForEach(bag.scraps.filter { $0.photo == nil }) { scrap in scrapCard(scrap) }
            }
        }
    }

    private func scrapCard(_ scrap: StoryBagView.Scrap) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let text = scrap.text { Text(verbatim: text).font(StorySkin.ui(13 * unit, .medium)).lineSpacing(3.4 * unit).foregroundStyle(skin.ink).multilineTextAlignment(.leading).padding(.vertical, 9).padding(.horizontal, 11) }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background(Color(StoryToolsFace.panel)).clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func tasks(_ bag: StoryBagView) -> some View {
        VStack(spacing: 0) {
            ForEach(bag.displayedTasks) { task in
                switch task.state {
                case .done(let answer): row(task, note: [StoryToolsCopy.done.text(lang), answer].compactMap { $0 }.joined(separator: " · "), fill: Color(StoryToolsFace.done), mark: Color(StoryToolsFace.doneInk), isDone: true)
                case .now: row(task, note: StoryToolsCopy.going.text(lang), fill: pip, mark: skin.ground)
                case .ahead: row(task, note: task.side ? (lang == .en ? "Side task" : "支线") : StoryToolsCopy.ahead.text(lang), fill: Color(StoryToolsFace.task), mark: skin.ink)
                }
            }
        }
    }

    private func row(_ task: StoryBagView.Task, note: String, fill: Color, mark: Color, isDone: Bool = false) -> some View {
        HStack(spacing: 12) {
            Group { if isDone { Image(systemName: "checkmark") } else { Text(verbatim: task.side ? "+" : "\(task.number)") } }
                .font(StorySkin.ui(12 * unit, .bold)).foregroundStyle(mark)
                .frame(width: 26 * unit, height: 26 * unit).background(fill, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: task.name).font(StorySkin.ui(14.5 * unit, .semibold)).foregroundStyle(skin.ink)
                Text(verbatim: note).font(StorySkin.ui(12.5 * unit, .medium)).foregroundStyle(quiet)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 9).frame(minHeight: 60)
        .accessibilityElement(children: .combine)
    }
}

/// 一件东西的图。没有图、还没下来，写名字的第一个字。
struct StoryThingArt: View {
    let thing: StoryThing, size: CGFloat
    @Environment(\.storySkin) private var skin
    var body: some View {
        StoryThingPicture(url: thing.picture) {
            Text(verbatim: String(thing.name.prefix(1))).font(.system(size: size * 0.42, weight: .bold)).foregroundStyle(skin.ink)  // 验收放行 S10：没有图时画在道具格里的字，跟格子一起大小
                .frame(width: size, height: size)
                .background(skin.ink.opacity(0.1), in: RoundedRectangle(cornerRadius: size * 14 / 44, style: .continuous))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
