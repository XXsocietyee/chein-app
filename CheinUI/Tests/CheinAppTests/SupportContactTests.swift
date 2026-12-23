import Testing
import CheinDesign
@testable import L12Passes
@testable import L13Orders
@testable import L14Wallet

/// QA-414: the support sheets offer only what the player can use. One serialized suite: it sets the shared source.
@MainActor @Suite(.serialized) struct SupportContactTests {
    /// Without a source (review host, previews) the sheets keep the approved rows: chat and phone, no e-mail.
    @Test func sampleKeepsChatAndPhone() {
        CheinSupportLine.source = nil
        #expect(CheinSupportLine.contact == CheinSupportContact(phone: true, email: nil, chat: true))
        #expect(CheinSupportLine.contact == .sample)
        #expect(CheinSupportContact.sample.rows == [.chat, .phone, .complaint])
    }

    @Test func rowsFollowTheContact() {
        #expect(CheinSupportContact(phone: true, chat: false).rows == [.phone, .complaint])
        #expect(CheinSupportContact(phone: false, chat: false).rows == [.complaint])
        #expect(CheinSupportContact(phone: false, email: "support@example.com", chat: false).rows
            == [.email("support@example.com"), .complaint])
        #expect(CheinSupportContact(phone: false, email: "  ", chat: false).rows == [.complaint])
    }

    /// Every sheet reads `CheinSupportLine.contact`, so a changed source shows at once.
    @Test func sheetsAskTheSharedContact() {
        defer { CheinSupportLine.source = nil }
        var current = CheinSupportContact(phone: true, chat: false)
        CheinSupportLine.source = { current }
        #expect(L13Support.rows == [.phone, .complaint])
        #expect(L14Support.rows == [.phone, .complaint])
        #expect(L12Support.rows == [.phone, .complaint])
        #expect(L12Support.hours == L12Copy.hours)

        current = CheinSupportContact(phone: false, email: "support@example.com", chat: false)
        #expect(L13Support.rows == [.email("support@example.com"), .complaint])
        #expect(L14Support.rows == [.email("support@example.com"), .complaint])
        #expect(L12Support.rows == [.email("support@example.com"), .complaint])
        #expect(L12Support.hours == nil)

        CheinSupportLine.source = nil
        #expect(L13Support.rows == CheinSupportContact.sample.rows)
        // The approved sheet of 我的参与 has two rows.
        #expect(L12Support.rows == [.chat, .phone])
        #expect(L12Support.hours == L12Copy.hours)
    }

    @Test func supportMailLinkCarriesOnlyTheAddress() {
        #expect(CheinSupportMail.url(" support@example.com ")?.absoluteString == "mailto:support@example.com")
        #expect(CheinSupportMail.url("") == nil)
    }
}
