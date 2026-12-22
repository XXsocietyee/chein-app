import Foundation

#if DEBUG
/// Sample pictures from the approved drawing (chat 外滩夜行, 48 pictures over five Saturdays). Previews, CheinHost and
/// unit tests only; a release build never lists them (handoff/u3 README rule 6).
enum U3ChatPhotosSamples {
    /// Drawing names → bundled prototype pictures (README image map). p1 / p14 / p17 have no file: p7 / p11 / p5.
    static let pictures: [String: String] = [
        "p5": "gameplay/cover-9913601.jpg", "p7": "gameplay/cover-9914301.jpg", "p8": "gameplay/cover-9914401.jpg",
        "p11": "gameplay/cover-9915101.jpg", "p12": "fe-night.jpg", "p13": "shanghai-slice.jpg", "p16": "midlife-day.jpg",
        "p19": "treasure-hunter.jpg", "p20": "gameplay/xm-sh.jpg", "p21": "club_apply_hero.jpg"
    ]
    static let people: [String: String] = ["u3-zhou": "老周", "u3-lin": "林野", "u3-you": "阿柚", "u3-man": "小满", "me": "我"]
    static let me = "me"

    /// [month, day, count, the first pictures as drawn]
    private static let days: [(Int, Int, Int, [String])] = [
        (12, 19, 14, ["p21", "p12", "p20", "p11", "p8", "p5"]),
        (12, 12, 9, ["p16", "p13", "p19", "p11", "p7", "p5"]),
        (12, 5, 11, ["p8", "p20", "p12", "p21", "p13"]),
        (11, 28, 8, ["p19", "p7", "p16"]),
        (11, 21, 6, ["p13", "p5"])
    ]
    private static let cycle = ["p12", "p20", "p8", "p13", "p16", "p19", "p7", "p5", "p11", "p21"]
    private static let senders = ["u3-zhou", "u3-lin", "u3-you", "me", "u3-man"]

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        return calendar
    }

    /// As chat messages (oldest first, like a chat), with one picture under review per day, one removed and one from
    /// a blocked person, which the page must never list.
    static func messages() -> [U3ChatPhotosMessage] {
        var out: [U3ChatPhotosMessage] = []
        for (dayIndex, day) in days.enumerated() {
            let (month, date, count, head) = day
            for index in 0..<count {
                let name = index < head.count ? head[index] : cycle[(index * 3 + dayIndex) % cycle.count]
                let minutes = 20 * 60 + 14 - index * 7 - dayIndex * 11
                let sender = dayIndex == 0 && index == 0 ? "u3-zhou" : senders[(index + dayIndex) % senders.count]
                out.append(message(id: "m-\(dayIndex)-\(index)", sender: sender, month: month, day: date, minutes: minutes, picture: name))
                if index == 2 {
                    out.append(U3ChatPhotosMessage(id: "t-\(dayIndex)", senderID: "u3-lin", senderName: "林野", isMine: false,
                                                   sentAt: at(month, date, minutes - 1), content: .other))
                }
            }
            out.append(message(id: "m-\(dayIndex)-r", sender: "u3-lin", month: month, day: date, minutes: 9 * 60 + 1, picture: "p7", moderation: .underReview))
            if dayIndex == 1 { out.append(message(id: "m-1-x", sender: "u3-you", month: month, day: date, minutes: 9 * 60 + 2, picture: "p8", moderation: .removed)) }
            if dayIndex == 2 { out.append(message(id: "m-2-b", sender: "u3-blocked", month: month, day: date, minutes: 9 * 60 + 3, picture: "p12")) }
        }
        return out.sorted { $0.sentAt < $1.sentAt }
    }

    static let blocked: Set<String> = ["u3-blocked"]

    /// The future server list, in pages of `limit`, with the total. Like the server, it already leaves out pictures
    /// under review, removed, or from blocked people.
    static func mediaSource(only: Int? = nil) -> U3ChatPhotosMediaSource {
        let shown = messages().compactMap(\.photo)
            .filter { $0.moderation == .visible && !blocked.contains($0.senderID) }
            .sorted(by: U3ChatPhotosItem.newestFirst)
        let list = only.map { Array(shown.prefix($0)) } ?? shown
        let total = list.count
        return U3ChatPhotosMediaSource { before, limit in
            let start = before.flatMap { id in list.firstIndex { $0.id == id }.map { $0 + 1 } } ?? 0
            let slice = Array(list.dropFirst(start).prefix(limit))
            let next = start + slice.count < list.count ? slice.last?.id : nil
            return U3ChatPhotosPage(items: slice, nextCursor: next, total: total)
        }
    }

    /// Today's path: the newest 30 messages are on the phone, older ones come 30 at a time.
    static func messagesSource() -> U3ChatPhotosMessagesSource {
        let all = messages()
        let loaded = Array(all.suffix(30))
        let older = Array(all.dropLast(30))
        return U3ChatPhotosMessagesSource(loaded: loaded, messagesPerFetch: 30) { before, limit in
            let end = before.flatMap { id in older.firstIndex { $0.id == id } } ?? older.count
            let start = max(0, end - limit)
            let batch = Array(older[start..<end])
            return U3ChatPhotosMessageBatch(messages: batch, olderCursor: start > 0 ? batch.first?.id : nil)
        }
    }

    private static func at(_ month: Int, _ day: Int, _ minutes: Int) -> Date {
        let parts = DateComponents(year: 2026, month: month, day: day, hour: minutes / 60, minute: minutes % 60)
        return calendar.date(from: parts) ?? Date(timeIntervalSince1970: 0)
    }

    private static func message(id: String, sender: String, month: Int, day: Int, minutes: Int, picture: String,
                                moderation: U3ChatPhotosModeration = .visible) -> U3ChatPhotosMessage {
        U3ChatPhotosMessage(id: id, senderID: sender, senderName: people[sender] ?? "路人", isMine: sender == me,
                            sentAt: at(month, day, minutes),
                            content: .picture(.asset(pictures[picture] ?? "fe-night.jpg"), width: 1080, height: 1440),
                            moderation: moderation)
    }
}
#endif
