import Testing
@testable import L12Passes

/// QA-218 OWNER RULE: iOS v1 sells no passes; the live pass detail shows 通行证暂未开放 and reads nothing.
@Test func passesAreNeverSoldOnIOS() {
    #expect(L12Live.passesSoldOnIOS == false)
    #expect(L12Copy.notOpen.zh == "通行证暂未开放")
    #expect(!L12Copy.notOpen.en.isEmpty)
}
