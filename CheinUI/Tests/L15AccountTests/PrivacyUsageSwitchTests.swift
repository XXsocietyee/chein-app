import Testing
@testable import L15Account

// ui-1 all-in 2 / 09 (12-26): 使用数据 shows what the server confirmed; nothing puts it back by itself.

@MainActor @Test func theUsageSwitchWaitsForTheServer() {
    let model = PrivacyYourDataModel()
    model.usage = .ready(on: false)
    model.begin(true)
    #expect(model.waiting)
    #expect(!model.usageOn)
    #expect(model.finish(.saved(on: true), wanted: true))
    #expect(!model.waiting)
    #expect(model.usageOn)
    #expect(!model.failed)
}

@MainActor @Test func aRefusedUsageChangeKeepsTheConfirmedValue() {
    let model = PrivacyYourDataModel()
    model.usage = .ready(on: false)
    model.usageOn = false
    model.begin(true)
    #expect(!model.finish(.failed, wanted: true))
    #expect(!model.usageOn)
    #expect(model.failed)
    // The server answered with another value than asked for: shown, and said.
    model.begin(true)
    #expect(!model.finish(.saved(on: false), wanted: true))
    #expect(model.failed)
}

@MainActor @Test func aReadFromBeforeTheAnswerIsOlder() {
    let model = PrivacyYourDataModel()
    model.usage = .ready(on: false)
    model.begin(true)
    let readBegan = model.changes
    model.finish(.saved(on: true), wanted: true)
    #expect(model.changes != readBegan)
}

@MainActor @Test func signedOutTheChoiceIsThePhonesOwn() {
    let model = PrivacyYourDataModel()
    model.usage = .onPhone(on: false)
    model.begin(true)
    #expect(model.usageOn)
    #expect(!model.waiting)
    #expect(model.finish(.saved(on: true), wanted: true))
    #expect(model.usage == .onPhone(on: true))
}
