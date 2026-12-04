import SwiftUI

/// Mini-program pages/merchant/index block-level reminders (index.wxml:113-132).
/// Each reminder appears only from a loaded, current todo-summary with a positive count;
/// a failed or loading summary never claims "nothing pending". Destinations re-check
/// their own authorization; the reminder itself carries no grant.
@MainActor struct MerchantWorkbenchReminders: View {
    @ObservedObject var todo: MerchantLoadModel<MerchantTodo>
    let access: MerchantAccess
    let aftercareRoute: MerchantWorkbenchBusinessRoute?
    let predictionReader: MerchantPredictionReader?
    var settlement: MerchantMarketingService? = nil
    @Environment(\.locale) private var locale

    private func aftercareReminderText(_ count: Int) -> Text {
        if count == 1, locale.language.languageCode?.identifier != "zh" {
            return Text(verbatim: "1 after-sales request awaits your response")
        }
        return Text("merchant.workbench.aftercareReminder \(count)")
    }

    static func aftercareCount(_ todo: MerchantTodo?, access: MerchantAccess, isLoading: Bool, errorKey: String? = nil) -> Int? {
        guard !isLoading, errorKey == nil, let todo, access.canReadAftercare, todo.refundCount > 0 else { return nil }
        return todo.refundCount
    }
    static func predictCount(_ todo: MerchantTodo?, access: MerchantAccess, isLoading: Bool, errorKey: String? = nil) -> Int? {
        guard !isLoading, errorKey == nil, let todo, access.allows(.projects), todo.pendingPredict > 0 else { return nil }
        return todo.pendingPredict
    }

    var body: some View {
        let aftercare = Self.aftercareCount(todo.value, access: access, isLoading: todo.isLoading, errorKey: todo.errorKey)
        let predict = Self.predictCount(todo.value, access: access, isLoading: todo.isLoading, errorKey: todo.errorKey)
        if aftercare != nil || predict != nil {
            Section {
                if let aftercare {
                    if let aftercareRoute {
                        NavigationLink(value: aftercareRoute) { reminder(aftercareReminderText(aftercare)) }
                            .accessibilityIdentifier("merchant.workbench.reminder.aftercare")
                    } else {
                        unavailable(aftercareReminderText(aftercare), id: "aftercare")
                    }
                }
                if let predict {
                    if let predictionReader, predictionReader.isConfigured {
                        NavigationLink { MerchantPredictionInboxView(reader: predictionReader.isolatedReader(), settlement: settlement) } label: {
                            reminder(Text("merchant.workbench.predictReminder \(predict)"))
                        }.accessibilityIdentifier("merchant.workbench.reminder.predict")
                    } else {
                        unavailable(Text("merchant.workbench.predictReminder \(predict)"), id: "predict")
                    }
                }
            }
        }
    }
    private func reminder(_ text: Text) -> some View {
        Label { text } icon: { Image(systemName: "exclamationmark.circle.fill").foregroundStyle(CYColor.warningText) }
    }
    private func unavailable(_ text: Text, id: String) -> some View {
        reminder(text)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("merchant.workbench.reminder." + id)
    }
}
