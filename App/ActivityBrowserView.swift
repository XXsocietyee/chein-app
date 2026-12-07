import SwiftUI

/// The existing activity route owns its destination independently of refreshed list rows.
/// This identity does not select a gameplay mode.
private struct ActivityListDestination: Hashable { let id: Int }

/// Player activity stream the home page opens (`pages/index/index` 活动 tab, `loadBottomActivityList`).
/// Official events stay on `OfficialEventsBrowserView`. The 城瘾玩法 page loads server articles
/// (`subpackageA/pages/infomation`); this screen does not ship invented guide bodies.
@MainActor struct ActivityBrowserView: View {
    let reader: any ActivityReading
    var playReaderForActivity: ((Int)->PlaySessionReader)? = nil
    var peopleProfile: ActivityPeopleProfileContext? = nil
    var registrationEnabled=false
    @StateObject private var model = ActivityListModel()
    @State private var query = ""
    @State private var path: [ActivityListDestination] = []
    @State private var readerChange: UInt64 = 0
    @State private var loads = SignedInContentDetailLoadOwner()
    /// Activity cards zoom into the detail they open (iOS 18+; a plain push on iOS 17 and under Reduce Motion).
    @Namespace private var hero
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    @Environment(\.timeZone) private var timeZone
    private var identity: ActivityListReadIdentity { _ = readerChange; return ActivityListReadIdentity(reader) }
    private var submittedSearch: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                CYDS.Tone.bg.ignoresSafeArea()
                if !reader.activityListIsConfigured {
                    CYEmptyState(
                        systemImage: "network.slash",
                        "activity.unavailable",
                        detail: LocalizedStringKey(reader.activityListUnavailableMessageKey ?? "auth.notConfigured"),
                        kind: .offline
                    )
                } else if model.identity != identity || (model.isLoading && model.items.isEmpty && !model.failed) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                            CYSkeleton(variant: .feedCard, label: "activity.loading")
                            CYSkeleton(variant: .feedCard, label: "activity.loading")
                        }
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.top, CYDS.Space.x3)
                        .accessibilityIdentifier("activity.list.loading")
                    }
                    .scrollIndicators(.hidden)
                    .cyLoadSwapBranch()
                } else if model.failed && model.items.isEmpty {
                    activityIssue(
                        "square.cloud.eventListLoadFailed",
                        messageIdentifier: "activity.list.error",
                        actionIdentifier: "activity.list.retry"
                    ) {
                        loads.start { await model.load(reader: reader, reset: true, keyword: query) }
                    }
                } else if model.items.isEmpty {
                    // Submitted search keeps the browser's empty title. An unfiltered page uses the home stream's 暂时没有活动.
                    activityIssue(
                        submittedSearch ? "activity.empty" : "homeFeed.activitiesEmpty",
                        systemImage: "tray",
                        messageIdentifier: "activity.list.empty",
                        kind: .generic
                    )
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: CYDS.Space.x5) {
                            ForEach(Array(model.items.enumerated()), id: \.element.id) { index, item in
                                streamRow(item)
                                    .cyPageArrival("activity-list", index: index)
                            }
                            if model.failed {
                                activityIssue(
                                    "activity.list.more.failed",
                                    messageIdentifier: "activity.list.more.error",
                                    actionIdentifier: "activity.list.loadMore"
                                ) {
                                    loads.start { await model.load(reader: reader, reset: false, keyword: query) }
                                }
                            } else if model.hasMore {
                                CYLoadMoreRow("homeFeed.loadingMore", isLoading: model.isLoading) {
                                    loads.start { await model.load(reader: reader, reset: false, keyword: query) }
                                }
                                .accessibilityIdentifier("activity.list.loadMore")
                            } else if !model.isLoading {
                                Text(verbatim: HomeIndexParityPresentation.noMoreFooterCopy(locale: locale))
                                    .cyText(.meta)
                                    .foregroundStyle(CYColor.textSecondary)
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .accessibilityIdentifier("activity.list.noMore")
                            }
                            if model.isLoading, model.hasMore == false {
                                CYLoadingState("homeFeed.loadingMore", messageIdentifier: "activity.list.loadingMore")
                            }
                        }
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.top, CYDS.Space.x2)
                        .padding(.bottom, CYDS.Space.x8)
                    }
                    .scrollIndicators(.hidden)
                    .background(CYDS.Tone.bg.ignoresSafeArea())
                    .refreshable { await loads.run { await model.load(reader: reader, reset: true, keyword: query) } }
                    .accessibilityIdentifier("activity.list.content")
                    .cyLoadSwapBranch()
                }
            }
            .cyLoadSwap(value: model.identity != identity || (model.isLoading && model.items.isEmpty && !model.failed))
            .appNavigationTitle("activity.browse")
            .navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
            .searchable(text:$query,placement:.navigationBarDrawer(displayMode:.always),prompt:"activity.search")
            .onSubmit(of:.search) { loads.start { await model.load(reader: reader, reset: true, keyword: query) } }
            .onChange(of: query) { _, text in
                if text.isEmpty, model.canClearSearch(reader: reader) {
                    loads.start { await model.clearSearchIfNeeded(reader: reader) }
                }
            }
            .task(id: identity) {
                if model.identity != identity { query = "" }
                await loads.run { await model.resume(reader: reader, keyword: query) }
            }
            .onDisappear { loads.cancel(); model.cancelPending() }
            // Kept outside replaceable content, preserving a pushed Activity→topic route.
            .navigationDestination(for: ActivityListDestination.self) { destination in
                ActivityDetailView(id:destination.id,reader:reader,playReaderForActivity:playReaderForActivity,
                    registrationEnabled:registrationEnabled,peopleProfile:peopleProfile)
                    .cyHeroDestination(destination.id, in: hero)
            }
        }
        .onReceive(reader.activityPresentationChanges) { readerChange &+= 1 }
        .onChange(of: ObjectIdentifier(reader)) { _, _ in path = [] }
        .cyDomainScreen(.player)
    }

    /// Title text keeps the accessibility identifier the activity list tests read as a static text.
    /// `CYEmptyState` puts that identifier on the container, which those tests do not see.
    @ViewBuilder private func activityIssue(
        _ title: LocalizedStringKey,
        systemImage: String = "exclamationmark.triangle",
        messageIdentifier: String,
        actionIdentifier: String? = nil,
        kind: CYStateKind = .failure,
        action: (() -> Void)? = nil
    ) -> some View {
        ContentUnavailableView {
            Label {
                Text(title).accessibilityIdentifier(messageIdentifier)
            } icon: {
                if let art = CYEmptyIllustration.kind(matching: systemImage) {
                    CYEmptyIllustration(kind: art, size: 96)
                } else {
                    Image(systemName: kind.symbol)
                }
            }
        } actions: {
            if let action, let actionIdentifier {
                CYStateActions {
                    Button(action: action) { Text("action.retry") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier(actionIdentifier)
                }
            }
        }
    }

    private func streamRow(_ item: ActivitySummary) -> some View {
        let place = ActivityStreamFacts.place(item)
        let placeURL = HomeFeedMapsLink.url(for: place)
        return VStack(alignment: .leading, spacing: 0) {
            NavigationLink(value: ActivityListDestination(id: item.id)) {
                ActivityStreamCard(item: item, showsPlace: placeURL == nil)
                    .cyHeroSource(item.id, in: hero, cornerRadius: CYDS.Radius.card)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("activity.row.\(item.id)")
            if let placeURL, let place {
                Button { openURL(placeURL) } label: {
                    ActivityStreamStatusRow(label: "homeFeed.place") {
                        Text(verbatim: place)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("accountCollection.coupon.openInMaps"))
                .accessibilityValue(Text(verbatim: place))
                .accessibilityIdentifier("activity.row.\(item.id).place")
            }
        }
    }
}

/// `pages/index/index.wxml` `v2-fcard` + `v2-status` for the 活动 stream.
private struct ActivityStreamCard: View {
    let item: ActivitySummary
    var showsPlace: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone

    private var eyebrow: LocalizedStringKey? {
        switch item.productType {
        case 1: return "homeFeed.type.orienteering"
        case 2: return "homeFeed.type.freeExplore"
        default: return nil
        }
    }

    /// `utils/index/feed-card.js`: drop 城市漫步, keep the first two names.
    private var tags: [String] {
        Array(item.categoryNames.compactMap { raw -> String? in
            let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, name != "城市漫步" else { return nil }
            return name
        }.prefix(2))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            cover
            VStack(alignment: .leading, spacing: 0) {
                ActivityStreamStatusRow(label: "homeFeed.status.price", emphasis: true, showsDivider: true) {
                    Text("activity.pinned.price \(ActivityListMoney.amount(item.minimumAmount))")
                }
                ActivityStreamStatusRow(label: "homeFeed.status.time", showsDivider: true) {
                    if let shown = ActivityStreamClock.display(item.startDate, locale: locale, displayTimeZone: timeZone) {
                        Text(verbatim: shown)
                    } else {
                        Text("homeFeed.openEnded")
                    }
                }
                if showsPlace {
                    ActivityStreamStatusRow(label: "homeFeed.place") {
                        Text(verbatim: ActivityStreamFacts.place(item) ?? "")
                    }
                }
            }
        }
    }

    private var cover: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        let height: CGFloat = typeSize.isAccessibilitySize ? 300 : 248
        return ZStack {
            artwork.frame(maxWidth: .infinity, maxHeight: .infinity).clipped()
            CYProgressiveCardBlur(start: 0.44) {
                artwork.frame(maxWidth: .infinity, maxHeight: .infinity).clipped()
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .overlay(alignment: .bottomLeading) { caption }
        .clipShape(shape)
        .overlay { shape.strokeBorder(Color.white.opacity(0.10), lineWidth: CYDS.Size.hairline) }
        .contentShape(shape)
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            if let eyebrow {
                Text(eyebrow)
                    .cyText(.caption)
                    .foregroundStyle(Color.white.opacity(0.78))
                    .lineLimit(1)
            }
            if item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text("homeFeed.untitled").cyText(.pageTitle).foregroundStyle(Color.white).lineLimit(1)
            } else {
                Text(verbatim: item.name)
                    .cyText(.pageTitle)
                    .foregroundStyle(Color.white)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            }
            if !tags.isEmpty {
                HStack(spacing: CYDS.Space.x1) {
                    ForEach(tags, id: \.self) { tag in
                        Text(verbatim: tag)
                            .cyText(.caption, weight: .semibold)
                            .foregroundStyle(Color.white)
                            .lineLimit(1)
                            .padding(.horizontal, CYDS.Space.x2)
                            .padding(.vertical, CYDS.Space.x1)
                            .background(Capsule().fill(Color.white.opacity(0.20)))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x4)
    }

    @ViewBuilder private var artwork: some View {
        if let url = QuestifyCardArtwork.safeURL(item.imageURL) {
            PlayerFeedRemoteImage(url: url, maxPixel: 1200, placeholder: { coverFallback }, failure: { coverFallback })
        } else {
            coverFallback
        }
    }

    private var coverFallback: some View {
        MPAsset.BannerCover.homeRouteCityPlaceholder.resizable().scaledToFill()
    }
}

private struct ActivityStreamStatusRow<Value: View>: View {
    let label: LocalizedStringKey
    var emphasis = false
    var showsDivider = false
    @ViewBuilder var value: () -> Value

    var body: some View {
        LabeledContent {
            value()
                .cyText(emphasis ? .numericBody : .bodyCompact)
                .foregroundStyle(emphasis ? CYColor.textPrimary : CYColor.textSecondary)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        } label: {
            Text(label).cyText(.label).foregroundStyle(CYColor.textTertiary)
        }
        .padding(.vertical, CYDS.Space.x3)
        .overlay(alignment: .bottom) {
            if showsDivider {
                Rectangle().fill(CYColor.borderSubtle).frame(height: CYDS.Size.hairline)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private enum ActivityStreamFacts {
    /// `addressName || address || ''`. A missing place stays blank, not an em dash.
    static func place(_ item: ActivitySummary) -> String? {
        for raw in [item.addressName, item.address] {
            let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !trimmed.isEmpty, trimmed != HomeFeedSurfaceState.unknownText { return trimmed }
        }
        return nil
    }
}

/// `utils/wxs/money.wxs` `amount`: ¥ plus the amount. Empty is ¥0.
/// Whole yuan has no fraction; otherwise one decimal; two only when hundredths are non-zero.
private enum ActivityListMoney {
    static func amount(_ value: Decimal?) -> String {
        guard let value, !value.isNaN else { return "¥0" }
        return "¥" + body(value)
    }

    private static func body(_ value: Decimal) -> String {
        let negative = value < 0
        var magnitude = negative ? -value : value
        var cents = Decimal()
        var scaled = magnitude * 100
        NSDecimalRound(&cents, &scaled, 0, .plain)
        let whole = NSDecimalNumber(decimal: cents).int64Value
        if whole == 0 { return "0" }
        let sign = negative ? "-" : ""
        if whole % 100 == 0 { return sign + String(whole / 100) }
        if whole % 10 == 0 {
            let tenths = whole / 10
            return sign + String(tenths / 10) + "." + String(tenths % 10)
        }
        let yuan = whole / 100
        let fraction = whole % 100
        return sign + String(yuan) + "." + (fraction < 10 ? "0" : "") + String(fraction)
    }
}

/// `utils/index/index-format.js` `formatDateTimeForDisplay` for Chinese: `2026年9月5日 周六 14:30`.
/// A date the page cannot parse is omitted so the row reads 长期开放.
private enum ActivityStreamClock {
    static func display(_ raw: String?, locale: Locale, displayTimeZone: TimeZone) -> String? {
        guard let raw else { return nil }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "/", with: "-")
        guard !text.isEmpty else { return nil }
        if LocaleDisplay.isChinese(locale) { return chinese(text, timeZone: displayTimeZone) }
        return QuestifyCardText.date(raw, locale: locale, displayTimeZone: displayTimeZone)
    }

    private static func chinese(_ text: String, timeZone: TimeZone) -> String? {
        let pattern = #"^(\d{4})-(\d{1,2})-(\d{1,2})(?:[ T](\d{1,2}):(\d{1,2}))?"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        func group(_ index: Int) -> Int? {
            let range = match.range(at: index)
            guard range.location != NSNotFound, let span = Range(range, in: text) else { return nil }
            return Int(text[span])
        }
        guard let year = group(1), let month = group(2), let day = group(3),
              (1...12).contains(month), (1...31).contains(day) else { return nil }
        let hour = group(4) ?? 0
        let minute = group(5) ?? 0
        guard (0...23).contains(hour), (0...59).contains(minute) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let components = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        guard let date = calendar.date(from: components) else { return nil }
        let check = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        guard check.year == year, check.month == month, check.day == day, check.hour == hour, check.minute == minute else { return nil }
        let weeks = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
        let weekday = calendar.component(.weekday, from: date)
        let name = weeks[(weekday - 1 + 7) % 7]
        return "\(year)年\(month)月\(day)日 \(name) \(String(format: "%02d", hour)):\(String(format: "%02d", minute))"
    }
}

@MainActor final class ActivityListModel: ObservableObject {
    @Published private(set) var items: [ActivitySummary] = []
    @Published private(set) var identity: ActivityListReadIdentity?
    @Published private(set) var page = 0
    @Published private(set) var hasMore = false
    @Published private(set) var isLoading = false
    @Published private(set) var failed = false
    private var generation: UInt64 = 0
    private var appliedQuery = ""
    func cancelPending() { generation &+= 1; isLoading = false }
    /// Navigation return is not a new search. Preserve accepted pages and any
    /// later-page retry; only an initial unfinished read or changed reader needs loading.
    func resume(reader: any ActivityReading, keyword: String) async {
        guard !Task.isCancelled else { return }
        let sameReader = identity == ActivityListReadIdentity(reader)
        if sameReader, page > 0 { return }
        await load(reader: reader, reset: true, keyword: sameReader ? appliedQuery : keyword)
    }
    /// Clearing the search field explicitly returns to the unfiltered first page.
    func canClearSearch(reader: any ActivityReading) -> Bool {
        identity == ActivityListReadIdentity(reader) && !appliedQuery.isEmpty
    }
    func clearSearchIfNeeded(reader: any ActivityReading) async {
        guard !Task.isCancelled, canClearSearch(reader: reader) else { return }
        await load(reader: reader, reset: true, keyword: "")
    }
    func load(reader: any ActivityReading, reset: Bool, keyword: String) async {
        let captured = ActivityListReadIdentity(reader)
        let replaced = identity != captured
        guard reset || replaced || !isLoading else { return }
        if replaced || reset {
            generation &+= 1; items = []; page = 0; hasMore = false; failed = false
            identity = captured; appliedQuery = keyword
        }
        guard reader.activityListIsConfigured else { isLoading = false; return }
        let operation = generation, next = page + 1
        isLoading = true; failed = false
        func current() -> Bool {
            !Task.isCancelled && generation == operation && identity == captured && ActivityListReadIdentity(reader) == captured
        }
        defer { if generation == operation && identity == captured { isLoading = false } }
        do {
            let result = try await reader.activities(page: next, keyword: appliedQuery)
            guard current() else { return }
            var existing = Set(items.map(\.id))
            items.append(contentsOf: result.filter { existing.insert($0.id).inserted })
            page = next; hasMore = result.count >= 10
        } catch is CancellationError { }
        catch { if current() { failed = true } }
    }
}

/// One formatter per locale: rows re-render on scroll and must not rebuild an ICU formatter each time.
private final class AmountLabelFormatterCache: @unchecked Sendable {
    private static let shared = AmountLabelFormatterCache()
    private let lock = NSLock()
    private var formatters: [String: NumberFormatter] = [:]
    static func formatter(for locale: Locale) -> NumberFormatter { shared.cached(for: locale) }
    private func cached(for locale: Locale) -> NumberFormatter {
        lock.lock(); defer { lock.unlock() }
        if let cached = formatters[locale.identifier] { return cached }
        let formatter = NumberFormatter()
        formatter.locale = locale; formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2; formatter.maximumFractionDigits = 2
        formatters[locale.identifier] = formatter
        return formatter
    }
}

struct AmountLabel: View {
    let amount: Decimal?
    @Environment(\.locale) private var locale
    private var formatted: String? {
        guard let amount else { return nil }
        return AmountLabelFormatterCache.formatter(for: locale).string(from:NSDecimalNumber(decimal:amount))
    }
    var captionKey: String? = nil
    var body: some View {
        if let formatted {
            RevolutAmountView(figure: formatted, label: quietLabel(includeCurrency: true))
        } else if let captionKey {
            RevolutAmountView(figure: appLocalized("activity.priceUnknown", locale: locale), label: localized(captionKey))
        } else { Text("activity.priceUnknown").foregroundStyle(.secondary) }
    }
    private func quietLabel(includeCurrency: Bool) -> String {
        var parts: [String] = []
        if let captionKey { parts.append(localized(captionKey)) }
        if includeCurrency { parts.append(appLocalized("activity.currencyUnconfirmed", locale: locale)) }
        return parts.joined(separator: "\n")
    }
    private func localized(_ key: String) -> String {
        appLocalized(String.LocalizationValue(stringLiteral: key), locale: locale)
    }
}
