import CheinDesign
import Foundation
import Testing
@testable import L15Account

// 设置 › 触感反馈 (U10 lane): a setting of this phone that every kit haptic obeys. On until the player turns it off.

@MainActor @Test func hapticsAreOnUntilTurnedOff() {
    let suite = "chein.haptic-setting-tests.\(UUID().uuidString)"
    guard let defaults = UserDefaults(suiteName: suite) else {
        Issue.record("no test defaults")
        return
    }
    defer { defaults.removePersistentDomain(forName: suite) }

    #expect(CheinHapticSetting.isOn(defaults))
    CheinHapticSetting.set(false, defaults)
    #expect(!CheinHapticSetting.isOn(defaults))
    #expect(defaults.object(forKey: CheinHapticSetting.defaultsKey) as? Bool == false)
    CheinHapticSetting.set(true, defaults)
    #expect(CheinHapticSetting.isOn(defaults))
}

// cheinHaptic(trigger:_:): the switch decides first, then the page's closure.
@MainActor @Test func changingHapticFollowsTheSwitch() {
    let suite = "chein.haptic-setting-tests.\(UUID().uuidString)"
    guard let defaults = UserDefaults(suiteName: suite) else {
        Issue.record("no test defaults")
        return
    }
    defer { defaults.removePersistentDomain(forName: suite) }
    let onFailure: (Bool, Bool) -> CheinHaptic? = { _, new in new ? .error : nil }

    CheinHapticSetting.set(false, defaults)
    #expect(CheinHapticSetting.resolve(false, true, onFailure, defaults) == nil)
    CheinHapticSetting.set(true, defaults)
    #expect(CheinHapticSetting.resolve(false, true, onFailure, defaults) == .error)
    #expect(CheinHapticSetting.resolve(true, false, onFailure, defaults) == nil)
}

// address-edit help: the live page leaves out the 30-day promise nothing keeps; previews keep the HTML sentence.
@MainActor @Test func liveAddressHelpLeavesOutTheRetentionPromise() {
    let live = AddressEditScreen.helpMessage(live: true)
    let sample = AddressEditScreen.helpMessage(live: false)
    #expect(!live.zh.contains("30 天"))
    #expect(!live.en.contains("30 days"))
    #expect(sample.zh == "姓名和手机号只用于活动当天联系和核验，主办方在活动结束 30 天后看不到。")
}

// consent-record sheet: proto stpDoc `原文 · 第 N 版`.
@MainActor @Test func consentOriginalVersionLine() {
    #expect(ConsentRecordOriginal.versionLine("3") == CheinCopy(zh: "原文 · 第 3 版", en: "Original text · Version 3"))
    #expect(ConsentRecordOriginal.versionLine("v2.1").zh == "原文 · v2.1")
    #expect(ConsentRecordOriginal.versionLine(" ") == CheinCopy(zh: "原文", en: "Original text"))
}

// login-password: VoiceOver says the cooldown in words, not "45s".
@MainActor @Test func loginPasswordCooldownIsSpokenInWords() {
    #expect(LoginPasswordCopy.resendIn(45) == CheinCopy(zh: "45 秒后重新获取", en: "Resend in 45 seconds"))
    #expect(LoginPasswordCopy.resendIn(1).en == "Resend in 1 second")
}
