import SwiftUI
import CheinDesign
import CheinAssets

struct TopicStoryView: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.l10Router) private var router
    @EnvironmentObject private var session: L10Session

    @State private var phase: String
    @State private var tab: Int
    @State private var chapter = 0
    @State private var expanded = false
    @State private var pile: [StoryLayer] = []
    @State private var tries = 0
    @State private var menuPlay: Play?
    @State private var menuStamp = Date.distantPast
    @State private var zoomID: String?
    @State private var place: PlaceSheet?
    @State private var reloading = false
    @State private var pressedID: String?
    @Namespace private var tabThumb

    init(state: String) {
        _phase = State(initialValue: state)
        _tab = State(initialValue: state == "play" ? 1 : 0)
    }

    var body: some View {
        L10Scaffold(title: CheinCopy(zh: "剧情与玩法", en: "Story and gameplay"), share: false, collapsesTitle: true) {
            VStack(alignment: .leading, spacing: 0) {
                // Prototype nav `{ title }` → large page title in the body; the bar title fades in on scroll.
                L10Text(copy: CheinCopy(zh: "剧情与玩法", en: "Story and gameplay"), style: .largeTitle, weight: .bold)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 4)
                    .padding(.bottom, CheinRadius.s)
                    .accessibilityAddTraits(.isHeader)
                if phase != "missing-param" {
                    storyTabs
                }
                pane
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .topicSwipeBack(enabled: pile.isEmpty && place == nil && menuPlay == nil) { router.back() }
        .overlay {
            TopicDeck(items: $pile, sunk: place != nil || menuPlay != nil, full: { layer in
                if case .answer = layer { return false }
                return false
            }, onRelease: { gone in
                session.feel(gone ? .light : .selection)
            }) { layer in
                switch layer {
                case .answer(let box):
                    answerSheet(box)
                case .share:
                    TopicShareBody()
                }
            }
        }
        .overlay {
            if let play = menuPlay { playMenu(play) }
            if let item = place {
                StoryActionCard(
                    title: placeTitle(item),
                    rows: [
                        CheinCopy(zh: "在地图中查看", en: "View on map"),
                        CheinCopy(zh: "复制地址", en: "Copy address")
                    ],
                    onRow: { index in
                        place = nil
                        if index == 0 {
                            router.to(CheinLink.to("roam-map"))
                        } else {
                            L10Pasteboard.copy(item.address.text(lang))
                            session.feel(.success)
                            session.say(CheinCopy(zh: "地址已复制", en: "Address copied"), lang)
                        }
                    },
                    onCancel: { place = nil }
                )
            }
        }
        .animation(CheinMotion.pop, value: menuPlay?.id)
        .animation(CheinMotion.sheet, value: place?.name.zh)
        .animation(CheinMotion.push, value: zoomID)
    }

    private func present(_ layer: StoryLayer) {
        withAnimation(CheinMotion.sheet) {
            guard pile.last != layer else { return }
            pile.append(layer)
        }
    }

    @ViewBuilder
    private var pane: some View {
        switch phase {
        case "missing-param":
            L10Status(
                title: CheinCopy(zh: "链接已失效", en: "Link has expired"),
                detail: CheinCopy(zh: "缺少主题信息，请从俱乐部页面重新进入", en: "Theme info is missing. Re-enter from the club page"),
                systemImage: "exclamationmark.triangle",
                primary: CheinCopy(zh: "返回", en: "Back"),
                primaryKind: .secondary
            ) { router.back() }
        case "loading":
            L10Skeleton()
            L10Foot(copy: CheinCopy(zh: "正在加载剧情与玩法", en: "Loading story and game"), align: .center)
                .accessibilityAddTraits(.updatesFrequently)
        case "error":
            VStack(spacing: CheinSpace.side) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.chein(.title2, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                    .background(CheinColor.secondaryFill, in: Circle())
                L10Text(copy: CheinCopy(zh: "剧情与玩法无法打开", en: "Story and gameplay can't be opened"), style: .title3, weight: .bold, alignment: .center)
                L10Text(copy: CheinCopy(zh: "剧情与玩法加载失败，请重试", en: "Couldn't load story and gameplay. Please try again."), style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                Button {
                    guard !reloading else { return }
                    reloading = true
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 900_000_000)
                        reloading = false
                        phase = "normal"
                        session.feel(.success)
                    }
                } label: {
                    HStack(spacing: CheinRadius.xs) {
                        Text(CheinCopy(zh: "重试", en: "Retry").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.primaryText)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        if reloading {
                            ProgressView().tint(CheinColor.primaryText)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L10Press())
                .disabled(reloading)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity)
        case "empty":
            L10Status(
                title: CheinCopy(zh: "暂无路线", en: "No routes"),
                systemImage: "point.topleft.down.curvedto.point.bottomright.up"
            )
        case "normal", "play":
            if !Chapter.sample.isEmpty {
                L10Text(copy: CheinCopy(zh: "AI 生成", en: "AI generated"), style: .caption, weight: .medium)
                    .padding(.horizontal, CheinRadius.s)
                    .padding(.vertical, CheinRadius.xs)
                    .background(CheinColor.secondaryFill, in: Capsule())
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.s)
            }
            Group {
                if tab == 0 { route } else { play }
            }
            .id("\(tab)-\(chapter)")
        default:
            EmptyView()
        }
    }

    private var route: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(Chapter.sample.enumerated()), id: \.element.id) { chapterIndex, chapter in
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    L10Text(copy: chapter.title, style: .title3, weight: .bold)
                        .accessibilityAddTraits(.isHeader)
                    L10Text(copy: chapter.meta, style: .footnote, color: CheinColor.textSecondary)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s + CheinRadius.xs)
                if chapter.stops.isEmpty {
                    L10Card {
                        L10Text(copy: CheinCopy(zh: "这一章还没有节点", en: "This chapter has no nodes yet"), style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                            .frame(maxWidth: .infinity)
                            .padding(CheinSpace.side)
                    }
                    .padding(.top, CheinRadius.s)
                    .l10TopicStoryRise(chapterIndex * 2)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(chapter.stops.enumerated()), id: \.element.id) { index, stop in
                            if let walk = stop.walk {
                                L10Text(copy: walk, style: .caption, color: CheinColor.textTertiary)
                                    .padding(.leading, CheinSpace.titleToContent + CheinRadius.s - CheinRadius.xs / 4)
                                    .padding(.vertical, CheinRadius.xs)
                            }
                            HStack(alignment: .top, spacing: CheinRadius.xs + CheinRadius.xs / 4) {
                                Text("\(stop.seq)")
                                    .font(.chein(.caption, weight: .semibold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                                    .background(CheinColor.surface, in: Circle())
                                    .padding(.top, CheinRadius.xs + CheinRadius.xs / 4)
                                stopCard(stop)
                            }
                            .padding(.bottom, CheinRadius.xs / 2)
                            .l10TopicStoryRise(chapterIndex * 2 + index)
                        }
                    }
                    .background(alignment: .topLeading) {
                        // The thread that strings the stops together, as in the prototype timeline.
                        Rectangle()
                            .fill(CheinColor.textTertiary.opacity(0.6))
                            .frame(width: CheinRadius.xs / 4 * 1.5)
                            .padding(.top, CheinRadius.m - CheinRadius.xs / 4)
                            .padding(.bottom, CheinSpace.sectionTop)
                            .padding(.leading, CheinRadius.s)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.s)
                }
            }
        }
    }

    private func stopCard(_ stop: Stop) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            ZStack {
                CheinColor.secondaryFill
                Image(systemName: "camera")
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .frame(width: CheinSpace.cta + CheinSpace.fieldHeight, height: CheinSpace.cta + CheinRadius.l)
            .clipShape(CheinRadius.continuous(CheinRadius.xs))
            .accessibilityLabel(Text(noPhoto(stop.name).text(lang)))
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    L10Text(copy: stop.time, style: .caption, color: CheinColor.textTertiary)
                    L10Text(copy: stop.name, style: .subhead, weight: .semibold)
                }
                Spacer(minLength: 0)
                if let address = stop.address {
                    Button {
                        session.feel(.light)
                        place = PlaceSheet(name: stop.name, address: address)
                    } label: {
                        HStack(spacing: CheinRadius.xs / 2) {
                            Image(systemName: "mappin")
                                .font(.chein(.caption))
                            L10Text(copy: address, style: .footnote, color: CheinColor.textSecondary)
                                .multilineTextAlignment(.leading)
                        }
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(minHeight: CheinHit.minimum, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L10Press())
                } else {
                    HStack(spacing: CheinRadius.xs / 2) {
                        Image(systemName: "mappin")
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                        L10Text(copy: CheinCopy(zh: "未填写地址", en: "No address provided"), style: .footnote, color: CheinColor.textTertiary)
                    }
                    .frame(minHeight: CheinHit.minimum, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta + CheinRadius.l, alignment: .leading)
        }
        .padding(CheinRadius.xs + CheinRadius.xs / 4)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .contentShape(CheinRadius.continuous(CheinRadius.card))
        .scaleEffect(pressedID == "stop-\(stop.id)" ? 0.98 : 1)
        .animation(CheinMotion.press, value: pressedID)
        .onTapGesture {
            session.feel(.selection)
            session.say(stop.name, lang)
        }
        .onLongPressGesture(minimumDuration: 0.8, perform: {}, onPressingChanged: { pressing in
            pressedID = pressing ? "stop-\(stop.id)" : (pressedID == "stop-\(stop.id)" ? nil : pressedID)
        })
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { session.say(stop.name, lang) }
    }

    private var play: some View {
        let current = Chapter.sample[chapter]
        return VStack(alignment: .leading, spacing: 0) {
            ScrollViewReader { reader in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinRadius.xs + CheinRadius.xs / 4) {
                        ForEach(Chapter.sample.indices, id: \.self) { index in
                            CheinChip(Chapter.sample[index].title.text(lang), isOn: chapter == index) {
                                guard chapter != index else { return }
                                session.feel(.selection)
                                withAnimation(CheinMotion.glass) {
                                    chapter = index
                                    expanded = false
                                }
                                withAnimation(CheinMotion.push) { reader.scrollTo(index, anchor: .center) }
                            }
                            .id(index)
                            .accessibilityLabel(Text(chapterSwitch(Chapter.sample[index].title).text(lang)))
                            .accessibilityAddTraits(chapter == index ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinRadius.xs / 2)
                }
                .onAppear { reader.scrollTo(chapter, anchor: .center) }
            }
            .padding(.top, CheinRadius.s)
            sectionHead(CheinCopy(zh: "本章剧情", en: "This chapter's story"), trailing: current.title)
            L10Card(raised: true) {
                VStack(alignment: .leading, spacing: 0) {
                    if let story = current.story {
                        L10Text(copy: story, style: .subhead, color: CheinColor.textSecondary)
                            .lineSpacing(CheinRadius.xs / 2)
                            .lineLimit(expanded ? nil : 4)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Button {
                            session.feel(.selection)
                            withAnimation(CheinMotion.push) { expanded.toggle() }
                        } label: {
                            L10Text(
                                copy: expanded
                                    ? CheinCopy(zh: "收起 ▴", en: "Collapse ▴")
                                    : CheinCopy(zh: "展开全文 ▾", en: "Read more ▾"),
                                style: .subhead,
                                weight: .medium
                            )
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L10Press())
                        .accessibilityLabel(Text((expanded
                            ? CheinCopy(zh: "收起本章剧情", en: "Collapse chapter story")
                            : CheinCopy(zh: "展开本章剧情全文", en: "Expand full chapter story")).text(lang)))
                    } else {
                        L10Text(copy: CheinCopy(zh: "这一章还没有写剧情。", en: "This chapter has no story yet."), style: .subhead, color: CheinColor.textTertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s + 2)
                .padding(.bottom, CheinRadius.xs / 2)
            }
            .l10TopicStoryRise(0)
            sectionHead(
                CheinCopy(zh: "本章玩法", en: "This chapter's game"),
                trailing: CheinCopy(zh: "\(current.plays.count) 个", en: "\(current.plays.count)")
            )
            if current.plays.isEmpty {
                L10Status(
                    title: CheinCopy(zh: "这一章还没有玩法", en: "This chapter has no game modes yet"),
                    systemImage: "sparkles"
                )
                .l10TopicStoryRise(1)
            } else {
                VStack(spacing: CheinRadius.s) {
                    ForEach(Array(current.plays.enumerated()), id: \.element.id) { index, play in
                        playCard(play, index: index, lifted: false)
                            .opacity(menuPlay?.id == play.id ? 0 : 1)
                            .l10TopicStoryRise(index + 1)
                    }
                }
            }
        }
    }

    private func sectionHead(_ title: CheinCopy, trailing: CheinCopy) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
            L10Text(copy: title, style: .title3, weight: .bold)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CheinRadius.xs)
            L10Text(copy: trailing, style: .footnote, weight: .medium, color: CheinColor.textTertiary)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s + CheinRadius.xs + CheinRadius.xs / 4)
        .padding(.bottom, CheinRadius.xs + CheinRadius.xs / 8)
    }

    /// Prototype `.pcard` at 266 pt: art, a soft bottom scrim with progressive blur, badge, index and caption.
    private var playHeight: CGFloat {
        L10Layout.playArt + CheinSpace.rowHeight + CheinSpace.titleToContent + CheinRadius.xs
    }

    /// Prototype `.pcard` art: the play's own fixture picture (`img`), aspect-fill.
    private func playArt(_ play: Play) -> some View {
        CheinPicture(play.img)
            .accessibilityHidden(true)
    }

    private func playCard(_ play: Play, index: Int, lifted: Bool) -> some View {
        ZStack(alignment: .bottomLeading) {
            playArt(play)
            // progressive blur + scrim, bottom 58 %
            GeometryReader { geo in
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    ZStack {
                        Rectangle()
                            .fill(.ultraThinMaterial)
                            .mask(LinearGradient(colors: [CheinColor.ground.opacity(0), CheinColor.ground], startPoint: .top, endPoint: .center))
                        LinearGradient(
                            colors: [CheinColor.ground.opacity(0), CheinColor.ground.opacity(0.42)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                    .frame(height: geo.size.height * 0.58)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                L10Text(copy: play.title, style: .body, weight: .bold)
                L10Text(copy: play.meta, style: .footnote, color: CheinColor.textSecondary)
                HStack(alignment: .top, spacing: CheinRadius.xs) {
                    playButton(
                        CheinCopy(zh: "看看模板", en: "Browse templates"),
                        primary: !play.answered
                    ) { openTemplate(play) }
                    .accessibilityLabel(Text(templateIntro(play.title).text(lang)))
                    if play.answered {
                        playButton(CheinCopy(zh: "查看答案", en: "View answer"), primary: true) {
                            guard freshTap else { return }
                            openAnswer(play)
                        }
                        .accessibilityLabel(Text(answerIntro(play.title).text(lang)))
                    }
                }
                .padding(.top, CheinRadius.xs + CheinRadius.xs / 4)
                .allowsHitTesting(!lifted)
            }
            .padding(.horizontal, CheinRadius.s + CheinRadius.xs / 4)
            .padding(.bottom, CheinRadius.s)
        }
        .overlay(alignment: .topLeading) {
            L10Text(copy: play.badge, style: .caption, weight: .semibold)
                .padding(.horizontal, CheinRadius.s)
                .padding(.vertical, CheinRadius.xs / 2)
                .background(CheinColor.ground.opacity(0.55), in: Capsule())
                .padding(CheinRadius.s)
        }
        .overlay(alignment: .topTrailing) {
            Text("\(index + 1)")
                .font(.chein(.title1, weight: .heavy).italic())
                .foregroundStyle(CheinColor.textPrimary)
                .opacity(0.85)
                .padding(.top, CheinRadius.xs + CheinRadius.xs / 4)
                .padding(.trailing, CheinRadius.s + CheinRadius.xs / 4)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, minHeight: playHeight, maxHeight: playHeight)
        .background(CheinColor.surface)
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .contentShape(CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .scaleEffect(lifted ? 1 : (zoomID == play.id ? 1.08 : (pressedID == play.id ? 0.98 : 1)))
        .animation(CheinMotion.press, value: pressedID)
        .animation(CheinMotion.push, value: zoomID)
        .modifier(L10TopicStoryHold(enabled: !lifted, onPressing: { pressing in
            if pressing {
                pressedID = play.id
            } else if pressedID == play.id {
                pressedID = nil
            }
        }, onHold: {
            pressedID = nil
            menuStamp = Date()
            session.feel(.medium)
            withAnimation(CheinMotion.pop) { menuPlay = play }
        }))
        .accessibilityElement(children: .contain)
        .accessibilityHint(Text(CheinCopy(zh: "长按打开菜单", en: "Long-press for the menu").text(lang)))
        .accessibilityAction(named: Text(CheinCopy(zh: "更多操作", en: "More actions").text(lang))) {
            menuStamp = Date()
            withAnimation(CheinMotion.pop) { menuPlay = play }
        }
    }

    private var freshTap: Bool { Date().timeIntervalSince(menuStamp) > 0.4 }

    private func openTemplate(_ play: Play) {
        guard freshTap, zoomID == nil else { return }
        session.feel(.light)
        withAnimation(CheinMotion.push) { zoomID = play.id }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 360_000_000)
            router.to(CheinLink.to("template-detail"), params: ["id": "t1"])
            zoomID = nil
        }
    }

    /// zz-ix long-press: the card lifts (1 → 1.035 → 1.02) above a dimmed backdrop; the menu sits under it.
    private func playMenu(_ play: Play) -> some View {
        let index = Chapter.sample[chapter].plays.firstIndex { $0.id == play.id } ?? 0
        return ZStack(alignment: .top) {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(CheinColor.ground.opacity(0.35))
                .ignoresSafeArea()
                .onTapGesture { closeMenu() }
                .accessibilityLabel(Text(CheinCopy(zh: "关闭菜单", en: "Close menu").text(lang)))
                .accessibilityAddTraits(.isButton)
            VStack(alignment: .leading, spacing: CheinRadius.xs + CheinRadius.xs / 4) {
                Spacer(minLength: CheinRadius.xs)
                playCard(play, index: index, lifted: true)
                    .modifier(L10TopicStoryLift())
                    .allowsHitTesting(false)
                VStack(spacing: 0) {
                    ForEach(Array(L10TopicStoryMenuItem.all.enumerated()), id: \.element.id) { offset, item in
                        if offset > 0 {
                            Rectangle()
                                .fill(CheinColor.textTertiary.opacity(0.4))
                                .frame(height: CheinRadius.xs / 16)
                        }
                        menuRow(item) { runMenu(item, play: play) }
                    }
                }
                .frame(maxWidth: CheinSpace.rowHeight * 4)
                .background(.regularMaterial, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
                .transition(.scale(scale: 0.86, anchor: .topLeading).combined(with: .opacity))
                Spacer(minLength: CheinSpace.sectionTop)
            }
        }
        .transition(.opacity)
        .accessibilityAddTraits(.isModal)
    }

    private func closeMenu() {
        withAnimation(CheinMotion.glass) { menuPlay = nil }
    }

    private func runMenu(_ item: L10TopicStoryMenuItem, play: Play) {
        closeMenu()
        switch item.key {
        case "share":
            present(.share)
        case "preview":
            menuStamp = .distantPast
            openTemplate(play)
        default:
            session.feel(item.key == "save" ? .success : .selection)
            if let outcome = item.outcome { session.say(outcome, lang) }
        }
    }

    private func menuRow(_ item: L10TopicStoryMenuItem, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.s) {
                L10Text(copy: item.title, style: .body)
                Spacer(minLength: CheinRadius.xs)
                Image(systemName: item.system)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum + CheinRadius.xs / 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(L10Press())
    }

    private func openAnswer(_ play: Play) {
        tries += 1
        let attempt = tries
        if let index = answerIndex(play.id), case .answer(var current) = pile[index] {
            // Retry re-opens the same sheet (P.openSheet replaces it), it never stacks a second one.
            withAnimation(CheinMotion.glass) {
                current.phase = .loading
                pile[index] = .answer(current)
            }
        } else {
            present(.answer(AnswerBox(playID: play.id, title: play.title, phase: .loading)))
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard let index = answerIndex(play.id), case .answer(var current) = pile[index] else { return }
            withAnimation(CheinMotion.glass) {
                current.phase = attempt == 2 ? .failed : .ready
                pile[index] = .answer(current)
            }
            session.feel(attempt == 2 ? .error : .light)
        }
    }

    private func answerIndex(_ playID: String) -> Int? {
        pile.firstIndex { layer in
            if case .answer(let current) = layer { return current.playID == playID }
            return false
        }
    }

    private func groupTitle(_ copy: CheinCopy, first: Bool = false) -> some View {
        L10Text(copy: copy, style: .footnote, color: CheinColor.textTertiary)
            .padding(.horizontal, CheinSpace.side * 2)
            .padding(.top, first ? CheinRadius.xs / 2 : CheinRadius.s + CheinRadius.xs + CheinRadius.xs / 4)
            .padding(.bottom, CheinRadius.xs - CheinRadius.xs / 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }

    private func answerSheet(_ box: AnswerBox) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                TopicSheetTitle(title: CheinCopy(zh: "答案", en: "Answer"))
                L10Text(copy: box.title, style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.xs)
                Group {
                    switch box.phase {
                    case .loading:
                        L10Foot(copy: CheinCopy(zh: "正在取答案…", en: "Getting answer…"), align: .center)
                            .accessibilityAddTraits(.updatesFrequently)
                    case .failed:
                        L10TopicStoryNetError(
                            title: CheinCopy(zh: "答案没取到", en: "Couldn’t get the answer"),
                            detail: CheinCopy(zh: "答案暂时取不到，请稍后再试", en: "Can’t get the answer right now. Please try again later"),
                            action: CheinCopy(zh: "重试", en: "Retry")
                        ) {
                            openAnswer(Play.sample(box.playID))
                        }
                    case .ready:
                        answerBody
                    }
                }
                .transition(.opacity)
            }
            .padding(.bottom, CheinRadius.s + CheinSpace.side)
        }
        .background(CheinColor.ground)
    }

    private var answerBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            groupTitle(CheinCopy(zh: "题面", en: "Question text"), first: true)
            L10Card(raised: true) {
                L10Text(
                    copy: CheinCopy(zh: "船票背面的日期，对应门廊哪一块铜牌？", en: "The date on the back of the boat ticket matches which bronze plaque in the portico?"),
                    style: .subhead
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s + CheinRadius.xs / 4)
            }
            groupTitle(CheinCopy(zh: "答案", en: "Answer"))
            L10Card(raised: true) {
                Text("1929")
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.success)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinRadius.s + CheinRadius.xs / 4)
                    .textSelection(.enabled)
            }
            groupTitle(CheinCopy(zh: "提示", en: "Hint"))
            L10Card(raised: true) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L10Text(copy: CheinCopy(zh: "1 · 看门廊左侧的铜牌", en: "1 · Check the brass plate left of the porch"), style: .subhead)
                    L10Text(copy: CheinCopy(zh: "2 · 数字和饭店建成年份有关", en: "2 · The number relates to the year the hotel was built"), style: .subhead)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s + CheinRadius.xs / 4)
            }
            groupTitle(CheinCopy(zh: "玩家答错时的反馈", en: "Feedback when a player answers wrong"))
            L10Card(raised: true) {
                L10Text(
                    copy: CheinCopy(zh: "再看看门廊左边，铜牌上的年份和船票上的不一样。", en: "Look again at the left side of the porch. The year on the brass plaque differs from the one on the ship ticket."),
                    style: .subhead,
                    color: CheinColor.textSecondary
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s + CheinRadius.xs / 4)
            }
            L10Text(
                copy: CheinCopy(
                    zh: "答案只给主办方和这一站的接待方看，用于现场判定玩家能否通过。玩家端看不到这一段。",
                    en: "The answer is visible only to the organizer and the host of this stop, for judging on-site whether players pass. Players don’t see this section."
                ),
                style: .footnote,
                color: CheinColor.warning
            )
            .padding(.horizontal, CheinRadius.s + CheinRadius.xs / 4)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.warning.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s + CheinRadius.xs / 4)
        }
    }

    /// `ui.seg(…, 'story')` → `.cyt-fill`: equal-width tabs, a 36 × 3 pt bar that springs between them, a hairline under.
    private var storyTabs: some View {
        let titles = [
            CheinCopy(zh: "路线", en: "Route"),
            CheinCopy(zh: "玩法", en: "Games")
        ]
        return HStack(alignment: .bottom, spacing: 0) {
            ForEach(titles.indices, id: \.self) { index in
                Button {
                    guard tab != index else { return }
                    withAnimation(CheinMotion.pop) { tab = index }
                } label: {
                    L10Text(
                        copy: titles[index],
                        style: .subhead,
                        weight: tab == index ? .bold : .semibold,
                        color: tab == index ? CheinColor.textPrimary : CheinColor.textTertiary,
                        alignment: .center
                    )
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                    .overlay(alignment: .bottom) {
                        if tab == index {
                            Capsule()
                                .fill(CheinColor.textPrimary)
                                .frame(width: CheinSpace.titleToContent + CheinRadius.s, height: CheinRadius.xs * 3 / 8)
                                .matchedGeometryEffect(id: "story-thumb", in: tabThumb)
                                .offset(y: CheinRadius.xs / 8)
                        }
                    }
                }
                .buttonStyle(L10Press())
                .accessibilityAddTraits(tab == index ? [.isSelected, .isButton] : .isButton)
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(0.08))
                .frame(height: CheinRadius.xs / 8)
        }
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: tab)
        .accessibilityElement(children: .contain)
    }

    private func placeTitle(_ item: PlaceSheet) -> CheinCopy {
        switch (item.name.zh, item.address.zh) {
        case ("和平饭店门廊", "中山东一路 20 号"):
            CheinCopy(zh: "和平饭店门廊 · 中山东一路 20 号", en: "Peace Hotel porch · 20 Zhongshan East 1st Road")
        case ("外滩观景平台", "中山东一路 · 近南京东路"):
            CheinCopy(zh: "外滩观景平台 · 中山东一路 · 近南京东路", en: "Bund viewing deck · Zhongshan East 1st Road · Near East Nanjing Road")
        case ("上海大厦", "北苏州路 20 号"):
            CheinCopy(zh: "上海大厦 · 北苏州路 20 号", en: "Broadway Mansions · 20 North Suzhou Road")
        default:
            item.name
        }
    }

    private func chapterSwitch(_ title: CheinCopy) -> CheinCopy {
        switch title.zh {
        case "第一章 · 外滩起点": CheinCopy(zh: "切换到第一章 · 外滩起点", en: "Switch to Chapter 1 · Bund starting point")
        case "第二章 · 霓虹段": CheinCopy(zh: "切换到第二章 · 霓虹段", en: "Switch to Chapter 2 · Neon stretch")
        case "第三章 · 江边终点": CheinCopy(zh: "切换到第三章 · 江边终点", en: "Switch to Chapter 3 · Riverside finish")
        default: title
        }
    }

    private func noPhoto(_ name: CheinCopy) -> CheinCopy {
        switch name.zh {
        case "和平饭店门廊": CheinCopy(zh: "和平饭店门廊 暂无图片", en: "Peace Hotel porch No images")
        case "外滩观景平台": CheinCopy(zh: "外滩观景平台 暂无图片", en: "Bund viewing deck No images")
        case "外白渡桥": CheinCopy(zh: "外白渡桥 暂无图片", en: "Garden Bridge No images")
        case "上海大厦": CheinCopy(zh: "上海大厦 暂无图片", en: "Broadway Mansions No images")
        default: name
        }
    }

    private func templateIntro(_ title: CheinCopy) -> CheinCopy {
        switch title.zh {
        case "褪色的船票": CheinCopy(zh: "查看褪色的船票的模板介绍", en: "View Faded boat ticket ’s template description")
        case "栏杆上的相机": CheinCopy(zh: "查看栏杆上的相机的模板介绍", en: "View A camera on the railing ’s template description")
        default: title
        }
    }

    private func answerIntro(_ title: CheinCopy) -> CheinCopy {
        switch title.zh {
        case "褪色的船票": CheinCopy(zh: "查看褪色的船票的答案", en: "View Faded boat ticket ’s answer")
        default: title
        }
    }

    private func playButton(_ title: CheinCopy, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            L10Text(
                copy: title,
                style: .footnote,
                weight: .semibold,
                color: primary ? CheinColor.primaryText : CheinColor.textPrimary,
                alignment: .center
            )
            .frame(minHeight: CheinHit.minimum - CheinRadius.xs)
            .padding(.horizontal, CheinSpace.side)
            .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L10Press())
    }
}

private struct StoryActionCard: View {
    let title: CheinCopy
    let rows: [CheinCopy]
    let onRow: (Int) -> Void
    let onCancel: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var snapArmed = false
    @State private var snapTick = 0

    var body: some View {
        GeometryReader { geo in
            let fade = max(0, 1 - max(drag, 0) / max(geo.size.height * 0.5, 1))
            ZStack(alignment: .bottom) {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .opacity(fade)
                    .ignoresSafeArea()
                    .onTapGesture(perform: onCancel)
                VStack(spacing: CheinRadius.s) {
                    Capsule()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinSpace.side + CheinRadius.s, height: CheinRadius.xs / 2)
                        .padding(.top, CheinRadius.s)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                        .gesture(pull(geo.size.height))
                        .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                    L10Text(copy: title, style: .title3, weight: .bold, alignment: .center)
                        .frame(maxWidth: .infinity)
                    ForEach(rows.indices, id: \.self) { index in
                        CheinButton(rows[index].text(lang), kind: .secondary) { onRow(index) }
                    }
                    Button(action: onCancel) {
                        L10Text(copy: CheinCopy(zh: "取消", en: "Cancel"), style: .body, color: CheinColor.textSecondary, alignment: .center)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L10Press())
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
                .padding(CheinRadius.s)
                .offset(y: drag)
                .gesture(pull(geo.size.height))
            }
        }
        .animation(dragging ? nil : CheinMotion.sheet, value: drag)
        .animation(CheinMotion.glass, value: dragging)
        .cheinHaptic(.selection, trigger: snapTick)
        .accessibilityAddTraits(.isModal)
    }

    private func pull(_ height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 1).onChanged { value in
            dragging = true
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                drag = L10Feel.resist(value.translation.height, range: 0...CGFloat.greatestFiniteMagnitude)
            }
            let inZone = value.translation.height > height * 0.5
            if inZone, snapArmed == false {
                snapArmed = true
                snapTick += 1
            } else if inZone == false {
                snapArmed = false
            }
        }.onEnded { value in
            dragging = false
            let projected = value.predictedEndTranslation.height
            if projected > height * 0.5 {
                if snapArmed == false { snapTick += 1 }
                snapArmed = false
                withAnimation(L10Feel.release(CheinMotion.sheet, response: 0.33, dampingFraction: 1, velocity: value.velocity.height)) {
                    drag = height
                }
                onCancel()
            } else {
                snapArmed = false
                withAnimation(L10Feel.release(CheinMotion.sheet, response: 0.33, dampingFraction: 1, velocity: value.velocity.height)) {
                    drag = 0
                }
            }
        }
    }
}

private enum StoryLayer: Identifiable, Equatable {
    case answer(AnswerBox)
    case share

    var id: String {
        switch self {
        case .answer(let box): box.id.uuidString
        case .share: "share"
        }
    }
}

private struct Stop: Identifiable {
    let id: Int
    let seq: Int
    let time: CheinCopy
    let name: CheinCopy
    let address: CheinCopy?
    let walk: CheinCopy?
}

private struct Play: Identifiable {
    let id: String
    let title: CheinCopy
    let badge: CheinCopy
    let meta: CheinCopy
    let answered: Bool
    let img: String

    static let faded = Play(
        id: "ticket",
        title: CheinCopy(zh: "褪色的船票", en: "Faded boat ticket"),
        badge: CheinCopy(zh: "文字答案", en: "Text answer"),
        meta: CheinCopy(zh: "第 1 站 和平饭店门廊 · 10 分钟 · 难度2", en: "Stop 1 Peace Hotel portico · 10 min · difficulty 2"),
        answered: true,
        img: "fe-night.jpg"
    )

    static func sample(_ id: String) -> Play {
        Chapter.sample.flatMap(\.plays).first { $0.id == id } ?? faded
    }
}

private struct Chapter: Identifiable {
    let id: Int
    let title: CheinCopy
    let meta: CheinCopy
    let story: CheinCopy?
    let stops: [Stop]
    let plays: [Play]

    static let sample: [Chapter] = [
        Chapter(
            id: 0,
            title: CheinCopy(zh: "第一章 · 外滩起点", en: "Chapter 1 · Bund starting point"),
            meta: CheinCopy(zh: "2 站 · 约 40 分钟", en: "2 stops · about 40 min"),
            story: CheinCopy(
                zh: "1937 年的夏夜，外滩的霓虹第一次熄灭。你在和平饭店门廊捡到一张褪色的船票，背面写着一行字：「灯亮之前，去江边找第七个人。」门童说这张票属于一位再也没回来的摄影师，他的相机还挂在观景平台的栏杆上。沿着他留下的胶片，你要在今晚把外滩的光一盏盏找回来。",
                en: "On a summer night in 1937, the Bund’s neon went dark for the first time. In the Peace Hotel porch you find a faded boat ticket. The back reads: “Before the lights come on, find the seventh person by the river.” The doorman says it belonged to a photographer who never came back; his camera still hangs on the viewing deck’s railing. Follow the film he left, and bring the Bund’s lights back, one by one, tonight."
            ),
            stops: [
                Stop(id: 1, seq: 1, time: CheinCopy(zh: "5 分钟", en: "5 min"), name: CheinCopy(zh: "和平饭店门廊", en: "Peace Hotel porch"), address: CheinCopy(zh: "中山东一路 20 号", en: "20 Zhongshan East 1st Road"), walk: nil),
                Stop(id: 2, seq: 2, time: CheinCopy(zh: "12 分钟", en: "12 min"), name: CheinCopy(zh: "外滩观景平台", en: "Bund viewing deck"), address: CheinCopy(zh: "中山东一路 · 近南京东路", en: "Zhongshan East 1st Road · Near East Nanjing Road"), walk: CheinCopy(zh: "步行 3 分钟到达", en: "3 min walk"))
            ],
            plays: [
                .faded,
                Play(id: "camera", title: CheinCopy(zh: "栏杆上的相机", en: "A camera on the railing"), badge: CheinCopy(zh: "拍照打卡 · 无答案", en: "Photo check-in · No answer"), meta: CheinCopy(zh: "第 2 站 外滩观景平台 · 8 分钟", en: "Stop 2 Bund Observation Deck · 8 min"), answered: false, img: "city-camera.jpg")
            ]
        ),
        Chapter(
            id: 1,
            title: CheinCopy(zh: "第二章 · 霓虹段", en: "Chapter 2 · Neon stretch"),
            meta: CheinCopy(zh: "3 站 · 约 60 分钟", en: "3 stops · about 60 min"),
            story: nil,
            stops: [
                Stop(id: 3, seq: 1, time: CheinCopy(zh: "15 分钟", en: "15 min"), name: CheinCopy(zh: "外白渡桥", en: "Garden Bridge"), address: nil, walk: nil),
                Stop(id: 4, seq: 2, time: CheinCopy(zh: "10 分钟", en: "10 min"), name: CheinCopy(zh: "上海大厦", en: "Broadway Mansions"), address: CheinCopy(zh: "北苏州路 20 号", en: "20 North Suzhou Road"), walk: CheinCopy(zh: "步行 6 分钟到达", en: "6 min walk"))
            ],
            plays: []
        ),
        Chapter(
            id: 2,
            title: CheinCopy(zh: "第三章 · 江边终点", en: "Chapter 3 · Riverside finish"),
            meta: CheinCopy(zh: "未开放 · 待招商", en: "Not open · Awaiting merchants"),
            story: nil,
            stops: [],
            plays: []
        )
    ]
}

private struct AnswerBox: Identifiable, Equatable {
    let id = UUID()
    let playID: String
    let title: CheinCopy
    var phase: AnswerPhase
}

private enum AnswerPhase: Equatable { case loading, ready, failed }

private struct PlaceSheet: Identifiable, Equatable {
    let id = UUID()
    let name: CheinCopy
    let address: CheinCopy
}
