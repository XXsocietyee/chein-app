import CheinAssets
import CheinDesign
import SwiftUI

/// QA-404: where a card's picture comes from. Sample data (fixtures, CheinHost, `--fixture-world`, previews) keeps its
/// bundled prototype picture; live data never shows one, so a slow or failed cover can't pass for the club's own.
enum L01Cover: Equatable, Sendable {
    /// Fixture data: the caller's bundled prototype picture.
    case sample
    /// Server data: its cover address (nil or blank = none sent) and the page's own "no cover" picture, if it has one.
    case live(url: String?, none: String? = nil)

    /// What to draw, decided once for every L01 card.
    enum Shown: Equatable {
        /// Load this https cover over the neutral fill.
        case remote(URL)
        /// The neutral card fill (http, broken address, or no cover and no page default).
        case neutral
        /// The page's own default cover for a live item without one (`club_cover_default.jpg`).
        case fallback(String)
        /// The bundled prototype picture (sample data only).
        case sample(String)
    }

    func shown(sample picture: String) -> Shown {
        switch self {
        case .sample:
            return .sample(picture)
        case .live(let url, let none):
            let text = url?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if text.isEmpty { return none.map(Shown.fallback) ?? .neutral }
            #if DEBUG
            // The scripted live pages of the picture runs name bundled pictures; a server never sends a bare file name.
            if !text.contains("://"), !text.hasPrefix("/"), text.hasSuffix(".jpg") { return .sample(text) }
            #endif
            return L01LivePicture.remoteURL(text).map(Shown.remote) ?? .neutral
        }
    }
}

/// A card picture: the bundled prototype picture for sample data, the live cover for live data. A live cover shows the
/// shared stand-in (`CheinPicturePlaceholder`) while it loads, when it fails and without an address, never a bundled photo.
struct L01LivePicture: View {
    let cover: L01Cover
    let sample: String
    var mode: ContentMode = .fill
    var title = ""
    var symbol = "photo"

    init(_ cover: L01Cover, sample: String, mode: ContentMode = .fill, title: String = "", symbol: String = "photo") {
        self.cover = cover
        self.sample = sample
        self.mode = mode
        self.title = title
        self.symbol = symbol
    }

    /// A path that is either a bundled picture or a live address (live 帖文 photos).
    init(path: String, mode: ContentMode = .fill) {
        if path.contains("://") {
            self.init(.live(url: path), sample: "", mode: mode)
        } else {
            self.init(.sample, sample: path, mode: mode)
        }
    }

    var body: some View {
        switch cover.shown(sample: sample) {
        case .sample(let path), .fallback(let path):
            CheinPicture(path, mode: mode)
                .accessibilityHidden(true)
        case .neutral:
            CheinPicturePlaceholder(.noAddress, title: title, symbol: symbol, fill: CheinPaper.well, ink: CheinPaper.ink2)
        case .remote(let remote):
            CheinRemotePicture(url: remote, mode: mode, title: title, symbol: symbol, fill: CheinPaper.well, ink: CheinPaper.ink2)
        }
    }

    /// Only absolute https pictures with a host are loaded.
    nonisolated static func remoteURL(_ raw: String?) -> URL? {
        guard let raw else { return nil }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.lowercased().hasPrefix("https://"), let url = URL(string: text),
              let host = url.host, !host.isEmpty else { return nil }
        return url
    }
}
