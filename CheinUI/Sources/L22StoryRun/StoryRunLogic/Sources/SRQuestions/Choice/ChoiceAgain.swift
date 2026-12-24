import Foundation

/// 坏掉的几项什么时候复原。照小程序 q-shell/machine.js：
/// 答错以后接着做，坏掉的一直坏着（update 里同一道题不重开）；只有这一题结束以后又从头来，
/// 或者换了一道题（keyOf 变了、open 走 reset），才全部复原。
public enum QZChoiceAgain {
    /// 「重新来过」：刚才已经结束了，现在又能做。
    public static func clears(from: QZSession.Phase?, to: QZSession.Phase) -> Bool {
        guard let from, from.isOver else { return false }
        return !to.isOver
    }
    /// 换了一道题。只改了提示、认下的步数不算。
    public static func isAnother(_ old: QZQuestion, _ new: QZQuestion) -> Bool { old.id != new.id || old.body != new.body || old.isMulti != new.isMulti }
}
