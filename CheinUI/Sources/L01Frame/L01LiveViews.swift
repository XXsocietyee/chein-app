import CheinAssets
import CheinDesign
import SwiftUI

/// A bundled prototype picture with the live cover on top once it loads. With no URL (sample data) it is
/// exactly `CheinPicture(local)`; a failed or slow remote image keeps the local picture underneath.
struct L01LivePicture: View {
    let local: String
    let url: String?
    var mode: ContentMode = .fill

    init(local: String, url: String?, mode: ContentMode = .fill) {
        self.local = local
        self.url = url
        self.mode = mode
    }

    /// A path that is either a bundled picture or a live https URL (live 帖文 photos).
    init(path: String, mode: ContentMode = .fill) {
        if L01LivePicture.remoteURL(path) != nil {
            self.init(local: "", url: path, mode: mode)
        } else {
            self.init(local: path, url: nil, mode: mode)
        }
    }

    var body: some View {
        ZStack {
            CheinPicture(local, mode: mode)
            if let remote = L01LivePicture.remoteURL(url) {
                CheinAsyncImage(url: remote) { phase in
                    if let image = phase.image {
                        Color.clear.overlay {
                            image.resizable().aspectRatio(contentMode: mode)
                        }
                        .clipped()
                    } else {
                        Color.clear
                    }
                }
                .accessibilityHidden(true)
            }
        }
    }

    /// Only absolute https pictures are loaded.
    static func remoteURL(_ raw: String?) -> URL? {
        guard let raw else { return nil }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.lowercased().hasPrefix("https://"), let url = URL(string: text) else { return nil }
        return url
    }
}

/// Only the live cover, for laying over an existing prototype photo view; draws nothing until it loads.
struct L01LiveCoverOverlay: View {
    let url: String?

    var body: some View {
        if let remote = L01LivePicture.remoteURL(url) {
            CheinAsyncImage(url: remote) { phase in
                if let image = phase.image {
                    Color.clear.overlay {
                        image.resizable().aspectRatio(contentMode: .fill)
                    }
                    .clipped()
                } else {
                    Color.clear
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
