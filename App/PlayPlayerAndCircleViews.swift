import SwiftUI

@MainActor struct PlayPlayerSessionView: View {
    @Bindable var model: PlayPlayerGameCoordinator
    var deviceModel: ((Int) -> PlayDeviceCaptureCoordinator)? = nil
    @State private var evidenceTarget: PlayerTaskEvidenceTarget?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @StateObject private var actionReview: PlayPlayerActionReviewController
    @FocusState private var focusedNode: Int?
    private var sameModel: Bool { actionReview.model === model }
    private var canAct: Bool { sameModel && actionReview.canInteract }
    init(model: PlayPlayerGameCoordinator, deviceModel: ((Int) -> PlayDeviceCaptureCoordinator)? = nil) {
        self.model = model; self.deviceModel = deviceModel
        _actionReview = StateObject(wrappedValue: .init(model: model))
    }
    @State private var issue: PlayExperienceError?
    /// MP index.js f945f086: after an applied PLAYER_SUBMIT, a toast 任务已提交 (证据已记录 for an evidence-only photo task).
    @State private var submitToast: String?
    @State private var submissionReadback: PlayPlayerSubmissionReadback?
    @State private var teamReadback: PlayPlayerTeamReadback?
    @State private var leaderboardReadback: PlayPlayerLeaderboardReadback?
    /// The server's outcome word for a player; the wire value itself is never shown.
    static func outcomeKey(_ outcome: String) -> LocalizedStringKey {
        switch outcome {
        case "APPLIED": return "sharedPlan.outcome.applied"
        case "FAILED": return "sharedPlan.outcome.failed"
        default: return "playx.phase.unknown"
        }
    }
    /// MP role icon map (NAVIGATOR / OBSERVER / RECORDER / NEGOTIATOR / DECODER), else a star.
    static func roleSymbol(_ code: String) -> String {
        switch code {
        case "NAVIGATOR": return "safari"
        case "OBSERVER": return "magnifyingglass"
        case "RECORDER": return "camera"
        case "NEGOTIATOR": return "bubble.left.and.bubble.right"
        case "DECODER": return "qrcode.viewfinder"
        default: return "star"
        }
    }
    var body: some View {
        let ticket = sameModel ? actionReview.capture() : nil
        ScrollViewReader { proxy in
        List {
            Section {
                LabeledContent("playx.state") { PlayRuntimePhaseText(phase: model.phase) }
                CYPillButton("playx.refresh", style: .secondary) {
                    if let readback = submissionReadback { Task { await readback.refresh() } }
                }
                    .listRowBackground(Color.clear)
                    .disabled(submissionReadback?.canRefresh != true)
                if let issue = model.issue ?? issue ?? actionReview.issue { PlayExperienceIssueView(issue: issue) }
                if model.phase == "unknown" {
                    Text("playx.unknown.body")
                    CYPillButton("playx.reconcile", style: .secondary) { Task { await model.recover() } }.listRowBackground(Color.clear).accessibilityIdentifier("playx.player.reconcile")
                    CYPillButton("playx.retryExact", style: .tertiary) { Task { await model.retryExact() } }.listRowBackground(Color.clear)
                }
            }
            if model.phase == "loading", model.projection == nil || !model.hasCurrentProjection {
                CYSkeleton(variant: .detail, label: "playx.loading")
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("playx.player.loading")
            }
            if model.hasCurrentProjection, let projection = model.projection {
                // MP index.wxml `.rolecard`: 今晚的身份, the role's icon and name, its summary (or the MP fallback line),
                // the skill with a star, then 确认身份.
                Section("play.roleCard.tag") {
                    let role = projection.role
                    HStack(spacing: CYSpacing.md) {
                        Image(systemName: Self.roleSymbol(role["roleCode"].text ?? role["code"].text ?? ""))
                            .font(.title2).foregroundStyle(CYColor.brand).accessibilityHidden(true)
                        if let name = role["roleName"].text ?? role["name"].text ?? PlayPlayerRoleName.display(role["roleCode"].text ?? role["code"].text, locale: locale) { Text(verbatim: name).cyText(.cardTitle) }
                    }
                    if let brief = role["summary"].text ?? role["publicBrief"].text, !brief.isEmpty { Text(verbatim: brief) }
                    else { Text("playx.player.role.fallback") }
                    if let skill = role["skill"].text, !skill.isEmpty {
                        Label { Text(verbatim: skill) } icon: { Image(systemName: "star") }.cyText(.bodyCompact)
                    }
                    if projection.roleConfirmed { CYStatusChip("playx.player.role.confirmed", tone: .success, systemImage: "checkmark.seal") }
                    else { CYPillButton("play.roleCard.confirm") { actionReview.prepare(.role, ticket: ticket) }.listRowBackground(Color.clear).disabled(!canAct) }
                }
                PlayPlayerTeamStatusView(state: teamReadback?.state ?? .unconfirmed)
                    .islandTeamStatus(String(projection.teamID))
                PlayPlayerLeaderboardView(state: leaderboardReadback?.state ?? .hidden)
                ForEach(Array(projection.nodes.enumerated()), id: \.element.id) { index, node in
                    Section {
                        // MP index.wxml gmod__node-head: 节点 N.
                        Text("playx.player.nodeIndex \(index + 1)").cyText(.cardTitle).accessibilityAddTraits(.isHeader)
                        if let clue = node.clue { Text(verbatim: clue) }
                        else if node.state == "LOCKED" || node.stationState == "LOCKED" {
                            Text("playx.player.lockedClue").cyText(.meta).foregroundStyle(.secondary)
                        }
                        if let pause = PlayStationPauseNotice(state: node.state, pause: node.pause, fallback: node.fallback) {
                            PlayStationPauseView(notice: pause)
                        }
                        if node.state == "FALLBACK_COMPLETED" || node.completionStatus == "FALLBACK_COMPLETED" {
                            // MP gmod__status: 保底完成 · 不计入榜单分.
                            Text("playx.player.fallbackCompleted").cyText(.caption)
                                .accessibilityIdentifier("playRecovery.fallbackCompleted.\(node.id)")
                        }
                        if let prompt = node.task["prompt"].text {
                            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                                Text("playx.player.stationTask").cyText(.meta).foregroundStyle(.secondary)
                                Text(verbatim: prompt).cyText(.cardTitle)
                            }
                            .accessibilityElement(children: .combine)
                        }
                        if node.task.object != nil {
                            PlayPlayerSubmissionStatusView(state: submissionReadback?.state(nodeID: node.id) ?? .unconfirmed)
                        }
                        if node.task["inputType"].text == "TEXT" {
                            TextField("playx.answer.placeholder", text: Binding(get: { sameModel ? actionReview.text(nodeID: node.id) : "" }, set: { actionReview.setText($0, nodeID: node.id, ticket: ticket) }), axis: .vertical)
                                .accessibilityIdentifier("playx.player.text.\(node.id)").disabled(!canAct).focused($focusedNode, equals: node.id)
                            CYPillButton("playx.review", style: .secondary) {
                                actionReview.prepare(.text(nodeID: node.id, answer: actionReview.text(nodeID: node.id)), ticket: ticket)
                            }.listRowBackground(Color.clear).disabled(!canAct)
                        } else if node.task["inputType"].text == "PHOTO" || node.task["inputType"].text == "SCAN" {
                            Button(node.task["inputType"].text == "SCAN" ? "playerEvidence.scan.title" : "playerEvidence.photo.title") {
                                do { evidenceTarget = try model.evidenceTarget(nodeID: node.id) }
                                catch { issue = .invalidAction }
                            }.disabled(model.phase != "ready").accessibilityIdentifier("playerEvidence.open.\(node.id)")
                        }
                        ForEach(Array(node.choices.enumerated()), id: \.offset) { _, choice in
                            if let id = choice["id"].text, let label = choice["label"].text {
                                Button { actionReview.prepare(.choice(nodeID: node.id, choiceID: id), ticket: ticket) } label: { Text(verbatim: label) }
                                    .disabled(!canAct)
                            }
                        }
                        ForEach(Array((node.hint["revealedTexts"].array ?? []).enumerated()), id: \.offset) { offset, hint in
                            if let text = hint["text"].text { Text("playx.player.hintLine \(hint["level"].integer ?? (offset + 1)) \(text)") }
                        }
                        if let level = node.hint["nextLevel"].integer, let impact = node.hint["nextImpactLabel"].text, !impact.isEmpty {
                            // MP: the impact label first, then 查看第 N 级提示.
                            Text(verbatim: impact).cyText(.meta).foregroundStyle(.secondary)
                            Button("playx.player.hintLevel \(level)") { actionReview.prepare(.hint(nodeID: node.id), ticket: ticket) }
                                .disabled(!canAct)
                        }
                        if node.hint["revealAvailable"].bool == true, let impact = node.hint["revealImpactLabel"].text, !impact.isEmpty {
                            Text(verbatim: impact).cyText(.meta).foregroundStyle(.secondary)
                            Button("playx.player.revealFallback") { actionReview.prepare(.reveal(nodeID: node.id), ticket: ticket) }
                                .disabled(!canAct)
                        }
                        if node.completionStatus == "COMPLETED" { Text("playx.phase.completed").cyText(.bodyCompact) }
                    }
                }
                if let ending = projection.story["ending"].object {
                    Section("playx.ending") {
                        if let title = ending["title"]?.text { Text(verbatim: title).cyText(.cardTitle) }
                        if let text = ending["summary"]?.text ?? ending["text"]?.text { Text(verbatim: text) }
                    }
                }
                if let receipt = model.receipt {
                    Section("playx.player.receipt") {
                        LabeledContent("playx.state") { Text(Self.outcomeKey(receipt.outcome)) }
                        if let answer = receipt.result["answerReveal"].text { Text(verbatim: answer) }
                    }
                }
            }
            if sameModel, let offered = actionReview.review {
                PlayPlayerActionReviewCard(owner: actionReview, offered: offered).id(offered.id)
            }
            if actionReview.working { CYSkeleton(label: "playerEvidence.working") }
        }.cyGroupedSurface().privacySensitive().cyPageTitle("playx.player.title").accessibilityIdentifier("playx.player.view")
            .onChange(of: model.receipt) { _, receipt in
                guard let receipt, receipt.action == "PLAYER_SUBMIT", receipt.outcome == "APPLIED" else { return }
                let node = receipt.result["nodeId"].integer.flatMap { id in model.projection?.nodes.first { $0.id == id } }
                let evidenceOnly = node?.task["inputType"].text == "PHOTO" && node?.task["completionPolicy"].text == "EVIDENCE_ONLY"
                submitToast = appLocalized(String.LocalizationValue(stringLiteral: evidenceOnly ? "playerSubmission.toast.recorded" : "playerSubmission.toast.submitted"), locale: locale)
            }
            .cyToast(verbatimMessage: $submitToast)
            .task {
                guard !Task.isCancelled else { return }
                submissionReadback?.dismiss()
                teamReadback?.dismiss()
                leaderboardReadback?.dismiss()
                let leaderboard = PlayPlayerLeaderboardReadback(model: model)
                leaderboardReadback = leaderboard
                let team = PlayPlayerTeamReadback(model: model)
                teamReadback = team
                let readback = PlayPlayerSubmissionReadback(model: model)
                submissionReadback = readback
                await readback.open()
                team.acceptFreshRead()
                leaderboard.acceptFreshRead()
            }
            .onDisappear { submissionReadback?.dismiss() }
            .onDisappear { teamReadback?.dismiss() }
            .onDisappear { leaderboardReadback?.dismiss() }
            .onChange(of: model.phase) { _, phase in
                if phase == "ready" { teamReadback?.acceptFreshRead() }
                if phase == "ready" { leaderboardReadback?.acceptFreshRead() }
            }
            .onChange(of: model.projection) { _, _ in
                teamReadback?.acceptFreshRead()
                leaderboardReadback?.acceptFreshRead()
            }
            .navigationDestination(item: $evidenceTarget) { target in
                PlayerTaskEvidenceView(target: target, player: model, device: deviceModel?(target.nodeID))
            }
            .scrollDismissesKeyboard(.interactively)
            .toolbar { ToolbarItemGroup(placement: .keyboard) {
                Spacer(); Button("action.done") { focusedNode = nil }
            } }
            .onChange(of: actionReview.review?.id) { _, id in
                if let id, actionReview.review?.id == id { focusedNode = nil; issue = nil; proxy.scrollTo(id, anchor: .top) }
            }
            .background { PlayPlayerActionRoot(owner: actionReview).frame(width: 0, height: 0) }
            .onAppear { actionReview.appear(active: scenePhase == .active) }
            .onDisappear { actionReview.disappear() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { focusedNode = nil; actionReview.background() }
                else { actionReview.sceneChanged(active: phase == .active) }
            }
            .onChange(of: model.hasCurrentProjection) { _, current in if !current { actionReview.retire() } }
            .onChange(of: ObjectIdentifier(model)) { _, _ in actionReview.retire() }
        }
    }
}

/// In-app `pages/play/circle/index`. A shared link still redirects (`PlayCircleRetiredLinkView` /
/// `PlayCircleLegacyLink`). This screen is the card the play page opens: offers, record, answer, city keywords.
@MainActor struct PlayCircleView: View {
    @Bindable var model: PlayCircleCoordinator
    /// MP loadOnce opens (or recovers) the session itself; one automatic attempt per appearance or 重新加载.
    @State private var autoOpenAttempted = false
    @State private var notes: [String: String] = [:]
    @State private var answers: [String: String] = [:]
    @State private var shanghaiDrafts: [String: String] = [:]
    @State private var toast: String?
    @State private var copiedOffer: String?
    @State private var copyTick = 0
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYSpacing.lg) {
                status
                if model.card == nil, (model.phase == "ready" || model.phase == "failed") { loadState }
                if let card = model.card {
                    hero(card)
                    offers(card)
                    interactions(card)
                    memory(card)
                    records(card)
                    G1TJ.text("g1tj.circle.disclaimer").cyText(.caption).foregroundStyle(CYColor.textTertiary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .accessibilityIdentifier("playx.circle.notice")
                }
            }
            .padding(.horizontal, CYSpacing.pageHorizontal)
            .padding(.vertical, CYSpacing.lg)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(CYColor.bgPage)
        .privacySensitive()
        .cyPageTitle("playx.circle.title")
        .accessibilityIdentifier("playx.circle.view")
        .task { await loadAndOpen() }
        .cyToast(verbatimMessage: $toast)
    }

    @ViewBuilder private var status: some View {
        if (model.phase == "loading" || model.phase == "submitting"), model.card == nil {
            CYSkeleton(variant: .card, labelText: G1TJ.text("g1tj.circle.loading"))
                .accessibilityIdentifier("playx.circle.loading")
        } else if model.phase == "loading" || model.phase == "submitting" {
            HStack(spacing: CYSpacing.sm) {
                ProgressView()
                Text("playx.circle.confirming").cyText(.label).foregroundStyle(CYColor.textSecondary)
            }
            .accessibilityIdentifier("playx.circle.confirming")
        }
        // Before a card exists the MP state shell (loadState) speaks for a failure; sign-in and refusals keep the issue view.
        if let issue = model.issue, model.card != nil || issue == .unauthorized || Self.isRejection(issue) {
            PlayExperienceIssueView(issue: issue)
        }
        if model.phase == "unknown" || model.phase == "unknownOpen" {
            if model.phase == "unknownOpen" {
                Text("playx.circle.openUnknown").cyText(.caption).foregroundStyle(CYColor.textSecondary)
            }
            if model.phase == "unknown" {
                // MP `_resolveUnknown` when the readback did not settle it.
                G1TJ.text("g1tj.circle.stillUnknown").cyText(.caption).foregroundStyle(CYColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button("playx.circle.recheck") {
                Task {
                    if model.phase == "unknown" {
                        await model.recover()
                        // MP: 刚才那一笔已经记下了 once the card shows the write.
                        if model.pending == nil, model.phase == "ready" { toast = G1TJ.string("g1tj.circle.landed", locale: locale) }
                    } else { await loadAndOpen() }
                }
            }
            .buttonStyle(.cySecondary(fullWidth: true))
            .accessibilityIdentifier("playx.circle.recheck")
        }
    }

    /// MP circle `loadOnce`: offers, then the stored session's card, else create a session when at least 3 merchants
    /// are open. The app keeps the opened session in the per-account coordinator (MP keeps it in storage).
    private func loadAndOpen() async {
        await model.loadOffers()
        guard !autoOpenAttempted, model.card == nil, model.phase == "ready", model.offers.count >= 3 else { return }
        autoOpenAttempted = true
        await model.open(inviteCode: nil)
    }

    private static func isRejection(_ issue: PlayExperienceError) -> Bool {
        if case .rejected = issue { return true }
        return false
    }

    /// MP `cy-state-shell` before a card exists: 当前有效商家不足3家… / 无法开始本次探索 / 商家信息暂时不可用 /
    /// 探索卡暂时不可用, each with its MP sub line and 重新加载.
    @ViewBuilder private var loadState: some View {
        let failed = model.phase == "failed"
        if failed, let issue = model.issue, issue == .unauthorized || Self.isRejection(issue) {
            // The issue view above carries the reason (and 登录); a refusal can be read again here.
            if issue != .unauthorized {
                Button {
                    autoOpenAttempted = false
                    Task { await loadAndOpen() }
                } label: { G1TJ.text("g1tj.circle.reload") }
                    .buttonStyle(.cySecondary(fullWidth: true))
                    .accessibilityIdentifier("playx.circle.reloadRefused")
            }
        } else if failed || model.offers.count < 3 {
            let title: LocalizedStringKey = !failed ? "g1tj.circle.supplyClosed"
                : autoOpenAttempted && model.offers.count >= 3 ? "g1tj.circle.openFailed"
                : model.offers.isEmpty ? "g1tj.circle.offersFailed" : "g1tj.circle.cardFailed"
            let detail: LocalizedStringKey = failed && autoOpenAttempted && model.offers.count >= 3 ? "g1tj.circle.retryLater" : "g1tj.circle.reloadLater"
            CYStateLayout(kind: failed ? .failure : .empty, title: G1TJ.text(title), detail: G1TJ.text(detail),
                          primaryVerbatim: (title: G1TJ.string("g1tj.circle.reload"), action: {
                              autoOpenAttempted = false
                              Task { await loadAndOpen() }
                          }))
                .accessibilityIdentifier("playx.circle.loadState")
        }
    }

    private func hero(_ card: PlayCircleCard) -> some View {
        let count = card.raw["recordedMerchantCount"].tolerantInteger ?? card.records.count
        let combination = model.offers.compactMap { $0["candidateName"].text }.filter { !$0.isEmpty }.joined(separator: ChannelCopy.isChinese(locale) ? "\u{FF0B}" : " + ")
        return VStack(alignment: .leading, spacing: CYSpacing.sm) {
            // K50 pages/play/circle hero: theme name → subtitle → 本地组合 → progress → invite (MP order).
            if Self.themeCodes.contains(card.themeCode) {
                Text(LocalizedStringKey("playx.circle.theme." + card.themeCode + ".name")).cyText(.pageTitle).foregroundStyle(CYColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(LocalizedStringKey("playx.circle.theme." + card.themeCode + ".subtitle")).cyText(.label).foregroundStyle(CYColor.textSecondary)
            } else {
                Text("playx.circle.title").cyText(.pageTitle).foregroundStyle(CYColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
            }
            Group {
                if combination.isEmpty {
                    Text("playx.circle.combination") + Text("playx.circle.combination.none")
                } else {
                    Text("playx.circle.combination") + Text(verbatim: combination)
                }
            }
            .cyText(.caption).foregroundStyle(CYColor.textSecondary)
            Text("playx.circle.progress \(count)").cyText(.numericBody).foregroundStyle(CYColor.textPrimary)
            if let code = card.raw["inviteCode"].text, !code.isEmpty {
                LabeledContent("playx.circle.inviteLabel") { Text(verbatim: code) }
                    .cyText(.caption).foregroundStyle(CYColor.textSecondary)
                if card.raw["completed"].bool != true, !isReadOnly(card) {
                    // mp-nav r3: MP circle share path → play link with the code (receiver lands in the walk); code text only as fallback.
                    Group {
                        if let url = PublicContentShareLink.playInvite(topicID: model.topicID, inviteCode: code) {
                            ShareLink(item: url, message: Text("playx.circle.shareMessage \(code)")) {
                                Label("playx.circle.shareInvite", systemImage: "square.and.arrow.up")
                            }
                        } else {
                            ShareLink(item: code) { Label("playx.circle.shareInvite", systemImage: "square.and.arrow.up") }
                        }
                    }
                    .buttonStyle(.cySecondary(fullWidth: true))
                    .accessibilityIdentifier("playx.circle.shareInvite")
                }
            }
            // MP circle loadOnce `readOnlyText`: fewer than 3 live merchants on an unfinished card.
            if model.offers.count < 3, card.raw["completed"].bool != true {
                G1TJ.text("g1tj.circle.readOnlySupply").cyText(.caption).foregroundStyle(CYColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("playx.circle.readOnly")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("playx.circle.hero")
    }

    private func offers(_ card: PlayCircleCard) -> some View {
        let done = Set(card.records.compactMap { PlayCircleCard.identifier($0["offerId"]) })
        return VStack(alignment: .leading, spacing: CYSpacing.md) {
            Text("playx.circle.offers").cyText(.sectionTitle).foregroundStyle(CYColor.textPrimary).accessibilityAddTraits(.isHeader)
            ForEach(Array(model.offers.enumerated()), id: \.offset) { _, offer in
                if let id = PlayCircleCard.identifier(offer["id"]) ?? PlayCircleCard.identifier(offer["offerId"]) {
                    offerRow(offer, id: id, recorded: done.contains(id), card: card)
                }
            }
        }
    }

    private func offerRow(_ offer: PlayWireValue, id: String, recorded: Bool, card: PlayCircleCard) -> some View {
        let locked = isReadOnly(card) || card.raw["completed"].bool == true
        return VStack(alignment: .leading, spacing: CYSpacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
                if let code = offer["candidateCode"].text, !code.isEmpty {
                    Text(verbatim: code).cyText(.micro).foregroundStyle(CYColor.textSecondary)
                }
                if let name = offer["candidateName"].text ?? offer["supplyName"].text, !name.isEmpty {
                    Text(verbatim: name).cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary)
                } else {
                    Text("playx.circle.offerUntitled").cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary)
                }
                Spacer(minLength: 0)
                if recorded { Text("playx.circle.recordedBadge").cyText(.caption).foregroundStyle(CYColor.successText) }
            }
            if offer["candidateName"].text != nil, let supply = offer["supplyName"].text, !supply.isEmpty {
                Text(verbatim: supply).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
            }
            // K50 pages/play/circle: the MP labels every fact (主题作用 / 日常价 · 人数 / 可用时间 / 体验约 · 预约 /
            // 供给复核 / 可选权益 / 权益规则 / 玩家动作), in MP order.
            ForEach(Array(offerFacts(offer).enumerated()), id: \.offset) { _, line in
                line.cyText(.meta).foregroundStyle(CYColor.textSecondary)
            }
            offerAction(offer, id: id)
            if !recorded, !locked {
                TextField("playx.circle.note", text: noteBinding(id), axis: .vertical)
                    .frame(minHeight: CYSpacing.minTouchTarget)
                    .accessibilityIdentifier("playx.circle.note." + id)
                Button {
                    send(.record(offerID: id, note: notes[id] ?? ""), success: "g1tj.circle.recorded")
                } label: {
                    Text("playx.circle.recordOne")
                }
                .buttonStyle(.cySecondary(fullWidth: true))
                .disabled(model.phase != "ready")
                .accessibilityIdentifier("playx.circle.offer." + id)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// MP `decorateOffers`: the labelled fact lines of one offer. Empty fields stay hidden.
    private func offerFacts(_ offer: PlayWireValue) -> [Text] {
        var lines: [Text] = []
        let role = offer["circleRole"].text ?? offer["roleLabel"].text ?? ""
        let roleText: Text
        switch role {
        case "EXPERIENCE", "REST", "EXPRESSION": roleText = Text(LocalizedStringKey("playx.circle.role." + role))
        case "": roleText = Text("playx.circle.role.default")
        default: roleText = Text(verbatim: role)
        }
        lines.append(Text("playx.circle.fact.role") + roleText)
        let price: Text
        if let amount = offer["regularPrice"].double {
            price = Text(verbatim: LocaleDisplay.money(Decimal(amount), locale: locale))
        } else if let raw = offer["regularPrice"].text, !raw.isEmpty {
            price = Text(verbatim: LocaleDisplay.money(text: raw, locale: locale))
        } else {
            price = Text("playx.circle.price.merchant")
        }
        if let min = offer["minPeople"].tolerantInteger, let max = offer["maxPeople"].tolerantInteger, min > 0, max >= min {
            lines.append(Text("playx.circle.fact.price") + price + Text(verbatim: " · ") + Text("playx.circle.fact.people \(min) \(max)"))
        } else {
            lines.append(Text("playx.circle.fact.price") + price)
        }
        if let hours = offer["availableHours"].text, !hours.isEmpty {
            lines.append(Text("playx.circle.fact.hours") + Text(verbatim: hours))
        }
        let booking: Text = offer["splitBookingAllowed"].tolerantInteger == 1 || offer["splitBookingAllowed"].bool == true
            ? Text("playx.circle.booking.split") : Text("playx.circle.booking.together")
        if let minutes = offer["durationMinutes"].tolerantInteger, minutes > 0 {
            lines.append(Text("playx.circle.fact.duration \(minutes)") + Text(verbatim: " · ") + booking)
        } else {
            lines.append(booking)
        }
        lines.append(Text("playx.circle.fact.review") + reviewText(offer["checkedAt"].text))
        if let benefit = offer["optionalBenefit"].text, !benefit.isEmpty {
            lines.append(Text("playx.circle.fact.benefit") + Text(verbatim: benefit))
        }
        if let rules = offer["benefitRules"].text, !rules.isEmpty {
            lines.append(Text("playx.circle.fact.benefitRules") + Text(verbatim: rules))
        }
        lines.append(Text("playx.circle.fact.action") + actionLabel(offer) + Text("playx.circle.fact.actionTail"))
        return lines
    }

    /// MP `supplyReviewText`: the merchant's confirmation day and the days left in the 30-day review window.
    private func reviewText(_ value: String?) -> Text {
        guard let review = Self.review(value) else { return Text("playx.circle.review.pending") }
        let day = LocaleDisplay.day(review.day, locale: locale, timeZone: BeijingServerTime.beijing)
        return Text("playx.circle.review.date \(day) \(review.remaining)")
    }

    /// The confirmation day is a server day, so it is read, counted and shown in Beijing time on every phone.
    static func review(_ value: String?, now: Date = Date()) -> (day: Date, remaining: Int)? {
        guard let value, value.count >= 10 else { return nil }
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withFullDate]
        parser.timeZone = BeijingServerTime.beijing
        guard let day = parser.date(from: String(value.prefix(10))) else { return nil }
        let age = max(0, Int(now.timeIntervalSince(day) / 86_400))
        return (day, max(0, 30 - age))
    }

    private func actionLabel(_ offer: PlayWireValue) -> Text {
        switch offer["actionType"].text ?? "" {
        case "NAVIGATE": return Text("playx.circle.action.NAVIGATE")
        case "BOOK": return Text("playx.circle.action.BOOK")
        case "BUY": return Text("playx.circle.action.BUY")
        default: return Text("playx.circle.action.default")
        }
    }

    /// MP `openOfferAction`: a mobile number calls; any other entry is copied. No entry → the MP toast line.
    @ViewBuilder private func offerAction(_ offer: PlayWireValue, id: String) -> some View {
        let value = (offer["actionValue"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let isPhone = value.range(of: "^1[0-9]{10}$", options: .regularExpression) != nil
        // G9-noiap (owner 2026-12-01, v1 without IAP): a BUY offer copies a purchase link; not built while payment is closed.
        if offer["actionType"].text == "BUY", !ReleaseMoneyWriteSwitch.paymentEnabled {
            EmptyView()
        } else if isPhone, let url = URL(string: "tel:" + value) {
            Link(destination: url) { Label("playx.circle.actionButton.call", systemImage: "phone") }
                .buttonStyle(.cySecondary(fullWidth: true))
                .accessibilityIdentifier("playx.circle.action." + id)
        } else if value.isEmpty {
            // Nothing to copy: the fact stands here instead of a button that can only say so.
            Text("playx.circle.action.missing").cyText(.caption).foregroundStyle(CYColor.textSecondary)
                .accessibilityIdentifier("playx.circle.action.missing." + id)
        } else {
            Button {
                LocalPasteboard.copy(value)
                copiedOffer = id
                copyTick += 1
            } label: {
                Label { actionButtonTitle(offer) } icon: { Image(systemName: "doc.on.doc") }
            }
            .buttonStyle(.cySecondary(fullWidth: true))
            .cyHaptic(.success, trigger: copyTick, where: { (_: Int, _: Int) in copiedOffer == id })
            .accessibilityIdentifier("playx.circle.action." + id)
            if copiedOffer == id {
                (Text("playx.circle.action.copied") + Text(verbatim: " · ") + actionLabel(offer))
                .cyText(.caption).foregroundStyle(CYColor.textSecondary)
            }
        }
    }

    private func actionButtonTitle(_ offer: PlayWireValue) -> Text {
        switch offer["actionType"].text ?? "" {
        case "NAVIGATE": return Text("playx.circle.actionButton.NAVIGATE")
        case "BOOK": return Text("playx.circle.actionButton.BOOK")
        case "BUY": return Text("playx.circle.actionButton.BUY")
        default: return Text("playx.circle.actionButton.default")
        }
    }

    @ViewBuilder private func interactions(_ card: PlayCircleCard) -> some View {
        if !card.stages.isEmpty, card.raw["completed"].bool != true, !isReadOnly(card) {
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                Text("playx.circle.interactions").cyText(.sectionTitle).foregroundStyle(CYColor.textPrimary).accessibilityAddTraits(.isHeader)
                ForEach(card.stages, id: \.self) { stage in
                    VStack(alignment: .leading, spacing: CYSpacing.sm) {
                        // MP circle-theme.js interaction `title` then `prompt`.
                        G1TJ.text(LocalizedStringKey("g1tj.circle.stage." + stage + ".title")).cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        G1TJ.text(LocalizedStringKey("g1tj.circle.stage." + stage + ".prompt")).cyText(.label).foregroundStyle(CYColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        if stage == "CITY_KEYWORDS" || card.themeCode == "SHANGHAI" {
                            shanghaiKeywords(card)
                        } else if ["FITNESS", "FRIENDS"].contains(card.themeCode) {
                            Picker("playx.choose", selection: answerBinding(stage)) {
                                Text("playx.choose").tag("")
                                ForEach(Array(model.offers.enumerated()), id: \.offset) { _, offer in
                                    if let code = offer["candidateCode"].text {
                                        Text(verbatim: offer["candidateName"].text ?? code).tag(code)
                                    }
                                }
                            }
                            .accessibilityIdentifier("playx.circle.answer." + stage)
                        } else if card.themeCode == "DATE" {
                            Picker("playx.choose", selection: answerBinding(stage)) {
                                Text("playx.choose").tag("")
                                Text("playx.circle.date.q1").tag("Q1")
                                Text("playx.circle.date.q2").tag("Q2")
                                Text("playx.circle.date.q3").tag("Q3")
                            }
                            .accessibilityIdentifier("playx.circle.answer." + stage)
                        } else {
                            TextField("playx.circle.answer", text: answerBinding(stage), axis: .vertical)
                                .frame(minHeight: CYSpacing.minTouchTarget)
                                .accessibilityIdentifier("playx.circle.answer." + stage)
                        }
                        if stage != "CITY_KEYWORDS", card.themeCode != "SHANGHAI" {
                            Button("playx.circle.save") {
                                let value = (answers[stage] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                                // MP submitAnswer: an empty draft toasts 请先填写或选择 instead of a disabled button.
                                guard !value.isEmpty else { toast = G1TJ.string("g1tj.circle.fillFirst", locale: locale); return }
                                send(.answer(stage: stage, value: value), success: "g1tj.circle.answerSaved")
                            }
                            .buttonStyle(.cySecondary(fullWidth: true))
                            .disabled(model.phase != "ready")
                            .accessibilityIdentifier("playx.circle.save." + stage)
                        }
                    }
                }
            }
        }
    }

    /// MP `chooseShanghaiKeyword` / `submitShanghaiKeywords` (circle-theme.js SHANGHAI `perRecordedOffer`): one row per
    /// recorded merchant, one keyword each from 味道 / 穿搭 / 声音 / 夜色 / 人情, saved as `code:keyword,…`.
    @ViewBuilder private func shanghaiKeywords(_ card: PlayCircleCard) -> some View {
        let rows = shanghaiRecordedOffers(card)
        ForEach(rows, id: \.code) { row in
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Text(verbatim: row.name).cyText(.label).foregroundStyle(CYColor.textPrimary)
                // AX sizes: the five keyword capsules stack instead of running off the screen edge.
                keywordLayout {
                    ForEach(Self.shanghaiKeywords, id: \.self) { keyword in
                        let on = shanghaiDrafts[row.code] == keyword
                        let word = G1TJ.string(String.LocalizationValue("g1tj.circle.keyword." + keyword), locale: locale)
                        CYChip(verbatim: word, systemImage: on ? "checkmark.circle.fill" : "tag", isSelected: on) {
                            shanghaiDrafts[row.code] = keyword
                        }
                        .accessibilityLabel(G1TJ.text("g1tj.circle.keywordFor \(row.name) \(word)"))
                        .accessibilityIdentifier("playx.circle.keyword." + row.code + "." + keyword)
                    }
                }
                .cyHaptic(.selection, trigger: shanghaiDrafts[row.code])
            }
        }
        Button("playx.circle.saveKeywords") {
            guard !rows.isEmpty else { toast = G1TJ.string("g1tj.circle.recordFirst", locale: locale); return }
            guard rows.allSatisfy({ shanghaiDrafts[$0.code] != nil }) else {
                toast = G1TJ.string("g1tj.circle.keywordEach", locale: locale); return
            }
            let value = rows.map { $0.code + ":" + (shanghaiDrafts[$0.code] ?? "") }.joined(separator: ",")
            send(.answer(stage: "CITY_KEYWORDS", value: value), success: "g1tj.circle.answerSaved")
        }
        .buttonStyle(.cySecondary(fullWidth: true))
        .disabled(model.phase != "ready")
        .accessibilityIdentifier("playx.circle.saveKeywords")
    }

    private var keywordLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.xs))
            : AnyLayout(HStackLayout(spacing: CYSpacing.xs))
    }

    /// MP keyword values are the Chinese words themselves (the server stores them as sent), so they are
    /// wire data, never shown as is: 味道 穿搭 声音 夜色 人情. Display goes through `g1tj.circle.keyword.<word>`.
    private static let shanghaiKeywords = ["\u{5473}\u{9053}", "\u{7A7F}\u{642D}", "\u{58F0}\u{97F3}", "\u{591C}\u{8272}", "\u{4EBA}\u{60C5}"]

    /// MP buildInteractions SHANGHAI: offers whose offerId is in the card's records.
    private func shanghaiRecordedOffers(_ card: PlayCircleCard) -> [(code: String, name: String)] {
        let recorded = Set(card.records.compactMap { PlayCircleCard.identifier($0["offerId"]) })
        return model.offers.compactMap { offer in
            guard let id = PlayCircleCard.identifier(offer["offerId"]) ?? PlayCircleCard.identifier(offer["id"]), recorded.contains(id),
                  let code = offer["candidateCode"].text, !code.isEmpty else { return nil }
            return (code, offer["candidateName"].text ?? code)
        }
    }

    /// MP recordOffer / saveAnswer: success toasts 已加入私人记录卡 / 轻互动已保存 once the card reads the write back.
    private func send(_ intent: PlayCircleIntent, success: String.LocalizationValue) {
        Task {
            await model.submit(intent)
            if model.pending == nil, model.phase == "ready", model.issue == nil { toast = G1TJ.string(success, locale: locale) }
        }
    }

    @ViewBuilder private func memory(_ card: PlayCircleCard) -> some View {
        if card.raw["completed"].bool == true {
            VStack(alignment: .center, spacing: CYSpacing.sm) {
                let lines = card.memoryLines.isEmpty ? mpMemoryLines(card) : card.memoryLines
                if let title = card.raw["memoryTitle"].text, !title.isEmpty {
                    Text(verbatim: title).cyText(.cardTitle)
                } else if Self.themeCodes.contains(card.themeCode) {
                    // MP decorateCard: `theme.name + '共同记忆卡'`.
                    Text(verbatim: memoryTitle(card.themeCode)).cyText(.cardTitle)
                } else {
                    Text("playx.circle.memoryTitle").cyText(.cardTitle)
                }
                if lines.isEmpty {
                    Text("playx.circle.memoryEmpty").cyText(.label).foregroundStyle(CYColor.textSecondary)
                }
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(verbatim: line).cyText(.label).foregroundStyle(CYColor.textSecondary)
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("playx.circle.memory")
        }
    }

    @ViewBuilder private func records(_ card: PlayCircleCard) -> some View {
        if !card.records.isEmpty {
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                Text("playx.circle.records").cyText(.sectionTitle).foregroundStyle(CYColor.textPrimary).accessibilityAddTraits(.isHeader)
                ForEach(Array(card.records.enumerated()), id: \.offset) { _, record in
                    VStack(alignment: .leading, spacing: CYSpacing.xs) {
                        // K50: a nameless record reads the MP 已记录商家, not a dash.
                        Group {
                            if let name = record["candidateName"].text ?? record["supplyName"].text, !name.isEmpty {
                                Text(verbatim: name)
                            } else {
                                Text("playx.circle.recordUntitled")
                            }
                        }
                        .cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary)
                        if record["candidateName"].text != nil, let supply = record["supplyName"].text, !supply.isEmpty {
                            Text(verbatim: supply).cyText(.caption).foregroundStyle(CYColor.textSecondary)
                        }
                        if let note = record["note"].text, !note.isEmpty {
                            Text(verbatim: note).cyText(.caption).foregroundStyle(CYColor.textSecondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .accessibilityIdentifier("playx.circle.records")
        }
    }

    private static let themeCodes: Set<String> = ["FITNESS", "MIDLIFE", "DATE", "FRIENDS", "SHANGHAI"]

    private func memoryTitle(_ themeCode: String) -> String {
        let key = "playx.circle.theme." + themeCode + ".name"
        let theme = appLocalized(String.LocalizationValue(key), locale: locale)
        return G1TJ.string("g1tj.circle.memoryTitle \(theme)", locale: locale)
    }

    /// MP circle `decorateCard` memory lines, built from the card's own `answers` (the server sends no lines):
    /// SHANGHAI `code:keyword` pairs → `name · keyword`; otherwise `[member · ]stage：choice-or-name`, de-duplicated in order.
    private func mpMemoryLines(_ card: PlayCircleCard) -> [String] {
        var names: [String: String] = [:]
        for offer in model.offers {
            if let code = offer["candidateCode"].text, let name = offer["candidateName"].text, !name.isEmpty { names[code] = name }
        }
        let dateChoices = ["Q1": "playx.circle.date.q1", "Q2": "playx.circle.date.q2", "Q3": "playx.circle.date.q3"]
        let namedStages: Set<String> = ["PRE_CHOICE", "POST_CHOICE", "SELF_MOMENT", "QUESTION_CARD", "PRE_WISH", "NEXT_PICK"]
        var lines: [String] = []
        for answer in card.answers {
            let value = (answer["answerValue"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { continue }
            let stage = answer["answerStage"].text ?? ""
            if card.themeCode == "SHANGHAI" {
                // Server separators: ASCII comma or the full-width comma (U+FF0C).
                for token in value.split(whereSeparator: { $0 == "," || $0 == "\u{FF0C}" }) {
                    let pair = token.split(separator: ":", omittingEmptySubsequences: false)
                    guard pair.count == 2 else { continue }
                    let keyword = String(pair[1])
                    let word = Self.shanghaiKeywords.contains(keyword)
                        ? G1TJ.string(String.LocalizationValue("g1tj.circle.keyword." + keyword), locale: locale)
                        : keyword
                    lines.append((names[String(pair[0])] ?? String(pair[0])) + " · " + word)
                }
                continue
            }
            let display: String
            if let key = dateChoices[value] { display = appLocalized(String.LocalizationValue(key), locale: locale) }
            else { display = names[value] ?? value }
            let showMember = card.themeCode == "FITNESS" || card.themeCode == "MIDLIFE" || (card.themeCode == "FRIENDS" && stage == "PRE_WISH")
            let label = (answer["memberLabel"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let member = showMember && !label.isEmpty ? label + " · " : ""
            var body = display
            if namedStages.contains(stage) {
                let stageKey = "g1tj.circle.memoryStage." + stage
                let stageName = G1TJ.string(String.LocalizationValue(stageKey), locale: locale)
                body = G1TJ.string("g1tj.circle.memoryLine \(stageName) \(display)", locale: locale)
            }
            lines.append(member + body)
        }
        var seen = Set<String>()
        return lines.filter { seen.insert($0).inserted }
    }

    /// MP circle `readOnly = decoratedCard.completed || !supplyOpen` (supply open = at least 3 offers).
    private func isReadOnly(_ card: PlayCircleCard) -> Bool {
        card.raw["completed"].bool == true || model.offers.count < 3
            || card.raw["readOnly"].bool == true || card.raw["readonly"].bool == true
    }
    private func answerBinding(_ stage: String) -> Binding<String> {
        Binding(get: { answers[stage] ?? "" }, set: { answers[stage] = $0 })
    }
    private func noteBinding(_ id: String) -> Binding<String> {
        Binding(get: { notes[id] ?? "" }, set: { notes[id] = $0 })
    }
}
