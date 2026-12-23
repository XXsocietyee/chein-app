import CheinDesign
import CheinRoute
import PhotosUI
import SwiftUI

// studio2-editor · 故事编辑器. The author writes a chapter the way they write a note: a large title, a meta line
// with a live count, free text with place chips, and blocks (gameplay, choice, dialogue, clue card, image) edited
// in place. Opened from 发布主题's chapter row with `draftID` and `chapterID`.
// HTML: proto/pages/studio2/zz-studio2-editor.js (phones 1–4 of handoff/ui2-1222/studio2-phones.html #ed).

private func s2c(_ zh: String, _ en: String) -> CheinCopy { CheinCopy(zh: zh, en: en) }

#if canImport(UIKit)
import UIKit

struct Studio2EditorScreen: View {
    var state: String
    var params: [String: String]

    @StateObject private var store: Studio2EditorStore
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focus: Studio2EditorFocus?
    @State private var pushed: L18Route?
    @State private var showFlow = false
    @State private var media: Studio2EditorMedia?
    @State private var caretRects: [Int: CGRect] = [:]
    @State private var photoFailed = false
    @State private var saveFailTick = 0
    /// The draft is read once per page; coming back from a pushed page does not read it again.
    @State private var loaded = false
    /// Arrival from another page, applied once after the first load.
    @State private var arrived = false
    @State private var scrollTarget: String?
    @StateObject private var games = Studio2EditorGameList()

    init(state: String, params: [String: String] = [:]) {
        self.state = state
        self.params = params
        _store = StateObject(wrappedValue: Studio2EditorStore(draftID: params["draftID"]))
    }

    private var keyboardUp: Bool { store.editing || focus != nil }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // proto `.studio2-editor`: white paper in every state (the flow sheet is the grey ground).
            .background { Studio2EditorPaper() }
            .navigationTitle(store.chapter.title.isEmpty ? s2c("故事编辑器", "Story editor").text(lang) : store.chapter.title)
            .l18TitleMode(large: false)
            .toolbar { toolbar }
            .sheet(isPresented: $showFlow) {
                Studio2EditorFlowSheet(onOpen: openChapter, onTestAll: { openPage("studio2-test", chapterID: store.draft.chapters.first?.id) })
                    .environmentObject(store)
                    .environment(\.cheinLang, lang)
                    .cheinMerchantSide()
            }
            .sheet(item: $store.gamePick) { pick in
                Studio2EditorGamePicker(pick: pick, list: games, onRetry: loadGames, onSignIn: {
                    store.gamePick = nil
                    pushed = L18Route("login")
                }, onDone: { store.pickGame($0, for: pick) })
                .environment(\.cheinLang, lang)
                .cheinMerchantSide()
                .onAppear(perform: loadGames)
            }
            .l18Push($pushed)
            .environmentObject(store)
            .task {
                // Read once per page, but again after a sign-in from the signed-out state.
                guard !loaded || store.phase == .signedOut else { return }
                loaded = true
                load()
                arrive()
            }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { store.flush() }
            }
            .onDisappear { store.flush() }
            .onChange(of: store.fieldFocus) { _, request in
                guard let request else { return }
                focus = request
                store.fieldFocus = nil
            }
            .onChange(of: focus) { _, field in
                if field != nil {
                    store.formatting = false
                    store.slash = nil
                }
            }
            .onChange(of: pushed) { _, route in
                if route == nil { store.reloadIfSaved() }
            }
            .onChange(of: store.saveState) { _, saved in
                if case .failed = saved {
                    saveFailTick += 1
                    AccessibilityNotification.Announcement(s2c("保存失败", "Save failed").text(lang)).post()
                }
            }
            .sensoryFeedback(.error, trigger: saveFailTick)
            // Author pages are light, like 发布主题 in the mini-program: white paper, black primary.
            .studio2AuthorSide()
    }

    // MARK: states

    @ViewBuilder private var content: some View {
        switch store.phase {
        case .loading:
            skeleton
        case .signedOut:
            L18Cuv(icon: "person.crop.circle", title: s2c("未登录", "Not signed in"), button: s2c("登录", "Sign in")) {
                pushed = L18Route("login")
            }
        case .failed:
            L18Cuv(
                icon: "exclamationmark.triangle",
                title: s2c("无法打开草稿", "Can’t open the draft"),
                detail: s2c("文件仍在本机", "The file is still on this device"),
                button: s2c("重试", "Try again")
            ) { load(retry: true) }
        case .ready:
            editor
        }
    }

    private var skeleton: some View {
        Studio2EditorSkeleton(label: s2c("加载中", "Loading").text(lang))
    }

    // MARK: editor

    private var editor: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                TextField(s2c("章节名", "Chapter title").text(lang), text: titleBinding, axis: .vertical)
                    .font(.chein(.title1, weight: .heavy))
                    .focused($focus, equals: .title)
                    .accessibilityAddTraits(.isHeader)
                Studio2EditorMeta(photoFailed: photoFailed)
                    .padding(.top, 4)
                    .padding(.bottom, CheinFormMetrics.fieldGap)
                ForEach(store.segments) { segment in
                    segmentView(segment)
                        .id(segment.id)
                }
            }
            // proto `.paper`: 20 pt sides; 40 pt under the last block.
            .padding(.horizontal, CheinFormMetrics.fieldInset)
            .padding(.top, CheinRadius.xs)
            .padding(.bottom, CheinSpace.titleToContent + CheinSpace.side)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            if !store.formatting {
                Studio2EditorToolbar(keyboardUp: keyboardUp, onShowKeyboard: showKeyboard, onPhoto: addPhoto)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onChange(of: scrollTarget) { _, target in
            guard let target else { return }
            withAnimation(reduceMotion ? nil : .smooth) { proxy.scrollTo(target, anchor: .center) }
            scrollTarget = nil
        }
        }
        .animation(reduceMotion ? nil : .snappy, value: store.formatting)
    }

    private var titleBinding: Binding<String> {
        Binding(get: { store.chapter.title }, set: { value in
            if value.contains("\n") {
                store.setTitle(value.replacingOccurrences(of: "\n", with: ""))
                focus = nil
                store.textFocus = Studio2EditorCaret(block: store.segments.first(where: { $0.kind == .text })?.range.lowerBound ?? 0, offset: 0)
            } else {
                store.setTitle(value)
            }
        })
    }

    @ViewBuilder private func segmentView(_ segment: Studio2EditorSegment) -> some View {
        switch segment.kind {
        case .text:
            let blocks = store.chapter.blocks
            let paragraphs = segment.range.compactMap { blocks.indices.contains($0) ? Studio2EditorDocument.paragraph(blocks[$0]) : nil }
            let menuHere = store.slash?.segment == segment.range.lowerBound
            Studio2EditorTextView(
                store: store, range: segment.range, paragraphs: paragraphs, revision: store.revision, lang: lang,
                onCaretRect: { caretRects[segment.range.lowerBound] = $0 },
                onPlace: { _ in openPage("studio2-place", chapterID: store.chapter.id) }
            )
            .overlay(alignment: .topLeading) {
                if blocks.count == 1, paragraphs.first?.runs.isEmpty == true {
                    Studio2EditorStartHint(text: s2c("开始写", "Start writing").text(lang))
                }
            }
            .overlay(alignment: .topLeading) {
                if menuHere {
                    let caret = caretRects[segment.range.lowerBound] ?? .zero
                    Studio2EditorSlashMenu()
                        .alignmentGuide(.top) { d in
                            // Above the caret; below it only when the first lines leave no room.
                            caret.minY >= d.height + 8 || segment.range.lowerBound > 0 ? d.height - caret.minY + 8 : -(caret.maxY + 8)
                        }
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.9, anchor: .bottomLeading).combined(with: .opacity))
                }
            }
            .zIndex(menuHere ? 1 : 0)
            .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: menuHere)
        case .block:
            let index = segment.range.lowerBound
            if store.chapter.blocks.indices.contains(index) {
                Studio2EditorBlockView(index: index, block: store.chapter.blocks[index], focus: $focus, media: media) {
                    openPage("studio2-place", chapterID: store.chapter.id)
                }
            }
        }
    }

    // MARK: toolbar (system navigation bar: back stays the system back)

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button { store.undo() } label: { Label(s2c("撤销", "Undo").text(lang), systemImage: "arrow.uturn.backward") }
                .disabled(!store.canUndo || store.phase != .ready)
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button { openPage("studio2-test", chapterID: store.chapter.id) } label: {
                Label(s2c("试玩这一章", "Test this chapter").text(lang), systemImage: "play")
            }
            Button { showFlow = true } label: {
                Label(s2c("故事流", "Story flow").text(lang), systemImage: "arrow.triangle.branch")
            }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button { done() } label: { Label(s2c("完成", "Done").text(lang), systemImage: "checkmark") }
                .buttonStyle(.cheinPrimary)
                .disabled(store.phase != .ready)
        }
    }

    // MARK: actions

    private func load(retry: Bool = false) {
        if !retry {
            switch state {
            case "loading":
                return
            case "error":
                store.showFailure("")
                return
            case "signed-out":
                store.load(files: nil, accountID: nil, chapterID: nil)
                return
            default:
                break
            }
        }
        if let account = CheinData.resolve(Studio2Account.self) {
            guard let id = account.id() else {
                store.load(files: nil, accountID: nil, chapterID: nil)
                return
            }
            do {
                let files = try Studio2DraftStore(accountID: id)
                media = Studio2EditorMedia(accountID: id, draftID: store.draftID)
                store.load(files: files, accountID: id, chapterID: params["chapterID"])
            } catch {
                store.showFailure(String(describing: error))
            }
            return
        }
        #if DEBUG
        if CheinData.samplesAllowed {
            store.loadSample(state == "empty" ? Studio2Draft(chapters: [Studio2EditorStore.newChapter()]) : Studio2EditorSample.draft())
            switch state {
            case "flow": showFlow = true
            case "writing", "format": showKeyboard(); store.formatting = state == "format"
            case "insert": showKeyboard(); store.openInsertMenu(segment: store.segments.last(where: { $0.kind == .text })?.range.lowerBound ?? 0)
            default: break
            }
            return
        }
        #endif
        // Release without a provider: there is no account to keep drafts under.
        store.load(files: nil, accountID: nil, chapterID: nil)
    }

    /// Opens at the spot another page sent the author to, once per arrival (not after an undo or a return).
    /// studio2-versions: `quote` / `start` / `length` selects the quote; studio2-results: `focus` goes to the first
    /// block of that kind. When the spot is gone the chapter simply opens at the top.
    private func arrive() {
        guard !arrived, store.phase == .ready else { return }
        arrived = true
        let blocks = store.chapter.blocks
        let segments = store.segments
        let segment: (Int) -> String? = { block in segments.first(where: { $0.range.contains(block) })?.id }
        if let quote = params["quote"], !quote.isEmpty {
            guard let match = Studio2EditorArrival.find(quote, near: params["start"].flatMap { Int($0) }, in: blocks) else { return }
            Task { @MainActor in
                scrollTarget = segment(match.block)
                try? await Task.sleep(nanoseconds: 350_000_000)
                store.textFocusLength = match.length
                store.textFocus = Studio2EditorCaret(block: match.block, offset: match.offset)
            }
        } else if let raw = params["focus"], let kind = Studio2EditorArrival.Focus(rawValue: raw),
                  let target = Studio2EditorArrival.target(kind, in: blocks) {
            Task { @MainActor in
                scrollTarget = segment(target.block)
                if kind == .story {
                    // 改这一章 · story: the caret at the start of the chapter's first text.
                    try? await Task.sleep(nanoseconds: 350_000_000)
                    store.textFocus = Studio2EditorCaret(block: target.block, offset: 0)
                    return
                }
                guard let field = target.field else { return }
                try? await Task.sleep(nanoseconds: 350_000_000)
                focus = .field(block: target.block, field: field)
            }
        }
    }

    /// The 玩法 sheet's two lists for the signed-in account. No source = the failed state; samples only in
    /// previews and CheinHost.
    private func loadGames() {
        let account = CheinData.resolve(Studio2Account.self)
        var sample: [Studio2GameRef]?
        #if DEBUG
        if account == nil, CheinData.samplesAllowed { sample = Studio2EditorGameSample.rows }
        #endif
        let id = account?.id() ?? (sample != nil ? "preview" : nil)
        games.load(account: id, source: CheinData.resolve(Studio2TemplatesData.self), sample: sample)
    }

    private func showKeyboard() {
        store.textFocus = store.selection?.start ?? store.endCaret()
    }

    private func addPhoto(_ item: PhotosPickerItem) {
        Task { @MainActor in
            guard let media, let data = try? await item.loadTransferable(type: Data.self), let name = try? media.write(data) else {
                photoFailed = true
                return
            }
            photoFailed = false
            store.insertBlock(.image(file: name, caption: ""))
        }
    }

    private func openChapter(_ id: String) {
        showFlow = false
        store.openChapter(id)
    }

    /// studio2-place / studio2-test, for this draft and chapter (other agents' pages, through the L18 route).
    private func openPage(_ id: String, chapterID: String?) {
        store.flush()
        showFlow = false
        var params = ["draftID": store.draftID]
        if let chapterID { params["chapterID"] = chapterID }
        pushed = L18Route(id, params: params)
    }

    /// The black check: write now and go back to 发布主题. A failed write keeps the page open with its retry.
    private func done() {
        store.slash = nil
        store.formatting = false
        store.flush()
        if case .failed = store.saveState { return }
        l18Leave(popAction, dismiss)
    }
}

// MARK: - story flow

/// Chapters in order with place and word count; a fork shows its two paths under its chapter. Drag (or the
/// VoiceOver actions) to reorder; tap a chapter to open it.
struct Studio2EditorFlowSheet: View {
    @EnvironmentObject private var store: Studio2EditorStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    var onOpen: (String) -> Void
    var onTestAll: () -> Void

    /// One white card (proto `.fcard`): the rows sit edge to edge at the page sides, no separators.
    private let cardInsets = EdgeInsets(top: 0, leading: CheinSpace.side, bottom: 0, trailing: CheinSpace.side)

    var body: some View {
        let rows = Studio2EditorFlow.rows(store.draft)
        CheinNavigationRoot {
            // A List only for `.onMove`; plain, our own rows (numbered discs, the dotted joining line).
            List {
                // proto `.sum`: 13 pt grey, 14 pt above the card.
                Text(Studio2EditorFlow.summary(store.draft, en: lang == .en))
                    .font(.chein(.footnote))
                    .foregroundStyle(palette.textSecondary)
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                    .listRowInsets(EdgeInsets(top: 0, leading: CheinSpace.side, bottom: CheinSpace.bannerInset, trailing: CheinSpace.side))
                    .studio2FlowListRow()
                ForEach(rows) { row in
                    Button { onOpen(row.id) } label: {
                        Studio2EditorFlowRowView(row: row, first: row.number == 1, last: row.number == rows.count)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAction(named: Text(s2c("上移", "Move up").text(lang))) {
                        if row.number > 1 { store.moveChapters(from: IndexSet(integer: row.number - 1), to: row.number - 2) }
                    }
                    .accessibilityAction(named: Text(s2c("下移", "Move down").text(lang))) {
                        if row.number < rows.count { store.moveChapters(from: IndexSet(integer: row.number - 1), to: row.number + 1) }
                    }
                    .listRowInsets(cardInsets)
                    .studio2FlowListRow()
                }
                .onMove { store.moveChapters(from: $0, to: $1) }
                // proto `.add`: its own white card 10 pt under the chapters.
                Button {
                    store.addChapter()
                    dismiss()
                } label: {
                    Label(s2c("添加章节", "Add chapter").text(lang), systemImage: "plus")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                        .labelStyle(.titleAndIcon)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(maxWidth: .infinity, minHeight: CheinFormMetrics.buttonHeight, alignment: .leading)
                        .background(palette.surface, in: CheinRadius.continuous(CheinRadius.card))
                        .contentShape(CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(.plain)
                .listRowInsets(EdgeInsets(top: CheinFormMetrics.buttonGap, leading: CheinSpace.side, bottom: CheinSpace.sectionTop, trailing: CheinSpace.side))
                .studio2FlowListRow()
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, 0)
            .background(palette.ground.ignoresSafeArea())
            .navigationTitle(store.draft.title.isEmpty ? s2c("未命名故事", "Untitled story").text(lang) : store.draft.title)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if #available(iOS 26.0, *) {
                        Button(role: .close) { dismiss() }
                    } else {
                        Button(s2c("关闭", "Close").text(lang)) { dismiss() }
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { store.undo() } label: { Label(s2c("撤销", "Undo").text(lang), systemImage: "arrow.uturn.backward") }
                        .disabled(!store.canUndo)
                    EditButton()
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { onTestAll() } label: { Label(s2c("试玩全部", "Test all").text(lang), systemImage: "play.fill") }
                }
            }
            .cheinPageColorScheme(.light)
        }
        .cheinOwnsNavigation()
        .presentationDetents([.large])
        .studio2Sheet()
        .cheinMerchantSide()
    }
}

extension View {
    /// A story-flow List row: no system background or separator (the row draws its own card).
    fileprivate func studio2FlowListRow() -> some View {
        listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}

private struct Studio2EditorDash: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}

/// proto `.ch`: a 54 pt rail (numbered disc, the dotted line to the next chapter), the name and place, the forks
/// under it, the grip. The first and last rows round the card's corners, so the rows read as one `.fcard`.
private struct Studio2EditorFlowRowView: View {
    var row: Studio2EditorFlowRow
    var first: Bool
    var last: Bool
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .footnote) private var dot: CGFloat = 26

    /// proto `.n`: the disc sits in the middle of a 66 pt line (`CheinSpace.rowHeight` 62).
    private var discTop: CGFloat { max(0, (CheinSpace.rowHeight - dot) / 2) }
    /// proto `.n` grid: a 54 pt column, the disc 14 pt in.
    private var railWidth: CGFloat { dot + 2 * CheinSpace.bannerInset }
    /// proto `.fcard` padding: 4 pt above the first and below the last chapter.
    private let cardPad: CGFloat = 4

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Spacer(minLength: 0)
                .frame(width: railWidth)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(row.title.isEmpty ? s2c("未命名章节", "Untitled chapter").text(lang) : row.title)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(palette.textPrimary)
                        subline
                            .font(.chein(.footnote))
                            .foregroundStyle(palette.textSecondary)
                    }
                    .padding(.vertical, CheinRadius.xs)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "line.3.horizontal")
                        .foregroundStyle(palette.textTertiary)
                        .frame(width: CheinHit.minimum)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: CheinSpace.rowHeight)
                ForEach(row.forks.indices, id: \.self) { index in
                    forkPair(row.forks[index])
                }
            }
        }
        // The rail is drawn over the row's full height, so the dotted line runs past the forks to the next row.
        .overlay(alignment: .topLeading) { rail }
        .padding(.top, first ? cardPad : 0)
        .padding(.bottom, last ? cardPad : 0)
        .background(palette.surface, in: UnevenRoundedRectangle(
            topLeadingRadius: first ? CheinRadius.card : 0, bottomLeadingRadius: last ? CheinRadius.card : 0,
            bottomTrailingRadius: last ? CheinRadius.card : 0, topTrailingRadius: first ? CheinRadius.card : 0,
            style: .continuous
        ))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(s2c("轻点打开这一章", "Tap to open this chapter").text(lang))
    }

    /// The disc and the dotted line: from the row above into the disc, and from the disc down to the next row.
    private var rail: some View {
        VStack(spacing: 0) {
            dash.frame(height: discTop).opacity(first ? 0 : 1)
            Text("\(row.number)")
                .font(.chein(.footnote, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(row.unfinished ? palette.textSecondary : palette.primaryText)
                .frame(width: dot, height: dot)
                .background(Circle().fill(row.unfinished ? palette.surface : palette.primaryFill))
                .overlay(Circle().strokeBorder(row.unfinished ? palette.strong : Color.clear, lineWidth: 1.5))
            dash.frame(maxHeight: .infinity).opacity(last ? 0 : 1)
        }
        .frame(width: railWidth)
        .frame(maxHeight: .infinity, alignment: .top)
        .accessibilityHidden(true)
    }

    /// proto: a 2 pt line, 3 pt dashes 4 pt apart.
    private var dash: some View {
        Studio2EditorDash()
            .stroke(palette.strong, style: StrokeStyle(lineWidth: 2, dash: [3, 4]))
            .frame(width: 2)
    }

    /// proto `.fork`: two grey cells under the chapter, 8 pt apart, 12 pt from the card's right and bottom.
    private func forkPair(_ branches: [Studio2EditorFlowRow.Branch]) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CheinRadius.xs))
        return layout {
            ForEach(branches.indices, id: \.self) { n in
                let branch = branches[n]
                VStack(alignment: .leading, spacing: 2) {
                    Text(branch.label.isEmpty ? s2c("未命名选项", "Untitled option").text(lang) : branch.label)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                    Text(Studio2EditorFlow.targetLabel(branch.target, en: lang == .en))
                        .font(.chein(.caption))
                        .foregroundStyle(palette.textSecondary)
                }
                .padding(.horizontal, CheinRadius.s)
                .padding(.vertical, CheinFormMetrics.labelTop)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(palette.ground, in: CheinRadius.continuous(CheinRadius.s))
            }
        }
        .padding(.trailing, CheinFormMetrics.fieldGap)
        .padding(.bottom, CheinFormMetrics.fieldGap)
    }

    @ViewBuilder private var subline: some View {
        if let place = row.place {
            Label(lang == .en ? "\(place) · \(row.words) characters" : "\(place) · \(row.words) 字", systemImage: "mappin.and.ellipse")
                .labelStyle(.titleAndIcon)
        } else {
            Text(s2c("未选地点 · 未完成", "No place · Unfinished").text(lang))
        }
    }
}

// MARK: - page parts (children of the page root, so they read the author palette it sets)

/// proto `.studio2-editor`: the white paper behind every state of the page.
private struct Studio2EditorPaper: View {
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        palette.surface.ignoresSafeArea()
    }
}

/// proto `.meta`: story · chapter · count in 12 pt grey, then the save retry and the picture note when they apply.
private struct Studio2EditorMeta: View {
    var photoFailed: Bool
    @EnvironmentObject private var store: Studio2EditorStore
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        HStack(spacing: CheinRadius.xs) {
            let story = store.draft.title.isEmpty ? s2c("未命名故事", "Untitled story").text(lang) : store.draft.title
            let chapter = lang == .en ? "Chapter \(store.chapterIndex + 1)" : "第 \(store.chapterIndex + 1) 章"
            let words = lang == .en ? "\(store.words) characters" : "\(store.words) 字"
            Text([story, chapter, words].joined(separator: " · "))
                .font(.chein(.caption))
                .foregroundStyle(palette.textSecondary)
                .monospacedDigit()
                .contentTransition(.numericText())
            if case .failed = store.saveState {
                Button { store.save() } label: {
                    Label(s2c("保存失败 · 重试", "Save failed · Retry").text(lang), systemImage: "exclamationmark.triangle.fill")
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
            if photoFailed {
                Label(s2c("图片保存失败", "Couldn’t save the picture").text(lang), systemImage: "photo")
                    .font(.chein(.caption))
                    .foregroundStyle(palette.textSecondary)
            }
        }
    }
}

/// proto `.doc.blank`: 开始写 in the placeholder grey over an empty chapter.
private struct Studio2EditorStartHint: View {
    var text: String
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        Text(text)
            .font(.chein(.body))
            .foregroundStyle(palette.placeholder)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// proto `.skl`: a 30 pt title bar (48 %), an 11 pt meta bar (36 %), 16 pt text lines and a 110 pt block, 14 pt
/// apart. Widths are shares of the 362 pt reference column; they shrink on narrower screens.
private struct Studio2EditorSkeleton: View {
    var label: String
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.bannerInset) {
            bar(30, width: 174)
            bar(11, width: 130)
                .padding(.bottom, CheinRadius.xs)
            bar(16)
            bar(16, width: 311)
            bar(16, width: 232)
            CheinRadius.continuous(CheinRadius.m).fill(palette.systemFill).frame(height: 110)
            bar(16)
            bar(16, width: 261)
        }
        .padding(.horizontal, CheinFormMetrics.fieldInset)
        .padding(.top, CheinRadius.xs)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    private func bar(_ height: CGFloat, width: CGFloat = .infinity) -> some View {
        CheinRadius.continuous(CheinRadius.xs)
            .fill(palette.systemFill)
            .frame(maxWidth: width)
            .frame(height: height)
    }
}

#if DEBUG
/// Previews and CheinHost only (never shown with a live provider): the story from the approved phones.
enum Studio2EditorSample {
    static func draft() -> Studio2Draft {
        func text(_ parts: [(String, Bool)], _ style: Studio2Paragraph.Style = .body) -> Studio2Block {
            .text(Studio2Paragraph(style: style, runs: parts.map { part in
                var run = Studio2Run(part.0)
                run.isPlace = part.1
                return run
            }))
        }
        let ids = ["s2e-c1", "s2e-c2", "s2e-c3", "s2e-c4"]
        return Studio2Draft(id: "s2e-sample", title: "雨夜的来信", chapters: [
            Studio2Chapter(id: ids[0], title: "外滩源", place: Studio2Place(name: "外滩源 33 号", latitude: 31.2436, longitude: 121.4905), blocks: [
                text([("雨停的时候，你在 ", false), ("外滩源 33 号", true), (" 门口捡到一封没有署名的信。", false)]),
                text([("钟声响过几下，门就开几扇。", false)], .letter),
                .game(Studio2GameRef(templateID: 101, title: "钟声几下", players: "1–4", minutes: 10)),
                text([("你抬头看向江边。", false)]),
            ]),
            Studio2Chapter(id: ids[1], title: "钟楼下", place: Studio2Place(name: "海关大楼", latitude: 31.2382, longitude: 121.4908), blocks: [
                text([("你在 ", false), ("海关大楼", true), (" 下站定，钟正好敲响。", false)]),
                .fork([Studio2Choice(label: "走进咖啡馆", chapterID: ids[2]), Studio2Choice(label: "沿江继续走", chapterID: ids[3])]),
                text([]),
            ]),
            Studio2Chapter(id: ids[2], title: "靠窗的位子", place: Studio2Place(name: "圆明园路", latitude: 31.2425, longitude: 121.4893), blocks: [
                text([("咖啡馆在拐角。靠窗的位子上，有人留下了一只怀表。", false)]),
                .dialogue(speaker: "周", line: "这封信，本来不是给你的。"),
                text([]),
            ]),
            Studio2Chapter(id: ids[3], title: "外白渡桥", blocks: [text([("桥上的风很大。", false)])]),
        ])
    }
}

#Preview("写") {
    CheinNavigationRoot { Studio2EditorScreen(state: "writing") }
}

#Preview("故事流") {
    CheinNavigationRoot { Studio2EditorScreen(state: "flow") }
}

#Preview("空") {
    CheinNavigationRoot { Studio2EditorScreen(state: "empty") }
}

#Preview("出错") {
    CheinNavigationRoot { Studio2EditorScreen(state: "error") }
}
#endif

#else

/// macOS builds of the package: the editor is an iPhone page.
struct Studio2EditorScreen: View {
    var state: String
    var params: [String: String] = [:]
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L18Cuv(icon: "iphone", title: s2c("故事编辑器", "Story editor"))
            .studio2AuthorSide()
    }
}
#endif
