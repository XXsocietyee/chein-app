import SwiftUI

/// Host must observe its session and refresh this subtree when account/epoch/token changes.
/// `scope` prevents old personalized content from rendering during the replacement task.
@MainActor
struct TopicBrowserView: View {
    let reader: any TopicReading
    var onClose:(()->Void)? = nil
    var categoryID: String? = nil
    var pageSize: Int = 10
    var publicMerchant: PublicMerchantHomeContext? = nil
    var makeAudio: (@MainActor () -> PlatformAudioPlayback)? = nil
    var makeExternalMaps: (@MainActor () -> PlatformExternalMaps)? = nil
    var selfPlayDestination: ((TopicDetail) -> AnyView)? = nil
    /// release-readiness r3 run 15 (3.1.1): the build's self-play sale gate, passed to topic detail.
    var selfPlayOffered: ((TopicDetail) -> Bool)? = nil
    @State private var keyword = ""
    @State private var recommend = false
    @State private var pagination = TopicPagination()
    @State private var loadedKey: Key?
    @State private var loading = false
    @State private var issue: TopicScreenIssue?
    @State private var generation = 0
    @State private var artworkRevision = UUID()
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    private struct Key: Hashable { let readerID: ObjectIdentifier; let scope: UUID; let query: TopicQuery; let configured: Bool }
    private var key: Key {
        Key(readerID: ObjectIdentifier(reader), scope: reader.scope, query: TopicQuery(keyword: keyword.isEmpty ? nil : keyword, categoryID: categoryID, recommend: recommend, pageSize: pageSize), configured: reader.isConfigured)
    }
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("topic.recommended", isOn: $recommend)
                }
                if !reader.isConfigured { TopicIssueView(issue: .notConfigured) }
                else if loadedKey != key { CYSkeleton(variant: .feedCard, label: "topic.loading").accessibilityIdentifier("topic.loading").listRowBackground(Color.clear) }
                else {
                    if let issue { TopicIssueView(issue: issue) { Task { await load(reset: pagination.rows.isEmpty) } } }
                    if pagination.rows.isEmpty && !loading && issue == nil {
                        // k60-states 174: the empty list keeps one action. A filtered list clears its filters; otherwise reload.
                        ContentUnavailableView {
                            Label("topic.empty", systemImage: "map")
                        } actions: {
                            if recommend || !keyword.isEmpty {
                                CYStateActionButton(style: .primary, action: { recommend = false; keyword = "" }) { Text("discovery.clearFilters") }
                                    .accessibilityIdentifier("topic.empty.clearFilters")
                            } else {
                                CYStateActionButton(style: .secondary, action: { Task { await load(reset: true) } }) { Text("action.reload") }
                                    .accessibilityIdentifier("topic.empty.reload")
                            }
                        }
                        .accessibilityIdentifier("topic.empty").listRowBackground(Color.clear)
                    }
                    ForEach(pagination.rows) { item in
                        NavigationLink {
                            TopicDetailView(id: item.id, reader: reader, publicMerchant: publicMerchant, makeAudio: makeAudio, makeExternalMaps: makeExternalMaps, selfPlayDestination: selfPlayDestination, selfPlayOffered: selfPlayOffered)
                        } label: {
                            // Same card as home: cover, title, one date · place line, starting price.
                            QuestifyImageEntityCard(imageSource:item.imageURL,title:item.name,
                                                    fallbackSymbol:"map",minimumHeight:260,progressiveBlur:.cover,
                                                    artworkIdentity:.init(owner:reader.scope.uuidString,content:"topic:\(item.id)",version:artworkRevision.uuidString)) {
                                QuestifyCardSummary(meta: QuestifyCardText.metaLine(date: QuestifyCardText.date(item.startDate, locale: locale, displayTimeZone: timeZone), place: item.addressName),
                                                    price: QuestifyCardText.amount(item.minimumAmount, locale: locale), onArtwork: true)
                            }
                        }.buttonStyle(QuestifyCardButtonStyle()).questifyHidesLinkIndicator().questifyCardListRow()
                        .accessibilityIdentifier("topic.row.\(item.id)")
                    }
                    if loading { ProgressView("topic.loading").frame(maxWidth: .infinity).listRowBackground(Color.clear) }
                    else if pagination.hasMore && issue == nil {
                        CYLoadMoreRow("topic.loadMore", isLoading: loading) { Task { await load(reset: false) } }
                            .accessibilityIdentifier("topic.loadMore")
                    }
                }
                Section {} footer: { Text("topic.readOnly") }
            }
            .appNavigationTitle("topic.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { if let onClose { ToolbarItem(placement:.cancellationAction) { Button("action.close",action:onClose) } } }
            .searchable(text: $keyword, prompt: "topic.search")
            .task(id: key) {
                // Back resumes the accepted same-reader/query pages. A cancelled initial
                // read has no loadedKey, and a failed read keeps its issue, so both retry.
                // Explicit refresh still resets; a changed query or owner never reuses rows.
                guard loadedKey != key || issue != nil else { return }
                await load(reset: true)
            }
            .refreshable { await load(reset: true) }
            .onDisappear { generation += 1; loading = false }
            .accessibilityIdentifier("topic.browser")
        }
    }
    private func load(reset: Bool) async {
        if !reset && loading { return }
        generation += 1
        let operation = generation, captured = key
        if reset { artworkRevision = UUID(); pagination.reset(); loadedKey = nil }
        issue = nil
        guard reader.isConfigured else { loading = false; return }
        loading = true
        defer { if operation == generation { loading = false } }
        let page = reset ? 1 : pagination.nextPage
        do {
            let result = try await reader.topicList(query: captured.query, pageNumber: page)
            try Task.checkCancellation()
            guard operation == generation, captured == key else { return }
            try pagination.accept(result); loadedKey = captured
        } catch is CancellationError { }
        catch {
            guard operation == generation, captured == key else { return }
            issue = TopicScreenIssue(error); loadedKey = captured
        }
    }
}
