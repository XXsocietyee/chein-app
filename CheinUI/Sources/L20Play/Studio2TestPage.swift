import CheinDesign
import CheinRoute
import SwiftUI

// studio2-test (试玩): the author plays their own draft before submitting it.
// HTML: proto/pages/studio2/zz-studio2-test.js · spec handoff/ui2-1222/studio2-phones.html §C.
//
// The page is the player's play page (dark ground, the chapter text, the gameplay card, verdict and white button).
// A story never edits a gameplay template (owner, 22 Dec): a chapter's template shows its card with 开始, then
// 完成 or 跳过. The template itself is played in the games section.
// Two things are added:
// - the test bar (试玩 · 不计分 and the chapter stepper) as the navigation bar's principal item, so it never sits in
//   the Dynamic Island or takes content space;
// - 回到编辑, beside 模拟到达 under the map as in the HTML and as the system back while a run is in progress (a test
//   has nothing to lose: no confirmation).
// Everything happens in `Studio2TestEngine` on the device: nothing is sent and the real location is never read.

enum Studio2TestCopy {
    static let title = CheinCopy(zh: "试玩", en: "Test")
    static let notScored = CheinCopy(zh: "不计分", en: "Not scored")
    static let ended = CheinCopy(zh: "已结束", en: "Ended")
    static let clueBook = CheinCopy(zh: "线索册", en: "Clue book")
    static let noClues = CheinCopy(zh: "暂无线索", en: "No clues")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let simulate = CheinCopy(zh: "模拟到达", en: "Simulate arrival")
    static let metres = CheinCopy(zh: "米", en: "m")
    static let start = CheinCopy(zh: "开始", en: "Start")
    static let complete = CheinCopy(zh: "完成", en: "Done")
    static let skip = CheinCopy(zh: "跳过", en: "Skip")
    static let completed = CheinCopy(zh: "已完成", en: "Completed")
    static let skippedWord = CheinCopy(zh: "已跳过", en: "Skipped")
    static let gameplay = CheinCopy(zh: "玩法", en: "Gameplay")
    static let read = CheinCopy(zh: "已读完", en: "Finished")
    static let nextChapter = CheinCopy(zh: "下一章", en: "Next chapter")
    static let seeResult = CheinCopy(zh: "查看结果", en: "View result")
    static let photo = CheinCopy(zh: "图片", en: "Picture")
    static let playAgain = CheinCopy(zh: "重新试玩", en: "Test again")
    static let backToEdit = CheinCopy(zh: "回到编辑", en: "Back to editing")
    static let toFix = CheinCopy(zh: "待完善", en: "To fix")
    static let passed = CheinCopy(zh: "已通过", en: "Passed")
    static let fix = CheinCopy(zh: "编辑", en: "Edit")
    static let chaptersPassed = CheinCopy(zh: "章节通过", en: "chapters passed")
    static let routeKm = CheinCopy(zh: "公里路线", en: "km route")
    static let minutes = CheinCopy(zh: "分钟", en: "min")
    static let allClear = CheinCopy(zh: "全部通过\n可以提交", en: "All passed\nReady to submit")
    static let noChapters = CheinCopy(zh: "暂无章节", en: "No chapters")
    static let unreadable = CheinCopy(zh: "加载失败", en: "Couldn't load")
    static let retry = CheinCopy(zh: "重试", en: "Retry")
    static let signedOut = CheinCopy(zh: "登录后试玩", en: "Sign in to test")
    static let signIn = CheinCopy(zh: "登录", en: "Sign in")
    static let missingDraft = CheinCopy(zh: "未找到草稿", en: "Draft not found")
    static let chapters = CheinCopy(zh: "章节", en: "Chapters")

    static func issue(_ issue: Studio2TestIssue) -> CheinCopy {
        switch issue {
        case .noPlace: CheinCopy(zh: "未选地点", en: "No place")
        case .noText: CheinCopy(zh: "正文未完成", en: "Text unfinished")
        case .forkNowhere: CheinCopy(zh: "分支未连接", en: "Choice not linked")
        case .unreachable: CheinCopy(zh: "章节无法到达", en: "Chapter can't be reached")
        }
    }

    static func chapter(_ n: Int) -> CheinCopy { CheinCopy(zh: "第 \(n) 章", en: "Chapter \(n)") }
    static func walkTo(_ place: String) -> CheinCopy { CheinCopy(zh: "前往\(place)", en: "Go to \(place)") }
    static func distanceLeft(_ m: Int) -> CheinCopy { CheinCopy(zh: "剩余 \(m) 米", en: "\(m) m left") }
    static func arrived(_ place: String) -> CheinCopy { CheinCopy(zh: "已到达\(place)", en: "Arrived at \(place)") }
    static let noGame = CheinCopy(zh: "无玩法", en: "No gameplay")
    static func minutesValue(_ n: Int) -> CheinCopy { CheinCopy(zh: "\(n) 分钟", en: "\(n) min") }
    static func stillToFix(_ n: Int) -> CheinCopy {
        CheinCopy(zh: "剩余 \(n) 章\n待完善", en: "\(n) chapter\(n == 1 ? "" : "s")\nto fix")
    }
    static func stepper(_ current: Int, _ total: Int) -> CheinCopy {
        CheinCopy(zh: "第 \(current) 章，共 \(total) 章", en: "Chapter \(current) of \(total)")
    }
}

/// What the page is showing before (or instead of) a run.
enum Studio2TestLoad: Equatable {
    case loading
    case signedOut
    case missing
    case failed
    case ready
}

struct Studio2TestPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @State private var load: Studio2TestLoad = .loading
    @State private var engine: Studio2TestEngine?
    @State private var cluesShown = false

    @ViewBuilder var body: some View {
        CheinNavigationRoot {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(CheinColor.ground.ignoresSafeArea())
                .toolbar {
                    ToolbarItem(placement: .navigation) {
                        // Draws nothing where the system shows its back (R1); otherwise the house back.
                        CheinBackButton { session.back() }
                    }
                    ToolbarItem(placement: .principal) {
                        Studio2TestBar(engine: engine, load: load) { index in
                            engine?.jump(to: index)
                        }
                    }
                }
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                // The kit's medium sheet, as tall as the clues (`cheinSheetBody`), scrolling past the large height.
                .cheinSheet(isPresented: $cluesShown) {
                    Studio2TestClueBook(clues: engine?.clues ?? [])
                }
        }
        .task(id: session.params["draftID"] ?? session.state) { await read() }
        .onAppear { Studio2TestReturn.clear() }
    }

    @ViewBuilder private var content: some View {
        switch load {
        case .loading:
            StateSkeleton(kind: .cards(2))
                .padding(.top, CheinSpace.cardGap)
        case .signedOut:
            StateBox(system: "person", title: Studio2TestCopy.signedOut.text(lang), action: Studio2TestCopy.signIn.text(lang)) {
                session.open(CheinLink.to("login"))
            }
        case .missing:
            StateBox(system: "doc.questionmark", title: Studio2TestCopy.missingDraft.text(lang), action: Studio2TestCopy.backToEdit.text(lang)) { session.back() }
        case .failed:
            StateBox(system: "exclamationmark.triangle", title: Studio2TestCopy.unreadable.text(lang), action: Studio2TestCopy.retry.text(lang)) {
                Task { await read() }
            }
        case .ready:
            if let engine, !engine.isEmpty {
                Studio2TestRun(engine: Binding(get: { self.engine ?? engine }, set: { self.engine = $0 }), cluesShown: $cluesShown)
            } else {
                StateBox(system: "text.page", title: Studio2TestCopy.noChapters.text(lang), action: Studio2TestCopy.backToEdit.text(lang)) { session.back() }
            }
        }
    }

    /// Reads the draft from this device's store. The file is never changed or deleted here.
    @MainActor private func read() async {
        load = .loading
        if let draftID = session.params["draftID"], !draftID.isEmpty {
            // The one account source for every studio2 page (`Studio2Account.swift`); this page never reads the location.
            guard let account = CheinData.resolve(Studio2Account.self)?.id() else {
                load = .signedOut
                return
            }
            do {
                let store = try Studio2DraftStore(accountID: account)
                guard let draft = try store.load(draftID) else {
                    load = .missing
                    return
                }
                engine = Studio2TestEngine(draft: draft, startAt: session.params["chapterID"])
                load = .ready
            } catch {
                load = .failed
            }
            return
        }
        #if DEBUG
        if CheinData.samplesAllowed {
            let sample = Studio2TestSample.run(for: session.state)
            engine = sample.engine
            load = sample.load
            return
        }
        #endif
        load = .missing
    }
}

/// The test bar: 试玩 · 不计分 and the chapter stepper (current = long capsule, passed = white dot).
/// The stepper is one menu so every chapter is a 44 pt target and VoiceOver reads it as one control.
struct Studio2TestBar: View {
    @Environment(\.cheinLang) private var lang
    let engine: Studio2TestEngine?
    let load: Studio2TestLoad
    let jump: (Int) -> Void

    @ViewBuilder var body: some View {
        HStack(spacing: CheinRadius.s) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs / 2) {
                Text(Studio2TestCopy.title.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text((ended ? Studio2TestCopy.ended : Studio2TestCopy.notScored).text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .accessibilityElement(children: .combine)
            if let engine, !engine.isEmpty, load == .ready {
                Menu {
                    ForEach(Array(engine.draft.chapters.enumerated()), id: \.offset) { index, chapter in
                        let title = Studio2TestCopy.chapter(index + 1).text(lang) + " · " + Studio2TestRun.name(of: chapter, index: index, lang: lang)
                        let symbol = engine.isPassed(index) ? "checkmark.circle.fill" : (index == engine.index && !ended ? "circle.inset.filled" : "circle")
                        Button {
                            jump(index)
                        } label: {
                            Label(title, systemImage: symbol)
                        }
                        .disabled(ended)
                    }
                } label: {
                    stepper(engine)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Text(Studio2TestCopy.chapters.text(lang)))
                .accessibilityValue(Text(Studio2TestCopy.stepper(engine.index + 1, engine.draft.chapters.count).text(lang)))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinHit.minimum)
        .background(CheinColor.surface, in: Capsule())
        // A navigation bar item does not grow past the bar: capped like the system's own bar items, and the large
        // content viewer shows it at the accessibility sizes.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        #if os(iOS)
        .accessibilityShowsLargeContentViewer()
        #endif
    }

    private var ended: Bool { engine?.phase == .finished }

    /// Dots up to `dotLimit` chapters; past that a row of dots outgrows the navigation bar, so 3 / 24.
    @ViewBuilder private func stepper(_ engine: Studio2TestEngine) -> some View {
        if engine.draft.chapters.count > Studio2TestMeasure.dotLimit {
            Text(verbatim: "\(engine.index + 1) / \(engine.draft.chapters.count)")
                .font(.chein(.footnote, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
        } else {
            dots(engine)
        }
    }

    private func dots(_ engine: Studio2TestEngine) -> some View {
        HStack(spacing: CheinRadius.xs * 0.75) {
            ForEach(engine.draft.chapters.indices, id: \.self) { index in
                let current = index == engine.index && !ended
                Capsule()
                    .fill(current || engine.isPassed(index) ? CheinColor.textPrimary : CheinColor.strong)
                    .frame(width: current ? Studio2TestMeasure.currentDot : Studio2TestMeasure.dot, height: Studio2TestMeasure.dot)
            }
        }
        .animation(CheinMotion.push, value: engine.index)
    }
}

enum Studio2TestMeasure {
    static let dot: CGFloat = 8
    static let currentDot: CGFloat = 26
    static let dotLimit = 9
    static let gateDistance: CGFloat = 68
    static let mapHeight: CGFloat = CheinSpace.rowHeight * 7
    static let walk: Duration = .milliseconds(1900)
    static let walkSteps = 38
}

/// One run: gate, story, verdict, fork, report.
struct Studio2TestRun: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @Binding var engine: Studio2TestEngine
    @Binding var cluesShown: Bool

    @ViewBuilder var body: some View {
        switch engine.phase {
        case .gate, .walking:
            // A new identity on every entry, also when the same chapter is picked again: no walk state carries over.
            Studio2TestGate(engine: $engine)
                .id(engine.entry)
        case .story, .playing, .solved, .choosing:
            Studio2TestStory(engine: $engine, cluesShown: $cluesShown)
                .id(engine.entry)
        case .finished:
            Studio2TestReportView(engine: $engine)
        }
    }

    static func name(of chapter: Studio2Chapter, index: Int, lang: CheinLang) -> String {
        if !chapter.title.isEmpty { return chapter.title }
        if let place = chapter.place, !place.name.isEmpty { return place.name }
        return Studio2TestCopy.chapter(index + 1).text(lang)
    }
}

/// The chapter in the 线索册 sheet look: the text, then the chapter's gameplay card.
struct Studio2TestStory: View {
    @Environment(\.cheinLang) private var lang
    @Binding var engine: Studio2TestEngine
    @Binding var cluesShown: Bool
    @State private var solvedTick = 0

    @ViewBuilder var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                header
                PlayCard {
                    blocks
                    if let game = engine.game {
                        gameCard(game)
                    }
                }
                if engine.phase == .solved {
                    verdict
                }
                if engine.phase == .choosing || (engine.phase == .story && engine.game == nil && engine.fork != nil) {
                    forkChoices
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop)
            .animation(CheinMotion.pop, value: engine.phase)
        }
        .safeAreaInset(edge: .bottom) { bottom }
        .cheinHaptic(.success, trigger: solvedTick)
    }

    private var header: some View {
        HStack(spacing: CheinSpace.cardGap) {
            if let chapter = engine.chapter {
                Txt(Studio2TestRun.name(of: chapter, index: engine.index, lang: lang), style: .title3, weight: .bold)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 0)
            Tap(action: { cluesShown = true }, haptic: .selection) {
                Text(Studio2TestCopy.clueBook.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinRadius.s)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.surface, in: Capsule())
            }
            .accessibilityValue(Text("\(engine.clues.count)"))
        }
        .padding(.top, CheinRadius.s)
    }

    @ViewBuilder private var blocks: some View {
        if let chapter = engine.chapter {
            ForEach(Array(chapter.blocks.enumerated()), id: \.offset) { _, block in
                Studio2TestBlock(block: block)
            }
        }
    }

    /// The template's card: name and 人数 · 时长. The template's own questions are not shown or edited here.
    private func gameCard(_ game: Studio2GameRef) -> some View {
        HStack(spacing: CheinRadius.s) {
            Image(systemName: "gamecontroller")
                .font(.chein(.title3))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.s))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Txt(copy: Studio2TestCopy.gameplay, style: .caption, role: .secondary)
                Txt(game.title, weight: .semibold)
                let detail = Self.detail(game, en: lang == .en)
                if !detail.isEmpty {
                    Txt(detail, style: .footnote, role: .secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(CheinRadius.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .accessibilityElement(children: .combine)
    }

    /// `2–4 人 · 20 分钟`, each part only when known (the same words as the editor's card).
    static func detail(_ game: Studio2GameRef, en: Bool) -> String {
        var parts: [String] = []
        if let players = game.players?.trimmingCharacters(in: .whitespaces), !players.isEmpty {
            parts.append(en ? "\(players) players" : "\(players) 人")
        }
        if let minutes = game.minutes, minutes > 0 {
            parts.append(en ? "\(minutes) min" : "\(minutes) 分钟")
        }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder private var verdict: some View {
        // The play kit's verdict; its button leaves the chapter. No points: a test is not scored.
        let title: CheinCopy = engine.game == nil ? Studio2TestCopy.read : (engine.skipped ? Studio2TestCopy.skippedWord : Studio2TestCopy.completed)
        KitVerdict(
            ok: true,
            title: title.zh,
            titleEn: title.en,
            bodyText: "",
            reward: false,
            nextTitle: nextTitle.text(lang),
            onContinue: { engine.advance() }
        )
    }

    private var nextTitle: CheinCopy {
        if engine.fork != nil { return Studio2TestCopy.nextChapter }
        return engine.hasNext ? Studio2TestCopy.nextChapter : Studio2TestCopy.seeResult
    }

    @ViewBuilder private var forkChoices: some View {
        if let fork = engine.fork {
            VStack(spacing: CheinSpace.cardGap / 2) {
                ForEach(Array(fork.enumerated()), id: \.offset) { index, choice in
                    PButton(choice.label.isEmpty ? "选项 \(index + 1)" : choice.label, en: choice.label.isEmpty ? "Option \(index + 1)" : choice.label,
                            kind: index == 0 ? .primary : .secondary, haptic: .selection) {
                        engine.choose(index)
                    }
                }
            }
        }
    }

    @ViewBuilder private var bottom: some View {
        if engine.phase == .story || engine.phase == .playing {
            Group {
                if engine.game != nil {
                    if engine.phase == .story {
                        PButton(Studio2TestCopy.start.zh, en: Studio2TestCopy.start.en) { engine.startGame() }
                    } else {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: CheinRadius.xs) { gameButtons }
                            VStack(spacing: CheinRadius.xs) { gameButtons }
                        }
                    }
                } else if engine.fork == nil {
                    PButton((engine.hasNext ? Studio2TestCopy.nextChapter : Studio2TestCopy.seeResult).zh,
                            en: (engine.hasNext ? Studio2TestCopy.nextChapter : Studio2TestCopy.seeResult).en) {
                        engine.advance()
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.xs)
        }
    }

    @ViewBuilder private var gameButtons: some View {
        PButton(Studio2TestCopy.skip.zh, en: Studio2TestCopy.skip.en, kind: .secondary, haptic: .light) {
            engine.skipGame()
        }
        PButton(Studio2TestCopy.complete.zh, en: Studio2TestCopy.complete.en) {
            engine.completeGame()
            solvedTick += 1
        }
    }
}

/// One block of the chapter text, in reading order.
struct Studio2TestBlock: View {
    @Environment(\.cheinLang) private var lang
    let block: Studio2Block

    @ViewBuilder var body: some View {
        switch block {
        case .text(let paragraph):
            let text = paragraph.runs.map(\.text).joined()
            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                paragraphView(paragraph)
            }
        case .dialogue(let speaker, let line):
            (Text(speaker).fontWeight(.semibold).foregroundStyle(CheinColor.textPrimary) + Text(lang == .en ? ": \(line)" : "：\(line)"))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        case .clue(let title, _):
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "doc.text")
                    .accessibilityHidden(true)
                Text(title).fontWeight(.semibold)
            }
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(CheinRadius.s)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.s))
            .accessibilityElement(children: .combine)
        case .image(_, let caption):
            // The draft's media folder has no reader in Studio2DraftStore yet (see the PR's Needs from the draft).
            Label(caption.isEmpty ? Studio2TestCopy.photo.text(lang) : caption, systemImage: "photo")
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2)
                .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.m))
        case .puzzle(let puzzle):
            // Saved before 22 Dec: read as its question; nothing writes a puzzle any more.
            if !puzzle.question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Txt(puzzle.question, style: .subhead, role: .secondary)
            }
        case .placeGate, .fork, .game:
            // The gameplay card is drawn under the text (`Studio2TestStory.gameCard`).
            EmptyView()
        }
    }

    private func paragraphView(_ paragraph: Studio2Paragraph) -> some View {
        paragraph.runs.reduce(Text("")) { line, run in
            var piece = Text(run.text)
            if run.bold { piece = piece.bold() }
            if run.italic { piece = piece.italic() }
            if run.underline { piece = piece.underline() }
            if run.strikethrough { piece = piece.strikethrough() }
            return line + piece
        }
        .font(.chein(style(paragraph.style), weight: paragraph.style == .heading || paragraph.style == .subheading ? .bold : nil))
        .italic(paragraph.style == .narration)
        .foregroundStyle(paragraph.style == .heading || paragraph.style == .subheading ? CheinColor.textPrimary : CheinColor.textSecondary)
        .lineSpacing(CheinRadius.xs / 2)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func style(_ style: Studio2Paragraph.Style) -> CheinTextStyle {
        switch style {
        case .heading: .title3
        case .subheading: .body
        case .body, .narration, .letter: .subhead
        }
    }
}

/// 线索册: the clues this run has collected. Close at the leading edge (R3).
struct Studio2TestClueBook: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    let clues: [Studio2TestClue]

    @ViewBuilder var body: some View {
        CheinSheetRoot {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                if clues.isEmpty {
                    Txt(copy: Studio2TestCopy.noClues, role: .secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ForEach(Array(clues.enumerated()), id: \.offset) { _, clue in
                        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                            Txt(clue.title, weight: .semibold)
                            Txt(clue.body, style: .footnote, role: .secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
            .cheinSheetBody()
            .cheinSheetBar(Studio2TestCopy.clueBook.text(lang)) { dismiss() }
        }
    }
}
