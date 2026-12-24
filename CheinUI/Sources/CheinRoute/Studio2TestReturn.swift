import Foundation

/// studio2-test → studio2-editor: the chapter the author picked on the test report (编辑 on a 待完善 row). The test sets
/// it and pops back to the editor that opened it; that editor takes it once when the test is gone and opens the chapter.
/// One value, read once, so a draft never gets a second editor on the stack. Set and read on the main thread only
/// (taps and view updates), like `CheinRoute.owns`.
public enum Studio2TestReturn {
    nonisolated(unsafe) private static var pending: (draftID: String, chapterID: String)?

    public static func set(draftID: String, chapterID: String) {
        pending = (draftID, chapterID)
    }

    /// The chapter for `draftID`, once. A value left for another draft is dropped.
    public static func take(draftID: String) -> String? {
        guard let value = pending else { return nil }
        pending = nil
        return value.draftID == draftID ? value.chapterID : nil
    }

    /// Drops a value nobody took (a test opened again before an editor came back on screen).
    public static func clear() {
        pending = nil
    }
}
