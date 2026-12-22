import Testing
@testable import Questify

/// 1.0: entries of unserved messages / channels / friends features, with the switch passed in as a value.
struct UnservedMessagesEntryGateTests {
    @Test func channelToolsDeskIsHiddenOnlyWhenEveryToolIsHidden() {
        #expect(UnservedMessagesEntryGate.showsChannelToolsDesk(management: false, moderation: false, webhooks: false, signUpLists: false, media: false) == false)
        #expect(UnservedMessagesEntryGate.showsChannelToolsDesk(management: true, moderation: false, webhooks: false, signUpLists: false, media: false) == true)
        #expect(UnservedMessagesEntryGate.showsChannelToolsDesk(management: false, moderation: true, webhooks: false, signUpLists: false, media: false) == true)
        #expect(UnservedMessagesEntryGate.showsChannelToolsDesk(management: false, moderation: false, webhooks: true, signUpLists: false, media: false) == true)
        #expect(UnservedMessagesEntryGate.showsChannelToolsDesk(management: false, moderation: false, webhooks: false, signUpLists: true, media: false) == true)
        #expect(UnservedMessagesEntryGate.showsChannelToolsDesk(management: false, moderation: false, webhooks: false, signUpLists: false, media: true) == true)
    }

    @Test func admissionNeedsTheEntryAndTheSwitch() {
        #expect(UnservedMessagesEntryGate.showsAdmission(entry: true, managementShown: true) == true)
        #expect(UnservedMessagesEntryGate.showsAdmission(entry: true, managementShown: false) == false)
        #expect(UnservedMessagesEntryGate.showsAdmission(entry: false, managementShown: true) == false)
        #expect(UnservedMessagesEntryGate.showsAdmission(entry: false, managementShown: false) == false)
    }
}
