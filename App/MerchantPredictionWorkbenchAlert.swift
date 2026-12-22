import SwiftUI

/// Hosts may inject the session-scoped prediction entry; nil keeps the alert informational only.
private struct MerchantPredictionWorkbenchEntryKey: EnvironmentKey {
    static let defaultValue: (@MainActor () -> AnyView)? = nil
}
extension EnvironmentValues {
    var merchantPredictionWorkbenchEntry: (@MainActor () -> AnyView)? {
        get { self[MerchantPredictionWorkbenchEntryKey.self] }
        set { self[MerchantPredictionWorkbenchEntryKey.self] = newValue }
    }
}

