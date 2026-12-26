import CheinAssets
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

    public init(outcome: Outcome, dateText: String?, stationsText: String?, elapsedText: String?, score: Int?, rank: Int?,
                earnedXP: Int?, medalName: String?, endingQuote: String?, stamps: [L19FinishStamp], topicID: Int?) {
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
    }
}

extension L19FinishRecord {
    /// `finish(ended)` shows the lit count alone: "3/5" → "3"; a text without a total stays as it is.
    var litText: String? {
        guard let stationsText else { return nil }
        let count = stationsText.prefix { $0 != "/" }.trimmingCharacters(in: .whitespaces)
        return count.isEmpty ? stationsText : count
    }
}

@MainActor
public protocol L19FinishRecordData: AnyObject {
    /// `.empty`: the server has no result for this play; `.failed`: network or server trouble, retryable.
    func l19FinishRecord(scope: L19PlayScope) async -> CheinLoad<L19FinishRecord>
}

/// play-session 通关 / 已结束 for a live play: the server record, not the embedded game's local score, in the order of
/// play-session.js `finish(ended)` with only the parts the record carries (no map, distance, best, rank, quotes or
/// next trip). Without a provider or a record it keeps the read's one-line summary.
struct L19FinishRecordView: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    let ended: Bool
    let summary: String
    /// CheinHost samples only (L19LiveSamples): a fixed record and a bundled picture; nothing is read.
    var sample: L19FinishRecord? = nil
    var samplePicture: String? = nil
    @State private var phase: CheinLoad<L19FinishRecord> = .loading

    var body: some View {
        Group {
            switch phase {
            case .loading:
                ZStack(alignment: .topLeading) {
                    VStack(spacing: CheinSpace.cardGap) {
                        L19BlockSkeleton(height: CheinSpace.rowHeight * 3)
                        L19BlockSkeleton(height: CheinSpace.rowHeight * 2)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(L19LiveCopy.loading.text(lang)))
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
        if let sample {
            phase = .loaded(sample)
            return
        }
        guard let scope = L19PlayScope.from(params: model.routeParams),
              let data = CheinData.resolve(L19FinishRecordData.self) else {
            phase = .empty
            return
        }
        phase = .loading
        let next = await data.l19FinishRecord(scope: scope)
        guard !Task.isCancelled, L19PlayScope.from(params: model.routeParams) == scope else { return }
        phase = next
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
        let outcome = outcomeCopy(record.outcome).text(lang)
        let key = [title, outcome, record.stationsText ?? "", record.elapsedText ?? "", record.score.map { "\($0)" } ?? ""].joined(separator: "|")
        return L19CardPicture(key: key, ground: CheinColor.ground) {
            L19FinishResultCard(title: title, outcome: outcome, record: record)
        } content: { picture in
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    topBar(title: title, picture: picture, link: link)
                    lastChapterPicture
                    pictureRow(title: title, picture: picture, link: link)
                    heading(record, title: title, outcome: outcome)
                    L19FinishNumbers(record: record)
                    if let scope = model.livePlay?.scope, let card = L19LiveTools.page(scope, .xmasCard) { card }
                    details(record)
                    // `ui.group`: of its four rows only 我的游玩记录 has a real page.
                    CheinRow(L19Copy.myHistory.text(lang)) { model.go("participation-list") }
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                        .accessibilityIdentifier("play.finish.history")
                        .padding(.top, CheinSpace.side)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
            }
            .background(CheinColor.settingsGround)
            .safeAreaInset(edge: .bottom, spacing: 0) { dock }
        }
    }

    /// `finish(ended)` top: back on the left, share on the right.
    private func topBar(title: String, picture: L19SharePicture.Made?, link: String?) -> some View {
        CheinPageRow {
            shareButton(title: title, picture: picture, link: link, glass: false)
        } row: {
            HStack {
                CheinBackButton { model.back() }
                    .background(.ultraThinMaterial, in: Circle())
                Spacer(minLength: CheinSpace.side)
                shareButton(title: title, picture: picture, link: link, glass: true)
            }
            .frame(minHeight: CheinSpace.rowHeight)
        }
    }

    /// `glass`: the drawn row's own circle; in the system bar the system draws the glass.
    private func shareButton(title: String, picture: L19SharePicture.Made?, link: String?, glass: Bool) -> some View {
        L19FinishShareButton(preview: title, picture: picture, link: link) {
            Image(systemName: "square.and.arrow.up")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background { if glass { Circle().fill(.ultraThinMaterial) } }
        }
        .buttonStyle(L19Press())
        .accessibilityLabel(Text(L19Copy.share.text(lang)))
    }

    /// The last chapter's picture as the card, only when there is one.
    @ViewBuilder
    private var lastChapterPicture: some View {
        if let samplePicture {
            pictureFrame(CheinPicture(samplePicture))
        } else if let url = model.livePlay?.lastChapterPicture {
            pictureFrame(CheinRemotePicture(url: url, fill: CheinColor.raised, ink: CheinColor.textSecondary))
        }
    }

    private func pictureFrame(_ image: some View) -> some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: L19LiveMetric.finishPictureHeight)
            .overlay { image }
            .clipShape(CheinRadius.continuous(L19LiveMetric.cardRadius))
            .accessibilityHidden(true)
    }

    /// 保存图片 | 分享: the result card as a picture (L19FinishResultCard), the share with the topic link when there is one.
    private func pictureRow(title: String, picture: L19SharePicture.Made?, link: String?) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CheinSpace.side))
            : AnyLayout(HStackLayout(spacing: CheinSpace.side))
        return layout {
            CheinButton(L19Copy.saveImage.text(lang), kind: .secondary, enabled: !model.savingPicture, haptic: .light,
                        identifier: "play.finish.save") {
                model.savePicture(picture)
            }
            L19FinishShareButton(preview: title, picture: picture, link: link) {
                Text(L19Copy.share.text(lang))
            }
            .buttonStyle(L19CapsuleStyle())
            .accessibilityIdentifier("play.finish.share")
        }
    }

    /// date · play title, then the large title with the pill 已通关 / 已结束.
    private func heading(_ record: L19FinishRecord, title: String, outcome: String) -> some View {
        let line = [record.dateText, title.isEmpty ? nil : title].compactMap { $0 }.joined(separator: " · ")
        let cleared = record.outcome == .cleared || record.outcome == .assisted
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinSpace.side / 2))
            : AnyLayout(HStackLayout(alignment: .lastTextBaseline, spacing: CheinSpace.side))
        return VStack(alignment: .leading, spacing: CheinSpace.side / 2) {
            if !line.isEmpty {
                L19Text(text: line, style: .footnote, color: CheinColor.textSecondary)
            }
            layout {
                L19Text(text: title.isEmpty ? outcome : title, style: .title1, weight: .bold)
                    .accessibilityAddTraits(.isHeader)
                Text(outcome)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(cleared ? CheinColor.primaryText : CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, L19LiveMetric.pillSide)
                    .frame(minHeight: L19LiveMetric.barPillHeight)
                    .background(cleared ? CheinColor.primaryFill : CheinColor.raised,
                                in: CheinRadius.continuous(L19LiveMetric.pillRadius))
                    .accessibilityIdentifier("play.finish.outcome")
            }
        }
        .padding(.top, CheinSpace.side / 2)
    }

    /// 本局结局, 每一站 and 城市探索, each only when the record carries it.
    @ViewBuilder
    private func details(_ record: L19FinishRecord) -> some View {
        if let quote = record.endingQuote {
            L19Card {
                L19Text(text: L19Copy.thisEnding.text(lang), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                L19Text(text: quote, style: .body)
            }
        }
        if !record.stamps.isEmpty {
            L19SectionTitle(text: L19Copy.everyStop.text(lang))
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(record.stamps, id: \.id) { stamp in
                    L19FinishRow(name: stamp.name, value: (stamp.assisted ? L19LiveCopy.assisted : L19LiveCopy.solved).text(lang))
                }
            }
        }
        let xp = record.earnedXP.flatMap { $0 > 0 ? $0 : nil }
        if xp != nil || record.medalName != nil {
            L19SectionTitle(text: L19Copy.cityExplore.text(lang))
                .accessibilityAddTraits(.isHeader)
            L19Card {
                if let xp {
                    L19Text(text: L19LiveCopy.explore(xp, lang: lang), style: .body, weight: .semibold)
                }
                if let medal = record.medalName {
                    L19Text(text: "\(L19LiveCopy.medal.text(lang)) · \(medal)", style: .footnote, color: CheinColor.textSecondary)
                }
            }
        }
    }

    /// What 查看成绩 hands to journey-report: this play's own id, and the registration when the opener knew it
    /// (its 同行席位 row).
    nonisolated static func reportParams(_ params: [String: String]) -> [String: String] {
        params.filter { ["activityId", "topicId", "registrationId"].contains($0.key) }
    }

    /// `finish(ended)`'s dock. Cleared: 查看成绩 (journey-report for this play's own id) over a plain 继续 (back).
    /// Ended, or no play to report on: 继续 alone.
    private var dock: some View {
        let report = Self.reportParams(model.routeParams)
        let scoped = L19PlayScope.from(params: model.routeParams) != nil || sample != nil
        return VStack(spacing: CheinSpace.side / 2) {
            if scoped, !ended {
                CheinButton(L19Copy.viewScore.text(lang), haptic: .light, identifier: "play.finish.report") {
                    model.go("journey-report", params: report)
                }
                Button { model.back() } label: {
                    Text(L19Copy.continueWalk.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L19Press())
                .accessibilityIdentifier("play.finish.continue")
            } else {
                CheinButton(L19Copy.continueWalk.text(lang), haptic: .light, identifier: "play.finish.continue") {
                    model.back()
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.side / 2)
        // K3: the kit fade behind the dock; it covers the dock's own top padding first.
        .cheinBottomFade(overlapping: CheinSpace.side / 2)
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
