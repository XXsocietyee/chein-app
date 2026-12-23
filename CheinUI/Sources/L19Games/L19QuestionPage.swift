import CheinDesign
import CheinRoute
import Foundation
import L22StoryRun
import OSLog
import SRCore
import SRQuestions
import SRSkins
import SwiftUI

// 七种题（选择、选图、选字、排序、连线、分类、剧情选择）的新画面怎么接进一局真的游玩：该不该开、题从哪来、
// 答案交到哪、服务器的回话怎么翻。这里不判对错；新画面起不来就回原来那条路。

/// 点开一站，走哪条路。
enum L19QuestionRoute: Equatable {
    /// 题从哪来。
    enum Source: String, Equatable {
        /// 站点的特殊玩法（`l19Question`）。
        case kit
        /// 剧情岔路（`l19StoryFork`）。
        case fork
        /// 站点自己的选项题（`l19Answer`）。
        case base
    }
    case question(Source)
    /// 是新画面的题，但还没到站：先走现有的到站步骤。
    case arrive
    /// 原来的弹层。
    case old

    var isQuestion: Bool { if case .question = self { true } else { false } }

    static let kits: Set<String> = ["qa", "hangman", "sort", "match", "classify", "branch"]
    /// 新画面已经能做的题。
    static let ready = Set(QZKind.allCases)

    /// 特殊玩法在前、基础题在后，和站点页、小程序的先后一样：特殊玩法不等到站，基础题要先到站。
    /// `kitPlayed`：这一次打开里特殊玩法那道题已经走完。
    static func of(_ station: L19PlayStation, canSubmit: Bool, kitPlayed: Bool = false, ready: Set<QZKind> = L19QuestionRoute.ready) -> L19QuestionRoute {
        guard canSubmit, !station.done, !station.locked, !station.closed else { return .old }
        if !kitPlayed {
            if let name = station.questionKit, kits.contains(name) {
                return name == "branch" && !ready.contains(.story) ? .old : .question(.kit)
            }
            // 主机认不出玩法、只说有岔路时才走岔路卡那个接口。
            if station.fork { return ready.contains(.story) ? .question(.fork) : .old }
            if station.kit { return .old }
        }
        guard let kit = L19QuestionDesk.baseKit(station), ready.contains(kit.question.body.kind) else { return .old }
        return station.needsArrival && !station.arrived ? .arrive : .question(.base)
    }
}

/// 弹层收完以后接着开哪一站。`old`：走原来那条。
struct L19NextStop: Equatable {
    let id: Int
    let old: Bool
}

/// 开着的一道题。
struct L19OpenQuestion: Identifiable {
    /// 每打开一次换一个，题面、进度都从头接。
    let id = UUID()
    let stationID: Int
    let source: L19QuestionRoute.Source
    let kit: QZKit
    let judge: QZJudge?
    let scope: String
    let desk: L19QuestionDesk

    var kind: QZKind { kit.question.body.kind }
}

/// 服务器的回话翻成新画面认得的。`trouble` 不是 nil：新画面交不了，回原来那条路，写明原因。
struct L19QuestionAnswer: Equatable {
    var result: QZSubmitResult
    var trouble: String?
    init(_ result: QZSubmitResult, trouble: String? = nil) { self.result = result; self.trouble = trouble }
}

enum L19QuestionWords {
    /// 特殊玩法。`whole`：这一次交的是整份；`afterSteps`：逐项全对以后补交的那一份。
    static func answer(_ reply: L19QuestionReply, kit: String, body: QZBody, afterSteps: Bool = false, now: Double) -> L19QuestionAnswer {
        switch reply {
        case .config(let data):
            guard let config = json(data) else { return L19QuestionAnswer(.offline) }
            // 收下了却看不出对错：当作不知道，玩家再交是同一个编号。
            guard let verdict = kit == "branch" ? QZKit.next(config) : QZKit.verdict(config) else { return L19QuestionAnswer(.offline) }
            if afterSteps, verdict.outcome == .wrong { return L19QuestionAnswer(.refused(retryAt: 0), trouble: "逐项全对，整份没过") }
            return L19QuestionAnswer(.verdict(verdict))
        case .judge(let data):
            guard let verdict = judge(data)?.verdict(for: body, word: word(data)) else { return L19QuestionAnswer(.offline) }
            return L19QuestionAnswer(.verdict(verdict))
        case .wait(let seconds): return L19QuestionAnswer(.refused(retryAt: now + max(0, seconds)))
        case .refused: return L19QuestionAnswer(.refused(retryAt: 0))
        case .over(let message): return L19QuestionAnswer(.verdict(QZVerdict(.ended, reply: message)))
        case .unknown: return L19QuestionAnswer(.offline)
        case .unavailable: return L19QuestionAnswer(.refused(retryAt: 0), trouble: "交不了")
        }
    }

    /// 站点自己的选项题。
    static func answer(_ outcome: L19CommandOutcome, stationID: Int) -> L19QuestionAnswer {
        switch outcome {
        case .confirmed(let read):
            guard let station = read.stations.first(where: { $0.id == stationID }), station.done else {
                return L19QuestionAnswer(.refused(retryAt: 0))
            }
            return L19QuestionAnswer(.verdict(QZVerdict(.right, reply: station.passed)))
        case .rejected(.server(let message), _): return L19QuestionAnswer(.verdict(QZVerdict(.wrong, reply: message)))
        case .rejected: return L19QuestionAnswer(.refused(retryAt: 0), trouble: "没收")
        case .pending: return L19QuestionAnswer(.offline)
        case .unavailable: return L19QuestionAnswer(.refused(retryAt: 0), trouble: "交不了")
        }
    }

    static func json(_ data: Data) -> JSONValue? { try? JSONDecoder().decode(JSONValue.self, from: data) }

    static func data(_ fields: [String: JSONValue]) -> Data { (try? JSONEncoder().encode(JSONValue.object(fields))) ?? Data("{}".utf8) }

    /// `judges[nodeId]` 那一份：没有掷骰的局没有站号，补成 0。
    static func word(_ data: Data) -> String? {
        guard case .object(let o)? = json(data), case .string(let word)? = o["word"], !word.isEmpty else { return nil }
        return word
    }

    /// 排序的 `peek` 原样带过去，没有就没有。
    static func judge(_ data: Data) -> QZJudge? {
        guard case .object(let o)? = json(data), case .string(let name)? = o["kind"], let kind = QZKind(rawValue: name),
              case .number(let seq)? = o["seq"], case .string(let result)? = o["result"] else { return nil }
        var bad: [JSONValue] = []
        if case .array(let list)? = o["bad"] { bad = list }
        return QZJudge(stop: 0, kind: kind, seq: Int(seq), result: result, bad: bad, done: o["done"] ?? .null, peek: o["peek"])
    }
}

/// 一道题的主机：取题、交答案。界面不联网，都从这里走。
@MainActor
final class L19QuestionDesk {
    enum Found {
        case question(L19OpenQuestion)
        /// 特殊玩法那道题早就过了。
        case kitDone
        case old
    }

    private let stationID: Int
    private let source: L19QuestionRoute.Source
    private let kitName: String
    private let kit: QZKit
    private let stepwise: Bool
    private weak var model: L19Session?
    let outbox: any QZOutbox
    /// 交过、还没有结果的编号。同一个编号再来就是重发。
    private var sent: Set<String> = []
    /// 整份一次就判对了（没有逐项判的选字、排序）。外壳还会补交一次整份，不用再问服务器。
    private var wholeRight: QZVerdict?
    /// 岔路上一次的选择还没有结果：只能重放，不能再选。
    private var forkUnsettled: Bool
    private var forkStep: String
    private var refusals = 0

    init(stationID: Int, source: L19QuestionRoute.Source, kitName: String, kit: QZKit, stepwise: Bool = false, unsettled: Bool = false,
         model: L19Session?, outbox: any QZOutbox, scope: String) {
        self.stationID = stationID; self.source = source; self.kitName = kitName; self.kit = kit; self.stepwise = stepwise
        self.model = model; self.outbox = outbox
        forkUnsettled = unsettled
        if case .story(let step) = kit.question.body { forkStep = step.id } else { forkStep = "" }
        if let saved = outbox.load(scope: scope, questionID: kit.question.id) { sent.insert(saved.requestID) }
    }

    /// 测试换成内存里的。
    static var makeOutbox: () -> any QZOutbox = { QZFileOutbox.standard() }

    nonisolated static func log(_ what: String, _ reason: String) {
        Logger(subsystem: "CheinUI", category: "question").notice("新题面退回原来的画面：\(what, privacy: .public)，\(reason, privacy: .public)")
    }

    // MARK: 取题

    static func open(stationID: Int, source: L19QuestionRoute.Source, model: L19Session) async -> Found {
        guard let gate = model.questionGate(stationID), let station = model.liveStation(stationID) else { return .old }
        let outbox = makeOutbox()
        let run = "\(gate.scope)"
        let scope = "\(gate.data.l19AccountKey ?? "-")|\(gate.scope)"
        switch source {
        case .base:
            guard let kit = baseKit(station, run: run) else { return .old }
            // 上一次的提交还没结果，又不是新画面交的：原来的页面有「再发一次」。
            if let last = model.livePlay?.submission, last.stationID == stationID, last.isOpen,
               outbox.load(scope: scope, questionID: kit.question.id) == nil {
                log("qa", "上一次的提交还没有结果")
                return .old
            }
            return make(stationID, source, "qa", kit, model: model, outbox: outbox, scope: scope)
        case .fork:
            guard case .loaded(let read) = await gate.data.l19StoryFork(scope: gate.scope, stationID: stationID), !read.ended else { return .old }
            guard let kit = forkKit(read, run: run) else {
                log("branch", "不认得")
                return .old
            }
            if read.unsettled, outbox.load(scope: scope, questionID: kit.question.id) == nil,
               !keep(read.sentOptionID, of: kit, in: outbox, scope: scope) {
                log("branch", "上一次的选择还没有结果")
                return .old
            }
            return make(stationID, source, "branch", kit, unsettled: read.unsettled, model: model, outbox: outbox, scope: scope)
        case .kit:
            guard case .loaded(let read) = await gate.data.l19Question(scope: gate.scope, stationID: stationID) else {
                log(station.questionKit ?? "", "没有取到题")
                return .old
            }
            guard let config = L19QuestionWords.json(read.config),
                  let kit = QZKit(read.kit, config: config, id: "\(read.run.isEmpty ? run : read.run)-\(stationID).\(read.kit)", title: read.title, canHint: read.canHint) else {
                log(read.kit, "不认得")
                return .old
            }
            if kit.passed != nil { return .kitDone }
            let kind = kit.question.body.kind
            guard L19QuestionRoute.ready.contains(kind), read.stepwise || (kind != .match && kind != .sorting) else {
                log(read.kit, "不能逐项判")
                return .old
            }
            if read.unsettled, outbox.load(scope: scope, questionID: kit.question.id) == nil {
                log(read.kit, "上一次的提交还没有结果")
                return .old
            }
            return make(stationID, source, read.kit, kit, stepwise: read.stepwise, judge: read.stepwise ? read.judge.flatMap(L19QuestionWords.judge) : nil,
                        model: model, outbox: outbox, scope: scope)
        }
    }

    private static func make(_ stationID: Int, _ source: L19QuestionRoute.Source, _ name: String, _ kit: QZKit, stepwise: Bool = false, unsettled: Bool = false,
                             judge: QZJudge? = nil, model: L19Session, outbox: any QZOutbox, scope: String) -> Found {
        let desk = L19QuestionDesk(stationID: stationID, source: source, kitName: name, kit: kit, stepwise: stepwise, unsettled: unsettled,
                                   model: model, outbox: outbox, scope: scope)
        return .question(L19OpenQuestion(stationID: stationID, source: source, kit: kit, judge: judge, scope: scope, desk: desk))
    }

    // 题的编号是「局号-站号.玩法」：选图的轮廓、写到一半的字按它存在本机，重玩不能看到上一局的。

    /// 站点自己的选项题，写成现有选项玩法的样子。打字作答的不是这七种。
    nonisolated static func baseKit(_ station: L19PlayStation, run: String = "") -> QZKit? {
        guard station.task == .answer, !station.options.isEmpty else { return nil }
        let options = station.options.map { JSONValue.object(["id": .string($0.id), "label": .string($0.text)]) }
        return QZKit("qa", config: .object(["mode": .string("PICK"), "prompt": .string(station.question), "options": .array(options)]), id: "\(run)-\(station.id).base")
    }

    nonisolated static func forkKit(_ read: L19StoryForkRead, run: String = "") -> QZKit? {
        QZKit("branch", config: .object(["currentStep": step(read)]), id: "\(run)-\(read.stationID).branch")
    }

    /// 岔路没有给这一段的编号：用题面和选项算一个，同一段永远一样，换一段就不一样。
    nonisolated private static func step(_ read: L19StoryForkRead) -> JSONValue {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for part in [read.title, read.body] + read.options.map(\.id) {
            for byte in Array(part.utf8) + [0] { hash = (hash ^ UInt64(byte)) &* 0x100_0000_01b3 }
        }
        let options = read.options.map { JSONValue.object(["id": .string($0.id), "label": .string($0.text)]) }
        return .object(["id": .string(String(hash, radix: 16)), "title": .string(read.title), "body": .string(read.body),
                        "options": .array(options), "terminal": .bool(read.ended)])
    }

    /// 上一次的选择是在岔路卡上点的：替它补一份，新画面就停在「没送到」，点一下重放。
    private static func keep(_ optionID: String?, of kit: QZKit, in outbox: any QZOutbox, scope: String) -> Bool {
        guard let optionID, case .story(let step) = kit.question.body, let index = step.options.firstIndex(where: { $0.id == optionID }) else { return false }
        var session = QZSession(question: kit.question)
        session.entered()
        guard let request = session.submit(.branch(index: index, optionID: optionID), now: 0) else { return false }
        return outbox.save(QZSavedRequest(request, scope: scope, stepID: step.id))
    }

    // MARK: 交

    func submit(_ request: QZSession.Request) async -> L19QuestionAnswer {
        if source == .kit, request.seq == nil, let wholeRight { return L19QuestionAnswer(.verdict(wholeRight)) }
        guard let gate = model?.questionGate(stationID) else { return L19QuestionAnswer(.offline) }
        let again = !sent.insert(request.id).inserted
        var answer: L19QuestionAnswer
        switch source {
        case .kit: answer = await submitKit(request, gate.data, gate.scope)
        case .base: answer = await submitBase(request, again: again, gate.data, gate.scope)
        case .fork: answer = await submitFork(request, again: again, gate.data, gate.scope)
        }
        switch answer.result {
        case .offline: break
        case .verdict:
            sent.remove(request.id); refusals = 0
        case .refused(let retryAt):
            sent.remove(request.id)
            if retryAt <= 0 { refusals += 1 }
            // 连着两次都没收：别让玩家困在这儿。
            if refusals > 1, answer.trouble == nil { answer.trouble = "连着两次没收" }
        }
        return answer
    }

    func hint() async -> String? {
        guard source == .kit, let gate = model?.questionGate(stationID) else { return nil }
        return await gate.data.l19QuestionHint(scope: gate.scope, stationID: stationID)
    }

    private func submitKit(_ request: QZSession.Request, _ data: L19GamesData, _ scope: L19PlayScope) async -> L19QuestionAnswer {
        let body = kit.question.body, way: L19QuestionSend.Way
        if stepwise, let seq = request.seq {
            guard case .object(let fields)? = request.payload.check(for: body) else { return L19QuestionAnswer(.refused(retryAt: 0), trouble: "作答对不上题面") }
            way = .step(seq: seq, payload: L19QuestionWords.data(fields))
        } else {
            guard let write = kit.whole(request.payload) else { return L19QuestionAnswer(.refused(retryAt: 0), trouble: "作答对不上题面") }
            way = .whole(action: write.action, payload: L19QuestionWords.data(write.payload))
        }
        let reply = await data.l19SubmitQuestion(scope: scope, stationID: stationID, send: L19QuestionSend(requestID: request.id, kit: kitName, way: way))
        let answer = L19QuestionWords.answer(reply, kit: kitName, body: body, afterSteps: stepwise && request.seq == nil && body.kind.isStepwise,
                                             now: Date().timeIntervalSince1970)
        if !stepwise, request.seq != nil, case .verdict(let verdict) = answer.result, verdict.outcome == .right { wholeRight = verdict }
        return answer
    }

    private func submitBase(_ request: QZSession.Request, again: Bool, _ data: L19GamesData, _ scope: L19PlayScope) async -> L19QuestionAnswer {
        guard case .pick(_, let optionID) = request.payload else { return L19QuestionAnswer(.refused(retryAt: 0), trouble: "作答对不上题面") }
        var outcome: L19CommandOutcome?
        if again {
            // 重发：先问服务器上一次怎样了。有结果就用那个结果，没结果只重放原来那一条；真没送出去过才再交。
            guard case .loaded(let read) = await data.l19Play(scope: scope) else { return L19QuestionAnswer(.offline) }
            if read.stations.first(where: { $0.id == stationID })?.done == true {
                outcome = .confirmed(read)
            } else if let last = read.submission, last.isOpen {
                // 只有一条在路上；不是这一站的也得先等它。
                guard read.retryAllowed, last.stationID == stationID else { return L19QuestionAnswer(.offline) }
                outcome = await data.l19RetryPending(scope: scope)
            } else if case .failed(stationID, let message)? = read.submission {
                outcome = .rejected(.server(message), read: read)
            }
        }
        if outcome == nil {
            outcome = await CheinPerf.measure(.submitAnswer) { await data.l19Answer(scope: scope, stationID: stationID, answer: optionID) }
        }
        guard let outcome else { return L19QuestionAnswer(.offline) }
        if case .confirmed(let read) = outcome { model?.hold(read) }
        let answer = L19QuestionWords.answer(outcome, stationID: stationID)
        if answer.trouble != nil { model?.liveNotice = Self.notice(outcome) }
        return answer
    }

    /// 退回原来的弹层时，把服务器的话带过去。
    private static func notice(_ outcome: L19CommandOutcome) -> L19LiveNotice? {
        switch outcome {
        case .rejected(let refusal, _): L19LiveNotice(text: L19LiveCopy.refusal(refusal, fallback: L19LiveCopy.rejected), failed: true)
        case .unavailable(let refusal): L19LiveNotice(text: L19LiveCopy.refusal(refusal, fallback: L19LiveCopy.unavailable), failed: true)
        case .confirmed, .pending: nil
        }
    }

    private func submitFork(_ request: QZSession.Request, again: Bool, _ data: L19GamesData, _ scope: L19PlayScope) async -> L19QuestionAnswer {
        guard case .branch(_, let optionID) = request.payload else { return L19QuestionAnswer(.refused(retryAt: 0), trouble: "作答对不上题面") }
        let outcome = again && forkUnsettled
            ? await data.l19RetryFork(scope: scope, stationID: stationID)
            : await data.l19ChooseFork(scope: scope, stationID: stationID, optionID: optionID)
        switch outcome {
        case .moved:
            // 收下了。下一段读不到也只重放，不重选。
            forkUnsettled = true
            guard case .loaded(let read) = await data.l19StoryFork(scope: scope, stationID: stationID), !read.unsettled,
                  let verdict = QZKit.next(.object(["currentStep": Self.step(read)])) else { return L19QuestionAnswer(.offline) }
            forkUnsettled = false
            if case .next(let step) = verdict.outcome { forkStep = step.id }
            return L19QuestionAnswer(.verdict(verdict))
        case .unknown:
            forkUnsettled = true
            return L19QuestionAnswer(.offline)
        case .conflict:
            guard case .loaded(let read) = await data.l19StoryFork(scope: scope, stationID: stationID), case .object(let now) = Self.step(read),
                  now["id"] == .string(forkStep) else { return L19QuestionAnswer(.refused(retryAt: 0), trouble: "这一段已经变了") }
            return L19QuestionAnswer(.refused(retryAt: 0))
        case .refused: return L19QuestionAnswer(.refused(retryAt: 0))
        case .unavailable: return L19QuestionAnswer(.refused(retryAt: 0), trouble: "交不了")
        }
    }
}

extension L19Submission {
    /// 还没有结果。
    var isOpen: Bool {
        switch self {
        case .checking, .pending: true
        case .confirmed, .failed: false
        }
    }
}

/// 主题的外观和配色，名字和服务器一致；没有的名字照 `L19LookPalette` 的老规矩退回。
enum L19QuestionLook {
    static func look(_ family: String) -> Look { Look(rawValue: family) ?? .stardust }

    static func palette(_ name: String, look: Look) -> Palette {
        if let palette = Palette(rawValue: name) { return palette }
        switch look {
        case .stardust: return .standard
        case .paper, .cyber: return .white
        case .survival: return .yellow
        }
    }
}

/// 返回钮的样子，数是网页上量的（`.cb`）：42 见方，离左边 16、离安全区 6；城市是右上、左下各切掉 8 的方块。
struct L19QuestionBack {
    static let size: CGFloat = 42, left: CGFloat = 16, top: CGFloat = 6
    let look: Look, palette: Palette

    var tint: RGBA {
        let skin = Skin.of(look, palette)
        switch look {
        case .paper: return skin.isLight ? RGBA(0xFFFCF4, 0.7) : RGBA(0x3E3933, 0.82)
        case .cyber: return RGBA(0x19F0FF, 0.1)
        case .stardust, .survival: return skin.glass
        }
    }
    var fill: Color { Color(.sRGB, red: tint.r, green: tint.g, blue: tint.b, opacity: tint.a) }
    var shape: AnyShape { look == .cyber ? AnyShape(L19CutSquare()) : AnyShape(Circle()) }
}

private struct L19CutSquare: Shape {
    func path(in rect: CGRect) -> Path {
        let cut: CGFloat = 8
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + cut))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + cut, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - cut))
        path.closeSubpath()
        return path
    }
}

/// 铺满全屏的一道题。
struct L19QuestionPage: View {
    let open: L19OpenQuestion
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    /// 整屏的底换了颜色（圆形句号）：返回钮和状态栏跟着换。
    @State private var bar: QZBarColors?

    private var look: Look { L19QuestionLook.look(model.livePlay?.lookFamily ?? model.look.family) }
    private var palette: Palette { L19QuestionLook.palette(model.livePlay?.lookPalette ?? model.look.palette, look: look) }
    private var pet: Pet { model.livePlay?.pet.flatMap(Pet.init(rawValue:)) ?? .peng }

    var body: some View {
        let skin = StorySkin(look, palette)
        QZQuestionScreen(question: open.kit.question, scope: open.scope, look: look, palette: palette, pet: pet,
                         missedBefore: open.kit.missedBefore, judge: open.judge, outbox: open.desk.outbox, host: host,
                         petVisit: { visit, speaks in L19QuestionPet(pet: pet, line: speaks ? visit.line : "", skin: skin) },
                         feel: { _ in EmptyView() })
            .background { StoryScreenBackdrop(look: look, palette: palette) }
            .overlay(alignment: .topLeading) { back(skin) }
            .environment(\.storySkin, skin)
            .environment(\.colorScheme, isLight(skin) ? .light : .dark)
    }

    private func isLight(_ skin: StorySkin) -> Bool { bar?.flipsStatusBar(Skin.of(look, palette)) == true ? !skin.isLight : skin.isLight }

    private var host: QZQuestionHost {
        QZQuestionHost(submit: { request in
            let answer = await open.desk.submit(request)
            if let trouble = answer.trouble {
                L19QuestionDesk.log(open.kind.rawValue, trouble)
                await model.questionFellBack(open)
            }
            return answer.result
        }, hint: { await open.desk.hint() }, feel: { cue in
            model.pulse(Self.haptic(cue))
        }, finished: { _ in
            model.questionFinished(open)
        }, barColors: { bar = $0 }, failed: {
            L19QuestionDesk.log(open.kind.rawValue, "画面没起来")
            model.questionFellBack(open)
        })
    }

    private static func haptic(_ cue: FeelCue) -> CheinHaptic {
        switch cue {
        case .right: .success
        case .wrong: .warning
        case .snap, .drop: .rigid
        case .tick: .selection
        default: .light
        }
    }

    private func back(_ skin: StorySkin) -> some View {
        let face = L19QuestionBack(look: look, palette: palette)
        return Button { model.leaveQuestion() } label: {
            Image(systemName: "chevron.backward")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(bar.map { Color($0.ink) } ?? skin.ink)
                .frame(width: L19QuestionBack.size, height: L19QuestionBack.size)
                .background { face.shape.fill(.ultraThinMaterial).overlay { face.shape.fill(face.fill) } }
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.leading, L19QuestionBack.left - (CheinHit.minimum - L19QuestionBack.size) / 2)
        .padding(.top, L19QuestionBack.top - (CheinHit.minimum - L19QuestionBack.size) / 2)
        .accessibilityLabel(Text(CheinCopy(zh: "返回", en: "Back").text(lang)))
        .accessibilityIdentifier("play.question.back")
    }
}

/// 来说一句话的宠物，静止的一张。app-dice 组的 `SRPetVisitView` 合进来、公开以后换成它，只有这一处。
private struct L19QuestionPet: View {
    let pet: Pet
    let line: String
    let skin: StorySkin

    var body: some View {
        HStack(alignment: .top, spacing: -14) {
            if !line.isEmpty {
                Text(line)
                    .font(.system(.subheadline))
                    .foregroundStyle(skin.ground)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(skin.ink, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .frame(maxWidth: 210, alignment: .trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
            AsyncImage(url: PetSheet.still(pet, .small)) { image in
                image.resizable().scaledToFit()
            } placeholder: {
                Color.clear
            }
            .frame(width: 150, height: 159)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(line.isEmpty ? pet.name : pet.name + "：" + line))
    }
}
