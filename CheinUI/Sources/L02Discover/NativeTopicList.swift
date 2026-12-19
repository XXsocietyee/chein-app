import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute
import TipKit
import L17Topics

/// First-use tip: long-press a theme card to preview it.
struct TopicPreviewTip: Tip {
    var title: Text { Text(Self.zh ? "预览主题" : "Preview a theme") }
    var message: Text? { Text(Self.zh ? "长按卡片可预览。" : "Touch and hold a card to preview it.") }

    static var zh: Bool {
        (UserDefaults.standard.string(forKey: "preferences.language") ?? "zh-Hans").hasPrefix("zh")
    }
}

/// Shared theme row used by the recommended list and the home recommended page.
struct NativeTopicCard: View {
    let topic: L02Topic
    let lang: CheinLang
    let zoom: Namespace.ID
    var onOpen: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: onOpen) {
            Group {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 8) {
                        cover
                            .frame(maxWidth: .infinity)
                            .frame(height: 140)
                        labels
                    }
                } else {
                    HStack(alignment: .center, spacing: 12) {
                        cover
                            .frame(width: 72, height: 72)
                        labels
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("topic.card")
        .accessibilityLabel(Text("\(topic.title.text(lang)), \(topic.sub.text(lang)), \(topic.priceText(lang))"))
        .nativeZoomSource(id: topic.id, in: zoom)
        .contextMenu {
            Button(action: onOpen) {
                Label(CheinCopy(zh: "打开", en: "Open").text(lang), systemImage: "arrow.up.right")
            }
        } preview: {
            NativeTopicPreview(topic: topic, lang: lang)
        }
    }

    private var cover: some View {
        L02LivePicture(url: topic.cover, fallback: L02Pic.topic(topic.id))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var labels: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(topic.title.text(lang))
                .font(.headline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
            Text(topic.sub.text(lang))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text([topic.tag.text(lang), topic.place.text(lang), topic.priceText(lang)].filter { !$0.isEmpty && $0 != "—" }.joined(separator: " · "))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct NativeTopicPreview: View {
    let topic: L02Topic
    let lang: CheinLang

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            L02LivePicture(url: topic.cover, fallback: L02Pic.topic(topic.id))
                .frame(width: 280, height: 160)
                .clipped()
            Text(topic.title.text(lang))
                .font(.title2)
            Text(topic.sub.text(lang))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(topic.priceText(lang))
                .font(.headline)
        }
        .padding()
        .frame(width: 300)
    }
}

/// iOS 17 `popoverTip` takes a non-optional tip; the optional overload is iOS 26.
private struct TopicPreviewTipAnchor: ViewModifier {
    let active: Bool

    func body(content: Content) -> some View {
        if active {
            content.popoverTip(TopicPreviewTip())
        } else {
            content
        }
    }
}

extension View {
    @ViewBuilder
    func nativeZoomSource(id: String, in namespace: Namespace.ID) -> some View {
        #if os(iOS)
        if #available(iOS 18.0, *) {
            matchedTransitionSource(id: id, in: namespace)
        } else {
            self
        }
        #else
        self
        #endif
    }

    @ViewBuilder
    func nativeZoomDestination(id: String, in namespace: Namespace.ID) -> some View {
        #if os(iOS)
        if #available(iOS 18.0, *) {
            self.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            self
        }
        #else
        self
        #endif
    }
}

/// 推荐主题 — system list, large title, zoom into topic detail.
struct L02TopicList: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var chip = 0
    @State private var citySheet = false
    @State private var liveState: String?
    @State private var liveTopics: [L02Topic]?
    @State private var liveNext = 1
    @State private var liveMore = false
    @State private var liveBusy = false
    @State private var liveChips: [String] = []
    @State private var openedID: String?
    @State private var openTick = 0
    @State private var chipTick = 0
    @State private var routePath: [String] = []
    @State private var leaveArmed = false
    @Namespace private var zoom

    private var canLeave: Bool { session.stack.count > 1 || CheinRoute.hasExit }

    private var current: String { liveState ?? state }
    private var source: [L02Topic] { liveTopics ?? L02Topics.all }

    private var chipList: [CheinCopy] {
        if !liveChips.isEmpty { return [chips[0]] + liveChips.map { L02Live.copy($0) } }
        guard let liveTopics else { return L02Live.data == nil ? chips : [chips[0]] }
        var seen: [String] = []
        for topic in liveTopics where !topic.tag.zh.isEmpty && !seen.contains(topic.tag.zh) {
            seen.append(topic.tag.zh)
        }
        return [chips[0]] + seen.prefix(4).map { L02Live.copy($0) }
    }

    private let chips: [CheinCopy] = [
        .init(zh: "全部", en: "All"),
        .init(zh: "自由探索", en: "Free Explore"),
        .init(zh: "城市剧情", en: "City story"),
        .init(zh: "玩法", en: "Games")
    ]

    private var shown: [L02Topic] {
        let list = chipList
        let tag = list[min(chip, list.count - 1)].zh
        if chip == 0 || tag == "全部" { return source }
        return source.filter { $0.tag.zh == tag || $0.meta.zh.components(separatedBy: " · ").contains(tag) }
    }

    private var showsList: Bool {
        current == "normal" || current == "refreshing" || current == "offline"
    }

    var body: some View {
        Group {
            if canLeave {
                NavigationStack(path: $routePath) {
                    Color.clear
                        .background(.background)
                        .navigationDestination(for: String.self) { _ in listChrome }
                }
                .onAppear(perform: armSystemBack)
                .onChange(of: routePath) { _, next in
                    if leaveArmed, next.isEmpty { session.pop() }
                }
                .background { Color.clear.preference(key: CheinInnerNavigation.self, value: true) }
            } else {
                NavigationStack { listChrome }
            }
        }
        .refreshable { await refreshLive() }
        .sensoryFeedback(.selection, trigger: chipTick)
        .sensoryFeedback(.impact(weight: .light), trigger: openTick)
        .task {
            try? Tips.configure()
            await loadLive(reset: true)
        }
        .task { await loadChips() }
        .overlay {
            if citySheet {
                L02MCCitySheet(onClose: { citySheet = false })
            }
        }
    }

    private var listChrome: some View {
        content
            .navigationTitle(CheinCopy(zh: "推荐主题", en: "Featured themes").text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { toolbar }
            .navigationDestination(item: $openedID) { id in
                NativeTopicDetailHost(topicID: id)
                    .nativeZoomDestination(id: id, in: zoom)
            }
    }

    private func armSystemBack() {
        guard !leaveArmed else { return }
        leaveArmed = true
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { routePath = ["list"] }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                session.open(CheinLink.to("search"))
            } label: {
                Image(systemName: "magnifyingglass")
            }
            .accessibilityLabel(Text(L02Copy.search.text(lang)))
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                session.open(CheinLink.to("search-map"))
            } label: {
                Image(systemName: "map")
            }
            .accessibilityLabel(Text(CheinCopy(zh: "地图", en: "Map").text(lang)))
        }
    }

    @ViewBuilder
    private var content: some View {
        if current == "loading" {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if current == "error" {
            ContentUnavailableView {
                Label(CheinCopy(zh: "推荐主题加载失败", en: "Couldn't load themes").text(lang), systemImage: "exclamationmark.triangle")
            } actions: {
                Button(CheinCopy(zh: "重试", en: "Retry").text(lang)) {
                    if L02Live.data != nil {
                        Task { await loadLive(reset: true) }
                    } else {
                        session.replaceState("normal")
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        } else if current == "empty" {
            ContentUnavailableView {
                Label(CheinCopy(zh: "暂时没有主题", en: "No themes right now").text(lang), systemImage: "map")
            } actions: {
                Button(L02Copy.switchCity.text(lang)) { citySheet = true }
            }
        } else if showsList {
            listBody
        }
    }

    private var listBody: some View {
        List {
            if chipList.count > 1 {
                Section {
                    if chipList.count <= 5 {
                        Picker(CheinCopy(zh: "分类", en: "Category").text(lang), selection: chipBinding) {
                            ForEach(Array(chipList.enumerated()), id: \.offset) { index, item in
                                Text(item.text(lang)).tag(index)
                            }
                        }
                        .pickerStyle(.segmented)
                        .listRowBackground(Color.clear)
                    } else {
                        Picker(CheinCopy(zh: "分类", en: "Category").text(lang), selection: chipBinding) {
                            ForEach(Array(chipList.enumerated()), id: \.offset) { index, item in
                                Text(item.text(lang)).tag(index)
                            }
                        }
                    }
                }
            }
            if current == "offline" {
                Section {
                    Label(CheinCopy(zh: "离线", en: "Offline").text(lang), systemImage: "wifi.slash")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            if typeSize.isAccessibilitySize {
                Section {
                    Text(CheinCopy(zh: "推荐主题", en: "Featured themes").text(lang))
                        .font(.largeTitle)
                        .fontWeight(.bold)
                        .fixedSize(horizontal: false, vertical: true)
                        .listRowBackground(Color.clear)
                }
            }
            Section {
                ForEach(shown) { topic in
                        NativeTopicCard(topic: topic, lang: lang, zoom: zoom) {
                            openTick += 1
                            openedID = topic.id
                        }
                        .modifier(TopicPreviewTipAnchor(active: topic.id == shown.first?.id))
                    }
                if liveMore {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .onAppear { Task { await loadLive(reset: false) } }
                }
            }
        }
        #if os(iOS)
        .listStyle(.insetGrouped)
        #endif
        .scrollContentBackground(.hidden)
        .background(.background)
    }

    private var chipBinding: Binding<Int> {
        Binding(
            get: { chip },
            set: { next in
                guard next != chip else { return }
                chip = next
                chipTick += 1
            }
        )
    }

    private func loadLive(reset: Bool) async {
        guard let data = L02Live.data, !liveBusy else { return }
        liveBusy = true
        defer { liveBusy = false }
        if reset && liveTopics == nil { liveState = "loading" }
        let page = reset ? 1 : liveNext
        let result = await data.l02FeedPage(kind: .topic, page: page)
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let value):
            let rows = value.cards.map { L02Live.topic($0) }
            if reset {
                liveTopics = rows
            } else {
                let seen = Set((liveTopics ?? []).map(\.id))
                liveTopics = (liveTopics ?? []) + rows.filter { !seen.contains($0.id) }
            }
            liveNext = value.page + 1
            liveMore = value.hasMore
            liveState = (liveTopics ?? []).isEmpty ? "empty" : "normal"
        case .empty:
            if reset { liveTopics = []; liveState = "empty" }
            liveMore = false
        case .failed:
            if reset, let rows = liveTopics, !rows.isEmpty {
                liveState = "offline"
            } else if reset || liveTopics == nil {
                liveState = "error"
            }
            liveMore = false
        case .loading:
            liveState = "loading"
        }
    }

    private func loadChips() async {
        guard let data = L02Live.data else { return }
        guard case .loaded(let entry) = await data.l02SearchEntry(), !Task.isCancelled else { return }
        liveChips = entry.categories.map { $0.name.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    private func refreshLive() async {
        guard L02Live.data != nil else { return }
        if current == "normal" || current == "offline" { liveState = "refreshing" }
        await loadLive(reset: true)
        if liveState == "refreshing" { liveState = "normal" }
    }
}

/// Home recommended-topics screen: the page opened from 推荐主题 on Home.
struct NativeHomeRecommendedPage: View {
    let state: String
    let topics: [L02Topic]
    let nearby: [L02Topic]
    let loading: Bool
    let failed: Bool
    let empty: Bool
    var onRetry: () -> Void
    var onSwitchCity: () -> Void
    var onSeeAll: () -> Void
    var onRefresh: () async -> Void

    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.l02MerchantAccess) private var merchantAccess
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var openedID: String?
    @State private var openTick = 0
    @State private var routePath: [String] = []
    @State private var leaveArmed = false
    @Namespace private var zoom

    private var canLeave: Bool { session.stack.count > 1 || CheinRoute.hasExit }

    var body: some View {
        Group {
            if canLeave {
                NavigationStack(path: $routePath) {
                    Color.clear
                        .background(.background)
                        .navigationDestination(for: String.self) { _ in listChrome }
                }
                .onAppear(perform: armSystemBack)
                .onChange(of: routePath) { _, next in
                    if leaveArmed, next.isEmpty { session.pop() }
                }
                .background { Color.clear.preference(key: CheinInnerNavigation.self, value: true) }
            } else {
                NavigationStack { listChrome }
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: openTick)
        .task { try? Tips.configure() }
    }

    private var listChrome: some View {
        content
            .navigationTitle(CheinCopy(zh: "推荐主题", en: "Featured themes").text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { toolbar }
            .navigationDestination(item: $openedID) { id in
                NativeTopicDetailHost(topicID: id)
                    .nativeZoomDestination(id: id, in: zoom)
            }
    }

    private func armSystemBack() {
        guard !leaveArmed else { return }
        leaveArmed = true
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { routePath = ["list"] }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                session.open(CheinLink.to("scan-entry"))
            } label: {
                Image(systemName: "qrcode")
            }
            .accessibilityLabel(Text(CheinCopy(zh: "扫一扫", en: "Scan").text(lang)))
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                session.open(CheinLink.to("search"))
            } label: {
                Image(systemName: "magnifyingglass")
            }
            .accessibilityLabel(Text(L02Copy.search.text(lang)))
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                session.open(CheinLink.to("notifications"))
            } label: {
                Image(systemName: "bell")
            }
            .accessibilityLabel(Text(CheinCopy(zh: "通知", en: "Notifications").text(lang)))
            .badge(session.unread)
        }
    }

    @ViewBuilder
    private var content: some View {
        if loading {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if failed {
            ContentUnavailableView {
                Label(CheinCopy(zh: "推荐主题加载失败", en: "Couldn't load themes").text(lang), systemImage: "exclamationmark.triangle")
            } actions: {
                Button(L02Copy.retry.text(lang), action: onRetry)
                    .buttonStyle(.borderedProminent)
            }
        } else if empty {
            ContentUnavailableView {
                Label(CheinCopy(zh: "暂时没有主题", en: "No themes right now").text(lang), systemImage: "map")
            } actions: {
                Button(L02Copy.switchCity.text(lang), action: onSwitchCity)
            }
        } else {
            List {
                if typeSize.isAccessibilitySize {
                    Section {
                        Text(CheinCopy(zh: "推荐主题", en: "Featured themes").text(lang))
                            .font(.largeTitle)
                            .fontWeight(.bold)
                            .fixedSize(horizontal: false, vertical: true)
                            .listRowBackground(Color.clear)
                    }
                }
                Section {
                    ForEach(topics) { topic in
                        NativeTopicCard(topic: topic, lang: lang, zoom: zoom) {
                            openTick += 1
                            openedID = topic.id
                        }
                        .modifier(TopicPreviewTipAnchor(active: topic.id == topics.first?.id))
                    }
                } header: {
                    HStack {
                        Text(CheinCopy(zh: "主题", en: "Themes").text(lang))
                        Spacer()
                        Button(L02Copy.all.text(lang), action: onSeeAll)
                            .font(.subheadline)
                    }
                }
                if !nearby.isEmpty {
                    Section(CheinCopy(zh: "附近", en: "Nearby").text(lang)) {
                        ForEach(nearby) { topic in
                            NativeTopicCard(topic: topic, lang: lang, zoom: zoom) {
                                openTick += 1
                                openedID = topic.id
                            }
                        }
                    }
                }
                Section(CheinCopy(zh: "探索", en: "Explore").text(lang)) {
                    Button(CheinCopy(zh: "附近活动", en: "Nearby events").text(lang)) {
                        session.open(CheinLink.to("activity-list"))
                    }
                    Button(CheinCopy(zh: "成为俱乐部", en: "Start a club").text(lang)) {
                        if let rootTab { rootTab("clubs", nil, nil) }
                        else { session.open(CheinLink.to("clubs")) }
                    }
                    if merchantAccess == .preview {
                        Button(CheinCopy(zh: "成为商家", en: "Partner with Chein").text(lang)) {
                            session.open(CheinLink.to("merchant-intro"))
                        }
                    }
                    Button(CheinCopy(zh: "发布城市主题", en: "Publish a city theme").text(lang)) {
                        if let rootTab { rootTab("template", nil, nil) }
                        else { session.open(CheinLink.to("template")) }
                    }
                    Button(CheinCopy(zh: "圣诞颂歌", en: "Christmas Carol").text(lang)) {
                        session.open(CheinLink.to("xmas-intro"))
                    }
                }
            }
            #if os(iOS)
            .listStyle(.insetGrouped)
            #endif
            .scrollContentBackground(.hidden)
            .background(.background)
            .refreshable { await onRefresh() }
        }
    }
}
