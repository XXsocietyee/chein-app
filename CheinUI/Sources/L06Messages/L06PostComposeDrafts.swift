import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

/// The post drafts of one account (post.js `CH.drafts`), newest first, kept in Application Support until they are
/// published, discarded or deleted in 草稿箱. Layout (as `Studio2Drafts`), which `DeletedAccountLocalData` removes for a
/// deleted account and `JoinedAccountLocalWork` moves to the kept account:
/// - `PostComposeDrafts/<account id>/drafts/<draft id>.json`: text, time, and the file name and type of each picture
/// - `PostComposeDrafts/<account id>/drafts/<draft id>-media/<picture>`: the pictures
/// - `PostComposeDrafts/<account id>/draft.json` (and `draft-<n>.json` from a joined account): the one draft of earlier
///   builds, pictures inside, taken into the list when the list is read
enum L06PostComposeDraftStore {
    static let folder = "PostComposeDrafts"
    static let listFolder = "drafts"
    static let mediaSuffix = "-media"
    /// The single draft of the builds before 12-23.
    static let oldFile = "draft.json"
    /// A damaged `draft.json` becomes `draft.damaged`: kept, never read again.
    static let damagedSuffix = ".damaged"
    /// The name the old single draft gets in the list (or `earlier-2`, … when that is taken).
    static let oldID = "earlier"
    /// The file of earlier builds held one draft for the whole phone and does not say whose it is. It is removed, never read.
    static let sharedFile = "chein-post-compose-draft.json"
    /// Pictures need space: at most this many drafts per account.
    static let limit = 20

    private struct Stored: Codable {
        var text: String
        var savedAt: Date?
        var pictures: [Picture]
        struct Picture: Codable { var file: String; var mimeType: String }
    }

    /// `draft.json` of earlier builds: the pictures inside the file.
    private struct OldStored: Codable {
        var text: String
        var images: [Inline]
        struct Inline: Codable { var data: Data; var mimeType: String }
    }

    /// One row of 草稿箱: read without opening a picture.
    struct Entry: Identifiable, Equatable {
        let id: String
        let text: String
        let pictures: Int
        var savedAt: Date? = nil
    }

    struct Draft: Identifiable {
        let id: String
        let text: String
        /// The pictures that are on the phone; a missing or unreadable file is left out.
        let images: [L06PostComposeImage]
        var savedAt: Date? = nil

        /// The same text and the same pictures in the same order.
        func holds(text: String, images: [L06PostComposeImage]) -> Bool {
            guard self.text == text, self.images.count == images.count else { return false }
            return self.images.map(\.data) == images.map(\.data)
        }
    }

    enum Saved: Equatable {
        case saved(id: String)
        /// The limit is reached; nothing was written.
        case full
        /// The phone could not write it (disk full, no folder).
        case failed
    }

    // MARK: Files

    /// `root`: tests only. nil = Application Support.
    private static func base(_ root: URL?) -> URL? {
        guard let base = root ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        try? FileManager.default.removeItem(at: base.appendingPathComponent(sharedFile))
        return base
    }

    private static func accountFolder(_ account: Int, _ root: URL?) -> URL? {
        base(root)?.appendingPathComponent(folder, isDirectory: true).appendingPathComponent(String(account), isDirectory: true)
    }

    private static func listURL(_ account: Int, _ root: URL?) -> URL? {
        accountFolder(account, root)?.appendingPathComponent(listFolder, isDirectory: true)
    }

    /// A draft id and a picture name are file names: letters, digits, `-` and `.` (not first).
    static func isValidID(_ id: String) -> Bool {
        guard !id.isEmpty, id.count <= 80, !id.hasPrefix(".") else { return false }
        return id.unicodeScalars.allSatisfy { ($0.isASCII && CharacterSet.alphanumerics.contains($0)) || $0 == "-" || $0 == "." }
    }

    private static func jsonURL(_ id: String, in list: URL) -> URL { list.appendingPathComponent(id + ".json") }
    private static func mediaURL(_ id: String, in list: URL) -> URL { list.appendingPathComponent(id + mediaSuffix, isDirectory: true) }

    /// Atomic, with the protection of the earlier store (complete protection on iOS). The earlier store set no backup
    /// rule, so none is set here.
    private static func write(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        #if os(iOS)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: url, options: [.atomic])
        #endif
    }

    /// A picture's file is named by its content, so an unchanged picture keeps its file.
    private static func pictureName(_ image: L06PostComposeImage) -> String {
        let kind: String
        switch image.mimeType {
        case "image/png": kind = "png"
        case "image/heic": kind = "heic"
        case "image/gif": kind = "gif"
        case "image/webp": kind = "webp"
        default: kind = "jpg"
        }
        return digest(image.data) + "." + kind
    }

    private static func digest(_ data: Data) -> String {
        #if canImport(CryptoKit)
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        #else
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in data { hash = (hash ^ UInt64(byte)) &* 0x0000_0100_0000_01b3 }
        return String(hash, radix: 16) + "-" + String(data.count)
        #endif
    }

    private static func readStored(_ url: URL) -> Stored? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Stored.self, from: data)
    }

    /// The row of one draft file; nil for a missing, damaged or empty one. Pictures are counted, never opened.
    private static func entry(_ id: String, in list: URL) -> Entry? {
        let url = jsonURL(id, in: list)
        guard let stored = readStored(url) else { return nil }
        let pictures = min(stored.pictures.count, L06PostComposeRules.maxPhotos)
        guard !stored.text.isEmpty || pictures > 0 else { return nil }
        let savedAt = stored.savedAt ?? ((try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date)
        return Entry(id: id, text: stored.text, pictures: pictures, savedAt: savedAt)
    }

    /// Writes the pictures, then the draft's file, then removes the pictures it no longer names. A stop in between
    /// leaves the earlier version of the draft whole.
    private static func write(id: String, text: String, images: [L06PostComposeImage], savedAt: Date?, in list: URL) -> Bool {
        let media = mediaURL(id, in: list)
        var pictures: [Stored.Picture] = []
        do {
            for image in images.prefix(L06PostComposeRules.maxPhotos) {
                let name = pictureName(image)
                let url = media.appendingPathComponent(name)
                // The name is the content: a file that is there is this picture.
                if !FileManager.default.fileExists(atPath: url.path) { try write(image.data, to: url) }
                pictures.append(Stored.Picture(file: name, mimeType: image.mimeType))
            }
            let json = try JSONEncoder().encode(Stored(text: text, savedAt: savedAt, pictures: pictures))
            try write(json, to: jsonURL(id, in: list))
        } catch {
            return false
        }
        let named = Set(pictures.map(\.file))
        if named.isEmpty {
            try? FileManager.default.removeItem(at: media)
        } else {
            for name in (try? FileManager.default.contentsOfDirectory(atPath: media.path)) ?? [] where !named.contains(name) {
                try? FileManager.default.removeItem(at: media.appendingPathComponent(name))
            }
        }
        return true
    }

    private static func isFree(_ id: String, in list: URL) -> Bool {
        !FileManager.default.fileExists(atPath: jsonURL(id, in: list).path)
            && !FileManager.default.fileExists(atPath: mediaURL(id, in: list).path)
    }

    /// The drafts of earlier builds (`draft.json`, and `draft-<n>.json` from a joined account) join the list. One is
    /// removed only after its copy in the list was written and read back; a damaged one stays and hides nothing.
    private static func adoptOld(_ account: Int, _ root: URL?) {
        guard let folder = accountFolder(account, root), let list = listURL(account, root),
              let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return }
        for name in names.sorted() where name == oldFile || (name.hasPrefix("draft-") && name.hasSuffix(".json")) {
            adoptOld(folder.appendingPathComponent(name), into: list)
        }
    }

    private static func adoptOld(_ old: URL, into list: URL) {
        guard let data = try? Data(contentsOf: old) else { return }
        guard let stored = try? JSONDecoder().decode(OldStored.self, from: data) else {
            setAside(old)
            return
        }
        let images = stored.images.prefix(L06PostComposeRules.maxPhotos).map { L06PostComposeImage(data: $0.data, mimeType: $0.mimeType) }
        guard !stored.text.isEmpty || !images.isEmpty else {
            try? FileManager.default.removeItem(at: old)
            return
        }
        // A copy made before (the old file could not be removed then) is not made twice.
        var round = 1
        var id = oldID
        while !isFree(id, in: list) {
            if let copy = draft(id, in: list), copy.holds(text: stored.text, images: Array(images)) {
                try? FileManager.default.removeItem(at: old)
                return
            }
            round += 1
            id = "\(oldID)-\(round)"
        }
        let savedAt = (try? FileManager.default.attributesOfItem(atPath: old.path))?[.modificationDate] as? Date
        guard write(id: id, text: stored.text, images: Array(images), savedAt: savedAt, in: list),
              let copy = draft(id, in: list), copy.holds(text: stored.text, images: Array(images)) else { return }
        try? FileManager.default.removeItem(at: old)
    }

    /// A damaged file of earlier builds keeps its bytes on the phone under a name that is not read again.
    private static func setAside(_ old: URL) {
        let folder = old.deletingLastPathComponent(), stem = old.deletingPathExtension().lastPathComponent
        var name = stem + damagedSuffix, round = 1
        while FileManager.default.fileExists(atPath: folder.appendingPathComponent(name).path) {
            round += 1
            name = stem + damagedSuffix + "-\(round)"
        }
        try? FileManager.default.moveItem(at: old, to: folder.appendingPathComponent(name))
    }

    private static func draft(_ id: String, in list: URL) -> Draft? {
        let url = jsonURL(id, in: list)
        guard let stored = readStored(url), let row = entry(id, in: list) else { return nil }
        let media = mediaURL(id, in: list)
        let images = stored.pictures.prefix(L06PostComposeRules.maxPhotos).compactMap { picture -> L06PostComposeImage? in
            guard isValidID(picture.file), let data = try? Data(contentsOf: media.appendingPathComponent(picture.file)) else { return nil }
            return L06PostComposeImage(data: data, mimeType: picture.mimeType)
        }
        return Draft(id: id, text: stored.text, images: images, savedAt: row.savedAt)
    }

    // MARK: Reading

    /// Every readable draft of the account, newest first, without opening a picture. A damaged file is left out; the
    /// others still show.
    static func entries(account: Int, root: URL? = nil) -> [Entry] {
        adoptOld(account, root)
        guard let list = listURL(account, root),
              let names = try? FileManager.default.contentsOfDirectory(atPath: list.path) else { return [] }
        let rows = names.compactMap { name -> Entry? in
            guard name.hasSuffix(".json") else { return nil }
            let id = String(name.dropLast(5))
            guard isValidID(id) else { return nil }
            return entry(id, in: list)
        }
        return rows.sorted { a, b in
            let left = a.savedAt ?? .distantPast, right = b.savedAt ?? .distantPast
            return left == right ? a.id > b.id : left > right
        }
    }

    /// The row of one draft, without its pictures.
    static func entry(_ id: String, account: Int, root: URL? = nil) -> Entry? {
        guard isValidID(id), let list = listURL(account, root) else { return nil }
        adoptOld(account, root)
        return entry(id, in: list)
    }

    /// One draft with its pictures (restore, pick).
    static func draft(_ id: String, account: Int, root: URL? = nil) -> Draft? {
        guard isValidID(id), let list = listURL(account, root) else { return nil }
        adoptOld(account, root)
        return draft(id, in: list)
    }

    /// The newest draft, the one a fresh editor restores: only its pictures are opened.
    static func newest(account: Int, root: URL? = nil) -> Draft? {
        guard let first = entries(account: account, root: root).first else { return nil }
        return draft(first.id, account: account, root: root)
    }

    /// The stored draft is exactly this text with these pictures. The text is compared first; pictures are opened only
    /// when the text and the count match.
    static func holds(_ id: String, text: String, images: [L06PostComposeImage], account: Int, root: URL? = nil) -> Bool {
        guard let row = entry(id, account: account, root: root), row.text == text, row.pictures == images.count else { return false }
        return draft(id, account: account, root: root)?.holds(text: text, images: images) ?? false
    }

    // MARK: Writing

    /// Updates the draft `replacing` when it is still stored, else adds a new one. A new draft is refused at the limit
    /// (`overLimit`: the text of an account that left the page, which has nowhere else to go).
    static func save(text: String, images: [L06PostComposeImage], replacing: String? = nil, account: Int,
                     root: URL? = nil, now: Date = Date(), overLimit: Bool = false) -> Saved {
        guard let list = listURL(account, root) else { return .failed }
        let rows = entries(account: account, root: root)
        let id: String
        if let replacing, rows.contains(where: { $0.id == replacing }) {
            id = replacing
        } else {
            guard overLimit || rows.count < limit else { return .full }
            id = UUID().uuidString.lowercased()
        }
        return write(id: id, text: text, images: images, savedAt: now, in: list) ? .saved(id: id) : .failed
    }

    /// One draft with its pictures (its trash button, or published / not kept).
    static func remove(_ id: String, account: Int, root: URL? = nil) {
        guard isValidID(id), let list = listURL(account, root) else { return }
        try? FileManager.default.removeItem(at: jsonURL(id, in: list))
        try? FileManager.default.removeItem(at: mediaURL(id, in: list))
    }

    /// Every draft of the account, pictures and earlier files included.
    static func clear(account: Int, root: URL? = nil) {
        guard let url = accountFolder(account, root) else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

/// The editor and the account's drafts (post.js `cmpSaveDraft`, `draftPick`, `draftDel`). `opened` is the draft the
/// editor came from: 保存草稿 updates it, and 不保存 or a published post remove it and nothing else.
struct L06PostDraftDesk: Equatable {
    private(set) var opened: String?

    enum Pick: Equatable {
        /// The picked draft goes into the editor; what the editor held was kept first.
        case open(id: String)
        /// The editor already holds exactly this draft: nothing was written.
        case same
        /// The draft is no longer on the phone.
        case gone
        /// The editor's text could not be kept, so the editor stays as it is.
        case full, failed
    }

    /// Opening the editor: the newest draft comes back (its row; the editor reads its pictures).
    mutating func restore(account: Int, root: URL? = nil) -> L06PostComposeDraftStore.Entry? {
        guard let entry = L06PostComposeDraftStore.entries(account: account, root: root).first else { return nil }
        opened = entry.id
        return entry
    }

    /// 保存草稿: the draft the editor came from is updated, else a new one is added.
    mutating func keep(text: String, images: [L06PostComposeImage], account: Int, root: URL? = nil,
                       now: Date = Date()) -> L06PostComposeDraftStore.Saved {
        let saved = L06PostComposeDraftStore.save(text: text, images: images, replacing: opened, account: account, root: root, now: now)
        if case .saved(let id) = saved { opened = id }
        return saved
    }

    /// 草稿箱 pick. Other text in the editor is kept first as a draft of its own: the draft it came from, or a new one.
    mutating func pick(_ id: String, text: String, images: [L06PostComposeImage], account: Int, root: URL? = nil,
                       now: Date = Date()) -> Pick {
        guard L06PostComposeDraftStore.entry(id, account: account, root: root) != nil else { return .gone }
        if L06PostComposeDraftStore.holds(id, text: text, images: images, account: account, root: root) {
            opened = id
            return .same
        }
        if L06PostComposeRules.isDirty(text: text, photoCount: images.count) {
            // The editor's own draft, unless that is the picked one (its edited text then becomes a new draft).
            let own = opened == id ? nil : opened
            let unchanged = own.map { L06PostComposeDraftStore.holds($0, text: text, images: images, account: account, root: root) } ?? false
            if !unchanged {
                switch L06PostComposeDraftStore.save(text: text, images: images, replacing: own, account: account, root: root, now: now) {
                case .saved: break
                case .full: return .full
                case .failed: return .failed
                }
            }
        }
        opened = id
        return .open(id: id)
    }

    /// The trash button of one row.
    mutating func remove(_ id: String, account: Int, root: URL? = nil) {
        L06PostComposeDraftStore.remove(id, account: account, root: root)
        if opened == id { opened = nil }
    }

    /// 不保存 and a published post: only the draft the editor came from goes.
    mutating func leave(account: Int, root: URL? = nil) {
        guard let opened else { return }
        L06PostComposeDraftStore.remove(opened, account: account, root: root)
        self.opened = nil
    }

    /// Another account took the page: the text stays with the account that wrote it, even at the limit.
    mutating func handOver(text: String, images: [L06PostComposeImage], account: Int, root: URL? = nil, now: Date = Date()) {
        if L06PostComposeRules.isDirty(text: text, photoCount: images.count) {
            _ = L06PostComposeDraftStore.save(text: text, images: images, replacing: opened, account: account, root: root,
                                              now: now, overLimit: true)
        }
        opened = nil
    }

    /// 再发一条: a fresh editor that came from no draft.
    mutating func detach() { opened = nil }
}
