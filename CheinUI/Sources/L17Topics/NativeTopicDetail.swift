import SwiftUI
import CheinDesign
import CheinRoute
import Charts

/// Host used when a recommended-theme card zooms into topic detail.
public struct NativeTopicDetailHost: View {
    let topicID: String
    @State private var session: L17Session

    public init(topicID: String) {
        self.topicID = topicID
        _session = State(initialValue: L17Session(pageState: "normal", params: ["id": topicID]))
    }

    public var body: some View {
        L17Host(session: $session) {
            NativeTopicDetail(session: $session)
        }
    }
}

/// 主题详情 — system navigation, segmented panes, Gauge and Chart, no hand-placed chrome.
struct NativeTopicDetail: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var tab = 0
    @State private var livePhase = "loading"
    @State private var favTick = 0
    @State private var ctaTick = 0
    @State private var topicID: String

    init(session: Binding<L17Session>) {
        _session = session
        _tab = State(initialValue: session.wrappedValue.pageState == "route" ? 2 : 0)
        let handed = L17Handoff.topicID
        L17Handoff.topicID = nil
        let raw = session.wrappedValue.params["id"] ?? session.wrappedValue.params["topic"] ?? handed ?? "t1"
        _topicID = State(initialValue: Int(raw) != nil ? "live-\(raw)" : raw)
    }

    private var liveMode: Bool {
        L17Live.isLive && L17Live.serverID(topicID) != nil && ["normal", "route"].contains(session.pageState)
    }

    private var topic: L17Topic { L17Data.topic(topicID) }

    private var state: String {
        if liveMode {
            guard livePhase == "normal" else { return livePhase }
            return L17LiveCache.topicStates[topicID] ?? session.pageState
        }
        if L17Live.isLive && ["normal", "route"].contains(session.pageState) { return "missing-param" }
        return topic.id == topicID ? session.pageState : "missing-param"
    }

    private var liveSignedOut: Bool {
        guard liveMode, livePhase == "normal", let provider = L17Live.provider else { return false }
        return !provider.l17SignedIn && state != "applied"
    }

    private var signedOut: Bool { state == "signed-out" || liveSignedOut }
    private var saved: Bool { session.favorited.contains(topic.id) }
    private var blocked: Bool { state == "sold-out" || state == "ended" }
    private var applied: Bool { state == "applied" }
    private var sells: Bool { !liveMode || topic.price == 0 }

    var body: some View {
        Group {
            switch state {
            case "loading":
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case "error":
                ContentUnavailableView {
                    Label(L17Copy("主题详情加载失败", "Couldn't load theme").text(lang), systemImage: "exclamationmark.triangle")
                } actions: {
                    Button(L17Copy("重试", "Retry").text(lang)) {
                        if liveMode { Task { await loadLive() } }
                        else { session.pageState = "normal" }
                    }
                    .buttonStyle(.borderedProminent)
                }
            case "missing-param":
                ContentUnavailableView(L17Copy("链接已失效", "Link has expired").text(lang), systemImage: "link")
            default:
                detail
            }
        }
        .background(.background)
        .navigationTitle(L17Copy("主题详情", "Theme details").text(lang))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar { toolbar }
        .toolbar(.visible, for: .navigationBar)
        .cheinContentOwnsSystemBar()
        .sensoryFeedback(.success, trigger: favTick)
        .sensoryFeedback(.impact(weight: .medium), trigger: ctaTick)
        .onAppear {
            session.cart.topicID = topicID
            L17LiveCache.chaptersKey = liveMode ? topicID : nil
        }
        .task { await loadLive() }
        .l17Chrome($session)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button(action: toggleFav) {
                Image(systemName: saved ? "bookmark.fill" : "bookmark")
            }
            .accessibilityLabel(Text(saved ? L17Copy("取消收藏", "Remove from saved").text(lang) : L17Copy("收藏", "Save").text(lang)))
        }
        ToolbarItem(placement: .topBarTrailing) {
            ShareLink(item: shareText) {
                Image(systemName: "square.and.arrow.up")
            }
            .accessibilityLabel(Text(L17Copy("分享", "Share").text(lang)))
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Button(L17Copy("生成海报", "Make a poster").text(lang)) { session.present(.share(shareText)) }
                Button(L17Copy("查看路线地图", "View the route map").text(lang)) { session.go(CheinLink.to("roam-map")) }
                Button(L17Copy("举报", "Report").text(lang), role: .destructive) {
                    session.present(.menu(reportMenu))
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .accessibilityLabel(Text(L17Copy("更多", "More").text(lang)))
        }
    }

    private var detail: some View {
        List {
            Section {
                Text(topic.title.text(lang))
                    .font(typeSize.isAccessibilitySize ? .largeTitle : .title2)
                    .fontWeight(.bold)
                    .fixedSize(horizontal: false, vertical: true)
                    .listRowBackground(Color.clear)
                    .accessibilityAddTraits(.isHeader)
            }
            Section {
                cover
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            Section {
                stats
            }
            if signedOut || blocked || applied {
                Section {
                    statusLabel
                }
            }
            Section {
                ctaBar
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
            }
            Section {
                Picker(L17Copy("内容", "Content").text(lang), selection: $tab) {
                    Text(L17Copy("详情", "Details").text(lang)).tag(0)
                    Text(L17Copy("剧情", "Story").text(lang)).tag(1)
                    Text(L17Copy("路线", "Route").text(lang)).tag(2)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
            }
            switch tab {
            case 1: storySection
            case 2: routeSection
            default: detailSection
            }
        }
        #if os(iOS)
        .listStyle(.insetGrouped)
        #endif
        .scrollContentBackground(.hidden)
        .background(.background)
    }

    private var cover: some View {
        L17TdArt(symbol: topic.symbol, picture: topic.cover)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 180)
            .clipped()
            .accessibilityHidden(true)
    }

    private var stats: some View {
        let items = [
            (String(format: "%.1f", topic.rating), L17Copy("评价", "Rating").text(lang)),
            ("\(topic.hours)", L17Copy("小时", "Hours").text(lang)),
            ("\(topic.nodes)", L17Copy("站", "Stops").text(lang)),
            ("\(topic.sold)", L17Copy("参加", "Joined").text(lang))
        ]
        return Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(items, id: \.1) { item in
                        stat(item.0, item.1, stacked: true)
                    }
                }
            } else {
                HStack(spacing: 0) {
                    ForEach(items, id: \.1) { item in
                        stat(item.0, item.1, stacked: false)
                    }
                }
            }
        }
    }

    private func stat(_ value: String, _ label: String, stacked: Bool) -> some View {
        Group {
            if stacked {
                LabeledContent(label) {
                    Text(value)
                        .font(.title2)
                        .fontWeight(.semibold)
                        .monospacedDigit()
                }
            } else {
                VStack(spacing: 2) {
                    Text(value)
                        .font(.title2)
                        .fontWeight(.semibold)
                        .monospacedDigit()
                    Text(label)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var statusLabel: some View {
        if signedOut {
            Button(L17Copy("登录", "Log in").text(lang)) { session.go(CheinLink.to("login")) }
        } else if state == "sold-out" {
            Label(L17Copy("已售罄", "Sold out").text(lang), systemImage: "ticket")
        } else if state == "ended" {
            Label(L17Copy("已截止", "Closed").text(lang), systemImage: "clock")
        } else if applied {
            Button(L17Copy("去票夹", "Go to wallet").text(lang)) { session.go(CheinLink.to("ticket-wallet")) }
        }
    }

    @ViewBuilder
    private var detailSection: some View {
        Section {
            Text(topic.subtitle.text(lang))
                .font(.body)
                .foregroundStyle(.secondary)
            LabeledContent(L17Copy("类型", "Type").text(lang), value: topic.type.text(lang))
            LabeledContent(L17Copy("城市", "City").text(lang), value: topic.city.text(lang))
            LabeledContent(L17Copy("作者", "Author").text(lang), value: topic.author.text(lang))
            if topic.price > 0 {
                LabeledContent(L17Copy("价格", "Price").text(lang), value: "¥\(topic.price)")
            }
        }
        Section(L17Copy("节点", "Stops").text(lang)) {
            if L17Data.chapters.isEmpty {
                Text(L17Copy("路线准备中", "Route coming soon").text(lang))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(L17Data.chapters) { chapter in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(chapter.title.text(lang))
                            .font(.headline)
                        Text(chapter.story.text(lang))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        Section {
            Button(L17Copy("我的门票", "My ticket").text(lang)) {
                session.go(CheinLink.to(liveMode && applied ? "ticket-wallet" : "topic-tickets"))
            }
            if !applied && !blocked {
                Button(L17Copy("查看场次", "View sessions").text(lang)) {
                    session.present(.sessionPick)
                }
            }
        }
    }

    @ViewBuilder
    private var storySection: some View {
        Section {
            if L17Data.chapters.isEmpty {
                Text(L17Copy("暂无剧情", "No story yet").text(lang))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(L17Data.chapters) { chapter in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(chapter.title.text(lang))
                            .font(.headline)
                        Text(chapter.story.text(lang))
                            .font(.body)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    @ViewBuilder
    private var routeSection: some View {
        let nodes = L17Data.chapters.flatMap(\.nodes)
        let done = applied && !liveMode ? min(2, nodes.count) : 0
        let total = max(nodes.count, 1)
        Section {
            Gauge(value: Double(done), in: 0...Double(total)) {
                Text(L17Copy("进度", "Progress").text(lang))
            } currentValueLabel: {
                Text("\(done)/\(nodes.count)")
                    .font(.headline)
                    .monospacedDigit()
            }
            .gaugeStyle(.accessoryLinearCapacity)
            if nodes.count > 1 {
                Chart(Array(nodes.enumerated()), id: \.element.id) { index, node in
                    BarMark(
                        x: .value(L17Copy("站", "Stop").text(lang), index + 1),
                        y: .value(L17Copy("分钟", "Minutes").text(lang), node.minutes)
                    )
                }
                .frame(minHeight: 140)
                .chartXAxisLabel(L17Copy("站", "Stop").text(lang))
                .accessibilityLabel(Text(L17Copy("各站时长", "Minutes per stop").text(lang)))
            }
        }
        Section(L17Copy("路线", "Route").text(lang)) {
            if nodes.isEmpty {
                Text(L17Copy("路线准备中", "Route coming soon").text(lang))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(nodes.enumerated()), id: \.element.id) { index, node in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text("\(index + 1)")
                            .font(.headline)
                            .monospacedDigit()
                        VStack(alignment: .leading, spacing: 2) {
                            Text(node.name.text(lang))
                                .font(.body)
                            Text(node.address.text(lang))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Text(node.game.text(lang))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private var ctaBar: some View {
        Button(action: ctaAction) {
            Text(ctaTitle.text(lang))
                .font(.headline)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(blocked || state == "offline")
        .padding(.horizontal, 4)
    }

    private var ctaTitle: CheinCopy {
        switch state {
        case "applied": return L17Copy("去票夹", "Go to wallet")
        case "sold-out": return L17Copy("已售罄", "Sold out")
        case "ended": return L17Copy("已截止", "Closed")
        default:
            if topic.price == 0 { return L17Copy("立即报名", "Sign up now") }
            if liveMode { return L17Copy("查看场次", "See sessions") }
            return L17Copy("¥\(topic.price) 立即购买", "¥\(topic.price) Buy now")
        }
    }

    private func ctaAction() {
        ctaTick += 1
        switch state {
        case "applied": session.go(CheinLink.to("ticket-wallet"))
        case "sold-out", "ended": break
        case "signed-out": session.go(CheinLink.to("login"))
        case "offline": session.report(L17Copy("网络未连接", "No connection"))
        default:
            if signedOut { session.go(CheinLink.to("login")); return }
            if sells { session.present(topic.price == 0 ? .sessionPick : .buy) }
            else { session.present(.sessionPick) }
        }
    }

    private func toggleFav() {
        if signedOut {
            session.go(CheinLink.to("login"))
            return
        }
        if saved { session.favorited.remove(topic.id) }
        else { session.favorited.insert(topic.id) }
        favTick += 1
    }

    private var shareText: String {
        let brand = lang == .en ? "Chein" : "城瘾"
        return "\(brand) · \(topic.title.text(lang))"
    }

    private var reportMenu: L17Menu {
        L17Menu(id: "tdt-reasons", title: L17Copy("选择举报原因", "Choose a report reason"), items: [
            L17MenuItem(id: "tdt-report-false", title: L17Copy("内容不实或夸大", "Misleading or exaggerated")),
            L17MenuItem(id: "tdt-report-illegal", title: L17Copy("涉及违法违规", "Illegal")),
            L17MenuItem(id: "tdt-report-other", title: L17Copy("其他", "Something else"))
        ])
    }

    private func loadLive() async {
        guard liveMode, let id = L17Live.serverID(topicID), let provider = L17Live.provider else {
            livePhase = "normal"
            return
        }
        if L17LiveCache.topics[topicID] == nil || L17LiveCache.chapters[topicID] == nil { livePhase = "loading" }
        switch await provider.l17Topic(id: id) {
        case .loaded(let value):
            L17Live.remember(value)
            L17LiveCache.chaptersKey = topicID
            livePhase = "normal"
        case .empty:
            livePhase = "missing-param"
        case .failed:
            livePhase = L17LiveCache.topics[topicID] == nil ? "error" : "normal"
        case .loading:
            break
        }
    }
}
