import SwiftUI

struct MessagingLoadIssue {
    let titleKey: String
    let detailKey: String
    let message: String?
    let canRetry: Bool
    let isTerminal: Bool
    init(_ error: Error) {
        let failure = error as? MessagingReadFailure
        if error as? APIError == .unauthorized || failure?.isUnauthorized == true {
            titleKey = "messaging.signInRequired"; detailKey = "messaging.signInHint"
            message = nil; canRetry = false; isTerminal = true
        } else if error as? APIError == .notConfigured {
            titleKey = "messaging.unavailable"; detailKey = "messaging.unconfiguredHint"
            message = nil; canRetry = false; isTerminal = true
        } else if failure?.isForbidden == true {
            titleKey = "messaging.accessDenied"; detailKey = "messaging.accessDeniedHint"
            message = nil; canRetry = false; isTerminal = true
        } else if failure?.isClosed == true {
            titleKey = "messaging.closed"; detailKey = "messaging.closedHint"
            message = nil; canRetry = false; isTerminal = true
        } else if error as? APIError == .invalidRequest {
            titleKey = "messaging.missing"; detailKey = "messaging.missingHint"
            message = nil; canRetry = false; isTerminal = true
        } else {
            titleKey = "messaging.loadFailed"
            detailKey = error as? APIError == .malformedResponse ? "messaging.invalidResponse" : "messaging.retryHint"
            // Server text is literal and never evaluated as a localization key or markup.
            message = failure?.message.flatMap { $0.isEmpty ? nil : $0 }
            canRetry = true; isTerminal = false
        }
    }
}

struct MessagingIssueView: View {
    let issue: MessagingLoadIssue
    let identifier: String
    /// The page's own MP cy-error title for a retryable read failure (e.g. im/list 加载失败).
    var failureTitleKey: String? = nil
    let retry: () -> Void
    @Environment(\.rootSignIn) private var rootSignIn
    init(issue: MessagingLoadIssue, identifier: String, failureTitleKey: String? = nil, retry: @escaping () -> Void) {
        self.issue = issue; self.identifier = identifier; self.failureTitleKey = failureTitleKey; self.retry = retry
    }
    private var needsSignIn: Bool { issue.titleKey == "messaging.signInRequired" }
    private var titleKey: String { issue.canRetry ? (failureTitleKey ?? issue.titleKey) : issue.titleKey }
    var body: some View {
        ContentUnavailableView {
            Label { Text(LocalizedStringKey(titleKey)).accessibilityIdentifier(identifier) }
                icon: { Image(systemName: issue.canRetry ? "exclamationmark.circle" : "lock") }
        } description: {
            // MP im/list cy-empty no-permission: 登录后查看消息 carries no sub; the 登录 button says it.
            if let message = issue.message { Text(verbatim: message) }
            else if !(needsSignIn && rootSignIn.isAvailable) { Text(LocalizedStringKey(issue.detailKey)) }
        } actions: { CYStateActions {
            if needsSignIn && rootSignIn.isAvailable {
                Button("mp.common.signIn") { rootSignIn() }
                    .buttonStyle(.cy(.primary, fullWidth: false))
                    .accessibilityIdentifier(identifier + ".signIn")
            } else if issue.canRetry {
                Button(action: retry) { Label("messaging.retry", systemImage: "arrow.clockwise") }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .accessibilityIdentifier(identifier + ".retry")
            }
        } }
    }
}

/// MP im/list index.wxml `正在刷新消息`: only while a refresh keeps the rows already on screen.
struct MessagingKeptRefreshStatus: View {
    let identifier: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "clock")
                .accessibilityHidden(true)
            Text(verbatim: IMRefreshPill.text)
        }
        .cyText(.meta)
        .foregroundStyle(CYDS.Tone.text2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }
}

/// MP im/list index.wxml:25-26 `cy-inline-error kind="network"` + 重试: under the tabs, above every row, while the
/// earlier rows stay on screen.
struct MessagingRefreshKeptNotice: View {
    let identifier: String
    let retry: () -> Void
    var body: some View {
        // ds-consistency r3 run 69: rows kept, refresh failed = the kit offline section look.
        CYSectionFailure(offline: true) {
            Text("im.list.refreshKeptFailed")
        } actions: {
            Button("messaging.retry", action: retry)
                .accessibilityIdentifier(identifier + ".retry")
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }
}

struct MessagingEmptyView: View {
    let title: LocalizedStringKey
    let hint: LocalizedStringKey
    let identifier: String
    var body: some View {
        ContentUnavailableView {
            Label { Text(title).accessibilityIdentifier(identifier) } icon: { Image(systemName: "bubble.left.and.bubble.right") }
        }
    }
}

struct MessagingReadScreenInput: Equatable {
    let readerID: ObjectIdentifier
    let identity: MessagingReadIdentity?
    let isConfigured: Bool
    let refreshRevision: UInt64
    @MainActor init(reader: any MessagingReading, refreshRevision: UInt64) {
        readerID = ObjectIdentifier(reader); identity = reader.identity
        isConfigured = reader.isConfigured; self.refreshRevision = refreshRevision
    }
}

struct MessagingReadScreenToken: Equatable {
    let id: UUID
    let appearance: UUID
    let input: MessagingReadScreenInput
}

/// The shipping read owner binds input/lifetime synchronously. An async task can
/// only consume its pre-created token; it cannot restart or rebind this owner.
@MainActor final class MessagingReadScreenModel<Value>: ObservableObject {
    @Published private(set) var value: Value?
    @Published private(set) var loadedInput: MessagingReadScreenInput?
    @Published private(set) var isLoading = true
    @Published private(set) var issue: MessagingLoadIssue?
    @Published private(set) var appearance: UUID?
    @Published private(set) var invalidationRevision: UInt64 = 0
    /// Bumps when a server snapshot is published so the visible rows are recreated,
    /// not patched in place. A same-input reread still has to reappear.
    @Published private(set) var snapshotToken: UInt64 = 0
    /// MP im/list index.js:172-174 `refreshError`: a pull-to-refresh that fails (not sign-in / access) keeps the
    /// loaded rows and says 没刷新成功，显示的是之前的消息 above them.
    @Published private(set) var refreshIssue: MessagingLoadIssue?
    /// MP im/list index.wxml `refreshing`: a refresh that keeps the loaded rows paints 正在刷新消息 until it ends.
    @Published private(set) var isRefreshingKeptRows = false
    private var keptRefresh: MessagingReadScreenToken?
    private(set) var input: MessagingReadScreenInput?
    private var reader: (any MessagingReading)?
    private var queued: MessagingReadScreenToken?
    private var currentRequest: MessagingReadScreenToken?

    func appear(reader: any MessagingReading, refreshRevision: UInt64) -> MessagingReadScreenToken? {
        appearance = UUID(); queued = nil; currentRequest = nil
        self.reader = reader
        let next = MessagingReadScreenInput(reader: reader, refreshRevision: refreshRevision)
        input = next
        // A navigation return may retain its exact completed snapshot. Pending or
        // invalidated reads have no loadedInput and start a new appearance read.
        if next.isConfigured, next.identity != nil, loadedInput == next, value != nil {
            isLoading = false; issue = nil; return nil
        }
        clearSnapshot()
        return prepareRefresh(appearance: appearance, input: next)
    }
    func updateInput(reader: any MessagingReading, refreshRevision: UInt64,
                     appearance expected: UUID?) -> MessagingReadScreenToken? {
        guard let expected, appearance == expected else { return nil }
        let next = MessagingReadScreenInput(reader: reader, refreshRevision: refreshRevision)
        if let input, next.readerID == input.readerID, next.identity == input.identity,
           next.refreshRevision < input.refreshRevision { return nil }
        guard input != next else { return nil }
        self.reader = reader; input = next; queued = nil; currentRequest = nil
        clearSnapshot()
        return prepareRefresh(appearance: expected, input: next)
    }
    /// Button and refresh handlers must pass the appearance/input captured by
    /// their rendered view, rather than look up a replacement lifetime later.
    func prepareRefresh(appearance expected: UUID?, input expectedInput: MessagingReadScreenInput) -> MessagingReadScreenToken? {
        guard let expected, appearance == expected, input == expectedInput,
              matchesLiveReader(expectedInput) else { return nil }
        let token = MessagingReadScreenToken(id: UUID(), appearance: expected, input: expectedInput)
        queued = token; currentRequest = token
        clearSnapshot(); isLoading = true
        return token
    }
    /// MP im/list index.js:111-112 `preserveConfirmed`: a pull-to-refresh of the same loaded input keeps the rows on
    /// screen (正在刷新消息) instead of clearing them; anything else is an ordinary `prepareRefresh`.
    func preparePullRefresh(appearance expected: UUID?, input expectedInput: MessagingReadScreenInput) -> MessagingReadScreenToken? {
        guard value != nil, loadedInput == expectedInput, issue == nil, !isLoading else {
            return prepareRefresh(appearance: expected, input: expectedInput)
        }
        guard let expected, appearance == expected, input == expectedInput,
              matchesLiveReader(expectedInput) else { return nil }
        let token = MessagingReadScreenToken(id: UUID(), appearance: expected, input: expectedInput)
        queued = token; currentRequest = token; keptRefresh = token
        refreshIssue = nil
        isRefreshingKeptRows = true
        return token
    }
    func perform(_ token: MessagingReadScreenToken, load: () async throws -> Value) async {
        guard queued == token, hasCurrentBinding(token) else {
            // Drop the line only when this kept refresh is no longer the in-flight request.
            // A second perform of the token already running still has currentRequest set.
            if keptRefresh == token, currentRequest != token { endKeptRowRefresh() }
            return
        }
        queued = nil
        guard matchesLiveReader(token.input) else {
            clearSnapshot(); currentRequest = nil; return
        }
        guard !Task.isCancelled else {
            finishFailure(CancellationError(), token: token); return
        }
        do {
            let result = try await load()
            guard isCurrent(token) else {
                if keptRefresh == token { endKeptRowRefresh() }
                return
            }
            if Task.isCancelled { finishFailure(CancellationError(), token: token); return }
            value = result; loadedInput = token.input; issue = nil; isLoading = false
            refreshIssue = nil
            endKeptRowRefresh()
            snapshotToken &+= 1
            currentRequest = nil
        } catch { finishFailure(error, token: token) }
    }
    /// A same-scope accepted mutation may invalidate cached data after its sheet
    /// closes. This records staleness only: no appearance, token or read is created.
    @discardableResult func invalidate(reader source: any MessagingReading,
                                       identity expected: MessagingReadIdentity) -> Bool {
        guard let input, input.readerID == ObjectIdentifier(source), input.identity == expected,
              source.identity == expected, matchesLiveReader(input) else { return false }
        queued = nil; currentRequest = nil
        clearSnapshot()
        invalidationRevision &+= 1
        return true
    }
    func disappear() {
        appearance = nil; queued = nil; currentRequest = nil; isLoading = false
        endKeptRowRefresh()
        // Completed data remains scoped to loadedInput for Back navigation only.
    }
    private func clearSnapshot() {
        value = nil; loadedInput = nil; issue = nil; isLoading = false
        refreshIssue = nil
        endKeptRowRefresh()
    }
    /// Drops the in-flight kept-row refresh and its 正在刷新消息 line. A later refresh sets both again.
    private func endKeptRowRefresh() {
        keptRefresh = nil
        if isRefreshingKeptRows { isRefreshingKeptRows = false }
    }
    private func matchesLiveReader(_ expected: MessagingReadScreenInput) -> Bool {
        guard let reader else { return false }
        return expected.identity != nil && expected.isConfigured && reader.isConfigured
            && ObjectIdentifier(reader) == expected.readerID && reader.identity == expected.identity
    }
    private func hasCurrentBinding(_ token: MessagingReadScreenToken) -> Bool {
        appearance == token.appearance && input == token.input && currentRequest == token
    }
    private func isCurrent(_ token: MessagingReadScreenToken) -> Bool {
        hasCurrentBinding(token) && matchesLiveReader(token.input)
    }
    private func finishFailure(_ error: Error, token: MessagingReadScreenToken) {
        guard isCurrent(token) else { return }
        let failure = MessagingLoadIssue(error)
        // MP im/list _setConversationError: sign-in / access failures still clear the list; others keep it.
        if keptRefresh == token, value != nil, loadedInput == token.input, !failure.isTerminal {
            currentRequest = nil
            endKeptRowRefresh()
            if !(error is CancellationError) { refreshIssue = failure }
            return
        }
        value = nil; loadedInput = nil; issue = failure; isLoading = false
        currentRequest = nil
        endKeptRowRefresh()
    }
}

@MainActor
struct MessagingReadScreen<Value, Content: View>: View {
    let reader: any MessagingReading
    let accessibilityPrefix: String
    let refreshRevision: UInt64
    let load: () async throws -> Value
    let content: (Value) -> Content
    let failureTitleKey: String?
    @StateObject private var model: MessagingReadScreenModel<Value>
    @Environment(\.scenePhase) private var scenePhase

    init(reader: any MessagingReading, accessibilityPrefix: String, refreshRevision: UInt64 = 0, failureTitleKey: String? = nil,
         model: MessagingReadScreenModel<Value>? = nil,
         load: @escaping () async throws -> Value, @ViewBuilder content: @escaping (Value) -> Content) {
        self.reader = reader; self.accessibilityPrefix = accessibilityPrefix
        self.refreshRevision = refreshRevision; self.failureTitleKey = failureTitleKey
        _model = StateObject(wrappedValue: model ?? MessagingReadScreenModel<Value>())
        self.load = load; self.content = content
    }
    var body: some View {
        let input = MessagingReadScreenInput(reader: reader, refreshRevision: refreshRevision)
        let appearance = model.appearance
        Group {
            if isShowingLoad(input: input) {
                // k60-states row 21 (P42): first load shows redacted conversation rows, not a spinner.
                CYSkeleton(variant: .row, label: "messaging.loading")
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .accessibilityIdentifier(accessibilityPrefix + ".loading")
            } else {
                readBody(input: input, appearance: appearance)
            }
        }
        .privacySensitive()
        .refreshable {
            guard let token = model.preparePullRefresh(appearance: appearance, input: input) else { return }
            await model.perform(token, load: load)
        }
        .onAppear {
            // MP im/list index.js:54-65 onShow → loadConversations(true): a return to the list re-reads quietly,
            // keeping the rows (没刷新成功 keeps them) so unread counts and last messages are not stale.
            if let token = model.appear(reader: reader, refreshRevision: refreshRevision) { queue(token) }
            else { queue(model.preparePullRefresh(appearance: model.appearance, input: input)) }
        }
        .onChange(of: scenePhase) { old, new in
            if new == .active, old == .background { queue(model.preparePullRefresh(appearance: model.appearance, input: input)) }
        }
        .onChange(of: input) { _, _ in
            queue(model.updateInput(reader: reader, refreshRevision: refreshRevision, appearance: appearance))
        }
        .onChange(of: model.invalidationRevision) { _, _ in
            // Only the currently rendered list may consume its own appearance.
            // Offscreen owners retain invalidation until their next appear.
            queue(model.prepareRefresh(appearance: appearance, input: input))
        }
        .onDisappear { model.disappear() }
    }
    /// The first read (or a refresh) is in flight and no issue or matching content is on screen yet.
    private func isShowingLoad(input: MessagingReadScreenInput) -> Bool {
        guard reader.isConfigured, reader.identity != nil else { return false }
        if model.isLoading { return true }
        if model.issue != nil { return false }
        return !(model.value != nil && model.loadedInput == input)
    }
    @ViewBuilder private func readBody(input: MessagingReadScreenInput, appearance: UUID?) -> some View {
        ZStack {
            if !reader.isConfigured {
                MessagingIssueView(issue: .init(APIError.notConfigured), identifier: accessibilityPrefix + ".unconfigured", retry: {})
            } else if reader.identity == nil {
                MessagingIssueView(issue: .init(APIError.unauthorized), identifier: accessibilityPrefix + ".signedOut", retry: {})
            } else if model.isLoading {
                Color.clear
            } else if let issue = model.issue {
                MessagingIssueView(issue: issue, identifier: accessibilityPrefix + ".error", failureTitleKey: failureTitleKey) {
                    queue(model.prepareRefresh(appearance: appearance, input: input))
                }
            } else if let value = model.value, model.loadedInput == input {
                VStack(spacing: 0) {
                    if model.isRefreshingKeptRows {
                        // MP im/list index.wxml: the clock line is only while `refreshing` keeps the rows.
                        MessagingKeptRefreshStatus(identifier: accessibilityPrefix + ".refreshing")
                    } else if model.refreshIssue != nil {
                        MessagingRefreshKeptNotice(identifier: accessibilityPrefix + ".refreshError") {
                            queue(model.preparePullRefresh(appearance: appearance, input: input))
                        }
                    }
                    content(value).id(model.snapshotToken)
                }
            } else {
                Color.clear
            }
        }
    }
    private func queue(_ token: MessagingReadScreenToken?) {
        guard let token else { return }
        let owner = model, operation = load
        Task { await owner.perform(token, load: operation) }
    }
}

struct MessagingConversationName: View {
    let conversation: MessagingConversation?
    var body: some View {
        // r7 review B-14 (P5 OR-023, MP im/list/index.js:128, im/chat/index.js:263): a type-2 conversation is always
        // 城瘾小助手, whatever nickname the counterparty carries.
        if IMConversationTitlePolicy.usesAssistantTitle(conversation) { Text(LocalizedStringKey(IMConversationTitlePolicy.assistantTitleKey)) }
        else if let name = conversation?.counterparty?.nickname, !name.isEmpty { Text(verbatim: name) }
        else {
            switch conversation?.kind {
            case .system: Text("messaging.system")
            case .merchant: Text("messaging.official")
            case .group: Text("messaging.group")
            default: Text("messaging.member")
            }
        }
    }
}

struct MessagingConversationKindLabel: View {
    let kind: MessagingConversationKind
    var body: some View {
        switch kind {
        case .direct: Text("messaging.kind.direct")
        case .system: Text("messaging.kind.system")
        case .merchant: Text("messaging.kind.merchant")
        case .group: Text("messaging.kind.group")
        case .unknown: Text("messaging.kind.unknown")
        }
    }
}

struct MessagingPreview: View {
    let conversation: MessagingConversation
    var body: some View {
        Text("messaging.previewUnavailable").foregroundStyle(.secondary)
    }
}

struct MessagingOptionalRow: View {
    let title: LocalizedStringKey
    let value: String?
    var body: some View {
        if let value, !value.isEmpty {
            LabeledContent(title) { Text(verbatim: value).textSelection(.enabled) }
        }
    }
}

struct MessagingSenderName: View {
    let message: MessagingMessage
    let conversation: MessagingConversation?
    let accountID: Int
    var body: some View {
        if message.senderID == accountID { Text("messaging.you") }
        else if let name = message.senderName, !name.isEmpty { Text(verbatim: name) }
        else if message.senderID == 0 { Text("messaging.system") }
        else { MessagingConversationName(conversation: conversation) }
    }
}

/// Discord OLED dark IM route picker sheet.
/// Searches live routes from `TopicReading` and returns the selected `TopicSummary`
/// (callers send only `topicId` in the route card payload). Native drag-to-dismiss, no close button.
@MainActor struct CYIMRoutePickerSheet: View {
    let reader: any TopicReading
    let onSelect: (TopicSummary) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var keyword = ""
    @State private var rows = TopicPagination()
    @State private var busy = false
    @State private var failed = false
    @State private var loadedScope: UUID?
    @State private var generation = 0
    @State private var selectPulse = 0

    var body: some View {
        VStack(spacing: 0) {
            sheetHeader
            searchBar
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.bottom, CYDS.Space.x3)

            Divider().overlay(CYDS.Tone.hairline)

            contentBody
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .socialLiquidCanvas()
        .themeDomain(.player)
        .cyPlainPlayer()
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.impact(weight: .light), trigger: selectPulse)
        .accessibilityIdentifier("im.routePicker.sheet")
        .task(id: reader.scope) { await load(reset: true) }
        .onChange(of: keyword) { _, newValue in
            let current = newValue
            Task {
                try? await Task.sleep(for: .seconds(CYMotion.Delay.toastAction))
                guard keyword == current else { return }
                await load(reset: true)
            }
        }
        .onDisappear { generation += 1 }
    }

    private var sheetHeader: some View {
        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
            Text("context.route.choose")
                .cyText(.sheetTitle)
                .foregroundStyle(CYDS.Tone.text)
            Spacer(minLength: 0)
            if !rows.rows.isEmpty {
                Text(verbatim: "\(rows.rows.count)")
                    .cyText(.caption)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text2)
                    .padding(.horizontal, CYDS.Space.x2)
                    .padding(.vertical, 3)
                    .background(CYDS.Tone.raised, in: Capsule())
            }
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.top, CYDS.Space.x5)
        .padding(.bottom, CYDS.Space.x3)
    }

    private var searchBar: some View {
        HStack(spacing: CYDS.Space.x2) {
            Image(systemName: "magnifyingglass")
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityHidden(true)
            TextField("context.route.search", text: $keyword)
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .textFieldStyle(.plain)
                .submitLabel(.search)
                .onSubmit { Task { await load(reset: true) } }
                .accessibilityIdentifier("im.routePicker.search")
            if !keyword.isEmpty {
                Button {
                    keyword = ""
                } label: {
                    Image(systemName: "delete.left.fill")
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text3)
                        .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.cyPressable)
                .accessibilityLabel(Text("messaging.search.clear"))
            }
        }
        .padding(.leading, CYDS.Space.x3)
        .padding(.trailing, keyword.isEmpty ? CYDS.Space.x3 : CYDS.Space.x1)
        .frame(minHeight: CYDS.Size.control)
        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                .stroke(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
    }

    @ViewBuilder private var contentBody: some View {
        if busy, rows.rows.isEmpty {
            VStack(spacing: CYDS.Space.x3) {
                CYSkeleton(variant: .row, label: "topic.loading")
                CYSkeleton(variant: .row, label: "topic.loading")
            }
            .padding(CYDS.Space.pageX)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        } else if failed, rows.rows.isEmpty {
            ContentUnavailableView {
                Label("context.route.failed", systemImage: "map")
            } actions: {
                CYStateActions {
                    Button("action.retry") { Task { await load(reset: true) } }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier("im.routePicker.failed")
        } else if !busy, !failed, loadedScope != nil, rows.rows.isEmpty {
            ContentUnavailableView {
                Label("context.route.empty", systemImage: "magnifyingglass")
            } description: {
                Text("context.route.empty.hint")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier("im.routePicker.empty")
        } else {
            ScrollView {
                LazyVStack(spacing: CYDS.Space.x3) {
                    ForEach(rows.rows) { row in
                        routeCard(row)
                    }
                    if rows.hasMore {
                        Button {
                            Task { await load(reset: false) }
                        } label: {
                            HStack(spacing: CYDS.Space.x2) {
                                if busy { ProgressView().controlSize(.small) }
                                Text("context.picker.more")
                                    .cyText(.label)
                                    .foregroundStyle(CYDS.Tone.text2)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: CYDS.Size.touch)
                            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .disabled(busy)
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x3)
            }
            .scrollDismissesKeyboard(.interactively)
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: rows.rows.count)
        }
    }

    private func routeCard(_ row: TopicSummary) -> some View {
        Button {
            guard loadedScope == reader.scope, !busy else { return }
            selectPulse &+= 1
            onSelect(row)
            dismiss()
        } label: {
            HStack(spacing: CYDS.Space.x3) {
                routeThumb(row.imageURL)
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text(verbatim: row.name)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(1)
                    if let detail = row.introduction?.trimmingCharacters(in: .whitespacesAndNewlines), !detail.isEmpty {
                        Text(verbatim: detail)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .lineLimit(2)
                    }
                    routeMetaStrip(row)
                }
                Spacer(minLength: CYDS.Space.x1)
                Image(systemName: "paperplane.fill")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.onAccent)
                    .frame(width: 34, height: 34)
                    .background(CYDS.Tone.accent, in: Circle())
                    .accessibilityHidden(true)
            }
            .padding(CYDS.Space.x3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                    .stroke(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
            )
        }
        .buttonStyle(.cyPressable)
        .accessibilityIdentifier("im.routePicker.select.\(row.id)")
    }

    @ViewBuilder private func routeThumb(_ urlString: String?) -> some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
        if let raw = urlString, let url = URL(string: raw), url.scheme == "https" {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFill()
                default:
                    routeThumbPlaceholder
                }
            }
            .frame(width: 56, height: 56)
            .clipShape(shape)
        } else {
            routeThumbPlaceholder
                .frame(width: 56, height: 56)
                .clipShape(shape)
        }
    }

    private var routeThumbPlaceholder: some View {
        ZStack {
            CYDS.Tone.raised
            Image(systemName: "map.fill")
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private func routeMetaStrip(_ row: TopicSummary) -> some View {
        let address = row.addressName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let category = row.categoryNames.first ?? ""
        if row.locationCount != nil || !address.isEmpty || !category.isEmpty {
            HStack(spacing: CYDS.Space.x2) {
                if let count = row.locationCount, count > 0 {
                    Label {
                        Text("im.routePicker.stops \(count)")
                    } icon: {
                        Image(systemName: "mappin.and.ellipse")
                    }
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                }
                if !category.isEmpty {
                    Text(verbatim: category)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .padding(.horizontal, CYDS.Space.x2)
                        .padding(.vertical, 2)
                        .background(CYDS.Tone.raised, in: Capsule())
                        .lineLimit(1)
                } else if !address.isEmpty {
                    Text(verbatim: address)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .lineLimit(1)
                }
            }
        }
    }

    private func load(reset: Bool) async {
        if !reset, busy { return }
        generation += 1
        let request = generation
        let scope = reader.scope
        if reset {
            rows.reset()
            loadedScope = nil
        }
        busy = true
        failed = false
        defer { if request == generation { busy = false } }
        do {
            let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
            let page = try await reader.topicList(query: .init(keyword: trimmed), pageNumber: rows.nextPage)
            guard request == generation, scope == reader.scope, !Task.isCancelled else { return }
            try rows.accept(page)
            loadedScope = scope
        } catch {
            if request == generation, scope == reader.scope, !Task.isCancelled {
                failed = true
            }
        }
    }
}

// MARK: - Telegram iOS Dark Chat Components

/// Pure OLED black base (`CYDS.Tone.bg`) with an ultra-subtle procedural ambient dot-grid and diagonal topographic contour
/// pattern (`0.035` white opacity) so the chat feels spatial and alive like Telegram iOS Dark.
struct CYTelegramChatWallpaper: View {
    var body: some View {
        ZStack {
            CYDS.Tone.bg
            Canvas { context, size in
                let ink = CYDS.Tone.text.opacity(0.035)
                let step: CGFloat = 28
                let cols = Int(ceil(size.width / step)) + 1
                let rows = Int(ceil(size.height / step)) + 1

                // Staggered ambient dot-grid
                for row in 0..<rows {
                    let xOffset: CGFloat = (row % 2 == 0) ? 0 : step * 0.5
                    let y = CGFloat(row) * step
                    for col in 0..<cols {
                        let x = CGFloat(col) * step + xOffset
                        let dotRect = CGRect(x: x - 1, y: y - 1, width: 2, height: 2)
                        context.fill(Path(ellipseIn: dotRect), with: .color(ink))
                    }
                }

                // Subtle diagonal topographic arcs
                let diagonalSpacing: CGFloat = 88
                var linePath = Path()
                var offset: CGFloat = -size.height
                while offset < size.width + size.height {
                    linePath.move(to: CGPoint(x: offset, y: 0))
                    linePath.addCurve(
                        to: CGPoint(x: offset + size.height * 0.6, y: size.height),
                        control1: CGPoint(x: offset + size.height * 0.25, y: size.height * 0.35),
                        control2: CGPoint(x: offset + size.height * 0.35, y: size.height * 0.65)
                    )
                    offset += diagonalSpacing
                }
                context.stroke(linePath, with: .color(ink), lineWidth: 0.75)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .ignoresSafeArea()
    }
}

/// Extracts compact `HH:mm` clock text via `IMInboxTime` (China timezone).
enum CYTelegramClock {
    static func hm(for raw: String?) -> String? {
        guard let date = IMInboxTime.parse(raw) else { return nil }
        switch IMInboxTime.dividerText(date, now: Date()) {
        case .today(let clock), .yesterday(let clock), .date(_, _, let clock):
            return clock
        }
    }
}

/// Session-local quote state set by right-swiping a message bubble or choosing Reply in its context menu.
struct CYIMReplyQuote: Equatable {
    let messageID: Int
    let senderLabel: String
    let preview: String
}

enum CYTelegramReactions {
    static let quickSet: [String] = ["❤️", "👍", "🔥", "😂", "😮"]
}

/// Telegram iOS Dark adaptive tailed bubble with inline bottom-trailing timestamp and outgoing double-check receipt.
struct CYTelegramMessageBubble<Sender: View, Content: View>: View {
    let isOwn: Bool
    let clock: String?
    var position: ChatGroupPosition = .single
    var inlineMeta: Bool = false
    @ViewBuilder let sender: () -> Sender
    @ViewBuilder let content: () -> Content
    @Environment(\.dynamicTypeSize) private var typeSize

    /// vf 12-11 (MP im/chat wxss `.bubble.other` 8 28 28 28 rpx, `.bubble.me` 28 8 28 28 rpx): the small corner is
    /// the top one next to the sender.
    private var bubbleShape: UnevenRoundedRectangle {
        let standard = SquarePostsMP.rpx(28)
        let tail = SquarePostsMP.rpx(8)
        return UnevenRoundedRectangle(
            topLeadingRadius: isOwn ? standard : tail,
            bottomLeadingRadius: standard,
            bottomTrailingRadius: standard,
            topTrailingRadius: isOwn ? tail : standard,
            style: .continuous
        )
    }

    /// MP `.bubble { max-width: 480rpx }`: the room left beside the bubble on a phone (own rows have no avatar).
    private var bubbleSideRoom: CGFloat {
        let row = SquarePostsMP.screenWidth - 2 * CYDS.Space.pageX
        let avatar = isOwn ? 0 : SquarePostsMP.rpx(64) + SquarePostsMP.rpx(16)
        return max(0, row - avatar - SquarePostsMP.rpx(480))
    }

    var body: some View {
        // MP `.sender-name` / `.msg-time`: 22 rpx above the bubble (secondary for theirs, tertiary for my time), 6 rpx gap.
        VStack(alignment: isOwn ? .trailing : .leading, spacing: SquarePostsMP.rpx(6)) {
            sender()
                .cyText(.caption)
                .foregroundStyle(isOwn ? CYDS.Tone.text3 : CYDS.Tone.text2)
                .padding(.horizontal, SquarePostsMP.rpx(8))
                .fixedSize(horizontal: false, vertical: true)
            // MP `.bubble`: 20 / 24 rpx padding; theirs `--cy-color-bg-elevated`, mine `--cy-color-action-primary-bg`; no outline.
            bubbleBody
                .padding(.horizontal, CYDS.Space.x3)
                .padding(.vertical, SquarePostsMP.rpx(20))
                .background(isOwn ? CYDS.Tone.accent : CYDS.Tone.card, in: bubbleShape)
        }
        .padding(isOwn ? .leading : .trailing, typeSize.isAccessibilitySize ? 0 : bubbleSideRoom)
        .frame(maxWidth: .infinity, alignment: isOwn ? .trailing : .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var bubbleBody: some View {
        let ink = isOwn ? CYDS.Tone.onAccent : CYDS.Tone.text
        let styledContent = content()
            .cyText(.body)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(ink)
            .environment(\.imPreviewInk, isOwn ? .sent : .page)

        if inlineMeta && !typeSize.isAccessibilitySize {
            HStack(alignment: .bottom, spacing: CYDS.Space.x2) {
                styledContent
                metaStamp
            }
        } else {
            VStack(alignment: .trailing, spacing: 3) {
                styledContent
                metaStamp
            }
        }
    }

    /// vf 12-11: the MP bubble carries no clock or read ticks (the time is the burst line above it); a caller that
    /// passes a clock still gets it.
    @ViewBuilder private var metaStamp: some View {
        if let clock, !clock.isEmpty {
            HStack(spacing: 3) {
                Text(verbatim: clock)
                    .cyText(.caption)
                    .monospacedDigit()
            }
            .foregroundStyle(isOwn ? CYDS.Tone.onAccent.opacity(0.55) : CYDS.Tone.text2.opacity(0.85))
        }
    }
}

/// Signature Telegram overlapping double-check read receipt icon.
private struct CYTelegramDoubleCheck: View {
    var body: some View {
        ZStack(alignment: .leading) {
            Image(systemName: "checkmark")
                .cyText(.caption)
            Image(systemName: "checkmark")
                .cyText(.caption)
                .offset(x: 4)
        }
        .padding(.trailing, 4)
        .accessibilityHidden(true)
    }
}

/// Horizontal right-swipe-to-reply interaction (44pt threshold, light haptic, peeking reply icon).
struct CYTelegramSwipeReplyModifier: ViewModifier {
    let enabled: Bool
    let onReply: () -> Void
    @State private var dragOffset: CGFloat = 0
    @State private var triggered = false
    @QuestifyReduceMotion private var reduceMotion

    private let threshold: CGFloat = 44

    func body(content: Content) -> some View {
        if enabled {
            ZStack(alignment: .leading) {
                replyIndicator
                content
                    .offset(x: reduceMotion ? 0 : dragOffset)
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 16, coordinateSpace: .local)
                    .onChanged { value in
                        let dx = value.translation.width
                        let dy = value.translation.height
                        guard dx > 0, abs(dx) > abs(dy) * 1.4 else { return }
                        let damped = min(dx * 0.65, 64)
                        dragOffset = damped
                        if damped >= threshold, !triggered {
                            triggered = true
                            CYHaptics.impactLight.play()
                        }
                    }
                    .onEnded { _ in
                        let shouldReply = triggered || dragOffset >= threshold
                        withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
                            dragOffset = 0
                        }
                        triggered = false
                        if shouldReply { onReply() }
                    }
            )
        } else {
            content
        }
    }

    @ViewBuilder private var replyIndicator: some View {
        let progress = min(max(dragOffset / threshold, 0), 1)
        if progress > 0.08 {
            Image(systemName: "arrowshape.turn.up.left.fill")
                .cyText(.caption)
                .foregroundStyle(triggered ? CYDS.Tone.onAccent : CYDS.Tone.text)
                .frame(width: 28, height: 28)
                .background(triggered ? CYDS.Tone.accent : CYDS.Tone.raised, in: Circle())
                .scaleEffect(reduceMotion ? 1 : (0.5 + 0.5 * progress))
                .opacity(Double(progress))
                .padding(.leading, CYDS.Space.x1)
                .accessibilityHidden(true)
        }
    }
}

extension View {
    func cyTelegramSwipeToReply(enabled: Bool, onReply: @escaping () -> Void) -> some View {
        modifier(CYTelegramSwipeReplyModifier(enabled: enabled, onReply: onReply))
    }
}

/// Compact reaction pills attached below a message bubble.
struct CYTelegramReactionBar: View {
    let reactions: [String]
    let isOwn: Bool
    let onToggle: (String) -> Void

    var body: some View {
        HStack(spacing: CYDS.Space.x1 + 2) {
            ForEach(reactions, id: \.self) { emoji in
                Button {
                    onToggle(emoji)
                } label: {
                    HStack(spacing: 3) {
                        Text(verbatim: emoji)
                            .cyText(.caption)
                        Text(verbatim: "1")
                            .cyText(.caption)
                            .monospacedDigit()
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                    .padding(.horizontal, CYDS.Space.x2)
                    .padding(.vertical, 3)
                    .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.pill, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: CYDS.Radius.pill, style: .continuous)
                            .stroke(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
                    )
                }
                .buttonStyle(.cyPressable)
            }
        }
        .frame(maxWidth: .infinity, alignment: isOwn ? .trailing : .leading)
        .padding(.leading, isOwn ? 0 : 36)
        .accessibilityElement(children: .contain)
    }
}

/// Reply quote banner anchored right above the Telegram composer bar.
struct CYTelegramReplyBanner: View {
    let quote: CYIMReplyQuote
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: CYDS.Space.x2) {
            Capsule()
                .fill(CYDS.Tone.accent)
                .frame(width: 2.5, height: 30)
                .accessibilityHidden(true)
            Image(systemName: "arrowshape.turn.up.left.fill")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: quote.senderLabel)
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
                Text(verbatim: quote.preview)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(1)
            }
            Spacer(minLength: CYDS.Space.x1)
            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.cyPressable)
            .accessibilityLabel(Text("club.channel.reply.cancel"))
            .accessibilityIdentifier("im.chat.replyBanner.dismiss")
        }
        .padding(.leading, CYDS.Space.x3)
        .padding(.trailing, CYDS.Space.x1)
        .padding(.vertical, CYDS.Space.x1)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                .stroke(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
        .accessibilityIdentifier("im.chat.replyBanner")
    }
}

/// Telegram iOS Dark glass capsule composer reusing `MessageComposerModel` and preserving every existing
/// send/retry/flight/receipt flow and accessibility identifier.
@MainActor struct CYTelegramMessageComposer: View {
    @StateObject private var model: MessageComposerModel
    let identity: MessagingReadIdentity?
    let conversationReady: Bool
    var blockedReasonKey: LocalizedStringKey? = nil
    let canReply: () -> Bool
    let createPoll: (() -> Void)?
    var attach: ((IMComposerPlusItem) -> Void)? = nil
    var pickRoute: (() -> Void)? = nil
    let flight: IMSendFlight?
    let replyingTo: CYIMReplyQuote?
    let onDismissReply: () -> Void
    let onAcknowledged: (MessagingMessage) -> Void

    @QuestifyReduceMotion private var reduceMotion
    @StateObject private var idleFlight = IMSendFlight()
    @Environment(\.locale) private var locale
    @Environment(\.themeDomain) private var themeDomain
    @State private var confirmsRetry = false
    @FocusState private var typing: Bool

    init(
        coordinator: MessageActionCoordinator,
        identity: MessagingReadIdentity?,
        conversationReady: Bool,
        blockedReasonKey: LocalizedStringKey? = nil,
        canReply: @escaping () -> Bool = { true },
        createPoll: (() -> Void)? = nil,
        flight: IMSendFlight? = nil,
        attach: ((IMComposerPlusItem) -> Void)? = nil,
        pickRoute: (() -> Void)? = nil,
        replyingTo: CYIMReplyQuote? = nil,
        onDismissReply: @escaping () -> Void = {},
        onAcknowledged: @escaping (MessagingMessage) -> Void
    ) {
        self.createPoll = createPoll
        self.flight = flight
        self.attach = attach
        self.pickRoute = pickRoute
        self.blockedReasonKey = blockedReasonKey
        self.replyingTo = replyingTo
        self.onDismissReply = onDismissReply
        _model = StateObject(wrappedValue: MessageComposerModel(coordinator))
        self.identity = identity
        self.conversationReady = conversationReady
        self.canReply = canReply
        self.onAcknowledged = onAcknowledged
    }

    private var ready: Bool {
        conversationReady && canReply() && model.appearance != nil
            && model.coordinator.isConfigured && model.coordinator.isCurrentAccount
    }

    private var placeholderKey: LocalizedStringKey {
        if conversationReady && !canReply() { return "message.send.placeholder.noReply" }
        return conversationReady ? "message.send.placeholder" : "message.send.placeholder.unavailable"
    }

    private var canCompose: Bool {
        ready && model.state != .sending && model.state != .outcomeUnknown && model.state != .closed
    }

    private var draftIsEmpty: Bool {
        model.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            statusStrip
            if let quote = replyingTo {
                CYTelegramReplyBanner(quote: quote, onDismiss: onDismissReply)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
            composerRow
            if !conversationReady {
                Text(blockedReasonKey ?? "message.send.historyRequired")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
        // vf 12-11 (MP im/chat wxss `.input-bar`): `--cy-bg-card` bar, 16 rpx / `--cy-page-x` padding, a 1 rpx
        // `--cy-border-line` (= border-strong) top edge.
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.vertical, CYDS.Space.x2)
        .background(Theme.Color.bgSurface(in: themeDomain))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(CYDS.Tone.text.opacity(0.16))
                .frame(height: SquarePostsMP.rpx(1))
        }
        .privacySensitive()
        .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: replyingTo)
        .onAppear { model.observe() }
        .onChange(of: model.state) { _, state in
            if ready, case .acknowledged(let receipt) = state { onAcknowledged(receipt) }
            switch state {
            case .sending: break
            case .acknowledged: if !ready { flight?.cancel() }
            default: flight?.cancel()
            }
        }
        .onChange(of: identity) { _, _ in
            let visible = model.appearance != nil
            model.retire()
            model.draft = ""
            confirmsRetry = false
            if visible { model.observe() }
        }
        .onChange(of: canReply()) { _, allowed in
            if !allowed { model.invalidateQueued(); confirmsRetry = false }
        }
        .onDisappear {
            model.retire()
            confirmsRetry = false
            typing = false
            flight?.cancel()
        }
        .cySheet(isPresented: $confirmsRetry) {
            CYConfirmSheet(
                title: appLocalized("message.send.retryTitle", locale: locale),
                message: appLocalized("message.send.retryHint", locale: locale),
                confirmTitle: appLocalized("message.send.retry", locale: locale)
            ) {
                guard let clientID = model.coordinator.pendingClientMessageID,
                      let token = model.prepare(.retry(clientID), identity: identity, canReply: ready) else { return }
                Task { await model.perform(token, canReply: { ready }) }
            }
            .cyDomainSheet(detents: [.peek, .half])
        }
    }

    @ViewBuilder private var statusStrip: some View {
        switch model.state {
        case .sending, .acknowledged, .idle:
            EmptyView()
        case .outcomeUnknown, .rejected:
            Text(LocalizedStringKey(model.state == .outcomeUnknown ? "message.send.unknown" : "message.send.rejected"))
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.danger)
                .accessibilityIdentifier("message.send.issue")
            if let row = RequestReferenceRow(pathFragment: "/api/im/") { row }
            if let text = model.coordinator.pendingText {
                Text(verbatim: text)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(3)
            }
            Button("message.send.retry") { confirmsRetry = true }
                .disabled(!ready)
                .accessibilityIdentifier("message.send.retry")
        case .closed:
            Text("message.send.closed")
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
        }
    }

    /// MP `.plus` · `.inp-wrap` (the send circle sits inside the field, on the right), 16 rpx apart.
    private var composerRow: some View {
        HStack(alignment: .bottom, spacing: CYDS.Space.x2) {
            leadingControls
            HStack(alignment: .bottom, spacing: 0) {
                inputCapsule
                sendButton
            }
            .background(CYDS.Tone.bg, in: RoundedRectangle(cornerRadius: SquarePostsMP.rpx(32), style: .continuous))
        }
    }

    @ViewBuilder private var leadingControls: some View {
        if let attach {
            Menu {
                ForEach(IMComposerPlusItem.allCases) { item in
                    if item != .poll || createPoll != nil {
                        Button {
                            if item == .poll { createPoll?() } else { attach(item) }
                        } label: {
                            Label(LocalizedStringKey("im.composer.plus." + item.rawValue), systemImage: item.systemImage)
                        }
                        .accessibilityIdentifier("im.composer.plus." + item.rawValue)
                    }
                }
            } label: {
                circleAccessoryIcon("plus", active: canCompose)
            }
            .disabled(!canCompose)
            .accessibilityLabel(Text("im.composer.plus"))
            .accessibilityIdentifier("im.composer.plus")
        } else if let createPoll {
            Button(action: createPoll) {
                circleAccessoryIcon("plus", active: canCompose)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("poll.create"))
            .accessibilityIdentifier("poll.createEntry")
        }

        if let pickRoute {
            Button(action: pickRoute) {
                circleAccessoryIcon("map", active: canCompose)
            }
            .buttonStyle(.plain)
            .disabled(!canCompose)
            .accessibilityLabel(Text("im.composer.plus.route"))
            .accessibilityIdentifier("im.composer.routePicker")
        }
    }

    /// MP `.plus`: an 88 rpx circle on the page colour, `--cy-text-secondary` (= tertiary) glyph.
    private func circleAccessoryIcon(_ symbol: String, active: Bool) -> some View {
        Image(systemName: symbol)
            .cyText(.bodyMedium)
            .foregroundStyle(CYDS.Tone.text3)
            .opacity(active ? 1 : 0.45)
            .frame(width: SquarePostsMP.rpx(88), height: SquarePostsMP.rpx(88))
            .background(CYDS.Tone.bg, in: Circle())
            .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
            .contentShape(Rectangle())
    }

    /// MP `.inp`: 88 rpx tall on the page colour, `--cy-radius-lg`, 28 rpx leading padding, 28 rpx text.
    private var inputCapsule: some View {
        ZStack(alignment: .topLeading) {
            TextField(placeholderKey, text: $model.draft, axis: .vertical)
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text)
                .lineLimit(1...5)
                .textFieldStyle(.plain)
                .padding(.vertical, CYDS.Space.x3)
                .padding(.leading, SquarePostsMP.rpx(28))
                .focused($typing)
                .disabled(!model.acceptsTyping)
                .accessibilityIdentifier("message.send.input")
            CYTelegramComposerFieldSlot(
                flight: flight ?? idleFlight,
                fieldIsEmpty: model.draft.isEmpty,
                showsReceipt: isAcknowledged && !typing
            )
        }
        .frame(minHeight: SquarePostsMP.rpx(88))
        .cyAnimation(CYMotion.fade, value: model.state == .sending)
    }

    private var isAcknowledged: Bool {
        if case .acknowledged = model.state { return true }
        return false
    }

    private var sendButton: some View {
        let live = !(draftIsEmpty || !canCompose)
        let sending = model.state == .sending
        let filled = live || sending
        return Button {
            typing = false
            guard let token = model.prepare(.send(model.draft), identity: identity, canReply: ready) else { return }
            flight?.launch(model.draft)
            let activeFlight = flight
            Task {
                let accepted = await model.perform(token, canReply: { ready })
                if !accepted { activeFlight?.cancel() }
            }
        } label: {
            ZStack {
                Image(systemName: "arrow.up")
                    .cyText(.bodyMedium)
                    .opacity(sending ? 0 : 1)
                    .scaleEffect(sending && !reduceMotion ? 0.25 : 1)
                    .blur(radius: sending && !reduceMotion ? 4 : 0)
                ProgressView()
                    .controlSize(.small)
                    .tint(CYDS.Tone.onAccent)
                    .opacity(sending ? 1 : 0)
                    .scaleEffect(sending || reduceMotion ? 1 : 0.25)
                    .blur(radius: sending || reduceMotion ? 0 : 4)
                    .accessibilityHidden(true)
            }
            // MP `.send-circle`: 72 rpx; idle `--cy-color-bg-surface-subtle` + tertiary, active the primary fill.
            .foregroundStyle(filled ? CYDS.Tone.onAccent : CYDS.Tone.text3)
            .frame(width: SquarePostsMP.rpx(72), height: SquarePostsMP.rpx(72))
            .background {
                Circle().fill(filled ? CYDS.Tone.accent : CYDS.Tone.card)
            }
            .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
            .contentShape(Rectangle())
            .animation(CYMotion.press, value: live)
            .cyAnimation(CYMotion.smooth, value: sending)
        }
        .accessibilityLabel(Text("message.send.button"))
        .accessibilityValue(sending ? Text("message.send.sending") : Text(verbatim: ""))
        .sensoryFeedback(.impact(weight: .light), trigger: model.draft.isEmpty)
        .buttonStyle(.plain)
        .disabled(!canCompose || draftIsEmpty)
        .accessibilityIdentifier("message.send.button")
    }
}

private struct CYTelegramComposerFieldSlot: View {
    @ObservedObject var flight: IMSendFlight
    let fieldIsEmpty: Bool
    let showsReceipt: Bool
    var body: some View {
        if let ghost = flight.ghost, fieldIsEmpty {
            IMSendGhost(text: ghost, key: flight.ghostKey, namespace: flight.namespace, fill: CYDS.Tone.card)
        } else if showsReceipt, fieldIsEmpty {
            CYTelegramComposerReceipt()
        }
    }
}

private struct CYTelegramComposerReceipt: View {
    @State private var wordsIn = false
    var body: some View {
        Text("message.send.accepted")
            .cyText(.bodyCompact)
            .foregroundStyle(CYDS.Tone.text2)
            .opacity(wordsIn ? 1 : 0)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 10)
            .padding(.horizontal, CYDS.Space.x4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous))
            .allowsHitTesting(false)
            .accessibilityIdentifier("message.send.receipt")
            .transition(.asymmetric(insertion: .identity, removal: AnyTransition.opacity.animation(CYMotion.exit)))
            .onAppear {
                withAnimation(CYMotion.enter.delay(CYMotion.Duration.standard * 0.5)) { wordsIn = true }
            }
    }
}
