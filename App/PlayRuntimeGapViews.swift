import SwiftUI

/// The reason a play request gives back. Chinese shows the server's sentence; English, a code, a technical text and an
/// empty reply show our own line.
enum PlayServerReason {
    static func line(_ message: String?, own: String, chinese: Bool) -> String {
        chinese ? (PlayerSafeMessage.display(message) ?? own) : own
    }
    static func line(_ message: String?, own: String, locale: Locale) -> String {
        line(message, own: own, chinese: AppLanguage.interfaceIsChinese(locale))
    }
    /// Nil when there is no sentence to show beside the page's own failure title.
    static func sentence(_ message: String?, locale: Locale) -> String? {
        AppLanguage.interfaceIsChinese(locale) ? PlayerSafeMessage.display(message) : nil
    }
}

/// A text and its button side by side; one under the other at the accessibility text sizes.
@MainActor struct PlayItemRow<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder let content: () -> Content
    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
            : AnyLayout(HStackLayout(spacing: CYSpacing.sm))
        layout { content() }
    }
}

/// games-1223 #2: the check's loader. Inside a List a view that draws no row never runs its `.task`, so the stop
/// page (`PlayExperienceNodeView`) runs this from its stable list host and hands the result to the section.
/// The id carries the binding: `playRuntimeGap` is nil until the topic is known, and without a route session the
/// node and session alone would never change when it arrives. It carries the arrival too: the server offers a check
/// only after it, so a stop page that was open before asks again (QA-482).
@MainActor enum PlayCheckRuntimeLoader {
    struct ID: Hashable { let nodeID: Int; let routeSessionID: Int?; let arrived: Bool; let binding: ObjectIdentifier? }
    static func id(nodeID: Int, routeSessionID: Int?, arrived: Bool = false, binding: PlayRuntimeGapProduction?) -> ID {
        .init(nodeID: nodeID, routeSessionID: routeSessionID, arrived: arrived, binding: binding.map(ObjectIdentifier.init))
    }
    /// Waits before a question that got no answer is asked again. Reads only; leaving the page or a new id ends it.
    nonisolated static let pauses: [Duration] = [.seconds(2), .seconds(5), .seconds(15)]

    /// Nil when there is no binding yet, the stop is done or the server offers no check. Nothing rolls locally.
    /// No answer (no network, a server fault) is not "no check": it is asked again, and what the page had stays.
    /// `keeps`: a check that is not settled stays although the server no longer offers a new one.
    static func load<Runtime>(nodeDone: Bool, shown: Runtime? = nil, keeps: @MainActor (Runtime) -> Bool = { _ in false },
                              pauses: [Duration] = PlayCheckRuntimeLoader.pauses, ask: (@MainActor () async -> PlayCheckAnswer)?,
                              make: @MainActor (JourneyCheckProblem) -> Runtime?) async -> Runtime? {
        guard let ask, !nodeDone else { return nil }
        var waits = pauses[...]
        while true {
            let answer = await ask()
            guard !Task.isCancelled else { return nil }
            switch answer {
            case .check(let problem): return make(problem)
            case .noCheck: return shown.flatMap { keeps($0) ? $0 : nil }
            case .unread:
                guard let wait = waits.popFirst() else { return shown }
                do { try await Task.sleep(for: wait) } catch { return nil }
            }
        }
    }
    static func load(binding: PlayRuntimeGapProduction?, nodeID: Int, routeSessionID: Int?, nodeDone: Bool) async -> PlayCheckRuntime? {
        guard let binding else { return nil }
        let key = Shown(binding: ObjectIdentifier(binding), owner: binding.ownerID, routeSessionID: routeSessionID, nodeID: nodeID)
        let loaded = await load(nodeDone: nodeDone, shown: shown[key]?.runtime, keeps: isOpen, ask: { await binding.checkAnswer(nodeID: nodeID) },
                                make: { binding.checkRuntime(nodeID: nodeID, routeSessionID: routeSessionID, problem: $0) })
        if let loaded, binding.ownerID == key.owner { shown[key] = Kept(runtime: loaded) }
        return loaded
    }

    /// Rolled but not settled, or its result not confirmed yet.
    static func isOpen(_ runtime: PlayCheckRuntime) -> Bool {
        runtime.unknown || runtime.loading || runtime.receipt?.settled == false
    }

    /// The last check of a stop, for one account and one run. The binding owns the runtime.
    private struct Shown: Hashable { let binding: ObjectIdentifier; let owner: Int?; let routeSessionID: Int?; let nodeID: Int }
    private struct Kept { weak var runtime: PlayCheckRuntime? }
    private static var shown: [Shown: Kept] = [:]
}

/// What the server said about a stop's check. `unread`: no answer arrived, which says nothing about the check.
enum PlayCheckAnswer: Equatable {
    case check(JourneyCheckProblem), noCheck, unread

    init(_ response: PlayRuntimeEnvelope) {
        if response.ok { self = JourneyCheckProblem(encounter: response.data).map(PlayCheckAnswer.check) ?? .noCheck }
        else { self = response.status >= 500 || (response.code ?? 500) >= 500 ? .unread : .noCheck }
    }
}

extension PlayRuntimeGapProduction {
    /// The read of `encounterCheck`, with a lost answer kept apart from "no check".
    func checkAnswer(nodeID: Int) async -> PlayCheckAnswer {
        guard nodeID > 0, let client = client() else { return .noCheck }
        var query = ["topicId": String(topicID), "nodeId": String(nodeID)]
        if let activityID { query["activityId"] = String(activityID) }
        do {
            return PlayCheckAnswer(try await client.get("api/play/encounter", query: query))
        } catch PlayRuntimeError.unauthorized {
            return .noCheck
        } catch {
            return .unread
        }
    }
}

/// Mini-program `cy-playkit-journey-check` on the production play grant: hold to roll, the server's
/// dice and verdict, then reroll (luck) or settle. Unknown keeps the original write and only re-reads it.
/// Draws rows only; the runtime comes from `PlayCheckRuntimeLoader` on the page's stable host.
@MainActor struct PlayCheckRuntimeSection: View {
    let runtime: PlayCheckRuntime?
    let nodeDone: Bool
    @Environment(\.locale) private var locale
    @State private var shown = true

    var body: some View {
        if let runtime, shown, !nodeDone { card(runtime) }
        else if runtime != nil, !nodeDone {
            Button { shown = true } label: { Text(verbatim: c("Check", "检定")) }
                .accessibilityIdentifier("play.check.reopen")
        }
    }

    private func c(_ en: String, _ zh: String) -> String { CYKitCopy(locale: locale)(en, zh) }

    /// The distance to the line in the reader's language; `PlayCheckRuntime.marginText` is Chinese only.
    static func marginText(_ receipt: JourneyCheckReceipt?, hidden: Bool, chinese: Bool) -> String {
        if chinese { return PlayCheckRuntime.marginText(receipt, hidden: hidden) }
        guard let receipt, !hidden, let total = receipt.total, let dc = receipt.dc else { return "" }
        let diff = total - dc
        return diff > 0 ? "Over by \(diff)" : diff == 0 ? "Exactly on the line" : "Short by \(-diff)"
    }

    /// Our own notes on an unconfirmed check start with 原检定 and speak of records; the player reads one short line.
    static func reasonText(_ reason: String, unknown: Bool, chinese: Bool) -> String {
        let own = unknown ? (chinese ? "结果未确认，请再次查询" : "Result not confirmed. Check again.")
            : (chinese ? "本次检定未完成，请重试" : "The check didn’t go through. Try again.")
        return PlayServerReason.line(reason.hasPrefix("原检定") ? nil : reason, own: own, chinese: chinese)
    }

    @ViewBuilder private func card(_ model: PlayCheckRuntime) -> some View {
        let receipt = model.receipt
        Section {
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                HStack(spacing: CYSpacing.sm) {
                    Image(systemName: "dice.fill").font(.title3).foregroundStyle(CYColor.textSecondary)
                    Text(verbatim: c("Check", "检定")).cyText(.meta).foregroundStyle(CYColor.textTertiary)
                }.accessibilityHidden(true)
                Text(verbatim: model.problem.skill).cyText(.display).foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("play.check.skill")
                CYDiceTierStrip(tier: model.problem.tier)
                if !model.detailsHidden {
                    DiceD20CanvasView(values: receipt?.dice ?? [], kept: receipt?.kept,
                        rollMode: model.problem.advantage ? "advantage" : (model.problem.disadvantage ? "disadvantage" : "normal"),
                        rolling: model.loading && receipt == nil).frame(maxWidth: .infinity)
                    if let receipt, let dc = receipt.dc, let total = receipt.total {
                        JourneyCheckDCTrack(total: total, dc: dc, success: receipt.success)
                    }
                }
                if let receipt {
                    if let success = receipt.success {
                        // 「过线了 / 没过线」 comes from the receipt; the client never judges.
                        Label { Text(verbatim: success ? c("Over the line", "过线了") : c("Short of the line", "没过线")) }
                            icon: { Image(systemName: success ? "checkmark.seal.fill" : "xmark.seal") }
                            .cyText(.sectionTitle)
                            .foregroundStyle(success ? CYColor.successText : CYColor.warningText)
                            .accessibilityIdentifier("play.check.verdict")
                    }
                    let margin = Self.marginText(receipt, hidden: model.detailsHidden, chinese: AppLanguage.interfaceIsChinese(locale))
                    if !margin.isEmpty { Text(verbatim: margin).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                    if !model.detailsHidden, let nat = JourneyCheckNatTag.key(receipt.nat) { Text(nat).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                    if receipt.settled {
                        if !receipt.text.isEmpty { Text(verbatim: receipt.text).cyText(.body).foregroundStyle(CYColor.textSecondary) }
                        if !receipt.failCostLabel.isEmpty { Text(verbatim: receipt.failCostLabel).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                    }
                }
                if !model.disabledReason.isEmpty {
                    Text(verbatim: Self.reasonText(model.disabledReason, unknown: model.unknown, chinese: AppLanguage.interfaceIsChinese(locale))).cyText(.meta)
                        .foregroundStyle(model.unknown ? CYColor.warningText : CYColor.dangerText)
                        .accessibilityIdentifier("play.check.reason")
                }
                if model.unknown && !model.loading {
                    CYPillButton(verbatim: c("Check the original result", "再次查询"), style: .secondary) { Task { await model.perform(.recover) } }
                        .accessibilityIdentifier("play.check.recover")
                } else if receipt == nil {
                    CYHoldToRollButton(busy: model.loading) { Task { await model.perform(.roll) } }
                        .disabled(!model.canRoll)
                        .accessibilityIdentifier("play.check.roll")
                } else if receipt?.settled == false {
                    if model.canReroll {
                        CYPillButton(verbatim: c("Reroll (luck)", "花幸运重掷"), style: .secondary) { Task { await model.perform(.reroll) } }
                            .accessibilityIdentifier("play.check.reroll")
                    }
                    CYPillButton(verbatim: c("Settle", "结算")) { Task { await model.perform(.settle) } }
                        .disabled(!model.canSettle)
                        .accessibilityIdentifier("play.check.settle")
                }
                if model.loading { ProgressView { Text(verbatim: c("Checking the result…", "正在确认结果…")) } }
                // A failed check still advances: closing never blocks the stop.
                Button { shown = false } label: { Text(verbatim: c("Close", "关闭")) }
                    .cyText(.label).foregroundStyle(CYColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44).accessibilityIdentifier("play.check.close")
            }
            .padding(CYSpacing.xl)
            .background(CYColor.bgElevated, in: RoundedRectangle(cornerRadius: CYRadius.sheet, style: .continuous))
            .cyHaptic(.impactHeavy, trigger: receipt?.dice ?? [])
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16)).listRowBackground(Color.clear)
        }
    }
}

/// `play-hud-overlays.js` `loadPlayContact`: one read per current station while the run screen is open; no phone, no
/// row. mp-journey-b r3: the row itself is the MP 游玩工具 row (`PlayToolsAndLeadSheetView.contact`, dial only, number
/// hidden), so the read and the finished-run end tombstone (`run-session/clear`) live here, off the page list.
@MainActor struct PlayContactReader: ViewModifier {
    let currentNodeID: Int?
    /// False (no current media snapshot) skips both the read and the tombstone.
    let active: Bool
    /// A completed run also leaves the server end tombstone (`run-session/clear`).
    let finished: Bool
    @Binding var contact: PlayContact?
    @Environment(\.playRuntimeGap) private var binding

    func body(content: Content) -> some View {
        content
            .task(id: active && finished) { if active && finished { await binding?.clearRunSessionOnFinish() } }
            .task(id: active ? (currentNodeID ?? 0) : -1) {
                guard active, let binding, let client = binding.client() else { contact = nil; return }
                contact = await PlayContact.read(client: client, scope: binding.scope, currentNodeID: currentNodeID)
            }
    }
}

/// Topic detail 「开局前准备」 (`pages/topic/index` `_loadPrep` / `_buildPrep`). Ticks are local; the
/// play window and `openNow` are the server's. Platform rules stay server-side at start.
@MainActor struct PlayTopicPrepSection: View {
    let topicID: Int
    /// R7-PC-B1-5 (r1 PC-B-1-4): MP prep layer 开始游玩, enabled once every item is ticked. Nil hides it.
    var onStart: (() -> Void)? = nil
    @Environment(\.playRuntimeTopicClient) private var makeClient
    @Environment(\.playOrientSafety) private var checkOrientSafety
    @Environment(\.locale) private var locale
    @State private var read: PlayTopicSetup.Read?
    @State private var loading = false
    @State private var ticked: Set<Int> = []
    @State private var showing = false
    @State private var checkingSafety = false
    @State private var safetyRefused = false
    @State private var safetyLine: String?

    var body: some View {
        Group {
            if makeClient != nil {
                if loading {
                    Section {
                        CYSkeleton(variant: .row, labelText: Text(verbatim: CYKitCopy(locale: locale)("Loading…", "加载中…")))
                            .listRowBackground(Color.clear)
                            .accessibilityIdentifier("play.prep.loading")
                    }
                }
                else if case .failed = read {
                    Section {
                        CYSectionFailure {
                            Text(verbatim: CYKitCopy(locale: locale)("Pre-game prep failed to load", "开局前准备加载失败"))
                        } actions: {
                            Button { Task { await load() } } label: { Text(verbatim: CYKitCopy(locale: locale)("Retry", "重试")) }
                                .accessibilityIdentifier("play.prep.retry")
                        }
                    }
                } else if case .loaded(let setup) = read {
                    Section {
                        Button { showing = true } label: {
                            Label { Text(verbatim: setup.rowText(ticked: ticked)) }
                                icon: { Image(systemName: setup.closed ? "clock" : setup.ready(ticked: ticked) ? "checkmark.circle" : "info.circle") }
                        }.accessibilityIdentifier("play.prep.row")
                    }
                    .cySheet(isPresented: $showing) {
                        sheet(setup)
                            .cyDomainSheet(detents: [.half, .full])
                            .themeDomain(.player)
                    }
                }
            }
        }
        .task(id: topicID) { if read == nil { await load() } }
    }

    private func load() async {
        guard let client = makeClient?() else { read = nil; return }
        loading = true
        read = await PlayTopicSetup.read(client: client, topicID: topicID)
        loading = false
    }

    private func sheet(_ setup: PlayTopicSetup) -> some View {
        NavigationStack {
            List {
                if !setup.windowText.isEmpty {
                    Section { LabeledContent(CYKitCopy(locale: locale)("Play window", "可玩时段"), value: setup.windowText) }
                }
                Section {
                    ForEach(setup.items) { item in
                        Toggle(isOn: Binding(get: { ticked.contains(item.index) },
                                             set: { if $0 { ticked.insert(item.index) } else { ticked.remove(item.index) } })) {
                            Text(verbatim: item.text)
                        }
                    }
                }
                if let onStart, !setup.closed {
                    Section {
                        Button {
                            Task { @MainActor in await beginStart(onStart) }
                        } label: {
                            Text("play.prep.start").frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                        }
                        .buttonStyle(.cyPrimary(fullWidth: true))
                        .disabled(!setup.ready(ticked: ticked) || checkingSafety || safetyRefused)
                        .accessibilityIdentifier("play.prep.start")
                    } footer: {
                        if let safetyLine {
                            Text(verbatim: safetyLine).accessibilityIdentifier("play.prep.safety")
                        } else if !setup.ready(ticked: ticked) { Text("play.prep.startHint") }
                    }
                    .listRowBackground(Color.clear)
                }
            }
            .navigationTitle(Text(verbatim: CYKitCopy(locale: locale)("Pre-game prep", "开局前准备"))).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button { showing = false } label: { Text(verbatim: CYKitCopy(locale: locale)("Done", "完成")) } } }
        }
    }

    /// Check `PlayerOrientSafetyDecision` before dismissing. A nil host (fixtures) proceeds without a request.
    /// Refuse disables start. Retry leaves the sheet open for another tap.
    private func beginStart(_ onStart: @escaping () -> Void) async {
        guard !checkingSafety, !safetyRefused else { return }
        checkingSafety = true
        if let checkOrientSafety {
            switch await checkOrientSafety(topicID) {
            case .proceed:
                safetyLine = nil
            case .refused(let line):
                safetyRefused = true
                safetyLine = safetyText(refused: true, line)
                checkingSafety = false
                return
            case .retry(let line):
                safetyLine = safetyText(refused: false, line)
                checkingSafety = false
                return
            }
        }
        showing = false
        // Let this sheet finish closing before the host presents the next one.
        try? await Task.sleep(nanoseconds: 400_000_000)
        checkingSafety = false
        onStart()
    }

    /// The reason is the server's in Chinese; English has its own line.
    private func safetyText(refused: Bool, _ line: String) -> String {
        let copy = CYKitCopy(locale: locale)
        let own = refused ? copy("You can’t start this topic right now.", "现在不能开始这个主题") : copy("Couldn’t check. Try again.", "网络异常，请重试")
        return PlayServerReason.line(line, own: own, locale: locale)
    }
}

/// Personal theme gameplay (`theme-backpack.js` `_themeGameplayCommand` / `_readThemeRewardPreview`).
/// QUEST_RESOLVE and FACILITY_USE read the reward preview first; the action carries its `previewVersion`.
/// While a command is unconfirmed, every tap resends that same command (same `actionId`), never a new one.
@MainActor @Observable final class PlayThemeGameplayFlow {
    struct Preview: Equatable {
        let operation: String; let contentID: String; let selections: [String: PlayWireValue]; let pack: PlayThemeRewardPreview
    }
    private(set) var busy = false
    private(set) var unknown = false
    private(set) var error = ""
    private(set) var preview: Preview?
    /// The shown pack no longer matches the discard choice (its re-read failed); confirm stays off.
    private(set) var previewStale = false
    private(set) var pendingCommand: [String: PlayWireValue]?

    func start(operation: String, contentID: String, costOption: Int?, choiceKey: String?, view: PlayWireValue,
               client: PlayRuntimeClient?, applied: @escaping @MainActor (PlayWireValue) async -> Void) async {
        guard !busy else { return }
        guard let client else { error = appLocalized("i18nR3.actionFailed", locale: .current); return }
        if let pendingCommand { await send(pendingCommand, client: client, applied: applied); return }
        var selections: [String: PlayWireValue] = [:]
        if let costOption { selections["costOption"] = .integer(Int64(costOption)) }
        if let choiceKey, !choiceKey.isEmpty { selections["choiceKey"] = .string(choiceKey) }
        if ["QUEST_RESOLVE", "FACILITY_USE"].contains(operation) {
            busy = true; error = ""
            let read = await PlayThemeGameplayExchange.preview(client: client, view: view, operation: operation,
                contentID: contentID, choices: selections)
            busy = false
            guard let pack = read.pack else { error = Self.previewError(read.error); return }
            preview = Preview(operation: operation, contentID: contentID, selections: selections, pack: pack)
            previewStale = false
            return
        }
        guard let command = PlayThemeGameplayExchange.command(view: view, operation: operation, contentID: contentID,
            actionID: PlayThemeGameplayExchange.newActionID(), selections: selections) else { error = appLocalized("i18nR3.actionFailed", locale: .current); return }
        await send(command, client: client, applied: applied)
    }

    /// `changeThemeRewardDiscard`: the player gives up part of this action's own new rewards, and the preview
    /// is read again with `discardRewards`. Until that read succeeds the old pack cannot be confirmed.
    func setDiscard(itemID: String, quantity: Int, view: PlayWireValue, client: PlayRuntimeClient?) async {
        guard !busy else { return }
        guard let client else { error = appLocalized("i18nR3.actionFailed", locale: .current); return }
        guard let preview, let owner = preview.pack.owners.first(where: \.own),
              let row = owner.rewards.first(where: { $0.itemId == itemID }) else { return }
        guard quantity >= 0, quantity <= row.quantity else {
            error = W8Text.t("放弃数量须为 0 到本次奖励数量之间的整数", "Give up a whole number from 0 to this reward’s quantity"); return
        }
        let rows = owner.rewards.map { reward -> PlayThemeRewardGrantRow in
            var reward = reward
            if reward.itemId == itemID { reward.discard = quantity }
            return reward
        }
        var selections = preview.selections
        selections["discardRewards"] = .array(PlayThemeRewardsRules.selection(rows).map {
            .object(["itemId": .string($0.itemId), "quantity": .integer(Int64($0.quantity))])
        })
        await reread(preview: preview, selections: selections, view: view, client: client)
    }

    /// 重新读取: after a failed read the discard choice is cleared and every reward is read again.
    func rereadPreview(view: PlayWireValue, client: PlayRuntimeClient?) async {
        guard !busy, let preview else { return }
        guard let client else { error = appLocalized("i18nR3.actionFailed", locale: .current); return }
        var selections = preview.selections
        if previewStale { selections["discardRewards"] = nil }
        await reread(preview: preview, selections: selections, view: view, client: client)
    }

    private func reread(preview: Preview, selections: [String: PlayWireValue], view: PlayWireValue, client: PlayRuntimeClient) async {
        busy = true; error = ""
        let read = await PlayThemeGameplayExchange.preview(client: client, view: view, operation: preview.operation,
            contentID: preview.contentID, choices: selections)
        busy = false
        guard let pack = read.pack else { previewStale = true; error = Self.previewError(read.error); return }
        previewStale = false
        self.preview = Preview(operation: preview.operation, contentID: preview.contentID, selections: selections, pack: pack)
    }

    func confirmPreview(view: PlayWireValue, client: PlayRuntimeClient?, applied: @escaping @MainActor (PlayWireValue) async -> Void) async {
        guard !busy, let preview, !preview.pack.overflow, !previewStale else { return }
        guard let client else { error = appLocalized("i18nR3.actionFailed", locale: .current); return }
        var selections = preview.selections
        selections["previewVersion"] = .string(preview.pack.previewVersion)
        self.preview = nil
        guard let command = PlayThemeGameplayExchange.command(view: view, operation: preview.operation, contentID: preview.contentID,
            actionID: PlayThemeGameplayExchange.newActionID(), selections: selections) else { error = appLocalized("i18nR3.actionFailed", locale: .current); return }
        await send(command, client: client, applied: applied)
    }

    func cancelPreview() { if !busy { preview = nil; previewStale = false } }

    func retry(client: PlayRuntimeClient?, applied: @escaping @MainActor (PlayWireValue) async -> Void) async {
        guard !busy, let pendingCommand else { return }
        guard let client else { error = appLocalized("i18nR3.actionUnknownRetry", locale: .current); return }
        await send(pendingCommand, client: client, applied: applied)
    }

    private static func previewError(_ message: String) -> String {
        PlayServerReason.line(message, own: W8Text.t("奖励预览加载失败，请重试", "The reward preview didn’t load. Try again."), chinese: W8Text.isChinese)
    }

    private func send(_ command: [String: PlayWireValue], client: PlayRuntimeClient,
                      applied: @MainActor (PlayWireValue) async -> Void) async {
        pendingCommand = command; busy = true; error = ""
        let outcome = await PlayThemeGameplayExchange.action(client: client, command: command)
        busy = false
        switch outcome {
        case .applied(let receipt):
            pendingCommand = nil; unknown = false
            await applied(receipt)
        case .rejected(let message):
            pendingCommand = nil; unknown = false
            error = PlayServerReason.line(message, own: appLocalized("i18nR3.actionFailed", locale: .current), chinese: W8Text.isChinese)
        case .notedUnknown(let message):
            unknown = true
            error = PlayServerReason.line(message, own: appLocalized("i18nR3.actionUnknownRetry", locale: .current), chinese: W8Text.isChinese)
        case .unknown:
            unknown = true; error = appLocalized("i18nR3.actionUnknownRetry", locale: .current)
        }
    }
}

@MainActor struct PlayThemeGameplayFlowSection: View {
    let flow: PlayThemeGameplayFlow
    let view: PlayWireValue
    let client: @MainActor () -> PlayRuntimeClient?
    let applied: @MainActor (PlayWireValue) async -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        if flow.preview != nil || !flow.error.isEmpty || flow.busy {
            Section {
                if let preview = flow.preview {
                    let copy = CYKitCopy(locale: locale)
                    // G8 tools_popups #37 (MP theme-backpack.wxml:80): 奖励预览 + its one-line purpose.
                    Text("playx.backpack.preview.title").cyText(.cardTitle)
                    Text("playx.backpack.preview.purpose").cyText(.meta).foregroundStyle(.secondary)
                    ForEach(preview.pack.owners.filter(\.own)) { owner in
                        ForEach(owner.rewards) { reward in
                            LabeledContent(reward.name) { Text(verbatim: "×\(reward.quantity)").monospacedDigit() }
                            // `changeThemeRewardDiscard`: give up part of this reward; the preview is read again.
                            Stepper(value: Binding(get: { reward.discard }, set: { quantity in
                                Task { await flow.setDiscard(itemID: reward.itemId, quantity: quantity, view: view, client: client()) }
                            }), in: 0...max(0, reward.quantity)) {
                                Text(verbatim: copy("Give up \(reward.name): \(reward.discard) of \(reward.quantity)",
                                                    "放弃 \(reward.name)：\(reward.discard) / 本次共 \(reward.quantity) 件"))
                                    .cyText(.bodyCompact)
                            }
                            .disabled(flow.busy)
                            .accessibilityLabel(Text(verbatim: copy("Give up \(reward.name)", "放弃 \(reward.name)")))
                            .accessibilityValue(Text("a11y.value.ofTotal \(reward.discard) \(reward.quantity)"))
                            .accessibilityIdentifier("play.gameplay.discard.\(reward.itemId)")
                        }
                        // MP :83 领取后的装载 N / M 格.
                        LabeledContent("playx.backpack.preview.load") { Text("playx.backpack.slots \(owner.finalUsed) \(owner.capacity)").monospacedDigit().accessibilityLabel(Text("a11y.value.ofTotal \(owner.finalUsed) \(owner.capacity)")) }
                    }
                    if preview.pack.overflow {
                        Text(verbatim: copy("Not enough room. Give up part of this reward to continue.", "容量不足，需调整本次奖励"))
                            .foregroundStyle(CYColor.warningText)
                    }
                    if flow.previewStale {
                        Button { Task { await flow.rereadPreview(view: view, client: client()) } } label: {
                            Text(verbatim: copy("Read again", "重新读取"))
                        }.disabled(flow.busy).accessibilityIdentifier("play.gameplay.reread")
                    }
                    // MP :85 确认装载, a11y 确认奖励装载并完成动作.
                    CYPillButton("playx.backpack.preview.confirm") {
                        Task { await flow.confirmPreview(view: view, client: client(), applied: applied) }
                    }.disabled(preview.pack.overflow || flow.previewStale || flow.busy)
                    .accessibilityLabel(Text("playx.backpack.preview.confirm.a11y"))
                    .accessibilityIdentifier("play.gameplay.confirm")
                    Button { flow.cancelPreview() } label: { Text(verbatim: CYKitCopy(locale: locale)("Cancel", "取消")) }
                }
                if flow.busy { ProgressView { Text(verbatim: CYKitCopy(locale: locale)("Checking the result…", "正在确认结果…")) } }
                if !flow.error.isEmpty {
                    Text(verbatim: flow.error).foregroundStyle(flow.unknown ? CYColor.warningText : CYColor.dangerText)
                        .accessibilityIdentifier("play.gameplay.error")
                }
                if flow.unknown {
                    Button { Task { await flow.retry(client: client(), applied: applied) } } label: {
                        Text(verbatim: CYKitCopy(locale: locale)("Submit again", "重新提交"))
                    }.disabled(flow.busy).accessibilityIdentifier("play.gameplay.retry")
                }
            }
        }
    }
}
