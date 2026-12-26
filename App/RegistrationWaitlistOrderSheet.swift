import SwiftUI
import CheinRoute

/// A separate sheet keeps the registration form and its replay locks intact. Dismissal returns to that form; the sheet
/// itself never claims, cancels, pays or replaces an order (the native order-detail offers what the order allows).
@MainActor struct RegistrationWaitlistOrderSheet: View {
    @Environment(\.dismiss) private var dismiss
    private let reader: RegistrationWaitlistOrderReader
    init(presentation: RegistrationWaitlistOrderPresentation, reader: any ProfileReading, isCurrent: @escaping () -> Bool) {
        self.reader = .init(presentation: presentation, base: reader, isCurrent: isCurrent)
    }
    var body: some View {
        NavigationStack {
            // QA-557: the native order-detail, as 我的订单 and 查看订单 of the result open it; the fenced read-only
            // detail only where no lane owns the page (previews, design fixtures).
            CheinRoutedPage(id: "order-detail", params: ["id": String(reader.destination.registrationID)]) {
                ProfileOrderDetailView(id: reader.destination.registrationID, reader: reader)
            }
                .environment(\.cheinPushedPage, true)
                .id(reader.identity)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("action.close") { dismiss() }
                            .accessibilityIdentifier("registration.waitlist.order.close")
                    }
                }
        }
        .accessibilityIdentifier("registration.waitlist.order.sheet")
    }
}

/// The existing detail's lifecycleCoordinator/ticketReader remain nil. The fenced
/// reader exposes one owned order and cannot supply payment/cancellation/refund actions.
@MainActor struct RegistrationResultOrderSheet: View {
    @Environment(\.dismiss) private var dismiss
    private let reader: RegistrationResultOrderReader
    init(presentation: RegistrationResultOrderPresentation, reader: any ProfileReading, isCurrent: @escaping () -> Bool) {
        self.reader = .init(presentation: presentation, base: reader, isCurrent: isCurrent)
    }
    var body: some View {
        NavigationStack {
            CheinRoutedPage(id: "order-detail", params: ["id": String(reader.presentation.destination.registrationID)]) {
                ProfileOrderDetailView(id: reader.presentation.destination.registrationID, reader: reader)
            }
                .environment(\.cheinPushedPage, true)
                .id(reader.identity)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("action.close") { dismiss() }
                            .accessibilityIdentifier("registration.result.order.close")
                    }
                }
        }
        .accessibilityIdentifier("registration.result.order.sheet")
    }
}


/// A recovered journal entry stays locked while its owned order is read separately.
@MainActor struct RegistrationRecoveredOrderSheet: View {
    @Environment(\.dismiss) private var dismiss
    private let reader: RegistrationRecoveredOrderReader
    init(presentation: RegistrationRecoveredOrderPresentation, reader: any ProfileReading, isCurrent: @escaping () -> Bool) {
        self.reader = .init(presentation: presentation, base: reader, isCurrent: isCurrent)
    }
    var body: some View {
        NavigationStack {
            CheinRoutedPage(id: "order-detail", params: ["id": String(reader.presentation.destination.registrationID)]) {
                ProfileOrderDetailView(id: reader.presentation.destination.registrationID, reader: reader)
            }
                .environment(\.cheinPushedPage, true)
                .id(reader.identity)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("action.close") { dismiss() }
                            .accessibilityIdentifier("registration.recovered.order.close")
                    }
                }
        }.accessibilityIdentifier("registration.recovered.order.sheet")
    }
}
