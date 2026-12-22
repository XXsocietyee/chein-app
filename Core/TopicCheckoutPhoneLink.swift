import Foundation

/// What the person chose and typed at the ticket checkout. Never holds the consent: consent belongs to an account.
public struct TopicCheckoutDraft: Equatable {
    public var ticketID: String?
    public var name: String
    public var promoCode: String
    /// The code was accepted, so it is checked again with the server after a restore. The old discount is never reused.
    public var promoApplied: Bool
    public var checkingOut: Bool
    public init(ticketID: String?, name: String, promoCode: String, promoApplied: Bool, checkingOut: Bool) {
        self.ticketID = ticketID; self.name = name; self.promoCode = promoCode
        self.promoApplied = promoApplied; self.checkingOut = checkingOut
    }
}

/// Phone linking as one open checkout sees it (storyboard frames 9 and 11). It lives as long as the checkout sheet,
/// in memory only, and outlasts the rebuild that follows a new sign-in.
public struct TopicCheckoutPhoneLink: Equatable {
    public private(set) var draft: TopicCheckoutDraft?
    /// Proven by SMS while support looks at the number; only this order may use it.
    public private(set) var reviewPhone: String?
    private var reviewAccountID: Int?
    private var accountID: Int?
    /// The checkout now belongs to another member: ask the server whether that member already has this ticket.
    public private(set) var needsOwnershipCheck = false
    public private(set) var alreadyPurchased = false

    public init() {}

    public mutating func keep(_ value: TopicCheckoutDraft) { draft = value }
    /// The kept input, once.
    public mutating func takeDraft() -> TopicCheckoutDraft? {
        defer { draft = nil }
        return draft
    }

    public mutating func finished(_ outcome: AccountPhoneLinkOutcome, accountID: Int?) {
        switch outcome {
        case .linked(_, let memberChanged):
            reviewPhone = nil; reviewAccountID = nil
            if memberChanged { needsOwnershipCheck = true; alreadyPurchased = false }
        case .payWith(let phone):
            reviewPhone = phone; reviewAccountID = accountID
        case .contactSupport, .expired, .signInAgain, .disabled, .signedOut:
            break
        }
    }

    /// The member the checkout now belongs to. Also catches a join that finished after the form was closed.
    public mutating func seen(accountID next: Int?) {
        guard let next else { return }
        if let accountID, accountID != next { needsOwnershipCheck = true; alreadyPurchased = false }
        accountID = next
    }

    public mutating func ownershipChecked(purchased: Bool) {
        needsOwnershipCheck = false
        alreadyPurchased = purchased
    }

    /// `ACCOUNT_LINK_REVIEW_PHONE_REQUIRED`: forget the number, so the row offers the form again.
    public mutating func reviewPhoneRefused() { reviewPhone = nil; reviewAccountID = nil }

    /// The number the order carries: the one just proven for this member, else the account's own.
    public func orderPhone(bound: String?, accountID: Int?) -> String? {
        if let reviewPhone, let accountID, accountID == reviewAccountID { return reviewPhone }
        return bound
    }
}
