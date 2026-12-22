import Foundation

/// Where the player is in City Orienteering, read from the owner's page for the screens beside it (L19CityStoryProbe).
/// Only what the page itself already shows: no answers, clues or later chapters. Never stored or sent.
public struct CheinCityStory: Equatable, Sendable, Decodable {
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

    /// The probe's answer; nil while no story runs, or when anything in it is not as expected.
    public static func read(_ answer: Any?) -> CheinCityStory? {
        guard let text = answer as? String, text.utf8.count <= 8_192,
              let story = try? JSONDecoder().decode(CheinCityStory.self, from: Data(text.utf8)),
              !story.themeID.isEmpty, !story.themeName.isEmpty, !story.character.isEmpty,
              story.stopsTotal > 0, (0...story.stopsTotal).contains(story.stopsDone),
              story.questions.count <= 6, story.replies.count <= 8 else { return nil }
        return story
    }
}
