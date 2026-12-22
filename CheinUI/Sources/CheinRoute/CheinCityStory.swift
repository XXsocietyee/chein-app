/// Where the player is in City Orienteering, as `L19CityPetScreen` shows it. Nothing fills it now: the owner took the pet screen
/// out of the game on 12-22 (the pet has its own button inside the game).
public struct CheinCityStory: Equatable, Sendable {
    public let themeID: String
    public let themeName: String
    public let chapter: String
    public let stopsDone: Int
    public let stopsTotal: Int
    /// nil after the last stop.
    public let nextStop: String?
    public let character: String
    /// The character's first line, the questions the page offers, and its lines for when it has no other answer.
    public let opening: String
    public let questions: [String]
    public let replies: [String]

    public init(
        themeID: String, themeName: String, chapter: String, stopsDone: Int, stopsTotal: Int, nextStop: String?,
        character: String, opening: String, questions: [String], replies: [String]
    ) {
        self.themeID = themeID
        self.themeName = themeName
        self.chapter = chapter
        self.stopsDone = stopsDone
        self.stopsTotal = stopsTotal
        self.nextStop = nextStop
        self.character = character
        self.opening = opening
        self.questions = questions
        self.replies = replies
    }
}
