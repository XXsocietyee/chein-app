import SwiftUI

/// Mini-program `scene-settings-deregister`: one line,
/// `预计执行时间：` or `冷静期结束时间：` plus `formatRefundDeadline`
/// (China `yyyy-MM-dd HH:mm`; a date-only value stays a day). A missing value is `—`.
/// An unreadable string is shown as the server sent it. The phone zone does not rewrite the clock.
struct DeregistrationExecuteAfterRow: View {
    let raw: String?
    var coolingOffEnded = false
    @Environment(\.locale) private var locale

    var body: some View {
        Text(verbatim: visibleLine)
            .cyText(.body)
            .foregroundStyle(CYColor.textPrimary)
            .monospacedDigit()
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier(hasClock ? "authEntry.deregister.executeAfter" : "authEntry.deregister.timePending")
            .accessibilityLabel(Text(titleKey, tableName: "AuthEntry"))
            .accessibilityValue(PageTemplateVoiceOver.spoken(optional: clock))
    }

    private var titleKey: LocalizedStringKey {
        coolingOffEnded ? "authEntry.deregister.coolingOffEndedAt" : "authEntry.deregister.executeAfter"
    }

    private var visibleLine: String {
        guard let clock else { return "—" }
        let key: String.LocalizationValue = coolingOffEnded
            ? "authEntry.deregister.coolingOffEndedAt"
            : "authEntry.deregister.executeAfter"
        let title = MemberPopupCopy.table(key, table: "AuthEntry", locale: locale)
        return appLocalized("g6a11y.labelValue \(title) \(clock)", locale: locale)
    }

    private var hasClock: Bool { clock != nil }

    /// `executeAfterText`: formatted China time, else the raw string. Blank is absent.
    private var clock: String? {
        guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        if let day = calendarDay(text) { return day }
        if let formatted = OrderLifecycleTime.display(text, locale: locale) { return formatted }
        return text
    }

    /// `formatRefundDeadline` omits a fabricated `00:00` for `yyyy-M-d`.
    private func calendarDay(_ text: String) -> String? {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 4,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              (1...12).contains(month), (1...31).contains(day) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600) ?? .gmt
        let components = DateComponents(year: year, month: month, day: day)
        guard let date = calendar.date(from: components),
              calendar.component(.year, from: date) == year,
              calendar.component(.month, from: date) == month,
              calendar.component(.day, from: date) == day else { return nil }
        return String(format: "%04d-%02d-%02d", year, month, day)
    }
}

/// WECHAT reconfirmation needs a mini-program `wx.login` code, which this app does not run.
/// UNAVAILABLE has no method. Neither records the cancellation-notice consent nor offers SMS.
/// The sentence is the live card; 重新核验 re-reads conditions in place of a WeChat submit.
struct DeregistrationVerificationUnavailableSection: View {
    let method: String?
    let recheck: () -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        Section {
            Group {
                if method == "WECHAT" {
                    Text(verbatim: locale.pick(
                        "此账号未绑定手机号，提交时将通过微信重新确认本人。",
                        "This account has no phone number on file. Submitting confirms it's you again through WeChat."
                    ))
                    .accessibilityIdentifier("authEntry.deregister.wechatUnavailable")
                } else {
                    Text("authEntry.deregister.verificationUnavailable", tableName: "AuthEntry")
                        .accessibilityIdentifier("authEntry.deregister.verificationUnavailable")
                }
            }
            .cyText(.body)
            .foregroundStyle(CYColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            CYPillButton("authEntry.deregister.recheck", style: .secondary, tableName: "AuthEntry", action: recheck)
                .accessibilityIdentifier("authEntry.deregister.recheck")
                .accessibilityLabel(Text("authEntry.deregister.recheck", tableName: "AuthEntry"))
        }
    }
}
