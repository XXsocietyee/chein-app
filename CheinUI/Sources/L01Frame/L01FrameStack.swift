import Foundation

/// FRAME-STACK-29: one page of the frame's system stack. `index` is the page's place in `session.stack`, so a page id
/// that stands twice in the stack is two routes, and the same page at the same place stays the same route.
struct L01FrameRoute: Hashable, Sendable {
    let index: Int
    let id: String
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
}
