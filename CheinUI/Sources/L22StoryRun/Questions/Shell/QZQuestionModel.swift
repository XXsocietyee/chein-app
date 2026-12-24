import Observation
import SRCore
import SRQuestions
import SwiftUI

/// 外壳要主机做的事。外壳自己不联网、不震动、不管返回。
public struct QZQuestionHost {
    /// 把这一份交给服务器。同一个 `request.id` 会再来一次，服务器要认得是同一次。
    public var submit: (QZSession.Request) async -> QZSubmitResult
    public var hint: () async -> String?
    public var feel: (FeelCue) -> Void
    /// true：正在拖，锁住左边缘返回。
    public var lockBack: (Bool) -> Void
    /// 故事里的字先藏哪些：它们正在外壳里变成题，或者正收回去。
    public var hideStory: (QZStoryVeil) -> Void
    /// 点了「继续」：故事在底下先换成做完的样子，记号才量得到。
    public var kept: (QZPayload) -> Void
    /// 接着问：做完的那颗记号在屏幕哪里。故事先停稳再答；没有就原地淡出。
    public var slot: () async -> CGRect?
    /// 按了返回，字都收回去了。
    public var returned: () -> Void
    public var finished: (QZFinished) -> Void
    /// 整屏的底换了颜色：返回按钮用 `ink`，状态栏看 `flipsStatusBar`。nil 是换回主题自己的。
    public var barColors: (QZBarColors?) -> Void
    /// 题的画面 3 秒还没准备好，只叫一次。主机收掉这一层，换现有的画面；没送到的那份还在本机。
    public var failed: () -> Void

    public init(submit: @escaping (QZSession.Request) async -> QZSubmitResult, hint: @escaping () async -> String? = { nil },
                feel: @escaping (FeelCue) -> Void = { _ in }, lockBack: @escaping (Bool) -> Void = { _ in },
                hideStory: @escaping (QZStoryVeil) -> Void = { _ in }, kept: @escaping (QZPayload) -> Void = { _ in }, slot: @escaping () async -> CGRect? = { nil }, returned: @escaping () -> Void = {},
                finished: @escaping (QZFinished) -> Void = { _ in },
                barColors: @escaping (QZBarColors?) -> Void = { _ in }, failed: @escaping () -> Void = {}) {
        self.submit = submit; self.hint = hint; self.feel = feel; self.lockBack = lockBack
        self.hideStory = hideStory; self.kept = kept; self.slot = slot; self.returned = returned; self.finished = finished
        self.barColors = barColors; self.failed = failed
    }
}

/// 看得见的后果，画由 app-dice 组的 `SRFeelOverlay` 负责。
public enum QZShellFeel: Equatable, Sendable {
    /// 答错：掉一颗心。扣不扣、剩几颗以服务器为准。
    case missed(misses: Int)
    /// 一次答对：得一颗星。
    case star
}

@MainActor @Observable
final class QZQuestionModel {
    private(set) var shell: QZShell
    private(set) var visit: QZPetVisit?
    private(set) var petIsIn = false
    private(set) var petSpeaks = false
    private(set) var feelNow: QZShellFeel?
    /// 答错几次，整道题就抖几次；心碎的那一会儿题面退到两成。
    private(set) var shakes = 0
    private(set) var isHushed = false
    /// 句号的「提示」等几个圆排好了才出来，别的题一开始就在。
    private(set) var isHintOpen = true
    /// 字开始变成题的时刻；变完了是 nil。
    private(set) var entranceStart: Date?
    /// 圆形句号现在是哪一张底；别的题一直是 nil。
    private(set) var tint = QZShellTint()
    /// 到点要重画的（反馈该出来了、冷却到了）。
    private(set) var now = QZQuestionModel.clock()

    @ObservationIgnored var host: QZQuestionHost
    @ObservationIgnored var hearts: Int?
    @ObservationIgnored var context = QZContext(look: .stardust) { didSet { if shell.look != context.look { shell.look = context.look } } }
    @ObservationIgnored var layout = QZShellLayout()
    /// 回应最后一行的底边，宠物据此决定站哪。
    @ObservationIgnored var replyBottom: Double?
    /// 字放大了几倍，宠物的话要按它算放不放得下。
    @ObservationIgnored var textScale = 1.0
    /// 剧情选择停好以后，屏幕上要读的每一行字在哪。
    @ObservationIgnored var storyLines: [QZRect] = []
    /// 题面底下那句话要题让到哪，宠物跟着躲。
    @ObservationIgnored private var yieldGoal = QZShellYield()
    /// 题这一块没让之前在哪。
    @ObservationIgnored private var yieldBox: QZShellYield.Box?
    @ObservationIgnored private let outbox: any QZOutbox
    @ObservationIgnored let scope: String
    @ObservationIgnored private var turn = 0
    @ObservationIgnored private var petTask: Task<Void, Never>?
    @ObservationIgnored private var beatTask: Task<Void, Never>?
    @ObservationIgnored private var clockTask: Task<Void, Never>?
    @ObservationIgnored private var begun = false
    @ObservationIgnored private var isReady = false
    @ObservationIgnored private var isWatching = false

    static func clock() -> Double { Date().timeIntervalSince1970 }

    init(question: QZQuestion, scope: String, missedBefore: Bool, passed: QZVerdict?, answer: QZPayload?, judge: QZJudge?, outbox: any QZOutbox, host: QZQuestionHost) {
        self.scope = scope; self.outbox = outbox; self.host = host
        let saved = outbox.load(scope: scope, questionID: question.id)
        shell = QZShell(question: question, scope: scope, missedBefore: missedBefore, passed: passed, answer: answer, judge: judge, saved: saved,
                        endingWritten: passed != nil && QZStoryEnd.isWritten(question, answer, scope))
        if let saved, QZShell.standing(saved, question: question, scope: scope, passed: shell.phase.isOver, seq: shell.session.seq) == .delivered {
            outbox.remove(scope: scope, questionID: question.id, requestID: saved.requestID)
        }
    }

    /// 打开。`plays` 是字会不会飞出来；不飞就直接能动手。
    func begin(plays: Bool) {
        guard !begun else { return }
        begun = true
        run(shell.opened())
        if shell.stage != .reading, !context.reduced, QZShell.isCovered(shell.question, context.look) {
            isHintOpen = false
            after(QZChoiceDotRing.enterTime) { $0.isHintOpen = true }
        }
        guard shell.stage == .entering else { startClock(); return }
        guard plays else { shell.entered(); startClock(); return }
        let times = QZEnter.times(shell.question.body.kind)
        entranceStart = Date()
        after(times.open) { $0.shell.entered(); $0.startClock() }
        after(times.done + 0.05) { $0.entranceStart = nil }
    }

    /// 收起来过，又点开：字再变一次题。做到一半的东西都还在，所以不动 `shell`。
    func replay(_ open: @escaping @MainActor () -> Void) {
        let times = QZEnter.times(shell.question.body.kind), start = Date()
        entranceStart = start
        after(times.open) { if $0.entranceStart == start { open() } }
        after(times.done + 0.05) { if $0.entranceStart == start { $0.entranceStart = nil } }
    }
    func stopEntrance() { entranceStart = nil }

    /// 整屏归题的画面管时，打开就开始跟它的颜色。
    func cover(skips: Bool) {
        guard shell.stage == .live else { return }
        later(tint.opened(skips: skips))
    }
    private func later(_ next: QZShellTint.Later?) {
        guard let next else { return }
        after(next.after) { $0.tint.due(next) }
    }

    /// 限时的题：每秒换一次数，到点收题，再过几秒放开「继续」。
    func startClock() {
        shell.startClock(Self.clock())
        guard clockTask == nil, let end = shell.deadline else { return }
        clockTask = Task { [weak self] in
            while !Task.isCancelled {
                let time = Self.clock(), left = end - time
                try? await Task.sleep(for: .seconds(left > 0 ? left - (left.rounded(.up) - 1) + 0.01 : 0.25))
                guard !Task.isCancelled, let self else { return }
                self.now = Self.clock()
                self.run(self.shell.tick(self.now))
                if self.shell.stage != .live, self.shell.heldUntil == nil { return }
            }
        }
    }

    /// 题的画面说它能动了。
    func ready() { isReady = true }
    /// 从题的画面出现那一刻开始等。拿成品顶着找回来的那一份时，题的画面还没出现，不等。
    func watchReady() {
        guard !isWatching, shell.stage == .live, !shell.isRestored || QZShell.putsBack(shell.question.body.kind) else { return }
        isWatching = true
        after(QZShell.readyLimit) { me in
            guard me.shell.stage == .live, !me.shell.phase.isOver else { return }
            if !QZQuestionBody.isReady(me.shell.question, me.context, told: me.isReady) { me.host.failed() }
        }
    }

    func handle(_ event: QZEvent) {
        now = Self.clock()
        if shell.stage == .live, QZShell.isCovered(shell.question, context.look) { later(tint.heard(event)) }
        run(shell.handle(event, now: now, id: UUID().uuidString))
        if case .submit = event, shell.phase == .sending { petLeaves() }
        if event == .touched { petLooksUp() }
    }
    func resend() { run(shell.resend()) }
    func proceed() { petLeaves(); run(shell.proceed()) }
    func landed() { run(shell.landed()) }
    func leave() { run(shell.left()) }

    private func run(_ effects: [QZShell.Effect], rest: Double = 0) {
        for effect in effects {
            switch effect {
            case let .save(value): outbox.save(value)
            case let .send(request): send(request)
            case let .erase(id): outbox.remove(scope: scope, questionID: shell.question.id, requestID: id)
            case .askHint: askHint()
            case let .feel(cue): host.feel(cue)
            case let .lockBack(on): host.lockBack(on)
            case let .announce(text): AccessibilityNotification.Announcement(text).post()
            case let .missed(misses) where rest > 0: after(rest) { $0.feelNow = .missed(misses: misses); $0.flinch() }
            case let .petWrong(misses) where rest > 0: after(rest) { $0.petWrong(misses) }
            case let .missed(misses): feelNow = .missed(misses: misses); flinch()
            case let .petWrong(misses): petWrong(misses)
            case let .petRight(first): petRight(first)
            case .star: after(context.reduced ? 0 : QZShellTime.star) { $0.feelNow = .star }
            case .watchSettle: after(QZShellTime.settleLimit) { $0.run($0.shell.overdue()) }
            case .land: break // 落点量好了才放故事出来，在画面那边
            case var .finished(value):
                value.path = QZStoryChoice.whole(value.path, written: QZStoryEnd.written(shell.question, scope))
                host.finished(value)
            }
        }
    }

    /// 任务握着自己：画面被收走，回执照样收得到、照样删掉本机那份。
    private func send(_ request: QZSession.Request) {
        Task {
            let sent = Self.clock(), result = await host.submit(request)
            now = Self.clock()
            // 连线碰上以后还绷着一会儿：回执早到了也等它亮出对错，心、话、宠物才跟上
            let rest = shell.question.body.kind == .match ? max(0, sent + QZMatchBoard.hold(context.look, reduced: context.reduced) - now) : 0
            run(shell.receive(result, for: request.id, now: now + rest), rest: rest)
            wake(at: shell.message?.showAt)
            wake(at: shell.session.readyAt)
        }
    }

    private func askHint() {
        Task {
            let text = await host.hint()
            now = Self.clock()
            run(shell.hinted(text, now: now))
        }
    }

    private func flinch() {
        shakes += 1
        guard hearts != nil, !context.reduced else { return }
        let from = SRFeelScene.wait + SRFeelScene.fly
        after(from) { $0.isHushed = true }
        after(from + SRFeelScene.breaking(DGLook(context.look)) * 0.6) { $0.isHushed = false }
    }

    private func wake(at time: Double?) {
        guard let time, time > now else { return }
        after(time - now + 0.02) { $0.now = Self.clock() }
    }

    private func after(_ seconds: Double, _ work: @escaping @MainActor (QZQuestionModel) -> Void) {
        Task { [weak self] in
            if seconds > 0 { try? await Task.sleep(for: .seconds(seconds)) }
            guard let self else { return }
            work(self)
        }
    }

    // MARK: 宠物

    private func petWrong(_ misses: Int) {
        let question = shell.question, cue = QZQuestionPet.cue(question, context)
        come(after: context.reduced ? 0 : cue.waitWrong) { me in
            guard case .wrong = me.shell.phase else { return nil }
            let place = QZQuestionPet.wrongSpot(question, me.context, height: me.layout.height)
            let spot = me.placed(place.spot)
            var visit = QZShellPet.wrong(cue, spot: spot, pet: me.context.pet, hearts: me.hearts, misses: misses, canHint: me.shell.canHint, turn: me.turn,
                                         canLookUp: question.body.kind == .order && !place.isTight, tugs: question.body.kind == .sorting && !me.context.reduced)
            // 带提示的那句不能省，点它才有线索
            if place.isTight { if visit?.offersHint == true { visit?.besideHint = true } else { visit?.line = "" } }
            me.turn += 1
            return visit
        }
    }

    private func placed(_ spot: QZPetSpot) -> QZPetSpot {
        QZShellPet.placed(spot, shell.question.body.kind, box: yieldBox, shift: yieldGoal, screen: layout.height)
    }
    /// 题要让到哪。宠物比那句话先到的（减弱动态），话出来以后也挪开；话没了不挪回去，它自己会走。
    func yields(to goal: QZShellYield, box: QZShellYield.Box?) {
        let grew = goal.y > yieldGoal.y
        yieldGoal = goal; yieldBox = box
        guard grew, petIsIn, case .wrong = shell.phase else { return }
        visit?.spot = placed(QZQuestionPet.wrongSpot(shell.question, context, height: layout.height).spot)
    }

    private func petRight(_ first: Bool) {
        let kind = shell.question.body.kind, cue = QZQuestionPet.cue(shell.question, context)
        let lines = QZShellTime.replyLines(shell.closing).count
        come(after: QZShellPet.rightDelay(kind, replyLines: lines, reduced: context.reduced)) { me in
            guard me.shell.stage == .reading else { return nil }
            if kind == .story { return QZShellPet.story(cue, lines: me.storyLines, layout: me.layout, reduced: me.context.reduced) }
            let visit = QZShellPet.right(kind, cue, pet: me.context.pet, first: first, replyBottom: me.replyBottom, layout: me.layout, turn: me.turn,
                                         clockwise: QZImageLoops.isClockwise(me.shell.question.id), reduced: me.context.reduced, textScale: me.textScale, hasTable: me.shell.question.table != nil)
            me.turn += 1
            return visit
        }
    }

    private func come(after delay: Double, _ make: @escaping @MainActor (QZQuestionModel) -> QZPetVisit?) {
        petTask?.cancel(); beatTask?.cancel()
        petIsIn = false; petSpeaks = false
        petTask = Task { [weak self] in
            // 至少等一拍，让回应先量好高度
            try? await Task.sleep(for: .seconds(max(0.05, delay)))
            guard !Task.isCancelled, let self, var next = make(self) else { return }
            next.kind = self.shell.question.body.kind; next.isDot = QZShell.isCovered(self.shell.question, self.context.look); next.screen = self.layout.width
            self.visit = next
            try? await Task.sleep(for: .seconds(0.03))
            guard !Task.isCancelled else { return }
            self.petIsIn = true
            self.play(next.beats)
            try? await Task.sleep(for: .seconds(next.sayAt))
            guard !Task.isCancelled else { return }
            self.petSpeaks = !next.line.isEmpty
            try? await Task.sleep(for: .seconds(next.saySeconds))
            guard !Task.isCancelled else { return }
            self.petSpeaks = false
            guard let leaveAt = next.leaveAt else { return }
            try? await Task.sleep(for: .seconds(max(0, leaveAt - next.sayAt - next.saySeconds)))
            guard !Task.isCancelled else { return }
            self.petIsIn = false
        }
    }

    /// 到点换动作：改的是 `visit.act`，插槽照着画。
    private func play(_ beats: [QZPetVisit.Beat]) {
        beatTask?.cancel()
        guard !beats.isEmpty else { return }
        beatTask = Task { [weak self] in
            var time = 0.0
            for beat in beats {
                try? await Task.sleep(for: .seconds(max(0, beat.at - time)))
                guard !Task.isCancelled, let self else { return }
                self.visit?.act = beat.act
                time = beat.at
            }
        }
    }

    /// 答错以后又动手了：垂着头的那只抬起头来。
    private func petLooksUp() {
        guard petIsIn, visit?.canLookUp == true else { return }
        after(QZShellPet.lookUpDelay) { me in
            guard me.petIsIn, var visit = me.visit, visit.lookUp() else { return }
            me.visit = visit
        }
    }

    func petLeaves() { petTask?.cancel(); beatTask?.cancel(); petIsIn = false; petSpeaks = false }

    /// 点了它：给提示，它低头闻一下就走。
    func petTapped() {
        guard visit?.offersHint == true, petIsIn else { return }
        handle(.hint)
        petTask?.cancel(); beatTask?.cancel(); petSpeaks = false
        visit?.act = .sniff; visit?.canLookUp = false
        petTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.3))
            guard !Task.isCancelled else { return }
            self?.petIsIn = false
        }
    }
}
