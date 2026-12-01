import SwiftUI
import UIKit

/// The system share sheet with its completion (`completionWithItemsHandler`): `true` only when the user sent the
/// items, `false` on cancel. Used by the seat invite so a link that went out is spent (MP seats `onShareAppMessage`).
struct JourneyCompletingShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    let onFinish: (Bool) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, _ in
            Task { @MainActor in onFinish(completed) }
        }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
