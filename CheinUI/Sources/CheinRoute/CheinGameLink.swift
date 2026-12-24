import Foundation

/// G8 (docs/games/GAME-HOST-1222.md): `chein://mp/games/monopoly`, `chein://mp/games/mist` and
/// `chein://mp/games/orienteering` name the owner's city games.
///
/// Parsing grants nothing. The result is only a page id for the frame (`CheinOpenRequest`, never a param), so the game
/// page keeps its own gate (`L19Session.cityGameAllowed`). An App Store build (`CheinCityGames.previewBuild` false)
/// refuses the link like any unknown link; TestFlight and Debug builds (`QUESTIFY_CITY_GAMES_PREVIEW[config=Debug] = YES`)
/// keep it. Any other name, an extra or empty segment, a trailing slash, a query (even an empty one), a fragment, a user,
/// a password or a port is refused here; the app then hands the URL to its chein:// intake, which refuses it as before.
public enum CheinGameLink {
    /// Link name → game page id. The link says `mist`; the page is `city-fog` (`CheinCityGames.pages`).
    public static let pages: [String: String] = [
        "monopoly": "monopoly",
        "mist": "city-fog",
        "orienteering": "orienteering"
    ]

    /// The game's page id for an exact game link; nil for every other URL. Pass a canonical `chein` URL
    /// (the app rewrites the `chengyin` alias first, as its intake does).
    public static func page(for url: URL) -> String? {
        guard url.absoluteString.utf8.count <= 512,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme?.lowercased() == "chein", components.host?.lowercased() == "mp",
              components.user == nil, components.password == nil, components.port == nil,
              components.percentEncodedQuery == nil, components.percentEncodedFragment == nil else { return nil }
        let parts: [String] = components.percentEncodedPath
            .split(separator: "/", omittingEmptySubsequences: false)
            .map(String.init)
        guard parts.count == 3, parts[0].isEmpty, parts[1] == "games" else { return nil }
        return pages[parts[2]]
    }

    /// The frame request for an exact game link: the page id alone, with no params. nil in a build that may not run the
    /// games, so the app's intake refuses the link as it refuses any unknown one.
    public static func request(for url: URL, previewBuild: Bool = CheinCityGames.previewBuild) -> CheinOpenRequest? {
        guard previewBuild, let page = page(for: url) else { return nil }
        return CheinOpenRequest(page: page)
    }
}
