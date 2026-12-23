import Foundation

/// Unsent story work on this phone, moved to the account that was kept when two accounts became one. The server cannot
/// see it, so an account whose only content is a draft on this phone can be the one that is closed.
///
/// Application Support, one folder per account id:
/// - `Studio2Drafts/<account>/<draft>.json` and `<draft>-media/`
/// - `Studio2Results/<account>/<draft>.json`
/// - `Studio2Site/<account>/<draft>/`
/// - `PostComposeDrafts/<account>/drafts/<draft>.json`: the post drafts, and `draft.json` of earlier builds
public enum JoinedAccountLocalWork {
    public static let folders = ["Studio2Drafts", "Studio2Results", "Studio2Site"]
    private static let suffixes = [".json", "-media"]
    private static let postFolder = "PostComposeDrafts", postList = "drafts", postOldDraft = "draft.json", postOldID = "earlier"

    /// Nothing is ever overwritten or deleted. A file that cannot be moved stays where it was; false when that happened.
    @discardableResult
    public static func move(from old: Int, to kept: Int, root: URL? = nil) -> Bool {
        let files = FileManager.default
        guard old > 0, kept > 0, old != kept,
              let base = root ?? files.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return false }
        var entries: [(folder: String, name: String, draft: String, suffix: String)] = []
        for folder in folders {
            for name in (try? files.contentsOfDirectory(atPath: url(base, folder, old).path)) ?? [] {
                let suffix = suffixes.first { name.hasSuffix($0) } ?? ""
                entries.append((folder, name, String(name.dropLast(suffix.count)), suffix))
            }
        }
        var moved = true
        for (draft, parts) in Dictionary(grouping: entries, by: \.draft) {
            // Every part of one draft keeps the same name, so its pictures, plans and checks still belong to it.
            let target = freeName(draft, old: old) { name in
                folders.contains { folder in
                    (suffixes + [""]).contains { files.fileExists(atPath: url(base, folder, kept).appendingPathComponent(name + $0).path) }
                }
            }
            for part in parts {
                let source = url(base, part.folder, old).appendingPathComponent(part.name)
                let folder = url(base, part.folder, kept), destination = folder.appendingPathComponent(target + part.suffix)
                do {
                    try files.createDirectory(at: folder, withIntermediateDirectories: true)
                    // Door photos stay out of backups; the folder made here needs the mark `Studio2SiteStore` sets.
                    if part.folder == "Studio2Site" { try excludeFromBackup(folder) }
                    // The id first: a draft that cannot be read must not arrive with the id of the other one.
                    if target != draft, part.folder == "Studio2Drafts", part.suffix == ".json" { try rename(source, to: target) }
                    try files.moveItem(at: source, to: destination)
                } catch { moved = false }
            }
        }
        // Post drafts: every one joins the kept account's list, under a free name (the name is the draft's id).
        let posts = url(base, postFolder, kept).appendingPathComponent(postList, isDirectory: true)
        var postSources: [(source: URL, name: String)] = []
        let oldList = url(base, postFolder, old).appendingPathComponent(postList, isDirectory: true)
        for name in (try? files.contentsOfDirectory(atPath: oldList.path)) ?? [] where name.hasSuffix(".json") {
            postSources.append((oldList.appendingPathComponent(name), String(name.dropLast(5))))
        }
        let oldDraft = url(base, postFolder, old).appendingPathComponent(postOldDraft)
        if files.fileExists(atPath: oldDraft.path) { postSources.append((oldDraft, "\(postOldID)-\(old)")) }
        // `earlier` is where the kept account's own `draft.json` goes when it is first read.
        let keptOld = files.fileExists(atPath: url(base, postFolder, kept).appendingPathComponent(postOldDraft).path)
        for post in postSources {
            let target = freeName(post.name, old: old) { name in
                (keptOld && name == postOldID) || files.fileExists(atPath: posts.appendingPathComponent(name + ".json").path)
            }
            do {
                try files.createDirectory(at: posts, withIntermediateDirectories: true)
                try files.moveItem(at: post.source, to: posts.appendingPathComponent(target + ".json"))
            } catch { moved = false }
        }
        return moved
    }

    private static func url(_ base: URL, _ folder: String, _ account: Int) -> URL {
        base.appendingPathComponent(folder, isDirectory: true).appendingPathComponent(String(account), isDirectory: true)
    }

    private static func freeName(_ draft: String, old: Int, taken: (String) -> Bool) -> String {
        var name = draft, round = 1
        while taken(name) {
            name = "\(draft)-\(old)" + (round == 1 ? "" : "-\(round)")
            round += 1
        }
        return name
    }

    private static func excludeFromBackup(_ folder: URL) throws {
        #if !os(Linux)
        var folder = folder, values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
        #endif
    }

    /// A draft is saved under the id inside it, so a renamed file needs the new id or the next save would replace the other draft.
    private static func rename(_ file: URL, to id: String) throws {
        guard var draft = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any] else { throw CocoaError(.fileReadCorruptFile) }
        draft["id"] = id
        try JSONSerialization.data(withJSONObject: draft).write(to: file, options: .atomic)
    }
}
