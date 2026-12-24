import CheinDesign
import Foundation

/// What a pull to refresh keeps on the club office pages.
///
/// A choice (成员, 转让对象, 主题) is kept by its id, never by its place in the list: a read may come back in another
/// order or without the chosen person. A failed read keeps the page when something is on screen, unless the server
/// refused (no permission, record gone, no club to read): that still changes the page.
enum L09RefreshKeep {
    /// The new position of the chosen id, or -1 when the id is gone (or nothing was chosen).
    static func index(of id: Int?, in ids: [Int]) -> Int {
        guard let id else { return -1 }
        return ids.firstIndex(of: id) ?? -1
    }

    /// The id at `index`, nil when the position is empty.
    static func id(at index: Int, in ids: [Int]) -> Int? {
        ids.indices.contains(index) ? ids[index] : nil
    }

    /// 主题: the chosen theme by id; when it is gone, the first theme, and only while the form is untouched (nil: the
    /// form keeps nothing it could send to another theme, and the page asks for a new choice). A touched form without a
    /// theme stays without one, however often the list is read again.
    static func topicIndex(of id: Int?, in ids: [Int], untouched: Bool) -> Int? {
        if let id, let index = ids.firstIndex(of: id) { return index }
        guard !ids.isEmpty, untouched else { return nil }
        return 0
    }

    /// 负责人: a chosen member (not the owner default, nil) who is no longer in the list.
    static func leadLeft(chosen: Int?, in ids: [Int?]) -> Bool {
        guard let chosen else { return false }
        return !ids.contains(chosen)
    }

    /// The failures that are the server's answer about this page, not a lost connection.
    static func isRefusal(_ message: String) -> Bool {
        [L09LoadMessage.noPermission, L09LoadMessage.missingParam, L09CheckinMessage.missing].contains(message)
    }

    /// A failed read while content is on screen: keep it (and say 刷新失败，请重试) unless the server refused.
    static func keepsPage(_ message: String, shown: Bool) -> Bool {
        shown && !isRefusal(message)
    }

    static let failed = CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")
}

/// 客户 · 标签与备注: the back asks 放弃修改？ only while the draft differs from the saved record.
enum L09LeaveQuestion {
    static func changed(draftTags: [String], draftRemark: String, tags: [String], remark: String) -> Bool {
        let trimmed: String = draftRemark.trimmingCharacters(in: .whitespacesAndNewlines)
        return draftTags != tags || trimmed != remark
    }

    static func asks(editing: Bool, changed: Bool) -> Bool {
        editing && changed
    }
}
