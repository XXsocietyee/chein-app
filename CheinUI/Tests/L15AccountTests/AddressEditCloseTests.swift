import Testing
@testable import L15Account

// ui-1 all-in 2 / 09 (12-26): address-edit went back twice when the save was answered during a system back.

@MainActor @Test func theParticipantFormClosesOnlyItself() {
    let list = L15Route(pageID: "address-list", state: "normal", params: [:])
    let form = L15Route(pageID: "address-edit", state: "normal", params: [:])
    // Still the page on top: it closes.
    #expect(AddressEditScreen.closesItself(onScreen: true, opened: [list, form], now: [list, form]))
    // The system back took it off the stack, its animation still runs: the list below stays.
    #expect(!AddressEditScreen.closesItself(onScreen: true, opened: [list, form], now: [list]))
    #expect(!AddressEditScreen.closesItself(onScreen: false, opened: [list, form], now: [list, form]))
    // Opened as the first page of the lane.
    #expect(AddressEditScreen.closesItself(onScreen: true, opened: [], now: []))
}
