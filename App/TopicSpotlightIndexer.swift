import AppIntents
import CheinDesign
import CoreSpotlight
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// sys-spotlight (ui-1, 12-22): public themes in iPhone search.
///
/// - Source: only the public theme list pages the app already read (`L02DiscoverLive.l02FeedPage(kind: .topic)` hands
///   them over). No request of its own; a cover goes in only when its bytes are already in `URLCache.shared`.
/// - What: title, city, one short line, cover (`TopicSpotlightPlan.record`), and only for themes any visitor may
///   see: no club, or `clubMemberOnly == 0` from the server. A club's members-only theme (or a club theme without the
///   mark) never goes in, and one read but left out is removed at once. The rule is the same for every account and
///   for guests, so what is indexed stays valid after sign-out or an account change.
/// - One source for both systems: every theme is ONE `CSSearchableItem` whose identifier comes from the theme id
///   alone (`TopicSpotlightPlan.identifier`). On iOS 18 the same item also carries the `IndexedEntity`
///   (`associateAppEntity`), so an entity and a plain item for one theme can never both exist.
/// - When: only when the digest of what the index should hold changed (`TopicSpotlightPlan.change`), and again when
///   the app language changes. Writes run off the main thread, `TopicSpotlightPlan.batchSize` items per call.
/// - Off switch: `enabledKey` false (default on) removes the whole theme domain and the saved state.
/// - Tap: `NativeSessionLinkIntake` asks for `topic-detail` over `topic-list` (param `openOver`, read by the shell
///   once the shared `L01OpenIntake` entry lands); a theme that is gone shows that page's own missing state.
@MainActor final class TopicSpotlightIndexer {
    static let shared = TopicSpotlightIndexer()

    /// UserDefaults switch; absent means on.
    static let enabledKey = "spotlight.topics.enabled"
    /// The user activity Spotlight continues when a result is tapped.
    static let activityType = CSSearchableItemActionType

    private var pass = TopicSpotlightPass()
    private var work: Task<Void, Never>?
    private var language: String
    private var observer: NSObjectProtocol?
    /// The domain was cleared once in this launch while the switch is off (so it is not cleared on every read).
    private var clearedWhileOff = false

    private init() {
        language = Self.currentLanguage()
        observer = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil,
                                                          queue: .main) { _ in
            MainActor.assumeIsolated { TopicSpotlightIndexer.shared.defaultsChanged() }
        }
    }

    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true
    }

    /// The theme id of a tapped Spotlight result, nil for any other activity.
    static func themeID(_ activity: NSUserActivity) -> Int? {
        guard activity.activityType == activityType,
              let identifier = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String else { return nil }
        return TopicSpotlightPlan.themeID(identifier)
    }

    // MARK: input

    /// One page of the public theme list as the list just read it.
    func accept(page: Int, items: [HomeFeedItem], hasMore: Bool) {
        guard Self.runsInThisLaunch else { return }
        guard Self.isEnabled else {
            if !clearedWhileOff || TopicSpotlightStore.hasState { removeAll() }
            return
        }
        let rows: [TopicSummary] = items.compactMap { item in
            if case .topic(let topic) = item { return topic }
            return nil
        }
        pass.accept(page: page, TopicSpotlightPlan.page(rows), hasMore: hasMore)
        let snapshot = pass, language = language
        enqueue { old in TopicSpotlightPlan.change(from: old, pass: snapshot, language: language) }
    }

    /// Removes every theme from iPhone search (feature switched off).
    func removeAll() {
        clearedWhileOff = !Self.isEnabled
        pass = TopicSpotlightPass()
        enqueue { old in TopicSpotlightPlan.removal(old) }
    }

    private func defaultsChanged() {
        guard Self.runsInThisLaunch else { return }
        if !Self.isEnabled {
            if !clearedWhileOff || TopicSpotlightStore.hasState { removeAll() }
            return
        }
        let next = Self.currentLanguage()
        guard next != language else { return }
        language = next
        enqueue { old in TopicSpotlightPlan.rebuild(old, language: next) }
    }

    // MARK: work

    /// Changes run one after another, each on the state the previous one saved.
    private func enqueue(_ plan: @escaping @Sendable (TopicSpotlightState?) -> TopicSpotlightChange?) {
        let previous = work
        work = Task.detached(priority: .utility) {
            await previous?.value
            let old = TopicSpotlightStore.load()
            guard let change = plan(old) else { return }
            await TopicSpotlightWriter.apply(change)
        }
    }

    // MARK: environment

    /// The app language (`zh` / `en`) as the native UI resolves it, plus `+entity` where items carry the iOS 18
    /// entity, so an OS update writes every theme again with its entity (same identifiers, nothing doubles).
    static func currentLanguage() -> String {
        let lang = CheinNativeUI.lang(UserDefaults.standard.string(forKey: AppLanguage.storageKey) ?? "").rawValue
        if #available(iOS 18, *) { return lang + "+entity" }
        return lang
    }

    /// Fixture, preview and UI-test launches never write sample themes into the device's search.
    static var runsInThisLaunch: Bool {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        return !arguments.contains { $0.hasPrefix("--") && ($0.contains("fixture") || $0.contains("uitesting") || $0.contains("preview")) }
        #else
        return true
        #endif
    }
}

/// The system index side. Runs off the main thread.
enum TopicSpotlightWriter {
    static func apply(_ change: TopicSpotlightChange) async {
        let index = CSSearchableIndex.default()
        do {
            if change.state == nil {
                try await index.deleteSearchableItems(withDomainIdentifiers: [TopicSpotlightPlan.domain])
                TopicSpotlightStore.save(nil)
                return
            }
            if !change.remove.isEmpty {
                try await index.deleteSearchableItems(withIdentifiers: change.remove.map(TopicSpotlightPlan.identifier))
            }
            let language = change.state?.language ?? "zh"
            var start = 0
            while start < change.upsert.count {
                if Task.isCancelled { return }
                let end = min(start + TopicSpotlightPlan.batchSize, change.upsert.count)
                let items = change.upsert[start..<end].map { item($0, language: language) }
                try await index.indexSearchableItems(items)
                start = end
            }
            TopicSpotlightStore.save(change.state)
        } catch {
            // The saved state stays as it was, so the next list read tries the same change again.
        }
    }

    static func item(_ record: TopicSpotlightRecord, language: String) -> CSSearchableItem {
        let attributes = CSSearchableItemAttributeSet(contentType: .content)
        attributes.title = record.title
        attributes.displayName = record.title
        attributes.contentDescription = TopicSpotlightPlan.description(record)
        attributes.keywords = [record.city, TopicSpotlightPlan.kindWord(language: language)].compactMap { $0 }
        attributes.namedLocation = record.city
        attributes.thumbnailData = cachedThumbnail(record.coverURL)
        let item = CSSearchableItem(uniqueIdentifier: TopicSpotlightPlan.identifier(record.id),
                                    domainIdentifier: TopicSpotlightPlan.domain, attributeSet: attributes)
        // Kept until the list says the theme is gone (the default would drop it after a month).
        item.expirationDate = .distantFuture
        if #available(iOS 18, *) {
            item.associateAppEntity(TopicSpotlightEntity(record), priority: 0)
        }
        return item
    }

    /// A small JPEG of the cover, only from bytes the app already has in `URLCache.shared`. Never downloads.
    static func cachedThumbnail(_ raw: String?) -> Data? {
        guard let raw, let url = URL(string: raw),
              let data = URLCache.shared.cachedResponse(for: URLRequest(url: url))?.data,
              let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 240
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let out = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.7] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return out as Data
    }
}

/// What the index holds, saved next to the app's other caches (text of themes any visitor may see, no account data).
enum TopicSpotlightStore {
    private static var url: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("TopicSpotlight", isDirectory: true)
            .appendingPathComponent("index-v1.json")
    }

    static var hasState: Bool {
        guard let url else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }

    static func load() -> TopicSpotlightState? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(TopicSpotlightState.self, from: data)
    }

    static func save(_ state: TopicSpotlightState?) {
        guard let url else { return }
        guard let state else {
            try? FileManager.default.removeItem(at: url)
            return
        }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(state).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            // Not saved: the next list read writes the same change again.
        }
    }

    /// Indexed themes by id, for the iOS 18 entity query.
    static func records(_ ids: [Int]) -> [TopicSpotlightRecord] {
        guard let records = load()?.records else { return [] }
        let wanted = Set(ids)
        return records.filter { wanted.contains($0.id) }
    }
}

// MARK: - iOS 18 entity (same item, same id)

@available(iOS 18, *)
struct TopicSpotlightEntity: IndexedEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "topicSpotlight.entity.type"

    static var defaultQuery: TopicSpotlightEntityQuery { TopicSpotlightEntityQuery() }

    /// The theme id, the only identifier.
    let id: Int
    let title: String
    let subtitle: String?

    init(_ record: TopicSpotlightRecord) {
        id = record.id
        title = record.title
        subtitle = TopicSpotlightPlan.description(record)
    }

    var displayRepresentation: DisplayRepresentation {
        if let subtitle {
            return DisplayRepresentation(title: "\(title)", subtitle: "\(subtitle)")
        }
        return DisplayRepresentation(title: "\(title)")
    }
}

@available(iOS 18, *)
struct TopicSpotlightEntityQuery: EntityQuery {
    init() {}

    /// Only themes that are in the index now; no server read.
    func entities(for identifiers: [Int]) async throws -> [TopicSpotlightEntity] {
        TopicSpotlightStore.records(identifiers).map(TopicSpotlightEntity.init)
    }
}
