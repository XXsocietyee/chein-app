import Testing
@testable import L18Publish

@MainActor private final class VoiceTestDriver: L18TopicVoiceProviding, L18TopicVoiceDevice {
    var actions: [L18TopicVoiceAction] = []
    var receive: ((L18TopicVoiceEvent) -> Void)?
    var discarded = 0
    var stops = 0
    var current = true

    func makeTopicVoice(current: @escaping () -> Bool) -> any L18TopicVoiceDevice { self }
    func start(_ action: L18TopicVoiceAction, receive: @escaping (L18TopicVoiceEvent) -> Void) {
        actions.append(action)
        self.receive = receive
    }
    func finishRecording() { receive?(.recorded(milliseconds: 1234)) }
    func cancel(erase: Bool) {
        if erase { discarded += 1 } else { stops += 1 }
        receive = nil
    }
}

@MainActor @Test func topicVoiceNeverRecordsOnPreviewOrReplaysWithoutALocalTake() {
    let device = VoiceTestDriver(), trial = L18TopicVoiceTrial()
    trial.start(.replay, provider: device, current: { true })
    #expect(device.actions.isEmpty)
    trial.start(.speak("归来"), provider: device, current: { true })
    device.receive?(.speaking)
    trial.start(.record, provider: device, current: { true })
    #expect(device.actions == [.speak("归来")])
    trial.stop()
    #expect(device.stops == 1)
    trial.start(.record, provider: device, current: { true })
    device.receive?(.recording)
    trial.stop()
    #expect(trial.duration == 1234)
    trial.start(.record, provider: device, current: { true })
    #expect(device.actions == [.speak("归来"), .record])
    trial.start(.replay, provider: device, current: { true })
    device.receive?(.playing)
    trial.stop()
    #expect(trial.duration == 1234)
    #expect(device.stops == 2)
    trial.clear()
    #expect(device.discarded == 1)
    #expect(trial.duration == nil)
    trial.start(.replay, provider: device, current: { true })
    #expect(device.actions == [.speak("归来"), .record, .replay])
}

@MainActor @Test func topicVoiceLateCaptureCannotSurvivePanelOrAccountChange() {
    let device = VoiceTestDriver(), trial = L18TopicVoiceTrial()
    trial.start(.record, provider: device, current: { device.current })
    let late = device.receive
    trial.clear()
    late?(.recorded(milliseconds: 1234))
    #expect(trial.duration == nil)
    trial.start(.record, provider: device, current: { device.current })
    device.current = false
    device.receive?(.recorded(milliseconds: 1234))
    #expect(!trial.running)
    #expect(trial.duration == nil)
    #expect(device.discarded == 2)
    trial.start(.record, provider: device, current: { device.current })
    #expect(device.actions.count == 2)
}

@MainActor @Test func topicVoicePermissionDoesNotAuthorizeAutomaticRecordingOrAnInventedTake() {
    let device = VoiceTestDriver(), trial = L18TopicVoiceTrial()
    trial.start(.record, provider: nil, current: { true })
    #expect(trial.status == .unavailable)
    for result: L18TopicVoiceEvent in [.permissionNeeded, .authorized, .unavailable, .tooShort, .interrupted] {
        trial.start(.record, provider: device, current: { true })
        let notify = device.receive
        notify?(result)
        notify?(.recording)
        #expect(trial.status == result)
        #expect(!trial.running)
        #expect(trial.duration == nil)
    }
    #expect(device.actions.count == 5)
}
