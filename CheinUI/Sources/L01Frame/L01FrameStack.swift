import SwiftUI

/// FRAME-STACK-29: one page of the frame's system stack. `index` is the page's place in `session.stack`, so a page id
/// that stands twice in the stack is two routes, and the same page at the same place stays the same route.
struct L01FrameRoute: Hashable, Sendable {
    let index: Int
    let id: String
}

/// One page on the stack with its own link params and state. The per-id maps (`L01Session.params` / `states`) hold
/// the last push of each page id; when the same page is open twice (member A, then a notification opens member B),
/// the lower page keeps A here, so it does not take B's values while it is covered and back shows A again.
struct L01StackEntry: Equatable, Sendable {
    let id: String
    var params: [String: String]
    var state: String
}

/// How `session.stack` (the truth) maps onto the system stack the frame shows (`CheinLaneStack`): the stack's root page
/// and the pushed path. Pure, so it is tested without a view.
enum L01FrameStack {
    /// The index in `session.stack` of the first page that is a system push.
    /// The app's frame, and a hosted frame that hosts a root (QA-349): the tab page is the root, every page is a push.
    /// A hosted frame on a page: its first page is the root (the stack around it pushed that one), the rest are pushes.
    static func firstPushed(stack: [String], hosted: Bool, hostsRoot: Bool) -> Int {
        hosted && !hostsRoot && !stack.isEmpty ? 1 : 0
    }

    /// The root page of the system stack.
    static func root(stack: [String], rootID: String, hosted: Bool, hostsRoot: Bool) -> String {
        firstPushed(stack: stack, hosted: hosted, hostsRoot: hostsRoot) == 0 ? rootID : stack[0]
    }

    /// The pushed path of the system stack.
    static func path(stack: [String], hosted: Bool, hostsRoot: Bool) -> [L01FrameRoute] {
        let first = firstPushed(stack: stack, hosted: hosted, hostsRoot: hostsRoot)
        return stack.indices.dropFirst(first).map { L01FrameRoute(index: $0, id: stack[$0]) }
    }

    /// The system wrote `next` into the path (back button, edge swipe, long press on back): how many pages leave the
    /// top of `session.stack`. Only a pop counts; a path that is not a front part of the shown one changes nothing.
    static func popCount(stack: [String], hosted: Bool, hostsRoot: Bool, next: [L01FrameRoute]) -> Int {
        let shown = path(stack: stack, hosted: hosted, hostsRoot: hostsRoot)
        guard next.count < shown.count, Array(shown.prefix(next.count)) == next else { return 0 }
        return shown.count - next.count
    }

    /// The entries for a new `stack`: the front part whose ids still match keeps its own values; pages added on top
    /// take the per-id values of their push (`open` writes them before it appends).
    /// `left`: entries that left the stack, by their route. A closing page is still drawn while it slides out, so it
    /// keeps reading its values there until a page takes that same route again. Merged, never replaced: several pops
    /// can land in one update, and a pop can be followed by an `open` at once.
    static func fit(_ entries: [L01StackEntry], to stack: [String], params: [String: [String: String]],
                    states: [String: String], left: [L01FrameRoute: L01StackEntry]) -> (entries: [L01StackEntry], left: [L01FrameRoute: L01StackEntry]) {
        var kept = 0
        while kept < entries.count, kept < stack.count, entries[kept].id == stack[kept] { kept += 1 }
        var gone = left
        for index in entries.indices.dropFirst(kept) {
            gone[L01FrameRoute(index: index, id: entries[index].id)] = entries[index]
        }
        let added = stack.indices.dropFirst(kept).map { index in
            L01StackEntry(id: stack[index], params: params[stack[index]] ?? [:], state: states[stack[index]] ?? "normal")
        }
        for (offset, entry) in added.enumerated() {
            gone.removeValue(forKey: L01FrameRoute(index: kept + offset, id: entry.id))
        }
        return (Array(entries.prefix(kept)) + added, gone)
    }

    /// The values of the page at `index` with `id`: its entry when the stack still holds that page there; the entry
    /// that left that route (a page sliding out); the per-id values. A page replaced at the same index never reads its
    /// successor's values, because the id must match.
    static func entry(at index: Int, id: String, entries: [L01StackEntry], left: [L01FrameRoute: L01StackEntry],
                      params: [String: [String: String]], states: [String: String]) -> L01StackEntry {
        if entries.indices.contains(index), entries[index].id == id { return entries[index] }
        if let gone = left[L01FrameRoute(index: index, id: id)] { return gone }
        return L01StackEntry(id: id, params: params[id] ?? [:], state: states[id] ?? "normal")
    }
}

extension EnvironmentValues {
    /// The stack entry of the frame page around this view (`L01StackEntry`, by its index in `session.stack`); nil on a
    /// tab page. Set on every page of the frame, so a frame hosted inside a page never reads the outer frame's entry.
    @Entry var l01StackIndex: Int? = nil
}
