import CheinAssets
import CheinDesign
import SwiftUI

/// A bundled prototype picture with the live cover on top once it loads. With no URL (sample data) it is
/// exactly `CheinPicture(local)`; a slow or failed remote image keeps the local picture, and without one it shows the
/// titled stand-in.
struct L01LivePicture: View {
    let local: String
    let url: String?
    var mode: ContentMode = .fill
    var title = ""
    var symbol = "photo"

    init(local: String, url: String?, mode: ContentMode = .fill, title: String = "", symbol: String = "photo") {
        self.local = local
        self.url = url
        self.mode = mode
        self.title = title
        self.symbol = symbol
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
        CheinRemotePicture(url: L01LivePicture.remoteURL(url), mode: mode) { state in
            if CheinAssets.isBundled(local) {
                CheinPicture(local, mode: mode)
            } else {
                CheinPicturePlaceholder(state, title: title, symbol: symbol, fill: CheinPaper.well, ink: CheinPaper.ink2)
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
