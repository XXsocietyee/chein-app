import CheinDesign
import CheinRoute
import Testing
@testable import L15Account

// 设置 → 未成年模式: the HTML row shows 关闭 / Off. 设置 holds no minor-mode state of its own, so only the sample shows it.

@MainActor @Test func minorModeRowShowsOffOnlyInTheSample() {
    #expect(L15SettingsMinorValue.value(sample: true) == CheinCopy(zh: "关闭", en: "Off"))
    #expect(L15SettingsMinorValue.value(sample: false) == nil)
    #expect(L15SettingsMinorValue.off.en != "Close")
}

// Release registers no minor-mode provider: 设置 hides the row instead of opening a page that is never available.
@MainActor @Test func minorModeRowIsHiddenWithoutAProvider() {
    guard L15MinorSource.data == nil else { return }
    let offered = L15SettingsMinorValue.isOffered
    let sample = L15SettingsMinorValue.isSample
    #expect(offered == sample)
}
