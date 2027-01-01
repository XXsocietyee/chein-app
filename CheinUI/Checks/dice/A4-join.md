# A4 给 A0 的接线报告

A4 起点为 `950fecef9`。本报告的差异以 A0 的 `16212b123b` 加上 A4 的源码为准。没有直接修改其他线的源文件。下方是供集成时检查的补丁，未应用到 App 分支。单独取 A4 提交时，旧接口仍可用，新协议和题壳接线尚未启用。

- **骰子请求与状态**。SRCore 需要保留 `rerolls`、`nudges`、`canNudge`、`healTo.ball`、新加成、记忆文案和答题次数。重掷交当前 `seq`，补点交 `seq` 与 `rerolls`，认了交 `rerolls`。旧服没有次数时保留原表单。过期决定不能移到新骰子上。
- **较量与恢复**。StoryHostDuel 和 StoryHostParts 将新回执交给 A4 组件。ASK 即使无体力也能从原骰子恢复，可补点、认了或去摇球。恢复先核实回执。旧离线样例不模拟新版补点。
- **宠物和答题**。StoryRunView 提供滚动、安静站、收起状态和已完成题的标题，QZQuestionScreen 将正文下沿和按钮位置交给宠物，原有无掷骰题保留。没有可信记录时不猜测答题次数。题壳收不到完整题名或节点记录时会少一句回忆。实机还要检查字号最大时的空间。
- **测试**。A4RequestTests 校验新表单与重复、过期请求。StepRunTests 在集成副本补齐已有多选类型的序列化分支，以便完整编译测试。未修改仓库的原测试。全包 935 项有 1 项未过，`TextFlowTests.testNoLonelyLastCharacter` 的骰子末行得到 5，预期 4。在 `16212b123b` 的原版 SRCore 和 StoryTextFlow 上独立复现，需 A0 核对 Linux 分词和 iOS 断行。Linux 全包使用 Swift 6.2.3 和 `-Xlinker -l_FoundationICU`。
- **对照来源**。小程序 `746b1ab43` 的 play/utils/dice-upgrades、playrun/core/contract、run-ball、run-duel 及 contract/dice-run。用 `node CheinUI/Checks/dice/node/a4.cjs ../chengyin | cmp - CheinUI/Checks/dice/ref/a4.json` 核对向量，`bash CheinUI/Checks/dice/check.sh` 跑组件测试。

先在集成副本用 `git apply --check CheinUI/Checks/dice/A4-join.md` 检查。若题壳或接口已有改动，请按字段和现有布局接入。

```diff
--- a/CheinUI/Sources/L22StoryRun/Host/StoryHostDuel.swift
+++ b/CheinUI/Sources/L22StoryRun/Host/StoryHostDuel.swift
@@ -54,9 +54,29 @@
 }

 /// 场地问的五件事，都走 `RunStore`：手机不算点数。
-@MainActor private final class StoryHostDuelServer: SRDuelServer {
+@MainActor private final class StoryHostDuelServer: SRDuelServer, SRDuelDecisionServer {
     let store: RunStore, spot: RollSpot, pet: Pet
     init(_ store: RunStore, _ spot: RollSpot, _ pet: Pet) { self.store = store; self.spot = spot; self.pet = pet }
+
+    var ballJob: SRBallJob? { store.run.flatMap { SRBallJob($0, preferStamina: true) } }
+
+    func recoverStamina(_ job: SRBallJob) async throws -> DGReceipt {
+        guard await job.submit(to: store), let receipt else { throw RunFailure.offline }
+        return receipt
+    }
+
+    func decide(_ action: SRDuelChoice, on previous: DGReceipt) async throws -> DGReceipt {
+        guard let current = receipt else { throw RunFailure.unreadable }
+        // 切后台、另一部手机已改过这颗。旧选择不能套到新骰子上。
+        guard current == previous else { return current }
+        let act: RunAct
+        switch action {
+        case .reroll: act = .reroll(spot, seq: previous.rerolls)
+        case .nudge: act = .nudge(spot, seq: previous.nudges ?? 0, rerolls: previous.rerolls)
+        case .accept: act = .accept(spot, rerolls: previous.rerolls)
+        }
+        return try await ask(act)
+    }

     func roll() async throws -> DGReceipt {
         if let receipt { return receipt }
@@ -104,8 +124,12 @@
         guard let run = store.run, let d = run.die(spot), d.kind == spot, (1...20).contains(d.n),
               spot != .start || (6...20).contains(d.base ?? 0) else { return nil }
         let after = run.stat.map { DGStats($0) } ?? DGStats(hp: 0, stamina: 0, luck: 0)
-        return DGReceipt(natural: d.n, total: d.total, passed: d.ok, lucky: d.lucky, critical: d.crit, rerolled: d.rerolled ?? false, after: after, canReroll: d.canReroll, settled: d.final,
+        var result = DGReceipt(natural: d.n, total: d.total, passed: d.ok, lucky: d.lucky, critical: d.crit, rerolled: d.rerolled ?? false, after: after, canReroll: d.canReroll, settled: d.final,
                          base: d.base ?? 0, extra: d.extra ?? 0, previous: d.first.map { DGFirstRoll(natural: $0.n, total: $0.total, luck: $0.luck) }, clue: d.ok ? run.clue ?? "" : nil)
+        result.rerolls = d.rerolls
+        result.nudges = d.nudges
+        result.canNudge = d.canNudge
+        return result
     }
 }

@@ -121,6 +145,8 @@
             case .deed:
                 made.first { $0.stop == b.stop }.map { m in [(.deed, b.n, "\(StoryHostKeepsake.name(m) ?? "一起做成的事")，加 \(b.n)", StoryHostKeepsake.key(m))] } ?? [(.deed, b.n, "一起做成的事，加 \(b.n)", nil)]
             case .clue: [(.clue, b.n, "开局赢来的线索，加 \(b.n)", nil)]
+            case .luck: []
+            case .touch, .thought, .mod: [(.deed, b.n, "加成 \(b.n)", nil)]
             case .side: [(.side, b.n, "支线，加 \(b.n)", nil)]
             }
         }
--- a/CheinUI/Sources/L22StoryRun/Host/StoryHostParts.swift
+++ b/CheinUI/Sources/L22StoryRun/Host/StoryHostParts.swift
@@ -70,9 +70,31 @@
     }
 }

+extension SRBallJob {
+    init?(_ run: RunState, preferStamina: Bool) {
+        self.init(hp: run.zero.contains(.hp), sta: run.zero.contains(.sta), preferStamina: preferStamina,
+                  healsHP: run.heals.hp, healsSta: run.heals.sta, waitSeconds: run.healTo.ball.map { $0.wait ?? 12 }, session: run.sessionId)
+    }
+
+    @MainActor func submit(to store: RunStore) async -> Bool {
+        func healed() -> Bool {
+            guard let run = store.run, let stat = run.stat else { return false }
+            guard run.sessionId == session else { return false }
+            return self.healed(hp: !run.zero.contains(.hp) && stat.hp > 0, sta: !run.zero.contains(.sta) && stat.sta > 0,
+                               healsHP: run.heals.hp, healsSta: run.heals.sta)
+        }
+        guard store.run?.sessionId == session else { return false }
+        if healed() { return true }
+        await store.send(.heal(what: what, seq: seq, ball: fresh ? 1 : nil))
+        if !healed() { await store.reload() }
+        return healed()
+    }
+}
+
 /// 归零那一场。球和格子由 `SRHealView` 画，这里只把它接到服务器。
 struct StoryHostHeal: View {
     let run: RunState, store: RunStore, look: Look, skin: Skin, pet: Pet, feel: DGFeelSink?, misses: Int, onClose: () -> Void
+    @State private var ball: SRBallJob?
     @State private var game: SRHealGame?
     @State private var body3: SRPetController?
     @State private var server: Server?
@@ -81,7 +103,9 @@
         let store: RunStore
         init(_ store: RunStore) { self.store = store }
         func heal(what: String, seq: Int) async throws {
-            await store.send(.heal(what: what, seq: seq))
+            guard await store.send(.heal(what: what, seq: seq)), let run = store.run,
+                  (what == "sta" || !run.zero.contains(.hp)),
+                  (what == "hp" || !run.zero.contains(.sta)) else { throw RunFailure.offline }
             if let failure = store.failure { throw failure }
         }
         func stats() async throws -> DGStats {
@@ -98,7 +122,15 @@
         GeometryReader { box in
             ZStack {
                 Color.clear
-                if let game, let body3 { SRHealView(game: game, look: DGLook(look), ink: Color(skin.ink), misses: misses, clean: clean, palette: DGPalette(rawValue: skin.palette.rawValue)!) { SRPetView(controller: body3) } }
+                if let ball {
+                    SRBallView(job: ball, ink: Color(skin.ink), pet: DGPet(server: pet.rawValue), feel: feel) { job in
+                        guard await job.submit(to: store) else { return false }
+                        if let next = store.run.flatMap({ SRBallJob($0, preferStamina: false) }) {
+                            self.ball = next
+                        } else { onClose() }
+                        return true
+                    }.id(ball.resumeKey ?? ball.what).safeAreaPadding()
+                } else if let game, let body3 { SRHealView(game: game, look: DGLook(look), ink: Color(skin.ink), misses: misses, clean: clean, palette: DGPalette(rawValue: skin.palette.rawValue)!) { SRPetView(controller: body3) } }
             }
             .onAppear { make(box.size) }
         }
@@ -106,7 +138,8 @@
     }

     private func make(_ size: CGSize) {
-        guard game == nil, let now = run.stat else { return }
+        guard game == nil, ball == nil, let now = run.stat else { return }
+        if let job = SRBallJob(run, preferStamina: false) { ball = job; return }
         let stats = run.zero.map { $0 == .hp ? DGStat.hp : .stamina }, link = Server(store)
         let body = SRPetController(pet: DGPet(server: pet.rawValue), camera: DGCamera(width: size.width, height: size.height))
         let next = SRHealGame(stats: stats, before: DGStats(now), limit: (hp: run.caps.hp, stamina: run.caps.sta),
--- a/CheinUI/Sources/L22StoryRun/Host/StoryRunView.swift
+++ b/CheinUI/Sources/L22StoryRun/Host/StoryRunView.swift
@@ -120,6 +120,10 @@
         .task(id: ahead) { if let ahead { await QZQuestionWarm.ready(ahead, look: look) } }
         .onChange(of: phase) { _, now in if now == .active, host.stage != .flight { Task { await reload(); host.changed(run) } } }
         .onChange(of: run?.stat) { old, new in if !isRolling, host.cover != .heal { feel.changed(from: old, to: new) } }
+        .simultaneousGesture(DragGesture(minimumDistance: 4).onChanged { value in
+            if host.stage == .story, host.cover == nil, !isWithPet,
+               abs(value.translation.height) > abs(value.translation.width) { buddy?.stage.corner.scrolled() }
+        })
         .onChange(of: host.stage, initial: true) { _, _ in accompany() }
         .onChange(of: run?.stateVersion) { _, _ in accompany() }
         .onChange(of: run.flatMap { source.metersLeft($0.road.now) }) { _, _ in accompany() }
@@ -294,11 +298,25 @@
         }
     }

+    private func lastLine(_ run: RunState) -> String {
+        let answers = run.answers.compactMap { answer -> SRDuelMemory.Answer? in
+            guard answer.stop > 0, answer.payload != .null, answer.kind != "story",
+                  let stop = chapters.flatMap(\.stops).first(where: { $0.id == answer.stop && $0.isDone }),
+                  let question = source.question(stop.id), question.node == answer.nodeId else { return nil }
+            let title = question.question.title.trimmingCharacters(in: .whitespacesAndNewlines)
+            return .init(title: title.isEmpty ? stop.name : title,
+                         misses: answer.misses ?? run.misses[String(stop.id)] ?? 0, clean: answer.clean)
+        }
+        return SRDuelMemory.line(written: run.say.end, won: run.mid.flatMap { $0.final ? $0.ok : nil },
+                                 roadWin: run.authorLines?.roadWin, roadLose: run.authorLines?.roadLose,
+                                 memoWin: run.memo?.won, memoLose: run.memo?.lost, answers: answers)
+    }
+
     private func duel(_ spot: RollSpot) -> some View {
         StoryHostDuel(spot: spot, store: store, look: look, palette: palette, pet: pet, haptics: { haptics }, origin: host.stage == .story ? reach.dieFrame() : nil,
                       title: page.title, home: { reach.dieFrame() }, isHolding: $isDragging, onFinish: { isStanding = true }, onGone: gone, onBack: retreat,
                       split: placeScope.flatMap { StorySplitDefaults().load($0) }, onSplit: { if let placeScope { StorySplitDefaults().save($0, placeScope) } },
-                      onPet: { spot != .start && walkBack($0) })
+                      onPet: { spot != .start && walkBack($0) }, memory: lastLine)
     }

     private func gone() {
@@ -386,6 +404,7 @@
                          petVisit: { visit, speaks in StoryHostPetVisit(visit: visit, speaks: speaks, pet: pet, pets: pets, reduced: reduced) },
                          // 掉心、得星在外面那一层画，听服务器的数，不听题自己说的
                          feel: { _ in EmptyView() })
+            .environment(\.showRunPet, run == nil ? nil : buddy != nil && !isReturning && !isUncovering && buddy?.stage.corner.isTucked == false && buddy?.stage.stop.isQuiet == false)
             .id("\(one.stop)|\(one.ask.question.id)")
     }

--- a/CheinUI/Sources/L22StoryRun/Questions/Shell/QZQuestionScreen.swift
+++ b/CheinUI/Sources/L22StoryRun/Questions/Shell/QZQuestionScreen.swift
@@ -109,6 +109,11 @@
     private var context: QZContext {
         var c = QZContext(look: look, palette: palette, pet: pet, reduced: reduced, width: layout.width,
                           top: isCovered ? layout.questionTop : layout.questionBottom(box: titleHeight, scale: textScale, type: titleType), bottom: layout.bodyBottom + QZShellLayout.slack(shell.question.body.kind, isDot: isCovered))
+        #if canImport(UIKit)
+        if showRunPet == true, layout.buttonTop - c.top > 340 {
+            c.bottom = min(c.bottom, layout.buttonTop - 88)
+        }
+        #endif
         c.refusals = shell.refusals; c.lastPick = shell.lastPick
         return c
     }
@@ -575,7 +580,11 @@
     }

     private var proceedButton: some View {
+        #if canImport(UIKit)
+        let aside = showRunPet == nil && model.petIsIn && (model.visit?.asideButton ?? false)
+        #else
         let aside = model.petIsIn && (model.visit?.asideButton ?? false)
+        #endif
         let wide = layout.width - QZShellLayout.side - (aside ? QZShellLayout.buttonInsetForPet : QZShellLayout.side)
         let unsent = shell.finalState == .unsent
         return Button { if unsent { model.resend() } else { model.proceed() } } label: {
@@ -617,7 +626,26 @@

     // MARK: 插槽

+    #if canImport(UIKit)
+    @Environment(\.showRunPet) private var showRunPet
+    #endif
+
     @ViewBuilder private var petLayer: some View {
+        #if canImport(UIKit)
+        if showRunPet == nil { standardPetLayer } else if showRunPet == true, shown, !returning, !ending {
+            let box = isReading ? nil : QZQuestionPlace.box(shell.question, context, screen: layout.height, message: wordsHeight, isWrong: yieldStep.isWrong)
+            let low = isReading ? (model.replyBottom ?? rest.replyTop) : (box.map { yielded.place($0.lowest, in: $0) } ?? context.bottom)
+            if let dock = SRPetDock(width: layout.width, screen: layout.height, textBottom: low, buttonTop: layout.buttonTop) {
+                SRPetQuestionDock(dock: dock, who: DGPet(server: pet.rawValue),
+                                  visit: model.petIsIn ? model.visit : nil, speaks: model.petSpeaks) { model.petTapped() }
+            }
+        }
+        #else
+        standardPetLayer
+        #endif
+    }
+
+    @ViewBuilder private var standardPetLayer: some View {
         if let visit = model.visit {
             // 选字的字块占着底下，答错时从右边滑进来（spell/pet.css）
             let slides = visit.entrance == .fromBelow && visit.kind == .spell
--- a/CheinUI/Sources/L22StoryRun/Preview/StoryRunDuelParts.swift
+++ b/CheinUI/Sources/L22StoryRun/Preview/StoryRunDuelParts.swift
@@ -413,8 +413,8 @@

     private static func pieces(_ list: [RunBonus]) -> [DGBonus] {
         list.enumerated().map { i, b in
-            let name = switch b.k { case .hp: "一颗心"; case .deed: "一起做成的事"; case .clue: "开局赢来的线索"; case .side: "支线" }
-            return DGBonus(id: i, kind: DGBonus.Kind(rawValue: b.k.rawValue)!, value: b.n, spoken: "\(name)，加 \(b.n)")
+            let name = switch b.k { case .hp: "一颗心"; case .deed: "一起做成的事"; case .clue: "开局赢来的线索"; case .side: "支线"; default: "加成" }
+            return DGBonus(id: i, kind: DGBonus.Kind(rawValue: b.k.rawValue) ?? .deed, value: b.n, spoken: "\(name)，加 \(b.n)")
         }
     }

--- a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/Act.swift
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/Act.swift
@@ -5,10 +5,11 @@
     case start(pet: Pet)
     case points(RunStats)
     case roll(RollSpot)
-    case reroll(RollSpot)
-    case accept(RollSpot)
+    case reroll(RollSpot, seq: Int? = nil)
+    case nudge(RollSpot, seq: Int, rerolls: Int?)
+    case accept(RollSpot, rerolls: Int? = nil)
     /// what: "hp" | "sta" | "all"；seq 见合同第 1 节。
-    case heal(what: String, seq: Int)
+    case heal(what: String, seq: Int, ball: Int? = nil)
     case deed(stop: Int)
     case side(seq: Int, payload: JSONValue)
     /// 逐项判题：连线一对、分类一轮、排序和选字整份。payload 见合同第 9 节；支线的题 stop=0。
--- a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/Net/RunRequest.swift
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/Net/RunRequest.swift
@@ -33,9 +33,14 @@
         case .start(let pet): make(.post, "start", ["pet": pet.rawValue], scope)
         case .points(let s): make(.post, "points", ["hp": "\(s.hp)", "sta": "\(s.sta)", "luck": "\(s.luck)"], scope)
         case .roll(let at): make(.post, "roll", ["at": at.rawValue], scope)
-        case .reroll(let at): make(.post, "reroll", ["at": at.rawValue], scope)
-        case .accept(let at): make(.post, "accept", ["at": at.rawValue], scope)
-        case .heal(let what, let seq): make(.post, "heal", ["what": what, "seq": "\(seq)"], scope)
+        case .reroll(let at, let seq):
+            make(.post, "reroll", ["at": at.rawValue, "seq": seq.map(String.init)].compactMapValues { $0 }, scope)
+        case .nudge(let at, let seq, let rerolls):
+            make(.post, "nudge", ["at": at.rawValue, "seq": String(seq), "rerolls": rerolls.map(String.init)].compactMapValues { $0 }, scope)
+        case .accept(let at, let rerolls):
+            make(.post, "accept", ["at": at.rawValue, "rerolls": rerolls.map(String.init)].compactMapValues { $0 }, scope)
+        case .heal(let what, let seq, let ball):
+            make(.post, "heal", ["what": what, "seq": String(seq), "ball": ball.map(String.init)].compactMapValues { $0 }, scope)
         case .deed(let stop): make(.post, "deed", ["stop": "\(stop)"], scope)
         case .side(let seq, let payload): make(.post, "side", ["seq": "\(seq)", "payload": payload.encodedPayload], scope)
         case .check(let stop, let seq, let payload): make(.post, "check", ["stop": "\(stop)", "seq": "\(seq)", "payload": payload.encodedPayload], scope)
--- a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/RunState.swift
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/RunState.swift
@@ -39,7 +39,7 @@
 }

 public struct RunBonus: Codable, Equatable, Sendable {
-    public enum Kind: String, Codable, Sendable { case hp, deed, clue, side }
+    public enum Kind: String, Codable, Sendable { case hp, deed, clue, side, touch, luck, thought, mod }
     public var k: Kind
     public var n: Int
     public var stop: Int?
@@ -58,6 +58,8 @@
     public var luck: Int?
     public var bonus: [RunBonus]
     public var canReroll: Bool, final: Bool
+    public var rerolls: Int?, nudges: Int?, canNudge: Bool?
+    public var pendingDecision: Bool { !ok && !final && (rerolls != nil || canReroll) }
     public var rerolled: Bool?
     public var first: First?
     /// 只有开局有：宠物补了几点、一共可以分几点。
@@ -175,7 +177,14 @@

 public struct RunState: Codable, Equatable, Sendable {
     public struct Heals: Codable, Equatable, Sendable { public var hp: Int, sta: Int }
-    public struct HealTo: Codable, Equatable, Sendable { public var hp: Int, sta: Int, hits: Int }
+    public struct HealTo: Codable, Equatable, Sendable {
+        public struct Ball: Codable, Equatable, Sendable { public var wait: Int? }
+        public var hp: Int, sta: Int, hits: Int
+        public var ball: Ball?
+    }
+    public struct Memory: Codable, Equatable, Sendable { public var lost: String?, won: String? }
+    public struct Lines: Codable, Equatable, Sendable { public var roadLose: String?, roadWin: String? }
+    public var memo: Memory?, authorLines: Lines?
     public struct Need: Codable, Equatable, Sendable { public var start: Int, mid: Int, end: Int }
     /// 骰子长在第几站之后、哪一段的末尾。`afterKey` 是正文段落的 key，有就用它，空着才数第几段。
     /// 段落 key 只在一章里不重复，要和 afterChapter 一起认；没写章，就只在这一站到下一站之间找。
@@ -199,7 +208,9 @@
         public init(now: Int, over: Bool, nodeId: String? = nil, chapterId: String? = nil) { self.now = now; self.over = over; self.nodeId = nodeId; self.chapterId = chapterId }
     }
     /// 已经走完的一站，玩家当时交的那份，回看用。跳过的、没存到的 payload 是 .null。
-    public struct Answer: Codable, Equatable, Sendable { public var stop: Int, nodeId: String, kind: String, payload: JSONValue
+    public struct Answer: Codable, Equatable, Sendable {
+        public var clean: Bool?, misses: Int?
+        public var stop: Int, nodeId: String, kind: String, payload: JSONValue
         public init(stop: Int, nodeId: String, kind: String, payload: JSONValue) { self.stop = stop; self.nodeId = nodeId; self.kind = kind; self.payload = payload }
     }
     public struct Word: Codable, Equatable, Sendable { public var stop: Int, text: String
--- a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/RunRules.swift
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/RunRules.swift
@@ -53,8 +53,21 @@
         case .start: run.phase == .start
         case .points(let s): run.phase == .points && pointsOk(s, total: run.start?.base ?? 0)
         case .roll(let spot): run.rollable == spot
-        case .reroll(let spot), .accept(let spot): run.die(spot)?.canReroll == true
-        case .heal: !run.zero.isEmpty
+        case .reroll(let spot, let seq):
+            run.die(spot).map { $0.pendingDecision && $0.canReroll && $0.rerolls == seq } ?? false
+        case .accept(let spot, let count):
+            run.die(spot).map { $0.pendingDecision && $0.rerolls == count } ?? false
+        case .nudge(let spot, let seq, let count):
+            spot != .start && (run.die(spot).map {
+                $0.pendingDecision && $0.canNudge == true && $0.rerolls == count && ($0.nudges ?? 0) == seq
+            } ?? false)
+        case .heal(let what, let seq, _):
+            switch what {
+            case "hp": run.zero.contains(.hp) && run.heals.hp == seq
+            case "sta": run.zero.contains(.sta) && run.heals.sta == seq
+            case "all": !run.zero.isEmpty && run.healTo.ball == nil && run.heals.hp + run.heals.sta == seq
+            default: false
+            }
         case .deed(let stop): run.stat != nil && !run.deeds.contains(stop) && !(run.leg.leg?.stop == stop && run.leg.leg?.rewards == false)
         case .check(let stop, _, _): run.stat != nil && (stop == 0 ? run.side?.done == false : stop == run.road.now) && run.judges["\(stop)"]?.result != .solved
         case .hint(let stop, _): stop == 0 ? run.side.map { !$0.done && $0.hintLeft > 0 } ?? false : stop == run.road.now && (run.stat?.luck ?? 0) > 0 && run.passes["\(stop)"] == nil
--- a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRSamples/LocalRun.swift
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRSamples/LocalRun.swift
@@ -56,13 +56,14 @@
         case .start(let pet): try walk("start") { $0.start(pet, dice) }
         case .points(let s): try walk("points") { try $0.deal(s) }
         case .roll(let at): try walk("roll") { try $0.roll(at, dice) }
-        case .reroll(let at): try walk("reroll") { try $0.reroll(at, dice) }
-        case .accept(let at): try walk("accept") {
+        case .nudge: throw RunFailure.unreadable  // 旧版离线样例没有补点
+        case .reroll(let at, _): try walk("reroll") { try $0.reroll(at, dice) }
+        case .accept(let at, _): try walk("accept") {
             try $0.check(at)
             guard let d = $0.run.die(at) else { throw refuse("DR_ORDER") }
             if !d.final { $0.settle(at) }
         }
-        case .heal(let what, let seq): try walk("heal") { try $0.heal(what, seq) }
+        case .heal(let what, let seq, _): try walk("heal") { try $0.heal(what, seq) }
         case .deed(let stop): try deed(stop: stop, hint: hints.contains(stop))
         case .side(let seq, _): try side(seq: seq, right: true, kind: "story")
         case .check(let stop, let seq, let payload):
--- a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Host/StoryHost.swift
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Host/StoryHost.swift
@@ -131,7 +131,7 @@
     /// 掷了还没决定要不要重掷。
     private mutating func ask(_ run: RunState?) {
         guard cover == nil, run?.phase == .ask else { return }
-        for spot in [RollSpot.mid, .end] where run?.die(spot)?.canReroll == true { cover = .roll(spot); return }
+        for spot in [RollSpot.mid, .end] where run?.die(spot)?.pendingDecision == true { cover = .roll(spot); return }
     }

     /// 有的站作者说了路上不出球，等到下一站再出。
--- /dev/null
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Tests/SRCoreTests/A4RequestTests.swift
@@ -0,0 +1,36 @@
+import XCTest
+import SRSamples
+@testable import SRCore
+
+final class A4RequestTests: XCTestCase {
+    func testDecisionScope() throws {
+        var run = Samples.run("走故事")
+        var roll = DieResult(kind: .mid, n: 6, need: 10, total: 8, ok: false, canReroll: true, final: false)
+        roll.rerolls = 2
+        roll.nudges = 1
+        roll.canNudge = true
+        run.mid = roll
+        run.phase = .ask
+        let scope = RunScope(topicId: "1")
+        for (act, name, values): (RunAct, String, [String: String]) in [
+            (.reroll(.mid, seq: 2), "reroll", ["seq": "2"]),
+            (.nudge(.mid, seq: 1, rerolls: 2), "nudge", ["seq": "1", "rerolls": "2"]),
+            (.accept(.mid, rerolls: 2), "accept", ["rerolls": "2"])
+        ] {
+            XCTAssertTrue(RunRules.allows(act, in: run))
+            let request = RunRequest.send(act, scope)
+            XCTAssertEqual(request.path, "/api/play/check/run/" + name)
+            XCTAssertEqual(request.form, values.merging(["at": "mid", "topicId": "1"]) { a, _ in a })
+            XCTAssertEqual(request, RunRequest.send(act, scope))
+        }
+        XCTAssertFalse(RunRules.allows(.nudge(.mid, seq: 0, rerolls: 2), in: run))
+        XCTAssertFalse(RunRules.allows(.accept(.mid, rerolls: 1), in: run))
+        XCTAssertFalse(RunRules.allows(.reroll(.mid, seq: 1), in: run))
+        run.mid?.canReroll = false
+        XCTAssertTrue(RunRules.allows(.accept(.mid, rerolls: 2), in: run))
+        XCTAssertTrue(RunRules.allows(.nudge(.mid, seq: 1, rerolls: 2), in: run))
+        XCTAssertEqual(RunRequest.send(.heal(what: "sta", seq: 3, ball: 1), scope).form,
+                       ["what": "sta", "seq": "3", "ball": "1", "topicId": "1"])
+        XCTAssertEqual(try JSONDecoder().decode(RunState.self, from: JSONEncoder().encode(run)), run)
+    }
+}
--- a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Tests/SRQuestionsTests/Step/StepRunTests.swift
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Tests/SRQuestionsTests/Step/StepRunTests.swift
@@ -107,6 +107,7 @@
         switch p {
         case let .pick(index, id): return .object(["t": .string("pick"), "index": number(index), "id": .string(id)])
         case let .branch(index, id): return .object(["t": .string("branch"), "index": number(index), "id": .string(id)])
+        case let .picks(ids): return .object(["t": .string("picks"), "ids": strings(ids)])
         case let .order(ids): return .object(["t": .string("order"), "ids": strings(ids)])
         case let .pairs(list): return .object(["t": .string("pairs"), "list": .array(list.map { strings([$0.left, $0.right]) })])
         case let .round(bin, rows, inside): return .object(["t": .string("round"), "bin": .string(bin), "rows": strings(rows), "inside": strings(inside)])
```
