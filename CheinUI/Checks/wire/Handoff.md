# A8 跨线交接

这份差异只在仓库外的集成副本验证，未应用到 A8 产品源码。它基于 A8 已合入的七条线，包含适配后的 A4 交接改动。不可再叠加原始 A4-join.md。可在 A8 根目录执行 `git apply --check CheinUI/Checks/wire/Handoff.md` 验证上下文。

- A6 的正文事件已经随服务端授权段落投影到 L19ChapterEntry。下面的改动把它们放到 SRStory.StoryBlock，在分段时移到尾段。L22 的 StoryPageView 按实际可见行、前台及遮挡状态送达，StoryHistory 只读相册。L19Chapter 的小段差异需要与新字段一起应用。
- A6 的特殊来源物品保留原始 from，按站号和来源一起匹配。part 只允许领取，mid 和 end 不占格且不可丢弃。预览的旧模拟服务没有这些回执，不能模拟为 ask。授权、容量和数值上限继续由原检查及服务端把关。
- 音频开关和沿途语音在 A8 主分支已经相连。以下 L19Narration、L19StoryRun 改动让旧章节播放器与本地朗读同样遵守静音。
- A4 的 SRCore、故事宿主、题壳、样例和回执测试需要一并接入。已根据 A1、A2、A5 的新结构调整滚动、末掷和答题站位。题面与按钮之间没有空间时不摆宠物。

仍需单独处理 A1 的 roadPickup 与 storyPickup。只认本局服务器确认已入袋的原始物品编号，排除待领取和保留赠品。当前已接收回包增量，未实现标记触发的拾取过程。这份差异也不包含其他音效播放器的改动。

```diff
diff --git a/CheinUI/Sources/L19Games/L19Chapter.swift b/CheinUI/Sources/L19Games/L19Chapter.swift
index fdab522..df778c0 100644
--- a/CheinUI/Sources/L19Games/L19Chapter.swift
+++ b/CheinUI/Sources/L19Games/L19Chapter.swift
@@ -52,6 +52,16 @@ enum L19ChapterFlow {
                 result += station(node)
                 continue
             }
+            let start = result.count
+            if case .album(let album)? = entry.event, let first = album.images.first {
+                var block = StoryBlock(id: StoryWeave.blockID(chapter: chapter, key: entry.key),
+                                       kind: .image(first.url, alt: album.altText, aspect: 4.0 / 3))
+                if used.insert(block.id).inserted {
+                    block.events = [.album(album)]
+                    result.append(block)
+                    continue
+                }
+            }
             var lines: [String] = []
             var serial = 0
             func append(_ kind: StoryBlock.Kind) {
@@ -76,6 +86,11 @@ enum L19ChapterFlow {
                 }
             }
             flush()
+            if case .line(let line)? = entry.event, result.count > start {
+                // The first line has no prior paragraph. Bind to its own visible row.
+                let index = start > 0 && !line.precedingLine.isEmpty ? start - 1 : start
+                result[index].events.append(.line(line))
+            }
         }
         return result
     }
diff --git a/CheinUI/Sources/L19Games/L19Narration.swift b/CheinUI/Sources/L19Games/L19Narration.swift
index ab04ccc..9f2a4e1 100644
--- a/CheinUI/Sources/L19Games/L19Narration.swift
+++ b/CheinUI/Sources/L19Games/L19Narration.swift
@@ -1,4 +1,5 @@
 import AVFoundation
+import SRStory
 import CheinDesign
 import Combine
 import SwiftUI
@@ -87,6 +88,7 @@ public struct L19ChapterNarration: Sendable, Equatable, Identifiable {
     func toggle() { playing ? pause() : play() }

     func play() {
+        guard UserDefaults.standard.object(forKey: StoryWalkingVoice.preference) as? Bool != false else { return }
         if Self.current !== self { Self.current?.stop() }
         Self.current = self
         // A failed item never plays again: start over with a new one. `failed` also covers an item that failed while
@@ -295,6 +297,7 @@ public struct L19ChapterNarration: Sendable, Equatable, Identifiable {
 /// Draw it only when the chapter has a narration; the caller passes nil otherwise and nothing is drawn.
 struct L19NarrationBar: View {
     let narration: L19ChapterNarration
+    @AppStorage(StoryWalkingVoice.preference) private var audioEnabled = true
     @StateObject private var player: L19NarrationPlayer
     @Environment(\.cheinLang) private var lang
     @State private var scrub: Double?
@@ -354,6 +357,7 @@ struct L19NarrationBar: View {
         .background(CheinColor.raised, in: twoRows ? AnyShape(CheinRadius.continuous(CheinRadius.card)) : AnyShape(Capsule()))
         .padding(.horizontal, 12)
         .task { await player.loadLength() }
+        .onChange(of: audioEnabled, initial: true) { _, on in if !on { player.pause() } }
         .onDisappear { player.stop() }
         .onChange(of: player.failed) { _, failed in
             if failed { AccessibilityNotification.Announcement(L19NarrationCopy.failed.text(lang)).post() }
diff --git a/CheinUI/Sources/L19Games/L19StoryRun.swift b/CheinUI/Sources/L19Games/L19StoryRun.swift
index 07a2bf0..1301091 100644
--- a/CheinUI/Sources/L19Games/L19StoryRun.swift
+++ b/CheinUI/Sources/L19Games/L19StoryRun.swift
@@ -1,5 +1,6 @@
 import CheinDesign
 import Foundation
+import SRStory
 #if canImport(AVFoundation)
 import AVFoundation
 #endif
@@ -183,7 +184,8 @@ final class L19Narrator: NSObject, ObservableObject {
     }

     private func update() {
-        let output = run?.progress.narration.output(enabled: enabled) ?? .off
+        let audio = UserDefaults.standard.object(forKey: StoryWalkingVoice.preference) as? Bool ?? true
+        let output = run?.progress.narration.output(enabled: enabled && audio) ?? .off
         switch output {
         case .off, .idle:
             caption = nil
diff --git a/CheinUI/Sources/L22StoryRun/Host/StoryHostDuel.swift b/CheinUI/Sources/L22StoryRun/Host/StoryHostDuel.swift
index 7896e38..cb5c080 100644
--- a/CheinUI/Sources/L22StoryRun/Host/StoryHostDuel.swift
+++ b/CheinUI/Sources/L22StoryRun/Host/StoryHostDuel.swift
@@ -54,10 +54,30 @@ struct StoryHostDuel: View {
 }

 /// 场地问的五件事，都走 `RunStore`：手机不算点数。
-@MainActor private final class StoryHostDuelServer: SRDuelServer {
+@MainActor private final class StoryHostDuelServer: SRDuelServer, SRDuelDecisionServer {
     let store: RunStore, spot: RollSpot, pet: Pet
     init(_ store: RunStore, _ spot: RollSpot, _ pet: Pet) { self.store = store; self.spot = spot; self.pet = pet }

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
+
     func roll() async throws -> DGReceipt {
         if let receipt { return receipt }
         return try await ask(spot == .start ? .start(pet: pet) : .roll(spot))
@@ -104,8 +124,12 @@ struct StoryHostDuel: View {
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

@@ -121,6 +145,8 @@ private extension [RunBonus] {
             case .deed:
                 made.first { $0.stop == b.stop }.map { m in [(.deed, b.n, "\(StoryHostKeepsake.name(m) ?? "一起做成的事")，加 \(b.n)", StoryHostKeepsake.key(m))] } ?? [(.deed, b.n, "一起做成的事，加 \(b.n)", nil)]
             case .clue: [(.clue, b.n, "开局赢来的线索，加 \(b.n)", nil)]
+            case .luck: []
+            case .touch, .thought, .mod: [(.deed, b.n, "加成 \(b.n)", nil)]
             case .side: [(.side, b.n, "支线，加 \(b.n)", nil)]
             }
         }
diff --git a/CheinUI/Sources/L22StoryRun/Host/StoryHostParts.swift b/CheinUI/Sources/L22StoryRun/Host/StoryHostParts.swift
index 59905c8..105242c 100644
--- a/CheinUI/Sources/L22StoryRun/Host/StoryHostParts.swift
+++ b/CheinUI/Sources/L22StoryRun/Host/StoryHostParts.swift
@@ -70,9 +70,31 @@ struct StoryHostPetVisit: View {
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
@@ -81,7 +103,9 @@ struct StoryHostHeal: View {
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
@@ -98,7 +122,15 @@ struct StoryHostHeal: View {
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
@@ -106,7 +138,8 @@ struct StoryHostHeal: View {
     }

     private func make(_ size: CGSize) {
-        guard game == nil, let now = run.stat else { return }
+        guard game == nil, ball == nil, let now = run.stat else { return }
+        if let job = SRBallJob(run, preferStamina: false) { ball = job; return }
         let stats = run.zero.map { $0 == .hp ? DGStat.hp : .stamina }, link = Server(store)
         let body = SRPetController(pet: DGPet(server: pet.rawValue), camera: DGCamera(width: size.width, height: size.height))
         let next = SRHealGame(stats: stats, before: DGStats(now), limit: (hp: run.caps.hp, stamina: run.caps.sta),
diff --git a/CheinUI/Sources/L22StoryRun/Host/StoryRunView.swift b/CheinUI/Sources/L22StoryRun/Host/StoryRunView.swift
index c461921..609a4da 100644
--- a/CheinUI/Sources/L22StoryRun/Host/StoryRunView.swift
+++ b/CheinUI/Sources/L22StoryRun/Host/StoryRunView.swift
@@ -118,6 +118,10 @@ public struct StoryRunView: View {
             if host.stage == .card || host.stage == .ending { keepsake = nil; host.reset() }
         }
         .onChange(of: run?.stat) { old, new in if !isRolling, host.cover != .heal { feel.changed(from: old, to: new) } }
+        .simultaneousGesture(DragGesture(minimumDistance: 4).onChanged { value in
+            if host.stage == .story, host.cover == nil, !isWithPet,
+               abs(value.translation.height) > abs(value.translation.width) { buddy?.stage.corner.scrolled() }
+        })
         .onChange(of: host.stage, initial: true) { _, _ in accompany() }
         .onChange(of: run?.stateVersion) { _, _ in accompany() }
         .onChange(of: run.flatMap { source.metersLeft($0.road.now) }) { _, _ in accompany() }
@@ -301,11 +305,25 @@ public struct StoryRunView: View {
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
@@ -402,6 +420,7 @@ public struct StoryRunView: View {
                          petVisit: { visit, speaks in StoryHostPetVisit(visit: visit, speaks: speaks, pet: pet, pets: pets, reduced: reduced) },
                          // 掉心、得星在外面那一层画，听服务器的数，不听题自己说的
                          feel: { _ in EmptyView() })
+            .environment(\.showRunPet, run == nil ? nil : buddy != nil && !isReturning && !isUncovering && buddy?.stage.corner.isTucked == false && buddy?.stage.stop.isQuiet == false)
             .id("\(one.stop)|\(one.ask.question.id)")
     }

diff --git a/CheinUI/Sources/L22StoryRun/Preview/StoryRunDuelParts.swift b/CheinUI/Sources/L22StoryRun/Preview/StoryRunDuelParts.swift
index c07234d..f3d1836 100644
--- a/CheinUI/Sources/L22StoryRun/Preview/StoryRunDuelParts.swift
+++ b/CheinUI/Sources/L22StoryRun/Preview/StoryRunDuelParts.swift
@@ -413,8 +413,8 @@ struct StoryRunDuelCell {

     private static func pieces(_ list: [RunBonus]) -> [DGBonus] {
         list.enumerated().map { i, b in
-            let name = switch b.k { case .hp: "一颗心"; case .deed: "一起做成的事"; case .clue: "开局赢来的线索"; case .side: "支线" }
-            return DGBonus(id: i, kind: DGBonus.Kind(rawValue: b.k.rawValue)!, value: b.n, spoken: "\(name)，加 \(b.n)")
+            let name = switch b.k { case .hp: "一颗心"; case .deed: "一起做成的事"; case .clue: "开局赢来的线索"; case .side: "支线"; default: "加成" }
+            return DGBonus(id: i, kind: DGBonus.Kind(rawValue: b.k.rawValue) ?? .deed, value: b.n, spoken: "\(name)，加 \(b.n)")
         }
     }

diff --git a/CheinUI/Sources/L22StoryRun/Questions/Shell/QZQuestionScreen.swift b/CheinUI/Sources/L22StoryRun/Questions/Shell/QZQuestionScreen.swift
index b9aa6be..c668bc1 100644
--- a/CheinUI/Sources/L22StoryRun/Questions/Shell/QZQuestionScreen.swift
+++ b/CheinUI/Sources/L22StoryRun/Questions/Shell/QZQuestionScreen.swift
@@ -98,6 +98,12 @@ private struct QZQuestionStage<PetSlot: View, FeelSlot: View>: View {
     let petSlot: (QZPetVisit, Bool) -> PetSlot, feelSlot: (QZShellFeel) -> FeelSlot
     @Environment(\.dynamicTypeSize) private var size

+    #if canImport(UIKit)
+    @Environment(\.showRunPet) private var showRunPet
+    @State private var contentEdge = Double.infinity
+    @State private var controlsEdge = 0.0
+    #endif
+
     private var shell: QZShell { model.shell }
     private var q: QZQuestion { shell.question }
     private var skin: Skin { .of(look, palette) }
@@ -134,6 +140,9 @@ private struct QZQuestionStage<PetSlot: View, FeelSlot: View>: View {
                     }
                     .frame(maxWidth: .infinity, alignment: .leading)
                     .padding(.vertical, 8)
+                    #if canImport(UIKit)
+                    .onGeometryChange(for: Double.self) { Double($0.frame(in: .named("qz.stage")).maxY) } action: { contentEdge = $0 }
+                    #endif
                 }
                 .onChange(of: shell.phase) { _, phase in
                     if phase.isOver || wrong || retry {
@@ -146,11 +155,23 @@ private struct QZQuestionStage<PetSlot: View, FeelSlot: View>: View {
                 }
             }
             bottom
+                #if canImport(UIKit)
+                .onGeometryChange(for: Double.self) { Double($0.frame(in: .named("qz.stage")).minY) } action: { controlsEdge = $0 }
+                #endif
         }
         .padding(.horizontal, 20)
         .padding(.top, layout.safeTop + 4)
         .padding(.bottom, layout.buttonBottom)
         .frame(width: layout.width, height: layout.height)
+        .coordinateSpace(name: "qz.stage")
+        #if canImport(UIKit)
+        .overlay {
+            if shown, !returning, showRunPet == true, !size.isAccessibilitySize,
+               let dock = SRPetDock(width: layout.width, screen: layout.height, textBottom: contentEdge, buttonTop: controlsEdge) {
+                SRPetQuestionDock(dock: dock, who: DGPet(server: pet.rawValue), visit: visit, speaks: false, onHint: {})
+            }
+        }
+        #endif
         .font(font(18, .regular))
         .foregroundStyle(Color(skin.ink))
         .tint(Color(skin.ink))
@@ -228,7 +249,12 @@ private struct QZQuestionStage<PetSlot: View, FeelSlot: View>: View {
                     }
                     if case let .order(_, word) = q.body, shell.phase.isOver, let word { Text(verbatim: word).font(.title.bold()) }
                 }.frame(maxWidth: .infinity, alignment: .leading)
-                if let visit, !size.isAccessibilitySize {
+                #if canImport(UIKit)
+                let inline = showRunPet == nil
+                #else
+                let inline = true
+                #endif
+                if inline, let visit, !size.isAccessibilitySize {
                     petSlot(visit, false).scaleEffect(0.44).frame(width: 68, height: 72).clipped()
                         .allowsHitTesting(false).accessibilityHidden(true)
                 }
diff --git a/CheinUI/Sources/L22StoryRun/Story/Page/StoryHistory.swift b/CheinUI/Sources/L22StoryRun/Story/Page/StoryHistory.swift
index 77deffe..5078296 100644
--- a/CheinUI/Sources/L22StoryRun/Story/Page/StoryHistory.swift
+++ b/CheinUI/Sources/L22StoryRun/Story/Page/StoryHistory.swift
@@ -59,21 +59,11 @@ struct StoryPastChapter: View {
             StoryChapterName(kicker: StoryPageCopy.kicker(number: chapter.number, theme: page.theme).text(lang), name: chapter.name)
                 .accessibilityAddTraits(.isHeader)
             ForEach(StoryPageFlow.rows(chapter.blocks)) { row in
-                switch row.kind {
-                case .text(let text):
-                    if !text.isEmpty { StoryTextView(text: text, revealed: true, tail: nil) }
-                    ForEach(row.tails) { tail in
-                        if case .rolled(let result) = tail.kind {
-                            StoryDie(roll: result, size: 34)
-                                .accessibilityLabel(Text(StoryPageCopy.rolled(result).text(lang)))
-                        }
-                    }
-                case .image(let url, let alt, let aspect):
-                    StoryImageView(url: url, alt: alt, aspect: aspect, revealKey: row.id)
-                case .stop(let stop): StoryCompletedStop(stop: stop)
-                case .side(let side):
-                    if side.done { StoryEchoBody(name: side.name, answer: side.answer) }
-                case .roll, .rollEntry: EmptyView()
+                let events = chapter.blocks.first { $0.id == row.id }?.events ?? []
+                if let album = events.first(where: { if case .album = $0 { return true }; return false }) {
+                    StoryBagBlockView(album, visible: true, readOnly: true)
+                } else {
+                    history(row)
                 }
             }
         }
@@ -81,6 +71,25 @@ struct StoryPastChapter: View {
         .foregroundStyle(skin.ink)
         .frame(maxWidth: .infinity, alignment: .leading)
     }
+
+    @ViewBuilder private func history(_ row: StoryPageRow) -> some View {
+        switch row.kind {
+        case .text(let text):
+            if !text.isEmpty { StoryTextView(text: text, revealed: true, tail: nil) }
+            ForEach(row.tails) { tail in
+                if case .rolled(let result) = tail.kind {
+                    StoryDie(roll: result, size: 34)
+                        .accessibilityLabel(Text(StoryPageCopy.rolled(result).text(lang)))
+                }
+            }
+        case .image(let url, let alt, let aspect):
+            StoryImageView(url: url, alt: alt, aspect: aspect, revealKey: row.id)
+        case .stop(let stop): StoryCompletedStop(stop: stop)
+        case .side(let side):
+            if side.done { StoryEchoBody(name: side.name, answer: side.answer) }
+        case .roll, .rollEntry: EmptyView()
+        }
+    }
 }

 struct StoryCompletedStop: View {
diff --git a/CheinUI/Sources/L22StoryRun/Story/Page/StoryPageView.swift b/CheinUI/Sources/L22StoryRun/Story/Page/StoryPageView.swift
index 2703e9a..7371abd 100644
--- a/CheinUI/Sources/L22StoryRun/Story/Page/StoryPageView.swift
+++ b/CheinUI/Sources/L22StoryRun/Story/Page/StoryPageView.swift
@@ -656,6 +656,21 @@ public struct StoryPageView: View {
     }

     @ViewBuilder private func view(_ row: StoryPageRow, _ layout: StoryPageLayout, _ target: StoryCue.Target?) -> some View {
+        let events = chapter.blocks.first { $0.id == row.id }?.events ?? []
+        let inView = placed && scene == .active && !covered && !raised && model.visible.contains(row.id)
+        if let album = events.first(where: { if case .album = $0 { return true }; return false }) {
+            StoryBagBlockView(album, visible: inView, readOnly: false).padding(.bottom, gap)
+        } else {
+            ordinaryRow(row, layout, target)
+        }
+        ForEach(events.indices, id: \.self) { index in
+            if case .line = events[index] {
+                StoryBagBlockView(events[index], visible: inView, readOnly: false)
+            }
+        }
+    }
+
+    @ViewBuilder private func ordinaryRow(_ row: StoryPageRow, _ layout: StoryPageLayout, _ target: StoryCue.Target?) -> some View {
         switch row.kind {
         case .text(let text):
             StoryTextView(text: Self.words(row) ?? text, revealed: false, tail: tail(row, layout, target))
diff --git a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/Act.swift b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/Act.swift
index 3b04e06..7d47fed 100644
--- a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/Act.swift
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/Act.swift
@@ -5,10 +5,11 @@ public enum RunAct: Equatable, Sendable {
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
@@ -16,7 +17,7 @@ public enum RunAct: Equatable, Sendable {
     /// 用 1 点幸运换这一站下一条提示，seq 传 `swaps`。支线 stop=0：点了就给，不扣东西，seq 传 `side.hints.count`。
     case hint(stop: Int, seq: Int)
     /// asked：问话送的那件；不写就是答对送的那件。
-    case item(stop: Int, ItemDo, asked: Bool = false)
+    case item(stop: Int, ItemDo, asked: Bool = false, from: String? = nil)
     /// 宠物模式里问了第几句，从 0 数。带着东西就给，一站只给一次。
     case ask(stop: Int, i: Int)

diff --git a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/Net/RunRequest.swift b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/Net/RunRequest.swift
index d18daac..5a0ecbc 100644
--- a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/Net/RunRequest.swift
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/Net/RunRequest.swift
@@ -33,14 +33,21 @@ extension RunRequest {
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
         case .hint(let stop, let seq): make(.post, "hint", ["stop": "\(stop)", "seq": "\(seq)"], scope)
-        case .item(let stop, let what, let asked): make(.post, "item", ["stop": "\(stop)", "do": what.rawValue].merging(asked ? ["from": "ask"] : [:]) { $1 }, scope)
+        case .item(let stop, let what, let asked, let from):
+            make(.post, "item", ["stop": "\(stop)", "do": what.rawValue]
+                .merging((asked ? "ask" : from).map { ["from": $0] } ?? [:]) { $1 }, scope)
         case .ask(let stop, let i): make(.post, "ask", ["stop": "\(stop)", "i": "\(i)"], scope)
         }
     }
diff --git a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/RunRules.swift b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/RunRules.swift
index 842c6ab..9447cb4 100644
--- a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/RunRules.swift
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/RunRules.swift
@@ -53,19 +53,39 @@ public enum RunRules {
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
         case .ask(let stop, let i): run.stat != nil && i >= 0 && (run.leg.leg?.stop != stop || run.leg.leg?.ask?.items.indices.contains(i) == true)
-        case .item(let stop, let what, let asked): run.items.first { $0.stop == stop && ($0.from != nil) == asked }.map { item in
-            switch what {
-            case .use: item.in == .bag && item.stat.map { run.stat![$0] < caps[$0] } ?? false
-            case .drop: true
-            case .take: item.in == .wait && run.items.filter { $0.in == .bag }.count < bag
-            }
-        } ?? false
+        case .item(let stop, let what, let asked, let from):
+            run.items.first { $0.stop == stop && ($0.from ?? "") == (asked ? "ask" : from ?? "") }.map { item in
+                let source = item.from ?? ""
+                switch what {
+                case .use:
+                    guard source != "part", item.in == .bag, let stat = item.stat, let now = run.stat else { return false }
+                    return now[stat] < min(run.caps[stat], caps[stat])
+                case .drop: return source != "part" && !source.contains("mid") && !source.contains("end")
+                case .take:
+                    return item.in == .wait && run.items.filter {
+                        $0.in == .bag && !($0.from ?? "").contains("mid") && !($0.from ?? "").contains("end")
+                    }.count < bag
+                }
+            } ?? false
         case .side: run.side.map { !$0.done && $0.question != nil } ?? false
         }
     }
diff --git a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/RunState.swift b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/RunState.swift
index 461adcd..268bb7f 100644
--- a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/RunState.swift
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/RunState.swift
@@ -39,7 +39,7 @@ public struct RunMade: Codable, Equatable, Sendable {
 }

 public struct RunBonus: Codable, Equatable, Sendable {
-    public enum Kind: String, Codable, Sendable { case hp, deed, clue, side }
+    public enum Kind: String, Codable, Sendable { case hp, deed, clue, side, touch, luck, thought, mod }
     public var k: Kind
     public var n: Int
     public var stop: Int?
@@ -58,6 +58,8 @@ public struct DieResult: Codable, Equatable, Sendable {
     public var luck: Int?
     public var bonus: [RunBonus]
     public var canReroll: Bool, final: Bool
+    public var rerolls: Int?, nudges: Int?, canNudge: Bool?
+    public var pendingDecision: Bool { !ok && !final && (rerolls != nil || canReroll) }
     public var rerolled: Bool?
     public var first: First?
     /// 只有开局有：宠物补了几点、一共可以分几点。
@@ -175,7 +177,14 @@ public struct RunGift: Codable, Equatable, Sendable {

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
@@ -199,7 +208,9 @@ public struct RunState: Codable, Equatable, Sendable {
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
diff --git a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRSamples/LocalRun.swift b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRSamples/LocalRun.swift
index 10a9885..e6af291 100644
--- a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRSamples/LocalRun.swift
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRSamples/LocalRun.swift
@@ -56,20 +56,23 @@ public struct LocalRun: Sendable {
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
             guard let a = config.answers[stop] else { throw refuse("DR_BAD_REQUEST") }
             try check(stop: stop, seq: seq, kind: a.kind.rawValue, answer: a.answer, payload: payload, word: config.words[stop] ?? "")
         case .hint(let stop, let seq): try hint(stop: stop, seq: seq, left: true)
-        case .item(let stop, let what, let asked): try item(stop: stop, what, asked: asked)
+        case .item(let stop, let what, let asked, let from):
+            guard from == nil else { throw refuse("DR_BAD_REQUEST") }
+            try item(stop: stop, what, asked: asked)
         case .ask(let stop, let i): try ask(stop: stop, i: i)
         }
     }
@@ -290,7 +293,7 @@ public struct LocalRun: Sendable {
     private mutating func item(_ stop: Int, _ what: RunAct.ItemDo, _ asked: Bool) throws {
         guard points != nil else { throw refuse("DR_ORDER") }
         guard !(asked ? askGone : gone).contains(stop) else { return }
-        guard let i = run.items.firstIndex(where: { $0.stop == stop && ($0.from != nil) == asked }) else { throw refuse("DR_ORDER") }
+        guard let i = run.items.firstIndex(where: { $0.stop == stop && ($0.from ?? "") == (asked ? "ask" : "") }) else { throw refuse("DR_ORDER") }
         let it = run.items[i]
         if what == .take {
             guard it.in == .wait else { return }
diff --git a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Host/StoryHost.swift b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Host/StoryHost.swift
index 7908df8..69c8a3c 100644
--- a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Host/StoryHost.swift
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Host/StoryHost.swift
@@ -141,7 +141,7 @@ public struct StoryHost: Equatable, Sendable {
     /// 掷了还没决定要不要重掷。
     private mutating func ask(_ run: RunState?) {
         guard cover == nil, run?.phase == .ask else { return }
-        for spot in [RollSpot.mid, .end] where run?.die(spot)?.canReroll == true { cover = .roll(spot); return }
+        for spot in [RollSpot.mid, .end] where run?.die(spot)?.pendingDecision == true { cover = .roll(spot); return }
     }

     /// 有的站作者说了路上不出球，等到下一站再出。
diff --git a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Host/StoryWeave.swift b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Host/StoryWeave.swift
index 34f98d1..1dac63e 100644
--- a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Host/StoryWeave.swift
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Host/StoryWeave.swift
@@ -27,9 +27,11 @@ public enum StoryWeave {
         let lines = text.split(separator: "\n").filter { !$0.allSatisfy(\.isWhitespace) }
         guard para < lines.count else { return chapters }
         var out = chapters
+        var tail = StoryBlock(id: block.id + "#2", kind: .text(lines[para...].joined(separator: "\n")))
+        tail.events = block.events
         out[at.chapter].blocks.replaceSubrange(at.block...at.block, with: [
             StoryBlock(id: block.id, kind: .text(lines[..<para].joined(separator: "\n"))),
-            StoryBlock(id: block.id + "#2", kind: .text(lines[para...].joined(separator: "\n"))),
+            tail,
         ])
         return out
     }
diff --git a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/StoryContracts.swift b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/StoryContracts.swift
index ba3867b..887cd2d 100644
--- a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/StoryContracts.swift
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/StoryContracts.swift
@@ -99,6 +99,7 @@ public struct StoryBlock: Identifiable, Equatable, Sendable {
     }
     public let id: String
     public var kind: Kind
+    public var events: [StoryBagBlock] = []
     public init(id: String, kind: Kind) { self.id = id; self.kind = kind }
 }

diff --git a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Tools/StoryToolsBag.swift b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Tools/StoryToolsBag.swift
index 6300abf..25ab975 100644
--- a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Tools/StoryToolsBag.swift
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Tools/StoryToolsBag.swift
@@ -79,7 +79,14 @@ public struct StoryBagView: Equatable, Sendable {
     public enum Block: Equatable, Sendable { case bagFull, statFull(StatKind) }
     public static func block(_ act: StoryToolsAct, in read: StoryToolsRead) -> Block? {
         switch act {
-        case .take(.run) where (read.run?.items.filter { $0.in == .bag && !$0.kept }.count ?? 0) >= RunRules.bag: .bagFull
+        case .take(.run), .take(.other):
+            (read.run?.items.filter { $0.in == .bag && !$0.kept }.count ?? 0) >= RunRules.bag ? .bagFull : nil
+        case .use(.other(let stop, let origin)):
+            read.run.flatMap { run in
+                guard let stat = run.items.first(where: { $0.stop == stop && $0.from == origin })?.stat,
+                      let now = run.stat, now[stat] >= run.caps[stat] else { return nil }
+                return .statFull(stat)
+            }
         case .take(.theme(let id)):
             read.bag.flatMap { bag in bag.used + (bag.pending.first { $0.source == .theme(id) }?.slots ?? 1) > bag.capacity ? .bagFull : nil }
         case .use(.run(let stop, let asked)):
@@ -129,7 +136,8 @@ extension StoryThing {
         self.init(source: source, name: item.name, effect: item.stat.map { .stat($0, item.d) } ?? .keepsake,
                   slots: item.kept ? 0 : 1, from: read.stops.first { $0.id == item.stop }?.name,
                   picture: item.img.flatMap(URL.init(string:)) ?? read.pictures[item.id],
-                  waiting: item.in == .wait, canUse: supported && item.stat != nil && item.in == .bag, canDrop: supported)
+                  waiting: item.in == .wait, canUse: origin != "part" && item.stat != nil && item.in == .bag,
+                  canDrop: origin != "part" && !item.kept)
     }
 }

diff --git a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Tools/StoryToolsRead.swift b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Tools/StoryToolsRead.swift
index c01be9b..15557bf 100644
--- a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Tools/StoryToolsRead.swift
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRStory/Tools/StoryToolsRead.swift
@@ -183,6 +183,10 @@ public enum StoryToolsAct: Equatable, Sendable {
     /// 掷骰局的东西走 `POST item`；主题自己的走原来的背包接口。
     public var run: RunAct? {
         switch self {
+        case .take(.other(let stop, let from)): .item(stop: stop, .take, from: from)
+        case .use(.other(let stop, let from)) where from != "part": .item(stop: stop, .use, from: from)
+        case .drop(.other(let stop, let from)) where from != "part" && !from.contains("mid") && !from.contains("end"):
+            .item(stop: stop, .drop, from: from)
         case .use(.run(let stop, let asked)): .item(stop: stop, .use, asked: asked)
         case .drop(.run(let stop, let asked)): .item(stop: stop, .drop, asked: asked)
         case .take(.run(let stop, let asked)): .item(stop: stop, .take, asked: asked)
diff --git a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Tests/SRCoreTests/A4RequestTests.swift b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Tests/SRCoreTests/A4RequestTests.swift
new file mode 100644
index 0000000..f15404c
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
diff --git a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Tests/SRStoryTests/ToolsBagParityTests.swift b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Tests/SRStoryTests/ToolsBagParityTests.swift
index 2216ac0..2b4d5fb 100644
--- a/CheinUI/Sources/L22StoryRun/StoryRunLogic/Tests/SRStoryTests/ToolsBagParityTests.swift
+++ b/CheinUI/Sources/L22StoryRun/StoryRunLogic/Tests/SRStoryTests/ToolsBagParityTests.swift
@@ -144,6 +144,24 @@ final class ToolsBagParityTests: XCTestCase {
         XCTAssertNil(StoryToolsAct.drop(gift.source).run)
     }

+    func testExactItemSource() throws {
+        var run = Samples.run("背包里有东西")
+        run.items = ["ask", "mid", "part"].map { from in
+            var item = RunItem(stop: 1, id: from, in: .wait, name: "最后一件失物", stat: nil, d: 0)
+            item.from = from
+            return item
+        }
+        let read = StoryToolsRead(scope: "u", topic: "最后一件失物", stops: [], run: run)
+        for (item, raw) in zip(StoryBagView(read).waiting, run.items) {
+            let take = try XCTUnwrap(StoryToolsAct.take(item.source).run)
+            XCTAssertTrue(RunRules.allows(take, in: run))
+            XCTAssertEqual(RunRequest.send(take, .init(topicId: "1")).form["from"], raw.from)
+            if raw.from != "ask" { XCTAssertNil(StoryToolsAct.drop(item.source).run) }
+        }
+        run.items.removeFirst()
+        XCTAssertFalse(RunRules.allows(.item(stop: 1, .take, asked: true), in: run))
+    }
+
     func testWalkingVoice() throws {
         let url = try XCTUnwrap(URL(string: "https://example.test/v"))
         let clip = StoryWalkingVoice(occurrence: "1", text: "X", speaker: "X", castId: "a", approvedURL: url)
```
