import CheinRoute
import Foundation

/// studio2-versions: loads the versions, puts an older one back, sends and withdraws an appeal.
/// Every change comes from the source's answer; the page never shows a success the server did not give.
@MainActor
final class Studio2VersionsStore: ObservableObject {
    enum Phase: Equatable {
        case loading
        case ready
        /// The routes are not on the server yet.
        case notOpen
        case signedOut
        /// The story has no version yet.
        case empty
        case failed
    }

    let draftID: String
    private let source: Studio2VersionsSource

    @Published private(set) var phase: Phase = .loading
    @Published private(set) var list = Studio2VersionsList(versions: [], defaultID: nil)
    @Published var selectedID: String?
    @Published private(set) var restoring = false
    @Published private(set) var restoreFailed = false
    /// The appeal being written. Kept when the sheet closes; cleared once sent.
    @Published var appealText = ""
    @Published private(set) var appealBusy = false
    @Published private(set) var appealFailed = false

    /// A sheet opens clean: no error line from an earlier try.
    func clearRestoreError() { restoreFailed = false }
    func clearAppealError() { appealFailed = false }

    init(draftID: String, source: Studio2VersionsSource) {
        self.draftID = draftID
        self.source = source
    }

    /// The registered live source; in Debug without a session, the sample for `state`; otherwise "not open yet".
    static func makeSource(state: String) -> Studio2VersionsSource {
        switch CheinData.source(Studio2VersionsSource.self, page: "studio2-versions") {
        case .live(let source):
            return source
        case .sample:
            #if DEBUG
            return Studio2VersionsSampleSource(state: state)
            #else
            return Studio2VersionsClosedSource()
            #endif
        case .unavailable:
            return Studio2VersionsClosedSource()
        }
    }

    var ordered: [Studio2VersionsVersion] { Studio2VersionsLogic.ordered(list) }
    var selected: Studio2VersionsVersion? { list.versions.first { $0.id == selectedID } ?? ordered.first }
    var liveNumber: Int? { Studio2VersionsLogic.liveNumber(list) }

    func version(_ id: String) -> Studio2VersionsVersion? { list.versions.first { $0.id == id } }

    func load() async {
        phase = .loading
        do {
            let fresh = try await source.versions(draftID: draftID)
            list = fresh
            if selectedID == nil || !fresh.versions.contains(where: { $0.id == selectedID }) {
                selectedID = Studio2VersionsLogic.initialSelection(fresh)
            }
            phase = fresh.versions.isEmpty ? .empty : .ready
        } catch let failure as Studio2VersionsFailure {
            switch failure {
            case .notOpen: phase = .notOpen
            case .signedOut: phase = .signedOut
            case .unavailable: phase = .failed
            }
        } catch {
            phase = .failed
        }
    }

    /// Makes `versionID` the default. True only when the server answered with that version as the default.
    func restore(_ versionID: String, reason: Studio2VersionsReason?) async -> Bool {
        guard let reason, Studio2VersionsLogic.canRestore(versionID, in: list, reason: reason), !restoring else { return false }
        restoring = true
        restoreFailed = false
        defer { restoring = false }
        do {
            let fresh = try await source.publish(draftID: draftID, versionID: versionID, reason: reason)
            list = fresh
            guard Studio2VersionsLogic.liveID(fresh) == versionID else {
                restoreFailed = true
                return false
            }
            selectedID = versionID
            return true
        } catch {
            restoreFailed = true
            return false
        }
    }

    func sendAppeal(_ versionID: String) async -> Bool {
        guard let version = version(versionID), Studio2VersionsLogic.canAppeal(version, in: list),
              Studio2VersionsLogic.appealIsValid(appealText), !appealBusy else { return false }
        appealBusy = true
        appealFailed = false
        defer { appealBusy = false }
        do {
            let text = appealText.trimmingCharacters(in: .whitespacesAndNewlines)
            let appeal = try await source.appeal(draftID: draftID, versionID: versionID, text: text)
            set(appeal, on: versionID)
            appealText = ""
            return true
        } catch {
            appealFailed = true
            return false
        }
    }

    /// Withdraws the sent appeal. This uses up the version's one appeal: afterwards it reads 申诉已撤回.
    func withdrawAppeal(_ versionID: String) async -> Bool {
        guard let appeal = version(versionID)?.appeal, appeal.state == .sent, !appealBusy else { return false }
        appealBusy = true
        appealFailed = false
        defer { appealBusy = false }
        do {
            try await source.withdrawAppeal(draftID: draftID, versionID: versionID)
            set(Studio2VersionsAppeal(state: .withdrawn, text: appeal.text), on: versionID)
            return true
        } catch {
            appealFailed = true
            return false
        }
    }

    private func set(_ appeal: Studio2VersionsAppeal?, on versionID: String) {
        guard let index = list.versions.firstIndex(where: { $0.id == versionID }) else { return }
        list.versions[index].appeal = appeal
    }
}

#if DEBUG
/// Previews, CheinHost and tests only (never in Release): original fiction, matching the HTML page's states.
@MainActor
final class Studio2VersionsSampleSource: Studio2VersionsSource {
    private var list: Studio2VersionsList
    private let state: String

    init(state: String) {
        self.state = state
        list = Self.list(for: state)
    }

    static let chapters = [
        Studio2VersionsChapterText(id: "c1", title: "外滩源", text: "雨停的时候，你在外滩源 33 号门口捡到一封没有署名的信。"),
        Studio2VersionsChapterText(id: "c2", title: "钟楼下", text: "信封里只有一张旧船票，背面用铅笔写着一行地址。"),
        Studio2VersionsChapterText(id: "c3", title: "靠窗的位子", text: "老板说，那封信是楼上的住客留下的。你翻开登记簿，周德明，四楼 402 室。"),
        Studio2VersionsChapterText(id: "c4", title: "外白渡桥", text: "桥上的风很大。信的最后一行，终于看清了。")
    ]
    static let quote = "周德明，四楼 402 室。"
    static var note: Studio2VersionsNote {
        let text = chapters[2].text
        let start = text.range(of: quote).map { text.unicodeScalars[..<$0.lowerBound].count } ?? 0
        return Studio2VersionsNote(chapterID: "c3", start: start, length: quote.unicodeScalars.count, quote: quote,
                                   text: "这里像真人的姓名和门牌。换成虚构的，或者删掉。")
    }

    static func day(_ month: Int, _ day: Int) -> Date? {
        DateComponents(calendar: Calendar(identifier: .gregorian), year: 2026, month: month, day: day).date
    }

    static func list(for state: String) -> Studio2VersionsList {
        let appealText = "周德明是我编的人物，这栋楼也没有四楼。"
        var v4 = Studio2VersionsVersion(id: "v4", number: 4, change: "第 4 章加了桥上的结局", status: .returned, date: day(12, 21),
                                        coverURL: "fe-night.jpg", feedback: note.text, notes: [note], chapters: chapters)
        switch state {
        case "note-plain": v4.notes = nil
        case "note-moved":
            var moved = chapters
            moved[2].text = "老板说，那封信是楼上的住客留下的。你翻开登记簿，上面只写着：四楼。"
            v4.chapters = moved
        case "appeal-withdrawn": v4.appeal = .init(state: .withdrawn, text: appealText)
        case "appeal-sent": v4.appeal = .init(state: .sent, text: appealText)
        case "appeal-accepted":
            v4.appeal = .init(state: .accepted, text: appealText)
            v4.status = .inReview // accepted: back to review, not approved
        case "appeal-refused": v4.appeal = .init(state: .refused, text: appealText, reply: "门牌和真实的楼一样。换一个门牌号就可以。")
        case "in-review":
            v4.status = .inReview
            v4.feedback = nil
            v4.notes = nil
        default: break
        }
        if state == "single" {
            return Studio2VersionsList(versions: [
                .init(id: "v1", number: 1, change: "第一次上线", status: .approved, date: day(12, 6), coverURL: "gameplay/xm-sh-rockbund.jpg")
            ], defaultID: "v1", appealsOpen: true)
        }
        return Studio2VersionsList(versions: [
            v4,
            .init(id: "v3", number: 3, change: "第 3 章换了提示", status: .approved, date: day(12, 13), coverURL: "fe-night.jpg"),
            .init(id: "v2", number: 2, change: "第 2 章加了分支", status: .approved, date: day(12, 6), coverURL: "gameplay/xm-sh-rockbund.jpg"),
            .init(id: "v1", number: 1, change: "第一次上线", status: .approved, date: day(11, 29), coverURL: "gameplay/xm-sh-rockbund.jpg")
        ], defaultID: state == "restored" ? "v2" : "v3", appealsOpen: true)
    }

    func versions(draftID: String) async throws -> Studio2VersionsList {
        switch state {
        case "loading":
            try await Task.sleep(nanoseconds: 3_600_000_000_000)
            return list
        case "error": throw Studio2VersionsFailure.unavailable
        case "closed": throw Studio2VersionsFailure.notOpen
        default: return list
        }
    }

    func publish(draftID: String, versionID: String, reason: Studio2VersionsReason) async throws -> Studio2VersionsList {
        guard list.versions.contains(where: { $0.id == versionID && $0.status == .approved }) else {
            throw Studio2VersionsFailure.unavailable
        }
        list.defaultID = versionID
        return list
    }

    func appeal(draftID: String, versionID: String, text: String) async throws -> Studio2VersionsAppeal {
        let appeal = Studio2VersionsAppeal(state: .sent, text: text)
        if let index = list.versions.firstIndex(where: { $0.id == versionID }) { list.versions[index].appeal = appeal }
        return appeal
    }

    func withdrawAppeal(draftID: String, versionID: String) async throws {
        if let index = list.versions.firstIndex(where: { $0.id == versionID }), let sent = list.versions[index].appeal {
            list.versions[index].appeal = Studio2VersionsAppeal(state: .withdrawn, text: sent.text)
        }
    }
}
#endif
