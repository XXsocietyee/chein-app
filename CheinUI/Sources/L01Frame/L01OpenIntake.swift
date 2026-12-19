import CheinDesign
import CheinRoute
import SwiftUI

/// Opens the host's `cheinOpenRequest` once, after the shell has booted, so a cold-launch link is not
/// overwritten by the boot page.
struct L01OpenIntake: ViewModifier {
    @Environment(\.cheinOpenRequest) private var request
    @ObservedObject var session: L01Session
    @State private var opened: UUID?

    func body(content: Content) -> some View {
        content.task(id: request?.id) {
            guard let request, request.id != opened else { return }
            opened = request.id
            session.closeSheets()
            session.open(request.page, params: request.params)
            if let channel = request.entryChannel {
                CheinShareFunnel.report(.detailVisible(page: request.page, id: request.params["id"].flatMap { Int($0) }, entryChannel: channel))
            }
        }
    }
}
