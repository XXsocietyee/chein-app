import Foundation
import Testing
@testable import L15Account

// profile-edit: 探索作品 and 联系二维码 taken out on the page wait for 保存, as new uploads do.

private let saved = L15AEditableProfile(
    name: "城瘾玩家", intro: "", avatarURL: nil, maskedPhone: "", hasContactQR: true,
    workPictureURLs: ["a", "b", "a"], preferences: [], contactQRURL: "q"
)

private func shown(_ staged: L15AStagedPhotos) -> AccountProfile {
    ProfileStagedPictures.show(staged, of: saved, in: .empty)
}

@Test func nothingStagedShowsTheSavedPictures() {
    let page = shown(.none)
    #expect(page.pics == ["a", "b", "a"])
    #expect(page.wechat)
    #expect(page.stagedWorkCount == 0)
    #expect(page.stagedQR == false)
}

@Test func aRemovedPictureGoesByItsPlaceNotItsAddress() {
    let staged = L15AStagedPhotos(avatar: nil, workPictures: [Data()], contactQR: nil, keptWorkPictures: [1, 2])
    #expect(staged.isEmpty == false)
    let page = shown(staged)
    #expect(page.pics == ["b", "a"])
    #expect(page.stagedWorkCount == 1)
}

@Test func placesTheProfileNoLongerHasAreLeftOut() {
    let staged = L15AStagedPhotos(avatar: nil, workPictures: [], contactQR: nil, keptWorkPictures: [0, 7])
    #expect(ProfileStagedPictures.kept(staged, of: saved) == [0])
    #expect(shown(staged).pics == ["a"])
}

@Test func aRemovedQRIsGoneFromThePageUntilANewOneWaits() {
    let staged = L15AStagedPhotos(avatar: nil, workPictures: [], contactQR: nil, removesContactQR: true)
    #expect(staged.isEmpty == false)
    #expect(shown(staged).wechat == false)
    let replaced = L15AStagedPhotos(avatar: nil, workPictures: [], contactQR: Data())
    #expect(shown(replaced).wechat)
    #expect(shown(replaced).stagedQR)
}

@Test func aSaveThatGaveUpThePhotosSaysSo() {
    let before = L15AStagedPhotos(avatar: Data(), workPictures: [], contactQR: nil)
    #expect(L15ALive.saveCopy(.notSent, before: before, after: .none).zh == "资料已在别处更改，请重新选择图片")
    #expect(L15ALive.saveCopy(.notSent, before: before, after: before) == L15ALive.copy(.notSent))
    #expect(L15ALive.saveCopy(.notSent, before: .none, after: .none) == L15ALive.copy(.notSent))
}
