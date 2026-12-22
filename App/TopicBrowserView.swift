import CheinRoute
import SwiftUI

/// Player topic list hosted by `SessionTopicBrowserView`.
/// Live list: home `pages/index` 主题 feed (`bottomTopicList`). `loadBottomTopicList` posts
/// `/api/topic/list` with page size 20 and `sort_type` 1, then each card opens
/// `/pages/topic/index/index`. `pages/topic/catalog` only redirects old share cards.
@MainActor
struct TopicBrowserView: View {
    let reader: any TopicReading
    var onClose:(()->Void)? = nil
    var categoryID: String? = nil
    var pageSize: Int = 20
    var publicMerchant: PublicMerchantHomeContext? = nil
    var makeAudio: (@MainActor () -> PlatformAudioPlayback)? = nil
    var makeExternalMaps: (@MainActor () -> PlatformExternalMaps)? = nil
    var startHost: TopicStartHost? = nil
    var selfPlayDestination: ((TopicDetail) -> AnyView)? = nil
    /// release-readiness r3 run 15 (3.1.1): the build's self-play sale gate, passed to topic detail.
    var selfPlayOffered: ((TopicDetail) -> Bool)? = nil
    @State private var pagination = TopicPagination()
    @State private var loadedKey: Key?
    @State private var loading = false
    @State private var refreshing = false
    @State private var failedPage: Int?
    @State private var issue: TopicScreenIssue?
    @State private var generation = 0
    @State private var artworkRevision = UUID()
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    @Environment(\.openURL) private var openURL
    private struct Key: Hashable { let readerID: ObjectIdentifier; let scope: UUID; let query: TopicQuery; let configured: Bool }
    /// Same fields as `loadBottomTopicList`: page size, `sort_type` 1, no keyword and no recommend flag.
    private var query: TopicQuery {
        TopicQuery(keyword: nil, categoryID: categoryID, recommend: false, pageSize: pageSize, sortType: "1")
    }
    private var key: Key {
        Key(readerID: ObjectIdentifier(reader), scope: reader.scope, query: query, configured: reader.isConfigured)
    }
    private var showSkeleton: Bool {
        reader.isConfigured && pagination.rows.isEmpty && loadedKey != key && failedPage == nil && issue == nil
    }
    private var showEmpty: Bool {
        reader.isConfigured && pagination.rows.isEmpty && !loading && failedPage == nil && issue == nil && loadedKey == key
    }
    var body: some View {
        NavigationStack {
            List {
                if !reader.isConfigured {
                    TopicIssueView(issue: .notConfigured)
                } else if showSkeleton {
                    // First page: two feed-card placeholders (`cy-skeleton type="feed-card" count="2"`).
                    CYSkeleton(variant: .feedCard, label: "topic.loading")
                        .accessibilityIdentifier("topic.loading")
                        .listRowBackground(Color.clear)
                } else {
                    if let issue, (issue == .unauthorized || issue == .notConfigured) {
                        TopicIssueView(issue: issue) { Task { await load(reset: pagination.rows.isEmpty) } }
                    } else if let failedPage {
                        CYInlineError(
                            text: Text(LocalizedStringKey(failedPage > 1 ? "mpfresh.home.streamFailed.topics.more" : "mpfresh.home.streamFailed.topics.first"), tableName: "MpFresh"),
                            retryTitle: "topic.retry",
                            retryIdentifier: "topic.retry",
                            onRetry: { Task { await load(reset: failedPage == 1) } }
                        )
                        .accessibilityIdentifier("topic.error")
                        .listRowBackground(Color.clear)
                    }
                    if showEmpty {
                        // `cy-empty` title only: 暂时没有主题. No action.
                        CYEmptyState(systemImage: "map", "homeFeed.topicsEmpty", messageIdentifier: "topic.empty")
                            .listRowBackground(Color.clear)
                    }
                    ForEach(pagination.rows) { item in
                        topicRow(item)
                    }
                    if pagination.hasMore && failedPage == nil && issue == nil && loadedKey == key && !pagination.rows.isEmpty && !refreshing {
                        // Reach-bottom loads the next page. The row stays for VoiceOver.
                        CYLoadMoreRow("homeFeed.loadingMore", isLoading: loading) { Task { await load(reset: false) } }
                            .accessibilityIdentifier("topic.loadMore")
                            .listRowBackground(Color.clear)
                    } else if !pagination.hasMore && !pagination.rows.isEmpty && failedPage == nil && issue == nil && !loading {
                        Text(verbatim: HomeIndexParityPresentation.noMoreFooterCopy(locale: locale))
                            .font(.footnote)
                            .foregroundStyle(CYDS.Tone.text2)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .accessibilityIdentifier("topic.noMore")
                            .listRowBackground(Color.clear)
                    }
                }
            }
            // Liquid Dark (std-refs 12-10): topic rows float on the black canvas.
            .scrollContentBackground(.hidden)
            .cyLiquidCanvas()
            .appNavigationTitle("homeFeed.topics")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { if let onClose { ToolbarItem(placement:.cancellationAction) { Button("action.close",action:onClose) } } }
            .task(id: key) {
                // Back resumes the accepted same-reader/query pages. A cancelled initial
                // read has no loadedKey, and a failed read keeps its issue, so both retry.
                // Explicit refresh still resets; a changed query or owner never reuses rows.
                guard loadedKey != key || issue != nil else { return }
                await load(reset: true)
            }
            .refreshable {
                refreshing = true
                defer { refreshing = false }
                await load(reset: true)
            }
            .onDisappear { generation += 1; loading = false }
            .accessibilityIdentifier("topic.browser")
        }
    }

    /// Cover (eyebrow, name, category tags) then 价格 / 时间 / 地点. A place with text opens Maps;
    /// an empty place stays on the card and opens the topic.
    private func topicRow(_ item: TopicSummary) -> some View {
        let place = placeText(item)
        let maps = HomeFeedMapsLink.url(for: place)
        return VStack(alignment: .leading, spacing: 12) {
            NavigationLink {
                TopicDetailView(id: item.id, reader: reader, publicMerchant: publicMerchant, makeAudio: makeAudio, makeExternalMaps: makeExternalMaps, startHost: startHost, selfPlayDestination: selfPlayDestination, selfPlayOffered: selfPlayOffered)
            } label: {
                VStack(alignment: .leading, spacing: 12) {
                    QuestifyImageEntityCard(imageSource: item.imageURL, title: item.name,
                                            fallbackTitle: LocalizedStringKey(""),
                                            fallbackSymbol: "map", minimumHeight: 260, progressiveBlur: .cover,
                                            artworkIdentity: .init(owner: reader.scope.uuidString, content: "topic:\(item.id)", version: artworkRevision.uuidString)) {
                        tagLine(feedTags(item))
                    }
                    .fallbackArtwork(MPAsset.BannerCover.homeRouteCityPlaceholder)
                    .eyebrow(eyebrow(item))
                    priceRow(item)
                    timeRow(item)
                    if maps == nil { placeRow(place) }
                }
            }
            .buttonStyle(CYPressableStyle())
            .questifyHidesLinkIndicator()
            .accessibilityIdentifier("topic.row.\(item.id)")
            if let maps, let place {
                Button { openURL(maps) } label: { placeRow(place) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("accountCollection.coupon.openInMaps"))
                    .accessibilityValue(Text(verbatim: place))
                    .accessibilityIdentifier("topic.row.\(item.id).place")
            }
        }
        .questifyCardListRow()
    }

    /// `feed-card.js`: productType 1 → 城市定向, 2 → 自由探索, otherwise no eyebrow.
    private func eyebrow(_ item: TopicSummary) -> LocalizedStringKey? {
        switch item.productType {
        case 1: return "homeFeed.type.orienteering"
        case 2: return "homeFeed.type.freeExplore"
        default: return nil
        }
    }

    /// `feed-card.js` `feedTags`: category names except 城市漫步, at most two.
    private func feedTags(_ item: TopicSummary) -> [String] {
        item.topicListFeedTags
    }

    @ViewBuilder private func tagLine(_ tags: [String]) -> some View {
        if !tags.isEmpty {
            HStack(spacing: 6) {
                ForEach(Array(tags.enumerated()), id: \.offset) { _, tag in
                    Text(verbatim: tag)
                }
            }
            .accessibilityIdentifier("topic.tags")
        }
    }

    /// `money.wxs` `amount` plus 起. A missing amount is ¥0.
    @ViewBuilder private func priceRow(_ item: TopicSummary) -> some View {
        if CheinRoutePrice.shows(item.minimumAmount ?? 0) {
            statusRow("homeFeed.status.price", value: Text("activity.pinned.price \(yuanAmount(item.minimumAmount))"))
        }
    }

    /// `formattedDateTime`, or 长期开放 when the start cannot be shown.
    @ViewBuilder private func timeRow(_ item: TopicSummary) -> some View {
        if let time = feedTime(item.startDate, locale: locale, zone: timeZone) {
            statusRow("homeFeed.status.time", value: Text(verbatim: time))
        } else {
            statusRow("homeFeed.status.time", value: Text("homeFeed.openEnded"))
        }
    }

    /// `addressName || address`. The row stays when both are empty.
    private func placeText(_ item: TopicSummary) -> String? {
        let name = item.addressName?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let name, !name.isEmpty { return name }
        let address = item.feedFacts.address?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let address, !address.isEmpty { return address }
        return nil
    }

    private func placeRow(_ place: String?) -> some View {
        statusRow("homeFeed.place", value: Text(verbatim: place ?? ""))
    }

    private func statusRow(_ label: LocalizedStringKey, value: Text) -> some View {
        LabeledContent {
            value
                .monospacedDigit()
                .foregroundStyle(.primary)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        } label: {
            Text(label).foregroundStyle(CYDS.Tone.text2)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }

    /// `utils/wxs/money.wxs` `amount`: ¥0 when empty, whole yuan without decimals, one decimal when the tenths digit is the last, otherwise two.
    private func yuanAmount(_ value: Decimal?) -> String {
        guard let value else { return yuanText(0, negative: false) }
        var rounded = Decimal()
        var source = value
        NSDecimalRound(&rounded, &source, 2, .plain)
        let negative = rounded < 0
        let magnitude = negative ? -rounded : rounded
        var cents = Decimal()
        var scaled = magnitude * 100
        NSDecimalRound(&cents, &scaled, 0, .plain)
        let count = NSDecimalNumber(decimal: cents).intValue
        return yuanText(count, negative: negative && count != 0)
    }

    /// Chinese keeps the `money.wxs` digits; other languages use `LocaleDisplay.money` (two decimals).
    private func yuanText(_ cents: Int, negative: Bool) -> String {
        guard LocaleDisplay.isChinese(locale) else {
            return LocaleDisplay.money(fen: negative ? -cents : cents, locale: locale)
        }
        return LocaleDisplay.currencySymbol(locale: locale) + (negative ? "-" : "") + yuanDigits(cents)
    }

    private func yuanDigits(_ cents: Int) -> String {
        if cents == 0 { return "0" }
        if cents % 100 == 0 { return String(cents / 100) }
        if cents % 10 == 0 { return "\(cents / 100).\(cents % 100 / 10)" }
        return "\(cents / 100).\(String(format: "%02d", cents % 100))"
    }

    /// `index-format.js` `formatDateTimeForDisplay`: `YYYY年M月D日 周X HH:mm` in Chinese. Other languages use the locale date and time.
    private func feedTime(_ raw: String?, locale: Locale, zone: TimeZone) -> String? {
        guard let date = feedClock(raw, zone: zone) else { return nil }
        // Chinese: the zh_Hans day pattern (`y年M月d日`) plus the short weekday (`周X`) and 24-hour time.
        let day = DateFormatter.dateFormat(fromTemplate: "yMMMd", options: 0, locale: Locale(identifier: "zh_Hans_CN")) ?? "yyyy-MM-dd"
        return LocaleDisplay.date(date, zhPattern: day + " EEE HH:mm", template: "yMMMdjmm", locale: locale, timeZone: zone)
    }

    /// Wall-clock start as written (`yyyy-MM-dd` with an optional time). A bad value stays nil so the row reads 长期开放.
    private func feedClock(_ raw: String?, zone: TimeZone) -> Date? {
        guard let raw else { return nil }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "/", with: "-")
        guard !text.isEmpty else { return nil }
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = zone
        for format in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: text) { return date }
        }
        return nil
    }

    private func load(reset: Bool) async {
        if !reset && loading { return }
        generation += 1
        let operation = generation, captured = key
        if reset { artworkRevision = UUID() }
        // A new reader or query drops the previous page. A refresh of the same query keeps the rows
        // until the replacement page arrives, matching the home feed.
        if reset && loadedKey != captured {
            pagination.reset()
            loadedKey = nil
            failedPage = nil
            issue = nil
        } else if reset && pagination.rows.isEmpty {
            loadedKey = nil
        }
        guard reader.isConfigured else { loading = false; failedPage = nil; return }
        loading = true
        defer { if operation == generation { loading = false } }
        let page = reset ? 1 : pagination.nextPage
        do {
            let result = try await reader.topicList(query: captured.query, pageNumber: page)
            try Task.checkCancellation()
            guard operation == generation, captured == key else { return }
            if reset {
                // Keep the rows already on screen until this page is accepted (home H-03).
                var next = TopicPagination()
                try next.accept(result)
                pagination = next
            } else {
                try pagination.accept(result)
            }
            loadedKey = captured
            failedPage = nil
            issue = nil
        } catch is CancellationError { }
        catch {
            guard operation == generation, captured == key else { return }
            issue = TopicScreenIssue(error)
            failedPage = page
            loadedKey = captured
        }
    }
}
