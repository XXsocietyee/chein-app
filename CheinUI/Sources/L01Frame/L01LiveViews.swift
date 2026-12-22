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
            return L01LivePicture.remoteURL(text).map(Shown.remote) ?? .neutral
        }
    }
}

/// A card picture: the bundled prototype picture for sample data, the live cover for live data. A live cover shows the
/// neutral card fill (`CheinPaper.card`, as L08Photo) while it loads and when it fails, never a bundled photo.
struct L01LivePicture: View {
    let cover: L01Cover
    let sample: String
    var mode: ContentMode = .fill

    init(_ cover: L01Cover, sample: String, mode: ContentMode = .fill) {
        self.cover = cover
        self.sample = sample
        self.mode = mode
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
        case .neutral:
            CheinPaper.card
                .accessibilityHidden(true)
        case .remote(let remote):
            CheinAsyncImage(url: remote) { phase in
                if let image = phase.image {
                    Color.clear.overlay {
                        image.resizable().aspectRatio(contentMode: mode)
                    }
                    .clipped()
                } else {
                    CheinPaper.card
                }
            }
            .accessibilityHidden(true)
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

/// Only the live cover, for a live-only row that has its own plain background (我的 orders); draws nothing until it
/// loads. Never lay it over a bundled photo: use `L01LivePicture` with an `L01Cover` instead (QA-404).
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
