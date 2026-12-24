import ImageIO
import SRCore
import SRPetPick
import SwiftUI

/// 不动的那张。解开过的留着，中间那只换成会动的、再换回来都不闪。
struct PetStill: View {
    let pet: Pet
    let size: Pet.StillSize
    @State private var stills = PetStills.shared

    var body: some View {
        let url = pet.still(size)
        ZStack {
            if let image = stills.images[url] { Image(decorative: image, scale: 1).resizable().scaledToFit() } else { Color.clear }
        }
        .accessibilityHidden(true)
        .task(id: url) { await stills.load(url) }
    }
}

/// 一共就十张小图，连着用不清。
@MainActor @Observable
final class PetStills {
    static let shared = PetStills()
    private(set) var images: [URL: CGImage] = [:]

    func load(_ url: URL) async {
        guard images[url] == nil, let image = await Self.fetch(url) else { return }
        images[url] = image
    }

    /// 在后台取、在后台就解好，画面拿到的是能直接画的，不在滑的时候才解。做法和 `PetSheetStore` 一样。
    private nonisolated static func fetch(_ url: URL) async -> CGImage? {
        guard let (data, response) = try? await URLSession.shared.data(from: url), (response as? HTTPURLResponse)?.statusCode == 200,
              let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }
}
