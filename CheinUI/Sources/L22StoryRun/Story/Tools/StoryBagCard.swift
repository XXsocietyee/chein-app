import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 背包：三个数、收藏、物品／线索／任务三页；点开一件看详情。
struct StoryBagCard: View {
    let data: StoryToolsRead, busy: StoryThing.Source?
    let onPhoto: (StoryStamp) -> Void, onAct: (StoryToolsAct) -> Void
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var space
    @State private var tab = Tab.items
    @State private var opened: StoryThing.Source?
    /// 按了但做不了，原因写在按钮旁边。
    @State private var refused: (at: StoryThing.Source, why: StoryBagView.Block)?

    private enum Tab: CaseIterable { case items, clues, tasks
        var name: CheinCopy { switch self { case .items: StoryToolsCopy.items; case .clues: StoryToolsCopy.clueTab; case .tasks: StoryToolsCopy.tasks } }
    }

    var body: some View {
        let bag = StoryBagView(data)
        VStack(alignment: .leading, spacing: 18) {
            if !bag.stats.isEmpty { stats(bag.stats) }
            ForEach(bag.zero, id: \.self) { kind in
                HStack(spacing: 12) {
                    StoryVitalGlyph(vital: kind).stroke(skin.ink, lineWidth: 2).frame(width: 24, height: 24).accessibilityHidden(true)
                    Text(StoryToolsCopy.zero(kind).text(lang)).font(.body.weight(.semibold)).foregroundStyle(skin.ink).frame(maxWidth: .infinity, alignment: .leading)
                    StoryToolsButton(StoryToolsCopy.recover, isPrimary: true) { onAct(.recover) }
                }
                .padding(14)
                .background(skin.fill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            StoryStampShelf(stamps: StoryStamp.all(data), all: data.stops.count)
            if let thing = thing(bag) { detail(thing) } else {
                tabs
                switch tab {
                case .items: items(bag)
                case .clues: scraps(bag)
                case .tasks: tasks(bag)
                }
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.4), value: tab)
        .animation(reduceMotion ? nil : .snappy(duration: 0.4), value: opened)
        .onChange(of: data) { refused = nil }
    }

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
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: min(3, stats.count)), spacing: 8) {
            ForEach(stats) { stat in
                let name = stat.kind.map { StoryToolsCopy.stat($0).text(lang) } ?? stat.name ?? "", tint = stat.kind.map(tint) ?? skin.accent
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        if let kind = stat.kind { StoryVitalGlyph(vital: kind).fill(tint).frame(width: 18, height: 18) }
                        Text(verbatim: stat.value).font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(skin.ink).contentTransition(.numericText())
                    }
                    if let part = stat.part {
                        Capsule().fill(skin.ink.opacity(0.14)).frame(height: 4)
                            .overlay(alignment: .leading) { GeometryReader { Capsule().fill(tint).frame(width: $0.size.width * part) } }
                    }
                    Text(verbatim: name).font(.caption).foregroundStyle(skin.inkSoft).lineLimit(2)
                }
                .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                .background(skin.fill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: name)).accessibilityValue(Text(verbatim: stat.max.map { "\(stat.value) / \($0)" } ?? stat.value))
            }
        }
        .animation(reduceMotion ? nil : .snappy, value: stats)
    }

    private func tint(_ kind: StatKind) -> Color {
        switch kind {
        case .hp: Color(StoryVitalsTint.life)
        case .sta: Color(StoryVitalsTint.sta)
        case .luck: Color(skin.base.glow.lucky[4])
        }
    }

    // MARK: 三页

    private var tabs: some View {
        HStack(spacing: 4) {
            ForEach(Tab.allCases, id: \.self) { one in
                let isOn = one == tab
                Button { tab = one } label: {  // 验收放行 S16：面板里没有必须做的一步；用、放下由主按钮突出
                    Text(one.name.text(lang)).font(.subheadline.weight(.semibold)).foregroundStyle(isOn ? skin.ground : skin.inkSoft)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background { if isOn { RoundedRectangle(cornerRadius: 13, style: .continuous).fill(skin.ink).matchedGeometryEffect(id: "tab", in: space) } }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? [.isSelected] : [])
            }
        }
        .padding(4)
        .background(skin.fill, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
    }

    @ViewBuilder private func items(_ bag: StoryBagView) -> some View {
        if bag.used == 0, bag.waiting.isEmpty { StoryToolsEmpty(symbol: "backpack", text: StoryToolsCopy.bagEmpty) } else {
            StoryToolsHead(StoryToolsCopy.items, tail: "\(bag.used) / \(bag.capacity)").accessibilityLabel(Text(StoryToolsCopy.used(bag.used, bag.capacity).text(lang)))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(Array(bag.slots.enumerated()), id: \.offset) { _, slot in cell(slot) }
            }
        }
        if !bag.waiting.isEmpty {
            StoryToolsHead(StoryToolsCopy.waiting)
            ForEach(bag.waiting) { thing in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 12) {
                        StoryThingArt(thing: thing, size: 48)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: thing.name).font(.body.weight(.semibold)).foregroundStyle(skin.ink)
                            if let effect = StoryToolsCopy.effect(thing.effect) { Text(effect.text(lang)).font(.footnote).foregroundStyle(skin.inkSoft) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        StoryToolsButton(StoryToolsCopy.take, isPrimary: true, isBusy: busy == thing.source) { act(.take(thing.source), thing) }
                    }
                    reason(thing)
                }
            }
        }
    }

    private func cell(_ slot: StoryBagView.Slot) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return Group {
            switch slot {
            case .empty: shape.strokeBorder(skin.ink.opacity(0.14), lineWidth: 1).frame(minHeight: 104).accessibilityHidden(true)
            case .thing(let thing):
                Button { opened = thing.source } label: {
                    VStack(spacing: 6) {
                        StoryThingArt(thing: thing, size: 52)
                        Text(verbatim: thing.name).font(.caption.weight(.semibold)).foregroundStyle(skin.ink).lineLimit(2).multilineTextAlignment(.center)
                    }
                    .padding(8).frame(maxWidth: .infinity, minHeight: 104)
                    .background(skin.fill, in: shape)
                    .overlay(alignment: .topTrailing) {
                        if thing.count > 1 { Text(verbatim: "×\(thing.count)").font(.caption.weight(.bold).monospacedDigit()).foregroundStyle(skin.ink).padding(8) }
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
        return VStack(spacing: 14) {
            StoryThingArt(thing: thing, size: 116)
            Text(verbatim: thing.name).font(.title2.weight(.bold)).foregroundStyle(skin.ink).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(facts.enumerated()), id: \.offset) { _, fact in
                    HStack(alignment: .firstTextBaseline) {
                        Text(fact.0.text(lang)).foregroundStyle(skin.inkSoft)
                        Spacer(minLength: 16)
                        Text(verbatim: fact.1).fontWeight(.semibold).foregroundStyle(skin.ink).multilineTextAlignment(.trailing)
                    }
                    .font(.subheadline).padding(.vertical, 10)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 16)
            .background(skin.fill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            HStack(spacing: 10) {
                if thing.canDrop { StoryToolsButton(StoryToolsCopy.drop, isBusy: busy == thing.source) { act(.drop(thing.source), thing) } }
                if thing.canUse { StoryToolsButton(StoryToolsCopy.use, isPrimary: true, isBusy: busy == thing.source) { act(.use(thing.source), thing) } }
            }
            reason(thing).multilineTextAlignment(.center)
            Button { opened = nil } label: {
                Label(StoryToolsCopy.back.text(lang), systemImage: "chevron.backward").font(.subheadline.weight(.semibold)).foregroundStyle(skin.inkSoft)
                    .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private func scraps(_ bag: StoryBagView) -> some View {
        if bag.scraps.isEmpty { StoryToolsEmpty(symbol: "magnifyingglass", text: StoryToolsCopy.noClue) } else {
            let stamps = StoryStamp.all(data)
            HStack(alignment: .top, spacing: 10) {
                ForEach(0..<2, id: \.self) { column in
                    LazyVStack(spacing: 10) {
                        ForEach(Array(bag.scraps.enumerated()).filter { $0.offset % 2 == column }, id: \.element.id) { _, scrap in
                            if scrap.photo != nil, let stamp = stamps.first(where: { $0.photo == scrap.photo }) {
                                Button { onPhoto(stamp) } label: { scrapCard(scrap) }.buttonStyle(.plain)
                            } else { scrapCard(scrap) }
                        }
                    }
                }
            }
        }
    }

    private func scrapCard(_ scrap: StoryBagView.Scrap) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if scrap.photo != nil { Color.clear.aspectRatio(4 / 3, contentMode: .fit).overlay { StoryToolsPicture(url: scrap.photo) }.clipped() }
            if let text = scrap.text { Text(verbatim: text).font(.footnote).foregroundStyle(skin.ink).multilineTextAlignment(.leading).padding(12) }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background(skin.fill).clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func tasks(_ bag: StoryBagView) -> some View {
        StoryToolsRows(bag.tasks) { task in
            switch task.state {
            case .done(let answer): StoryToolsRow(symbol: "checkmark", title: task.name, note: answer ?? StoryToolsCopy.done.text(lang))
            case .now: StoryToolsRow(mark: "\(task.number)", title: task.name, note: StoryToolsCopy.going.text(lang), isLit: true)
            case .ahead: StoryToolsRow(mark: "\(task.number)", title: task.name, note: StoryToolsCopy.ahead.text(lang))
            }
        }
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
                .background(skin.ink.opacity(0.1), in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
