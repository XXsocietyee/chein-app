import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

// u3 · 12-22 chat-photos (照片) — phone 1 of handoff/u3b/chat-photos.html. Pushed from channel-info's 照片 row with
// context `conversation` (or `channel`), optional `msg` (open the viewer on that message's picture) and `chat`
// ("im" for a direct chat, otherwise the group chat). States: normal, one, viewer, saving, saved, save-denied, empty,
// loading, error, offline, local (no total: built from loaded messages).

// MARK: - Store

@MainActor
final class U3ChatPhotosStore: ObservableObject {
    enum Phase: Equatable {
        case loading, loaded, empty, failed, unavailable
    }

    @Published private(set) var phase: Phase
    @Published private(set) var pager: U3ChatPhotosPager
    @Published private(set) var loadingMore = false
    @Published private(set) var moreFailed = false
    @Published private(set) var offline: Bool

    private let source: (any U3ChatPhotosSource)?
    /// Previews of the loading state stay on the grey tiles.
    private let frozen: Bool

    init(source: (any U3ChatPhotosSource)?, blocked: Set<String>, phase: Phase = .loading, offline: Bool = false, frozen: Bool = false) {
        self.source = source
        self.pager = U3ChatPhotosPager(blocked: blocked)
        self.phase = source == nil ? .unavailable : phase
        self.offline = offline
        self.frozen = frozen
    }

    var items: [U3ChatPhotosItem] { pager.items }

    func start() async {
        guard !frozen, phase == .loading, !pager.started, let source else { return }
        await load(source, first: true)
    }

    func retry() async {
        guard let source else { return }
        phase = .loading
        offline = false
        pager = U3ChatPhotosPager(blocked: pager.blocked)
        await load(source, first: true)
    }

    func loadMoreIfNeeded(at id: String) {
        guard pager.shouldPrefetch(at: id) else { return }
        Task { await loadMore() }
    }

    func loadMore() async {
        guard pager.canLoadMore, !loadingMore, !offline, let source else { return }
        await load(source, first: false)
    }

    func remove(_ id: String) {
        pager.remove(id: id)
        if pager.items.isEmpty && !pager.canLoadMore { phase = .empty }
    }

    private func load(_ source: any U3ChatPhotosSource, first: Bool) async {
        if !first {
            loadingMore = true
            moreFailed = false
        }
        defer { loadingMore = false }
        do {
            var page = try await source.page(before: first ? nil : pager.cursor, limit: U3ChatPhotosPager.pageSize)
            pager.apply(page)
            // A page can hold only hidden pictures (under review, removed, blocked): read on until one shows.
            var extra = 0
            while first && pager.items.isEmpty && pager.canLoadMore && extra < 3 {
                page = try await source.page(before: pager.cursor, limit: U3ChatPhotosPager.pageSize)
                pager.apply(page)
                extra += 1
            }
            if first { phase = pager.items.isEmpty ? .empty : .loaded }
        } catch {
            let lost = Self.isOffline(error)
            if first && pager.items.isEmpty {
                phase = .failed
            } else {
                moreFailed = true
                if lost { offline = true }
            }
        }
    }

    static func isOffline(_ error: Error) -> Bool {
        guard let code = (error as? URLError)?.code else { return false }
        return [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed].contains(code)
    }

    /// The page's data: the app's provider, or (DEBUG, no live session) the drawing's samples per review state.
    static func make(state: String, conversationID: String) -> U3ChatPhotosStore {
        if let data = CheinData.resolve((any U3ChatPhotosData).self) {
            return U3ChatPhotosStore(source: data.photosSource(conversationID: conversationID), blocked: data.blockedSenderIDs())
        }
        #if DEBUG
        if CheinData.samplesAllowed {
            let blocked = U3ChatPhotosSamples.blocked
            switch state {
            case "empty":
                return U3ChatPhotosStore(source: U3ChatPhotosMediaSource { _, _ in U3ChatPhotosPage(items: [], nextCursor: nil, total: 0) }, blocked: blocked)
            case "one":
                return U3ChatPhotosStore(source: U3ChatPhotosSamples.mediaSource(only: 1), blocked: blocked)
            case "local":
                return U3ChatPhotosStore(source: U3ChatPhotosSamples.messagesSource(), blocked: blocked)
            case "loading":
                return U3ChatPhotosStore(source: U3ChatPhotosSamples.mediaSource(), blocked: blocked, frozen: true)
            case "error":
                // 重试 loads the samples.
                return U3ChatPhotosStore(source: U3ChatPhotosSamples.mediaSource(), blocked: blocked, phase: .failed)
            case "offline":
                // The first page is already on the phone; nothing older loads until the network is back.
                return U3ChatPhotosStore(source: U3ChatPhotosSamples.mediaSource(), blocked: blocked, offline: true)
            default:
                return U3ChatPhotosStore(source: U3ChatPhotosSamples.mediaSource(), blocked: blocked)
            }
        }
        #endif
        // Release without a provider: the feature is hidden at its entry; a stray link shows the unavailable state.
        return U3ChatPhotosStore(source: nil, blocked: [])
    }
}

/// Whether channel-info may show its 照片 entry: a live provider is registered (or DEBUG samples are allowed).
public enum U3ChatPhotosAvailability {
    @MainActor public static var isAvailable: Bool {
        CheinData.resolve((any U3ChatPhotosData).self) != nil || CheinData.samplesAllowed
    }
}

/// The picture the viewer opens on, and the save state a review state starts in.
struct U3ChatPhotosOpen: Identifiable, Equatable {
    enum Preset: Equatable { case none, saving, saved, denied }
    let id: String
    var preset: Preset = .none
}

// MARK: - Page

@MainActor
struct U3ChatPhotosView: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let route: L06Route

    @StateObject private var store: U3ChatPhotosStore
    @State private var viewing: U3ChatPhotosOpen?
    @State private var openedFromRoute = false
    @Namespace private var zoom

    init(route: L06Route) {
        self.route = route
        _store = StateObject(wrappedValue: U3ChatPhotosStore.make(state: route.state, conversationID: Self.conversationID(route)))
    }

    static func conversationID(_ route: L06Route) -> String {
        route.params["conversation"] ?? route.params["channel"] ?? route.params["id"] ?? "c1"
    }

    private var conversationID: String { Self.conversationID(route) }

    var body: some View {
        L06Page(title: CheinCopy(zh: "照片", en: "Photos")) {
            content
        }
        .modifier(U3ChatPhotosSubtitle(text: countText))
        .task {
            await store.start()
            openFromRoute()
        }
        .cheinCover(item: $viewing) { open in
            U3ChatPhotosViewer(
                store: store,
                open: open,
                zoom: reduceMotion ? nil : zoom,
                actions: U3ChatPhotosViewerActions(
                    send: { item in leaveViewer { send(item) } },
                    showInChat: { item in leaveViewer { showInChat(item) } },
                    report: { _ in leaveViewer { session.report(CheinCopy(zh: "照片", en: "photo")) } },
                    recall: { item in
                        store.remove(item.id)
                        session.toast("已撤回", "Unsent", haptic: .success)
                    }
                )
            )
            .environment(\.cheinLang, lang)
        }
    }

    /// 照片 + number. No number while loading, when empty, or when the list is built from loaded messages.
    private var countText: String? {
        guard store.phase == .loaded, let total = store.pager.total, total > 0 else { return nil }
        return "\(total)"
    }

    // MARK: States

    @ViewBuilder
    private var content: some View {
        switch store.phase {
        case .loading:
            U3ChatPhotosSkeleton()
        case .failed:
            ContentUnavailableView {
                Label(session.text(CheinCopy(zh: "照片没加载出来", en: "Photos didn't load")), systemImage: "exclamationmark.triangle")
            } actions: {
                Button(session.text(CheinCopy(zh: "重试", en: "Try again"))) {
                    Task { await store.retry() }
                }
                .buttonStyle(CheinButtonStyle(.primary))
            }
        case .empty:
            ContentUnavailableView(session.text(CheinCopy(zh: "还没有照片", en: "No photos yet")), systemImage: "photo.on.rectangle")
        case .unavailable:
            ContentUnavailableView(session.text(CheinCopy(zh: "照片暂时看不了", en: "Photos aren't available")), systemImage: "photo")
        case .loaded:
            grid
        }
    }

    private var grid: some View {
        let days = U3ChatPhotosGrouping.days(store.items, calendar: .current)
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if store.offline {
                    Label(session.text(CheinCopy(zh: "没有网络连接", en: "No internet connection")), systemImage: "wifi.slash")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.horizontal, U3ChatPhotosMetrics.inset)
                        .padding(.top, CheinRadius.xs)
                }
                ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                    dayHeader(day)
                    U3ChatPhotosMosaicLayout(side: U3ChatPhotosSide(dayIndex: index)) {
                        ForEach(day.items) { item in
                            tile(item)
                        }
                    }
                }
                footer
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private func dayHeader(_ day: U3ChatPhotosDay) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CheinRadius.xs))
        return layout {
            Text(U3ChatPhotosFormat.day(day.date, lang: lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Text(U3ChatPhotosFormat.daySummary(day, counted: store.pager.total != nil, lang: lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .padding(.horizontal, U3ChatPhotosMetrics.inset)
        .padding(.top, U3ChatPhotosMetrics.dayTop)
        .padding(.bottom, CheinRadius.xs)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func tile(_ item: U3ChatPhotosItem) -> some View {
        Button {
            viewing = U3ChatPhotosOpen(id: item.id)
        } label: {
            U3ChatPhotosThumb(picture: item.picture)
        }
        .buttonStyle(.plain)
        .modifier(U3ChatPhotosZoomSource(id: item.id, namespace: reduceMotion ? nil : zoom))
        .accessibilityLabel(U3ChatPhotosFormat.photoLabel(item, lang: lang))
        .contextMenu {
            if U3ChatPhotosCapability.sendToChat {
                Button { send(item) } label: {
                    Label(session.text(CheinCopy(zh: "发给朋友", en: "Send to a friend")), systemImage: "paperplane")
                }
            }
            Button { showInChat(item) } label: {
                Label(session.text(CheinCopy(zh: "在聊天里看", en: "Show in chat")), systemImage: "bubble.left")
            }
        }
        .onAppear { store.loadMoreIfNeeded(at: item.id) }
    }

    @ViewBuilder
    private var footer: some View {
        if store.loadingMore {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, CheinSpace.side)
                .accessibilityLabel(session.text(CheinCopy(zh: "正在加载", en: "Loading")))
        } else if store.moreFailed && !store.offline {
            Button {
                Task { await store.loadMore() }
            } label: {
                Text(session.text(CheinCopy(zh: "更早的照片没加载出来 · 重试", en: "Older photos didn't load · Try again")))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
            .buttonStyle(.cheinRow)
        }
    }

    // MARK: Actions

    /// `msg` in the route, or a review state that opens straight into the viewer.
    private func openFromRoute() {
        guard !openedFromRoute, store.phase == .loaded, let first = store.items.first else { return }
        openedFromRoute = true
        if let message = route.params["msg"], let hit = store.items.first(where: { $0.messageID == message }) {
            viewing = U3ChatPhotosOpen(id: hit.id)
            return
        }
        switch route.state {
        case "viewer": viewing = U3ChatPhotosOpen(id: first.id)
        case "saving": viewing = U3ChatPhotosOpen(id: first.id, preset: .saving)
        case "saved": viewing = U3ChatPhotosOpen(id: first.id, preset: .saved)
        case "save-denied": viewing = U3ChatPhotosOpen(id: first.id, preset: .denied)
        default: break
        }
    }

    /// Close the viewer first (it is a full-screen cover), then act on the page underneath.
    private func leaveViewer(_ then: @escaping @MainActor () -> Void) {
        viewing = nil
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            then()
        }
    }

    /// 发给朋友: send-to-chat sends the picture again (not a link).
    private func send(_ item: U3ChatPhotosItem) {
        session.go("send-to-chat", context: ["photo": item.id, "message": item.messageID, "conversation": conversationID, "kind": "photo"])
    }

    /// 在聊天里看: back to the chat underneath if there is one (it jumps to the message), else open the chat there.
    private func showInChat(_ item: U3ChatPhotosItem) {
        let chatPage = route.params["chat"] == "im" ? "im-chat" : "channel-chat"
        if let index = session.stack.lastIndex(where: { $0.pageID == chatPage }) {
            session.context["jump"] = item.messageID
            session.stack = Array(session.stack.prefix(index + 1))
        } else {
            session.go(chatPage, context: ["channel": conversationID, "conversation": conversationID, "jump": item.messageID])
        }
    }
}

// MARK: - Pieces

enum U3ChatPhotosMetrics {
    /// The drawing's 14 pt side inset for the day headers.
    static let inset: CGFloat = 14
    static let dayTop: CGFloat = 18
}

/// A picture that fills its frame: a bundled picture (samples) or the server's thumbnail / full picture.
struct U3ChatPhotosThumb: View {
    let picture: U3ChatPhotosPicture
    var full = false
    var mode: ContentMode = .fill

    var body: some View {
        switch picture {
        case .asset(let path):
            CheinPicture(path, mode: mode)
        case .remote(let url, let thumbnail):
            AsyncImage(url: full ? url : (thumbnail ?? url)) { phase in
                if let image = phase.image {
                    Color.clear
                        .overlay { image.resizable().aspectRatio(contentMode: mode) }
                        .clipped()
                } else {
                    CheinColor.surface
                }
            }
            .accessibilityHidden(true)
        }
    }
}

/// Places a day's tiles as the drawing does (`U3ChatPhotosMosaic`). A Layout, not geometry reading (R6).
struct U3ChatPhotosMosaicLayout: Layout {
    let side: U3ChatPhotosSide

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        return CGSize(width: width, height: U3ChatPhotosMosaic.height(width: width, count: subviews.count))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = U3ChatPhotosMosaic.frames(width: bounds.width, count: subviews.count, side: side)
        for (index, subview) in subviews.enumerated() where index < frames.count {
            let frame = frames[index]
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), anchor: .topLeading,
                          proposal: ProposedViewSize(width: frame.width, height: frame.height))
        }
    }
}

/// Loading: grey tiles in the same mosaic, still (no shimmer loop).
struct U3ChatPhotosSkeleton: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(0..<2, id: \.self) { block in
                    Text(verbatim: "12月19日 周六")
                        .font(.chein(.title3, weight: .bold))
                        .redacted(reason: .placeholder)
                        .padding(.horizontal, U3ChatPhotosMetrics.inset)
                        .padding(.top, U3ChatPhotosMetrics.dayTop)
                        .padding(.bottom, CheinRadius.xs)
                    U3ChatPhotosMosaicLayout(side: U3ChatPhotosSide(dayIndex: block)) {
                        ForEach(0..<6, id: \.self) { _ in
                            Rectangle().fill(CheinColor.surface)
                        }
                    }
                }
            }
        }
        .scrollDisabled(true)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载照片", en: "Loading photos").text(lang)))
    }
}

/// 照片 + number as the navigation subtitle (iOS 26); the title alone before that.
struct U3ChatPhotosSubtitle: ViewModifier {
    let text: String?

    func body(content: Content) -> some View {
        #if os(iOS)
        if let text {
            if #available(iOS 26.0, *) {
                content.navigationSubtitle(text)
            } else {
                content
            }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

/// Tile side of the zoom transition (`matchedTransitionSource`, iOS 18). Nil namespace = Reduce Motion: no zoom.
struct U3ChatPhotosZoomSource: ViewModifier {
    let id: String
    let namespace: Namespace.ID?

    func body(content: Content) -> some View {
        #if os(iOS)
        if let namespace {
            if #available(iOS 18.0, *) {
                content.matchedTransitionSource(id: id, in: namespace)
            } else {
                content
            }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

/// Viewer side of the zoom transition: grows from the tapped tile, shrinks back into the current picture's tile.
struct U3ChatPhotosZoomDestination: ViewModifier {
    let id: String
    let namespace: Namespace.ID?

    func body(content: Content) -> some View {
        #if os(iOS)
        if let namespace {
            if #available(iOS 18.0, *) {
                content.navigationTransition(.zoom(sourceID: id, in: namespace))
            } else {
                content
            }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

/// Dates and labels in the drawing's words.
enum U3ChatPhotosFormat {
    private static func formatter(_ template: String, lang: CheinLang) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: lang == .en ? "en_US" : "zh_CN")
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter
    }

    /// 12月19日 / Dec 19
    static func day(_ date: Date, lang: CheinLang) -> String {
        formatter("MMMd", lang: lang).string(from: date)
    }

    /// 周六 · 14 张 / Sat · 14 photos; only the weekday when the list has no total (built from loaded messages).
    static func daySummary(_ day: U3ChatPhotosDay, counted: Bool, lang: CheinLang) -> String {
        let weekday = formatter("EEE", lang: lang).string(from: day.date)
        guard counted else { return weekday }
        let count = day.items.count
        return lang == .en ? "\(weekday) · \(count) \(count == 1 ? "photo" : "photos")" : "\(weekday) · \(count) 张"
    }

    /// 12月19日 20:14 / Dec 19, 20:14
    static func time(_ date: Date, lang: CheinLang) -> String {
        formatter("MMMdHHmm", lang: lang).string(from: date)
    }

    static func photoLabel(_ item: U3ChatPhotosItem, lang: CheinLang) -> String {
        let when = time(item.sentAt, lang: lang)
        return lang == .en ? "Photo from \(item.senderName), \(when)" : "\(item.senderName)发的照片，\(when)"
    }
}
