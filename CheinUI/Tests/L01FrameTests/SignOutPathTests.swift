import Testing
@testable import L01Frame

/// Decision 5 (12-24): one sign-out path. An account that ends anywhere (another device, account deleted) resets the
/// frame exactly as 设置 › 退出登录 does: stacks closed, personal data gone, 我的 signed out. An expired sign-in whose
/// pages the app holds (`ExpiredPageHold`) keeps the stack and the sheet.
@MainActor
private func signedInFrame() -> L01Session {
    let session = L01Session()
    session.rootID = "clubs"
    session.stack = ["settings", "privacy"]
    session.liked = ["p1"]
    session.followed = ["p2"]
    session.reposted = ["p3"]
    session.sheet = .share
    session.shareTarget = L01ShareTarget(name: "post", text: "post", link: nil)
    return session
}

@MainActor
private func expectSignedOut(_ session: L01Session) {
    #expect(session.rootID == "me")
    #expect(session.stack.isEmpty)
    #expect(session.sheet == nil)
    #expect(session.coveredSheets.isEmpty)
    #expect(session.liked.isEmpty && session.followed.isEmpty && session.reposted.isEmpty)
    #expect(session.shareTarget == nil)
    #expect(session.state(for: "me") == "signed-out")
}

@MainActor
@Test func anAccountThatEndsSignsTheFrameOut() {
    let session = signedInFrame()
    session.accountChanged(from: .signedIn(L01CurrentAccount(id: 7, nickname: "a")), to: .signedOut)
    expectSignedOut(session)
}

@MainActor
@Test func signOutFromSettingsTakesTheSamePath() {
    let session = signedInFrame()
    session.switchRoot("me", "signed-out", nil)
    expectSignedOut(session)
}

@MainActor
@Test func signingInOrAHostedFrameChangesNothing() {
    let signingIn = signedInFrame()
    signingIn.accountChanged(from: .signedOut, to: .signedIn(L01CurrentAccount(id: 7, nickname: "a")))
    #expect(signingIn.rootID == "clubs" && signingIn.stack == ["settings", "privacy"])
    let unbound = signedInFrame()
    unbound.accountChanged(from: .preview, to: .signedOut)
    #expect(unbound.rootID == "clubs")
    let hosted = signedInFrame()
    hosted.hosted = true
    hosted.accountChanged(from: .signedIn(L01CurrentAccount(id: 7, nickname: "a")), to: .signedOut)
    #expect(hosted.rootID == "clubs" && hosted.liked == ["p1"])
}

/// An expired sign-in keeps the open page and what was typed in it: stack, sheet and posts stay; only 我的 is signed
/// out and the account's likes, follows and reposts go. No jump to 我的.
@MainActor
@Test func anExpiredSignInKeepsTheOpenPages() {
    let session = signedInFrame()
    session.accountChanged(from: .signedIn(L01CurrentAccount(id: 7, nickname: "a")), to: .signedOut, pagesHeld: true)
    #expect(session.rootID == "clubs")
    #expect(session.stack == ["settings", "privacy"])
    #expect(session.sheet == .share)
    #expect(session.shareTarget != nil)
    #expect(session.liked.isEmpty && session.followed.isEmpty && session.reposted.isEmpty)
    #expect(session.state(for: "me") == "signed-out")
}

/// Linking a phone number can switch straight to another account: the old account's marks go, the pages stay.
@MainActor
@Test func aDirectAccountChangeDropsTheOldMarks() {
    let session = signedInFrame()
    session.accountChanged(from: .signedIn(L01CurrentAccount(id: 7, nickname: "a")), to: .signedIn(L01CurrentAccount(id: 8, nickname: "b")))
    #expect(session.rootID == "clubs" && session.stack == ["settings", "privacy"])
    #expect(session.liked.isEmpty && session.followed.isEmpty && session.reposted.isEmpty)
    let same = signedInFrame()
    same.accountChanged(from: .signedIn(L01CurrentAccount(id: 7, nickname: "a")), to: .signedIn(L01CurrentAccount(id: 7, nickname: "renamed")))
    #expect(same.liked == ["p1"] && same.followed == ["p2"] && same.reposted == ["p3"])
}
