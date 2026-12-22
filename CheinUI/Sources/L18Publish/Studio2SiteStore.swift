import CheinRoute
import Foundation

/// Everything studio2-site keeps for one draft: the checks and the opening hours, per chapter.
struct Studio2SiteFile: Codable, Equatable, Sendable {
    struct HoursEntry: Codable, Equatable, Sendable {
        /// The place the hours belong to (`Studio2SiteLogic.placeKey`): other hours for another place.
        var placeKey: String
        var hours: Studio2SiteHours
    }

    var checks: [String: Studio2SiteCheck] = [:]
    var hours: [String: HoursEntry] = [:]

    /// The hours of this chapter's current place; fresh hours when there are none or the place changed.
    func hours(for chapter: Studio2Chapter) -> Studio2SiteHours {
        guard let place = chapter.place, let entry = hours[chapter.id],
              entry.placeKey == Studio2SiteLogic.placeKey(place) else { return .fresh }
        return entry.hours
    }

    /// Drops what no longer belongs to the draft: chapters that are gone, and checks or hours whose place changed.
    /// Returns the photo files that were dropped with them, so the store can delete them.
    mutating func prune(to draft: Studio2Draft) -> [String] {
        // Two chapters with one id must not stop the app: the first one wins.
        let places = Dictionary(draft.chapters.compactMap { chapter in
            chapter.place.map { (chapter.id, Studio2SiteLogic.placeKey($0)) }
        }, uniquingKeysWith: { first, _ in first })
        var dropped: [String] = []
        for (id, check) in checks where places[id] != check.placeKey {
            if let file = check.photoFile { dropped.append(file) }
            checks[id] = nil
        }
        for (id, entry) in hours where places[id] != entry.placeKey {
            hours[id] = nil
        }
        return dropped
    }
}

/// The checks of one draft on this phone, in the account's own folder next to nothing else:
/// Application Support/Studio2Site/<account>/<draft>/ (site.json + the cleaned photos).
/// Never uploaded by this page, excluded from iCloud and iTunes backup, and deleted with the draft.
struct Studio2SiteStore: Sendable {
    enum Failure: Error, Equatable {
        case invalidIdentifier
        case emptyPhoto
    }

    let accountFolder: URL
    let folder: URL

    init(accountID: String, draftID: String, root: URL? = nil) throws {
        let base = try root ?? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        accountFolder = base.appendingPathComponent("Studio2Site", isDirectory: true)
            .appendingPathComponent(try Self.checked(accountID), isDirectory: true)
        folder = accountFolder.appendingPathComponent(try Self.checked(draftID), isDirectory: true)
    }

    private var file: URL { folder.appendingPathComponent("site.json", isDirectory: false) }

    /// Empty when nothing was kept yet; throws when the file is there but cannot be read.
    func load() throws -> Studio2SiteFile {
        guard FileManager.default.fileExists(atPath: file.path) else { return Studio2SiteFile() }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(Studio2SiteFile.self, from: Data(contentsOf: file))
    }

    func save(_ site: Studio2SiteFile) throws {
        try prepare()
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        try write(encoder.encode(site), to: file)
    }

    /// A new file name for a chapter's photo. Each visit gets its own, so a half-written photo never replaces the
    /// one a saved check points to.
    static func photoName(chapterID: String) throws -> String {
        "\(try checked(chapterID))-\(UUID().uuidString).jpg"
    }

    /// Writes an already cleaned JPEG (`Studio2SitePhoto.clean`) under `name` (`photoName`).
    func savePhoto(_ jpeg: Data, named name: String) throws {
        guard !jpeg.isEmpty else { throw Failure.emptyPhoto }
        guard let url = photoURL(name) else { throw Failure.invalidIdentifier }
        try prepare()
        try write(jpeg, to: url)
    }

    /// Writes an already cleaned JPEG for a chapter under a new name and returns it.
    func savePhoto(_ jpeg: Data, chapterID: String) throws -> String {
        let name = try Self.photoName(chapterID: chapterID)
        try savePhoto(jpeg, named: name)
        return name
    }

    func photoURL(_ name: String) -> URL? {
        guard (try? Self.checked(String(name.dropLast(4)))) != nil, name.hasSuffix(".jpg") else { return nil }
        return folder.appendingPathComponent(name, isDirectory: false)
    }

    func photo(_ name: String) -> Data? {
        photoURL(name).flatMap { try? Data(contentsOf: $0) }
    }

    func removePhoto(_ name: String) {
        guard let url = photoURL(name) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    /// Deletes the draft's checks and photos.
    func deleteAll() throws {
        guard FileManager.default.fileExists(atPath: folder.path) else { return }
        try FileManager.default.removeItem(at: folder)
    }

    /// For the place that deletes a draft (`Studio2DraftStore.delete`): removes this page's files of that draft too.
    static func deleteDraft(accountID: String, draftID: String, root: URL? = nil) throws {
        try Studio2SiteStore(accountID: accountID, draftID: draftID, root: root).deleteAll()
    }

    /// Every draft's checks and photos of one account: for account deletion and sign-out clean-up.
    static func deleteAccount(_ accountID: String, root: URL? = nil) throws {
        let base = try root ?? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
        let folder = base.appendingPathComponent("Studio2Site", isDirectory: true)
            .appendingPathComponent(try checked(accountID), isDirectory: true)
        guard FileManager.default.fileExists(atPath: folder.path) else { return }
        try FileManager.default.removeItem(at: folder)
    }

    private func prepare() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // The whole account folder stays out of backups: photos of doors are only useful on this phone.
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var account = accountFolder
        try account.setResourceValues(values)
    }

    private func write(_ data: Data, to url: URL) throws {
        #if os(iOS)
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try data.write(to: url, options: [.atomic])
        #endif
    }

    /// Identifiers become folder and file names, so only plain characters are allowed (same rule as `Studio2DraftStore`).
    static func checked(_ id: String) throws -> String {
        let plain = id.unicodeScalars.allSatisfy { $0.isASCII && (CharacterSet.alphanumerics.contains($0) || $0 == "-" || $0 == "_") }
        guard !id.isEmpty, plain else { throw Failure.invalidIdentifier }
        return id
    }
}

/// What the app calls when an account or a draft goes away (L18Publish is the only module that knows these folders).
public enum Studio2SiteLocalData {
    /// Removes `Application Support/Studio2Site/<account>`: every site check and door photo of that account.
    public static func deleteAccount(_ accountID: String) throws {
        try Studio2SiteStore.deleteAccount(accountID)
    }

    /// Removes one draft's site checks and photos. Call it next to `Studio2DraftStore.delete`.
    public static func deleteDraft(accountID: String, draftID: String) throws {
        try Studio2SiteStore.deleteDraft(accountID: accountID, draftID: draftID)
    }
}
