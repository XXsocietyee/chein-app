import CheinDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// The small picture of one own photo in 我的照片审核. The row asks for it when it comes on screen and lets it go when it
/// leaves. Without a picture (still loading, refused, failed) the neutral symbol stands there and nothing is said.
struct PrivacyMediaPicture: View {
    static let symbol = "photo"

    let id: String
    @State private var picture: Image?

    var body: some View {
        ZStack {
            if let picture {
                picture
                    .resizable()
                    .scaledToFill()
                    .frame(width: CheinSpace.cta + 2, height: CheinSpace.cta + 2)
                    .clipped()
            } else {
                Image(systemName: Self.symbol)
                    .font(.chein(.title3))
                    .cheinBarText()
                    .foregroundStyle(CheinColor.textSecondary)
            }
        }
        // The row's line names it (图片 and the date).
        .accessibilityHidden(true)
        .task(id: id) { await follow() }
        .onDisappear { picture = nil }
        .onReceive(NotificationCenter.default.publisher(for: L15SettingsMediaPicture.dropped)) { _ in picture = nil }
    }

    private func follow() async {
        guard let data = L15SettingsSource.data else { return }
        while !Task.isCancelled {
            let next: L15SettingsMediaPicture? = await data.privacyMediaPicture(id)
            guard !Task.isCancelled, let next, let image = Self.image(next.data) else { return }
            picture = image
            // The address has ended by then: the picture goes and is asked for again.
            try? await ContinuousClock().sleep(until: next.until)
            picture = nil
        }
    }

    private static func image(_ data: Data) -> Image? {
        #if canImport(UIKit)
        return UIImage(data: data).map { Image(uiImage: $0) }
        #elseif canImport(AppKit)
        return NSImage(data: data).map { Image(nsImage: $0) }
        #else
        return nil
        #endif
    }
}
