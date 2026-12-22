import Testing
@testable import L06Messages

/// 1.0: the messages lane hides voice, read marks, channel settings and the friends cell, with the switch passed in.
struct L06UnservedGateTests {
    @Test func voiceFollowsTheSwitch() {
        #expect(L06UnservedGate.showsVoice(true) == true)
        #expect(L06UnservedGate.showsVoice(false) == false)
        #expect(L06UnservedGate.startsInVoice(state: "voice", voiceShown: true) == true)
        #expect(L06UnservedGate.startsInVoice(state: "voice", voiceShown: false) == false)
        #expect(L06UnservedGate.startsInVoice(state: "normal", voiceShown: true) == false)
    }

    @Test func plusMenuKeepsServedItemsAndDropsOnlyVoice() {
        #expect(L06UnservedGate.plusItems(voiceShown: true) == ["photo", "camera", "location", "route", "voice"])
        #expect(L06UnservedGate.plusItems(voiceShown: false) == ["photo", "camera", "location", "route"])
    }

    @Test func readMarksFollowTheSwitch() {
        #expect(L06UnservedGate.showsReadMark(read: true, readMarksShown: true) == true)
        #expect(L06UnservedGate.showsReadMark(read: true, readMarksShown: false) == false)
        #expect(L06UnservedGate.showsReadMark(read: false, readMarksShown: true) == false)
        #expect(L06UnservedGate.showsReadPill(mineLast: true, lastRead: true, readMarksShown: true) == true)
        #expect(L06UnservedGate.showsReadPill(mineLast: true, lastRead: true, readMarksShown: false) == false)
        #expect(L06UnservedGate.showsReadPill(mineLast: false, lastRead: true, readMarksShown: true) == false)
    }

    @Test func aReadDeliveryShowsAsDeliveredWhileReadMarksAreHidden() {
        #expect(L06UnservedGate.delivery(.read, readMarksShown: true) == .read)
        #expect(L06UnservedGate.delivery(.read, readMarksShown: false) == .delivered)
        #expect(L06UnservedGate.delivery(.failed, readMarksShown: false) == .failed)
        #expect(L06UnservedGate.delivery(.pending, readMarksShown: false) == .pending)
        #expect(L06UnservedGate.delivery(nil, readMarksShown: false) == nil)
    }

    @Test func channelSettingsNeedOwnerAndSwitch() {
        #expect(L06UnservedGate.showsChannelSettings(owner: true, managementShown: true) == true)
        #expect(L06UnservedGate.showsChannelSettings(owner: true, managementShown: false) == false)
        #expect(L06UnservedGate.showsChannelSettings(owner: false, managementShown: true) == false)
    }

    @Test func peopleTopGroupIsNotDrawnEmpty() {
        #expect(L06UnservedGate.showsScanAddFriend(true) == true)
        #expect(L06UnservedGate.showsScanAddFriend(false) == false)
        #expect(L06UnservedGate.showsPeopleTopGroup(live: true, friendsShown: true) == true)
        #expect(L06UnservedGate.showsPeopleTopGroup(live: true, friendsShown: false) == false)
        #expect(L06UnservedGate.showsPeopleTopGroup(live: false, friendsShown: false) == true)
    }
}
