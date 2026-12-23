import CheinDesign
import CheinRoute
import SwiftUI
import UIKit

/// Phone linking for one open ticket checkout. It belongs to the checkout sheet, above the part that is rebuilt when the
/// session changes, so the ticket, name and promo code outlast a new sign-in.
@MainActor
final class TopicCheckoutLinkModel: ObservableObject {
    @Published private(set) var link = TopicCheckoutPhoneLink()
    /// The server offers linking. While false the checkout is exactly the one without this feature.
    @Published private(set) var offered = false
    @Published var showsForm = false { didSet { if oldValue, !showsForm { form?.close(); returned = true } } }
    @Published var toast: CheinCopy?
    @Published var asksSupport = false
    /// 投诉建议, pushed over the checkout like the form.
    @Published var showsFeedback = false { didSet { if oldValue, !showsFeedback { returned = true } } }
    @Published var signInAgain: String?
    private(set) var form: PhoneLinkFormModel?
    /// The account's own number may have changed since the checkout read it.
    private(set) var phoneIsStale = false
    private var returned = false
    private weak var session: AppSession?

    func refresh(_ session: AppSession, topicID: Int) async {
        self.session = session
        let offered = await session.phoneLinkOffered()
        guard !Task.isCancelled else { return }
        self.offered = offered
        guard offered else { return }
        link.seen(accountID: session.account?.id)
        guard link.needsOwnershipCheck else { return }
        // Unknown stays "not purchased" here; creating the order reads the topic again and stops a second purchase.
        guard let topic = try? await session.topicReader.topicDetail(id: topicID), !Task.isCancelled else { return }
        link.ownershipChecked(purchased: topic.isSignUp)
    }

    func open(keeping draft: TopicCheckoutDraft) {
        guard offered, let session, !showsForm else { return }
        link.keep(draft)
        let form = form ?? PhoneLinkFormModel(flow: session.phoneLinkFlow)
        form.onOutcome = { [weak self] in self?.finished($0) }
        self.form = form
        form.open(from: .checkout)
        showsForm = true
    }

    func keep(_ draft: TopicCheckoutDraft) { if offered { link.keep(draft) } }
    func takeDraft() -> TopicCheckoutDraft? { link.takeDraft() }
    func orderPhone(bound: String?) -> String? { link.orderPhone(bound: bound, accountID: session?.account?.id) }

    /// A page of this model lies over the checkout: the checkout is not left.
    var coversCheckout: Bool { showsForm || showsFeedback }

    /// The page under the form or 投诉建议 appears again: that is not a new checkout.
    func takeReturn() -> Bool {
        defer { returned = false }
        return returned
    }

    func takeStalePhone() -> Bool {
        defer { phoneIsStale = false }
        return phoneIsStale
    }

    /// QA-414: the support line of the player's own market. US: no phone, the e-mail once the owner sets it.
    var supportMarket: RegionalMarket? {
        UserMarketMemory.legalDocumentMarket(deployment: session?.operationalMarket)
    }

    func reviewPhoneRefused() {
        link.reviewPhoneRefused()
        toast = CheinPhoneLinkText.expired
    }

    private func finished(_ outcome: AccountPhoneLinkOutcome) {
        link.finished(outcome, accountID: session?.account?.id)
        switch outcome {
        case .linked:
            phoneIsStale = true
            toast = CheinPhoneLinkText.linked
        case .payWith, .signedOut: break
        case .contactSupport: after { $0.asksSupport = true }
        case .expired: toast = CheinPhoneLinkText.expired
        case .signInAgain(let masked): after { $0.signInAgain = masked }
        case .disabled:
            offered = false
            toast = CheinPhoneLinkText.unavailable
        }
        showsForm = false
    }

    /// A dialog cannot open while the form is still being popped.
    private func after(_ show: @escaping @MainActor (TopicCheckoutLinkModel) -> Void) {
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            if let self { show(self) }
        }
    }
}

/// The pushed form (system Back), and what the checkout shows after it.
struct TopicCheckoutLinkPush: ViewModifier {
    let model: TopicCheckoutLinkModel?

    @ViewBuilder func body(content: Content) -> some View {
        if let model { content.modifier(TopicCheckoutLinkPresentation(model: model)) } else { content }
    }
}

private struct TopicCheckoutLinkPresentation: ViewModifier {
    @ObservedObject var model: TopicCheckoutLinkModel
    @Environment(\.cheinLang) private var lang

    /// 客服时间 belongs to the phone.
    private var supportTitle: CheinCopy {
        SettingsSourceContact.phone(market: model.supportMarket) == nil ? CheinCopy(zh: "联系我们", en: "Contact us") : CheinPhoneLinkText.supportHours
    }

    func body(content: Content) -> some View {
        content
            .navigationDestination(isPresented: $model.showsForm) {
                if let form = model.form {
                    PhoneLinkFormView(model: form, inSheet: false) { model.showsForm = false }
                        .navigationBarTitleDisplayMode(.inline)
                }
            }
            .navigationDestination(isPresented: $model.showsFeedback) { CheinRoutedPage(id: "complaint") }
            .cyToast(verbatimMessage: Binding(get: { model.toast?.text(lang) }, set: { if $0 == nil { model.toast = nil } }))
            .confirmationDialog(supportTitle.text(lang), isPresented: $model.asksSupport, titleVisibility: .visible) {
                // The same contact as 设置 › 关于 › 联系我们, for the player's market. The in-app support chat cannot open
                // without a conversation. 投诉建议 is there for everyone, so the dialog is never empty.
                Button(CheinPhoneLinkText.feedback.text(lang)) { model.showsFeedback = true }
                if let number = SettingsSourceContact.phone(market: model.supportMarket) {
                    Button(CheinPhoneLinkText.call(number).text(lang)) {
                        if let url = URL(string: "tel://\(number)") { UIApplication.shared.open(url) }
                    }
                    Button(CheinPhoneLinkText.copyNumber.text(lang)) {
                        LocalPasteboard.copy(number)
                        model.toast = CheinPhoneLinkText.copied
                    }
                }
                if let email = SettingsSourceContact.email(market: model.supportMarket) {
                    Button(CheinCopy(zh: "邮箱支持", en: "Email support").text(lang)) { CheinSupportMail.open(email) }
                }
            }
            .cheinAlert(
                CheinPhoneLinkText.signInAgainTitle.text(lang),
                message: model.signInAgain.map { CheinPhoneLinkText.signInAgain($0).text(lang) },
                isPresented: Binding(get: { model.signInAgain != nil }, set: { if !$0 { model.signInAgain = nil } }),
                actions: [],
                cancel: CheinPhoneLinkText.gotIt.text(lang)
            )
    }
}
