import CheinDesign
import CheinRoute
import SwiftUI

// The play result read back from the server (L07): `GET /api/play/player-journey/report` for the play's
// activity / topic, the same run report the old settle page read. The app maps it in
// `App/CheinDataL19FinishLive.swift`. Reading it never finishes a run, grants a reward or ranks anyone, and the
// same run reads the same on every device. Unknown values stay nil and are left out, never shown as 0.

/// One station the run completed, as the server lists it.
public struct L19FinishStamp: Sendable, Equatable {
    public let id: String
    public let name: String
    /// Finished by skip or reveal instead of the station's own task.
    public let assisted: Bool

    public init(id: String, name: String, assisted: Bool) {
        self.id = id
        self.name = name
        self.assisted = assisted
    }
}

/// How one station ended, for the result grid; it says nothing about which station or what the answer was.
public enum L19FinishCell: Sendable, Equatable, CaseIterable {
    case perfect, hinted, revealed, skipped, done
}

/// One ending of the route. A run that has not reached it gives no title.
public struct L19FinishEnding: Sendable, Equatable {
    public let id: String
    public let achieved: Bool
    public let title: String?
    /// Share of all players who reached it; nil while the server's sample is small.
    public let sharePercent: Int?

    public init(id: String, achieved: Bool, title: String?, sharePercent: Int?) {
        self.id = id
        self.achieved = achieved
        self.title = title
        self.sharePercent = sharePercent
    }
}

public struct L19FinishRecord: Sendable, Equatable {
    public enum Outcome: Sendable, Equatable {
        case cleared, assisted, ended, inProgress
    }

    public let outcome: Outcome
    public let dateText: String?
    /// "3/5" completed stations.
    public let stationsText: String?
    public let elapsedText: String?
    public let score: Int?
    public let rank: Int?
    /// Completion XP from the server's award row; nil while the report does not carry it.
    public let earnedXP: Int?
    public let medalName: String?
    public let endingQuote: String?
    public let stamps: [L19FinishStamp]
    public let topicID: Int?
    /// r17-L18: cleared with at least three scored stops, all at 100, none skipped or revealed.
    public let flawless: Bool

    /// r17 L12, all from the server's report of a completed run: S / A / B, and the puzzle score behind it.
    public let grade: String?
    public let gradePercent: Int?
    public let grid: [L19FinishCell]
    /// The server's own share text for `grid`.
    public let gridText: String?
    public let endings: [L19FinishEnding]

    public init(outcome: Outcome, dateText: String?, stationsText: String?, elapsedText: String?, score: Int?, rank: Int?,
                earnedXP: Int?, medalName: String?, endingQuote: String?, stamps: [L19FinishStamp], topicID: Int?,
                grade: String? = nil, gradePercent: Int? = nil, grid: [L19FinishCell] = [], gridText: String? = nil,
                endings: [L19FinishEnding] = [], flawless: Bool = false) {
        self.outcome = outcome
        self.dateText = dateText
        self.stationsText = stationsText
        self.elapsedText = elapsedText
        self.score = score
        self.rank = rank
        self.earnedXP = earnedXP
        self.medalName = medalName
        self.endingQuote = endingQuote
        self.stamps = stamps
        self.topicID = topicID
        self.grade = grade
        self.gradePercent = gradePercent
        self.grid = grid
        self.gridText = gridText
        self.endings = endings
        self.flawless = flawless
    }
}

@MainActor
public protocol L19FinishRecordData: AnyObject {
    /// `.empty`: the server has no result for this play; `.failed`: network or server trouble, retryable.
    func l19FinishRecord(scope: L19PlayScope) async -> CheinLoad<L19FinishRecord>
}

/// play-session 通关 / 已结束 for a live play: the server record, not the embedded game's local score.
/// Without a provider or a record it keeps the read's one-line summary.
struct L19FinishRecordView: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    let ended: Bool
    let summary: String
    @State private var phase: CheinLoad<L19FinishRecord> = .loading
    /// r17 L13: the run's closing line from its characters.
    @State private var finale: L19SpokenLine?

    var body: some View {
        Group {
            switch phase {
            case .loading:
                ZStack(alignment: .topLeading) {
                    VStack(spacing: CheinSpace.cardGap) {
                        L19BlockSkeleton(height: CheinSpace.rowHeight * 3)
                        L19BlockSkeleton(height: CheinSpace.rowHeight * 2)
                    }
                    .padding(CheinSpace.side)
                    .padding(.top, CheinSpace.rowHeight)
                    CheinBackButton { model.back() }
                        .padding(CheinSpace.side)
                }
            case .loaded(let record):
                content(record)
            case .empty:
                mask(retry: false)
            case .failed:
                mask(retry: true)
            }
        }
        .task(id: L19PlayScope.from(params: model.routeParams)) { await load() }
    }

    private func load() async {
        guard let scope = L19PlayScope.from(params: model.routeParams),
              let data = CheinData.resolve(L19FinishRecordData.self) else {
            phase = .empty
            return
        }
        phase = .loading
        let next = await data.l19FinishRecord(scope: scope)
        guard !Task.isCancelled, L19PlayScope.from(params: model.routeParams) == scope else { return }
        phase = next
        guard case .loaded = next, let line = await CheinData.resolve(L19GamesData.self)?.l19FinaleLine(scope: scope),
              !Task.isCancelled, L19PlayScope.from(params: model.routeParams) == scope else { return }
        finale = line
    }

    private func mask(retry: Bool) -> some View {
        L19Mask(
            message: summary,
            primary: L19Copy.myHistory.text(lang),
            primaryAction: { model.go("participation-list") },
            secondary: (retry ? L19Copy.reload : L19Copy.back).text(lang),
            secondaryAction: { if retry { Task { await load() } } else { model.back() } },
            back: { model.back() }
        )
    }

    private func content(_ record: L19FinishRecord) -> some View {
        let title = model.livePlay?.title.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let link = shareLink(record)
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack {
                    CheinBackButton { model.back() }
                    Spacer()
                    if let link, let url = URL(string: link) {
                        ShareLink(item: url, message: Text(verbatim: title)) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .accessibilityLabel(Text(L19Copy.share.text(lang)))
                    }
                }
                if let date = record.dateText {
                    L19Text(text: date, style: .footnote, color: CheinColor.textSecondary)
                }
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    L19Text(text: title.isEmpty ? outcomeCopy(record.outcome).text(lang) : title, style: .title2, weight: .bold)
                    Text(outcomeCopy(record.outcome).text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(record.outcome == .cleared ? CheinColor.primaryText : CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(record.outcome == .cleared ? CheinColor.primaryFill : CheinColor.surface, in: Capsule())
                }
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    if let stations = record.stationsText {
                        L19Stat(value: stations, label: L19Copy.litStops.text(lang))
                    }
                    if let elapsed = record.elapsedText {
                        L19Stat(value: elapsed, label: L19Copy.timeTaken.text(lang))
                    }
                    if let score = record.score {
                        L19Stat(value: "\(score)", label: L19Copy.puzzleScore.text(lang))
                    }
                }
                L19FestivalLine()
                if let grade = record.grade {
                    L19Card {
                        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                            L19Text(text: lang == .en ? "Route rating" : "路线评级", style: .body, weight: .semibold)
                            L19Text(text: grade, style: .title2, weight: .bold, align: .trailing)
                                .accessibilityIdentifier("play.finish.grade")
                        }
                        if let percent = record.gradePercent {
                            L19Text(text: lang == .en ? "Puzzle score \(percent)%" : "谜题得分 \(percent)%", style: .footnote, color: CheinColor.textSecondary)
                        }
                    }
                }
                if let text = record.gridText, !record.grid.isEmpty {
                    L19FinishGrid(cells: record.grid, text: text)
                }
                if record.earnedXP != nil || record.medalName != nil || record.rank != nil || record.flawless {
                    L19Card {
                        if record.flawless {
                            L19Text(text: L19RunCopy.flawless.text(lang), style: .body, weight: .semibold)
                                .accessibilityIdentifier("play.finish.flawless")
                        }
                        if let xp = record.earnedXP, xp > 0 {
                            L19Text(text: lang == .en ? "Explore +\(xp)" : "探索值 +\(xp)", style: .body, weight: .semibold)
                        }
                        if let medal = record.medalName {
                            L19Text(text: lang == .en ? "Medal · \(medal)" : "勋章 · \(medal)", style: .body, weight: .semibold)
                        }
                        if let rank = record.rank {
                            L19Text(text: lang == .en ? "Rank #\(rank) by stations" : "按完成站数排第 \(rank)", style: .footnote, color: CheinColor.textSecondary)
                        }
                    }
                }
                if let quote = record.endingQuote {
                    L19Card {
                        L19Text(text: quote, style: .body)
                    }
                }
                if let finale {
                    L19SpokenLineCard(line: finale)
                        .accessibilityIdentifier("play.finish.line")
                }
                if !record.stamps.isEmpty {
                    L19SectionTitle(text: lang == .en ? "Stamps from this run" : "这一局的印章")
                    ForEach(record.stamps, id: \.id) { stamp in
                        HStack(alignment: .top, spacing: CheinSpace.side) {
                            L19Text(text: stamp.name, style: .footnote)
                            if stamp.assisted {
                                L19Text(text: lang == .en ? "Assisted" : "提示完成", style: .footnote, color: CheinColor.textSecondary, align: .trailing)
                            }
                        }
                    }
                }
                if !record.endings.isEmpty {
                    let reached = record.endings.filter(\.achieved).count
                    L19SectionTitle(text: (lang == .en ? "Endings" : "结局图鉴") + " \(reached)/\(record.endings.count)")
                    ForEach(record.endings, id: \.id) { ending in
                        HStack(alignment: .top, spacing: CheinSpace.side) {
                            L19Text(text: ending.achieved ? (ending.title ?? (lang == .en ? "Reached" : "已达成")) : "？？？", style: .footnote,
                                    color: ending.achieved ? CheinColor.textPrimary : CheinColor.textSecondary)
                            if let share = ending.sharePercent {
                                L19Text(text: lang == .en ? "\(share)% of players" : "\(share)% 玩家", style: .footnote, color: CheinColor.textSecondary, align: .trailing)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                // ui-1 live-report: the run's 本局战报 with this scope's own id.
                if L19PlayScope.from(params: model.routeParams) != nil {
                    CheinButton(lang == .en ? "This round's report" : "本局战报", kind: .secondary) {
                        model.go("journey-report", params: model.routeParams.filter { $0.key == "activityId" || $0.key == "topicId" })
                    }
                    .padding(.top, CheinSpace.side)
                }
                CheinButton(L19Copy.myHistory.text(lang), kind: .secondary) { model.go("participation-list") }
                    .padding(.top, CheinSpace.side)
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.settingsGround)
    }

    private func outcomeCopy(_ outcome: L19FinishRecord.Outcome) -> CheinCopy {
        switch outcome {
        case .cleared: return L19Copy.cleared
        case .assisted: return CheinCopy(zh: "提示通关", en: "Cleared with help")
        case .ended, .inProgress: return ended || outcome == .ended ? L19Copy.ended : CheinCopy(zh: "进行中", en: "In progress")
        }
    }

    /// Topic link from `QUESTIFY_SHARE_BASE_URL`; nil (no share button) while unset. Carries no run, place or phone.
    private func shareLink(_ record: L19FinishRecord) -> String? {
        var scoped: Int?
        if case .topic(let id) = L19PlayScope.from(params: model.routeParams) { scoped = id }
        guard let topic = record.topicID ?? scoped else { return nil }
        return CheinShareLink.link("pages/topic/index/index?id=\(topic)")
    }
}

/// r17 L12: one square per station and the server's text to share. Sharing grants nothing.
struct L19FinishGrid: View {
    let cells: [L19FinishCell]
    let text: String
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 22

    var body: some View {
        L19Card {
            HStack(spacing: CheinSpace.side) {
                L19Text(text: lang == .en ? "Result" : "战绩", style: .body, weight: .semibold)
                ShareLink(item: text) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                .accessibilityLabel(Text(lang == .en ? "Share result" : "分享战绩"))
                .accessibilityIdentifier("play.finish.shareGrid")
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: side), spacing: CheinSpace.side / 2, alignment: .leading)],
                      alignment: .leading, spacing: CheinSpace.side / 2) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in
                    RoundedRectangle(cornerRadius: side / 5, style: .continuous)
                        .fill(Self.color(cell))
                        .frame(width: side, height: side)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: text))
        }
    }

    static func color(_ cell: L19FinishCell) -> Color {
        switch cell {
        case .perfect: return CheinColor.success
        case .hinted: return CheinColor.warning
        case .revealed: return CheinColor.destructive
        case .skipped: return CheinColor.textSecondary
        case .done: return CheinColor.textPrimary
        }
    }
}
