import Foundation
import CheinDesign
import CheinRoute

/// 我的队伍 while nobody is signed in: the page waits for the sign-in, and an invite code (the opened link, or one
/// typed in 输入加入码) waits with it. After the sign-in the page reads again by itself and the code is looked up once.
struct L10SignInGate: Equatable {
    /// What a sign-in resumes: both tabs read again, and `code` (when one waited) is looked up.
    struct Resume: Equatable {
        let code: String?
    }

    private(set) var waits = false
    private(set) var code: String?

    /// The page's first read. Signed in: the code to look up now. Signed out: nothing; the code is kept.
    mutating func open(code: String?, signedIn: Bool) -> String? {
        let given: String? = code.flatMap { (value: String) -> String? in value.isEmpty ? nil : value }
        guard signedIn else {
            waits = true
            if let given { self.code = given }
            return nil
        }
        waits = false
        self.code = nil
        return given
    }

    /// A read or a look-up said signed out. `code` is the code it carried, kept for after the sign-in.
    mutating func refused(code: String? = nil) {
        waits = true
        if let code, !code.isEmpty { self.code = code }
    }

    /// The account is signed in now. Nil when the page was not waiting (nothing to do); otherwise the resume, once.
    mutating func resume(signedIn: Bool) -> Resume? {
        guard signedIn, waits || code != nil else { return nil }
        let pending: String? = code
        waits = false
        code = nil
        return Resume(code: pending)
    }
}

/// What one read of a list does to the page (我的队伍 我的 / 附近招募). `refresh`: rows are on screen (a pull, a return).
enum L10RefreshOutcome<Row: Sendable> {
    /// Still reading: nothing changes.
    case wait
    case rows([Row])
    case empty
    /// Nobody is signed in: the lock with 登录 (a refusal changes the page, also on a refresh).
    case signedOut
    /// A refresh failed on the connection or the server: the rows stay (a pull says 刷新失败，请重试).
    case keep
    /// A first read failed: the page's failure state. `message` is the data layer's key.
    case failed(message: String)

    static func of(_ load: CheinLoad<[Row]>, refresh: Bool) -> L10RefreshOutcome<Row> {
        switch load {
        case .loading:
            return .wait
        case .loaded(let rows):
            return rows.isEmpty ? .empty : .rows(rows)
        case .empty:
            return .empty
        case .failed(let message):
            if L10TeamsDataMessage.isSignedOut(message) { return .signedOut }
            // No roam area is a state of the page, not a failed refresh.
            if refresh && message != L10TeamsDataMessage.locationNeeded { return .keep }
            return .failed(message: message)
        }
    }
}

enum L10Refresh {
    static let failed = CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")
}

/// One face of a row's face stack (`faces(n)` in clubs-b/team.js): at most three.
enum L10FaceMark: Equatable, Sendable {
    /// The prototype's portraits (`L10Faces.all`): review host and previews only.
    case portrait(String)
    /// The member's own picture, when the row carries one (a bundled path or the account's thumbnail).
    case picture(String, name: String)
    /// A letter circle (`L10Avatar(name:)`) for a member the row names.
    case letter(String)
    /// A member the row does not name: a neutral person symbol.
    case person

    static let most = 3

    /// The live app: the leader's name first when the row has it, then the other names; nothing is invented.
    static func live(count: Int?, names: [String], pictures: [String?] = []) -> [L10FaceMark] {
        let named: [String] = names.map { (name: String) -> String in name.trimmingCharacters(in: .whitespacesAndNewlines) }
        let shown: Int = min(most, max(count ?? named.count, named.isEmpty ? 1 : named.count, 1))
        return (0..<shown).map { (index: Int) -> L10FaceMark in
            let name: String = index < named.count ? named[index] : ""
            // The member's own picture also when the row has no name for them.
            if index < pictures.count, let picture = pictures[index], !picture.isEmpty {
                return .picture(picture, name: name)
            }
            return name.isEmpty ? .person : .letter(name)
        }
    }

    /// Previews and the review host: the prototype's portraits, in prototype order.
    static func sample(count: Int, portraits: [String]) -> [L10FaceMark] {
        let shown: Int = min(most, max(count, 1), max(portraits.count, 1))
        return (0..<shown).map { (index: Int) -> L10FaceMark in
            index < portraits.count ? .portrait(portraits[index]) : .person
        }
    }
}

/// team-detail `.td-topic` from `/api/team/info` `session`: the event name, then its time and place. A missing part is
/// left out (never a dash); without any part there is no line.
enum L10EventLine {
    struct Parts: Equatable {
        let title: String
        let subtitle: String?
    }

    static func parts(_ session: L10TeamSessionData?, lang: CheinLang, timeZone: TimeZone = .current) -> Parts? {
        guard let session, !session.isEmpty else { return nil }
        let time: String? = session.start.map { (start: Date) -> String in when(start, lang: lang, timeZone: timeZone) }
        var pieces: [String] = [session.name, time, session.placeName].compactMap { $0 }
        guard !pieces.isEmpty else { return nil }
        let title: String = pieces.removeFirst()
        return Parts(title: title, subtitle: pieces.isEmpty ? nil : pieces.joined(separator: " · "))
    }

    /// 12月13日 周六 19:30 / Sat, Dec 13, 19:30 (team.js `.td-topic` line).
    static func when(_ start: Date, lang: CheinLang, timeZone: TimeZone = .current) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: lang == .en ? "en_US" : "zh_CN")
        format.timeZone = timeZone
        format.setLocalizedDateFormatFromTemplate("MMMdEEEHHmm")
        return format.string(from: start)
    }
}
