import Foundation
import SwiftUI
import Testing
@testable import CheinAssets
@testable import L01Frame

private let address = URL(string: "https://picture.invalid/a.jpg")!

@Test func pictureStateFollowsTheLoad() {
    #expect(CheinPictureState.of(url: nil, phase: .empty) == .noAddress)
    #expect(CheinPictureState.of(url: address, phase: .empty) == .loading)
    #expect(CheinPictureState.of(url: address, phase: .success(Image(systemName: "photo"))) == .loaded)
    #expect(CheinPictureState.of(url: address, phase: .failure(URLError(.badURL))) == .failed)
}

/// The title replaces a picture that will not come; it does not flash while one is loading.
@MainActor
@Test func standInNamesAMissingPicture() {
    func title(_ state: CheinPictureState) -> String {
        CheinPicturePlaceholder(state, title: "街头寻味猎人", fill: .black, ink: .white).shownTitle
    }
    #expect(title(.failed) == "街头寻味猎人")
    #expect(title(.noAddress) == "街头寻味猎人")
    #expect(title(.loading).isEmpty)
}

@Test func onlySecureAddressesAreLoaded() {
    #expect(L01LivePicture.remoteURL(nil) == nil)
    #expect(L01LivePicture.remoteURL("") == nil)
    #expect(L01LivePicture.remoteURL("http://picture.invalid/a.jpg") == nil)
    #expect(L01LivePicture.remoteURL(" https://picture.invalid/a.jpg ") == address)
}

@Test func bundledPicturesAreFoundWithoutReadingThem() {
    #expect(CheinAssets.isBundled("fe-night.jpg"))
    #expect(!CheinAssets.isBundled(""))
    #expect(!CheinAssets.isBundled("no-such-picture.jpg"))
}

#if canImport(UIKit)
/// Loading off the main thread gives the same picture, and the header size matches it, so layouts do not move.
@Test func loadedPictureIsKeptAndKeepsItsSize() async throws {
    let path = "shanghai-slice.jpg"
    let size = try #require(CheinAssets.pixelSize(path))
    let image = try #require(await CheinAssets.load(path))
    #expect(CheinAssets.cached(path) != nil)
    #expect(abs(image.size.width / image.size.height - size.width / size.height) < 0.001)
    #expect(await CheinAssets.load("no-such-picture.jpg") == nil)
}
#endif
