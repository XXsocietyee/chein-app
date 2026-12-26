import CheinRoute
import SwiftUI

/// 我的游玩记录 and 本局结果 (mini-program `cy-theme-records`). 再玩一次 is on the result sheet when replay is allowed.
@MainActor struct PlayThemeRecordsView: View {
    @Bindable var model: PlayThemeRecordsCoordinator
    var title: String?
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.playThemeReplay) private var replayBinding
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @State private var replay = PlayThemeReplayState()
    /// 登录 was tapped on the result sheet: the sign-in sheet opens once that sheet has gone.
    @State private var signsInAfterCard = false

    /// A read failed and no account is signed in: 登录 is the way on, a retry is not. A 401 signs the player out
    /// (`AppSession.expireIfCurrentCredential`); a refusal to a signed-in player keeps its reason.
    private var signIn: (() -> Void)? {
        guard model.issue != nil, let session = offlineWriteSession.session, session.account == nil else { return nil }
        return rootSignIn.signedOutAction(fallback: rootTabSwitch)
    }

    var body: some View {
        List {
            if let title { Text(verbatim: title).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
            // Above the rows, where the pull was made.
            if model.issue == .refreshFailed, model.cardSessionID == nil, signIn == nil {
                CYInlineError(text: Text(issueMessage(.refreshFailed)), retryTitle: "play.retry",
                              retryIdentifier: "playx.themeRecords.refreshRetry") { Task { await model.refresh() } }
            }
            ForEach(model.rows) { row in
                Button { Task { await model.openCard(sessionID: row.sessionID) } } label: { rowLabel(row) }
                    .disabled(!row.hasCard && !row.isTeam)
                    .accessibilityIdentifier("playx.themeRecords.row.\(row.sessionID)")
            }
            if model.rows.isEmpty, !model.busy, model.issue == nil {
                CYEmptyState(systemImage: "clock.arrow.circlepath", "playx.themeRecords.empty",
                             messageIdentifier: "playx.themeRecords.empty")
                    .listRowBackground(Color.clear)
            }
            if model.busy, model.cardSessionID == nil {
                if model.rows.isEmpty {
                    CYSkeleton(variant: .row, label: "playx.themeRecords.loading")
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier("playx.themeRecords.loading")
                } else {
                    CYLoadingState("playx.themeRecords.loading", messageIdentifier: "playx.themeRecords.loading")
                        .listRowBackground(Color.clear)
                }
            }
            if model.cardSessionID == nil, let signIn {
                signedOutState(signIn)
            } else if model.cardSessionID == nil, let issue = model.issue, issue != .refreshFailed {
                // A retryable history read keeps the loaded rows and carries its own retry (and the offline line).
                // 401 / 403 / code 2 is not offered one.
                if issue == .historyFailed, PlayThemeRecordsPagination.isOffered(model) {
                    CYInlineError(text: Text(issueMessage(issue)), retryTitle: "playx.themeRecords.reload",
                                  retryIdentifier: "playx.themeRecords.more") { readMore() }
                } else { issueText(issue) }
            }
            if signIn == nil, PlayThemeRecordsPagination.isOffered(model), model.issue != .historyFailed {
                CYLoadMoreRow("playx.themeRecords.more", isLoading: model.busy) { readMore() }
                    .accessibilityIdentifier("playx.themeRecords.more")
            }
        }.cyGroupedSurface()
        .scrollContentBackground(.hidden)
        .background(CYColor.bgPage)
        .cyPageTitle("playx.themeRecords.title")
        .accessibilityIdentifier("playx.themeRecords")
        // Signing in brings a new model for the new account: its rows are read too.
        .task(id: ObjectIdentifier(model)) { if model.rows.isEmpty { await model.open() } }
        // The rows are kept for the whole play page, so a run that ended since then needs a way to show.
        .refreshable { await model.refresh() }
        .onDisappear { model.close() }
        .cySheet(isPresented: Binding(get: { model.cardSessionID != nil }, set: { if !$0 { model.closeCard() } }), onDismiss: { openSignInAfterCard() }) { Group {
            NavigationStack { cardContent.toolbar { ToolbarItem(placement: .cancellationAction) {
                Button("action.close") { model.closeCard() }
                    .accessibilityLabel(Text("playx.themeRecords.backToList")).accessibilityIdentifier("playx.themeRecords.closeCard")
            } } }
        }.cySheet(detents: [.large]) }
    }

    private func signedOutState(_ action: @escaping () -> Void) -> some View {
        CYEmptyState(systemImage: "person.crop.circle", "topicXcx.records.signedOut",
                     messageIdentifier: "playx.themeRecords.signedOut",
                     actionTitle: "mp.common.signIn", actionIdentifier: "playx.themeRecords.signIn", action: action)
            .listRowBackground(Color.clear)
    }

    private func openSignInAfterCard() {
        guard signsInAfterCard else { return }
        signsInAfterCard = false
        rootSignIn.signedOutAction(fallback: rootTabSwitch)?()
    }

    private func readMore() {
        Task {
            guard PlayThemeRecordsPagination.isOffered(model), !model.busy else { return }
            await model.loadMore()
        }
    }
    private func rowLabel(_ row: PlayThemeHistoryRow) -> some View {
        HStack {
            Image(systemName: row.hasCard ? "checkmark.circle.fill" : "clock")
                .foregroundStyle(row.hasCard ? CYColor.successText : CYColor.textTertiary)
                .accessibilityHidden(true)
            // At the accessibility sizes the day goes under the outcome, not beside it.
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.xs)) : AnyLayout(HStackLayout())
            layout {
                VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                    outcomeText(row.outcome).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                    if let scene = row.sceneName { Text(verbatim: scene).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                    if let summary = row.summary { Text(verbatim: summary).cyText(.meta).foregroundStyle(CYColor.textTertiary) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let ended = row.endedAt { Text(verbatim: endedText(ended)).cyText(.caption).monospacedDigit().foregroundStyle(CYColor.textTertiary) }
                else if row.outcome != .inProgress { Text("playx.themeRecords.inProgress").cyText(.caption).foregroundStyle(CYColor.textTertiary) }
            }
            if row.hasCard || row.isTeam {
                Image(systemName: "chevron.right")
                    .foregroundStyle(CYColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: CYSpacing.minTouchTarget)
        .accessibilityElement(children: .combine)
    }

    private func outcomeText(_ outcome: PlayThemeHistoryRow.Outcome) -> Text {
        switch outcome {
        case .titled(let title): return Text(verbatim: title)
        case .completed: return Text("playx.themeRecords.completed")
        case .ended: return Text("playx.themeRecords.ended")
        case .inProgress: return Text("playx.themeRecords.inProgress")
        }
    }

    @ViewBuilder private func issueText(_ issue: PlayThemeRecordsCoordinator.Issue) -> some View {
        CYInlineError(issueMessage(issue), retryTitle: nil)
            .accessibilityIdentifier("playx.themeRecords.issue")
    }

    private func issueMessage(_ issue: PlayThemeRecordsCoordinator.Issue) -> LocalizedStringKey {
        switch issue {
        case .teamCardMissing: "playx.themeRecords.teamCardMissing"
        case .cardFailed: "playx.themeRecords.cardFailed"
        case .refused where model.cardSessionID != nil: "playx.themeRecords.cardFailed"
        case .refreshFailed: "play.refreshFailed"
        case .historyFailed, .refused: "playx.themeRecords.historyFailed"
        }
    }

    /// MP `endedText`: `M月D日`, and the year only when it is not this year. The run is the player's, so the day is the
    /// phone's (`CheinZone` rule 1; a phone in China shows the Beijing day as before).
    private func endedText(_ date: Date) -> String {
        let zone = CheinZone.fixed(CheinZone.player)
        let calendar = CheinZone.calendar(zone)
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let now = calendar.dateComponents([.year], from: Date())
        guard let year = parts.year, parts.month != nil, parts.day != nil else {
            return LocaleDisplay.monthDay(date, locale: locale, timeZone: zone)
        }
        if year == now.year { return LocaleDisplay.monthDay(date, locale: locale, timeZone: zone) }
        // Chinese keeps `y年M月d日` (the zh_Hans day pattern); other languages use the locale's day (`Nov 27, 2025`).
        let zhDay = DateFormatter.dateFormat(fromTemplate: "yMMMd", options: 0, locale: Locale(identifier: "zh_Hans_CN")) ?? "yyyy-MM-dd"
        return LocaleDisplay.date(date, zhPattern: zhDay, template: "yMMMd", locale: locale, timeZone: zone)
    }

    private var cardContent: some View {
        List {
            if let title { Text(verbatim: title).cyText(.meta) }
            if let card = model.card {
                if let cardTitle = card.title { Text(verbatim: cardTitle).cyText(.sheetTitle) } else { Text("playx.themeRecords.cardTitle").cyText(.sheetTitle) }
                if let cover = httpsCover(card.coverURL) {
                    CYAsyncImage(url: cover) { image in
                        image.resizable().scaledToFit().frame(maxWidth: .infinity)
                    } placeholder: {
                        Color.clear.frame(maxWidth: .infinity)
                    }
                    .accessibilityHidden(true)
                }
                if let summary = card.summary { Text(verbatim: summary) }
                if card.scene != nil || !card.values.isEmpty {
                    Section {
                        if let scene = card.scene { LabeledContent { Text(verbatim: scene) } label: { Text("playx.themeRecords.scene") } }
                        ForEach(Array(card.values.enumerated()), id: \.offset) { _, row in
                            LabeledContent { Text(verbatim: row.value).cyText(.numericBody) } label: { valueName(row.name) }
                        }
                    }
                }
                ForEach(Array((card.items + card.medals).enumerated()), id: \.offset) { _, row in
                    LabeledContent { Text(verbatim: "×\(row.quantity)").monospacedDigit() } label: { Text(verbatim: row.name) }
                }
                ForEach(Array(card.epilogues.enumerated()), id: \.offset) { _, row in
                    VStack(alignment: .leading) { Text(verbatim: row.name).cyText(.cardTitle); Text(verbatim: row.line) }
                }
                ForEach(Array(card.exhibits.enumerated()), id: \.offset) { _, line in Text(verbatim: line) }
                if !card.knownEndings.isEmpty {
                    Section("playx.themeRecords.knownEndings") { ForEach(Array(card.knownEndings.enumerated()), id: \.offset) { _, ending in Text(verbatim: ending) } }
                }
                if let next = card.nextScene { Text("playx.themeRecords.nextScene \(next)").cyText(.meta) }
            }
            if model.busy {
                CYSkeleton(variant: .detail, label: "playx.themeRecords.cardLoading")
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("playx.themeRecords.cardLoading")
            }
            if signIn != nil {
                signedOutState { signsInAfterCard = true; model.closeCard() }
            } else if let issue = model.issue {
                if model.card == nil, let session = model.cardSessionID {
                    // No card yet: retry after a transport miss, and after 401 / 403 / code 2 (`error && !readFailure && !card`).
                    // A team result comes with the list itself, so only a new list can bring it; that closes this sheet.
                    CYInlineError(text: Text(issueMessage(issue)), retryTitle: "playx.themeRecords.reload",
                                  retryIdentifier: "playx.themeRecords.retryCard") {
                        Task { if issue == .teamCardMissing { await model.open() } else { await model.openCard(sessionID: session) } }
                    }
                } else { issueText(issue) }
            }
            if let session = model.cardSessionID {
                PlayThemeReplayButton(sessionID: session, hosted: replay)
            }
        }.cyGroupedSurface()
        .task(id: model.cardSessionID) { await replay.load(sessionID: model.cardSessionID, binding: replayBinding) }
        .scrollContentBackground(.hidden)
        .background(CYColor.bgPage)
        .accessibilityIdentifier("playx.themeRecords.card")
    }

    /// Result covers are remote images. Only an https URL is loaded.
    private func httpsCover(_ raw: String?) -> URL? {
        guard let raw, let url = URL(string: raw), url.scheme == "https",
              let host = url.host, !host.isEmpty else { return nil }
        return url
    }

    private func valueName(_ name: PlayThemeResultCard.ValueName) -> Text {
        switch name {
        case .server(let text): return Text(verbatim: text)
        case .hp: return Text("playx.themeRecords.hp")
        case .luck: return Text("playx.themeRecords.luck")
        case .actions: return Text("playx.themeRecords.actions")
        case .rescues: return Text("playx.themeRecords.rescues")
        }
    }
}

/// Refusal is not a transient read failure. Preserve the loaded rows, but do not
/// turn a retained pagination cursor into a retry after 401 / 403 / code 2.
@MainActor enum PlayThemeRecordsPagination {
    static func isOffered(_ model: PlayThemeRecordsCoordinator) -> Bool {
        model.issue != .refused && model.hasMore
            && (!model.rows.isEmpty || model.issue == .historyFailed)
    }
}

#if DEBUG
#Preview("Records · dark (player)") { PlayThemeRecordsFixtureHost().preferredColorScheme(.dark) }
#Preview("Records · light sanity") { PlayThemeRecordsFixtureHost().preferredColorScheme(.light) }
#endif
