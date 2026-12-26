import CheinDesign
import CheinRoute
import Testing
@testable import L15Account

/// Names and reasons the server sends in Chinese, and the tabs of a profile: the cases that no other test calls.
@MainActor
@Suite struct ProfileWordsWave7Tests {
    private func hasChinese(_ text: String) -> Bool {
        text.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) }
    }

    /// Every fixed reason of the server has an English sentence of its own.
    @Test func everyKnownReasonReadsInEnglish() {
        for (reason, english) in DeregisterReason.english {
            let copy = DeregisterReason.copy(reason)
            #expect(copy.zh == reason)
            #expect(copy.en == english)
            #expect(!hasChinese(copy.en), "\(reason)")
        }
        let sentences = Set(DeregisterReason.english.values)
        #expect(sentences.count == DeregisterReason.english.count)
    }

    @Test func noPreferencesAreAnEmptyLine() {
        #expect(ProfilePrefs.line([]) == CheinCopy(zh: "", en: ""))
        #expect(ProfilePrefs.line(["夜游"]).en == "Night tours")
    }

    /// One new word does not take the English of the others away.
    @Test func aNewPreferenceStandsBesideTheTranslatedOnes() {
        let line = ProfilePrefs.line(["夜游", "滨江骑行", "艺术展览"])
        #expect(line.zh == "夜游 · 滨江骑行 · 艺术展览")
        #expect(line.en == "Night tours · 滨江骑行 · Art exhibitions")
    }

    @Test func everyCityReadsTheSameWithAndWithoutItsEnding() {
        for (name, english) in ProfileCityName.english {
            #expect(ProfileCityName.copy(name).en == english)
            #expect(ProfileCityName.copy(name + "市").en == english)
            #expect(!hasChinese(english), "\(name)")
        }
        // Without an English name the whole name stays, its ending too.
        #expect(ProfileCityName.copy("宁波市") == CheinCopy(zh: "宁波市", en: "宁波市"))
        #expect(ProfileCityName.copy("") == CheinCopy(zh: "", en: ""))
    }

    /// Only a title of one word may shrink to one line; two words may still break between them.
    @Test func onlyOneWordStaysOnOneLine() {
        #expect(AccountTabs.isOneWord("Achievements"))
        #expect(AccountTabs.isOneWord("成就"))
        #expect(!AccountTabs.isOneWord("About me"))
    }

    /// The word of a link is exact: an empty or differently written one is the first tab.
    @Test func aTabLinkIsReadExactly() {
        for word in ["", "About", "about ", "2"] {
            #expect(L15AMember.tab(params: ["tab": word]) == 0, "\(word)")
        }
        #expect(L15AMember.tab(params: [:]) == 0)
    }

    /// Only a post that came with a club opens a club.
    @Test func aCommunityPostHasNoClub() {
        let line = CheinCopy(zh: "外滩", en: "外滩")
        #expect(L15APost(id: "5", whereWhen: line, text: "", pictureURL: nil).clubID == nil)
        let club = L15APost(id: "5", whereWhen: line, text: "", pictureURL: nil, clubID: 2)
        #expect(club.clubID == 2)
        #expect(club != L15APost(id: "5", whereWhen: line, text: "", pictureURL: nil))
    }
}
