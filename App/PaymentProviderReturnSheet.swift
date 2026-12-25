import SwiftUI

@MainActor private final class PaymentProviderReturnModel: ObservableObject {
    let flow: PaymentProviderReturnFlow
    @Published var revision = 0
    init(_ flow: PaymentProviderReturnFlow) { self.flow = flow; flow.onChange = { [weak self] in self?.revision += 1 } }
}
@MainActor struct PaymentProviderReturnSheet: View {
    @StateObject private var model: PaymentProviderReturnModel
    let finish: (PaymentProviderReturnPhase) -> Void
    init(flow: PaymentProviderReturnFlow, finish: @escaping (PaymentProviderReturnPhase) -> Void) {
        _model = StateObject(wrappedValue: PaymentProviderReturnModel(flow)); self.finish = finish
    }
    /// Paid, or a free order the server confirmed: that one never mentions a payment.
    private var doneKey: String {
        if model.flow.detail?.payableAmount == .zero { return "registration.result.success" }
        return model.flow.phase == .paid ? "contextSelfPlay.paymentConfirmed" : "orderLifecycle.payment.registrationAccepted"
    }
    var body: some View {
        VStack(spacing: 20) {
            switch model.flow.phase {
            case .idle, .checking: ProgressView("contextSelfPlay.checking")
            case .paid, .accepted:
                if NativeR2Flags.motion2 {
                    // Motion r2 R9: the confirmation card collapses into a top pill, then the island carries it.
                    MotionR2ConfirmPill(titleKey: doneKey)
                } else {
                    Image(systemName: "checkmark.circle").font(.largeTitle).accessibilityHidden(true)
                    Text(LocalizedStringKey(doneKey)).cyText(.sheetTitle)
                }
            case .failed:
                Image(systemName: "info.circle").font(.largeTitle).accessibilityHidden(true)
                Text("contextSelfPlay.failed")
                Button { finish(.failed) } label: { Text("action.done").frame(maxWidth: .infinity) }
                    .buttonStyle(.cy(.primary))
                    .accessibilityIdentifier("contextSelfPlay.result.close")
            case .unknown, .accessDenied: ProgressView()
            }
        }.padding().frame(maxWidth: .infinity, maxHeight: .infinity).cyLiquidCanvas().interactiveDismissDisabled()
        .motionR2EdgeGlow(when: model.flow.phase == .paid || model.flow.phase == .accepted) // motion r2 R8
        .task { await model.flow.reconcile() }
        .task(id: model.flow.phase) {
            let phase = model.flow.phase
            if phase == .unknown || phase == .accessDenied { finish(phase) }
            else if phase == .paid || phase == .accepted {
                do { try await Task.sleep(nanoseconds: 2_000_000_000) } catch { return }
                guard !Task.isCancelled, model.flow.phase == phase else { return }; finish(phase)
            }
        }
        .onDisappear { model.flow.leave() }
    }
}
