import CheinDesign
import CheinRoute
import CoreGraphics
import Foundation

// MARK: - Data

/// `CheinLoad.failed(message:)` value for a guest: the shelf shows the sign-in row.
public let L19CityPetSignedOut = "signed-out"

/// What the pet screen reads from the app. The live version is `App/CheinDataL19CityPetLive.swift`; previews, CheinHost and
/// tests use `L19CityPetFixtureData` (Debug only).
@MainActor public protocol L19CityPetData: AnyObject {
    /// The signed-in account, as a key for what is kept on this phone; nil for a guest.
    var l19CityPetAccount: String? { get }
    /// What this account has really found, newest first: object cards and district stamps.
    func l19CityPetShelf() async -> CheinLoad<[L19CityPetFind]>
    /// Metres the app itself recorded for this walk, or nil when it recorded none (the letter then leaves the line out).
    func l19CityPetWalkedMeters(pageID: String) -> Double?
    /// The app's own sign-in, then back here.
    func l19CityPetSignIn()
}

public struct L19CityPetFind: Sendable, Equatable, Identifiable {
    public enum Kind: String, Sendable { case objectCard, stamp, ending }

    public let id: String
    public let kind: Kind
    public let title: String
    /// An approved https picture, or "" when there is none.
    public let picture: String

    public init(id: String, kind: Kind, title: String, picture: String) {
        self.id = id
        self.kind = kind
        self.title = title
        self.picture = picture
    }
}

#if DEBUG
@MainActor public final class L19CityPetFixtureData: L19CityPetData {
    public var l19CityPetAccount: String?
    public var shelf: CheinLoad<[L19CityPetFind]>
    public var meters: Double?

    public init(account: String? = "fixture", shelf: CheinLoad<[L19CityPetFind]> = .loaded([
        L19CityPetFind(id: "o1", kind: .objectCard, title: "老邮筒", picture: ""),
        L19CityPetFind(id: "s1", kind: .stamp, title: "永嘉路", picture: ""),
    ]), meters: Double? = 1_240) {
        l19CityPetAccount = account
        self.shelf = shelf
        self.meters = meters
    }

    public func l19CityPetShelf() async -> CheinLoad<[L19CityPetFind]> { shelf }
    public func l19CityPetWalkedMeters(pageID: String) -> Double? { meters }
    public func l19CityPetSignIn() { l19CityPetAccount = "fixture" }
}
#endif

// MARK: - Rules

/// The pet's pure rules. Tested in L19GamesTests/CityPetTests.
public enum L19CityPetRules {
    public enum Figure: String, Sendable, CaseIterable { case cat, postman, clock, grandpa, meter }

    /// The owner's theme ids (`proto/games/world/index.html`, `EXTRA`). Anything else has no drawn character.
    public static func figure(themeID: String?) -> Figure? {
        switch themeID {
        case "9914601": return .cat
        case "9913301": return .postman
        case "9913601": return .clock
        case "9914001": return .grandpa
        case "9914301": return .meter
        default: return nil
        }
    }

    public enum Pose: Int, Sendable { case stand = 0, rest = 1, walk = 2, look = 3 }

    /// The still in CheinAssets (`city-pet/…`). Only the cat has four poses; the others have one.
    public static func picture(_ figure: Figure, pose: Pose = .stand) -> String {
        figure == .cat ? "city-pet/cat\(pose.rawValue).png" : "city-pet/\(figure.rawValue)0.png"
    }

    /// What the pet says after `said` taps: the opening first, then the replies in the owner's own order
    /// (`c.fb[S.chat.length % c.fb.length]`). Nothing else, so it never gives a clue or an answer.
    public static func line(_ story: CheinCityStory, said: Int) -> String {
        guard said > 0, !story.replies.isEmpty else { return story.opening }
        return story.replies[(said - 1) % story.replies.count]
    }

    /// The last stop is done: 收工 is offered under the figure.
    public static func finished(_ story: CheinCityStory) -> Bool {
        story.stopsDone >= story.stopsTotal && story.nextStop == nil
    }

    // MARK: 它记得

    public struct Answer: Sendable, Equatable {
        public let id: String
        public let label: CheinCopy
        /// What is kept, as the row says it.
        public let kept: CheinCopy
    }

    public struct Question: Sendable, Equatable, Identifiable {
        public let id: String
        public let prompt: CheinCopy
        public let answers: [Answer]
    }

    /// Fixed questions about taste only: never health, home, money, work or other people.
    public static let questions: [Question] = [
        Question(id: "quiet", prompt: CheinCopy(zh: "刚才那段路，你喜欢安静点还是热闹点？", en: "That last stretch: quiet or lively?"), answers: [
            Answer(id: "quiet", label: CheinCopy(zh: "安静的路", en: "Quiet streets"), kept: CheinCopy(zh: "喜欢安静的路", en: "Likes quiet streets")),
            Answer(id: "lively", label: CheinCopy(zh: "热闹的街", en: "Lively streets"), kept: CheinCopy(zh: "喜欢热闹的街", en: "Likes lively streets")),
        ]),
        Question(id: "stairs", prompt: CheinCopy(zh: "要是路上有楼梯呢？", en: "And if there are stairs?"), answers: [
            Answer(id: "fine", label: CheinCopy(zh: "爬就爬", en: "Stairs are fine"), kept: CheinCopy(zh: "楼梯不在话下", en: "Doesn't mind stairs")),
            Answer(id: "no", label: CheinCopy(zh: "能不爬就不爬", en: "Rather not"), kept: CheinCopy(zh: "不爬楼梯", en: "No stairs")),
        ]),
        Question(id: "coffee", prompt: CheinCopy(zh: "路过咖啡馆，你会进去吗？", en: "Passing a café, do you go in?"), answers: [
            Answer(id: "stay", label: CheinCopy(zh: "多坐会儿", en: "Stay a while"), kept: CheinCopy(zh: "咖啡馆可以多坐会儿", en: "Happy to sit in cafés")),
            Answer(id: "go", label: CheinCopy(zh: "带一杯走", en: "Take one to go"), kept: CheinCopy(zh: "咖啡带走就好", en: "Coffee to go")),
            Answer(id: "none", label: CheinCopy(zh: "不喝咖啡", en: "No coffee"), kept: CheinCopy(zh: "不喝咖啡", en: "No coffee")),
        ]),
        Question(id: "old", prompt: CheinCopy(zh: "老房子和新店，你多看哪个？", en: "Old houses or new shops: which do you look at?"), answers: [
            Answer(id: "old", label: CheinCopy(zh: "老房子", en: "Old houses"), kept: CheinCopy(zh: "爱看老房子", en: "Loves old houses")),
            Answer(id: "new", label: CheinCopy(zh: "新店", en: "New shops"), kept: CheinCopy(zh: "爱逛新店", en: "Likes new shops")),
        ]),
    ]

    /// At most one question after a finished stop: only when a stop was finished since the last question for this
    /// theme, and only a question that was neither answered nor skipped.
    public static func question(stopsDone: Int, askedAt: Int?, done: Set<String>) -> Question? {
        guard stopsDone > 0, stopsDone > (askedAt ?? 0) else { return nil }
        return questions.first { !done.contains($0.id) }
    }

    /// The stop just finished: the one that was next before the story moved on. nil when it is not known (the screen
    /// first saw the story after that stop) or the story has not moved.
    public static func finishedStop(previousNext: String?, nextNow: String?) -> String? {
        guard let previousNext, !previousNext.isEmpty, previousNext != nextNow else { return nil }
        return previousNext
    }

    public static func kept(_ memory: L19CityPetMemory) -> CheinCopy? {
        questions.first { $0.id == memory.questionID }?.answers.first { $0.id == memory.answerID }?.kept
    }

    /// "永嘉路那次你说的", or the stop number when the place is not known.
    public static func said(_ memory: L19CityPetMemory) -> CheinCopy {
        if let place = memory.place, !place.isEmpty {
            return CheinCopy(zh: "\(place)那次你说的", en: "You said it at \(place)")
        }
        return CheinCopy(zh: "第 \(memory.stop) 站那次你说的", en: "You said it at stop \(memory.stop)")
    }

    // MARK: 收工

    private static let digits = ["零", "一", "两", "三", "四", "五", "六", "七", "八", "九", "十"]

    /// Small counts in words, as the letter writes them (八站去了六站).
    public static func chinese(_ n: Int) -> String {
        if n >= 0 && n <= 10 { return digits[n] }
        if n < 20 { return "十" + (n % 10 == 0 ? "" : (n % 10 == 2 ? "二" : digits[n % 10])) }
        return String(n)
    }

    /// The letter's two paragraphs, from fixed sentences and real numbers only. The distance line is there only when the
    /// app recorded this walk.
    public static func letter(_ letter: L19CityPetLetter, lang: CheinLang) -> (first: [String], second: [String]) {
        let left = max(letter.stopsTotal - letter.stopsDone, 0)
        var first: [String] = []
        if let meters = letter.meters, meters.isFinite, meters > 0 {
            let km = String(format: "%.2f", meters / 1_000)
            first.append(lang == .en ? "You walked \(km) km," : "走了 \(km) 公里，")
        }
        if lang == .en {
            first.append("\(letter.stopsDone) of \(letter.stopsTotal) stops done.")
        } else {
            first.append(left == 0 ? "\(chinese(letter.stopsTotal))站都走完了。" : "\(chinese(letter.stopsTotal))站去了\(chinese(letter.stopsDone))站。")
        }
        let second: [String]
        if left == 0 {
            second = lang == .en ? ["Every stop is done.", "See you next time."] : ["一站都没落下。", "下次再一起走。"]
        } else {
            second = lang == .en ? ["The other \(left) will still be here.", "Come back any time."] : ["剩下\(chinese(left))站不会跑。", "哪天想来，再来。"]
        }
        return (first, second)
    }

    /// The day a letter belongs to (Asia/Shanghai, like the rest of the app's day counts).
    public static func day(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// "12.22" on the postmark.
    public static func postmark(_ day: String) -> String {
        let parts = day.split(separator: "-")
        guard parts.count == 3, let m = Int(parts[1]), let d = Int(parts[2]) else { return day }
        return "\(m).\(d)"
    }
}

// MARK: - Shelf

/// How many finds stand on the shelf: no row scrolls sideways (the pet screen swipes back to Story), so the newest that
/// fit are shown, and the last place is the dashed empty one, or 全部 N when there are more.
public enum L19CityPetShelfFit {
    public static let tile: CGFloat = 92
    public static let gap: CGFloat = 14

    /// Places on a shelf `width` wide (at least two: one find and the end place).
    public static func slots(width: CGFloat) -> Int {
        guard width.isFinite, width > 0 else { return 3 }
        return max(2, Int((width + gap) / (tile + gap)))
    }

    public static func shown(count: Int, width: CGFloat) -> (shown: Int, more: Bool) {
        let room = slots(width: width) - 1
        return count > room ? (room, true) : (count, false)
    }
}

// MARK: - Kept on this phone

public struct L19CityPetMemory: Codable, Sendable, Equatable, Identifiable {
    public let questionID: String
    public let answerID: String
    public let place: String?
    public let stop: Int

    public var id: String { questionID }

    public init(questionID: String, answerID: String, place: String?, stop: Int) {
        self.questionID = questionID
        self.answerID = answerID
        self.place = place
        self.stop = stop
    }
}

public struct L19CityPetLetter: Codable, Sendable, Hashable, Identifiable {
    /// yyyy-MM-dd; one letter per day.
    public let day: String
    public let character: String
    public let stopsDone: Int
    public let stopsTotal: Int
    public let meters: Double?

    public var id: String { day }

    public init(day: String, character: String, stopsDone: Int, stopsTotal: Int, meters: Double?) {
        self.day = day
        self.character = character
        self.stopsDone = stopsDone
        self.stopsTotal = stopsTotal
        self.meters = meters
    }
}

/// What one account keeps on this phone. Never sent anywhere.
public struct L19CityPetBox: Codable, Sendable, Equatable {
    public var memories: [L19CityPetMemory] = []
    public var letters: [L19CityPetLetter] = []
    /// Questions answered or skipped (每题只问一次).
    public var done: [String] = []
    /// Per theme: the stops-done count at which the last question was asked.
    public var askedAt: [String: Int] = [:]

    public init() {}
}

/// When the kept box of an account goes: only when the player signs out or deletes the account. An expired session keeps
/// it (nothing was chosen by the player, and the box is stored per account, so nobody else sees it).
public enum L19CityPetKeepRule {
    public enum Leave: Sendable, Equatable {
        /// The player signed out.
        case signedOut
        /// The session expired (token refused); the player did nothing.
        case expired
        /// The account deletion went through (accepted or completed).
        case deleted
    }

    public static func forgets(_ leave: Leave) -> Bool {
        leave != .expired
    }
}

/// 它记得 and the letters, per account, only on this phone (UserDefaults). The app removes an account's box on sign-out
/// and account deletion (`forget(account:)`, called from the live provider), and keeps it after an expired session.
@MainActor public final class L19CityPetStore {
    public static let shared = L19CityPetStore(defaults: .standard)

    private let defaults: UserDefaults
    private static let prefix = "l19.cityPet.v1."

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public func box(_ account: String) -> L19CityPetBox {
        guard let data = defaults.data(forKey: Self.prefix + account),
              let box = try? JSONDecoder().decode(L19CityPetBox.self, from: data) else { return L19CityPetBox() }
        return box
    }

    public func save(_ box: L19CityPetBox, for account: String) {
        guard let data = try? JSONEncoder().encode(box) else { return }
        defaults.set(data, forKey: Self.prefix + account)
    }

    /// The question was asked at this stop count (also when it gets no answer).
    public func asked(theme: String, at stops: Int, account: String) {
        var b = box(account)
        b.askedAt[theme] = stops
        save(b, for: account)
    }

    public func answer(_ question: L19CityPetRules.Question, _ answer: L19CityPetRules.Answer, place: String?, stop: Int,
                       account: String) {
        var b = box(account)
        b.memories.removeAll { $0.questionID == question.id }
        b.memories.insert(L19CityPetMemory(questionID: question.id, answerID: answer.id, place: place, stop: stop), at: 0)
        if !b.done.contains(question.id) { b.done.append(question.id) }
        save(b, for: account)
    }

    /// 不说: nothing is remembered, and this question is not asked again.
    public func skip(_ question: L19CityPetRules.Question, account: String) {
        var b = box(account)
        if !b.done.contains(question.id) { b.done.append(question.id) }
        save(b, for: account)
    }

    public func forget(_ memory: L19CityPetMemory, account: String) {
        var b = box(account)
        b.memories.removeAll { $0.questionID == memory.questionID }
        save(b, for: account)
    }

    public func forgetAll(account: String) {
        var b = box(account)
        b.memories = []
        save(b, for: account)
    }

    /// 收进柜子: a second letter on the same day replaces that day's letter.
    public func keep(_ letter: L19CityPetLetter, account: String) {
        var b = box(account)
        b.letters.removeAll { $0.day == letter.day }
        b.letters.insert(letter, at: 0)
        save(b, for: account)
    }

    /// Sign-out and account deletion: everything this account kept here goes.
    public func forget(account: String) {
        defaults.removeObject(forKey: Self.prefix + account)
    }
}
