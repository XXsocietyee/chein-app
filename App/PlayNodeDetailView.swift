import SwiftUI

@MainActor
struct PlayNodeDetailView: View {
    let nodeID: Int
    let model: PlayViewModel
    @State private var answer = ""
    @StateObject private var reviewOwner: PlayAnswerReviewPresentation
    @State private var answerReviewIssue: PlayLoadIssue?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Environment(\.externalGameSession) private var externalGameSession
    @State private var extGameStore = ExternalGameStore()
    @State private var extReviewModel: ExternalGameReviewModel?
    @State private var launchingExtGame: InstalledExternalGame?
    @State private var isLaunchingExtGame = false
    @State private var gameVisit = UUID()
    @State private var extGameIssue: String?
    init(nodeID: Int, model: PlayViewModel) {
        self.nodeID = nodeID; self.model = model
        _reviewOwner = StateObject(wrappedValue: PlayAnswerReviewPresentation(model: model))
    }
    var body: some View {
        reviewedNode
            .onChange(of: externalGameSession?.token) { _, _ in retireGame() }
            .onChange(of: model.visibleSnapshot?.result.contentVersion) { _, _ in retireGame() }
            .onChange(of: model.visibleSnapshot?.route?.sessionID) { _, _ in retireGame() }
            .onChange(of: model.visibleSnapshot?.result.teamID) { _, _ in retireGame() }
            .cySheet(isPresented: gamePresented) { gameRunner.cySheet(detents: [.large]) }
    }

    private var gamePresented: Binding<Bool> {
        Binding(get: { launchingExtGame != nil }, set: { if !$0 { launchingExtGame = nil } })
    }

    private var reviewedNode: some View {
        Group {
            if model.reader.identity == nil {
                PlayIssueView(issue: .init(APIError.unauthorized))
            } else if model.isLoading {
                CYSkeleton(label: "play.loading").padding(CYSpacing.pageHorizontal)
            } else if let issue = model.visibleIssue {
                VStack {
                    if let receipt = model.visibleReceipt { PlayReceiptView(receipt: receipt).padding() }
                    PlayIssueView(issue: issue) { Task { await model.load(keepingReceipt: true) } }
                }
            } else if let snapshot = model.visibleSnapshot,
                      snapshot.availability != .registrationRequired,
                      let node = snapshot.visibleNodes.first(where: { $0.id == nodeID }) {
                detail(node, snapshot: snapshot)
            } else {
                CYEmptyState(systemImage: "lock", "play.node.unavailable", detail: "play.node.unavailable.detail")
            }
        }
        .privacySensitive()
        .appNavigationTitle("play.node.title")
        .navigationBarTitleDisplayMode(.inline)
        .background { PlayAnswerReviewRoot(owner: reviewOwner).frame(width: 0, height: 0) }
        .background {
            if let offered = reviewOwner.review {
                PlayAnswerReviewPresenter(owner: reviewOwner, offered: offered).id(offered.id)
            }
        }
        .onAppear { reviewOwner.appear(active: scenePhase == .active) }
        .onDisappear { reviewOwner.disappear(); if !reviewOwner.hasVisibleVisit { answer = "" } }
        .onChange(of: scenePhase) { _, value in reviewOwner.sceneChanged(active: value == .active) }
        .onChange(of: model.reader.identity) { _, _ in reviewOwner.reset(); answer = ""; retireGame() }
        .onChange(of: nodeID) { _, _ in reviewOwner.reset(); answer = ""; retireGame() }
        .onChange(of: model.visibleSnapshot) { _, _ in answer = ""; answerReviewIssue = nil; reviewOwner.discardInvalidUnclaimedReview() }
        .onChange(of: reviewOwner.readGeneration) { _, _ in reviewOwner.discardInvalidUnclaimedReview() }
    }

    @ViewBuilder
    private var gameRunner: some View {
        if let game = launchingExtGame, let snapshot = model.visibleSnapshot,
           let binding = snapshot.playableExternalGame(at: nodeID), binding.gameID == game.manifest.id,
           binding.version == nil || binding.version == game.manifest.version {
            let visit = gameVisit
            ExternalGameRunnerSheet(
                store: extGameStore,
                game: game,
                session: externalGameSession,
                review: ensuredExtModel(),
                nodeContext: ExternalGameNodePlayContext(nodeID: nodeID, scope: snapshot.scope),
                onResultSubmitted: { outcome in
                    if visit == gameVisit, outcome.nodeCompleted, model.visibleSnapshot == snapshot {
                        Task { await model.load(keepingReceipt: true) }
                    }
                }
            )
        }
    }

    private func ensuredExtModel() -> ExternalGameReviewModel {
        if let extReviewModel { return extReviewModel }
        let m = ExternalGameReviewModel(store: extGameStore)
        extReviewModel = m
        return m
    }

    private func retireGame() {
        gameVisit = UUID(); launchingExtGame = nil; extGameIssue = nil
        isLaunchingExtGame = false; extReviewModel = nil
    }

    private func launchBoundExternalGame(_ binding: PlayNodeExternalGameBinding, visit: UUID) async {
        guard visit == gameVisit, !isLaunchingExtGame, let externalGameSession,
              let snapshot = model.visibleSnapshot, snapshot.playableExternalGame(at: nodeID) == binding else { return }
        isLaunchingExtGame = true
        extGameIssue = nil
        defer { if visit == gameVisit { isLaunchingExtGame = false } }
        let rm = ensuredExtModel()
        if !extGameStore.installedGames.contains(where: { $0.manifest.id == binding.gameID }) {
            await rm.install(gameID: binding.gameID, session: externalGameSession)
        }
        guard !Task.isCancelled, visit == gameVisit, model.visibleSnapshot == snapshot else { return }
        if let installed = extGameStore.installedGames.first(where: { $0.manifest.id == binding.gameID }),
           binding.version == nil || binding.version == installed.manifest.version {
            launchingExtGame = installed
        } else {
            extGameIssue = rm.notice.isEmpty ? W8Text.t("无法下载或解锁此游戏。", "Could not load external game.") : rm.notice
        }
    }
    private func detail(_ node: PlayNode, snapshot: PlaySnapshot) -> some View {
        let availability = snapshot.answerAvailability(for: node)
        let selectedAnswer = model.acceptedChoice(for: nodeID) ?? answer
        let offeredAnswer = reviewOwner.capture(nodeID: nodeID)
        return ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.section) {
            LiquidFormSection {
                PlayStationArtwork(image: PlayStationImageResolver.station(for: node, in: snapshot.result), title: node.playerName ?? "")
                    .accessibilityIdentifier("play.node.artwork")
                if let name = node.playerName, !name.isEmpty { Text(verbatim: name).cyText(.display).foregroundStyle(CYColor.textPrimary) }
                else { Text("play.node.untitled").cyText(.display).foregroundStyle(CYColor.textPrimary) }
                if node.addressHidden != true, let address = node.address, !address.isEmpty {
                    Label { Text(verbatim: address) } icon: { Image(systemName: "mappin.and.ellipse") }
                }
                CYStatusChip(LocalizedStringKey(snapshot.isDone(node) ? "play.node.completed" : snapshot.isLocked(node) ? "play.node.locked" : "play.node.open"),
                             tone: snapshot.isDone(node) ? .success : snapshot.isLocked(node) ? (node.weatherLocked == true ? .warning : .neutral) : .info,
                             systemImage: nodeStatusIcon(snapshot: snapshot, node: node).systemImage)
                    .accessibilityIdentifier("play.node.status")
                if !snapshot.isDone(node), snapshot.isLocked(node), node.weatherLocked == true {
                    CYStatusChip(
                        verbatim: CoreLoopCopy(locale: locale).t("需天气/时段条件解锁", "Weather Condition Gate"),
                        tone: .warning,
                        systemImage: "cloud.sun.rain.fill"
                    )
                    .accessibilityIdentifier("play.node.weatherLocked")
                }
                if let reason = snapshot.lockReason(node), !reason.isEmpty { Text(verbatim: reason) }
                if let note = snapshot.result.timeNote, snapshot.availability != .active, !note.isEmpty { Text(verbatim: note) }
                if let hours = node.businessTime, !hours.isEmpty { LabeledContent("play.businessTime") { Text(verbatim: hours) } }
                // MP play-open-state.js: 营业中 / 即将打烊 / 已打烊, from the server or the hours; nothing when unknown.
                if let open = PlayOpenState.resolve(openStatus: node.openStatus, businessTime: node.businessTime) {
                    LabeledContent("play.openStatus") {
                        switch open {
                        case .open(let text): CYStatusChip(verbatim: text, tone: .success, systemImage: "clock")
                        case .soon(let text): CYStatusChip(verbatim: text, tone: .warning, systemImage: "clock.badge.exclamationmark")
                        case .off(let text): CYStatusChip(verbatim: text, tone: .neutral, systemImage: "moon.zzz")
                        }
                    }
                    .accessibilityIdentifier("play.node.openState")
                }
            }
            if snapshot.isStoryLocked(node) {
                LiquidFormSection {
                    CYStatusChip("playFree.story.locked", tone: .neutral, systemImage: "lock.fill")
                        .accessibilityLabel(Text("playFree.story.locked.a11y"))
                    Text("playFree.story.lockedCard").font(.subheadline)
                }
            } else if !snapshot.isLocked(node) {
                if let story = node.storyText, !story.isEmpty { LiquidFormSection("play.story") { Text(verbatim: story) } }
                if let description = node.playerDescription, !description.isEmpty { LiquidFormSection("play.description") { Text(verbatim: description) } }
                if let title = node.gameTitle, !title.isEmpty {
                    LiquidFormSection("play.task") {
                        Text(verbatim: title).cyText(.cardTitle)
                        if let rules = node.playerRuleInstructions { Text(verbatim: rules) }
                        if let materials = node.requiredMaterials, !materials.isEmpty { LabeledContent("play.materials") { Text(verbatim: materials) } }
                        if let duration = node.durationMinutes { LabeledContent("play.duration") { Text(verbatim: String(duration)) } }
                        if let players = node.players, !players.isEmpty { LabeledContent("play.players") { Text(verbatim: players) } }
                        if let difficulty = node.difficulty, !difficulty.isEmpty { LabeledContent("play.difficulty") { Text(verbatim: difficulty) } }
                    }
                }
                if let ext = node.externalGame {
                    LiquidFormSection(W8Text.t("节点挑战小游戏", "Stop mini-game")) {
                        Text(verbatim: ext.gameName ?? ext.gameID).cyText(.cardTitle)
                            .accessibilityIdentifier("play.node.externalGame.title")
                        if let minScore = ext.minScore, minScore > 0 {
                            Text(verbatim: W8Text.t("通关要求：得分 ≥ \(minScore)", "Min score: \(minScore)"))
                                .cyText(.meta)
                        }
                        if let extGameIssue {
                            Text(verbatim: extGameIssue).cyText(.meta).foregroundStyle(CYColor.dangerText)
                        }
                        Button(isLaunchingExtGame ? W8Text.t("正在准备小游戏…", "Loading game…") : W8Text.t("启动外部小游戏", "Launch External Game")) {
                            let visit = gameVisit
                            Task { await launchBoundExternalGame(ext, visit: visit) }
                        }
                        .disabled(isLaunchingExtGame || externalGameSession == nil || snapshot.playableExternalGame(at: nodeID) != ext)
                        .accessibilityLabel(Text(verbatim: isLaunchingExtGame ? W8Text.t("正在准备小游戏", "Loading game") : W8Text.t("启动外部小游戏 \(ext.gameName ?? ext.gameID)", "Launch \(ext.gameName ?? ext.gameID)")))
                        .accessibilityIdentifier("play.node.externalGame.launch")
                    }
                    .accessibilityIdentifier("play.node.externalGame")
                }
                if let question = node.question, !question.isEmpty {
                    LiquidFormSection("play.question") {
                        Text(verbatim: question).accessibilityIdentifier("play.question")
                        if node.validationMethod == 3, let options = node.options {
                            ForEach(options.keys.sorted(), id: \.self) { key in
                                Button {
                                    guard availability.canAnswer, !model.isSubmitting, !model.needsProgressCheck else { return }
                                    answer = key
                                } label: {
                                    HStack(alignment: .top) {
                                        Image(systemName: selectedAnswer == key ? "largecircle.fill.circle" : "circle").foregroundStyle(selectedAnswer == key ? CYColor.textPrimary : CYColor.textTertiary)
                                        Text(verbatim: key + ". " + (options[key] ?? ""))
                                    }.frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(.plain)
                                .disabled(!availability.canAnswer || model.isSubmitting || model.needsProgressCheck)
                                .accessibilityAddTraits(selectedAnswer == key ? .isSelected : [])
                                .accessibilityIdentifier("play.option.\(key)")
                            }
                        } else if availability == .text {
                            TextField("play.answer.placeholder", text: $answer, axis: .vertical)
                                .textInputAutocapitalization(.never).autocorrectionDisabled()
                                .disabled(model.isSubmitting || model.needsProgressCheck)
                                .accessibilityIdentifier("play.answer.input")
                        }
                    }
                }
            }
            if let receipt = model.visibleReceipt, receipt.nodeID == nodeID { LiquidFormSection { PlayReceiptView(receipt: receipt) } }
            LiquidFormSection {
                if answerReviewIssue != nil {
                    Text(verbatim: reviewLocalized("expired")).accessibilityIdentifier("play.answer.review.issue")
                }
                if let issue = model.actionIssue {
                    if let message = issue.message, !message.isEmpty { Text(verbatim: message) }
                    else { Text("play.answer.failed") }
                }
                if model.isSubmitting {
                    ProgressView("play.answer.submitting").accessibilityIdentifier("play.answer.submitting")
                } else if model.needsProgressCheck {
                    Text("play.answer.checkProgress").foregroundStyle(CYColor.textSecondary)
                    CYPillButton("play.answer.refreshProgress", style: .secondary) { Task { await model.load(keepingReceipt: true) } }
                        .disabled(model.isLoading || model.isSubmitting)
                        .accessibilityIdentifier("play.answer.refreshProgress")
                } else if availability.canAnswer {
                    if model.reader.supportsAnswerSubmission {
                        Text("play.answer.instructions").cyText(.meta).foregroundStyle(CYColor.textTertiary)
                        CYPillButton(verbatim: reviewLocalized("review")) {
                            do {
                                try reviewOwner.prepare(answer: answer, offered: offeredAnswer)
                                answerReviewIssue = nil
                            } catch { answerReviewIssue = PlayLoadIssue(error) }
                        }
                        .disabled(answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.isSubmitting || !model.reader.canSubmitAnswer)
                        .accessibilityIdentifier("play.answer.submit")
                    } else { Text("play.answer.readOnly").foregroundStyle(.secondary) }
                } else {
                    Text(LocalizedStringKey(availability.detailKey)).foregroundStyle(.secondary)
                }
            }
            if let perk = node.perk {
                LiquidFormSection("playx.perk.title") {
                    if perk.included == true { Text("playx.perk.included") }
                    if let spend = perk.extraSpendText, !spend.isEmpty { Text(verbatim: spend) }
                    if perk.reserveRequired == true { Text("playx.perk.reserve") }
                }
            }
            if snapshot.isDone(node) {
                LiquidFormSection("play.result") {
                    if let xp = node.xp { LabeledContent("play.xp") { Text(verbatim: String(xp)) } }
                    else { Text("play.xp.unknown") }
                    if let score = node.puzzleScore { LabeledContent("play.puzzleScore") { Text(verbatim: String(score)) } }
                    if let presented = PlayCompletionModePresentation(raw: node.completionMode) {
                        LabeledContent("play.completionMode") { Text(LocalizedStringKey(presented.titleKey)) }
                    } else if let mode = node.completionMode, !mode.isEmpty {
                        LabeledContent("play.completionMode") { Text(verbatim: mode) }
                    }
                }
            }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x4)
        }
        .scrollDismissesKeyboard(.interactively)
        .cyLiquidCanvas()
        .accessibilityIdentifier("play.nodeDetail")
    }
    private enum NodeStatusIcon {
        case done, weatherLocked, locked, open
        var systemImage: String {
            switch self {
            case .done: return "checkmark.seal.fill"
            case .weatherLocked: return "cloud.rain.fill"
            case .locked: return "lock.fill"
            case .open: return "play.circle"
            }
        }
    }

    private func nodeStatusIcon(snapshot: PlaySnapshot, node: PlayNode) -> NodeStatusIcon {
        if snapshot.isDone(node) { return .done }
        if snapshot.isLocked(node) { return node.weatherLocked == true ? .weatherLocked : .locked }
        return .open
    }

    private func reviewLocalized(_ key: String) -> String {
        String(localized: LocalizedStringResource(String.LocalizationValue(key), table: "PlayAnswerReview", locale: locale))
    }
}

/// Liquid Dark stand-in for a `Form` `Section`: optional 13 pt text2 header, one `CYGroupedCard`, optional meta footer (std-refs §6).
private struct LiquidFormSection<Header: View, Content: View, Footer: View>: View {
    private let header: Header
    private let content: Content
    private let footer: Footer
    init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Header, @ViewBuilder footer: () -> Footer) {
        self.header = header(); self.content = content(); self.footer = footer()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            header.cyText(.label).foregroundStyle(CYDS.Tone.text2)
            CYGroupedCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            footer.cyText(.meta).foregroundStyle(CYDS.Tone.text2)
        }
    }
}

extension LiquidFormSection where Header == EmptyView, Footer == EmptyView {
    init(@ViewBuilder content: () -> Content) { self.init(content: content, header: { EmptyView() }, footer: { EmptyView() }) }
}

extension LiquidFormSection where Header == Text, Footer == EmptyView {
    init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { Text(titleKey) }, footer: { EmptyView() })
    }
    @_disfavoredOverload
    init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { Text(title) }, footer: { EmptyView() })
    }
}

extension LiquidFormSection where Header == EmptyView {
    init(@ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.init(content: content, header: { EmptyView() }, footer: footer)
    }
}

extension LiquidFormSection where Footer == EmptyView {
    init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Header) {
        self.init(content: content, header: header, footer: { EmptyView() })
    }
}
