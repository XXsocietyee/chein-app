import CheinDesign
import CheinRoute
import SwiftUI

// studio2-test (试玩): the author plays their own draft before submitting it.
// HTML: proto/pages/studio2/zz-studio2-test.js · spec handoff/ui2-1222/studio2-phones.html §C.
//
// The page is the player's play page (dark ground, the play kit's question card, hints, verdict and white 提交).
// Two things are added:
// - the test bar (试玩 · 不计分 and the chapter stepper) as the navigation bar's principal item, so it never sits in
//   the Dynamic Island or takes content space;
// - 回到编辑, which is the system back while a run is in progress (a test has nothing to lose: no confirmation).
// Everything happens in `Studio2TestEngine` on the device: nothing is sent and the real location is never read.

/// The account whose drafts this device keeps (`Studio2DraftStore` folder). Registered by the app.
@MainActor
public protocol Studio2TestData: AnyObject {
    /// The signed-in account's identifier, nil when signed out.
    var studio2TestAccountID: String? { get }
}

enum Studio2TestCopy {
    static let title = CheinCopy(zh: "试玩", en: "Test")
    static let notScored = CheinCopy(zh: "不计分", en: "Not scored")
    static let ended = CheinCopy(zh: "已结束", en: "Ended")
    static let clueBook = CheinCopy(zh: "线索册", en: "Clue book")
    static let noClues = CheinCopy(zh: "还没有线索", en: "No clues yet")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let simulate = CheinCopy(zh: "模拟到达", en: "Simulate arrival")
    static let metres = CheinCopy(zh: "米", en: "m")
    static let answerPlaceholder = CheinCopy(zh: "输入答案", en: "Answer")
    static let answer = CheinCopy(zh: "答案", en: "Answer")
    static let answerOnlyHere = CheinCopy(zh: "只在试玩时能看", en: "Only visible in a test")
    static let show = CheinCopy(zh: "显示", en: "Show")
    static let hide = CheinCopy(zh: "隐藏", en: "Hide")
    static let hint = CheinCopy(zh: "看提示", en: "Hint")
    static let moreHint = CheinCopy(zh: "再看一条", en: "Another hint")
    static let submit = CheinCopy(zh: "提交", en: "Submit")
    static let writeFirst = CheinCopy(zh: "先写下答案", en: "Write an answer first")
    static let pickFirst = CheinCopy(zh: "先选一个选项", en: "Pick an option first")
    static let wrong = CheinCopy(zh: "不对", en: "Not quite")
    static let tryAgain = CheinCopy(zh: "再想想", en: "Try again")
    static let opened = CheinCopy(zh: "门开了", en: "The door opens")
    static let read = CheinCopy(zh: "读完了", en: "Chapter read")
    static let nextChapter = CheinCopy(zh: "下一章", en: "Next chapter")
    static let seeResult = CheinCopy(zh: "看结果", en: "See result")
    static let markPassed = CheinCopy(zh: "标记为通过", en: "Mark as passed")
    static let cannotJudgePhoto = CheinCopy(zh: "拍照题试玩时没法判断", en: "Photo steps can't be judged in a test")
    static let cannotJudgeScan = CheinCopy(zh: "扫码题试玩时没法判断", en: "Scan steps can't be judged in a test")
    static let uncheckedPass = CheinCopy(zh: "标记通过 · 未核对", en: "Marked passed · unchecked")
    static let photo = CheinCopy(zh: "图片", en: "Picture")
    static let playAgain = CheinCopy(zh: "再玩一遍", en: "Play again")
    static let backToEdit = CheinCopy(zh: "回到编辑", en: "Back to editing")
    static let toFix = CheinCopy(zh: "要补的", en: "To fix")
    static let passed = CheinCopy(zh: "走通的", en: "Played through")
    static let fix = CheinCopy(zh: "去补", en: "Fix")
    static let chaptersPassed = CheinCopy(zh: "章节走通", en: "chapters")
    static let routeKm = CheinCopy(zh: "公里路线", en: "km route")
    static let minutes = CheinCopy(zh: "分钟", en: "min")
    static let allClear = CheinCopy(zh: "都走通了\n可以提交", en: "All clear\nReady to submit")
    static let noChapters = CheinCopy(zh: "还没有章节", en: "No chapters yet")
    static let unreadable = CheinCopy(zh: "读不出这份草稿", en: "Can't read this draft")
    static let retry = CheinCopy(zh: "重试", en: "Retry")
    static let signedOut = CheinCopy(zh: "登录后试玩", en: "Sign in to test")
    static let signIn = CheinCopy(zh: "登录", en: "Sign in")
    static let missingDraft = CheinCopy(zh: "找不到这份草稿", en: "Draft not found")
    static let chapters = CheinCopy(zh: "章节", en: "Chapters")

    static func issue(_ issue: Studio2TestIssue) -> CheinCopy {
        switch issue {
        case .noPlace: CheinCopy(zh: "没有选地点", en: "No place")
        case .noText: CheinCopy(zh: "正文没写完", en: "Text unfinished")
        case .puzzleNoQuestion: CheinCopy(zh: "谜题没有问题", en: "Puzzle has no question")
        case .puzzleNoAnswer: CheinCopy(zh: "谜题没有答案", en: "Puzzle has no answer")
        case .forkNowhere: CheinCopy(zh: "分支没有去处", en: "A choice leads nowhere")
        case .unreachable: CheinCopy(zh: "没有路走到这一章", en: "No way to reach it")
        }
    }

    static func chapter(_ n: Int) -> CheinCopy { CheinCopy(zh: "第 \(n) 章", en: "Chapter \(n)") }
    static func walkTo(_ place: String) -> CheinCopy { CheinCopy(zh: "走到\(place)", en: "Walk to \(place)") }
    static func arrivalArea(_ radius: Int, _ n: Int) -> CheinCopy {
        CheinCopy(zh: "进入 \(radius) 米范围，第 \(n) 章打开", en: "Within \(radius) m, chapter \(n) opens")
    }
    static func distanceLeft(_ m: Int) -> CheinCopy { CheinCopy(zh: "还有 \(m) 米", en: "\(m) m to go") }
    static func arrived(_ place: String, _ n: Int) -> CheinCopy {
        CheinCopy(zh: "到达\(place)，第 \(n) 章打开", en: "Arrived at \(place), chapter \(n) opens")
    }
    static func maxPoints(_ p: Int) -> CheinCopy { CheinCopy(zh: "当前最高 \(p) 解谜分", en: "Up to \(p) puzzle points") }
    static func points(_ p: Int) -> CheinCopy { CheinCopy(zh: "+\(p) 解谜分", en: "+\(p) puzzle points") }
    static func hintsSeen(_ n: Int) -> CheinCopy { CheinCopy(zh: "看了 \(n) 条提示", en: "\(n) hint\(n == 1 ? "" : "s") used") }
    static func wrongTimes(_ n: Int) -> CheinCopy { CheinCopy(zh: "答错 \(n) 次", en: "\(n) wrong") }
    static let firstTry = CheinCopy(zh: "一次答对", en: "First try")
    static let noPuzzle = CheinCopy(zh: "没有谜题", en: "No puzzle")
    static func minutesValue(_ n: Int) -> CheinCopy { CheinCopy(zh: "\(n) 分钟", en: "\(n) min") }
    static func stillToFix(_ n: Int) -> CheinCopy {
        let zh = ["", "一", "两", "三", "四", "五", "六", "七", "八", "九", "十"]
        let count = n < zh.count ? zh[n] : " \(n) "
        return CheinCopy(zh: "还差\(count)章\n就能提交", en: "\(n) chapter\(n == 1 ? "" : "s") to go\nbefore submitting")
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
                .sheet(isPresented: $cluesShown) {
                    Studio2TestClueBook(clues: engine?.clues ?? [])
                }
        }
        .task(id: session.params["draftID"] ?? session.state) { await read() }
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
            guard let account = CheinData.resolve((any Studio2TestData).self)?.studio2TestAccountID else {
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
        case .story, .solved, .choosing:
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

/// The chapter in the 线索册 sheet look: the text, then the play kit's question card.
struct Studio2TestStory: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @Binding var engine: Studio2TestEngine
    @Binding var cluesShown: Bool
    @State private var answer = ""
    @State private var picked: String?
    /// The option that was last submitted: only it can carry the wrong mark.
    @State private var submitted: String?
    @State private var answerShown = false
    @State private var wrongTick = 0
    @State private var solvedTick = 0

    @ViewBuilder var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                header
                PlayCard {
                    blocks
                    if let puzzle = engine.puzzle {
                        question(puzzle)
                    }
                }
                if let puzzle = engine.puzzle, puzzle.kind == .text || puzzle.kind == .choice, engine.phase == .story {
                    answerRow(puzzle)
                }
                if engine.phase == .solved {
                    verdict
                }
                if engine.phase == .choosing || (engine.phase == .story && engine.puzzle == nil && engine.fork != nil) {
                    forkChoices
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop)
            .animation(CheinMotion.push, value: engine.hintsShown)
            .animation(CheinMotion.pop, value: engine.phase)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { bottom }
        .cheinHaptic(.error, trigger: wrongTick)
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

    @ViewBuilder private func question(_ puzzle: Studio2Puzzle) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            switch puzzle.kind {
            case .text:
                KitHead(kicker: "文字问答", title: puzzle.question, system: "bubble.left")
                if engine.phase == .story {
                    CheinField(Studio2TestCopy.answerPlaceholder.text(lang), text: $answer)
                        .accessibilityLabel(Text(Studio2TestCopy.answer.text(lang)))
                        .onSubmit(send)
                }
            case .choice:
                KitHead(kicker: "选项问答", title: puzzle.question, system: "bubble.left")
                ForEach(Array(puzzle.options.enumerated()), id: \.offset) { index, option in
                    FidAOption(label: option, badge: index < 26 ? String(UnicodeScalar(UInt8(65 + index))) : nil, mark: mark(option)) {
                        guard engine.phase == .story else { return }
                        picked = option
                    }
                }
            case .photo, .scan:
                KitHead(kicker: puzzle.kind == .photo ? "拍照打卡" : "扫码参与", title: puzzle.question, system: puzzle.kind == .photo ? "camera" : "qrcode.viewfinder")
                Txt(copy: puzzle.kind == .photo ? Studio2TestCopy.cannotJudgePhoto : Studio2TestCopy.cannotJudgeScan, style: .footnote, role: .tertiary)
            }
            if engine.phase == .story, engine.lastAnswerWrong {
                // The play kit's verdict, as a player sees it; the run stays on this chapter.
                KitVerdict(ok: false, title: Studio2TestCopy.wrong.zh, titleEn: Studio2TestCopy.wrong.en, bodyText: Studio2TestCopy.tryAgain.zh, bodyEn: Studio2TestCopy.tryAgain.en, onContinue: {})
                    .id(engine.wrongAnswers)
            }
            if engine.phase == .story, puzzle.kind == .text || puzzle.kind == .choice {
                ForEach(Array(engine.shownHints.enumerated()), id: \.offset) { index, hint in
                    FidAHint(text: "提示 \(index + 1)/\(puzzle.hints.count)　\(hint)", en: "Hint \(index + 1)/\(puzzle.hints.count)  \(hint)")
                }
                hintRow(puzzle)
            }
        }
    }

    private func mark(_ option: String) -> FidAOptionMark {
        guard picked == option else { return .idle }
        if engine.phase == .solved { return .correct }
        return engine.lastAnswerWrong && submitted == option ? .wrong : .selected
    }

    private func hintRow(_ puzzle: Studio2Puzzle) -> some View {
        HStack(spacing: CheinSpace.cardGap) {
            if engine.hasMoreHints {
                Tap(action: { engine.revealHint() }, haptic: .light) {
                    Text((engine.hintsShown == 0 ? Studio2TestCopy.hint : Studio2TestCopy.moreHint).text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .underline()
                        .frame(minHeight: CheinHit.minimum, alignment: .leading)
                        .contentShape(Rectangle())
                }
            }
            Spacer(minLength: 0)
            Txt(copy: Studio2TestCopy.maxPoints(engine.maxPoints), style: .footnote, role: .tertiary, align: .trailing)
        }
        .frame(minHeight: CheinHit.minimum)
    }

    /// Covered because a test may show it.
    private func answerRow(_ puzzle: Studio2Puzzle) -> some View {
        HStack(spacing: CheinSpace.cardGap) {
            Image(systemName: "eye")
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textTertiary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                Txt(copy: Studio2TestCopy.answer, weight: .semibold)
                if answerShown {
                    Txt(puzzle.answers.filter { !$0.isEmpty }.joined(separator: " · "), weight: .semibold)
                } else {
                    Txt(copy: Studio2TestCopy.answerOnlyHere, style: .footnote, role: .tertiary)
                }
            }
            Spacer(minLength: 0)
            Tap(action: { answerShown.toggle() }, haptic: .selection) {
                Text((answerShown ? Studio2TestCopy.hide : Studio2TestCopy.show).text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.cardGap)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.raised, in: Capsule())
            }
            .accessibilityLabel(Text("\((answerShown ? Studio2TestCopy.hide : Studio2TestCopy.show).text(lang))\(Studio2TestCopy.answer.text(lang))"))
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    @ViewBuilder private var verdict: some View {
        // The play kit's verdict; its button leaves the chapter.
        KitVerdict(
            ok: true,
            title: (engine.puzzle == nil ? Studio2TestCopy.read : Studio2TestCopy.opened).zh,
            titleEn: (engine.puzzle == nil ? Studio2TestCopy.read : Studio2TestCopy.opened).en,
            bodyText: engine.unchecked ? Studio2TestCopy.uncheckedPass.zh : "",
            bodyEn: engine.unchecked ? Studio2TestCopy.uncheckedPass.en : nil,
            points: Studio2TestCopy.points(engine.maxPoints).text(lang),
            reward: !engine.unchecked,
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
                    PButton(choice.label.isEmpty ? "选项 \(index + 1)" : choice.label, kind: index == 0 ? .primary : .secondary, haptic: .selection) {
                        engine.choose(index)
                    }
                }
            }
        }
    }

    @ViewBuilder private var bottom: some View {
        if engine.phase == .story {
            Group {
                if let puzzle = engine.puzzle {
                    if engine.needsMark {
                        PButton(Studio2TestCopy.markPassed.zh, en: Studio2TestCopy.markPassed.en) {
                            engine.markPassed()
                            solvedTick += 1
                        }
                    } else {
                        PButton(Studio2TestCopy.submit.zh, en: Studio2TestCopy.submit.en) {
                            if puzzle.kind == .choice { pick() } else { send() }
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

    private func send() {
        guard engine.phase == .story else { return }
        guard !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            session.report(Studio2TestCopy.writeFirst, haptic: .warning)
            return
        }
        if engine.submit(answer) { solvedTick += 1 } else { wrongTick += 1 }
    }

    private func pick() {
        guard let picked else {
            session.report(Studio2TestCopy.pickFirst, haptic: .warning)
            return
        }
        submitted = picked
        if engine.submit(picked) { solvedTick += 1 } else { wrongTick += 1 }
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
            (Text(speaker).fontWeight(.semibold).foregroundStyle(CheinColor.textPrimary) + Text("：\(line)"))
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
        case .placeGate, .puzzle, .fork:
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
        CheinNavigationRoot {
            List {
                if clues.isEmpty {
                    Txt(copy: Studio2TestCopy.noClues, role: .secondary)
                } else {
                    ForEach(Array(clues.enumerated()), id: \.offset) { _, clue in
                        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                            Txt(clue.title, weight: .semibold)
                            Txt(clue.body, style: .footnote, role: .secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .cheinListSkin()
            .navigationTitle(Studio2TestCopy.clueBook.text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Studio2TestCopy.close.text(lang)) { dismiss() }
                }
            }
        }
        .cheinOwnsNavigation()
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
