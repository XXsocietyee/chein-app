/// A number with its English noun: "1 member", "2 members". Chinese needs no plural.
public func cheinCount(_ count: Int, _ one: String, _ many: String) -> String {
    "\(count) \(count == 1 ? one : many)"
}
