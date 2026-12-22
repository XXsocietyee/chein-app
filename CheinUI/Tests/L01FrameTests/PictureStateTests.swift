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
/// The size read from the file header matches the loaded picture's shape, so layouts do not move.
@Test func headerSizeMatchesTheLoadedPicture() async throws {
    let path = "shanghai-slice.jpg"
    let size = try #require(CheinAssets.pixelSize(path))
    let loaded = await CheinImagePipeline.shared.image(.bundle(path), points: CGSize(width: 200, height: 200), scale: 2)
    let image = try #require(loaded)
    #expect(abs(CGFloat(image.width) / CGFloat(image.height) - size.width / size.height) < 0.02)
    #expect(CheinAssets.pixelSize("no-such-picture.jpg") == nil)
}
#endif
