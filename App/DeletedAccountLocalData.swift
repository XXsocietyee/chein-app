import CheinRoute
import Foundation
import L05Journey
import L09ClubOffice

/// What the new pages keep on the phone for an account, removed when its deletion is accepted or completed.
/// A deletion ends the session through `AppSession.expireIfMatching`, which keeps unsent work for a player who signs in
/// again, so the clean-up in `AppSession.logout()` does not run then.
enum DeletedAccountLocalData {
    /// Per-account folders under Application Support: story drafts with their pictures (`Studio2DraftStore`), re-test
    /// plans (`Studio2ResultsPlanStore`), place checks with their photos (`Studio2SiteStore`).
    static let studioFolders = ["Studio2Drafts", "Studio2Results", "Studio2Site"]

    /// The copies no other member may see: sign-out, account deletion and a changed member (`AppSession.forgetMember`).
    @MainActor static func clearCaches(defaults: UserDefaults = .standard) {
        MyDataCopyCleanup.purge()
        PlayNodesFileCache.shared.removeAll()
        QuestCertLabels.clearAll(defaults: defaults)
        LeadGroupOutboxStore.clearAll(defaults: defaults)
    }

    @MainActor static func remove(_ accountID: Int, root: URL? = nil, defaults: UserDefaults = .standard) {
        clearCaches(defaults: defaults)
        guard let base = root ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        for name in studioFolders { try? FileManager.default.removeItem(at: folder(name, accountID, in: base)) }
    }

    /// Phone linking closed one account and kept the other. Stories that exist only on this phone go to the kept account,
    /// because nobody can open the closed one's folder again. A story whose id is taken there gets a new id, so both stay.
    /// Whatever cannot be moved is left where it is.
    @MainActor static func moveStories(from closed: Int, to kept: Int, root: URL? = nil) {
        let files = FileManager.default
        guard closed != kept, let base = root ?? files.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        /// One story: its draft, the draft's pictures, its re-test plans, its place checks.
        func parts(_ id: String, _ account: Int) -> [URL] {
            let folders = studioFolders.map { folder($0, account, in: base) }
            return [folders[0].appendingPathComponent(id + ".json"), folders[0].appendingPathComponent(id + "-media"),
                    folders[1].appendingPathComponent(id + ".json"), folders[2].appendingPathComponent(id)]
        }
        var ids: Set<String> = []
        for (index, name) in studioFolders.enumerated() {
            for item in (try? files.contentsOfDirectory(atPath: folder(name, closed, in: base).path)) ?? [] {
                if index < 2, item.hasSuffix(".json") { ids.insert(String(item.dropLast(5))) }
                if index == 0, item.hasSuffix("-media") { ids.insert(String(item.dropLast(6))) }
                if index == 2 { ids.insert(item) }
            }
        }
        for id in ids.sorted() {
            var sources = parts(id, closed), targets = parts(id, kept)
            if targets.contains(where: { files.fileExists(atPath: $0.path) }) {
                // The id is also inside the draft, and the editor saves under that one.
                let fresh = UUID().uuidString
                targets = parts(fresh, kept)
                guard let data = try? Data(contentsOf: sources[0]), var draft = try? JSONDecoder().decode(Studio2Draft.self, from: data) else { continue }
                draft.id = fresh
                try? files.createDirectory(at: targets[0].deletingLastPathComponent(), withIntermediateDirectories: true)
                guard let renamed = try? JSONEncoder().encode(draft), (try? renamed.write(to: targets[0], options: .atomic)) != nil else { continue }
                try? files.removeItem(at: sources.removeFirst())
                targets.removeFirst()
            }
            for (source, target) in zip(sources, targets) where files.fileExists(atPath: source.path) {
                try? files.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? files.moveItem(at: source, to: target)
            }
        }
        // `Studio2SiteStore` keeps door photos out of backups; a folder made here needs the same mark.
        var site = folder(studioFolders[2], kept, in: base), values = URLResourceValues()
        values.isExcludedFromBackup = true
        if files.fileExists(atPath: site.path) { try? site.setResourceValues(values) }
        for name in studioFolders {
            let old = folder(name, closed, in: base)
            if (try? files.contentsOfDirectory(atPath: old.path))?.isEmpty == true { try? files.removeItem(at: old) }
        }
    }

    private static func folder(_ name: String, _ accountID: Int, in base: URL) -> URL {
        base.appendingPathComponent(name, isDirectory: true).appendingPathComponent(String(accountID), isDirectory: true)
    }
}
