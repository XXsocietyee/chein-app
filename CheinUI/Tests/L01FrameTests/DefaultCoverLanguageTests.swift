import CheinAssets
import CheinDesign
import Testing

/// QA-571: the default club cover has words painted in it, so English draws its English twin.
@Test func defaultClubCoverFollowsTheLanguage() {
    let cover = "clubs-a/club_cover_default.jpg"
    #expect(CheinAssets.localized(cover, .zh) == cover)
    #expect(CheinAssets.localized(cover, .en) == "clubs-a/club_cover_default_en.jpg")
    #expect(CheinAssets.isBundled(CheinAssets.localized(cover, .en)))
    #expect(CheinAssets.localized("fe-night.jpg", .en) == "fe-night.jpg")
}
