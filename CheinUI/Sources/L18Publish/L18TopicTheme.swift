import Foundation

// publish-topic theme settings beyond the route's rows. The page keeps only the values the author set
// (`L18TopicThemeEdits`, nil = untouched); the provider changes a stored value only when the page set one and it
// differs from what is stored. `L18TopicStoredTheme` is what the page can show of the stored route.

/// 通关条件: every stop, or at least `count` stops (`completeRuleJson.nodeCompletion`). City routes only.
public struct L18TopicClearRule: Codable, Sendable, Equatable {
    public var all: Bool
    /// Stops needed when `all` is false (at least 1).
    public var count: Int

    public init(all: Bool, count: Int = 0) {
        self.all = all
        self.count = all ? 0 : max(1, count)
    }

    public static let everyStop = L18TopicClearRule(all: true)
}

/// The theme values the author changed on the page. Kept inside the page form (`L18TopicForm.archive`).
public struct L18TopicThemeEdits: Codable, Sendable, Equatable {
    public var clearRule: L18TopicClearRule?

    public init(clearRule: L18TopicClearRule? = nil) {
        self.clearRule = clearRule
    }

    public var isEmpty: Bool { clearRule == nil }
}

/// What the page can show of the stored route's theme values. Nil: the stored value is not one the page can show,
/// and its control is hidden (the stored value stays as it is).
public struct L18TopicStoredTheme: Sendable, Equatable {
    public var clearRule: L18TopicClearRule?

    public init(clearRule: L18TopicClearRule?) {
        self.clearRule = clearRule
    }

    /// A new route: the editor's own defaults.
    public static let newRoute = L18TopicStoredTheme(clearRule: .everyStop)
    /// Nothing read: every control is hidden.
    public static let unknown = L18TopicStoredTheme(clearRule: nil)
}

enum L18TopicThemeRules {
    /// The rule the page shows: the author's own choice, else the stored one.
    static func clearRule(_ edits: L18TopicThemeEdits?, stored: L18TopicStoredTheme) -> L18TopicClearRule? {
        guard stored.clearRule != nil else { return nil }
        return edits?.clearRule ?? stored.clearRule
    }

    /// The stops a 至少完成 rule can ask for (1 to the route's stop count).
    static func countRange(totalStops: Int) -> ClosedRange<Int> { 1...max(1, totalStops) }

    /// Switching to 至少完成: all stops but one, at least 1.
    static func firstCount(totalStops: Int) -> Int { max(1, totalStops - 1) }
}
