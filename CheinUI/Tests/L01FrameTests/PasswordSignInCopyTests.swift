import CheinDesign
import Testing
@testable import L01Frame

@Test func passwordSignInWords() {
    #expect(L01PasswordCopy.usePassword == CheinCopy(zh: "密码登录", en: "Password sign-in"))
    #expect(L01PasswordCopy.useCode == CheinCopy(zh: "验证码登录", en: "Code sign-in"))
    #expect(L01PasswordCopy.forgot == CheinCopy(zh: "忘记密码", en: "Forgot password"))
    #expect(L01PasswordCopy.incorrect == CheinCopy(zh: "手机号或密码错误", en: "Incorrect phone number or password"))
    #expect(L01PasswordCopy.locked(minutes: 10) == CheinCopy(zh: "尝试次数过多，请 10 分钟后重试", en: "Too many attempts. Try again in 10 minutes."))
    #expect(L01PasswordCopy.locked(minutes: 1).en == "Too many attempts. Try again in 1 minute.")
}

#if DEBUG
@Test func passwordSampleStatesFillThePhoneStep() {
    #expect(L01LoginFixture.offersPassword("password-offered") && !L01LoginFixture.isPassword("password-offered"))
    #expect(L01LoginFixture.phone(for: "password-offered").isEmpty && !L01LoginFixture.offersPassword("normal"))
    for state in L01LoginFixture.passwordStates where state != "password-offered" {
        #expect(L01LoginFixture.isPassword(state) && !L01LoginFixture.isCodeStep(state))
        #expect(L01LoginFixture.phone(for: state) == "138 0000 0000")
    }
    #expect(L01LoginFixture.password(for: "password-error").isEmpty)
    #expect(!L01LoginFixture.isPassword("normal"))
}
#endif

@Test func codeHelpNamesAppleOnlyWithItsButton() {
    #expect(L01SignInForm.codeHelp(apple: true).zh.contains("Apple") && L01SignInForm.codeHelp(apple: true).en.contains("Apple"))
    #expect(!L01SignInForm.codeHelp(apple: false).zh.contains("Apple") && !L01SignInForm.codeHelp(apple: false).en.contains("Apple"))
}

@Test func getCodeShowsTheWaitForAnotherNumber() {
    #expect(L01SignInForm.sendTitle(wait: 0) == CheinCopy(zh: "获取验证码", en: "Get code"))
    #expect(L01SignInForm.sendTitle(wait: 45) == CheinCopy(zh: "获取验证码 00:45", en: "Get code 00:45"))
}
