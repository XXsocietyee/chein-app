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
                // QA-290: a DEBUG `--open-page id?state=…` / `chein://page/id?state=…` opens the page in that state.
                if let state = request.params["state"], !state.isEmpty { session.setState(request.page, state) }
                session.open(request.page, params: request.params)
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
