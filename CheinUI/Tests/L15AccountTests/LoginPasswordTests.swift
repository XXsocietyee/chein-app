import CheinDesign
import CheinRoute
import Testing
@testable import L15Account

@Test func loginPasswordWords() {
    #expect(LoginPasswordCopy.title == CheinCopy(zh: "登录密码", en: "Password"))
    #expect(LoginPasswordCopy.set == CheinCopy(zh: "已设置", en: "Set"))
    #expect(LoginPasswordCopy.notSet == CheinCopy(zh: "未设置", en: "Not set"))
    #expect(LoginPasswordCopy.save == CheinCopy(zh: "保存", en: "Save"))
    #expect(LoginPasswordCopy.helper == CheinCopy(zh: "至少 8 位", en: "At least 8 characters"))
    #expect(LoginPasswordCopy.saved == CheinCopy(zh: "密码已保存，其他设备已退出登录", en: "Password saved. Other devices signed out."))
    #expect(LoginPasswordCopy.saveNote == CheinCopy(zh: "保存后，其他设备将退出登录", en: "Saving signs out your other devices"))
    #expect(LoginPasswordCopy.wrongCode == CheinCopy(zh: "验证码错误或已过期", en: "Incorrect or expired code"))
    #expect(LoginPasswordCopy.tooSimple == CheinCopy(zh: "密码至少 8 位，不能过于简单", en: "Use at least 8 characters and avoid common passwords"))
}

@Test func loginPasswordSaveNeedsEightCharacters() {
    #expect(!L15LoginPasswordForm.isLongEnough("") && !L15LoginPasswordForm.isLongEnough("1234567"))
    #expect(L15LoginPasswordForm.isLongEnough("12345678"))
}

@MainActor @Test func loginPasswordNumberIsWrittenAsOnTheCodeStep() {
    #expect(L15LoginPasswordForm.shown("138****0000", market: "CN") == "+86 138 **** 0000")
    #expect(L15LoginPasswordForm.shown("0000", market: nil) == "+86 0000")
    // A mainland number stays +86 for a US player, and a US number is +1 everywhere.
    #expect(L15LoginPasswordForm.shown("138****0000", market: "US") == "+86 138 **** 0000")
    #expect(L15LoginPasswordForm.shown("+86138****0000", market: "US") == "+86 138 **** 0000")
    #expect(L15LoginPasswordForm.shown("+1415****0132", market: "CN") == "+1 415 *** 0132")
    #expect(L15LoginPasswordForm.shown("415****0132", market: "CN") == "+1 415 *** 0132")
    #expect(L15LoginPasswordForm.shown("0132", market: "US") == "+1 0132")
}

#if DEBUG
@MainActor @Test func loginPasswordSampleStatesAreListed() throws {
    let settings = try #require(L15Account.pages.first { $0.id == "settings" })
    #expect(settings.states.contains("password-set") && settings.states.contains("password-unset"))
    let page = try #require(L15Account.pages.first { $0.id == L15LoginPassword.page })
    #expect(page.states == ["normal", "filled", "code-error", "too-simple"])
}
#endif
