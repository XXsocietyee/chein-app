import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 故事页：一章从上滑到下，一直讲；到底接着滑就是下一章。
/// 换章时主机只换 `chapter`，不要给它加 `.id`：标题要自己走到下一页。
public struct StoryPageView: View {
    private let chapter: StoryChapter, snapshot: StoryRunSnapshot
    private let onEvent: (StoryEvent) -> Void

    @State private var model = StoryPageModel()
    @State private var known: Set<String>
    @State private var placed = false
    @State private var marker = 0.0
    @ScaledMetric(relativeTo: .body) private var em = 17.0

    @Environment(\.storyPage) private var page
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.scenePhase) private var scene
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl

    private static let space = "story.page", inside = "story.content", markerID = "story.marker"

    public init(chapter: StoryChapter, snapshot: StoryRunSnapshot, onEvent: @escaping (StoryEvent) -> Void) {
        self.chapter = chapter; self.snapshot = snapshot; self.onEvent = onEvent
        _known = State(initialValue: Set(chapter.blocks.map(\.id)))
    }

    private var pending: StoryStop? { StoryPageFlow.pendingStop(chapter.blocks, in: snapshot) }
    private var auto: Bool { !voiceOver && !switchControl && !page.dragging && !page.paused && page.overlay == nil && scene == .active }

    public var body: some View {
        GeometryReader { geo in
            let safe = geo.safeAreaInsets
            let layout = StoryPageLayout(width: geo.size.width, height: geo.size.height + safe.top + safe.bottom,
                                         safeTop: safe.top, safeBottom: safe.bottom, type: em / 17)
            ZStack(alignment: .top) {
                skin.ground.ignoresSafeArea()
                scroll(layout)
                    .ignoresSafeArea(edges: .vertical)
                    .accessibilityElement(children: .contain)
                    .accessibilitySortPriority(StoryPageOrder.body.priority)
                    .accessibilityHidden(page.overlay != nil)
                StoryPageBarStub(snapshot: snapshot) { onEvent(.leave) }
                    .accessibilityElement(children: .contain)
                    .accessibilitySortPriority(StoryPageOrder.bar.priority)
                    .accessibilityHidden(page.overlay != nil)
                if let overlay = page.overlay {
                    overlay.frame(maxWidth: .infinity, maxHeight: .infinity).ignoresSafeArea()
                }
            }
        }
        .onDisappear(perform: save)
        .onChange(of: scene) { _, now in if now != .active { save() } }
    }

    // MARK: 滚动

    private func signature(_ l: StoryPageLayout) -> String {
        "\(l.width)x\(l.height)/\(l.type)/\(skin.look.rawValue)/\(skin.bodyFont ?? "")/\(lang.rawValue)"
    }

    private func scroll(_ layout: StoryPageLayout) -> some View {
        let rows = StoryPageFlow.rows(chapter.blocks), sign = signature(layout), chapterID = chapter.id
        let scope = page.scope, opened = "\(chapterID)|\(scope?.key ?? "")", space = Self.space
        return ScrollViewReader { proxy in
            ScrollView {
                content(rows, layout: layout, proxy: proxy)
                    .background(alignment: .top) { landing }
                    #if os(iOS)
                    .background { StoryHandProbe(hand: model.hand) }
                    #endif
                    .onGeometryChange(for: StoryPageMeasure.self) { geo in
                        let f = geo.frame(in: .named(space))
                        return StoryPageMeasure(offset: -f.minY, content: f.height)
                    } action: { m in
                        guard chapterID == model.chapterID else { return }
                        model.scrolled(m, rows: rows, layout: layout, signature: sign)
                        model.newlySeen(rows, layout: layout).forEach(page.onSeen)
                    }
            }
            .coordinateSpace(.named(Self.space))
            .scrollIndicators(.hidden)
            .scrollDisabled(page.dragging || page.overlay != nil)
            .mask { fade(layout) }
            .opacity(placed ? 1 : 0)
            .id(opened)
            .transition(.identity)
            .background {
                StoryPageTicker(model: model, fresh: "\(auto)|\(pending?.id ?? -1)", ask: { settle(proxy, layout) }, save: save)
            }
            .onChange(of: opened, initial: true) { old, now in
                if old != now { save() } // 先把老位置存给原来那个人、那一局
                model.open(chapter, scope: scope, layout: sign, saved: page.store.load)
                known = Set(chapter.blocks.map(\.id))
            }
            .onChange(of: chapter.blocks.map(\.id)) { _, ids in known = Set(ids) }
            .onChange(of: pending?.id) { _, id in model.setPending(id) }
            .task(id: "\(opened)|\(sign)") { await restore(proxy, rows: rows, layout: layout, sign: sign) }
        }
    }

    /// 滚动的落点：一条看不见的线，摆到哪就能滚到哪。
    private var landing: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: max(0, marker))
            Color.clear.frame(height: 1).id(Self.markerID)
            Spacer(minLength: 0)
        }
        .accessibilityHidden(true)
    }

    private func restore(_ proxy: ScrollViewProxy, rows: [StoryPageRow], layout: StoryPageLayout, sign: String) async {
        defer { if !Task.isCancelled { placed = true } }
        for _ in 0..<20 {
            guard (try? await Task.sleep(for: .milliseconds(30))) != nil else { return }
            guard let y = model.restoreTarget(rows: rows, layout: layout, signature: sign) else { continue }
            if abs(y - model.offset) > 1 {
                marker = y
                guard (try? await Task.sleep(for: .milliseconds(20))) != nil else { return }
                proxy.scrollTo(Self.markerID, anchor: .top)
                guard (try? await Task.sleep(for: .milliseconds(20))) != nil else { return }
            }
            break
        }
        model.restored()
    }

    private func save() {
        guard let scope = model.scope else { return }
        page.store.save(model.keeper.place, scope)
    }

    private func fade(_ l: StoryPageLayout) -> some View {
        LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .clear, location: l.barBottom / l.height),
                               .init(color: .black, location: l.fadeTop / l.height), .init(color: .black, location: 1 - l.fadeBottom / l.height),
                               .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)
    }

    // MARK: 接着滑

    private func settle(_ proxy: ScrollViewProxy, _ layout: StoryPageLayout) { act(model.tick(auto: auto), tapped: false, proxy, layout) }

    private func act(_ outcome: StoryPageWay.Outcome?, tapped: Bool, _ proxy: ScrollViewProxy, _ layout: StoryPageLayout) {
        switch outcome {
        case .enter:
            onEvent(.feel("chapter"))
            onEvent(.nextChapter)
        case .blocked:
            guard let stop = pending else { return }
            let words = StoryPageCopy.pending(stop.name)
            page.onNotice(words)
            AccessibilityNotification.Announcement(words.text(lang)).post()
            // 点了才带回那一站；只是滑到底，不抢读者的滚动。
            guard tapped, let block = chapter.blocks.first(where: { $0.kind == .stop(stop) }), let f = model.frame(block.id) else { return }
            marker = max(0, f.top - layout.line)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(20))
                withAnimation(reduced ? nil : .easeInOut(duration: 0.5)) { proxy.scrollTo(Self.markerID, anchor: .top) }
            }
        case nil: break
        }
    }

    // MARK: 内容

    private func content(_ rows: [StoryPageRow], layout: StoryPageLayout, proxy: ScrollViewProxy) -> some View {
        // 只有真的换了章才走；出场的起点在新一章第一次创建时就定下了。
        let carry = StoryCarry.start(from: model.chapterID == chapter.id ? nil : model.carryFrom, to: layout.lead, height: layout.height, reduced: reduced)
        let grow = reduced ? [:] : StoryPageFlow.growth(old: known, new: rows.map(\.id))
        // 刚换章时 `known` 还是上一章的，不算新长出来的。
        let fresh = model.chapterID == chapter.id ? grow : [:]
        let chapterID = chapter.id
        return VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: layout.lead)
            StoryChapterName(kicker: StoryPageCopy.kicker(number: chapter.number, theme: page.theme).text(lang), name: chapter.name)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                .accessibilitySortPriority(StoryPageOrder.title.priority)
                .modifier(StoryArrive(y: carry, opacity: 1, motion: .storyCarry))
                .padding(.bottom, 34)
            VStack(alignment: .leading, spacing: layout.paragraph) {
                ForEach(rows) { row in
                    let delay = fresh[row.id]
                    view(row, layout)
                        .modifier(StoryArrive(y: delay == nil ? 0 : 14, opacity: delay == nil ? 1 : 0, motion: .easeOut(duration: 0.52).delay(delay ?? 0)))
                        .modifier(StoryRowProbe(id: row.id, length: length(row), space: Self.inside) { model.measured($0, chapterID: chapterID, layout: layout) })
                }
            }
            .modifier(StoryArrive(y: 0, opacity: carry == 0 ? 1 : 0, motion: .easeOut(duration: StoryCarry.duration)))
            .accessibilityElement(children: .contain)
            .accessibilitySortPriority(StoryPageOrder.body.priority)
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                StoryNextRow(model: model, next: page.next, theme: page.theme, pending: pending, hasDice: snapshot.phase != nil,
                             layout: layout, cued: page.cue == StoryPageContext.nextCue) { act(model.tap(), tapped: true, proxy, layout) }
                    .modifier(StoryRowProbe(id: StoryPageModel.nextID, length: nil, space: Self.inside) { model.measured($0, chapterID: chapterID, layout: layout) })
                Color.clear.frame(height: layout.nextBottom)
            }
            .frame(minHeight: layout.tail)
            .accessibilitySortPriority(StoryPageOrder.next.priority)
        }
        .padding(.horizontal, layout.margin)
        .frame(width: layout.width)
        .coordinateSpace(.named(Self.inside))
    }

    private func length(_ row: StoryPageRow) -> Int? {
        if case .text(let text) = row.kind { text.count } else { nil }
    }

    /// 别的代理的视图到了以后，只改这一处：左边是约定的名字，右边是现在的占位。
    /// StoryTextView → StoryPageTextStub，StoryImageView → StoryPageImageStub，StoryStopMark → StoryPageStopMarkStub，
    /// 没做完的站（A2-g）→ StoryPageStopStub，StorySideRow → StoryPageSideStub，StoryBarView → StoryPageBarStub（在上面）。
    @ViewBuilder private func view(_ row: StoryPageRow, _ layout: StoryPageLayout) -> some View {
        let shown = model.revealed.contains(row.id), cued = page.cue == row.id
        switch row.kind {
        case .text(let text):
            if row.tails.isEmpty {
                StoryPageTextStub(text: text, revealed: shown, spacing: layout.lineSpacing)
            } else {
                StoryTailText(row: row, layout: layout, cue: page.cue) { id in
                    onEvent(.feel("tap"))
                    onEvent(.roll(blockID: id))
                }
            }
        case .image(let url, let alt, let aspect):
            StoryPageImageStub(url: url, alt: alt, aspect: aspect)
        case .stop(let stop):
            if case .done(let answer) = stop.state { StoryPageStopMarkStub(stop: stop, answer: answer) }
            else { StoryPageStopStub(stop: stop, cued: cued) { onEvent(.openStop(stop.id)) } }
        case .side(let side):
            StoryPageSideStub(side: side, cued: cued) { onEvent(.openSide(side.id)) }
        case .roll, .rollEntry:
            EmptyView() // `StoryPageFlow.rows` 已经把骰子并到句尾
        }
    }
}

/// 量一行在内容里的位置。滚动时不变，所以不会每一帧都来。
private struct StoryRowProbe: ViewModifier {
    let id: String, length: Int?, space: String
    let report: (StoryRowFrame) -> Void

    func body(content: Content) -> some View {
        let id = id, length = length, space = space
        content.onGeometryChange(for: StoryRowFrame.self) { geo in
            let f = geo.frame(in: .named(space))
            return StoryRowFrame(id: id, top: f.minY, height: f.height, length: length)
        } action: { report($0) }
    }
}

/// 到底以后每 60 毫秒问一次停稳没有；停下来 0.4 秒存一次位置。单独一个视图，免得整页跟着重画。
/// `fresh` 变了就重新开始问，问的永远是最新的状态。
private struct StoryPageTicker: View {
    let model: StoryPageModel, fresh: String
    let ask: () -> Void, save: () -> Void
    var body: some View {
        Color.clear
            .task(id: "\(model.waiting)|\(fresh)") {
                while model.waiting, (try? await Task.sleep(for: .milliseconds(60))) != nil { ask() }
            }
            .task(id: model.moves) {
                guard model.moves > 0, (try? await Task.sleep(for: .milliseconds(400))) != nil else { return }
                save()
            }
    }
}

// MARK: 占位（别的代理的视图到了就删）

private struct StoryPageBarStub: View {
    let snapshot: StoryRunSnapshot
    let onBack: () -> Void
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack {
            Button(action: onBack) {
                Image(systemName: "chevron.backward").font(.system(size: 17, weight: .semibold)).frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel(Text(CheinCopy(zh: "返回", en: "Back").text(lang)))
            Spacer(minLength: 0)
            if let v = snapshot.vitals {
                HStack(spacing: 12) {
                    Label("\(v.hp)", systemImage: "heart.fill")
                    Label("\(v.sta)", systemImage: "bolt.fill")
                    Label("\(v.luck)", systemImage: "leaf.fill")
                }
                .font(.system(size: 15, weight: .semibold)).monospacedDigit()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(CheinCopy(zh: "生命 \(v.hp)，体力 \(v.sta)，幸运 \(v.luck)",
                                                   en: "Health \(v.hp), stamina \(v.sta), luck \(v.luck)").text(lang)))
            }
        }
        .foregroundStyle(skin.ink)
        .padding(.horizontal, 16)
        .frame(height: 52)
    }
}

private struct StoryPageTextStub: View {
    let text: String, revealed: Bool, spacing: Double
    @Environment(\.storySkin) private var skin
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        Text(text).font(skin.body()).lineSpacing(spacing).foregroundStyle(skin.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .opacity(revealed || reduced ? 1 : 0)
            .animation(reduced ? nil : .easeOut(duration: 0.4), value: revealed)
    }
}

private struct StoryPageImageStub: View {
    let url: URL?, alt: String, aspect: Double
    @Environment(\.storySkin) private var skin

    var body: some View {
        skin.ink.opacity(0.08)
            .aspectRatio(aspect > 0 ? aspect : 4 / 3, contentMode: .fit)
            .overlay { AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { Color.clear } }
            .clipped()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(alt))
            .accessibilityAddTraits(.isImage)
    }
}

private struct StoryPageStopMarkStub: View {
    let stop: StoryStop, answer: StoryAnswer
    @Environment(\.storySkin) private var skin

    private var words: String {
        switch answer {
        case .text(let text): text
        case .said(let said): said.map(\.text).joined(separator: "\n")
        case .none, .image: stop.name
        }
    }
    var body: some View {
        Label(words, systemImage: "checkmark").font(.callout.weight(.semibold)).foregroundStyle(skin.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct StoryPageStopStub: View {
    let stop: StoryStop, cued: Bool
    let onOpen: () -> Void
    @Environment(\.storySkin) private var skin

    private var reason: String? { if case .locked(let why) = stop.state { why } else { nil } }
    private var closed: Bool { reason != nil || stop.state == .checking }

    var body: some View {
        Button(action: onOpen) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: reason == nil ? "mappin" : "lock.fill")
                VStack(alignment: .leading, spacing: 4) {
                    Text(stop.name).font(cued ? .title3.weight(.bold) : .title3)
                    if let reason { Text(reason).font(.footnote).foregroundStyle(skin.inkSoft) }
                }
                Spacer(minLength: 0)
                if stop.state == .checking { ProgressView() }
            }
            .foregroundStyle(cued ? skin.accent : skin.ink)
            .frame(minHeight: StoryPageLayout.tapMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cheinRow)
        .disabled(closed)
    }
}

private struct StoryPageSideStub: View {
    let side: StorySide, cued: Bool
    let onOpen: () -> Void
    @Environment(\.storySkin) private var skin

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(side.lines.enumerated()), id: \.offset) { _, line in Text(line).font(skin.body()) }
            Button(action: onOpen) {
                Text(side.name).font(.body.weight(cued ? .bold : .semibold)).underline(!side.done)
                    .frame(minHeight: StoryPageLayout.tapMin).contentShape(Rectangle())
            }
            .buttonStyle(.cheinRow)
            .disabled(side.done)
            if side.done, !side.gift.isEmpty { Text(side.gift).font(skin.body()) }
        }
        .foregroundStyle(skin.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: 预览

private struct StoryPagePreview: View {
    var dice = true, stopDone = false
    @State private var number = 1

    private var first: StoryChapter {
        let state: StoryStop.State = stopDone ? .done(.text("收音机")) : .open
        var blocks: [StoryBlock] = [
            StoryBlock(id: "1a", kind: .text("最后一班车走了，柜台的灯还亮着。架子上只剩一只旧收音机，标签上的字被雨水泡开了。")),
            StoryBlock(id: "1i", kind: .image(nil, alt: "柜台上的旧收音机", aspect: 4 / 3)),
            StoryBlock(id: "1s", kind: .stop(StoryStop(id: 1, name: "旧物柜台", state: state))),
            StoryBlock(id: "1b", kind: .text("你拧了一下旋钮，它自己响了起来。")),
        ]
        if dice { blocks.append(StoryBlock(id: "1d", kind: .rollEntry(label: "陪我掷一次"))) }
        return StoryChapter(id: "1", number: 1, name: "失物柜台", blocks: blocks)
    }
    private var second: StoryChapter {
        let side = StorySide(id: "x", name: "看看背面写了什么", lines: ["背面的字是用铅笔写的。"])
        var blocks: [StoryBlock] = [StoryBlock(id: "2a", kind: .text("收音机里夹着一张明信片，地址只写了一半。"))]
        if dice { blocks.append(StoryBlock(id: "2d", kind: .roll(DieResult(shown: 18, need: 16, ok: true, lucky: false)))) }
        blocks.append(StoryBlock(id: "2x", kind: .side(side)))
        return StoryChapter(id: "2", number: 2, name: "没寄出的明信片", blocks: blocks)
    }

    var body: some View {
        StoryPageView(chapter: number == 1 ? first : second, snapshot: StoryRunSnapshot(vitals: dice ? RunStats(hp: 3, sta: 8, luck: 2) : nil)) { event in
            if event == .nextChapter { number = 2 }
        }
        .storyPage(StoryPageContext(next: number == 1 ? .chapter(number: 2, name: "没寄出的明信片") : .ending, theme: "最后一件失物",
                                    cue: stopDone ? "1d" : "1s"))
    }
}

#Preview("站没做完，进不去") { StoryPagePreview() }
#Preview("能接着滑") { StoryPagePreview(stopDone: true) }
#Preview("没有掷骰") { StoryPagePreview(dice: false, stopDone: true) }
#Preview("最大字号") { StoryPagePreview(stopDone: true).environment(\.dynamicTypeSize, .accessibility5) }
#Preview("English") { StoryPagePreview(stopDone: true).environment(\.cheinLang, .en) }
