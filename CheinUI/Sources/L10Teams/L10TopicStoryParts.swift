import SwiftUI
import CheinDesign
import CheinRoute

/// Prototype `.rise` stagger (proto.js `stagger`): cards in a pane rise 14 pt with a slight scale, 40 ms apart.
struct L10TopicStoryRise: ViewModifier {
    var index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown || reduceMotion ? 1 : 0.985)
            .offset(y: shown || reduceMotion ? 0 : CheinRadius.s + CheinRadius.xs / 4)
            .onAppear {
                guard shown == false else { return }
                let step = min(max(index, 0), 9)
                Task { @MainActor in
                    if step > 0 {
                        try? await Task.sleep(nanoseconds: UInt64(step) * 40_000_000)
                    }
                    withAnimation(reduceMotion ? CheinMotion.glass : CheinMotion.pop) { shown = true }
                }
            }
    }
}

extension View {
    func l10TopicStoryRise(_ index: Int) -> some View {
        modifier(L10TopicStoryRise(index: index))
    }
}

/// zz-ix long-press: press-in feedback while held (`.lp-press`), menu after 480 ms, cancels past 8 pt of travel.
struct L10TopicStoryHold: ViewModifier {
    var enabled: Bool
    var onPressing: (Bool) -> Void
    var onHold: () -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content.onLongPressGesture(
                minimumDuration: 0.48,
                maximumDistance: CheinRadius.xs,
                perform: onHold,
                onPressingChanged: onPressing
            )
        } else {
            content
        }
    }
}

/// The lifted clone in the context menu: springs past 1.02 (≈1.035) and settles, with a soft drop shadow.
struct L10TopicStoryLift: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lifted = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(lifted && !reduceMotion ? 1.02 : 1)
            .shadow(color: CheinPaper.ground.opacity(lifted ? 0.6 : 0), radius: CheinRadius.card, y: CheinRadius.s)
            .onAppear {
                withAnimation(CheinMotion.pop) { lifted = true }
            }
    }
}

/// Default zz-ix menu for a `.pcard`: 分享 / 收藏 / 复制链接 / 预览 / 不感兴趣, label left, icon right.
struct L10TopicStoryMenuItem: Identifiable {
    let key: String
    let title: CheinCopy
    let system: String
    let outcome: CheinCopy?

    var id: String { key }

    static let all: [L10TopicStoryMenuItem] = [
        L10TopicStoryMenuItem(key: "share", title: CheinCopy(zh: "分享", en: "Share"), system: "square.and.arrow.up", outcome: nil),
        L10TopicStoryMenuItem(
            key: "save",
            title: CheinCopy(zh: "收藏", en: "Save"),
            system: "star",
            outcome: CheinCopy(zh: "已收藏，可在 我的 → 收藏 查看", en: "Saved. Find it under Me → Saved")
        ),
        L10TopicStoryMenuItem(
            key: "link",
            title: CheinCopy(zh: "复制链接", en: "Copy link"),
            system: "doc.on.doc",
            outcome: CheinCopy(zh: "已复制链接", en: "Link copied")
        ),
        L10TopicStoryMenuItem(key: "preview", title: CheinCopy(zh: "预览", en: "Preview"), system: "eye", outcome: nil),
        L10TopicStoryMenuItem(
            key: "mute",
            title: CheinCopy(zh: "不感兴趣", en: "Not interested"),
            system: "xmark",
            outcome: CheinCopy(zh: "将减少类似内容", en: "You'll see less like this")
        )
    ]

    /// The rows on screen. 收藏, 复制链接 and 不感兴趣 only show their toast (nothing is saved, copied or sent), so
    /// Release and live sessions keep 分享 and 预览; previews keep the approved menu.
    static var shown: [L10TopicStoryMenuItem] { shown(samplesAllowed: CheinData.samplesAllowed) }

    static func shown(samplesAllowed: Bool) -> [L10TopicStoryMenuItem] {
        samplesAllowed ? all : all.filter { $0.outcome == nil }
    }
}

/// `B.inlineErr({ net: true })`: the orange network variant with the wifi-off glyph and a mini retry.
struct L10TopicStoryNetError: View {
    let title: CheinCopy
    var detail: CheinCopy?
    var action: CheinCopy?
    var onAction: () -> Void = {}

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        HStack(alignment: .top, spacing: CheinRadius.xs + CheinRadius.xs / 4) {
            Image(systemName: "wifi.slash")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.warning)
                .padding(.top, CheinRadius.xs / 4)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                L10Text(copy: title, style: .subhead, weight: .semibold, color: CheinColor.warning)
                if let detail {
                    L10Text(copy: detail, style: .footnote, color: CheinPaper.ink2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let action {
                Button {
                    taps += 1
                    onAction()
                } label: {
                    Text(action.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(L10Press())
                .cheinHaptic(.light, trigger: taps)
            }
        }
        .padding(.horizontal, CheinRadius.s + CheinRadius.xs / 4)
        .padding(.vertical, CheinRadius.s)
        .background(CheinColor.warning.opacity(0.12), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
    }
}

// MARK: - Live 剧情与玩法 (opened only from the 项目 console, for the club's owner and leaders)

/// A stop's address in the system map: its point under its name, else a search for the address.
enum L10StoryMap {
    static func url(_ stop: L10StoryStop) -> URL? {
        guard let address: String = stop.address.flatMap(CheinMapApp.usable) else { return nil }
        let point: CheinMapPoint? = CheinMapPoint(latitude: stop.latitude, longitude: stop.longitude)
        return CheinMapApp.apple.url(name: stop.name ?? "", address: address, point: point)
    }

    static func chapterTitle(_ chapter: L10StoryChapter, index: Int) -> CheinCopy {
        let number: Int = index + 1
        guard let name: String = chapter.name else { return CheinCopy(zh: "第 \(number) 章", en: "Chapter \(number)") }
        return CheinCopy(zh: name, en: name)
    }
}

/// The theme's story read chapter by chapter. Answers only for a host the server grants them to.
struct L10ThemeStoryLiveView: View {
    let clubID: Int
    let topicID: Int
    let data: any L10ThemeConsoleData
    @StateObject private var model = L10PartModel<L10ThemeStory>()
    @State private var attempt = 0
    @State private var chapter = 0
    @State private var answer: L10AnswerTarget?
    @State private var mapFailed = false
    @State private var taps = 0
    @Environment(\.cheinLang) private var lang
    @Environment(\.openURL) private var openURL

    private var key: L10PartKey? {
        data.themeConsoleAccount.map { (account: String) -> L10PartKey in
            L10PartKey(account: account, clubID: clubID, topicID: topicID, scope: "story", attempt: attempt)
        }
    }

    var body: some View {
        L10Scaffold(title: CheinCopy(zh: "剧情与玩法", en: "Story and gameplay")) {
            VStack(alignment: .leading, spacing: 0) {
                L10Text(copy: CheinCopy(zh: "剧情与玩法", en: "Story and gameplay"), style: .largeTitle, weight: .bold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityAddTraits(.isHeader)
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .refreshable { await read() }
        .task(id: key) { await read() }
        .onDisappear {
            model.leave()
            answer = nil
        }
        .cheinHaptic(.light, trigger: taps)
        .sheet(item: $answer) { (target: L10AnswerTarget) in
            L10NodeAnswerSheet(target: target, clubID: clubID, topicID: topicID, data: data)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .alert(Text(CheinCopy(zh: "无法打开地图", en: "Couldn’t open Maps").text(lang)), isPresented: $mapFailed) {
            Button(CheinCopy(zh: "好", en: "OK").text(lang), role: .cancel) {}
        }
    }

    private func read() async {
        guard let current: L10PartKey = key else { return }
        await model.run(current, account: { data.themeConsoleAccount }) {
            await data.themeStory(clubID: current.clubID, topicID: current.topicID)
        }
    }

    @ViewBuilder private var content: some View {
        if key == nil {
            L10Status(title: CheinCopy(zh: "请先登录", en: "Sign in first"), systemImage: "person.crop.circle")
        } else {
            switch model.load {
            case nil:
                L10Skeleton(rows: 4)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
            case .unavailable?:
                L10Status(title: CheinCopy(zh: "暂不可用", en: "Not available"), systemImage: "book")
            case .refused(let message)?:
                L10Status(title: CheinCopy(zh: "无权查看剧情", en: "You can’t view this story"),
                          detail: L10ConsoleRules.refusal(message, zh: "请联系主理人开通权限", en: "Ask the club owner for access"),
                          systemImage: "lock.fill")
            case .failed(let offline)?:
                L10Status(title: offline ? CheinCopy(zh: "网络未连接", en: "No connection") : CheinCopy(zh: "加载失败", en: "Couldn’t load"),
                          detail: CheinCopy(zh: "请稍后重试", en: "Try again later"),
                          systemImage: "exclamationmark.triangle.fill",
                          primary: CheinCopy(zh: "重试", en: "Retry"),
                          onPrimary: { attempt &+= 1 })
            case .loaded(let story)?:
                if model.refreshFailed {
                    L10InlineError(title: CheinCopy(zh: "刷新失败，请重试", en: "Couldn’t refresh"),
                               action: CheinCopy(zh: "重试", en: "Retry"), onAction: { attempt &+= 1 })
                }
                if story.chapters.isEmpty {
                    L10Status(title: CheinCopy(zh: "暂无章节", en: "No chapters yet"), systemImage: "book")
                } else {
                    loaded(story)
                }
            }
        }
    }

    @ViewBuilder private func loaded(_ story: L10ThemeStory) -> some View {
        let index: Int = min(max(chapter, 0), story.chapters.count - 1)
        let current: L10StoryChapter = story.chapters[index]
        if story.chapters.count > 1 {
            Picker(selection: $chapter) {
                ForEach(Array(story.chapters.enumerated()), id: \.element.id) { (offset: Int, item: L10StoryChapter) in
                    Text(L10StoryMap.chapterTitle(item, index: offset).text(lang)).tag(offset)
                }
            } label: {
                Text(CheinCopy(zh: "章节", en: "Chapter").text(lang))
            }
            .pickerStyle(.menu)
            .tint(CheinPaper.ink)
            .onChange(of: chapter) { _, _ in taps &+= 1 }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        }
        L10SectionTitle(title: L10StoryMap.chapterTitle(current, index: index), compact: true)
            .accessibilityAddTraits(.isHeader)
        if let detail: String = current.detail {
            L10Text(copy: CheinCopy(zh: detail, en: detail), style: .subhead, color: CheinPaper.ink2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.s)
        }
        if current.stops.isEmpty {
            L10Foot(copy: CheinCopy(zh: "这一章还没有站点", en: "No stops in this chapter yet"))
        } else {
            L10Card {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(current.stops) { (stop: L10StoryStop) in
                        stopRow(stop)
                        if stop.id != current.stops.last?.id {
                            Divider().overlay(CheinPaper.ink3.opacity(0.3)).padding(.leading, CheinSpace.side)
                        }
                    }
                }
            }
        }
        if !current.plays.isEmpty {
            L10SectionTitle(title: CheinCopy(zh: "玩法", en: "Plays"), compact: true)
            L10Card {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(current.plays) { (play: L10StoryPlay) in
                        playRow(play, story: story)
                        if play.id != current.plays.last?.id {
                            Divider().overlay(CheinPaper.ink3.opacity(0.3)).padding(.leading, CheinSpace.side)
                        }
                    }
                }
            }
        }
    }

    private func stopRow(_ stop: L10StoryStop) -> some View {
        let name: String = stop.name ?? ""
        let title: CheinCopy = name.isEmpty ? CheinCopy(zh: "站点 \(stop.seq)", en: "Stop \(stop.seq)") : CheinCopy(zh: "\(stop.seq). " + name, en: "\(stop.seq). " + name)
        let map: URL? = L10StoryMap.url(stop)
        return VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            if let walk: Int = stop.walkMinutes, walk > 0 {
                L10Text(copy: CheinCopy(zh: "步行约 \(walk) 分钟", en: "About " + cheinCount(walk, "minute", "minutes") + " on foot"),
                        style: .caption, color: CheinPaper.ink3)
            }
            L10Text(copy: title, style: .body, weight: .semibold)
            if let hours: String = stop.hours {
                L10Text(copy: CheinCopy(zh: hours, en: hours), style: .footnote, color: CheinPaper.ink2)
            }
            if let address: String = stop.address, let map {
                Button {
                    taps &+= 1
                    openURL(map) { (accepted: Bool) in
                        if !accepted { mapFailed = true }
                    }
                } label: {
                    HStack(spacing: CheinRadius.xs) {
                        Image(systemName: "mappin")
                            .font(.chein(.caption))
                            .accessibilityHidden(true)
                        L10Text(copy: CheinCopy(zh: address, en: address), style: .footnote, color: CheinPaper.ink2)
                            .multilineTextAlignment(.leading)
                    }
                    .foregroundStyle(CheinPaper.ink2)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L10Press())
                .accessibilityLabel(Text(CheinCopy(zh: "在地图中查看 " + address, en: "Open in Maps: " + address).text(lang)))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
    }

    private func playRow(_ play: L10StoryPlay, story: L10ThemeStory) -> some View {
        let name: String = play.title ?? play.stopName ?? ""
        let title: CheinCopy = name.isEmpty ? CheinCopy(zh: "玩法", en: "Play") : CheinCopy(zh: name, en: name)
        let node: Int? = L10ConsoleRules.answerNode(play, story: story)
        return HStack(alignment: .center, spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L10Text(copy: title, style: .body, weight: .semibold)
                if let stop: String = play.stopName, stop != name {
                    L10Text(copy: CheinCopy(zh: stop, en: stop), style: .footnote, color: CheinPaper.ink2)
                }
                if let method: String = play.method {
                    L10Text(copy: CheinCopy(zh: method, en: method), style: .caption, color: CheinPaper.ink3)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if let node {
                Button {
                    taps &+= 1
                    answer = L10AnswerTarget(nodeID: node, title: name)
                } label: {
                    Text(CheinCopy(zh: "答案", en: "Answer").text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(L10Press())
                .accessibilityLabel(Text(CheinCopy(zh: "查看答案 " + name, en: "Show answer: " + name).text(lang)))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
    }
}

struct L10AnswerTarget: Identifiable, Hashable {
    let nodeID: Int
    let title: String

    var id: Int { nodeID }
}

/// One node's answer in a system sheet, read when it opens.
struct L10NodeAnswerSheet: View {
    let target: L10AnswerTarget
    let clubID: Int
    let topicID: Int
    let data: any L10ThemeConsoleData
    @StateObject private var model = L10PartModel<L10NodeAnswer>()
    @State private var attempt = 0
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss

    private var key: L10PartKey? {
        data.themeConsoleAccount.map { (account: String) -> L10PartKey in
            L10PartKey(account: account, clubID: clubID, topicID: topicID, scope: "answer|\(target.nodeID)", attempt: attempt)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    if !target.title.isEmpty {
                        L10Text(copy: CheinCopy(zh: target.title, en: target.title), style: .subhead, color: CheinPaper.ink2)
                            .padding(.horizontal, CheinSpace.side)
                    }
                    content
                }
                .padding(.vertical, CheinSpace.side)
            }
            .navigationTitle(CheinCopy(zh: "答案", en: "Answer").text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .cheinSheetClose(CheinCopy(zh: "关闭", en: "Close").text(lang)) { dismiss() }
        }
        .task(id: key) {
            guard let current: L10PartKey = key else { return }
            await model.run(current, account: { data.themeConsoleAccount }) {
                await data.themeNodeAnswer(clubID: current.clubID, topicID: current.topicID, nodeID: target.nodeID)
            }
        }
        .onDisappear { model.leave() }
    }

    @ViewBuilder private var content: some View {
        switch model.load {
        case nil:
            L10Skeleton(rows: 2)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
        case .unavailable?:
            L10Status(title: CheinCopy(zh: "暂不可用", en: "Not available"), systemImage: "lock.fill")
        case .refused(let message)?:
            L10Status(title: CheinCopy(zh: "无权查看答案", en: "You can’t view this answer"),
                      detail: L10ConsoleRules.refusal(message, zh: "仅主理人可查看", en: "Only hosts can view answers"),
                      systemImage: "lock.fill")
        case .failed(let offline)?:
            L10Status(title: offline ? CheinCopy(zh: "网络未连接", en: "No connection") : CheinCopy(zh: "加载失败", en: "Couldn’t load"),
                      systemImage: "exclamationmark.triangle.fill",
                      primary: CheinCopy(zh: "重试", en: "Retry"),
                      onPrimary: { attempt &+= 1 })
        case .loaded(let found)?:
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                if let question: String = found.question {
                    part(CheinCopy(zh: "题目", en: "Question"), text: question, strong: false)
                }
                part(CheinCopy(zh: "答案", en: "Answer"), text: found.answer ?? CheinCopy(zh: "未设置答案", en: "No answer set").text(lang), strong: true)
                if !found.hints.isEmpty {
                    let lines: [String] = found.hints.enumerated().map { (pair: (offset: Int, element: String)) -> String in
                        "\(pair.offset + 1). " + pair.element
                    }
                    part(CheinCopy(zh: "提示", en: "Hints"), text: lines.joined(separator: "\n"), strong: false)
                }
                if let feedback: String = found.feedback {
                    part(CheinCopy(zh: "反馈", en: "Feedback"), text: feedback, strong: false)
                }
                L10Foot(copy: CheinCopy(zh: "答案仅供主理人核对，请勿告知玩家", en: "For hosts only. Don’t share with players."))
            }
        }
    }

    private func part(_ label: CheinCopy, text: String, strong: Bool) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L10Text(copy: label, style: .caption, weight: .medium, color: CheinPaper.ink3)
            Text(text)
                .font(.chein(strong ? .title3 : .body, weight: strong ? .bold : nil))
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }
}
