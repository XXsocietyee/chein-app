import Foundation

/// The post drafts of one account (post.js `CH.drafts`), newest first, kept in Application Support until they are
/// published, discarded or deleted in 草稿箱. Layout, which `DeletedAccountLocalData` removes for a deleted account and
/// `JoinedAccountLocalWork` moves to the kept account:
/// - `PostComposeDrafts/<account id>/drafts/<draft id>.json`: one draft (text, pictures, time)
/// - `PostComposeDrafts/<account id>/draft.json`: the one draft of earlier builds, taken into the list when it is read
enum L06PostComposeDraftStore {
    static let folder = "PostComposeDrafts"
    static let listFolder = "drafts"
    /// The single draft of the builds before 12-23.
    static let oldFile = "draft.json"
    /// The name the old single draft gets in the list.
    static let oldID = "earlier"
    /// The file of earlier builds held one draft for the whole phone and does not say whose it is. It is removed, never read.
    static let sharedFile = "chein-post-compose-draft.json"
    /// Pictures need space: at most this many drafts per account.
    static let limit = 20

    private struct Stored: Codable {
        var text: String
        var images: [Picture]
        /// nil in files of earlier builds: the file's date is used.
        var savedAt: Date?
        struct Picture: Codable { var data: Data; var mimeType: String }
    }

    struct Draft: Identifiable {
        let id: String
        let text: String
        let images: [L06PostComposeImage]
        /// When it was saved, for the 草稿箱 row; nil when the phone does not say.
        var savedAt: Date? = nil

        /// The same text and the same pictures in the same order.
        func holds(text: String, images: [L06PostComposeImage]) -> Bool {
            self.text == text && self.images.map(\.data) == images.map(\.data)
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

    /// A draft id is a file name: letters, digits and `-` only.
    static func isValidID(_ id: String) -> Bool {
        !id.isEmpty && id.count <= 64 && id.unicodeScalars.allSatisfy { CharacterSet.alphanumerics.contains($0) && $0.isASCII || $0 == "-" }
    }

    private static func fileURL(_ id: String, _ account: Int, _ root: URL?) -> URL? {
        guard isValidID(id) else { return nil }
        return listURL(account, root)?.appendingPathComponent(id + ".json")
    }

    /// Atomic, with the protection of the earlier store (complete protection on iOS). False when nothing was written.
    private static func write(_ stored: Stored, to url: URL) -> Bool {
        do {
            let data = try JSONEncoder().encode(stored)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            #if os(iOS)
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            #else
            try data.write(to: url, options: [.atomic])
            #endif
            return true
        } catch {
            return false
        }
    }

    /// nil for a missing, damaged or empty file.
    private static func read(_ url: URL, id: String) -> Draft? {
        guard let data = try? Data(contentsOf: url), let stored = try? JSONDecoder().decode(Stored.self, from: data) else { return nil }
        let images = stored.images.prefix(L06PostComposeRules.maxPhotos).map { L06PostComposeImage(data: $0.data, mimeType: $0.mimeType) }
        guard !stored.text.isEmpty || !images.isEmpty else { return nil }
        let savedAt = stored.savedAt ?? (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
        return Draft(id: id, text: stored.text, images: Array(images), savedAt: savedAt)
    }

    /// The draft of earlier builds joins the list. It is removed only after its copy in the list was written and read
    /// back; a damaged one stays where it is and hides nothing.
    private static func adoptOld(_ account: Int, _ root: URL?) {
        guard let old = accountFolder(account, root)?.appendingPathComponent(oldFile),
              FileManager.default.fileExists(atPath: old.path),
              let target = fileURL(oldID, account, root) else { return }
        if !FileManager.default.fileExists(atPath: target.path) {
            guard let data = try? Data(contentsOf: old), var stored = try? JSONDecoder().decode(Stored.self, from: data) else { return }
            if stored.text.isEmpty, stored.images.isEmpty {
                try? FileManager.default.removeItem(at: old)
                return
            }
            if stored.savedAt == nil {
                stored.savedAt = (try? FileManager.default.attributesOfItem(atPath: old.path))?[.modificationDate] as? Date
            }
            guard write(stored, to: target), read(target, id: oldID) != nil else { return }
        }
        try? FileManager.default.removeItem(at: old)
    }

    // MARK: Reading

    /// Every readable draft of the account, newest first. A damaged file is left out; the others still show.
    static func list(account: Int, root: URL? = nil) -> [Draft] {
        adoptOld(account, root)
        guard let folder = listURL(account, root),
              let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return [] }
        let drafts = names.compactMap { name -> Draft? in
            guard name.hasSuffix(".json") else { return nil }
            let id = String(name.dropLast(5))
            guard isValidID(id) else { return nil }
            return read(folder.appendingPathComponent(name), id: id)
        }
        return drafts.sorted { a, b in
            let left = a.savedAt ?? .distantPast, right = b.savedAt ?? .distantPast
            return left == right ? a.id > b.id : left > right
        }
    }

    /// The newest draft: the one a fresh editor restores.
    static func newest(account: Int, root: URL? = nil) -> Draft? {
        list(account: account, root: root).first
    }

    static func draft(_ id: String, account: Int, root: URL? = nil) -> Draft? {
        adoptOld(account, root)
        guard let url = fileURL(id, account, root) else { return nil }
        return read(url, id: id)
    }

    // MARK: Writing

    /// Updates the draft `replacing` when it is still stored, else adds a new one. A new draft is refused at the limit
    /// (`overLimit`: the text of an account that left the page, which has nowhere else to go).
    static func save(text: String, images: [L06PostComposeImage], replacing: String? = nil, account: Int,
                     root: URL? = nil, now: Date = Date(), overLimit: Bool = false) -> Saved {
        let drafts = list(account: account, root: root)
        let id: String
        if let replacing, drafts.contains(where: { $0.id == replacing }) {
            id = replacing
        } else {
            guard overLimit || drafts.count < limit else { return .full }
            id = UUID().uuidString.lowercased()
        }
        guard let url = fileURL(id, account, root) else { return .failed }
        let stored = Stored(text: text, images: images.map { Stored.Picture(data: $0.data, mimeType: $0.mimeType) }, savedAt: now)
        return write(stored, to: url) ? .saved(id: id) : .failed
    }

    /// One draft (its trash button, or published / not kept).
    static func remove(_ id: String, account: Int, root: URL? = nil) {
        guard let url = fileURL(id, account, root) else { return }
        try? FileManager.default.removeItem(at: url)
        if id == oldID, let old = accountFolder(account, root)?.appendingPathComponent(oldFile) {
            try? FileManager.default.removeItem(at: old)
        }
    }

    /// Every draft of the account.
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

    /// Opening the editor: the newest draft comes back.
    mutating func restore(account: Int, root: URL? = nil) -> L06PostComposeDraftStore.Draft? {
        guard let draft = L06PostComposeDraftStore.newest(account: account, root: root) else { return nil }
        opened = draft.id
        return draft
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
        guard let picked = L06PostComposeDraftStore.draft(id, account: account, root: root) else { return .gone }
        if picked.holds(text: text, images: images) {
            opened = id
            return .same
        }
        if L06PostComposeRules.isDirty(text: text, photoCount: images.count) {
            // The editor's own draft, unless that is the picked one (its edited text then becomes a new draft).
            let own = opened == id ? nil : opened
            let unchanged = own.flatMap { L06PostComposeDraftStore.draft($0, account: account, root: root) }?.holds(text: text, images: images) ?? false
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
