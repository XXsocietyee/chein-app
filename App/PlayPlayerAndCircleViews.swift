import SwiftUI

@MainActor struct PlayPlayerSessionView: View {
    @Bindable var model: PlayPlayerGameCoordinator
    var deviceModel: ((Int) -> PlayDeviceCaptureCoordinator)? = nil
    @State private var evidenceTarget: PlayerTaskEvidenceTarget?
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var actionReview: PlayPlayerActionReviewController
    @FocusState private var focusedNode: Int?
    private var sameModel: Bool { actionReview.model === model }
    private var canAct: Bool { sameModel && actionReview.canInteract }
    init(model: PlayPlayerGameCoordinator, deviceModel: ((Int) -> PlayDeviceCaptureCoordinator)? = nil) {
        self.model = model; self.deviceModel = deviceModel
        _actionReview = StateObject(wrappedValue: .init(model: model))
    }
    @State private var issue: PlayExperienceError?
    @State private var submissionReadback: PlayPlayerSubmissionReadback?
    @State private var teamReadback: PlayPlayerTeamReadback?
    @State private var leaderboardReadback: PlayPlayerLeaderboardReadback?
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
                Section("playx.player.role") {
                    if let name = projection.role["name"].text { Text(verbatim: name).cyText(.cardTitle) }
                    if let brief = projection.role["publicBrief"].text { Text(verbatim: brief) }
                    if projection.roleConfirmed { CYStatusChip("playx.player.role.confirmed", tone: .success, systemImage: "checkmark.seal") }
                    else { CYPillButton("playx.player.role.confirm") { actionReview.prepare(.role, ticket: ticket) }.listRowBackground(Color.clear).disabled(!canAct) }
                }
                PlayPlayerTeamStatusView(state: teamReadback?.state ?? .unconfirmed)
                    .islandTeamStatus(String(projection.teamID))
                PlayPlayerLeaderboardView(state: leaderboardReadback?.state ?? .hidden)
                ForEach(projection.nodes) { node in
                    Section {
                        Text(verbatim: node.name ?? "#\(node.id)").cyText(.cardTitle)
                        if let clue = node.clue { Text(verbatim: clue) }
                        if let pause = PlayStationPauseNotice(state: node.state, pause: node.pause, fallback: node.fallback) {
                            PlayStationPauseView(notice: pause)
                        }
                        if node.state == "FALLBACK_COMPLETED" {
                            // U05-02: completed through the approved replacement; the history stays.
                            Text("station.fallbackCompleted", tableName: "PlayRecovery").cyText(.caption)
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
                            CYPillButton("playx.review") {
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
                            if let text = hint["text"].text { Text("playx.player.hintLine \(offset + 1) \(text)") }
                        }
                        if let level = node.hint["nextLevel"].integer, let impact = node.hint["nextImpactLabel"].text, !impact.isEmpty {
                            Button("playx.hints.request") { actionReview.prepare(.hint(nodeID: node.id), ticket: ticket) }
                                .disabled(!canAct)
                            Text(verbatim: impact).cyText(.meta).foregroundStyle(.secondary)
                        }
                        if node.hint["revealAvailable"].bool == true, let impact = node.hint["revealImpactLabel"].text, !impact.isEmpty {
                            Button("playx.player.reveal") { actionReview.prepare(.reveal(nodeID: node.id), ticket: ticket) }
                                .disabled(!canAct)
                            Text(verbatim: impact).cyText(.meta).foregroundStyle(.secondary)
                        }
                        if let completion = node.completionStatus { Text(verbatim: completion).cyText(.bodyCompact) }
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
                        LabeledContent("playx.state") { Text(verbatim: receipt.outcome) }
                        if let answer = receipt.result["answerReveal"].text { Text(verbatim: answer) }
                    }
                }
            }
            if sameModel, let offered = actionReview.review {
                PlayPlayerActionReviewCard(owner: actionReview, offered: offered).id(offered.id)
            }
            if actionReview.working { CYSkeleton(label: "playerEvidence.working") }
        }.cyGroupedSurface().privacySensitive().cyPageTitle("playx.player.title").accessibilityIdentifier("playx.player.view")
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
    @State private var invite = ""
    @State private var notes: [String: String] = [:]
    @State private var answers: [String: String] = [:]
    @State private var keywords: Set<String> = []
    @State private var actionNotice: (id: String, copied: Bool)?
    @Environment(\.locale) private var locale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYSpacing.lg) {
                status
                if model.card == nil, (model.phase == "ready" || model.phase == "failed") { openSection }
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
        .background(CYColor.bgPage)
        .privacySensitive()
        .cyPageTitle("playx.circle.title")
        .accessibilityIdentifier("playx.circle.view")
        .task { await model.loadOffers() }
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
        if let issue = model.issue { PlayExperienceIssueView(issue: issue) }
        if model.phase == "unknown" || model.phase == "unknownOpen" {
            if model.phase == "unknownOpen" {
                Text("playx.circle.openUnknown").cyText(.caption).foregroundStyle(CYColor.textSecondary)
            }
            Button("playx.circle.recheck") {
                Task {
                    if model.phase == "unknown" { await model.recover() } else { await model.loadOffers() }
                }
            }
            .buttonStyle(.cySecondary(fullWidth: true))
            .accessibilityIdentifier("playx.circle.recheck")
        }
    }

    @ViewBuilder private var openSection: some View {
        TextField("playx.circle.invite", text: $invite).textInputAutocapitalization(.characters).autocorrectionDisabled()
            .accessibilityIdentifier("playx.circle.invite")
        if model.offers.count < 3 {
            // MP circle loadOnce `supplyClosedText` fallback.
            G1TJ.text("g1tj.circle.supplyClosed").cyText(.label).foregroundStyle(CYColor.textTertiary)
        } else {
            Button("playx.circle.open") { Task { await model.open(inviteCode: invite.isEmpty ? nil : invite) } }
                .buttonStyle(.cyPrimary(fullWidth: true))
                .disabled(model.phase != "ready")
                .accessibilityIdentifier("playx.circle.open")
        }
    }

    private func hero(_ card: PlayCircleCard) -> some View {
        let count = card.raw["recordedMerchantCount"].tolerantInteger ?? card.records.count
        let combination = model.offers.compactMap { $0["candidateName"].text }.filter { !$0.isEmpty }.joined(separator: "＋")
        return VStack(alignment: .leading, spacing: CYSpacing.sm) {
            // K50 pages/play/circle hero: theme name → subtitle → 本地组合 → progress → invite (MP order).
            if Self.themeCodes.contains(card.themeCode) {
                Text(LocalizedStringKey("playx.circle.theme." + card.themeCode + ".name")).cyText(.pageTitle).foregroundStyle(CYColor.textPrimary)
                Text(LocalizedStringKey("playx.circle.theme." + card.themeCode + ".subtitle")).cyText(.label).foregroundStyle(CYColor.textSecondary)
            } else {
                Text("playx.circle.title").cyText(.pageTitle).foregroundStyle(CYColor.textPrimary)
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
                    .accessibilityIdentifier("playx.circle.note." + id)
                Button {
                    Task { await model.submit(.record(offerID: id, note: notes[id] ?? "")) }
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
        guard let value, value.count >= 10 else { return Text("playx.circle.review.pending") }
        let day = String(value.prefix(10))
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withFullDate]
        parser.timeZone = TimeZone.current
        guard let date = parser.date(from: day) else { return Text("playx.circle.review.pending") }
        let age = max(0, Int(Date().timeIntervalSince(date) / 86_400))
        let remaining = max(0, 30 - age)
        return Text("playx.circle.review.date \(LocaleDisplay.day(date, locale: locale)) \(remaining)")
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
        if isPhone, let url = URL(string: "tel:" + value) {
            Link(destination: url) { Label("playx.circle.actionButton.call", systemImage: "phone") }
                .buttonStyle(.cySecondary(fullWidth: true))
                .accessibilityIdentifier("playx.circle.action." + id)
        } else {
            Button {
                if value.isEmpty {
                    actionNotice = (id, false)
                } else {
                    LocalPasteboard.copy(value)
                    actionNotice = (id, true)
                }
            } label: {
                Label { actionButtonTitle(offer) } icon: { Image(systemName: "doc.on.doc") }
            }
            .buttonStyle(.cySecondary(fullWidth: true))
            .sensoryFeedback(.success, trigger: actionNotice?.copied == true && actionNotice?.id == id)
            .accessibilityIdentifier("playx.circle.action." + id)
            if let notice = actionNotice, notice.id == id {
                Group {
                    if notice.copied {
                        Text("playx.circle.action.copied") + Text(verbatim: " · ") + actionLabel(offer)
                    } else {
                        Text("playx.circle.action.missing")
                    }
                }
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
                                .accessibilityIdentifier("playx.circle.answer." + stage)
                        }
                        if stage != "CITY_KEYWORDS", card.themeCode != "SHANGHAI" {
                            Button("playx.circle.save") {
                                Task { await model.submit(.answer(stage: stage, value: answers[stage] ?? "")) }
                            }
                            .buttonStyle(.cySecondary(fullWidth: true))
                            .disabled(model.phase != "ready" || (answers[stage] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            .accessibilityIdentifier("playx.circle.save." + stage)
                        }
                    }
                }
            }
        }
    }

    /// `chooseShanghaiKeyword` / `submitShanghaiKeywords`: pick recorded shops, then save the city keywords.
    @ViewBuilder private func shanghaiKeywords(_ card: PlayCircleCard) -> some View {
        let choices = recordedChoices(card)
        if choices.isEmpty {
            Text("playx.circle.shanghaiGate").cyText(.label).foregroundStyle(CYColor.textTertiary)
        } else {
            ForEach(choices) { choice in
                Button {
                    if keywords.contains(choice.id) { keywords.remove(choice.id) } else { keywords.insert(choice.id) }
                } label: {
                    HStack {
                        Text(verbatim: choice.name).frame(maxWidth: .infinity, alignment: .leading)
                        if keywords.contains(choice.id) { Image(systemName: "checkmark").accessibilityHidden(true) }
                    }
                    .frame(minHeight: CYSpacing.minTouchTarget)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(keywords.contains(choice.id) ? .isSelected : [])
                .accessibilityIdentifier("playx.circle.keyword." + choice.id)
            }
            Button("playx.circle.saveKeywords") {
                let value = keywords.sorted().joined(separator: ",")
                Task { await model.submit(.answer(stage: "CITY_KEYWORDS", value: value)) }
            }
            .buttonStyle(.cySecondary(fullWidth: true))
            .disabled(model.phase != "ready" || keywords.isEmpty)
            .accessibilityIdentifier("playx.circle.saveKeywords")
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
                for token in value.split(whereSeparator: { $0 == "," || $0 == "，" }) {
                    let pair = token.split(separator: ":", omittingEmptySubsequences: false)
                    if pair.count == 2 { lines.append((names[String(pair[0])] ?? String(pair[0])) + " · " + String(pair[1])) }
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
    private struct KeywordChoice: Identifiable {
        let id: String
        let name: String
    }
    private func recordedChoices(_ card: PlayCircleCard) -> [KeywordChoice] {
        card.records.compactMap { record in
            guard let id = PlayCircleCard.identifier(record["offerId"]) ?? record["candidateCode"].text, !id.isEmpty else { return nil }
            return KeywordChoice(id: id, name: record["candidateName"].text ?? record["supplyName"].text ?? id)
        }
    }
    private func answerBinding(_ stage: String) -> Binding<String> {
        Binding(get: { answers[stage] ?? "" }, set: { answers[stage] = $0 })
    }
    private func noteBinding(_ id: String) -> Binding<String> {
        Binding(get: { notes[id] ?? "" }, set: { notes[id] = $0 })
    }
}
