import CheinRoute
import SwiftUI
import CheinDesign

// MARK: - club-detail 成员与活动概况 with live numbers (plays, completions, completion rate)

/// One club's overview numbers as the server counts them (the old `ClubStatsOverviewView` read). A number the server
/// does not send is nil and is left out of the row, never shown as 0.
public struct L08ClubNumbers: Equatable, Sendable {
    public let plays: Int?
    public let completions: Int?
    /// The completion rate in percent (0…100) as the server sends it; nil when unknown or nobody has played yet.
    public let ratePercent: Double?

    public init(plays: Int?, completions: Int?, ratePercent: Double?) {
        self.plays = plays
        self.completions = completions
        self.ratePercent = ratePercent
    }
}

/// The answer to one numbers read.
public enum L08ClubNumbersResult: Equatable, Sendable {
    case loaded(L08ClubNumbers)
    /// The viewer may not read the club's numbers (only the owner may), or is signed out.
    case refused
    case failed(offline: Bool)
}

/// The live reader of a club's numbers. The app registers it where the read is admitted; nothing registered (previews,
/// review host, tests) or `clubNumbersAvailable` false (a build without the China host) hides the live numbers.
@MainActor public protocol L08ClubNumbersData: AnyObject {
    var clubNumbersAvailable: Bool { get }
    /// The signed-in account the reads belong to (nil when signed out): an answer for another account is dropped.
    var clubNumbersAccount: String? { get }
    func clubNumbers(clubID: Int) async -> L08ClubNumbersResult
}

/// Which read an answer belongs to. A pull starts a new one.
struct L08ClubNumbersKey: Hashable {
    let account: String
    let clubID: Int
    let pull: Int
}

/// One number cell of the row: its text and VoiceOver label.
struct L08ClubNumberCell: Equatable, Identifiable {
    let id: String
    let value: String
    let title: CheinCopy
    let spoken: CheinCopy
}

enum L08ClubNumbersRules {
    /// The live numbers show only for the owner of a live club, where the reader is registered and available.
    static func shown(owner: Bool, live: Bool, available: Bool) -> Bool {
        owner && live && available
    }

    /// An answer is used only while it is still the read on screen (same account, club and pull).
    static func accepts(_ answer: L08ClubNumbersKey, current: L08ClubNumbersKey?, account: String?) -> Bool {
        answer == current && account == answer.account
    }

    /// `75.8%`: one decimal, as the old page showed it. Nil (unknown, or nobody played) is no cell.
    static func rateText(_ percent: Double?) -> String? {
        guard let percent, percent.isFinite, (0...100).contains(percent) else { return nil }
        return String(format: "%.1f%%", percent)
    }

    /// The cells with a value, in the prototype's order; a missing number is left out.
    static func cells(_ numbers: L08ClubNumbers) -> [L08ClubNumberCell] {
        var cells: [L08ClubNumberCell] = []
        if let plays = numbers.plays, plays >= 0 {
            cells.append(L08ClubNumberCell(
                id: "plays", value: String(plays),
                title: CheinCopy(zh: "游玩人次", en: "Plays"),
                spoken: CheinCopy(zh: "游玩人次 \(plays)", en: cheinCount(plays, "play", "plays"))
            ))
        }
        if let completions = numbers.completions, completions >= 0 {
            cells.append(L08ClubNumberCell(
                id: "completions", value: String(completions),
                title: CheinCopy(zh: "完成人次", en: "Completions"),
                spoken: CheinCopy(zh: "完成人次 \(completions)", en: cheinCount(completions, "completion", "completions"))
            ))
        }
        if let rate = rateText(numbers.ratePercent) {
            cells.append(L08ClubNumberCell(
                id: "rate", value: rate,
                title: CheinCopy(zh: "完成率", en: "Completion rate"),
                spoken: CheinCopy(zh: "完成率 \(rate)", en: "Completion rate \(rate)")
            ))
        }
        return cells
    }
}

/// Reads a club's numbers and keeps only the answer of the read on screen.
@MainActor final class L08ClubNumbersModel: ObservableObject {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded(L08ClubNumbers)
        case refused
        case failed(offline: Bool)
    }

    @Published private(set) var phase: Phase = .idle
    /// A pull failed over numbers already shown: they stay, with a 刷新失败 cell.
    @Published private(set) var refreshFailed = false
    private var current: L08ClubNumbersKey?

    func load(_ key: L08ClubNumbersKey, data: any L08ClubNumbersData) async {
        let sameClub: Bool = current?.account == key.account && current?.clubID == key.clubID
        current = key
        // A pull of the same club keeps its numbers until the answer; another club or account starts empty.
        if !sameClub || !Self.hasNumbers(phase) {
            phase = .loading
            refreshFailed = false
        }
        let result: L08ClubNumbersResult = await data.clubNumbers(clubID: key.clubID)
        guard !Task.isCancelled,
              L08ClubNumbersRules.accepts(key, current: current, account: data.clubNumbersAccount) else { return }
        switch result {
        case .loaded(let numbers):
            phase = .loaded(numbers)
            refreshFailed = false
        case .refused: phase = .refused
        case .failed(let offline):
            if Self.hasNumbers(phase) { refreshFailed = true } else { phase = .failed(offline: offline) }
        }
    }

    func leave() {
        current = nil
        phase = .idle
    }

    private static func hasNumbers(_ phase: Phase) -> Bool {
        if case .loaded = phase { return true }
        return false
    }
}

/// The live cells next to 项目 in 成员与活动概况: loading, the numbers the server sent, a refusal line, or a failure
/// with 重试. Drawn by `ClubDetailPage` inside its stat row, only where `L08ClubNumbersRules.shown` holds.
struct L08ClubNumbersCells: View {
    let clubID: Int
    let pull: Int
    let data: any L08ClubNumbersData
    @StateObject private var model = L08ClubNumbersModel()
    @State private var retries = 0
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let key: L08ClubNumbersKey? = data.clubNumbersAccount.map { (account: String) -> L08ClubNumbersKey in
            L08ClubNumbersKey(account: account, clubID: clubID, pull: pull &+ retries)
        }
        Group {
            switch model.phase {
            case .idle, .loading:
                note(CheinCopy(zh: "正在加载", en: "Loading"), spoken: CheinCopy(zh: "概况正在加载", en: "Overview loading"))
            case .loaded(let numbers):
                ForEach(L08ClubNumbersRules.cells(numbers)) { (cell: L08ClubNumberCell) in
                    numberCell(cell)
                }
                if model.refreshFailed { retryCell(title: CheinCopy(zh: "刷新失败", en: "Couldn’t refresh")) }
            case .refused:
                note(CheinCopy(zh: "仅主理人可查看", en: "Owner only"),
                     spoken: CheinCopy(zh: "概况仅主理人可查看", en: "Only the owner can view the overview"))
            case .failed(let offline):
                retryCell(title: offline ? CheinCopy(zh: "网络未连接", en: "No connection") : CheinCopy(zh: "加载失败", en: "Couldn’t load"))
            }
        }
        .task(id: key) {
            guard let key else {
                model.leave()
                return
            }
            await model.load(key, data: data)
        }
        .onDisappear { model.leave() }
    }

    private func numberCell(_ cell: L08ClubNumberCell) -> some View {
        VStack(spacing: CheinSpace.cardGap) {
            Text(cell.value).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinPaper.ink)
            L08Text(copy: cell.title, style: .caption, color: CheinPaper.ink3)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, 4)
        .padding(.vertical, CheinRadius.s)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(cell.spoken.text(lang)))
    }

    private func note(_ copy: CheinCopy, spoken: CheinCopy) -> some View {
        L08Text(copy: copy, style: .caption, color: CheinPaper.ink3)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, 4)
            .padding(.vertical, CheinRadius.s)
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.s))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(spoken.text(lang)))
    }

    private func retryCell(title: CheinCopy) -> some View {
        Button {
            retries &+= 1
        } label: {
            VStack(spacing: CheinSpace.cardGap) {
                L08Text(copy: title, style: .caption, color: CheinColor.destructive)
                    .multilineTextAlignment(.center)
                L08Text(copy: CheinCopy(zh: "重试", en: "Retry"), style: .caption, weight: .semibold, color: CheinPaper.ink)
            }
            .frame(maxWidth: .infinity, minHeight: max(CheinSpace.rowHeight, CheinHit.minimum))
            .padding(.horizontal, 4)
            .padding(.vertical, CheinRadius.s)
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.s))
            .contentShape(Rectangle())
        }
        .buttonStyle(L08PressStyle())
        .cheinHaptic(.light, trigger: retries)
        .accessibilityLabel(Text(CheinCopy(zh: "\(title.zh)，重试", en: "\(title.en). Retry").text(lang)))
    }
}

/// The hooks `ClubDetailPage` calls (kept here so its own file changes by a line each).
enum L08ClubNumbersHook {
    /// The live reader, when this build has one that can answer.
    @MainActor static var data: (any L08ClubNumbersData)? {
        guard let data: any L08ClubNumbersData = CheinData.resolve(L08ClubNumbersData.self),
              data.clubNumbersAvailable else { return nil }
        return data
    }

    /// The page's pull to refresh, which also starts a new numbers read. Nil stays nil (the review host).
    static func refresh(_ action: (() async -> Void)?, pulled: @escaping @MainActor () -> Void) -> (() async -> Void)? {
        guard let action else { return nil }
        return {
            await pulled()
            await action()
        }
    }
}

/// The reader and the numeric club id the live cells read.
struct L08ClubNumbersSource {
    let data: any L08ClubNumbersData
    let clubID: Int
}

extension L08ClubNumbersHook {
    /// The live cells' source for this viewer and club, or nil (not the owner, not live, no reader, no numeric id).
    @MainActor static func source(owner: Bool, clubID: String?) -> L08ClubNumbersSource? {
        let id: Int? = clubID.flatMap { (raw: String) -> Int? in Int(raw) }
        guard let reader: any L08ClubNumbersData = Self.data, let id, id > 0,
              L08ClubNumbersRules.shown(owner: owner, live: clubID != nil, available: reader.clubNumbersAvailable) else { return nil }
        return L08ClubNumbersSource(data: reader, clubID: id)
    }
}
