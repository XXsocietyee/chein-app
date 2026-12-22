import Testing
@testable import L01Frame

/// QA-314: the sign-in form keeps one back control. Pushed on a stack (topic 免费报名 → 登录城瘾) the system back is
/// the only one; in the frame's own stack (我的 → 登录, no system bar) the form's ‹ stays.
@Test func signInFormDrawsItsBackOnlyWithoutASystemBack() {
    #expect(L01SignInForm.drawsOwnBack(pushed: true) == false)
    #expect(L01SignInForm.drawsOwnBack(pushed: false) == true)
}
