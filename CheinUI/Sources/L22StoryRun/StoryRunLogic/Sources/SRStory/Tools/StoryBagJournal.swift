import Foundation

/// One delivered line. The reader supplies the preceding *visible* paragraph, never the rest of the chapter.
public struct StoryBagLine: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let chapterId: String, chapterName: String, castId: String
    public let text: String, precedingLine: String, replies: [String]
    public fileprivate(set) var playerReply: String?

    public init?(key: String, chapterId: String, chapterName: String, speaker: String, content: String,
                 precedingLine: String = "", replies: [String] = []) {
        let trim = { (s: String) in s.trimmingCharacters(in: .whitespacesAndNewlines) }
        let line = trim(content)
        guard !line.isEmpty, !speaker.isEmpty, !chapterId.isEmpty else { return nil }
        self.chapterId = chapterId
        self.chapterName = trim(chapterName)
        self.castId = speaker
        self.text = line
        self.precedingLine = trim(precedingLine)
        let local = key.isEmpty ? speaker + ":" + String(decoding: line.utf16.prefix(16), as: UTF16.self) : key
        id = "\(chapterId.utf8.count):\(chapterId):\(local)"
        var seen = Set<String>()
        self.replies = replies.filter { seen.insert($0).inserted }.prefix(3).map(trim).filter { !$0.isEmpty }
    }
}

public struct StoryBagJournal: Codable, Equatable, Sendable {
    public struct Chapter: Identifiable, Equatable, Sendable {
        public let id: String, name: String
        public fileprivate(set) var items: [StoryBagLine]
    }

    public private(set) var conversations: [StoryBagLine] = []
    public private(set) var unreadEntryIds = Set<String>()
    // On resuming, undelivered banners become dots. Never replay them.
    public private(set) var pending: [String] = []
    private enum CodingKeys: CodingKey { case conversations, unreadEntryIds }

    public init() {}
    public var badge: Int { unreadEntryIds.subtracting(pending).count }
    public var active: StoryBagLine? { conversations.first { $0.id == pending.first } }
    public func met(_ id: String) -> Bool { conversations.contains { $0.castId == id } }
    public func unread(_ id: String) -> Int {
        conversations.filter { $0.castId == id && unreadEntryIds.contains($0.id) }.count
    }
    public func chapters(_ id: String) -> [Chapter] {
        var groups: [Chapter] = []
        for line in conversations where line.castId == id {
            if let index = groups.firstIndex(where: { $0.id == line.chapterId }) {
                groups[index].items.append(line)
            } else {
                groups.append(Chapter(id: line.chapterId, name: line.chapterName, items: [line]))
            }
        }
        return groups
    }
    public func nextReply(_ id: String) -> StoryBagLine? {
        chapters(id).lazy.flatMap(\.items).first { !$0.replies.isEmpty && $0.playerReply == nil }
    }

    public mutating func receive(_ line: StoryBagLine, readOnly: Bool, carol: Bool) {
        guard !carol, !readOnly, !conversations.contains(where: { $0.id == line.id }) else { return }
        conversations.append(line)
        unreadEntryIds.insert(line.id)
        pending.append(line.id)
    }

    /// The server assigns a session at the first roll. An existing receipt wins over the local copy.
    public mutating func adoptBeforeRoll(_ early: StoryBagJournal) {
        for line in early.conversations where !conversations.contains(where: { $0.id == line.id }) {
            conversations.append(line)
            if early.unreadEntryIds.contains(line.id) { unreadEntryIds.insert(line.id) }
        }
    }

    public mutating func land(_ id: String) {
        if pending.first == id { pending.removeFirst() }
    }

    public mutating func readLog(_ id: String) {
        let read = Set(conversations.filter { $0.castId == id }.map(\.id))
        unreadEntryIds.subtract(read)
        pending.removeAll(where: read.contains)
    }

    @discardableResult public mutating func reply(to id: String, text: String) -> Bool {
        guard let index = conversations.firstIndex(where: { $0.id == id }),
              let line = nextReply(conversations[index].castId), line.id == id,
              line.replies.prefix(3).contains(text), !unreadEntryIds.contains(id) else { return false }
        conversations[index].playerReply = text
        return true
    }
}

extension StoryToolsPerson {
    public struct Clue: Equatable, Sendable {
        public let text: String
        public let chapterId: String?
        public init(text: String, chapterId: String? = nil) {
            self.text = text.trimmingCharacters(in: .whitespacesAndNewlines)
            self.chapterId = chapterId
        }
    }

    public func background(in journal: StoryBagJournal, reached: Set<String>) -> [String] {
        guard journal.met(id) else { return [] }
        let open = reached.union(journal.conversations.map(\.chapterId))
        var seen = Set<String>()
        return clues.prefix(6).compactMap { clue in
            guard redacted || open.contains(clue.chapterId ?? "") || (clue.chapterId ?? "").isEmpty,
                  !clue.text.isEmpty, seen.insert(clue.text).inserted else { return nil }
            return clue.text
        }
    }
}

extension StoryToolsRead {
    public var roster: [StoryToolsPerson] { isCarol ? [] : Array(people.prefix(6)) }
    public var reachedChapters: Set<String> {
        var reached = completedChapters
        reached.formUnion(stops.filter(\.done).map(\.chapterID))
        if let chapterID { reached.insert(chapterID) }
        return reached
    }
    public var journalScope: String {
        let session = run?.sessionId ?? sessionID ?? ""
        return "\(scope.utf8.count):\(scope):\(session)"
    }
}
