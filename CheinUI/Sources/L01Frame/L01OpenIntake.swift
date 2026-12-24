import CheinRoute
import SwiftUI

/// Opens the host's `cheinOpenRequest` once, after the shell has booted, so a cold-launch link is not
/// overwritten by the boot page.
struct L01OpenIntake: ViewModifier {
    @Environment(\.cheinOpenRequest) private var request
    @Environment(\.cheinFrameOpen) private var outerFrame
    @ObservedObject var session: L01Session

    func body(content: Content) -> some View {
        content
            .task(id: request?.id) {
                // QA-195: once per process, not once per shell. A shell nested in a lane (设置 › 登录 resolved the frame's
                // 登录 page) used to replay the stale cold-launch 活动详情 over 登录 on every tap.
                guard outerFrame == nil, let request, request.consume() else { return }
                session.closeSheets()
                // sys-spotlight: `openOver` only says how to open the page (a theme from iPhone search opens over the
                // theme list); it is read here and is neither compared nor handed to the page.
                let (params, openOver) = L01OpenPlacement.split(request.params)
                // sys-shortcuts (review of #780): the page already on screen stays; the same page deeper is gone back to.
                let placement = L01OpenPlacement.decide(stack: session.stack, rootID: session.rootID,
                                                        entryParams: session.entries.map(\.params),
                                                        rootParams: session.params[session.rootID] ?? [:],
                                                        page: request.page, requested: params)
                L01OpenPlacement.carryOut(placement, page: request.page, params: params, openOver: openOver, on: session)
            }
            // The outermost shell owns frame pages for every lane inside it; a nested shell keeps the outer one.
            .environment(\.cheinFrameOpen, outerFrame ?? frameOpen)
    }

    private var frameOpen: @MainActor @Sendable (String) -> Void {
        { [weak session = self.session] id in
            guard let session else { return }
            session.closeSheets()
            session.open(id)
        }
    }
}

extension L01OpenPlacement {
    /// Carries out `decide`'s answer on the session.
    /// QA-290: a DEBUG `--open-page id?state=…` / `chein://page/id?state=…` opens the page in that state. Going back,
    /// the state goes to the copy that is on top after the pops; a new page takes it from the per-id value, which
    /// `open` copies into its entry, so a copy of the same page lower down never changes.
    @MainActor
    static func carryOut(_ placement: L01OpenPlacement, page: String, params: [String: String], openOver: String?,
                         on session: L01Session) {
        let state = params["state"].flatMap { $0.isEmpty ? nil : $0 }
        switch placement {
        case .stay:
            return
        case .back(let index):
            while session.stack.count > index + 1 { session.back() }
            if let state { session.setState(page, state) }
        case .open:
            if let state { session.states[page] = state }
            if page == "topic-detail", openOver == "topic-list", session.stack.last != "topic-list" {
                session.open("topic-list")
            }
            session.open(page, params: params)
        }
    }
}

/// sys-shortcuts (review of #780): where an open request from outside the shell (Siri, a control, a link) lands.
/// `L01Session.open` always appends, so a request for the page already on screen (我的队伍 while the game runs)
/// put a second copy on top. Pure, so each case is tested without a session.
enum L01OpenPlacement: Equatable {
    /// The page is on top with every requested param: the app coming forward is enough.
    case stay
    /// The same page with the same params is deeper in the stack: go back to that index.
    case back(to: Int)
    /// Anything else: open as before.
    case open

    /// sys-spotlight: the request's params without `openOver`, and `openOver` itself (how to open, not what).
    static func split(_ requested: [String: String]) -> (params: [String: String], openOver: String?) {
        var params = requested
        let openOver = params.removeValue(forKey: "openOver")
        return (params, openOver)
    }

    /// `entryParams` are the params of each page on the stack, entry by entry (`L01Session.entries`, in step with
    /// `stack`), so a page that is open twice is compared with its own values; `rootParams` are the tab page's.
    /// `requested` never holds `openOver` (`split` takes it out first; it is dropped here too, so it can never be compared).
    static func decide(stack: [String], rootID: String, entryParams: [[String: String]], rootParams: [String: String] = [:],
                       page: String, requested: [String: String]) -> L01OpenPlacement {
        let compared = split(requested).params
        func matches(_ id: String, _ current: [String: String]) -> Bool {
            id == page && compared.allSatisfy { current[$0.key] == $0.value }
        }
        func entry(_ index: Int) -> [String: String] { entryParams.indices.contains(index) ? entryParams[index] : [:] }
        if let top = stack.indices.last {
            if matches(stack[top], entry(top)) { return .stay }
        } else if matches(rootID, rootParams) {
            return .stay
        }
        if let index = stack.indices.dropLast().last(where: { matches(stack[$0], entry($0)) }) { return .back(to: index) }
        return .open
    }
}
