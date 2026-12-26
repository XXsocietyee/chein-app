import Foundation
import SwiftUI
import Testing
@testable import L01Frame

@MainActor @Test func accountPreviewRequiresNoHostBinding() {
    let source = EnvironmentValues().l01Account
    #expect(source == .preview)
    #expect(source.profileState("loading") == "loading")
    #expect(source.profileState("empty") == "empty")
    #expect(source.profileState("signed-out") == "signed-out")
}

@Test func missingOrInvalidHostAccountSignsOut() {
    for account in [nil, L01CurrentAccount(id: 0, nickname: "invalid"), L01CurrentAccount(id: -1, nickname: "invalid")] {
        let source = L01AccountSource(account)
        #expect(source == .signedOut)
        #expect(source.account == nil)
        #expect(source.profileState("normal") == "signed-out")
    }
}

@Test func liveProfileDoesNotInheritPreviewOrPreviousIdentity() {
    let first = L01CurrentAccount(id: 1, nickname: " 明月\n", avatarData: Data([1]))
    let source = L01AccountSource(first)
    #expect(source.profileState("signed-out") == "normal")
    #expect(source.account?.nickname == "明月")
    #expect(source.account?.avatarData == Data([1]))
    let next = L01AccountSource(L01CurrentAccount(id: 2, nickname: "  "))
    #expect(next.account?.nickname == "")
    #expect(next.account?.avatarData == nil)
    #expect(next != source)
}

/// QA-517: 未设置昵称 only when the server said so.
@Test func anUnknownNameIsNotCalledNotSet() {
    #expect(L01CurrentAccount(id: 1, nickname: "", nicknameKnown: false).displayName.zh == " ")
    #expect(L01CurrentAccount(id: 1, nickname: "").displayName.zh == "未设置昵称")
    #expect(L01CurrentAccount(id: 1, nickname: "明月", avatarURL: " ").avatarURL == nil)
}
