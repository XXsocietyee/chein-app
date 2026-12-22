import Foundation
import CheinRoute

// u3 · 12-22 chat-photos (照片): every picture of one chat, grouped by the day it was sent.
// Spec: handoff/u3b/chat-photos.md + chat-photos.html phones 1 and 2 (branch proto/u3-spec-1222).
// No SwiftUI here, so the grouping, mosaic and paging rules are unit-tested.

/// One switch per feature that has no endpoint yet (handoff/u3 README rule 6): on where samples are allowed, off in every signed-in build.
enum U3ChatPhotosCapability {
    /// 撤回 in the viewer's ⋯ menu — needs `api/im/recall` (draft server PR `im-dm-gate-group-extras`).
    static var recall: Bool { CheinData.samplesAllowed }
    /// 发给朋友: the lane's own send sheet (`.u3SendToChat(item:)`, 12-22 connect). It always has the phone's share
    /// targets; people appear once the app registers `U3SendToChatData`.
    static var sendToChat: Bool { true }

    /// The send sheet's item for one picture: kind photo, the server's media id, the picture itself (no link).
    /// Nil when the picture is not https or bundled (nothing that cannot be shown leaves the phone).
    static func sendItem(_ item: U3ChatPhotosItem, title: String) -> U3SendToChatItem? {
        let picture: U3SendToChatPicture?
        switch item.picture {
        case .asset(let path): picture = U3SendToChatPicture.parse(path)
        case .remote(let url, _): picture = U3SendToChatPicture.parse(url.absoluteString)
        }
        guard let picture, !item.id.isEmpty else { return nil }
        return U3SendToChatItem(kind: .photo, id: item.id, title: title, picture: picture, link: nil)
    }
}

/// Where a picture comes from: a bundled prototype picture (previews, CheinHost, tests) or the server.
public enum U3ChatPhotosPicture: Sendable, Hashable {
    case asset(String)
    case remote(url: URL, thumbnail: URL?)
}

/// Pictures under review or removed are never listed (chat-photos.md).
public enum U3ChatPhotosModeration: Sendable, Hashable {
    case visible
    case underReview
    case removed
}

/// One picture of a chat. Fields match the requested `GET /api/im/media` row:
/// id, senderId, name, url, thumbnail, width, height, time.
public struct U3ChatPhotosItem: Sendable, Identifiable, Hashable {
    public let id: String
    /// The chat message that carried the picture (在聊天里看 jumps to it).
    public let messageID: String
    public let senderID: String
    public let senderName: String
    public let isMine: Bool
    public let picture: U3ChatPhotosPicture
    public let width: Int?
    public let height: Int?
    public let sentAt: Date
    public let moderation: U3ChatPhotosModeration

    public init(id: String, messageID: String, senderID: String, senderName: String, isMine: Bool,
                picture: U3ChatPhotosPicture, width: Int? = nil, height: Int? = nil, sentAt: Date,
                moderation: U3ChatPhotosModeration = .visible) {
        self.id = id
        self.messageID = messageID
        self.senderID = senderID
        self.senderName = senderName
        self.isMine = isMine
        self.picture = picture
        self.width = width
        self.height = height
        self.sentAt = sentAt
        self.moderation = moderation
    }

    /// Newest first; the id breaks ties so the order is stable.
    static func newestFirst(_ a: U3ChatPhotosItem, _ b: U3ChatPhotosItem) -> Bool {
        if a.sentAt != b.sentAt { return a.sentAt > b.sentAt }
        return a.id > b.id
    }
}

/// One page of pictures. `nextCursor == nil` means there is nothing older. `total` is nil when the list is built
/// from loaded messages (no server list yet): the page then shows 照片 without a number.
public struct U3ChatPhotosPage: Sendable {
    public let items: [U3ChatPhotosItem]
    public let nextCursor: String?
    public let total: Int?

    public init(items: [U3ChatPhotosItem], nextCursor: String?, total: Int?) {
        self.items = items
        self.nextCursor = nextCursor
        self.total = total
    }
}

/// Anything that can list a chat's pictures, newest first, page by page.
public protocol U3ChatPhotosSource: Sendable {
    /// `cursor == nil` asks for the newest page.
    func page(before cursor: String?, limit: Int) async throws -> U3ChatPhotosPage
}

// MARK: - Source 1 · the messages already on the phone (today)

/// A chat message as the photos page needs it. Non-picture messages are skipped.
public struct U3ChatPhotosMessage: Sendable, Hashable {
    public enum Content: Sendable, Hashable {
        case picture(U3ChatPhotosPicture, width: Int?, height: Int?)
        case other
    }

    public let id: String
    public let senderID: String
    public let senderName: String
    public let isMine: Bool
    public let sentAt: Date
    public let content: Content
    public let moderation: U3ChatPhotosModeration

    public init(id: String, senderID: String, senderName: String, isMine: Bool, sentAt: Date, content: Content,
                moderation: U3ChatPhotosModeration = .visible) {
        self.id = id
        self.senderID = senderID
        self.senderName = senderName
        self.isMine = isMine
        self.sentAt = sentAt
        self.content = content
        self.moderation = moderation
    }

    var photo: U3ChatPhotosItem? {
        guard case let .picture(picture, width, height) = content else { return nil }
        return U3ChatPhotosItem(id: "msg-" + id, messageID: id, senderID: senderID, senderName: senderName,
                                isMine: isMine, picture: picture, width: width, height: height, sentAt: sentAt,
                                moderation: moderation)
    }
}

/// Older messages from the existing messages endpoint. `olderCursor == nil` means the chat has no older messages.
public struct U3ChatPhotosMessageBatch: Sendable {
    public let messages: [U3ChatPhotosMessage]
    public let olderCursor: String?

    public init(messages: [U3ChatPhotosMessage], olderCursor: String?) {
        self.messages = messages
        self.olderCursor = olderCursor
    }
}

/// Builds the list from the messages already loaded on the phone, then reads older messages as the person scrolls.
/// No total (chat-photos.md: "no total number in that case").
public struct U3ChatPhotosMessagesSource: U3ChatPhotosSource {
    public typealias FetchOlder = @Sendable (_ before: String?, _ limit: Int) async throws -> U3ChatPhotosMessageBatch

    let loaded: [U3ChatPhotosMessage]
    let fetchOlder: FetchOlder?
    let messagesPerFetch: Int
    /// A chat of only text could otherwise read its whole history for one page of pictures.
    let maxFetchesPerPage: Int

    public init(loaded: [U3ChatPhotosMessage], messagesPerFetch: Int = 50, maxFetchesPerPage: Int = 4,
                fetchOlder: FetchOlder?) {
        self.loaded = loaded
        self.fetchOlder = fetchOlder
        self.messagesPerFetch = max(1, messagesPerFetch)
        self.maxFetchesPerPage = max(1, maxFetchesPerPage)
    }

    public func page(before cursor: String?, limit: Int) async throws -> U3ChatPhotosPage {
        var items: [U3ChatPhotosItem] = []
        var before = cursor
        if cursor == nil {
            items = loaded.compactMap(\.photo)
            if let oldest = loaded.min(by: { $0.sentAt < $1.sentAt }) { before = oldest.id }
            if fetchOlder == nil {
                return U3ChatPhotosPage(items: items.sorted(by: U3ChatPhotosItem.newestFirst), nextCursor: nil, total: nil)
            }
        }
        guard let fetchOlder else {
            return U3ChatPhotosPage(items: items.sorted(by: U3ChatPhotosItem.newestFirst), nextCursor: nil, total: nil)
        }
        var fetches = 0
        var exhausted = false
        while items.count < limit && fetches < maxFetchesPerPage {
            let batch = try await fetchOlder(before, messagesPerFetch)
            fetches += 1
            items += batch.messages.compactMap(\.photo)
            guard let older = batch.olderCursor else {
                exhausted = true
                break
            }
            before = older
        }
        return U3ChatPhotosPage(items: items.sorted(by: U3ChatPhotosItem.newestFirst),
                                nextCursor: exhausted ? nil : before, total: nil)
    }
}

// MARK: - Source 2 · the server list (later)

/// `GET /api/im/media?conversationId&beforeId&limit` once the server has it: rows, the oldest row's id as the next
/// cursor, and the chat's total. The app maps its reader into `fetch`.
public struct U3ChatPhotosMediaSource: U3ChatPhotosSource {
    public typealias Fetch = @Sendable (_ beforeID: String?, _ limit: Int) async throws -> U3ChatPhotosPage

    let fetch: Fetch

    public init(fetch: @escaping Fetch) {
        self.fetch = fetch
    }

    public func page(before cursor: String?, limit: Int) async throws -> U3ChatPhotosPage {
        try await fetch(cursor, limit)
    }
}

// MARK: - Live data (registered by the app)

/// The app registers this (`CheinData.register((any U3ChatPhotosData).self, …)`). Until `GET /api/im/media` exists,
/// `photosSource` returns a `U3ChatPhotosMessagesSource` over the IM messages endpoint; afterwards a
/// `U3ChatPhotosMediaSource`. Nil = this chat's pictures cannot be listed (the page shows its unavailable state).
@MainActor
public protocol U3ChatPhotosData: AnyObject {
    func photosSource(conversationID: String) -> (any U3ChatPhotosSource)?
    /// People the player blocked: their pictures are hidden.
    func blockedSenderIDs() -> Set<String>
}

// MARK: - Paging

/// The list the page shows: deduplicated, newest first, hidden pictures dropped.
struct U3ChatPhotosPager: Sendable {
    static let pageSize = 60
    /// Start loading the next page when the person is this many pictures from the end.
    static let prefetchDistance = 12

    private(set) var items: [U3ChatPhotosItem] = []
    private(set) var cursor: String?
    private(set) var started = false
    private(set) var reachedEnd = false
    /// Nil when built from loaded messages.
    private(set) var total: Int?
    private(set) var hiddenCount = 0
    var blocked: Set<String> = []

    init(blocked: Set<String> = []) {
        self.blocked = blocked
    }

    func isShown(_ item: U3ChatPhotosItem) -> Bool {
        item.moderation == .visible && !blocked.contains(item.senderID)
    }

    mutating func apply(_ page: U3ChatPhotosPage) {
        var seen = Set(items.map(\.id))
        let fresh = page.items.filter { isShown($0) && seen.insert($0.id).inserted }
        let hidden = page.items.count - page.items.filter(isShown).count
        items = (items + fresh).sorted(by: U3ChatPhotosItem.newestFirst)
        cursor = page.nextCursor
        reachedEnd = page.nextCursor == nil
        hiddenCount += hidden
        if let serverTotal = page.total {
            // The server should already leave out review / removed / blocked; anything the pages still had to
            // hide comes off the number too, so the title never promises a picture the grid will not show.
            total = max(items.count, serverTotal - hiddenCount)
        } else {
            total = nil
        }
        started = true
    }

    var canLoadMore: Bool { started && !reachedEnd }

    /// True when the picture with `id` is close enough to the end to load the next page.
    func shouldPrefetch(at id: String) -> Bool {
        guard canLoadMore, let index = items.firstIndex(where: { $0.id == id }) else { return false }
        return index >= items.count - Self.prefetchDistance
    }

    /// 撤回 / removed by the server while the page is open.
    mutating func remove(id: String) {
        let before = items.count
        items.removeAll { $0.id == id }
        if let total, items.count < before { self.total = max(0, total - 1) }
    }

    /// Someone blocked while the page is open: their pictures go at once.
    mutating func block(senderID: String) {
        blocked.insert(senderID)
        let before = items.count
        items.removeAll { $0.senderID == senderID }
        if let total { self.total = max(0, total - (before - items.count)) }
    }

    func index(of id: String) -> Int? {
        items.firstIndex { $0.id == id }
    }
}

// MARK: - Grouping by day and the mosaic

/// One day block: 12月19日 · 周六 · 14 张.
struct U3ChatPhotosDay: Identifiable, Hashable {
    /// yyyy-MM-dd in the grouping calendar.
    let id: String
    /// Start of the day.
    let date: Date
    /// Newest first.
    let items: [U3ChatPhotosItem]
}

enum U3ChatPhotosGrouping {
    /// Newest day first, newest picture first inside a day. `calendar` carries the time zone (the device's).
    static func days(_ items: [U3ChatPhotosItem], calendar: Calendar) -> [U3ChatPhotosDay] {
        var order: [String] = []
        var buckets: [String: (date: Date, items: [U3ChatPhotosItem])] = [:]
        for item in items.sorted(by: U3ChatPhotosItem.newestFirst) {
            let parts = calendar.dateComponents([.year, .month, .day], from: item.sentAt)
            let key = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
            if buckets[key] == nil {
                order.append(key)
                buckets[key] = (calendar.startOfDay(for: item.sentAt), [])
            }
            buckets[key]?.items.append(item)
        }
        return order.compactMap { key in
            guard let bucket = buckets[key] else { return nil }
            return U3ChatPhotosDay(id: key, date: bucket.date, items: bucket.items)
        }
    }
}

/// Which side the 2 × 2 picture sits on. Phone 1: leading on the first day, trailing on the next, and so on.
enum U3ChatPhotosSide: Equatable, Sendable {
    case leading, trailing

    init(dayIndex: Int) {
        self = dayIndex % 2 == 0 ? .leading : .trailing
    }
}

/// The drawing's day block, three columns with 2 pt gaps: the day's first picture is 2 × 2 with the next two stacked
/// beside it, then rows of three (the CSS grid of chat-photos.html, `grid-auto-flow: dense`).
enum U3ChatPhotosMosaic {
    static let gap: CGFloat = 2

    static func cell(width: CGFloat, gap: CGFloat = gap) -> CGFloat {
        max(0, (width - 2 * gap) / 3)
    }

    static func height(width: CGFloat, count: Int, gap: CGFloat = gap) -> CGFloat {
        guard count > 0 else { return 0 }
        let cell = cell(width: width, gap: gap)
        let rows = (max(0, count - 3) + 2) / 3
        return 2 * cell + gap + CGFloat(rows) * (gap + cell)
    }

    /// Pictures per block. A day is laid out block by block (the first with the 2 × 2 picture, the rest as rows),
    /// so a lazy stack only builds and loads the blocks on screen.
    static let blockSize = 12

    static func blocks<Element>(_ elements: [Element], size: Int = blockSize) -> [[Element]] {
        let size = max(1, size)
        return stride(from: 0, to: elements.count, by: size).map { Array(elements[$0..<min($0 + size, elements.count)]) }
    }

    /// A later block: plain rows of three.
    static func rowFrames(width: CGFloat, count: Int, gap: CGFloat = gap) -> [CGRect] {
        let cell = cell(width: width, gap: gap)
        return (0..<max(0, count)).map { index in
            CGRect(x: CGFloat(index % 3) * (cell + gap), y: CGFloat(index / 3) * (cell + gap), width: cell, height: cell)
        }
    }

    static func rowsHeight(width: CGFloat, count: Int, gap: CGFloat = gap) -> CGFloat {
        guard count > 0 else { return 0 }
        let rows = (count + 2) / 3
        return CGFloat(rows) * cell(width: width, gap: gap) + CGFloat(rows - 1) * gap
    }

    /// Frames for `count` pictures in order (newest first) inside a block `width` wide.
    static func frames(width: CGFloat, count: Int, side: U3ChatPhotosSide, gap: CGFloat = gap) -> [CGRect] {
        guard count > 0 else { return [] }
        let cell = cell(width: width, gap: gap)
        let big = 2 * cell + gap
        let bigX: CGFloat = side == .leading ? 0 : cell + gap
        let besideX: CGFloat = side == .leading ? big + gap : 0
        var out = [CGRect(x: bigX, y: 0, width: big, height: big)]
        for index in 0..<min(2, count - 1) {
            out.append(CGRect(x: besideX, y: CGFloat(index) * (cell + gap), width: cell, height: cell))
        }
        if count > 3 {
            for index in 0..<(count - 3) {
                let row = index / 3
                let column = index % 3
                out.append(CGRect(x: CGFloat(column) * (cell + gap), y: big + gap + CGFloat(row) * (cell + gap),
                                  width: cell, height: cell))
            }
        }
        return out
    }
}
