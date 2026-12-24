import Foundation

/// 我的收藏: the paging rule of one list (saved posts or saved themes). Pure; the page asks it which page to read and
/// hands it every answer.
///
/// - One read at a time: `begin()` gives a page only while nothing is being read, the list has not ended and the last
///   read did not fail (a failure waits for `retry()`).
/// - The loaded rows are the front of the server's list, in its order, each id once. The next unread row is therefore
///   the server's row number `ids.count` (from 0), and the page that holds it is `ids.count / size + 1`. After a removal
///   the server's list closes up, so the next read starts on the page that now holds the next unread row (it may be
///   the page just read); rows already shown come back and are dropped by id.
/// - The list ends at the server's total, at a page shorter than `size`, when the server says there is no more, or at
///   a full page with no new row (so a list that does not move cannot be read forever).
/// - An answer for another account (`scope`) is never merged: the page drops everything and reads from the start.
/// - A removal while a read is out makes that read's answer stale (it was asked before the list closed up).
/// - An answer that adds no visible row (every new row is by a blocked person or was just removed from 收藏) while
///   the server has more reads on by itself (`follow`): no card appears, so no `.onAppear` would ask again. At most
///   `ownReads` such reads in a row; then 加载更多 waits for a tap (`waitsForTap`, `tapMore()`).
struct L02SavedPaging: Equatable {
    /// What an answer did.
    enum Answer: Equatable {
        /// The rows to add at the end, in the server's order (only ids not shown yet).
        case added([String])
        /// Not the read that is out (a removal or a reset came in between): nothing changes.
        case stale
        /// The answer is for another account: drop everything and read again from the first page.
        case accountChanged
    }

    /// What the page does after an answer (`follow`).
    enum Follow: Equatable {
        /// Nothing by itself: a row showed, the list ended, the answer was stale or for another account.
        case wait
        /// No visible row and the server has more: read the next page now.
        case readOn
        /// `ownReads` reads in a row showed nothing: the end of the list offers 加载更多.
        case offerMore
    }

    /// Reads the page starts by itself in a row before 加载更多 waits for a tap.
    static let ownReads = 5

    /// The decision after an answer. `visible`: the new rows that show after every filter of the page; `ended`: the
    /// list after the answer; `readsInARow`: reads already started by themselves since the last visible row.
    static func follow(_ answer: Answer, visible: Int, ended: Bool, readsInARow: Int) -> Follow {
        guard case .added = answer else { return .wait }
        if visible > 0 || ended { return .wait }
        return readsInARow < ownReads ? .readOn : .offerMore
    }

    let size: Int
    let scope: String
    private(set) var ids: [String]
    private(set) var ended: Bool
    private(set) var failed = false
    /// The page being read, nil when none is out.
    private(set) var reading: Int?
    private var total: Int?
    /// Reads started by themselves since the last visible row (`follow`).
    private(set) var readsInARow = 0
    /// 加载更多 is shown and `begin()` waits for `tapMore()`.
    private(set) var waitsForTap = false
    /// The read that is out. Never reused, so an answer to an older paging (before a refresh) is never taken.
    private var ticket = UUID()

    /// The first page as `saved()` read it. `total`: the server's count when it sent one; `more`: the server's own
    /// "there is more" when it sent one.
    init(size: Int, scope: String, first ids: [String], total: Int? = nil, more: Bool? = nil) {
        self.size = max(1, size)
        self.scope = scope
        var seen = Set<String>()
        self.ids = ids.filter { seen.insert($0).inserted }
        self.total = total
        self.ended = false
        self.ended = Self.ends(count: self.ids.count, rows: ids.count, size: self.size, total: total, more: more, fresh: self.ids.count)
    }

    var hasMore: Bool { !ended }

    /// With no row on screen (the last one was removed) the page may say the list is empty only once it has ended;
    /// before that it reads on (`resumeWhenNothingShows`) and shows the loading row.
    var showsEmpty: Bool { ended }

    /// No row is on screen but the list has not ended: forget a failed read so the next `begin()` reads on.
    mutating func resumeWhenNothingShows() {
        guard !ended else { return }
        failed = false
    }

    /// The page that holds the next unread row.
    var nextPage: Int { ids.count / size + 1 }

    /// The page to read now, or nil (a read is out, the list has ended, or the last read failed).
    mutating func begin() -> (page: Int, ticket: UUID)? {
        guard reading == nil, !ended, !failed, !waitsForTap else { return nil }
        ticket = UUID()
        reading = nextPage
        return (nextPage, ticket)
    }

    /// What to do after `answer` (from `receive`), with `visible` new rows on screen; keeps the count of reads in a row.
    mutating func note(_ answer: Answer, visible: Int) -> Follow {
        let next = Self.follow(answer, visible: visible, ended: ended, readsInARow: readsInARow)
        switch next {
        case .readOn: readsInARow += 1
        case .offerMore: waitsForTap = true
        case .wait: if case .added = answer { readsInARow = 0 }
        }
        return next
    }

    /// A tap on 加载更多, or the tab shown again: the count starts over and the next `begin()` reads.
    mutating func tapMore() {
        readsInARow = 0
        waitsForTap = false
    }

    /// The answer to the read `ticket`. `rows`: the ids the page sent, in order; `total`, `more` as in `init`.
    mutating func receive(ticket: UUID, scope: String, rows: [String], total: Int? = nil, more: Bool? = nil) -> Answer {
        guard reading != nil, ticket == self.ticket else { return .stale }
        reading = nil
        guard scope == self.scope else { return .accountChanged }
        var known = Set(ids)
        let fresh = rows.filter { known.insert($0).inserted }
        ids += fresh
        if let total { self.total = total }
        ended = Self.ends(count: ids.count, rows: rows.count, size: size, total: self.total, more: more, fresh: fresh.count)
        return .added(fresh)
    }

    /// The read `ticket` failed: the rows stay, one 加载失败 row offers 重试.
    mutating func fail(ticket: UUID) {
        guard reading != nil, ticket == self.ticket else { return }
        reading = nil
        failed = true
    }

    /// 重试 after a failed read; the next `begin()` asks for the same page again.
    mutating func retry() {
        failed = false
    }

    /// The server removed `id` (取消收藏 confirmed). The list closes up; a read that is out is stale. True when a read
    /// was dropped: the page asks again (`begin()`), now for the page that holds the next unread row.
    @discardableResult
    mutating func removed(_ id: String) -> Bool {
        guard let index = ids.firstIndex(of: id) else { return false }
        ids.remove(at: index)
        if let total { self.total = max(0, total - 1) }
        guard reading != nil else { return false }
        reading = nil
        ticket = UUID()
        return true
    }

    private static func ends(count: Int, rows: Int, size: Int, total: Int?, more: Bool?, fresh: Int) -> Bool {
        if let total, count >= total { return true }
        if rows < size { return true }
        if more == false { return true }
        return fresh == 0
    }
}
