import SwiftUI
import ImageIO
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
    /// The last read brought no new picture although older messages exist (a long run of text): the footer offers
    /// 继续找更早的照片 instead of reading the whole history unasked.
    @Published private(set) var stalled = false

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

    /// Reads this many pages in a row looking for a new picture before it stops and asks.
    static let readOnLimit = 3

    /// Scrolling near the end. Not while offline or stalled: then the footer's button asks.
    func loadMoreIfNeeded(at id: String) {
        guard pager.shouldPrefetch(at: id), !offline, !stalled, !moreFailed else { return }
        Task { await loadMore() }
    }

    /// Next page; also the footer's 重试 / 继续找更早的照片, so it runs while offline or stalled.
    func loadMore() async {
        guard pager.canLoadMore, !loadingMore, let source else { return }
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
            // A read can bring no new tile (only text, or only hidden pictures), and then no tile appears to ask for
            // the next one: read on, up to a limit, then let the person ask (继续找更早的照片).
            let before = pager.items.count
            var reads = 0
            repeat {
                let page = try await source.page(before: pager.started ? pager.cursor : nil, limit: U3ChatPhotosPager.pageSize)
                pager.apply(page)
                reads += 1
            } while pager.items.count == before && pager.canLoadMore && reads < Self.readOnLimit
            if !first { offline = false }
            stalled = pager.items.count == before && pager.canLoadMore
            if first { phase = pager.items.isEmpty && !pager.canLoadMore ? .empty : .loaded }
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
    static func make(state: String, conversationID: String?) -> U3ChatPhotosStore {
        if let data = CheinData.resolve((any U3ChatPhotosData).self) {
            // A link without a conversation shows the unavailable state, never another chat's pictures.
            guard let conversationID else { return U3ChatPhotosStore(source: nil, blocked: []) }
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
                // The first page is on the phone; reading older ones fails until 重试 finds the network again.
                let samples = U3ChatPhotosSamples.mediaSource()
                let source = U3ChatPhotosMediaSource { before, limit in
                    if before != nil { throw URLError(.notConnectedToInternet) }
                    return try await samples.page(before: nil, limit: min(limit, 20))
                }
                return U3ChatPhotosStore(source: source, blocked: blocked, offline: true)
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
    /// What to do on the page once the viewer has closed (cover `onDismiss`).
    @State private var afterClose: (@MainActor () -> Void)?
    @Namespace private var zoom

    init(route: L06Route) {
        self.route = route
        _store = StateObject(wrappedValue: U3ChatPhotosStore.make(state: route.state, conversationID: Self.conversationID(route)))
    }

    static func conversationID(_ route: L06Route) -> String? {
        route.params["conversation"] ?? route.params["channel"] ?? route.params["id"]
    }

    private var conversationID: String { Self.conversationID(route) ?? "" }

    var body: some View {
        L06Page(title: CheinCopy(zh: "照片", en: "Photos")) {
            content
        }
        .modifier(U3ChatPhotosSubtitle(text: countText))
        .task {
            await store.start()
            openFromRoute()
        }
        .cheinCover(item: $viewing, onDismiss: {
            let run = afterClose
            afterClose = nil
            run?()
        }) { open in
            U3ChatPhotosViewer(
                store: store,
                open: open,
                zoom: reduceMotion ? nil : zoom,
                actions: U3ChatPhotosViewerActions(
                    send: { item in leaveViewer { send(item) } },
                    showInChat: { item in leaveViewer { showInChat(item) } },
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
                    // Blocks of 12 so a day of 300 pictures does not lay out (and load) all of them at once.
                    ForEach(Array(U3ChatPhotosMosaic.blocks(day.items).enumerated()), id: \.element.first?.id) { block, items in
                        U3ChatPhotosMosaicLayout(kind: block == 0 ? .mosaic(U3ChatPhotosSide(dayIndex: index)) : .rows) {
                            ForEach(items) { item in
                                tile(item)
                            }
                        }
                        .padding(.top, block == 0 ? 0 : U3ChatPhotosMosaic.gap)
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
        } else if store.offline || store.moreFailed {
            footerButton(store.offline
                ? CheinCopy(zh: "没有网络连接 · 重试", en: "No internet connection · Try again")
                : CheinCopy(zh: "更早的照片没加载出来 · 重试", en: "Older photos didn't load · Try again"))
        } else if store.stalled {
            footerButton(CheinCopy(zh: "继续找更早的照片", en: "Look for older photos"))
        }
    }

    private func footerButton(_ title: CheinCopy) -> some View {
        Button {
            Task { await store.loadMore() }
        } label: {
            Text(session.text(title))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(.cheinRow)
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

    /// Close the viewer first (it is a full-screen cover), then act on the page underneath once it has gone.
    private func leaveViewer(_ then: @escaping @MainActor () -> Void) {
        afterClose = then
        viewing = nil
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
            // Shared pipeline: downsampled to the drawn size, decoded off the main thread.
            CheinAsyncImage(url: full ? url : (thumbnail ?? url)) { phase in
                if let image = phase.image {
                    Color.clear
                        .overlay { image.resizable().aspectRatio(contentMode: mode) }
                        .clipped()
                } else {
                    CheinColor.surface
                }
            }
            .accessibilityHidden(true)
        case .message(let conversationID, let messageID):
            U3ChatPhotosMessageImage(conversationID: conversationID, messageID: messageID, mode: mode)
        }
    }
}

/// A chat picture through the app's signed-in media reader, decoded away from the main actor and scaled to the size it
/// is drawn at. Grey until it is read, and when it cannot be. A cancelled tile stops its read.
struct U3ChatPhotosMessageImage: View {
    let conversationID: String
    let messageID: String
    var mode: ContentMode = .fill
    @Environment(\.displayScale) private var displayScale
    @State private var box: CGSize = .zero
    @State private var shown: U3ChatPhotosDecoded?

    private var maxPixel: Int { U3ChatPhotosPictureCache.maxPixel(box, scale: displayScale) }

    var body: some View {
        Group {
            if let shown, shown.messageID == messageID {
                Color.clear
                    .overlay { Image(decorative: shown.image, scale: 1).resizable().aspectRatio(contentMode: mode) }
                    .clipped()
            } else {
                CheinColor.surface
            }
        }
        .accessibilityHidden(true)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { box = $0 }
        .task(id: Key(messageID: messageID, maxPixel: maxPixel)) { await load() }
    }

    private struct Key: Hashable {
        let messageID: String
        let maxPixel: Int
    }

    private func load() async {
        // Another message in the same tile: never keep the old picture on screen.
        if shown?.messageID != messageID { shown = nil }
        guard let data = CheinData.resolve((any U3ChatPhotosData).self) else { return }
        if box == .zero {
            // Not laid out yet: one frame for the size, as the kit's pipeline does.
            try? await Task.sleep(nanoseconds: 50_000_000)
            if Task.isCancelled { return }
        }
        let cache = U3ChatPhotosPictureCache.shared
        let scope = data.pictureScope
        let pixels = maxPixel
        let key = U3ChatPhotosPictureCache.key(conversationID: conversationID, messageID: messageID, maxPixel: pixels)
        if let hit = cache.image(key, scope: scope) {
            shown = U3ChatPhotosDecoded(messageID: messageID, image: hit)
            return
        }
        guard let bytes = await data.pictureData(conversationID: conversationID, messageID: messageID), !Task.isCancelled else { return }
        let decoded = await Task.detached(priority: .userInitiated) {
            U3ChatPhotosPictureCache.decode(bytes, maxPixel: pixels).map { U3ChatPhotosDecodedImage(image: $0) }
        }.value
        guard !Task.isCancelled, let decoded else { return }
        cache.store(decoded.image, key: key, scope: scope)
        shown = U3ChatPhotosDecoded(messageID: messageID, image: decoded.image)
    }
}

struct U3ChatPhotosDecoded {
    let messageID: String
    let image: CGImage
}

/// Carries a decoded picture out of the detached decode (CGImage is immutable).
struct U3ChatPhotosDecodedImage: @unchecked Sendable {
    let image: CGImage
}

/// Decoded chat pictures by conversation, message and size, so scrolling back does not read again. Small (the last
/// `limit` pictures) and emptied as soon as another account (`U3ChatPhotosData.pictureScope`) asks.
final class U3ChatPhotosPictureCache: @unchecked Sendable {
    static let shared = U3ChatPhotosPictureCache()
    static let limit = 48
    /// Used when the drawn size is still unknown: never a full-size decode.
    static let unknownBoxPixels = 1024

    private let lock = NSLock()
    private var scope = ""
    private var images: [String: CGImage] = [:]
    private var order: [String] = []

    static func key(conversationID: String, messageID: String, maxPixel: Int) -> String {
        "\(conversationID):\(messageID):\(maxPixel)"
    }

    /// The longer drawn side in pixels, rounded up to 64 so a small layout change does not read again.
    static func maxPixel(_ box: CGSize, scale: CGFloat) -> Int {
        let side = max(box.width, box.height) * max(1, scale)
        guard side.isFinite, side > 0 else { return unknownBoxPixels }
        return Int((side / 64).rounded(.up)) * 64
    }

    var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return images.count
    }

    func image(_ key: String, scope: String) -> CGImage? {
        lock.lock()
        defer { lock.unlock() }
        guard adopt(scope) else { return nil }
        return images[key]
    }

    func store(_ image: CGImage, key: String, scope: String) {
        lock.lock()
        defer { lock.unlock() }
        _ = adopt(scope)
        images[key] = image
        order.removeAll { $0 == key }
        order.append(key)
        while order.count > Self.limit {
            images[order.removeFirst()] = nil
        }
    }

    /// Another account empties everything first. Returns true when the scope did not change. Call with the lock held.
    private func adopt(_ next: String) -> Bool {
        guard next != scope else { return true }
        scope = next
        images = [:]
        order = []
        return false
    }

    /// ImageIO thumbnail at `maxPixel` on the longer side, orientation applied.
    static func decode(_ bytes: Data, maxPixel: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(bytes as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(1, maxPixel)
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

/// Places a block of tiles as the drawing does (`U3ChatPhotosMosaic`): the day's first block with the 2 × 2 picture,
/// later blocks as rows of three. A Layout, not geometry reading (R6).
struct U3ChatPhotosMosaicLayout: Layout {
    enum Kind {
        case mosaic(U3ChatPhotosSide)
        case rows
    }

    let kind: Kind

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        switch kind {
        case .mosaic: return CGSize(width: width, height: U3ChatPhotosMosaic.height(width: width, count: subviews.count))
        case .rows: return CGSize(width: width, height: U3ChatPhotosMosaic.rowsHeight(width: width, count: subviews.count))
        }
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames: [CGRect]
        switch kind {
        case .mosaic(let side): frames = U3ChatPhotosMosaic.frames(width: bounds.width, count: subviews.count, side: side)
        case .rows: frames = U3ChatPhotosMosaic.rowFrames(width: bounds.width, count: subviews.count)
        }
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
                    U3ChatPhotosMosaicLayout(kind: .mosaic(U3ChatPhotosSide(dayIndex: block))) {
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
