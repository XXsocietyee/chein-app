import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The phone row of 个人资料 (storyboard 1222, frames 6, 9 and 11): which form it opens and where 联系客服 leads.
@MainActor
enum ProfilePhoneLink {
    /// Page states of #667 for the review host. Release has none.
    nonisolated static var sampleStates: [String] {
        #if DEBUG
        return ["link-start", "link-phone", "link-phone-filled", "link-confirm", "link-phone-daily", "link-code", "link-code-wrong",
         "link-code-locked", "link-code-daily", "link-code-offline", "link-done", "link-done-empty", "link-done-switched", "link-join",
         "link-join-empty", "link-expired", "link-both", "link-frozen", "link-joining", "link-cancelled"]
        #else
        return []
        #endif
    }

    @ViewBuilder static func form(state: String, finish: @escaping (CheinPhoneLinkResult) -> Void) -> some View {
        if let data = L15ALive.data {
            data.phoneLinkForm(finish: finish)
        } else {
            #if DEBUG
            NavigationStack { CheinPhoneLinkSample.form?(state, false, finish) }
            #endif
        }
    }

    /// 联系我们 as #765 has it: feedback and the phone. The chat page cannot open without a conversation id.
    static func contact(_ hub: AccountHub) {
        Task { @MainActor in
            // The form's sheet has to be gone before the menu can open.
            try? await Task.sleep(for: .milliseconds(450))
            var number = sampleNumber
            var email: String?
            if let settings = L15SettingsSource.data {
                let about = await settings.settingsAbout()
                number = about.contactPhone
                email = about.contactEmail
            }
            var items = [AccountAction(title: CheinPhoneLinkText.feedback) { hub.go(CheinLink.to("complaint")) }]
            if let number {
                items.append(AccountAction(title: CheinPhoneLinkText.call(number)) { call(number) })
                items.append(AccountAction(title: CheinPhoneLinkText.copyNumber) {
                    #if canImport(UIKit)
                    UIPasteboard.general.string = number
                    #endif
                    hub.say(CheinPhoneLinkText.copied)
                })
            }
            if let email {
                items.append(AccountAction(title: C("邮箱支持", "Email support")) { CheinSupportMail.open(email) })
            }
            hub.choose(number == nil ? C("联系我们", "Contact us") : CheinPhoneLinkText.supportHours, items)
        }
    }

    static func askSignInAgain(_ hub: AccountHub, _ masked: String) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            hub.ask(CheinPhoneLinkText.signInAgainTitle, message: CheinPhoneLinkText.signInAgain(masked), confirm: CheinPhoneLinkText.gotIt, cancel: nil) {}
        }
    }

    private static var sampleNumber: String? {
        #if DEBUG
        return "152 2902 0419"
        #else
        return nil
        #endif
    }

    private static func call(_ number: String) {
        #if canImport(UIKit)
        if let url = URL(string: "tel://\(number.filter(\.isNumber))") { UIApplication.shared.open(url) }
        #endif
    }

    #if DEBUG
    /// Puts one of `sampleStates` on screen; `open` shows the form for the states that have one.
    static func seed(_ state: String, _ hub: AccountHub, open: @escaping @MainActor () -> Void) {
        hub.profile.phone = state.hasPrefix("link-done") ? CheinPhoneLinkSample.maskedPhone : ""
        hub.profile.phoneJoining = state == "link-joining"
        if state.hasPrefix("link-done") { hub.say(CheinPhoneLinkText.linked) }
        if state == "link-expired" { hub.say(CheinPhoneLinkText.expired, haptic: .warning) }
        guard CheinPhoneLinkSample.formStates.contains(state) else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(480))
            open()
        }
    }
    #endif
}

/// 合并处理中: a plain status. Support has the case, so there is nothing to tap.
struct AccountPhoneJoiningRow: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Stacked at accessibility sizes, as the rows around it.
        AccountRowLayout.line(typeSize, spacing: CheinSpace.side).callAsFunction {
            Text(hub.text(C("手机号", "Phone number")))
                .font(.chein(.body, weight: .medium))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(hub.text(CheinPhoneLinkText.joining))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, AccountMetrics.tight)
        .padding(.horizontal, 18)
        .frame(minHeight: CheinSpace.rowHeight)
        .accessibilityElement(children: .combine)
    }
}
