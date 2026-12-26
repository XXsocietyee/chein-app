import CheinDesign
import CheinRoute
import Testing
@testable import L01Frame

/// Storyboard 1222, frames 10 and 11: the words over the link form.
private let everyAsk: [L01PhoneLinkAsk] = [.join(maskedPhone: "138****8001"), .payOrContact, .contact, .contactOnly]

@Test func phoneLinkQuestionsExistInBothLanguages() {
    for ask in everyAsk {
        for copy in [L01PhoneLinkCopy.title(ask), L01PhoneLinkCopy.message(ask)] {
            #expect(!copy.zh.isEmpty && !copy.en.isEmpty && copy.zh != copy.en)
        }
    }
}

@Test func phoneLinkSupportTitleNeverSaysWhichCaseItIs() {
    let titles = [L01PhoneLinkAsk.payOrContact, .contact, .contactOnly].map { L01PhoneLinkCopy.title($0).zh }
    #expect(Set(titles) == ["该号码需由客服处理"])
    #expect(L01PhoneLinkCopy.message(.contactOnly).zh == "请联系客服处理，现在还没有任何改动。")
    #expect(L01PhoneLinkCopy.message(.contactOnly).en == "Please contact support. Nothing has changed yet.")
}

/// proto core/phone-link.js, frame 7: the line under 绑定手机号.
@Test func phoneLinkSaysWhatTheNumberIsFor() {
    #expect(L01PhoneLinkCopy.purpose == CheinCopy(zh: "用于支付和找回账号", en: "For payment and account recovery"))
}

@Test func phoneLinkJoinQuestionSpeaksTheMaskedNumberInGroups() {
    let spoken = L01PhoneLinkCopy.spokenMessage(everyAsk[0], .en)
    #expect(spoken.hasPrefix("1 3 8, 8 0 0 1 already has an account."))
    #expect(!spoken.contains("*"))
    #expect(CheinPhoneLinkText.spoken("138****8001") == "1 3 8, 8 0 0 1")
}
