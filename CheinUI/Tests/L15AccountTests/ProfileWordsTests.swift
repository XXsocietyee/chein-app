import CheinDesign
import CheinRoute
import Testing
@testable import L15Account

// The names the server sends in Chinese only, on the English profile pages.

@Test func everyThemeCategoryOfTheServerHasAnEnglishWord() {
    let server = ["城市漫步", "历史人文", "美食探店", "解谜冒险", "夜游", "摄影打卡",
                  "艺术展览", "城市运动", "户外徒步", "亲子同行", "娱乐休闲", "生活美学"]
    for name in server {
        #expect(ProfilePrefs.english[name] != nil, "\(name)")
    }
}

@Test func preferencesReadInOneLanguage() {
    let line = ProfilePrefs.line(["摄影打卡", "夜游"])
    #expect(line.zh == "摄影打卡 · 夜游")
    #expect(line.en == "Photography check-in · Night tours")
    // A new category without an English word stays as the server sent it.
    #expect(ProfilePrefs.line(["滨江骑行"]).en == "滨江骑行")
}

@MainActor @Test func theHomeCityReadsInOneLanguage() {
    #expect(ProfileCityName.copy("上海") == CheinCopy(zh: "上海", en: "Shanghai"))
    #expect(ProfileCityName.copy("上海市") == CheinCopy(zh: "上海市", en: "Shanghai"))
    #expect(ProfileCityName.copy("宁波") == CheinCopy(zh: "宁波", en: "宁波"))
    // The same name as in the list of cities of the form.
    for city in ProfileKitForm.cities {
        #expect(ProfileCityName.english[city.zh] == city.en)
    }
}

@Test func theLiveFormTakesWhatTheMiniProgramTakes() {
    let live = ProfileKitForm.caps(live: true)
    let sample = ProfileKitForm.caps(live: false)
    #expect(live.nick == 24)
    #expect(live.bio == 140)
    #expect(sample.nick == 16)
    #expect(sample.bio == 60)
}

@Test func aReasonAgainstTheDeletionIsNeverLeftOut() {
    #expect(DeregisterReason.copy("账户余额未处理") == CheinCopy(zh: "账户余额未处理", en: "Your account still has a balance"))
    #expect(DeregisterReason.copy("新的原因").en == "新的原因")
}
