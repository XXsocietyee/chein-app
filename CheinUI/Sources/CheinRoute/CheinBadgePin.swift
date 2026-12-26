import Foundation

/// The enamel pins of the badges the server sends no picture for: one list for every page that shows a badge
/// (the badge wall, 成长中心).
public enum CheinBadgePin {
    /// The mini-program's `CODE_TO_GLYPH` (badge-wall/index.js). The files are drawn by the mini-program's enamel-pin.js,
    /// in the gold of the approved HTML.
    public static let names: [String: String] = [
        "FIRST_STEP": "arrival", "TOPIC_CLEAR": "route", "ID_CITY_PROPOSAL": "proposal", "ID_FOUNDING_CIRCLE": "founding",
        "ID_JOINED_CIRCLE": "joined", "ID_GATHERING": "gathering", "ID_FOLLOWED_PATH": "followed",
        "ID_NEW_COMPANION": "companion", "ID_CITY_ALLIANCE": "alliance", "ID_CITY_LIT": "citylit", "ID_ROAM_FIRST": "roam"
    ]

    public static let folder = "roam-journey/pins/"

    public static func file(_ name: String, locked: Bool) -> String { folder + name + (locked ? "-l" : "") + ".webp" }

    /// The pin's picture (CheinAssets), nil for a badge without one.
    public static func path(code: String, locked: Bool) -> String? {
        let place = code.hasPrefix("ROAM_POI_") && !code.dropFirst(9).isEmpty
            && code.dropFirst(9).allSatisfy { ("0"..."9").contains($0) }
        guard let name = names[code] ?? (place ? "citylit" : nil) else { return nil }
        return file(name, locked: locked)
    }
}
